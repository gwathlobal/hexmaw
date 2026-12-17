(in-package #:hexmaw)

;;; The spellforge: at an altar (ADD-ALTAR, pickups.lisp; the town's, or a level's altar room)
;;; the player spends arcane dust (an item, inventory.lisp; found in the dungeon) to make spells
;;; out of the effects they know (glyphs teach them, pickups.lisp) and to enchant weapons, whose
;;; blows then carry a spell (ENCHANT-STRIKE, sword.lisp). Two tabs (*FORGE-TAB*): Spells, where
;;; a new spell is made into a rune in the bag (GIVE-RUNE), bound to the first free key, and an
;;; old one unweaved for half its dust; and Enchanting, where a plain weapon (a sword, spear or maul in
;;; the bag, each its own, or the shield) is enchanted and an enchanted one disenchanted,
;;; likewise. A rune or an enchantment is never changed in place: make another, or destroy it. What is being made is a draft: a delivery and
;;; up to *MAX-SPELL-EFFECTS* effects, each a kind, an element for damage, and the dials the kind
;;; has (*EFFECT-KINDS*: magnitude, duration, area). The screen (FORGE-PANEL, an Alloy panel like
;;; the menus) changes it through the FORGE- commands, which also work from the REPL: (game
;;; (open-forge)), (forge-tab :enchant), (forge-select :sword), (forge-add-effect), (forge-make).
;;; A change of what the screen shows bumps *FORGE-REVISION*, and the menu controller remakes the
;;; panel (PANEL-STALE-P); a slider only changes the draft and the readout.

(defparameter *altar-reach* 1.8 "Metres across from an altar's middle the player can use it from.")
(defparameter *altar-height* 1.3 "Metres up or down from an altar's top the player's feet may be.")
(defvar *forge-anywhere* NIL "True to open the forge anywhere with E, in a debug version.")

(defparameter *max-spell-effects* 3)
(defparameter *max-enchant-effects* 2)
(defparameter *max-enchant-cost* 6 "Most mana a blow of an enchanted weapon may cost.")
(defparameter *forge-deliveries* '(:projectile :seeker :beam :nova :touch :self) "How a forged spell can strike.")
(defparameter *forge-elements* '(:fire :frost :shock))
(defparameter *dust-per-mana* 1 "Arcane dust a spell costs to make for each point of its power (SPELL-POWER).")
(defparameter *enchant-dust-scale* 3 "Arcane dust an enchantment costs for each mana a blow of it costs.")
(defparameter *dust-refund* 0.5 "Fraction of its dust unweaving a spell or disenchanting a weapon gives back.")
;; The forge's text is measured in the menu font (MENU-TEXT-WIDTH, menu.lisp), not counted in
;; characters: a row too short for its text draws none of it, and Jersey 15 isn't fixed-width.
(defparameter *forge-list-rows* 7 "Runes the Spells tab lists at a time; more page.")
(defparameter *forge-left-width* 300 "The left column's width, in UI units.")
(defparameter *forge-right-width* 660 "The right column's width.")
(defparameter *forge-column-inset* 16
  "UI units a column's rows lose at their sides before their widgets: the columns' grid's cell
margins (5 a side) and a row's (3 a side).")
(defparameter *forge-label-size* 20 "A button's label's size (MENU-BUTTON, FORGE-CHOICE).")
(defparameter *forge-note-size* 17 "A FORGE-NOTE's text's size: the hint's, so a note keeps to one line.")

(defun forge-label-width ()
  "UI units a left-column button's label has: its margins are 1 a side."
  (- *forge-left-width* *forge-column-inset* 2))

(defun forge-note-width ()
  "UI units a line of a FORGE-NOTE in the right column has: its margins are 4 a side."
  (- *forge-right-width* *forge-column-inset* 8))

;;; The draft.

(defclass effect-draft ()
  ((kind :initarg :kind :accessor draft-kind)
   (element :initarg :element :initform NIL :accessor draft-element)
   (magnitude :initarg :magnitude :accessor draft-magnitude
              :documentation "The top of its range; the bottom is *MAGNITUDE-SPREAD* of it.")
   (duration :initarg :duration :initform 0 :accessor draft-duration)
   (area :initarg :area :initform 0 :accessor draft-area)))

(defclass forge-draft ()
  ((sink :initarg :sink :accessor draft-sink
         :documentation "What it is for: a rune's stack, :NEW for a new rune, or a weapon.")
   (delivery :initarg :delivery :initform :projectile :accessor draft-delivery)
   (effects :initarg :effects :initform () :accessor draft-effects)))

(defparameter *magnitude-spread* 0.7 "A forged effect's least roll, against its most.")
(defparameter *new-effects*
  '((:damage 8 0) (:heal 15 0) (:knockback 8 0) (:slow 30 4) (:drain 6 0) (:ward 10 10) (:absorb 50 0))
  "(KIND MAGNITUDE DURATION) an effect starts at when added or turned to that kind.")

(defvar *forge-tab* :spells "The forge's tab: :SPELLS, making and unweaving runes, or :ENCHANT.")
(defvar *forge-sink* :new
  "What the forge is on: :NEW (a spell to make), a rune's stack, or a weapon of *FORGE-WEAPONS*.")
(defvar *forge-draft* NIL
  "The draft being made, for :NEW or a plain weapon; NIL for a rune or an enchanted weapon, which
are only shown, to unweave or disenchant.")
(defvar *forge-drafts* () "A plist from sink (:NEW or a weapon) to its draft, kept while the forge is left.")
(defvar *forge-armed* NIL "The sink a first click of Unweave or Disenchant armed: a second does it.")
(defvar *forge-page* 0 "The page of runes the Spells tab lists.")
(defvar *forge-about-index* 0
  "Which of the draft's effects the forge explains: the one whose controls last had the focus (a
hover gives it), or that was last added or changed.")
(defvar *forge-revision* 0 "Bumped whenever the forge's screen should be made again.")
(defvar *forge-note* NIL "What the forge says under the readout: why it can't, or what it did.")

(defun weapon-sink-p (sink)
  "True if SINK is a weapon: one in the bag (its stack, with its own enchantment), or a guard (the
shield), by name."
  (or (guard-sink-p sink) (weapon-stack-p sink)))

(defun sink-weapon (sink)
  "The weapon SINK is, a template's or a guard's name (:SWORD, :SHIELD), or NIL."
  (if (guard-sink-p sink) sink (and (weapon-stack-p sink) (item-property (first sink) :weapon))))

(defun player-runes (player)
  "The runes PLAYER's bag holds, in its order."
  (remove :rune (carried-stacks player) :key #'first :test-not #'eq))

(defun carried-weapons (player)
  "The weapons PLAYER carries, each its own bag stack, and the guards that go with them (the shield,
with a sword), by name."
  (let* ((stacks (remove-if-not #'weapon-stack-p (carried-stacks player)))
         (guards (remove-duplicates (loop for stack in stacks
                                          for guard = (weapon-guard-of (sink-weapon stack))
                                          when guard collect (guard-name guard))
                                    :from-end T)))
    (append stacks guards)))

(defun sink-title (sink)
  (cond ((guard-sink-p sink) (guard-title (find-guard sink)))
        ((weapon-sink-p sink) (item-property (first sink) :name))
        ((eq sink :new) "New spell")
        (T (spell-title (stack-spell sink)))))

(defun sink-spell (player sink)
  "The spell SINK holds: a weapon's enchantment, a rune's; NIL for :NEW."
  (cond ((guard-sink-p sink) (getf (enchantments player) sink))
        ((weapon-sink-p sink) (stack-enchantment sink))
        ((eq sink :new) NIL)
        (T (stack-spell sink))))

(defun (setf sink-spell) (spell player sink)
  "Enchant the weapon SINK with SPELL, or with NIL disenchant it."
  (cond ((not (guard-sink-p sink)) (setf (stack-enchantment sink) spell))
        (spell (setf (getf (enchantments player) sink) spell))
        (T (remf (enchantments player) sink) NIL)))

(defun rune-label (player stack width)
  "STACK's rune as the forge lists it, in WIDTH UI units: its name and the key it is on, \"Fire
Bolt [2]\", or whose off hand it is in, \"[2']\", the name cut to leave the key room; a rune only in
the bag has no key to show."
  (let* ((key (stack-key player stack))
         ;; In a slot's off hand, its key with a ', as its bag cell marks it.
         (off (and (null key) (offhand-key player stack)))
         (tag (cond (key (format NIL " [~a]" (action-key (nth key *hotbar-slots*))))
                    (off (format NIL " [~a']" (action-key (nth off *hotbar-slots*))))
                    (T "")))
         (room (- width (menu-text-width tag *forge-label-size*))))
    (concatenate 'string (fit-to-width (sink-title stack) room *forge-label-size*) tag)))

(defun spell-dust (spell) (max 1 (ceiling (* *dust-per-mana* (spell-power spell)))))
(defun enchant-dust (spell) (max 1 (ceiling (* *enchant-dust-scale* (enchant-cost spell)))))
(defun sink-dust (sink spell)
  "The dust SPELL costs to make for SINK: an enchantment's, or a rune's."
  (if (weapon-sink-p sink) (enchant-dust spell) (spell-dust spell)))
(defun refund-dust (cost) (floor (* *dust-refund* cost)))
(defun player-dust (player) (kind-total player :dust))

(defun editable-p (player sink)
  "True if the forge makes something for SINK: a new spell, or a weapon not yet enchanted."
  (or (eq sink :new) (and (weapon-sink-p sink) (null (sink-spell player sink)))))

(defun valid-sink-p (player sink tab)
  (if (eq tab :enchant)
      (member sink (carried-weapons player) :test #'eq)
      (or (eq sink :new) (member sink (player-runes player) :test #'eq))))

(defun default-sink (player tab)
  "What a tab opens on: a new spell, or the first weapon carried."
  (if (eq tab :enchant) (or (first (carried-weapons player)) (first *guards*)) :new))

(defun known-kinds (player)
  (loop for (kind) in *effect-kinds* when (member kind (known-effects player)) collect kind))

(defun known-elements (player)
  (remove-if-not (lambda (e) (member e (known-effects player))) *forge-elements*))

(defun area-known-p (player) (member :area (known-effects player)))

(defun self-kind-p (kind) (equal '(:self) (kind-property kind :targets)))

(defun draft-strikes-p (draft)
  "True if DRAFT's effects land on what it reaches (a weapon's blows, a delivered spell),
NIL if on the caster (a spell cast on yourself)."
  (or (weapon-sink-p (draft-sink draft)) (not (eq (draft-delivery draft) :self))))

(defun draft-kinds (draft player)
  "The effect kinds DRAFT may hold: those PLAYER knows that land where it does, so the forge
never offers damage cast on yourself or a heal thrown at a monster."
  (let ((strikes (draft-strikes-p draft)))
    (remove-if (lambda (kind) (if strikes (self-kind-p kind) (not (self-kind-p kind)))) (known-kinds player))))

(defun fit-effects (draft player)
  "Turn each of DRAFT's effects that can't land where it does into the first kind that can."
  (let ((kinds (draft-kinds draft player)))
    (setf (draft-effects draft)
          (loop for e in (draft-effects draft)
                when (member (draft-kind e) kinds) collect e
                else when kinds collect (clamp-effect (new-effect (first kinds)) player)))))

(defun new-effect (kind)
  (destructuring-bind (magnitude duration) (rest (assoc kind *new-effects*))
    (make-instance 'effect-draft :kind kind :magnitude magnitude :duration duration
                                 :element (when (eq kind :damage) :fire))))

(defun draft-from-spell (spell sink)
  "A draft of SPELL, for SINK; one damage effect if there is no SPELL."
  (let ((effects (loop for e in (and spell (spell-effects spell))
                       when (assoc (effect-kind e) *effect-kinds*)
                         collect (make-instance 'effect-draft :kind (effect-kind e)
                                                              :element (effect-element e)
                                                              :magnitude (second (effect-magnitude e))
                                                              :duration (effect-duration e)
                                                              :area (effect-area e)))))
    (make-instance 'forge-draft :sink sink
                                :delivery (if (and spell (member (spell-delivery spell) *forge-deliveries*))
                                              (spell-delivery spell)
                                              :projectile)
                                :effects (or effects (list (new-effect :damage))))))

(defun clamp-effect (effect player)
  "Keep EFFECT's dials within what its kind allows and the player knows."
  (let ((kind (draft-kind effect)))
    (setf (draft-magnitude effect) (max 1 (min (kind-property kind :magnitude) (draft-magnitude effect))))
    (setf (draft-duration effect)
          (ecase (kind-property kind :timing)
            (:instant 0)
            (:over-time (max 0 (min (kind-property kind :duration) (draft-duration effect))))
            (:status (max 1 (min (kind-property kind :duration) (draft-duration effect))))))
    (setf (draft-area effect)
          (if (and (area-known-p player) (not (self-kind-p kind)))
              (max 0 (min (kind-property kind :area) (draft-area effect)))
              0))
    (setf (draft-element effect)
          (when (eq kind :damage)
            (let ((known (known-elements player)))
              (if (member (draft-element effect) known) (draft-element effect) (first known)))))
    effect))

(defparameter *element-words* '(:fire ("Fire" "Flame") :frost ("Frost" "Frost") :shock ("Shock" "Lightning")))
(defparameter *kind-words*
  '(:heal ("Healing" "Mending") :knockback ("Force" "Force") :slow ("Binding" "Binding")
    :drain ("Draining" "Thirst") :ward ("Warding" "Warding") :absorb ("Absorbing" "Absorption"))
  "(ADJECTIVE NOUN) each effect kind names a spell by.")

(defun effect-words (effect)
  (if (eq (draft-kind effect) :damage)
      (getf *element-words* (or (draft-element effect) :fire))
      (getf *kind-words* (draft-kind effect))))

(defun draft-name (draft)
  "A name for DRAFT: its first effect's adjective, a noun for how it strikes, and its second's."
  (let* ((effects (draft-effects draft))
         (first (first effects))
         (weapon (sink-weapon (draft-sink draft)))
         (noun (cond ((guard-sink-p weapon) (guard-forge-noun (find-guard weapon)))
                     (weapon (weapon-forge-noun (find-weapon weapon)))
                     ((eq (draft-delivery draft) :touch) "Touch")
                     ((eq (draft-delivery draft) :seeker) "Seeker")
                     ((eq (draft-delivery draft) :beam) "Ray")
                     ((eq (draft-delivery draft) :nova) "Nova")
                     ((eq (draft-delivery draft) :self) (if (eq :ward (and first (draft-kind first))) "Aegis" "Blessing"))
                     ((some (lambda (e) (< 0 (draft-area e))) effects) "Burst")
                     (T "Bolt"))))
    (cond
      ((and first (eq :absorb (draft-kind first))) "Absorption")
      (first
        (let ((other (find (effect-words first) (rest effects) :key #'effect-words :test-not #'equal)))
          (format NIL "~a ~a~@[ of ~a~]" (first (effect-words first)) noun
                  (and other (second (effect-words other))))))
      (T noun))))

(defun draft-spec (draft)
  "DRAFT as a spell spec (SPEC-SPELL, spells.lisp)."
  (list* (draft-name draft)
         (if (weapon-sink-p (draft-sink draft)) :touch (draft-delivery draft))
         (loop for e in (draft-effects draft)
               for top = (draft-magnitude e)
               collect (list :kind (draft-kind e)
                             :magnitude (list (max 1 (ceiling (* *magnitude-spread* top))) top)
                             :duration (draft-duration e) :area (draft-area e)
                             :target-type (if (self-kind-p (draft-kind e)) :self :target)
                             :element (draft-element e)))))

(defun draft-spell (draft) (spec-spell (draft-spec draft)))

;;; Parity: a spell the player starts with must be one the forge makes, so that what it costs is
;;; what the forge would ask for it, and the player can make it again.

(defun forgeable-p (spell &optional (known *starting-effects*))
  "True if the forge, knowing the effects KNOWN, makes SPELL as it is: the same delivery, effects
(kinds, elements, ranges, durations, areas), cost, and for a projectile the same flight. A
second value says what differs."
  (let* ((draft (draft-from-spell spell :new))
         (made (draft-spell draft))
         (ours (spell-effects spell))
         (theirs (spell-effects made)))
    (flet ((same-effect-p (a b)
             (and (eq (effect-kind a) (effect-kind b)) (equal (effect-magnitude a) (effect-magnitude b))
                  (eq (effect-element a) (effect-element b)) (= (effect-duration a) (effect-duration b))
                  (= (effect-area a) (effect-area b)) (eq (effect-target-type a) (effect-target-type b)))))
      (let ((problem
              (cond ((not (member (spell-delivery spell) *forge-deliveries*)) "its delivery isn't the forge's")
                    ((or (/= (length ours) (length theirs)) (notevery #'same-effect-p ours theirs))
                     (format NIL "its effects aren't forged ones: ~s against the forge's ~s"
                             (rest (rest (spell-spec spell))) (rest (rest (spell-spec made)))))
                    ((loop for e in ours
                           thereis (or (not (member (effect-kind e) known))
                                       (and (effect-element e) (not (member (effect-element e) known)))
                                       (and (< 0 (effect-area e)) (not (member :area known)))))
                     "it uses an effect the player doesn't know")
                    ((/= (spell-power spell) (spell-power made))
                     (format NIL "its power is ~d, the forge's ~d" (spell-power spell) (spell-power made)))
                    ((and (projectile-delivery-p (spell-delivery spell))
                          (not (and (= (projectile-speed spell) (projectile-speed made))
                                    (= (spell-pain-bonus spell) (spell-pain-bonus made))
                                    (eq (projectile-animation spell) (projectile-animation made))
                                    (eq (impact-animation spell) (impact-animation made))
                                    (eq (spell-homing spell) (spell-homing made))
                                    (eq (spell-lifetime spell) (spell-lifetime made)))))
                     "it flies unlike a forged projectile"))))
        (values (null problem) problem)))))

(defparameter *free-starting-spells* '(bolt)
  "Starting spells that must stay free (SPELL-TIER): the Fire Bolt, the free spell a run starts
with, sets *FREE-MAX-POWER*.")

(defun check-starting-spells ()
  "Warn of each spell in *STARTING-HOTBAR* the forge doesn't make (FORGEABLE-P), and of each of
*FREE-STARTING-SPELLS* that isn't free. True if none."
  (let ((all T))
    (dolist (entry *starting-hotbar*)
      (multiple-value-bind (main off) (kit-entry entry)
        (dolist (name (list main off))
          (when (and name (not (keywordp name)))
            (let ((spell (kit-spell name)))
              (multiple-value-bind (ok problem) (forgeable-p spell)
                (unless ok
                  (setf all NIL)
                  (v:warn :hexmaw "The starting spell ~(~a~) isn't one the forge makes: ~a." name problem)))
              (when (and (member name *free-starting-spells*) (not (eq :free (spell-tier spell))))
                (setf all NIL)
                (v:warn :hexmaw "The starting spell ~(~a~) isn't free: ~a." name (tier-reason spell))))))))
    all))

(check-starting-spells)

(defun draft-fault (draft max-mana)
  "Why DRAFT isn't a spell the forge makes, its maker holding MAX-MANA, as a sentence, or NIL:
what it holds, not what making it takes (DRAFT-PROBLEM). Generated loot asks it too (loot.lisp)."
  (let* ((effects (draft-effects draft))
         (strikes (some (lambda (e) (not (self-kind-p (draft-kind e)))) effects))
         (weapon (weapon-sink-p (draft-sink draft)))
         (spell (and effects (draft-spell draft))))
    (cond ((null effects) "Add an effect.")
          ((and (find :absorb effects :key #'draft-kind) (rest effects))
           "Absorb stands alone in its spell.")
          ((and weapon (< *max-enchant-effects* (length effects)))
           (format NIL "A weapon holds at most ~d effects." *max-enchant-effects*))
          ((and weapon (< *max-enchant-cost* (enchant-cost spell)))
           (format NIL "Too strong for a weapon: at most ~d mana per blow." *max-enchant-cost*))
          ((and (not weapon) (eq (draft-delivery draft) :self) strikes)
           "On yourself it strikes nothing: change its delivery.")
          ((and (not weapon) (not (eq (draft-delivery draft) :self)) (not strikes))
           "Nothing in it strikes: cast it on yourself.")
          ((and (not weapon) (< max-mana (spell-cost spell)))
           (format NIL "It costs more mana than you can hold (~d)." (floor max-mana))))))

(defun dust-problem (need have)
  (format NIL "Needs ~d dust, you have ~d: find or unweave some." need have))

(defun draft-problem (draft &optional (player *player*))
  "Why DRAFT can't be made, as a sentence, or NIL."
  (let ((sink (draft-sink draft))
        (weapon (weapon-sink-p (draft-sink draft))))
    (cond ((draft-fault draft (max-mana player)))
          ((< (player-dust player) (sink-dust sink (draft-spell draft)))
           (dust-problem (sink-dust sink (draft-spell draft)) (player-dust player)))
          ((and (not weapon) (null (position NIL (inventory player))))
           "No free inventory slot for the rune."))))

;;; Commands: each changes the draft or what the player holds, and says the screen is stale.

(defun forge-changed ()
  (incf *forge-revision*))

(defun sink-draft (player sink)
  "SINK's draft, kept from the last time it was on the forge, or a fresh one."
  (or (getf *forge-drafts* sink)
      (let ((draft (draft-from-spell NIL sink)))
        (dolist (e (draft-effects draft)) (clamp-effect e player))
        (fit-effects draft player)
        (setf (getf *forge-drafts* sink) draft))))

(defun forge-select (sink &optional (player *player*))
  "Put SINK on the forge: a new spell or a plain weapon to make, or a rune or an enchanted weapon
to look at. One the player no longer carries falls back to the tab's first. :SWORD, :SPEAR or
:MAUL, as from the REPL, is the first one carried."
  (let* ((sink (if (and (keywordp sink) (weapon-kind-entry sink))
                   (or (find sink (carried-weapons player) :key #'sink-weapon) sink)
                   sink))
         (sink (if (valid-sink-p player sink *forge-tab*) sink (default-sink player *forge-tab*))))
    (setf *forge-sink* sink
          *forge-armed* NIL
          *forge-note* NIL
          *forge-about-index* 0
          *forge-draft* (and (editable-p player sink) (sink-draft player sink)))
    (forge-changed)
    sink))

(defun forge-tab (tab &optional (player *player*))
  "Turn to TAB, :SPELLS or :ENCHANT."
  (setf *forge-tab* tab)
  (forge-select (if (valid-sink-p player *forge-sink* tab) *forge-sink* (default-sink player tab)) player))

(defun forge-page (step &optional (player *player*))
  (let ((pages (max 1 (ceiling (length (player-runes player)) *forge-list-rows*))))
    (setf *forge-page* (mod (+ *forge-page* step) pages))
    (forge-changed)))

(defun forge-add-effect (&optional (kind :damage) (player *player*))
  (let* ((draft *forge-draft*)
         (kinds (and draft (draft-kinds draft player))))
    (when (and kinds
               (< (length (draft-effects draft))
                  (if (weapon-sink-p (draft-sink draft)) *max-enchant-effects* *max-spell-effects*)))
      (setf (draft-effects draft)
            (append (draft-effects draft)
                    (list (clamp-effect (new-effect (if (member kind kinds) kind (first kinds))) player)))
            *forge-about-index* (1- (length (draft-effects draft))))
      (forge-changed))))

(defun forge-remove-effect (index)
  (setf (draft-effects *forge-draft*) (remove (nth index (draft-effects *forge-draft*)) (draft-effects *forge-draft*)))
  (when (< index *forge-about-index*)
    (decf *forge-about-index*))
  (forge-changed))

(defun next-in (list item)
  (or (second (member item list)) (first list)))

(defun unknown-phrase (things)
  "THINGS, keywords, as \"frost and shock\"."
  (format NIL "~{~(~a~)~#[~; and ~:;, ~]~}" things))

(defun forge-cycle-kind (index &optional (player *player*))
  "The next kind PLAYER knows that this draft can hold; with no other, the note says which
glyphs would teach more."
  (let* ((effect (nth index (draft-effects *forge-draft*)))
         (kinds (draft-kinds *forge-draft* player))
         (kind (next-in kinds (draft-kind effect)))
         (fresh (new-effect kind)))
    (setf *forge-about-index* index)
    (when (eq kind (draft-kind effect))
      (let* ((strikes (draft-strikes-p *forge-draft*))
             (missing (loop for (k) in *effect-kinds*
                            when (and (not (member k (known-effects player)))
                                      (if strikes (not (self-kind-p k)) (self-kind-p k)))
                              collect k)))
        (setf *forge-note*
              (format NIL "~:(~a~) is the only effect you know ~:[cast on yourself~;that strikes~]~@[: glyphs in the dungeon teach ~a~]."
                      kind strikes (and missing (unknown-phrase missing))))
        (forge-changed)
        (return-from forge-cycle-kind NIL)))
    (setf (draft-kind effect) kind
          (draft-magnitude effect) (draft-magnitude fresh)
          (draft-duration effect) (draft-duration fresh)
          (draft-element effect) (draft-element fresh))
    (clamp-effect effect player)
    (forge-changed)))

(defun forge-cycle-element (index &optional (player *player*))
  "The next element PLAYER knows; with no other, the note says which glyphs would teach more."
  (let ((effect (nth index (draft-effects *forge-draft*))))
    (setf *forge-about-index* index)
    (when (eq :damage (draft-kind effect))
      (let ((next (next-in (known-elements player) (draft-element effect))))
        (if (eq next (draft-element effect))
            (setf *forge-note*
                  (format NIL "~:(~a~) is the only element you know: glyphs in the dungeon teach ~a."
                          next (unknown-phrase (remove-if (lambda (e) (member e (known-effects player)))
                                                          *forge-elements*))))
            (setf (draft-element effect) next
                  *forge-note* NIL)))
      (forge-changed))))

(defun forge-set-kind (index kind &optional (player *player*))
  "Turn the draft's effect INDEX into KIND; one PLAYER doesn't know only leaves a note of what
teaches it."
  (let ((effect (nth index (draft-effects *forge-draft*))))
    (setf *forge-about-index* index)
    (cond ((not (member kind (known-kinds player)))
           (setf *forge-note* (format NIL "You don't know ~(~a~) yet: glyphs teach it." kind)))
          ((not (eq kind (draft-kind effect)))
           (let ((fresh (new-effect kind)))
             (setf (draft-kind effect) kind
                   (draft-magnitude effect) (draft-magnitude fresh)
                   (draft-duration effect) (draft-duration fresh)
                   (draft-element effect) (draft-element fresh)
                   *forge-note* NIL)
             (clamp-effect effect player))))
    (forge-changed)))

(defun forge-set-element (index element &optional (player *player*))
  "Give the draft's damage effect INDEX ELEMENT; one PLAYER doesn't know only leaves a note."
  (let ((effect (nth index (draft-effects *forge-draft*))))
    (setf *forge-about-index* index)
    (when (eq :damage (draft-kind effect))
      (if (member element (known-elements player))
          (setf (draft-element effect) element
                *forge-note* NIL)
          (setf *forge-note* (format NIL "You don't know ~(~a~) yet: glyphs teach it." element))))
    (forge-changed)))

(defun forge-set-delivery (delivery &optional (player *player*))
  "Deliver the draft by DELIVERY; effects that can't land where it does become ones that can."
  (setf (draft-delivery *forge-draft*) delivery)
  (fit-effects *forge-draft* player)
  (forge-changed))

(defun forge-cycle-delivery (&optional (player *player*))
  "The next delivery; effects that can't land where it does become ones that can."
  (setf (draft-delivery *forge-draft*) (next-in *forge-deliveries* (draft-delivery *forge-draft*)))
  (fit-effects *forge-draft* player)
  (forge-changed))

(defun forge-make (&optional (player *player*))
  "Make the draft, for its dust: a new rune in the bag, on the first free key, or the plain
weapon's enchantment. The spell, or NIL (and the note says why) if it can't be made."
  (let* ((draft *forge-draft*)
         (sink *forge-sink*)
         (problem (and draft (draft-problem draft player))))
    (cond ((null draft) NIL)
          (problem
           ;; The greyed button's click: the note already says why, in red, unless an older
           ;; message covers it, which the remake clears.
           (play-sound :refused)
           (when *forge-note*
             (setf *forge-note* NIL)
             (forge-changed))
           NIL)
          (T
           (let* ((spell (draft-spell draft))
                  (cost (sink-dust sink spell)))
             (take-item player :dust cost)
             (remf *forge-drafts* sink)
             (if (weapon-sink-p sink)
                 (progn
                   (setf (sink-spell player sink) spell)
                   (forge-select sink player)
                   (setf *forge-note* (note-with-title (spell-title spell) "~a enchanted with ~a, for ~d dust."
                                                       (sink-title sink) :title cost)))
                 (multiple-value-bind (cell key) (give-rune player spell)
                   (forge-select (nth cell (inventory player)) player)
                   (setf *forge-note* (note-with-title (spell-title spell) "Made ~a for ~d dust: ~:[in the bag~;on key ~:*~d~]."
                                                       :title cost (and key (1+ key))))))
             spell)))))

(defun forge-destroy (&optional (player *player*))
  "Unweave the rune on the forge, or disenchant its weapon, for half its dust back. The first
call only arms it (*FORGE-ARMED*); a second does it."
  (let* ((sink *forge-sink*)
         (spell (sink-spell player sink))
         (weapon (weapon-sink-p sink)))
    (cond ((null spell) NIL)
          ((not (eq *forge-armed* sink))
           (setf *forge-armed* sink
                 *forge-note* NIL)
           (forge-changed))
          (T
           (let ((back (refund-dust (sink-dust sink spell)))
                 (title (spell-title spell)))
             (if weapon
                 (setf (sink-spell player sink) NIL)
                 (destroy-stack player sink))
             (give-item player :dust back)
             (forge-select (if weapon sink :new) player)
             (setf *forge-note* (note-with-title title "~:[Unweaved~;Disenchanted~] ~a: ~d dust back." weapon :title back))
             T)))))

(defun near-altar-p (player)
  "True if PLAYER stands at an altar: within *ALTAR-REACH* across of its middle, the feet within
*ALTAR-HEIGHT* of its top."
  (let ((feet (feet player)))
    (loop for top across *level-altars*
          thereis (and (< (+ (expt (- (vx top) (vx feet)) 2) (expt (- (vz top) (vz feet)) 2))
                          (expt *altar-reach* 2))
                       (< (abs (- (vy feet) (vy top))) *altar-height*)))))

;; E at an altar (INTERACT-TARGET, townsfolk.lisp) opens the forge.
(defmethod interactable-p ((thing (eql :altar))) T)
(defmethod interact ((thing (eql :altar)) player)
  (declare (ignore player))
  (open-forge))
(defmethod interact-label ((thing (eql :altar))) "Spellforge")

(defun open-forge ()
  (when (and (eq *game-state* :playing) *player*)
    (setf *game-state* :forge)
    (release-mouse *player*)
    (forge-tab *forge-tab*)))

(defun close-forge ()
  (when (eq *game-state* :forge)
    (setf *game-state* :playing)
    (when *player* (capture-mouse *player*))))

;;; The screen: the tabs, what the player holds down the left, the work on the right.

(defparameter *forge-row-height* 34)
(defparameter *forge-gap* 5 "UI units between the rows of a column.")
(defparameter *forge-tile-size* 46 "UI units across a tile: a delivery's, an effect kind's, an element's.")
(defparameter *forge-header-height* 80 "The rune's picture's row: its picture, name and cost.")
(defparameter *forge-hint-size* 17 "The hint's text's size (FORGE-HINT).")
(defparameter *forge-hint-lines* 3
  "Lines the hint row holds: a hint, or the draft's description, must fit them (FORGE-HINT-PROBLEMS).")
(defparameter *forge-selected-color* (chroma:color 0.30 0.22 0.07 0.95) "A selected choice's fill.")
(defparameter *forge-selected-border* (chroma:color 0.98 0.80 0.32) "A selected choice's border.")
(defparameter *forge-selected-text* (chroma:color 1.0 0.88 0.5) "A selected choice's label.")

;;; Pictures. Alloy draws a whole image, not a cell of a strip, so the icons are pictures of their
;;; own, cut from the HUD's strips (tools/split_icons.py).

(defun forge-icon-path (name)
  (data-path (format NIL "sprites/icons/single/~a.png" (or name "none"))))

(defun forge-image (renderer name)
  ;; Cached by path, as the splash is: each picture read once.
  (simple:request-image renderer (forge-icon-path name) :filtering :nearest))

(defun key-name (key) (string-downcase (string key)))

(defun rune-picture (spell)
  "SPELL's rune's picture as the names of its layers, back to front: its disc, its glyph and its
further effects' gems, NIL for a missing one; the same picture as the HUD's (RUNE-PICTURE-FRAMES,
sword.lisp). A tornado's is its icon alone."
  (let* ((effects (spell-effects spell))
         (look (key-name (spell-icon-key spell))))
    (if (and effects (member (spell-delivery spell) *rune-deliveries*))
        (list (format NIL "disc-~a-~a" (key-name (spell-delivery spell)) look)
              (format NIL "glyph-~a" look)
              (and (second effects) (format NIL "pip0-~a" (key-name (effect-mark-key (second effects)))))
              (and (third effects) (format NIL "pip1-~a" (key-name (effect-mark-key (third effects))))))
        (list look NIL NIL NIL))))

(defun weapon-picture (sink)
  "A weapon's picture: its icon alone, as the HUD shows it."
  (list (if (guard-sink-p sink) "ward" (key-name (sink-weapon sink))) NIL NIL NIL))

(defun sink-picture (player sink)
  "The picture of what SINK holds now: its draft's spell, its rune or enchantment, or a weapon's."
  (let* ((draft (and (eq sink *forge-sink*) *forge-draft*))
         (spell (if draft
                    (and (draft-effects draft) (not (weapon-sink-p sink)) (draft-spell draft))
                    (and (not (weapon-sink-p sink)) (sink-spell player sink)))))
    (cond (spell (rune-picture spell))
          ((weapon-sink-p sink) (weapon-picture sink))
          (T (list NIL NIL NIL NIL)))))

(defclass forge-picture (alloy:label)
  ((layers :initarg :layers :reader picture-layers
           :documentation "Its layers' icon names, back to front, four of them, NIL for none."))
  (:documentation "A rune's picture, or an item's, drawn as large as its cell lets it."))

(defmacro define-picture-realization (class &body other-shapes)
  "The realization of CLASS, whose element has PICTURE-LAYERS: OTHER-SHAPES, then its picture's
four layers inside BOUNDS-FORM."
  (let ((bounds (if (eq (first other-shapes) :bounds) (second other-shapes) '(alloy:margins)))
        (shapes (if (eq (first other-shapes) :bounds) (cddr other-shapes) other-shapes)))
    `(presentations:define-realization (presentations:default-look-and-feel ,class)
       ,@shapes
       ,@(loop for i below 4
               collect `((,(intern (format NIL "LAYER-~d" i) :keyword) simple:icon)
                         ,bounds
                         (forge-image alloy:renderer (nth ,i (picture-layers alloy:renderable)))
                         :sizing :fit :halign :middle :valign :middle)))))

(define-picture-realization forge-picture)

(defmethod presentations::compute-sizing-strategy ((renderer presentations:default-look-and-feel) (picture forge-picture))
  presentations::*fit-to-all-shapes*)

;;; Hints: what a control does, in a line or two under the work, while it has the focus (a hover
;;; gives it). They stand for the explanation box the forge had, which was always on and long.

(defclass hinted ()
  ((hint :initarg :hint :initform NIL :reader control-hint
         :documentation "Its hint, a string or a function of no arguments giving one, or NIL.")
   (hint-panel :initarg :hint-panel :initform NIL :reader hint-panel)))

(defun hint-text (control)
  (let ((hint (control-hint control)))
    (if (functionp hint) (funcall hint) hint)))

(defmethod (setf alloy:focus) :after (value (control hinted))
  (when (and value (hint-panel control))
    (show-hint (hint-panel control) (hint-text control) control)))

;; The pointer on a control shows its hint, and left by it the control whose hint shows gives the
;; row back to the spell's description. Not by focus alone: a control the pointer comes back to
;; still has the focus, so its hint came back only when it was pressed.
(defmethod (setf alloy:hovered-p) :after (value (control hinted))
  (let ((panel (hint-panel control)))
    (when panel
      (cond (value (show-hint panel (hint-text control) control))
            ((eq control (hint-owner panel)) (show-description panel))))))

(defun show-hint (panel text &optional owner)
  "Show TEXT in PANEL's hint row: OWNER's hint, or with none the draft's description. A new label
each time the text changes: Alloy keeps a wrapped label's first size and place when its text
changes, so a two-line hint after a one-line one was drawn over the row above, and a short one
after a long one sat low."
  (let ((text (or text "")))
    (setf (hint-owner panel) owner)
    (unless (string= text (alloy:value (forge-hint-data panel)))
      (setf (alloy:value (forge-hint-data panel)) text)
      (let ((row (hint-row panel)))
        (when row
          (when (hint-widget panel)
            (alloy:leave (hint-widget panel) row))
          (let ((label (alloy:represent-with 'forge-hint (make-instance 'alloy:value-data :value text))))
            (alloy:enter label row :row 0 :col 0)
            (setf (hint-widget panel) label)))))))

(defun show-description (panel)
  "Show the draft's description in PANEL's hint row: what nothing hovered shows."
  (show-hint panel (if *forge-draft* (draft-description *forge-draft*) "")))

;;; Blame: the part of a draft that keeps it from the tier below (TIER-FAULT's second value) shows
;;; in its tier's colour.

(defvar *forge-blame* NIL "What the draft on the forge is blamed for (TIER-REASON's second value).")

(defclass blamable ()
  ((blame-key :initarg :blame-key :initform NIL :reader blame-key
              :documentation "What it stands for: :DELIVERY, :POWER, or (DIAL INDEX).")
   (shown-blame :initform NIL :accessor shown-blame)))

(defun blamed-p (control)
  (and (blame-key control) (equal (blame-key control) *forge-blame*)))

(defun blame-color ()
  (let ((rgb (getf *tier-colors* (if *forge-draft*
                                     (and (draft-effects *forge-draft*) (spell-tier (draft-spell *forge-draft*)))
                                     :mana))))
    (if rgb (apply #'chroma:color rgb) *forge-selected-border*)))

;;; Buttons, tiles and dials.

(defparameter *forge-locked-veil* (chroma:color 0.06 0.05 0.05 0.7) "Over the icon of a tile not known yet.")

(defclass forge-choice (menu-button)
  ((selected :initarg :selected :initform NIL :reader selected-p))
  (:documentation "A button for one of a set (a tab, a rune, a weapon): the one chosen has a gold
border, a warm fill and a gold label, apart from the hover's orange."))

(presentations:define-realization (presentations:default-look-and-feel forge-choice)
  ((:background simple:rectangle)
   (alloy:margins)
   :pattern *menu-button-color*)
  ((:border simple:rectangle)
   (alloy:margins)
   :line-width (alloy:un 2)
   :pattern *menu-border-color*)
  ((:label simple:text)
   (alloy:margins 1)
   alloy:text
   :pattern *menu-text-color*
   :size (alloy:un 20)
   :halign :middle :valign :middle))

(defun choice-fill (button)
  (cond ((or (alloy:focus button) (alloy:hovered-p button)) *menu-button-hover-color*)
        ((selected-p button) *forge-selected-color*)
        (T *menu-button-color*)))

(defun choice-border (button)
  (cond ((and (typep button 'blamable) (blamed-p button)) (blame-color))
        ((selected-p button) *forge-selected-border*)
        (T *menu-border-color*)))

(defun choice-border-width (button)
  (alloy:un (if (or (selected-p button) (and (typep button 'blamable) (blamed-p button))) 3 2)))

(presentations:define-update (presentations:default-look-and-feel forge-choice)
  (:background :pattern (choice-fill alloy:renderable))
  (:border
   :pattern (choice-border alloy:renderable)
   :line-width (choice-border-width alloy:renderable)
   :hidden-p NIL)
  (:label
   :text alloy:text
   :pattern (if (selected-p alloy:renderable) *forge-selected-text* *menu-text-color*)))

(defclass forge-picture-choice (forge-choice)
  ((layers :initarg :layers :reader picture-layers))
  (:documentation "A choice with a picture at its left, its label beside it: a rune, a weapon."))

(define-picture-realization forge-picture-choice
  :bounds (alloy:extent (alloy:un 3) (alloy:un 2) (alloy:un 40) (alloy:ph 0.9))
  ((:background simple:rectangle)
   (alloy:margins)
   :pattern *menu-button-color*)
  ((:border simple:rectangle)
   (alloy:margins)
   :line-width (alloy:un 2)
   :pattern *menu-border-color*)
  ((:label simple:text)
   (alloy:margins 48 1 4 1)
   alloy:text
   :pattern *menu-text-color*
   :size (alloy:un 20)
   :halign :start :valign :middle))

(presentations:define-update (presentations:default-look-and-feel forge-picture-choice)
  (:background :pattern (choice-fill alloy:renderable))
  (:border
   :pattern (choice-border alloy:renderable)
   :line-width (choice-border-width alloy:renderable)
   :hidden-p NIL)
  (:label
   :text alloy:text
   :pattern (if (selected-p alloy:renderable) *forge-selected-text* *menu-text-color*)))

(defclass forge-tile (hinted blamable forge-choice)
  ((icon :initarg :icon :reader tile-icon :documentation "Its icon's name.")
   (locked :initarg :locked :initform NIL :reader locked-p
           :documentation "True for an effect or element the player doesn't know yet: veiled."))
  (:documentation "A square button showing an icon: a delivery, an effect kind, an element."))

(presentations:define-realization (presentations:default-look-and-feel forge-tile)
  ((:background simple:rectangle)
   (alloy:margins)
   :pattern *menu-button-color*)
  ((:icon simple:icon)
   (alloy:margins 3)
   (forge-image alloy:renderer (tile-icon alloy:renderable))
   :sizing :fit :halign :middle :valign :middle)
  ((:veil simple:rectangle)
   (alloy:margins 2)
   :pattern *forge-locked-veil*)
  ((:border simple:rectangle)
   (alloy:margins)
   :line-width (alloy:un 2)
   :pattern *menu-border-color*))

(presentations:define-update (presentations:default-look-and-feel forge-tile)
  (:background :pattern (choice-fill alloy:renderable))
  (:veil :hidden-p (not (locked-p alloy:renderable)))
  (:border
   ;; The chosen tile's border is the brighter gold of a chosen choice's label: an icon covers
   ;; most of its fill, so the border alone has to show it.
   :pattern (if (and (selected-p alloy:renderable) (not (blamed-p alloy:renderable)))
                *forge-selected-text*
                (choice-border alloy:renderable))
   :line-width (choice-border-width alloy:renderable)
   :hidden-p NIL))

(defmethod presentations::compute-sizing-strategy ((renderer presentations:default-look-and-feel) (tile forge-tile))
  presentations::*fit-to-all-shapes*)

(defclass forge-hinted-button (hinted menu-button) ()
  (:documentation "A button with a hint: Add an effect."))

(defclass forge-slider (menu-slider)
  ((describe :initarg :describe :reader slider-describe
             :documentation "A function of the value giving the text at the slider's right."))
  (:documentation "A MENU-SLIDER over any range, its value written as DESCRIBE writes it."))

(presentations:define-realization (presentations:default-look-and-feel forge-slider)
  ((:background simple:rectangle)
   (alloy:margins)
   :pattern *menu-button-color*)
  ((:fill simple:rectangle)
   (alloy:extent 0 0 0 (alloy:ph))
   :pattern *menu-slider-fill-color*)
  ((:border simple:rectangle)
   (alloy:margins)
   :line-width (alloy:un 2)
   :pattern *menu-border-color*)
  ((:label simple:text)
   (alloy:margins 10 1 1 1)
   (alloy:text alloy:renderable)
   :pattern *menu-text-color*
   :size (alloy:un 17)
   :halign :start :valign :middle)
  ((:value simple:text)
   (alloy:margins 1 1 10 1)
   ""
   :pattern *menu-text-color*
   :size (alloy:un 17)
   :halign :end :valign :middle))

(presentations:define-update (presentations:default-look-and-feel forge-slider)
  (:background
   :pattern (if (or alloy:focus alloy:hovered-p) *menu-button-hover-color* *menu-button-color*))
  (:fill
   :bounds (alloy:extent 0 0 (alloy:pw (alloy:slider-unit alloy:renderable)) (alloy:ph))
   :pattern *menu-slider-fill-color*)
  (:border
   :pattern *menu-border-color*
   :hidden-p NIL)
  (:label
   :text (alloy:text alloy:renderable)
   :pattern *menu-text-color*)
  (:value
   :text (funcall (slider-describe alloy:renderable) (alloy:value alloy:renderable))
   :pattern *menu-text-color*))

;;; An effect's controls: given the focus, each shows its hint and marks its effect as the one in
;;; hand (*FORGE-ABOUT-INDEX*).

(defclass effect-control (hinted)
  ((effect-index :initarg :effect-index :reader effect-index)
   (effect-panel :initarg :effect-panel :reader effect-panel)))

(defmethod (setf alloy:focus) :after (value (control effect-control))
  (when value
    (setf *forge-about-index* (effect-index control))))

(defclass forge-effect-tile (effect-control forge-tile) ()
  (:documentation "An effect's kind or element tile, or its Remove."))

(defclass forge-dial (effect-control blamable forge-slider) ()
  (:documentation "One of an effect's dials, drawn as a picture of what it measures: amount as
pips, time as a clock, area as a disc in the ring of its most."))

(defparameter *dial-on-color* (chroma:color 0.98 0.80 0.32) "A dial's filled part.")
(defparameter *dial-off-color* (chroma:color 0.27 0.22 0.17 0.95) "A dial's empty part.")
(defparameter *dial-pips* 10 "Pips an amount dial has: FORGE-PIPS-DIAL's realization draws 10.")

(defun dial-border (dial)
  (if (blamed-p dial) (blame-color) *menu-border-color*))

(defclass forge-pips-dial (forge-dial) ())
(defclass forge-clock-dial (forge-dial) ())
(defclass forge-ring-dial (forge-dial) ())

(defmacro define-dial-realization (class &body picture)
  "A dial of CLASS: filled from the left as far as its value across its whole width, as the menu's
sliders are, since a click or drag anywhere on it sets it; PICTURE's shapes (each a realization
and its update) over the fill, and its value at the right."
  `(progn
     (presentations:define-realization (presentations:default-look-and-feel ,class)
       ((:background simple:rectangle)
        (alloy:margins)
        :pattern *menu-button-color*)
       ((:fill simple:rectangle)
        (alloy:extent 0 0 0 (alloy:ph))
        :pattern *menu-slider-fill-color*)
       ,@(mapcar #'first picture)
       ((:border simple:rectangle)
        (alloy:margins)
        :line-width (alloy:un 2)
        :pattern *menu-border-color*)
       ((:value simple:text)
        (alloy:margins 1 1 10 1)
        ""
        :pattern *menu-text-color*
        :size (alloy:un 18)
        :halign :end :valign :middle))
     (presentations:define-update (presentations:default-look-and-feel ,class)
       (:background
        :pattern (if (or alloy:focus alloy:hovered-p) *menu-button-hover-color* *menu-button-color*))
       (:fill
        :bounds (alloy:extent 0 0 (alloy:pw (alloy:slider-unit alloy:renderable)) (alloy:ph))
        :pattern *menu-slider-fill-color*)
       ,@(remove NIL (mapcar #'second picture))
       (:border
        :pattern (dial-border alloy:renderable)
        :line-width (alloy:un (if (blamed-p alloy:renderable) 3 2))
        :hidden-p NIL)
       (:value
        :text (funcall (slider-describe alloy:renderable) (alloy:value alloy:renderable))
        :pattern *menu-text-color*))))

(macrolet ((pips ()
             `(define-dial-realization forge-pips-dial
                ,@(loop for i below 10 ; *DIAL-PIPS*, known as the macro expands
                        for name = (intern (format NIL "PIP-~d" i) :keyword)
                        collect `(((,name simple:rectangle)
                                   (alloy:extent (alloy:pw ,(+ 0.04 (* i 0.05))) (alloy:ph 0.28)
                                                 (alloy:pw 0.036) (alloy:ph 0.44))
                                   :pattern *dial-off-color*)
                                  (,name
                                   :pattern (if (< ,i (ceiling (* *dial-pips* (alloy:slider-unit alloy:renderable)) 1))
                                                *dial-on-color* *dial-off-color*)))))))
  (pips))

(define-dial-realization forge-clock-dial
  (((:face simple:ellipse)
    (alloy:extent (alloy:un 10) (alloy:un 5) (alloy:un 24) (alloy:un 24))
    :pattern *dial-off-color*))
  (((:hand simple:ellipse)
    (alloy:extent (alloy:un 10) (alloy:un 5) (alloy:un 24) (alloy:un 24))
    :pattern *dial-on-color*)
   (:hand
    :start-angle (float (- (/ pi 2) (* 2 pi (alloy:slider-unit alloy:renderable))) 0f0)
    :end-angle (float (/ pi 2) 0f0)
    :hidden-p (<= (alloy:value alloy:renderable) 0))))

(defclass forge-still-dial (alloy:label) ()
  (:documentation "Where an instant kind's time dial would be: the dial's box and empty clock with
\"at once\" where its value would be, so the times line up down the cards. Nothing to set."))

(presentations:define-realization (presentations:default-look-and-feel forge-still-dial)
  ((:background simple:rectangle)
   (alloy:margins)
   :pattern *menu-button-color*)
  ((:face simple:ellipse)
   (alloy:extent (alloy:un 10) (alloy:un 5) (alloy:un 24) (alloy:un 24))
   :pattern *dial-off-color*)
  ((:border simple:rectangle)
   (alloy:margins)
   :line-width (alloy:un 2)
   :pattern *menu-border-color*)
  ((:value simple:text)
   (alloy:margins 1 1 10 1)
   alloy:text
   :pattern *menu-text-color*
   :size (alloy:un 18)
   :halign :end :valign :middle))

(presentations:define-update (presentations:default-look-and-feel forge-still-dial)
  (:background :pattern *menu-button-color*)
  (:border :pattern *menu-border-color* :line-width (alloy:un 2) :hidden-p NIL)
  (:value :text alloy:text :pattern *menu-text-color*))

(define-dial-realization forge-ring-dial
  (((:most simple:ellipse)
    (alloy:extent (alloy:un 10) (alloy:un 5) (alloy:un 24) (alloy:un 24))
    :line-width (alloy:un 2)
    :pattern *menu-border-color*))
  (((:disc simple:ellipse)
    (alloy:extent (alloy:un 22) (alloy:un 17) (alloy:un 0) (alloy:un 0))
    :pattern *dial-on-color*)
   (:disc
    :bounds (let ((r (max 2.0 (* 12 (alloy:slider-unit alloy:renderable)))))
              (alloy:extent (alloy:un (- 22 r)) (alloy:un (- 17 r)) (alloy:un (* 2 r)) (alloy:un (* 2 r))))
    :hidden-p (<= (alloy:value alloy:renderable) 0))))

;;; The draft's power and tier: a gauge, Free, Stamina and Mana, and a needle where it falls; for a
;;; weapon, the mana a blow against the most it may take.

(defparameter *gauge-zones* '((:free 0.0 0.2) (:stamina 0.2 0.45) (:mana 0.45 1.0))
  "Each tier's share of the gauge, from its left.")
(defparameter *gauge-top-power* 160 "Power at the gauge's right end.")

(defclass forge-gauge (hinted blamable menu-focusable alloy:button)
  ((tier :initform :free :accessor gauge-tier :documentation "Its tier, or :ENCHANT for a weapon's.")
   (position :initform 0.0 :accessor gauge-position :documentation "Where its needle is, 0 to 1."))
  (:documentation "The draft's power against the tiers' limits."))

(defun power-gauge-position (tier power delivery)
  "Where POWER of a spell of TIER falls on the gauge, 0 to 1: within its tier's zone, by how far
it is between the tier's limits."
  (let ((free *free-max-power*)
        (stamina (if (eq delivery :beam) *stamina-max-beam-power* *stamina-max-power*)))
    (destructuring-bind (lo hi) (rest (assoc tier *gauge-zones*))
      (flet ((within (a b) (+ lo (* (- hi lo) (max 0.0 (min 1.0 (/ (- power a) (max 1 (- b a)))))))))
        (ecase tier
          (:free (within 0 free))
          (:stamina (within free stamina))
          (:mana (within stamina *gauge-top-power*)))))))

(defun zone-color (tier &optional (k 1.0))
  (destructuring-bind (r g b) (or (getf *tier-colors* tier) '(0.84 0.78 0.63))
    (chroma:color (* k r) (* k g) (* k b) 0.95)))

(defparameter *gauge-bar* '(0.62 0.3) "The gauge's bar's bottom and height, as shares of its row.")

(defmacro gauge-extent (from to)
  "The extent of the gauge's bar from share FROM of its width to share TO."
  `(alloy:extent (alloy:pw ,from) (alloy:ph (first *gauge-bar*)) (alloy:pw (max 0.0 (- ,to ,from))) (alloy:ph (second *gauge-bar*))))

(defun zone-fill (gauge tier)
  "How far GAUGE's needle fills TIER's zone, as (FROM TO) shares of its width."
  (destructuring-bind (lo hi) (rest (assoc tier *gauge-zones*))
    (let ((pos (gauge-position gauge)))
      (if (eq (gauge-tier gauge) :enchant)
          (if (eq tier :mana) (list 0.0 pos) (list 0.0 0.0))
          (list lo (max lo (min hi pos)))))))

(presentations:define-realization (presentations:default-look-and-feel forge-gauge)
  ((:free simple:rectangle) (gauge-extent 0.0 0.2) :pattern (zone-color :free 0.35))
  ((:stamina simple:rectangle) (gauge-extent 0.2 0.45) :pattern (zone-color :stamina 0.35))
  ((:mana simple:rectangle) (gauge-extent 0.45 1.0) :pattern (zone-color :mana 0.35))
  ((:free-fill simple:rectangle) (gauge-extent 0.0 0.0) :pattern (zone-color :free))
  ((:stamina-fill simple:rectangle) (gauge-extent 0.2 0.2) :pattern (zone-color :stamina))
  ((:mana-fill simple:rectangle) (gauge-extent 0.45 0.45) :pattern (zone-color :mana))
  ((:needle simple:rectangle)
   (alloy:extent 0 (alloy:ph 0.5) (alloy:un 3) (alloy:ph 0.5))
   :pattern *menu-text-color*)
  ((:border simple:rectangle)
   (gauge-extent 0.0 1.0)
   :line-width (alloy:un 1)
   :pattern *menu-border-color*)
  ((:free-label simple:text)
   (alloy:extent (alloy:un 2) 0 (alloy:pw 0.2) (alloy:ph 0.6))
   "Free"
   :pattern (zone-color :free 0.9) :size (alloy:un 15) :halign :start :valign :middle)
  ((:stamina-label simple:text)
   (alloy:extent (alloy:pw 0.205) 0 (alloy:pw 0.25) (alloy:ph 0.6))
   "Stamina"
   :pattern (zone-color :stamina 0.9) :size (alloy:un 15) :halign :start :valign :middle)
  ((:mana-label simple:text)
   (alloy:extent (alloy:pw 0.455) 0 (alloy:pw 0.54) (alloy:ph 0.6))
   "Mana"
   :pattern (zone-color :mana 0.9) :size (alloy:un 15) :halign :start :valign :middle))

(presentations:define-update (presentations:default-look-and-feel forge-gauge)
  (:free :hidden-p (eq (gauge-tier alloy:renderable) :enchant))
  (:stamina :hidden-p (eq (gauge-tier alloy:renderable) :enchant))
  (:mana :bounds (if (eq (gauge-tier alloy:renderable) :enchant) (gauge-extent 0.0 1.0) (gauge-extent 0.45 1.0)))
  (:free-fill :bounds (destructuring-bind (a b) (zone-fill alloy:renderable :free) (gauge-extent a b)))
  (:stamina-fill :bounds (destructuring-bind (a b) (zone-fill alloy:renderable :stamina) (gauge-extent a b)))
  (:mana-fill :bounds (destructuring-bind (a b) (zone-fill alloy:renderable :mana) (gauge-extent a b)))
  (:needle
   :bounds (alloy:extent (alloy:pw (gauge-position alloy:renderable)) (alloy:ph 0.5) (alloy:un 3) (alloy:ph 0.5)))
  (:border
   :pattern (if (blamed-p alloy:renderable) (blame-color) *menu-border-color*)
   :line-width (alloy:un (if (blamed-p alloy:renderable) 2 1))
   :hidden-p NIL)
  (:free-label :text (if (eq (gauge-tier alloy:renderable) :enchant) "Mana per blow" "Free")
               ;; A weapon's gauge has one zone, so its label has half the row.
               :bounds (alloy:extent (alloy:un 2) 0 (alloy:pw (if (eq (gauge-tier alloy:renderable) :enchant) 0.5 0.2)) (alloy:ph 0.6)))
  (:stamina-label :hidden-p (eq (gauge-tier alloy:renderable) :enchant))
  (:mana-label :text (if (eq (gauge-tier alloy:renderable) :enchant)
                         (format NIL "at most ~d" *max-enchant-cost*)
                         "Mana")
               :halign (if (eq (gauge-tier alloy:renderable) :enchant) :end :start)))

(defmethod presentations::compute-sizing-strategy ((renderer presentations:default-look-and-feel) (gauge forge-gauge))
  presentations::*fit-to-all-shapes*)

;;; The cost: a gem in its tier's colour, what a cast takes, and the dust to make it.

(defclass forge-cost (alloy:label)
  ((tier :initform :free :accessor cost-tier)
   (dust :initform "" :accessor cost-dust)))

(defparameter *dust-chip* '(440 112)
  "Where the dust it costs is drawn in the cost row, in UI units from its left, and how wide: a chip
with a dark back and a border, the dust's icon and its number centred in the row.")

(presentations:define-realization (presentations:default-look-and-feel forge-cost)
  ((:gem simple:ellipse)
   (alloy:extent (alloy:un 2) (alloy:un 9) (alloy:un 16) (alloy:un 16))
   :pattern (zone-color :free))
  ((:label simple:text)
   ;; As far as the dust chip, less a gap: "2058 of 999 MP per second" needs 347.
   (alloy:extent (alloy:un 26) 0 (alloy:un (- (first *dust-chip*) 34)) (alloy:ph))
   alloy:text
   :pattern *menu-text-color* :size (alloy:un 19) :halign :start :valign :middle)
  ((:dust-back simple:rectangle)
   (alloy:extent (alloy:un (first *dust-chip*)) (alloy:un 3) (alloy:un (second *dust-chip*)) (alloy:un 28))
   :pattern *menu-button-color*)
  ((:dust-border simple:rectangle)
   (alloy:extent (alloy:un (first *dust-chip*)) (alloy:un 3) (alloy:un (second *dust-chip*)) (alloy:un 28))
   :line-width (alloy:un 2)
   :pattern *menu-border-color*)
  ((:dust-icon simple:icon)
   ;; The pile lies in its picture's lower half: raised so it, not the picture, is centred.
   (alloy:extent (alloy:un (+ (first *dust-chip*) 5)) (alloy:un 10) (alloy:un 24) (alloy:un 24))
   (forge-image alloy:renderer "dust")
   :sizing :fit :halign :middle :valign :middle)
  ((:dust simple:text)
   (alloy:extent (alloy:un (+ (first *dust-chip*) 34)) 0 (alloy:un (- (second *dust-chip*) 38)) (alloy:ph))
   ""
   :pattern *menu-text-color* :size (alloy:un 19) :halign :end :valign :middle))

(presentations:define-update (presentations:default-look-and-feel forge-cost)
  (:gem :pattern (zone-color (cost-tier alloy:renderable))
        :hidden-p (string= "" (alloy:text alloy:renderable)))
  (:label :text alloy:text)
  (:dust-back :hidden-p (string= "" (cost-dust alloy:renderable)))
  (:dust-border :hidden-p (string= "" (cost-dust alloy:renderable)))
  (:dust-icon :hidden-p (string= "" (cost-dust alloy:renderable)))
  (:dust :text (cost-dust alloy:renderable)))

(defmethod presentations::compute-sizing-strategy ((renderer presentations:default-look-and-feel) (cost forge-cost))
  presentations::*fit-to-all-shapes*)

;;; Text rows: the name, the hint, the note.

(defclass forge-name (alloy:label) ())

(presentations:define-realization (presentations:default-look-and-feel forge-name)
  ((:label simple:text)
   (alloy:margins 2 0 2 0)
   alloy:text
   :pattern *menu-text-color* :size (alloy:un 26) :halign :start :valign :middle))

(presentations:define-update (presentations:default-look-and-feel forge-name)
  (:label :text alloy:text :pattern *menu-text-color*))

(defmethod presentations::compute-sizing-strategy ((renderer presentations:default-look-and-feel) (name forge-name))
  presentations::*fit-to-all-shapes*)

(defclass forge-note (alloy:label) ()
  (:documentation "Text that wraps within its row, which is as many lines tall as it needs."))

(presentations:define-realization (presentations:default-look-and-feel forge-note)
  ((:label simple:text)
   (alloy:margins 4 2 4 2)
   alloy:text
   :pattern *menu-text-color*
   :size (alloy:un *forge-note-size*)
   :wrap T
   :halign :start :valign :middle))

(presentations:define-update (presentations:default-look-and-feel forge-note)
  (:label
   :text alloy:text
   :pattern *menu-text-color*))

(defmethod presentations::compute-sizing-strategy ((renderer presentations:default-look-and-feel) (note forge-note))
  presentations::*fit-to-all-shapes*)

(defparameter *forge-hint-color* (chroma:color 0.78 0.74 0.66) "The hint's text.")

(defclass forge-hint (forge-note) ()
  (:documentation "The hint row: what the control in hand does, in small text."))

(presentations:define-realization (presentations:default-look-and-feel forge-hint)
  ((:label simple:text)
   (alloy:margins 6 0 4 0)
   alloy:text
   :pattern *forge-hint-color*
   :size (alloy:un *forge-hint-size*)
   :wrap T
   :halign :start :valign :top))

(presentations:define-update (presentations:default-look-and-feel forge-hint)
  (:label :text alloy:text :pattern *forge-hint-color*))

(defparameter *forge-warning-color* (chroma:color 0.95 0.45 0.32) "The note's text while it says why a draft can't be made.")
(defparameter *forge-blocked-text* (chroma:color 0.52 0.48 0.42) "The Make button's label while the draft can't be made.")
(defparameter *forge-blocked-border* (chroma:color 0.34 0.28 0.20) "Its border then.")
(defparameter *forge-blocked-focus* (chroma:color 0.20 0.17 0.14 0.95)
  "Its fill then, hovered or focused: a lift too faint to read as clickable.")

(defclass forge-status-note (forge-note)
  ((warns :initarg :warns :initform NIL :accessor warns-p))
  (:documentation "The note under the work: in *FORGE-WARNING-COLOR* while it says why the draft
can't be made."))

(presentations:define-update (presentations:default-look-and-feel forge-status-note)
  (:label
   :text alloy:text
   :pattern (if (warns-p alloy:renderable) *forge-warning-color* *menu-text-color*)))

(defclass forge-make-button (menu-button)
  ((blocked :initarg :blocked :initform NIL :accessor blocked-p))
  (:documentation "Make the spell or Enchant it: greyed while the draft can't be made. A click
then only refuses (FORGE-MAKE)."))

(presentations:define-update (presentations:default-look-and-feel forge-make-button)
  (:background
   :pattern (let ((lit (or alloy:focus alloy:hovered-p)))
              (cond ((not (blocked-p alloy:renderable))
                     (if lit *menu-button-hover-color* *menu-button-color*))
                    (lit *forge-blocked-focus*)
                    (T *menu-button-color*))))
  (:border
   :pattern (if (blocked-p alloy:renderable) *forge-blocked-border* *menu-border-color*)
   :hidden-p NIL)
  (:label
   :text alloy:text
   :pattern (if (blocked-p alloy:renderable) *forge-blocked-text* *menu-text-color*)))

;;; The panel.

(defclass forge-panel (menu-panel)
  ((revision :initform *forge-revision* :reader panel-revision)
   (name :initform (make-instance 'alloy:value-data :value "") :reader forge-name-data
         :documentation "The draft's or spell's name: a dial may change it.")
   (hint-owner :initform NIL :accessor hint-owner
               :documentation "The control whose hint the hint row shows, or NIL for the description.")
   (hint-row :initform NIL :accessor hint-row :documentation "The hint row's layout.")
   (hint-widget :initform NIL :accessor hint-widget :documentation "The label in it now.")
   (hint :initform (make-instance 'alloy:value-data :value "") :reader forge-hint-data
         :documentation "The hint of the control in hand.")
   (hints :initform () :accessor panel-hints
          :documentation "Every control with a hint, for FORGE-HINT-PROBLEMS.")
   (note :initform (make-instance 'alloy:value-data :value "") :reader note
         :documentation "*FORGE-NOTE*, an armed Unweave's question, or why the draft can't be made.")
   (note-widget :initform NIL :accessor note-widget
                :documentation "The note's FORGE-STATUS-NOTE, which turns red with a problem.")
   (cost-widget :initform NIL :accessor cost-widget)
   (gauge-widget :initform NIL :accessor gauge-widget)
   (delivery-data :initform (make-instance 'alloy:value-data :value "") :reader delivery-data
                  :documentation "The line under the delivery tiles: a nova's reach, which a dial changes.")
   (blamables :initform () :accessor panel-blamables
              :documentation "The controls that show the blame, redrawn when it moves.")
   (make-button :initform NIL :accessor make-button
                :documentation "The draft's FORGE-MAKE-BUTTON, greyed while it can't be made.")))

(defmethod panel-title ((panel forge-panel)) "Spellforge")
(defmethod panel-buttons ((panel forge-panel)) ())
(defmethod panel-stale-p ((panel forge-panel))
  (/= (panel-revision panel) *forge-revision*))

(defun forge-note-text ()
  "The note's text, and whether it is why the draft can't be made."
  (let ((problem (and *forge-draft* (draft-problem *forge-draft*))))
    (cond (*forge-note* (values *forge-note* NIL))
          (*forge-armed*
           (values (note-with-title (spell-title (sink-spell *player* *forge-armed*))
                                    "~:[Unweave~;Disenchant~] ~a? Click again to do it."
                                    (weapon-sink-p *forge-armed*) :title)
                   NIL))
          (problem (values (fit-to-width problem (forge-note-width) *forge-note-size*) T))
          (T (values "" NIL)))))

(defun note-with-title (title control &rest args)
  "CONTROL formatted with ARGS, :TITLE among them standing for TITLE, a spell's name, cut short
with an ellipsis as far as the note keeps to one line."
  (flet ((note (title) (apply #'format NIL control (substitute title :title args))))
    (let* ((width (forge-note-width))
           (room (- width (menu-text-width (note "") *forge-note-size*))))
      (fit-to-width (note (fit-to-width title room *forge-note-size*)) width *forge-note-size*))))

(defun status-lines (draft)
  "Lines the note under the work needs: one, since every note is cut to one (FORGE-NOTE-TEXT)."
  (declare (ignore draft))
  (max 1 (note-lines (forge-note-text))))

(defun shown-spell (player)
  "The spell the forge shows: its draft's, or the rune's or enchantment it only shows; NIL for a
draft with no effects."
  (let ((draft *forge-draft*))
    (if draft
        (and (draft-effects draft) (draft-spell draft))
        (sink-spell player *forge-sink*))))

(defun forge-shown-name (player)
  (let ((draft *forge-draft*))
    (cond ((and draft (draft-effects draft)) (draft-name draft))
          (draft (sink-title (draft-sink draft)))
          (T (spell-title (sink-spell player *forge-sink*))))))

(defun pool-cost-text (cost pool)
  "COST, a cast's or blow's, with the POOL it is paid from after it: \"51 MP per cast (999
available)\", or \"1200 MP/cast (999 available)\" where that wouldn't fit the cost row."
  (let ((text (format NIL "~a (~d available)" cost pool)))
    (if (<= (menu-text-width text 19) (- (first *dust-chip*) 34 4)) ; FORGE-COST's text and room
        text
        (substitute-string text " per " "/"))))

(defun forge-cost-parts (player)
  "What the cost row shows: its tier (or :ENCHANT), what a cast or blow takes, and the dust."
  (let ((spell (shown-spell player))
        (weapon (weapon-sink-p *forge-sink*)))
    (cond ((null spell) (values :free "" ""))
          (weapon (values :mana (pool-cost-text (format NIL "~d MP per blow" (enchant-cost spell)) (floor (mana player)))
                          (princ-to-string (enchant-dust spell))))
          (T (let ((tier (spell-tier spell)))
               (values tier
                       (case tier
                         ;; The pool beside it: the HUD's bars are hidden while the forge is open.
                         (:mana (pool-cost-text (spell-cost-text spell) (floor (mana player))))
                         (:stamina (pool-cost-text (spell-cost-text spell) (floor (max-stamina player))))
                         (T (spell-cost-text spell)))
                       (princ-to-string (spell-dust spell))))))))

(defun gauge-hint ()
  "The gauge's hint: the power and why it is of its tier, not the one below (the gauge shows the
tiers' limits)."
  (let ((spell (shown-spell *player*)))
    (cond ((null spell) "")
          ((weapon-sink-p *forge-sink*)
           (format NIL "Each blow that lands pays ~d mana, at most ~d." (enchant-cost spell) *max-enchant-cost*))
          ((tier-line spell) (format NIL "Power ~d. ~a." (spell-power spell) (tier-line spell)))
          (T (format NIL "Power ~d: free, cast as often as every ~,1f s." (spell-power spell) *free-cast-cooldown*)))))

(defun refresh-readout (panel)
  "Everything a dial changes: the name, the cost and gauge, the blame, the note and its colour,
and the Make button's greying."
  (let* ((player *player*)
         (spell (shown-spell player))
         (weapon (weapon-sink-p *forge-sink*)))
    (setf (alloy:value (forge-name-data panel)) (forge-shown-name player))
    (when (and *forge-draft* (null (hint-owner panel)))
      (show-description panel))
    (when (and *forge-draft* (not weapon))
      (setf (alloy:value (delivery-data panel)) (delivery-line *forge-draft*)))
    (setf *forge-blame* (and spell (not weapon) (nth-value 1 (tier-reason spell))))
    (let ((cost (cost-widget panel)))
      (when cost
        (multiple-value-bind (tier text dust) (forge-cost-parts player)
          (setf (cost-tier cost) tier (cost-dust cost) dust (alloy:value cost) text)
          (alloy:mark-for-render cost))))
    (let ((gauge (gauge-widget panel)))
      (when gauge
        (cond ((null spell) (setf (gauge-tier gauge) :free (gauge-position gauge) 0.0))
              (weapon (setf (gauge-tier gauge) :enchant
                            (gauge-position gauge) (min 1.0 (/ (enchant-cost spell) (float *max-enchant-cost*)))))
              (T (setf (gauge-tier gauge) (spell-tier spell)
                       (gauge-position gauge) (power-gauge-position (spell-tier spell) (spell-power spell) (spell-delivery spell)))))
        (alloy:mark-for-render gauge)))
    (dolist (control (panel-blamables panel))
      (let ((blamed (blamed-p control)))
        ;; The tier's colour may change with the same blame, so the blamed are redrawn every time.
        (when (or blamed (not (eq blamed (shown-blame control))))
          (setf (shown-blame control) blamed)
          (alloy:mark-for-render control)))))
  (multiple-value-bind (note warns) (forge-note-text)
    (setf (alloy:value (note panel)) note)
    (let ((widget (note-widget panel)))
      (when (and widget (not (eq warns (warns-p widget))))
        (setf (warns-p widget) warns)
        (alloy:mark-for-render widget))))
  (let ((draft *forge-draft*))
    (when draft
      (let ((button (make-button panel))
            (blocked (and (draft-problem draft) T)))
        (when (and button (not (eq blocked (blocked-p button))))
          (setf (blocked-p button) blocked)
          (alloy:mark-for-render button))))))

(defun explain-effect (panel index)
  "Make the draft's effect INDEX the one in hand and show its kind's hint."
  (setf *forge-about-index* index)
  (let ((effect (nth index (draft-effects *forge-draft*))))
    (when effect
      (show-hint panel (kind-hint (draft-kind effect)) effect)))
  (refresh-readout panel))

;;; The draft's description: what each effect does, a line each, shown while no control is hovered.

(defun en-range (low high)
  "LOW to HIGH as the dials write it, \"10-14\". A plain hyphen, not an en dash: Alloy may break a
line after an en dash, which split \"25-35%\" over two lines; never between a hyphen and a number."
  (if (= low high) (format NIL "~d" high) (format NIL "~d-~d" low high)))

(defun effect-target (effect delivery)
  "Who EFFECT, of a spell DELIVERY delivers, strikes, as words: \"targets within 1.5 m\", \"the
target hit\". A nova's reach is its own and the effect's area, as NOVA-STRIKE-BODY reckons it."
  (let ((area (draft-area effect)))
    (cond ((eq delivery :nova) (format NIL "targets within ~a m" (metres-text (+ *nova-radius* area))))
          ((< 0 area) (format NIL "targets within ~a m" (metres-text area)))
          (T (ecase delivery
               ((:projectile :seeker) "the target hit")
               (:beam "the target")
               (:touch "the touched target")
               (:weapon "the target struck")
               (:self "you"))))))

(defun effect-line (effect delivery &optional short)
  "What EFFECT, an effect draft of a spell DELIVERY delivers (:WEAPON for an enchantment), does,
as a sentence of its own: \"Slows targets within 1.5 m by 25-35% for 4 s.\" SHORT says it in
fewer words, for a line that won't fit otherwise. A beam strikes with its effects whole every
*BEAM-CAST-TIME* (BEAM-PULSE-SHARE), so its hurts say how often."
  (let* ((kind (draft-kind effect))
         (top (draft-magnitude effect))
         (range (en-range (max 1 (ceiling (* *magnitude-spread* top))) top))
         (time (draft-duration effect))
         (over-time (and (< 0 time) (eq :over-time (kind-property kind :timing))))
         (rate (if short "/s" " a second"))
         (every (if (eq delivery :beam) (format NIL " every ~a s" (seconds-number *beam-cast-time*)) ""))
         (target (unless (self-kind-p kind)
                   (let ((target (effect-target effect delivery)))
                     (if short (substitute-string target "targets " "all ") target)))))
    (ecase kind
      ;; A beam's burn is renewed by each strike, so it says no more than any burn does.
      (:damage (format NIL "~:[Deals ~;~]~a ~(~a~) damage~:[~2*~;~a for ~d s~]~a to ~a."
                       short range (or (draft-element effect) :fire) over-time rate time
                       (if over-time "" every) target))
      (:heal (format NIL "Heals you ~a~:[~2*~;~a for ~d s~]." range over-time rate time))
      (:knockback (format NIL "Knocks ~a back at ~a m/s~a." target range every))
      (:slow (format NIL "Slows ~a by ~a% for ~d s." target range time))
      (:drain (if short
                  (format NIL "Drains ~a~a from ~a~:[, half to you~;~]." range every target (eq delivery :beam))
                  (format NIL "Drains ~a health~a from ~a, half of it to you." range every target)))
      (:ward (format NIL "Wards off ~a damage for ~d s." range time))
      (:absorb (if short
                   "Turns projectiles into mana while held."
                   "Turns projectiles from in front into mana while you hold it.")))))

(defun substitute-string (text old new)
  "TEXT with its first OLD, if any, made NEW."
  (let ((at (search old text)))
    (if at (concatenate 'string (subseq text 0 at) new (subseq text (+ at (length old)))) text)))

(defun draft-description (draft)
  "DRAFT's effects, a line each: \"Deals 10-14 frost damage to targets within 6.5 m.\" A line too
long for the hint row's width is said in fewer words."
  (let ((delivery (if (weapon-sink-p (draft-sink draft)) :weapon (draft-delivery draft)))
        ;; Measured a little narrow: near the edge Alloy may break a line a word sooner.
        (width (* 0.92 (forge-hint-width))))
    (format NIL "~{~a~^~%~}"
            (loop for effect in (draft-effects draft)
                  for line = (effect-line effect delivery)
                  collect (if (<= (menu-text-width line *forge-hint-size*) width)
                              line
                              (effect-line effect delivery T))))))

(defun seconds-number (seconds)
  "SECONDS as few digits as say it: \"0.5\", \"2\"."
  (if (= seconds (round seconds)) (princ-to-string (round seconds)) (format NIL "~,1f" seconds)))

;;; Hints' text, from the parameters, so it stays true when they're tuned.

(defun plural-kind (kind)
  "KIND, a creature's class, as words for more than one: \"rime hags\", \"arc votaries\"."
  (let ((name (string-downcase (substitute #\Space #\- (string kind)))))
    (if (and (< 1 (length name)) (char= #\y (char name (1- (length name))))
             (not (find (char name (- (length name) 2)) "aeiou")))
        (concatenate 'string (subseq name 0 (1- (length name))) "ies")
        (concatenate 'string name "s"))))

(defun delivery-hint (delivery)
  (let ((scale (getf *delivery-cost-scales* delivery 1)))
    (format NIL "~a~:[~; Power ×~a.~]"
            (ecase delivery
              (:projectile "Projectile: flies where you aim and strikes what it meets.")
              (:seeker "Seeker: a projectile that turns after what you aim at.")
              (:beam (format NIL "Beam: held, striking what it reaches to ~d m ~d times a second."
                             (round *beam-range*) (round (/ 1 *beam-pulse*))))
              (:nova (format NIL "Nova: bursts around you, ~d m and each effect's area further, and spares you."
                             (round *nova-radius*)))
              (:touch "Touch: strikes what is in reach in front of you.")
              (:self "Self: cast on yourself, with heal, ward or absorb."))
            (/= scale 1) scale)))

(defun metres-text (metres)
  "METRES as the forge writes them: \"5\", \"6.5\"."
  (let ((m (/ (round (* 2 metres)) 2)))
    (if (integerp m) (format NIL "~d" m) (format NIL "~,1f" m))))

(defun draft-nova-reach (draft)
  "How far DRAFT's nova reaches round its caster: the nova's own reach and the most area any of its
effects has, as SPELL-NOVA-RADIUS and NOVA-STRIKE-BODY reckon it (spells.lisp)."
  (+ *nova-radius* (loop for effect in (draft-effects draft)
                         unless (self-kind-p (draft-kind effect))
                           maximize (draft-area effect))))

(defun delivery-line (draft)
  "The one line under the delivery tiles: a nova's says how far it reaches now, so a dial changes it."
  (ecase (draft-delivery draft)
    (:projectile "Projectile")
    (:seeker "Seeker: homes in")
    (:beam (format NIL "Beam: held, ~d m" (round *beam-range*)))
    (:nova (format NIL "Nova: around you, ~a m" (metres-text (draft-nova-reach draft))))
    (:touch "Touch: in reach")
    (:self "Self: on you")))

(defun kind-hint (kind)
  (ecase kind
    (:damage "Damage: hurts what it strikes, in its element.")
    (:heal "Heal: mends you, at once or that much a second for its time.")
    (:knockback "Knockback: throws what it strikes away; while it slides it can't walk or lunge at you.")
    (:slow (format NIL "Slow: what it strikes is slower for its time, never below ~d% of its speed."
                   (round (* 100 *slowest*))))
    (:drain "Drain: takes health and gives you half of it. No element, so nothing resists it.")
    (:ward "Ward: takes blows for you until that much is spent or its time runs out.")
    (:absorb "Absorb: held on stamina. Projectiles from in front are swallowed, their power becoming your mana.")))

(defun resist-phrase (element)
  "Who takes less of ELEMENT and who more, short: \"Resisted: rime hags 75%, skeleton warriors
50%. Weak: bloodroots +50%.\""
  (let ((entries (loop for template in (monster-templates)
                       for fraction = (getf (monster-resists template) element)
                       when fraction collect (cons (plural-kind (monster-kind template)) fraction))))
    (flet ((part (label entries sign)
             (when entries
               (format NIL "~a: ~{~a~^, ~}." label
                       (mapcar (lambda (e) (format NIL "~a ~:[~;+~]~d%" (car e) sign (round (* 100 (abs (cdr e))))))
                               (sort (copy-list entries) #'> :key (lambda (e) (abs (cdr e)))))))))
      (format NIL "~@[ ~a~]~@[ ~a~]"
              (part "Resisted" (remove-if-not #'plusp entries :key #'cdr) NIL)
              (part "Weak" (remove-if-not #'minusp entries :key #'cdr) T)))))

(defun element-hint (element)
  (concatenate 'string
               (ecase element
                 (:fire "Fire: plain damage, the cheapest.")
                 (:frost (format NIL "Frost: also chills, ~d% slower for ~d s." *frost-chill* (round *frost-chill-time*)))
                 (:shock (format NIL "Shock: +~d% to the pain roll." *shock-pain-bonus*)))
               (resist-phrase element)))

(defun locked-hint (thing)
  (format NIL "~:(~a~): not known yet. Glyphs in the dungeon teach it." thing))

(defun dial-hint (kind dial &optional delivery)
  (ecase dial
    (:amount (case kind
               (:slow "Slow: how much slower, in percent.")
               (:knockback "Amount: how hard it throws, in m/s.")
               (:ward "Amount: the damage it takes for you.")
               (:heal "Amount: health a cast, or a second over its time.")
               (T "Amount: what each strike does, rolled in this range; a second over its time.")))
    (:time (if (eq :over-time (kind-property kind :timing))
               "Time: none strikes at once; more strikes that much a second, with no flinch."
               "Time: how many seconds it lasts."))
    (:area (if (eq delivery :nova)
               (format NIL "Area: the nova reaches that much past its ~d m. Power grows with it." (round *nova-radius*))
               "Area: bursts over this radius, everything there in a clear line but you."))))

(defun forge-hint-problems (panel)
  "The hints PANEL's controls can show, and the draft's description as its dials are now, that are
longer than the hint row holds."
  (loop for text in (cons (and *forge-draft* (draft-description *forge-draft*))
                          (mapcar #'hint-text (panel-hints panel)))
        when (and text (< *forge-hint-lines* (note-lines text (forge-hint-width) *forge-hint-size*)))
          collect text))

(defun forge-hint-width ()
  "UI units a line of the hint has: its margins are 6 and 4."
  (- *forge-right-width* *forge-column-inset* 10))

;;; Layout.

(defvar *forge-column* NIL "The work's column while BUILD-PANEL fills it, whose rows are tallied.")
(defvar *forge-column-height* 0 "UI units the rows entered into *FORGE-COLUMN* take, gaps included.")

(defun tally-row (parent height)
  "Count a row HEIGHT tall entered into PARENT, if it is the work's column."
  (when (eq parent *forge-column*)
    (incf *forge-column-height* (+ height *forge-gap*))))

(defun forge-row (parent sizes &optional (height *forge-row-height*))
  "A row of cells SIZES wide in PARENT, HEIGHT tall, a grid to enter widgets into by :COL."
  (let ((row (make-instance 'alloy:grid-layout :col-sizes sizes :row-sizes (list height)
                                               :cell-margins (alloy:margins 3 0))))
    (alloy:enter row parent)
    (tally-row parent height)
    row))

;;; The work's column is always as tall as a draft with every effect it may have, so nothing in the
;;; panel moves when an effect is added or removed, the tab changed, or a rune looked at: the room
;;; the missing effects would take is a gap above the buttons (WORK-SPACER).

(defparameter *forge-section-gap* 14
  "Extra UI units between the deliveries (or the weapon) and the first effect's card, so the two
read as apart.")

(defparameter *forge-card-gap* 7
  "UI units between one effect's card and the next, its row's gap included, so each reads as one.")

(defparameter *forge-card-pad* 7 "UI units between a card's edge and its rows.")
(defparameter *forge-card-inner* 2 "UI units between a card's tiles and its dials.")

(defun card-height ()
  "UI units an effect's card takes in the column: its tiles' and dials' rows, its pads above and below
them and between them, and the column's gap."
  (+ *forge-tile-size* *forge-row-height* (* 2 *forge-card-pad*) *forge-card-inner* *forge-gap*))

(defun card-pad (card &optional (height *forge-card-pad*))
  "An empty row HEIGHT tall in CARD."
  (forge-row card '(T) height))

(defun hint-row-height ()
  (+ (ceiling (text-height *forge-hint-lines* *forge-hint-size*)) 4))

(defun note-row-height (lines)
  (max *forge-row-height* (+ (ceiling (text-height lines *forge-note-size*)) 6)))

(defun work-height ()
  "UI units the work's column takes above its buttons with a draft at its most: the header, the
gauge, the deliveries, every effect a spell may have, the hint row and the note."
  (+ (+ *forge-header-height* *forge-gap*)
     (+ 40 *forge-gap*)
     (+ *forge-tile-size* *forge-gap*)
     *forge-section-gap*
     (* *max-spell-effects* (card-height))
     (* (1- *max-spell-effects*) *forge-card-gap*)
     (+ (hint-row-height) *forge-gap*)
     (+ (note-row-height 1) *forge-gap*)))

(defun work-spacer (column)
  "Fill COLUMN, the work's, down to WORK-HEIGHT with an empty row, so its buttons stay put."
  (let ((missing (- (work-height) *forge-column-height* *forge-gap*)))
    (when (< 0 missing)
      (forge-row column '(T) missing))))

(defun forge-button (label action row col focus &key (selected NIL choice) class layers)
  "A button LABEL (a string, or an ALLOY:VALUE-DATA to change it later) in ROW's cell COL that
runs ACTION, a function, on the next tick. With :SELECTED, one of a set (FORGE-CHOICE), drawn
chosen when it is true; with LAYERS too, a picture at its left. :CLASS names another MENU-BUTTON
class to make."
  (let ((button (apply #'alloy:represent-with
                       (cond (class class)
                             (layers 'forge-picture-choice)
                             (choice 'forge-choice)
                             (T 'menu-button))
                       (if (stringp label) (make-instance 'alloy:value-data :value label) label)
                       :focus-parent focus
                       (append (when choice (list :selected selected))
                               (when layers (list :layers layers))))))
    (alloy:enter button row :row 0 :col col)
    (alloy:on (alloy:activate button) ()
      (queue-menu-action action))
    button))

(defun forge-tile (panel icon action row col focus &key selected locked hint blame effect (class 'forge-tile))
  "A tile showing ICON in ROW's cell COL that runs ACTION, chosen while SELECTED, veiled if
LOCKED, with HINT. EFFECT, an index, makes it one of that effect's controls; BLAME, what it stands
for when the tier is blamed on it."
  (let ((tile (apply #'alloy:represent-with
                     (if effect 'forge-effect-tile class)
                     (make-instance 'alloy:value-data :value "")
                     :focus-parent focus :icon icon :selected selected :locked locked
                     :hint hint :hint-panel panel :blame-key blame
                     (when effect (list :effect-index effect :effect-panel panel)))))
    (alloy:enter tile row :row 0 :col col)
    (alloy:on (alloy:activate tile) ()
      (queue-menu-action action))
    (push tile (panel-hints panel))
    (when blame (push tile (panel-blamables panel)))
    tile))

(defun forge-text (text row col &optional (value ""))
  (alloy:enter (alloy:represent-with 'menu-stat (make-instance 'alloy:value-data :value text) :value value)
               row :row 0 :col col))

(defun note-lines (text &optional (width (forge-note-width)) (size *forge-note-size*))
  "Lines TEXT takes wrapped into WIDTH UI units at SIZE, as Alloy wraps it. A row too short for
its text draws none of it."
  (if (string= text "")
      1
      ;; Each line of a description is wrapped apart.
      (loop for line in (split-lines text)
            sum (length (wrap-to-width line width size)))))

(defun split-lines (text)
  (loop with start = 0
        for end = (position #\Newline text :start start)
        collect (subseq text start end)
        while end do (setf start (1+ end))))

(defun forge-note-row (parent data &optional (lines 1) (class 'forge-note) &rest initargs)
  "A row of wrapping text LINES lines tall, showing DATA, a string or an ALLOY:VALUE-DATA, in a
CLASS made with INITARGS. The row, and the text's widget."
  ;; The note's margins are 2 above and below; a couple of units spare (NOTE-ROW-HEIGHT).
  (let ((row (forge-row parent '(T) (note-row-height lines)))
        (note (apply #'alloy:represent-with class
                     (if (stringp data) (make-instance 'alloy:value-data :value data) data)
                     initargs)))
    (alloy:enter note row :row 0 :col 0)
    (values row note)))

(defun forge-dial (panel class getter setter range step describe row col focus index blame hint)
  "A dial of the draft's effect INDEX, drawn as CLASS draws it."
  (let ((slider (alloy:represent-with class
                                      (make-instance 'alloy:place-data
                                                     :getter getter
                                                     :setter (lambda (value)
                                                               (funcall setter value)
                                                               (setf *forge-note* NIL)
                                                               (refresh-readout panel)))
                                      :text "" :range range :step step :grid step
                                      :describe describe :focus-parent focus
                                      :effect-panel panel :effect-index index
                                      :hint hint :hint-panel panel :blame-key blame)))
    (alloy:enter slider row :row 0 :col col)
    (push slider (panel-hints panel))
    (push slider (panel-blamables panel))
    slider))

(defun offered-kinds (draft)
  "The kinds a tile is shown for in DRAFT's effects: those that land where it does, known or not."
  (let ((strikes (draft-strikes-p draft)))
    (loop for (kind) in *effect-kinds*
          when (if strikes (not (self-kind-p kind)) (self-kind-p kind))
            collect kind)))

(defclass forge-card (alloy:vertical-linear-layout) ()
  (:documentation "An effect's rows on a darker back, so each effect reads as one."))

(defparameter *forge-card-color* (chroma:color 0.0 0.0 0.0 0.38) "An effect card's back.")
(defparameter *forge-card-border* (chroma:color 0.36 0.29 0.18) "Its edge.")

(presentations:define-realization (presentations:default-look-and-feel forge-card)
  ((:back simple:rectangle)
   (alloy:margins)
   :pattern *forge-card-color*)
  ((:edge simple:rectangle)
   (alloy:margins)
   :line-width (alloy:un 1)
   :pattern *forge-card-border*))

(defun build-effect-rows (panel column effect index focus player)
  (when (< 0 index)
    (forge-row column '(T) (- *forge-card-gap* *forge-gap*)))
  (let* ((draft *forge-draft*)
         (column (let ((card (make-instance 'forge-card :cell-margins (alloy:margins 3 0)
                                                    :min-size (alloy:size 1 1))))
                   (alloy:enter card column)
                   (when (eq column *forge-column*)
                     (incf *forge-column-height* (card-height)))
                   card))
         (kind (draft-kind effect))
         (kinds (offered-kinds draft))
         (elements (and (eq kind :damage) *forge-elements*))
         (tile *forge-tile-size*)
         (row (forge-row (progn (card-pad column) column) (append (make-list (length kinds) :initial-element tile)
                                        '(12)
                                        (make-list (length elements) :initial-element tile)
                                        (list T tile))
                         tile)))
    (loop for k in kinds
          for col from 0
          for known = (member k (known-kinds player))
          do (let ((k k))
               (forge-tile panel (key-name k) (lambda () (forge-set-kind index k)) row col focus
                           :selected (eq k kind) :locked (not known) :effect index
                           :hint (if known (kind-hint k) (locked-hint k))
                           :blame (and (eq k kind) (list :kind index)))))
    (loop for e in elements
          for col from (1+ (length kinds))
          for known = (member e (known-elements player))
          do (let ((e e))
               (forge-tile panel (key-name e) (lambda () (forge-set-element index e)) row col focus
                           :selected (eq e (draft-element effect)) :locked (not known) :effect index
                           :hint (if known (element-hint e) (locked-hint e)))))
    (forge-tile panel "remove" (lambda () (forge-remove-effect index)) row (+ 2 (length kinds) (length elements)) focus
                :effect index :hint "Remove this effect.")
    (card-pad column *forge-card-inner*)
    (let ((dials (forge-row column '(250 180 T))))
      (forge-dial panel 'forge-pips-dial
                  (lambda () (draft-magnitude effect))
                  (lambda (v) (setf (draft-magnitude effect) (max 1 (round v))))
                  (cons 1 (kind-property kind :magnitude)) 1
                  (lambda (v)
                    (let ((top (max 1 (round v))))
                      ;; The range forged, as the description says it.
                      (format NIL "~a~:[~;%~]~:[~;/s~]" (en-range (max 1 (ceiling (* *magnitude-spread* top))) top)
                              (eq kind :slow)
                              (and (eq :over-time (kind-property kind :timing)) (< 0 (draft-duration effect))))))
                  dials 0 focus index (list :amount index) (dial-hint kind :amount))
      (if (eq :instant (kind-property kind :timing))
          (alloy:enter (alloy:represent-with 'forge-still-dial (make-instance 'alloy:value-data :value "at once"))
                       dials :row 0 :col 1)
          (forge-dial panel 'forge-clock-dial
                      (lambda () (draft-duration effect))
                      (lambda (v) (setf (draft-duration effect) (round v)))
                      (cons (if (eq :status (kind-property kind :timing)) 1 0) (kind-property kind :duration)) 1
                      (lambda (v) (if (< 0 (round v)) (format NIL "~d s" (round v)) "at once"))
                      dials 1 focus index (list :time index) (dial-hint kind :time)))
      (if (and (area-known-p player) (not (self-kind-p kind)) (< 0 (kind-property kind :area)))
          (forge-dial panel 'forge-ring-dial
                      (lambda () (draft-area effect))
                      (lambda (v) (setf (draft-area effect) (/ (round (* 2 v)) 2)))
                      (cons 0 (kind-property kind :area)) 0.5
                      ;; A nova's area is how much further it reaches, not a burst where it strikes.
                      (if (eq :nova (draft-delivery draft))
                          (lambda (v) (format NIL "+~a m" (metres-text v)))
                          (lambda (v) (if (< 0 v) (format NIL "~,1f m" (/ (round (* 2 v)) 2)) "1 target")))
                      dials 2 focus index (list :area index) (dial-hint kind :area (draft-delivery draft)))
          (forge-text "" dials 2)))
    (card-pad column)))

(defun shown-spell-lines (player sink)
  "What the forge says of a rune or an enchanted weapon it only shows: its effects."
  (let ((spell (sink-spell player sink)))
    (if (weapon-sink-p sink)
        (mapcan #'effect-lines (spell-effects spell))
        ;; Its cost is in the header, and why it is of its tier isn't said: the gauge shows it.
        (append (list (delivery-text spell))
                (overcharge-lines spell)
                (mapcan #'effect-lines (spell-effects spell))
                (list (format NIL "Made for ~d dust, ~a" (spell-dust spell)
                              (let ((key (stack-key player sink))) (if key (format NIL "on key ~d" (1+ key)) "in the bag"))))))))

(defun forge-rune-label-width ()
  "UI units a left-column rune's label has, beside its picture."
  (- (forge-label-width) 52))

(defun build-header (panel column focus player sink)
  "The rune's picture, its name and its cost, and the gauge under them."
  (let* ((row (forge-row column (list *forge-header-height* T) *forge-header-height*))
         (side (make-instance 'alloy:grid-layout :col-sizes '(T) :row-sizes '(46 34)
                                                 :cell-margins (alloy:margins 0))))
    (alloy:enter (alloy:represent-with 'forge-picture (make-instance 'alloy:value-data :value "")
                                       :layers (sink-picture player sink))
                 row :row 0 :col 0)
    (alloy:enter side row :row 0 :col 1)
    (alloy:enter (alloy:represent-with 'forge-name (forge-name-data panel)) side :row 0 :col 0)
    (let ((cost (alloy:represent-with 'forge-cost (make-instance 'alloy:value-data :value ""))))
      (alloy:enter cost side :row 1 :col 0)
      (setf (cost-widget panel) cost))
    (let ((gauge (alloy:represent-with 'forge-gauge (make-instance 'alloy:value-data :value "")
                                       :focus-parent focus :hint #'gauge-hint :hint-panel panel
                                       :blame-key :power)))
      (alloy:enter gauge (forge-row column '(T) 40) :row 0 :col 0)
      (push gauge (panel-hints panel))
      (push gauge (panel-blamables panel))
      (setf (gauge-widget panel) gauge))))

(defmethod build-panel ((panel forge-panel))
  (let* ((player *player*)
         (tab *forge-tab*)
         ;; Only a choice that is gone (a rune unweaved, a weapon dropped) is chosen again: that
         ;; clears the note and an armed Unweave, which every remake would otherwise lose.
         (sink (if (valid-sink-p player *forge-sink* tab)
                   *forge-sink*
                   (forge-select (default-sink player tab) player)))
         (draft *forge-draft*)
         (weapon (weapon-sink-p sink))
         ;; The two columns side by side in one row as tall as the taller, so their tops are
         ;; level, and that row centred in a cell the screen's height (PANEL-BACKDROP).
         (backdrop (panel-backdrop panel (+ *forge-left-width* 24 *forge-right-width*)
                                   :cell-margins (alloy:margins 0) :dim 0.0))
         (frame (make-instance 'alloy:vertical-linear-layout :align :middle :cell-margins (alloy:margins 0)))
         (sides (make-instance 'alloy:grid-layout :col-sizes `(,*forge-left-width* 24 ,*forge-right-width*)
                                                  :row-sizes '(T)))
         (left (make-instance 'alloy:vertical-linear-layout
                              :min-size (alloy:size *forge-left-width* *forge-row-height*)
                              :cell-margins (alloy:margins 0 (/ *forge-gap* 2))))
         ;; Its rows are as tall as each says: a minimum height would stretch the gap above the
         ;; effects and the WORK-SPACER, and the buttons would move.
         (right (make-instance 'alloy:vertical-linear-layout
                               :min-size (alloy:size *forge-right-width* 1)
                               :cell-margins (alloy:margins 0 (/ *forge-gap* 2))))
         (focus (make-instance 'alloy:focus-list))
         (*forge-column* right)
         (*forge-column-height* 0))
    ;; FORGE-SELECT bumped the revision; this panel is the one for it.
    (setf (slot-value panel 'revision) *forge-revision*)
    (alloy:enter frame backdrop :row 0 :col 1)
    (alloy:enter sides frame)
    (alloy:enter left sides :row 0 :col 0)
    (alloy:enter right sides :row 0 :col 2)
    ;; The tabs, the dust, and what the player holds, each with its picture.
    (alloy:enter (alloy:represent "Spellforge" 'menu-title) left)
    (let ((row (forge-row left '(T T))))
      (forge-button "Spells" (lambda () (forge-tab :spells)) row 0 focus :selected (eq tab :spells))
      (forge-button "Enchant" (lambda () (forge-tab :enchant)) row 1 focus :selected (eq tab :enchant)))
    (forge-text "Arcane dust" (forge-row left '(T)) 0 (princ-to-string (player-dust player)))
    (if (eq tab :spells)
        (let* ((runes (player-runes player))
               (pages (max 1 (ceiling (length runes) *forge-list-rows*)))
               (page (min *forge-page* (1- pages))))
          (forge-button "+ New spell" (lambda () (forge-select :new)) (forge-row left '(T) 44) 0 focus
                        :selected (eq sink :new))
          (loop for rune in (nthcdr (* page *forge-list-rows*) runes)
                repeat *forge-list-rows*
                do (let ((rune rune))
                     (forge-button (rune-label player rune (forge-rune-label-width))
                                   (lambda () (forge-select rune)) (forge-row left '(T) 44) 0 focus
                                   :selected (eq rune sink) :layers (rune-picture (stack-spell rune)))))
          (when (< 1 pages)
            (let ((row (forge-row left '(T T))))
              (forge-button "< Prev" (lambda () (forge-page -1)) row 0 focus)
              (forge-button "Next >" (lambda () (forge-page 1)) row 1 focus))))
        (dolist (w (carried-weapons player))
          (let ((w w) (spell (sink-spell player w)))
            (forge-button (fit-to-width (format NIL "~a: ~a" (sink-title w) (if spell (spell-title spell) "plain"))
                                        (forge-rune-label-width) *forge-label-size*)
                          (lambda () (forge-select w)) (forge-row left '(T) 44) 0 focus
                          :selected (eq w sink) :layers (weapon-picture w)))))
    ;; The work: the rune's picture, name and cost, the gauge, then a draft to make or a spell to
    ;; look at and unweave.
    (build-header panel right focus player sink)
    (cond (draft
           (let* ((tile *forge-tile-size*)
                  (row (forge-row right (if weapon
                                            (list tile T)
                                            (append (make-list (length *forge-deliveries*) :initial-element tile) '(T)))
                                  tile)))
             (if weapon
                 (progn
                   (alloy:enter (alloy:represent-with 'forge-picture (make-instance 'alloy:value-data :value "")
                                                      :layers (weapon-picture sink))
                                row :row 0 :col 0)
                   (forge-text "Its blows carry it" row 1))
                 (progn
                   (loop for delivery in *forge-deliveries*
                         for col from 0
                         do (let ((delivery delivery))
                              (forge-tile panel (format NIL "delivery-~a" (key-name delivery))
                                          (lambda () (forge-set-delivery delivery)) row col focus
                                          :selected (eq delivery (draft-delivery draft))
                                          :hint (delivery-hint delivery)
                                          :blame (and (eq delivery (draft-delivery draft)) :delivery))))
                   (alloy:enter (alloy:represent-with 'menu-stat (delivery-data panel) :value "")
                                row :row 0 :col (length *forge-deliveries*)))))
           ;; Apart from the effects: the row's own gap is in *FORGE-SECTION-GAP*.
           (forge-row right '(T) (- *forge-section-gap* *forge-gap*))
           (setf *forge-about-index* (max 0 (min *forge-about-index* (1- (length (draft-effects draft))))))
           (loop for effect in (draft-effects draft)
                 for index from 0
                 do (build-effect-rows panel right effect index focus player))
           (when (and (draft-kinds draft player)
                      (< (length (draft-effects draft)) (if weapon *max-enchant-effects* *max-spell-effects*)))
             (let* ((most (if weapon *max-enchant-effects* *max-spell-effects*))
                    (count (format NIL "(~d/~d)" (length (draft-effects draft)) most))
                    (button (alloy:represent-with 'forge-hinted-button
                                                  (make-instance 'alloy:value-data
                                                                 :value (format NIL "+ Add an effect ~a" count))
                                                  :focus-parent focus :hint-panel panel
                                                  :hint (format NIL "Add an effect ~a: each adds to the ~:[spell's power~;mana a blow costs~]."
                                                                count weapon))))
               (alloy:enter button (forge-row right '(T)) :row 0 :col 0)
               (alloy:on (alloy:activate button) () (queue-menu-action 'forge-add-effect))
               (push button (panel-hints panel))))
           ;; What the control in hand does: its hint, in a row as tall as the longest can need.
           (let ((row (forge-row right '(T) (hint-row-height))))
             (setf (hint-row panel) row)))
          (T
           (dolist (line (shown-spell-lines player sink))
             (forge-note-row right line (note-lines line)))))
    (setf (note-widget panel)
          (nth-value 1 (forge-note-row right (note panel) (status-lines draft) 'forge-status-note
                                       :warns (nth-value 1 (forge-note-text)))))
    (work-spacer right)
    (show-description panel)
    (refresh-readout panel)
    (let* ((label (if draft
                      (if weapon "Enchant it" "Forge it")
                      (format NIL "~a~:[~;: sure?~] (+~d dust)"
                              (if weapon "Disenchant" "Unweave") (eq *forge-armed* sink)
                              (refund-dust (sink-dust sink (sink-spell player sink))))))
           ;; Wide enough for its label, which a second click on Unweave lengthens: the button's
           ;; label has 1 a side, the row's cell 3, and some air.
           (row (forge-row right (list (max 320 (ceiling (+ (menu-text-width label *forge-label-size*) 28)))
                                       T 200))))
      (if draft
          (let ((button (forge-button label 'forge-make-and-show row 0 focus :class 'forge-make-button)))
            (setf (blocked-p button) (and (draft-problem draft) T)
                  (make-button panel) button))
          (forge-button label 'forge-destroy row 0 focus))
      (forge-text "" row 1)
      (forge-button "Leave" 'close-forge row 2 focus))
    (alloy:finish-structure panel backdrop focus)))
