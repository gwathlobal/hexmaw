(in-package #:hexmaw)

;;; Townsfolk: the settlement's people (settlement.lisp), creatures that keep to their posts
;;; and never notice the player while calm (CALM-P). Those who stand at their posts to be talked
;;; to are one picture, seen from the front from every side, as Daggerfall's town folk are; those
;;; who walk about or fight (the guards, the commoners, the trainer) have a monster's full set (DEFINE-TOWNSFOLK-SET). A blueprint's npc action places them
;;; (PLACE-NPC), by role: the shopkeeper, the priest, the trainer and the quest-giver offer
;;; their services (dialogue.lisp), commoners stand about, and the watch's guards keep the
;;; faction's rule. A blow at one is a crime (REPORT-CRIME): the watch warns, then fines, then
;;; turns on the player. E talks to the one the player looks at (INTERACT).

(defparameter *townsfolk-height* 1.75 "Metres from a townsperson's feet to the top of its head.")

;; One picture each, a cell of art/townsfolk/lineup-*.png sliced at the monsters' 64 px per
;; metre (CLAUDE.md, "Townsfolk"): those who don't walk.
(define-asset (hexmaw townsfolk-shopkeeper) image #p"sprites/townsfolk/shopkeeper.png" :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw townsfolk-priest) image #p"sprites/townsfolk/priest.png" :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw townsfolk-quest-giver) image #p"sprites/townsfolk/quest-giver.png" :min-filter :nearest :mag-filter :nearest)

;; Those who walk or fight: a turnaround and strips (walk, flinch, death, and for the guard its
;; thrust and the trainer its chop, since it fights once the town is sacked),
;; sliced at the same 64 px per metre (CLAUDE.md, "Townsfolk"), so a strip's height in metres is
;; its cells' height over 64. The guard's is one set recoloured per faction, its tabard's green.
(defvar *townsfolk-sets* (make-hash-table :test 'equal)
  "The walking townsfolk's sprite sets by sprite name: a plist of :TEXTURE (the turnaround's
asset), :ATLAS (its index) and the animations, :WALK, :HURT, :DEATH and :ATTACK.")

(defun strip-height (index)
  "The height in metres of the strip whose index, a path under data/, is INDEX."
  (/ (getf (read-atlas index) :cell-height) 64.0))

(defmacro define-townsfolk-set (name dir &key attack)
  "Sprite set NAME from DIR, a folder under data/ holding turnaround, walk, hurt and death
(and with ATTACK, attack) as tools/slice_turnaround.py and tools/slice_views.py write them."
  (flet ((part (part) (intern (format NIL "~:@(~a-~a~)" name part) '#:hexmaw))
         (file (part ext) (format NIL "~a/~a.~a" dir part ext)))
    (let ((strips (append '(("walk" T) ("hurt" NIL) ("death" NIL)) (when attack '(("attack" NIL))))))
      `(progn
         (define-asset (hexmaw ,(part "turnaround")) image ,(pathname (file "turnaround" "png"))
           :min-filter :nearest :mag-filter :nearest)
         ,@(loop for (strip loop) in strips
                 collect `(define-fx-animation ,(part strip) ,(format NIL "~a/~a" dir strip)
                            :fps 8 :loop ,loop :size (strip-height ,(file strip "lisp"))))
         (setf (gethash ,(string-downcase name) *townsfolk-sets*)
               (list :texture ',(part "turnaround") :atlas ,(file "turnaround" "lisp")
                     ,@(loop for (strip) in strips
                             append (list (intern (string-upcase strip) :keyword) `',(part strip)))))))))

(define-townsfolk-set townsman "sprites/townsman")
(define-townsfolk-set townswoman "sprites/townswoman")
(define-townsfolk-set guard-ashen-temple "sprites/guard/ashen-temple" :attack T)
(define-townsfolk-set guard-deepwardens "sprites/guard/deepwardens" :attack T)
(define-townsfolk-set guard-free-company "sprites/guard/free-company" :attack T)
(define-townsfolk-set trainer "sprites/trainer" :attack T)

(defvar *townsfolk-atlases* (make-hash-table :test 'equal)
  "Read atlases by sprite name: a strip of one cell, with one view.")

(defun townsfolk-atlas (sprite)
  (or (gethash sprite *townsfolk-atlases*)
      (setf (gethash sprite *townsfolk-atlases*)
            (append (read-atlas (format NIL "sprites/townsfolk/~a.lisp" sprite)) (list :views '(:front))))))

(defparameter *townsfolk-names*
  '((shopkeeper "Odo the Chandler" "Merra Coinwise" "Fat Hobb" "Tarvel Ash")
    (priest "Brother Aldric" "Mother Ysolde" "Father Cenwin" "Sister Bray")
    (trainer "Old Garrick" "Hask the Scarred" "Wenna Ironhand" "Dunmore")
    (quest-giver "Lisbet Vane" "Corwin the Lamp" "Ressa Mapwright" "One-Eyed Tam")
    ("townsman" "a townsman" "a labourer" "a porter")
    ("townswoman" "a townswoman" "a washerwoman" "a beggar")
    (guard "a guard")
    (captive "Brann Holt" "Edda Marsh" "Tolly Wren" "Garet Vane" "Ines Cole"))
  "The names a townsperson of each role may have, or of each sprite, where the sprite decides
(a commoner's).")

(defparameter *townsfolk-greetings*
  '((shopkeeper "Coin first, questions after." "Everything here came down the stairs on someone's back.")
    (priest "The light is thin this deep. Sit a while." "Be blessed, wanderer, and be careful.")
    (trainer "You hold that blade like a shovel." "Soft hands. Let's fix that.")
    (quest-giver "There's work, if you've the stomach for the undercroft." "The undercroft's been noisy. I pay for quiet.")
    (commoner "Mind the gates." "They say the stairs go down forever." "Spare a coin?")
    (guard "The watch of ~a. Keep the peace and we'll keep you." "Move along. This town answers to ~a.")
    (:retainer "This quarter belongs to ~a. Behave yourself." "The watch has the streets. This quarter belongs to ~a.")
    (captive "Get me out of these chains."))
  "What a townsperson of each role may say first. A guard's names its faction, as ~A; a quarter's
own guard's, :RETAINER, the quarter's.")

(define-shader-entity townsfolk (creature)
  ((role :initarg :role :reader role :documentation "Its role, as a blueprint names it: \"priest\".")
   (npc-name :initarg :npc-name :initform "" :reader npc-name)
   (faction :initarg :faction :initform NIL :reader townsfolk-faction
            :documentation "The faction it belongs to: its quarter's (*QUARTERS*), else the watch's.")
   (quarter :initarg :quarter :initform NIL :reader townsfolk-quarter
            :documentation "The quarter it keeps or guards (*QUARTERS*), or NIL for the watch's people.")
   (post-yaw :initarg :facing :initform 0.0 :reader post-yaw
             :documentation "The way it faces at its post, as it was placed: it turns back to it there.")
   (with-boss :initarg :with-boss :initform NIL :reader with-boss
              :documentation "True for a faction's guard standing with the boss (PLACE-FACTION-PRESENCE): the monsters' side.")
   (arena-guest :initarg :arena-guest :initform NIL :reader arena-guest
                :documentation "True for one waiting in the boss's arena, asleep until it is sealed.")
   (waiting :initarg :waiting :initform NIL :accessor waiting
            :documentation "True while it sleeps as the boss does (DORMANT-P), until the arena is sealed.")
   (greeting :initarg :greeting :initform "" :reader greeting)
   (provoked :initform NIL :accessor provoked
             :documentation "True while it is set against the player: it hunts like a monster if it can fight.")
   (last-assault :initform NIL :accessor last-assault
                 :documentation "The player's RUN-TIME at their last blow at it, or NIL (HARMED).")
   (sprite-height :initform *townsfolk-height*)
   (wander-radius :initform 0.0)
   (walk-speed :initform 1.1)
   (stride :initform 0.24)
   (max-health :initform 25)
   (pain-chance :initform 50)
   (gibs :initform '((:flesh 0 0 1 1 2 4 5 6 7))))
  (:documentation "One of the settlement's people."))

;; What every one of them is are the base class's initforms, above; a role that differs has a
;; template (monster.lisp). Their sprites come with each (MAKE-NPC).
(define-shader-entity commoner (townsfolk) ())
(define-shader-entity shopkeeper (townsfolk) ())
(define-shader-entity priest (townsfolk) ())
(define-shader-entity quest-giver (townsfolk) ())
(define-shader-entity trainer (townsfolk) ())
(define-shader-entity guard (townsfolk) ())

(define-monster commoner
  :stats (wander-radius 3.0)
  :sounds (:step :step-light))

(define-monster trainer
  :stats (max-health 50
          pain-chance 20
          attack-damage '(4 8)
          ;; A two-handed chop with the wooden sword: raised overhead (the warning), brought down.
          attack-reach 0.9
          attack-frame-times '(0.4 0.12 0.2 0.3)
          attack-pause 0.45
          chase-speed 3.0)
  :sounds (:step :step-light))

(define-monster guard
  :stats (max-health 60
          pain-chance 20
          attack-damage '(8 12)
          ;; A spear: a long reach, a slow thrust.
          attack-reach 1.2
          attack-arc 0.5
          attack-frame-times '(0.35 0.15 0.2 0.35)
          attack-pause 0.4
          stride 0.28
          chase-speed 3.2
          walk-speed 1.2
          wander-radius 0.5
          guard-break 0.6)
  :sounds (:step :step-armour))

(defparameter *guard-pause* '(4.0 9.0)
  "Least and most seconds a guard stands at its post between two steps about it: at the 1 to 3 of
other wanderers they paced, and a vault's guard stood in the way in now and then.")
(defmethod pause-range ((guard guard)) *guard-pause*)

(defmethod townsfolk-p ((townsfolk townsfolk)) T)
(defmethod calm-p ((townsfolk townsfolk)) (not (provoked townsfolk)))
(defmethod allegiance ((townsfolk townsfolk))
  (if (with-boss townsfolk)
      :monsters
      (or (townsfolk-faction townsfolk) (and *settlement* (settlement-faction *settlement*)) :free-company)))

(defmethod dormant-p ((townsfolk townsfolk))
  (and (waiting townsfolk) (not (dead townsfolk))))

(defun npc-faction (role)
  "The faction a townsperson of ROLE belongs to: its quarter's (a keeper's or a quarter's guard's),
else the watch's, or NIL with no settlement (the gallery's)."
  (let ((quarter (role-quarter role)))
    (or (and quarter *settlement* (quarter-faction quarter))
        (and *settlement* (settlement-faction *settlement*)))))

(defun watch-p (townsfolk)
  "True if TOWNSFOLK is the watch's: its faction holds the town's watch."
  (and *settlement* (eq (townsfolk-faction townsfolk) (settlement-faction *settlement*))))

(defun keeper-p (townsfolk)
  "True if TOWNSFOLK keeps its quarter: its priest, trainer or shopkeeper."
  (and (townsfolk-quarter townsfolk) (not (typep townsfolk 'guard))))

(defun quarter-people (quarter &key (live T))
  "QUARTER's keeper and its own guards (the live ones, with LIVE)."
  (loop for c across *creatures*
        when (and (typep c 'townsfolk) (eq (townsfolk-quarter c) quarter) (or (not live) (not (dead c))))
          collect c))
(defmethod hostile-to-player-p ((townsfolk townsfolk))
  ;; Set against the player, or, where no town keeps the peace, of a faction that hates them.
  (or (provoked townsfolk)
      (and (null *settlement*) *player* (not (bound-p townsfolk))
           (<= (faction-reputation *player* (townsfolk-faction townsfolk)) *hostile-reputation*))))
(defparameter *town-leash* 20.0 "Metres from its post a townsperson goes after what it fights.")
(defparameter *quarter-leash* 6.0
  "Metres from its post a quarter's guard goes after a monster outside its quarter's zone: it holds
its own quarter, and leaves the rest of the town to the watch.")

(defmethod keeps-target-p ((townsfolk townsfolk) target)
  ;; One sent after its quarry (a faction's hunters) goes as far as it must. A quarter's guard keeps
  ;; to its quarter, but for the player it was set against (a crime against the quarter).
  (let ((at (body-feet target))
        (quarter (and *settlement* (townsfolk-quarter townsfolk))))
    (or (sent townsfolk)
        (and quarter (not (eq target *player*))
             (or (eq (zone-at at) quarter)
                 (< (vdistance (home townsfolk) at) *quarter-leash*)))
        (and (or (null quarter) (eq target *player*))
             (< (vdistance (home townsfolk) at) *town-leash*)))))

(defparameter *post-reach* 1.0 "Metres past its WANDER-RADIUS from its post beyond which a townsperson walks home.")

(defgeneric post-facing (townsfolk)
  (:documentation "The yaw TOWNSFOLK turns to, idle at its post: the way it was placed (a guard near
the Spellforge watches it, forge-altar.lisp).")
  (:method ((townsfolk townsfolk)) (post-yaw townsfolk)))

;; A townsperson drawn off by a fight, a push or a raid walks back to its post, and there turns to
;; face the way it was placed. PLAN-WANDER only looks a few metres round, so it never got home.
(defmethod wander ((townsfolk townsfolk))
  (let ((away (vdistance (location townsfolk) (home townsfolk))))
    (cond ((or (sent townsfolk) (not *settlement*) (<= away (+ (wander-radius townsfolk) *post-reach*)))
           (let* ((yaw (post-facing townsfolk))
                  (off (abs (- (mod (+ (- yaw (facing townsfolk)) pi) (* 2 pi)) pi))))
             (cond ((< 0.1 off)
                    ;; Back from a stroll, it turns to face the way it keeps watch, and stands: then
                    ;; strolls again. Anywhere about its post, since its post may be against a wall.
                    (setf (facing townsfolk) yaw
                          (idle-timer townsfolk) (wander-pause townsfolk)))
                   ((< 0 (wander-radius townsfolk))
                    (call-next-method))
                   (T (setf (idle-timer townsfolk) (wander-pause townsfolk))))))
          (T
           (let ((path (nav-path-to (ground-point townsfolk) (home townsfolk) (body-radius townsfolk)
                                    (sprite-height townsfolk) (step-height townsfolk) :max-walk 80.0)))
             (if path
                 (setf (path townsfolk) path
                       (brain townsfolk) :walking)
                 (setf (idle-timer townsfolk) (wander-pause townsfolk))))))))

(defparameter *roles*
  '(("shopkeeper" shopkeeper "shopkeeper") ("priest" priest "priest") ("trainer" trainer "trainer")
    ("quest-giver" quest-giver "quest-giver") ("commoner" commoner ("townsman" "townswoman"))
    ("guard" guard :faction) ("temple-guard" guard :faction) ("yard-guard" guard :faction)
    ("market-guard" guard :faction) ("captive" captive :captive))
  "Each role a blueprint's npc may name: its class, and its sprite, or a list of them to pick
from, or :FACTION for its own faction's (the guard's tabard): a quarter's guard (*QUARTERS*) wears
its quarter's, the watch's its own.")

(defun role-sprite (spec &optional faction)
  (cond ((eq spec :faction)
         (format NIL "guard-~(~a~)" (or faction :free-company)))
        ((eq spec :captive)
         (format NIL "captive-~(~a~)" (or faction :free-company)))
        ((listp spec) (nth (random (length spec) *block-random*) spec))
        (T spec)))

(defun place-npc (role at yaw container)
  "A townsperson of ROLE standing at AT facing YAW, from a blueprint's npc action (PLACE-BLOCK)."
  (let ((npc (make-npc role at yaw)))
    (when npc
      (spawn-creature npc container))))

(defun make-npc (role at yaw &key faction)
  "A townsperson of ROLE standing at AT facing YAW, or NIL for a role there is none of. FACTION,
if given, is its faction (a faction's guard off the settlement), else its role's (NPC-FACTION)."
  (let ((entry (assoc role *roles* :test #'string-equal)))
    (if (null entry)
        (v:warn :hexmaw "No townsfolk role ~s; npc ignored." role)
        (destructuring-bind (class sprite) (rest entry)
          (let* ((faction (or faction (npc-faction role)))
                 (quarter (role-quarter role))
                 (sprite (role-sprite sprite faction))
                 (set (gethash sprite *townsfolk-sets*))
                 (atlas (if set (read-atlas (getf set :atlas)) (townsfolk-atlas sprite)))
                 (names (rest (or (assoc sprite *townsfolk-names* :test #'equal) (assoc class *townsfolk-names*))))
                 (greetings (rest (assoc (if (and quarter (eq class 'guard)) :retainer class) *townsfolk-greetings*))))
            (apply #'make-instance class
                                   :role (string-downcase role)
                                   :location at :facing yaw
                                   :texture (// 'hexmaw (if set
                                                                  (getf set :texture)
                                                                  (intern (format NIL "TOWNSFOLK-~:@(~a~)" sprite) '#:hexmaw)))
                                   :atlas atlas
                                   ;; Sliced at the monsters' 64 px per metre.
                                   :sprite-height (/ (getf atlas :cell-height) 64.0)
                                   :faction faction :quarter quarter
                                   :npc-name (nth (random (length names) *block-random*) names)
                                   :greeting (nth (random (length greetings) *block-random*) greetings)
                                   (when set
                                     (list :walk-animation (getf set :walk) :hurt-animation (getf set :hurt)
                                           :death-animation (getf set :death) :attack-animation (getf set :attack)))))))))

(defun townsfolk-title (townsfolk)
  "What the HUD and the dialogue call TOWNSFOLK: its name and, for one with a name, its role."
  (let ((name (npc-name townsfolk)))
    (if (or (typep townsfolk '(or commoner guard)) (string= name ""))
        name
        (format NIL "~a, the ~a" name (substitute #\Space #\- (role townsfolk))))))

;;; E: the player looks at someone (or, later, something) and does what they offer.

(defvar *interact-prompt* NIL "What E would do now, as the HUD shows it, or NIL. A new string each time it changes.")
(defparameter *interact-reach* 2.5 "Metres from the player within which E reaches what they look at.")
(defparameter *interact-arc* 0.4 "Radians either side of the view that E reaches.")

(defgeneric interactable-p (thing)
  (:documentation "True if E does something with THING when the player looks at it.")
  (:method (thing) (declare (ignore thing)) NIL))

(defgeneric interact (thing player)
  (:documentation "What E does with THING."))

(defgeneric interact-label (thing)
  (:documentation "What the HUD's prompt says E does with THING: \"Talk to Brother Aldric\"."))

(defmethod interactable-p ((townsfolk townsfolk))
  ;; Only in a settlement: the gallery's have nothing to offer. A dead shopkeeper's stock is
  ;; there for the taking (LOOT-ITEM, dialogue.lisp).
  (if *settlement*
      (if (dead townsfolk)
          (typep townsfolk 'shopkeeper)
          (or (calm-p townsfolk) (bribable-p townsfolk)))
      (encounter-interactable-p townsfolk)))

(defmethod interact ((townsfolk townsfolk) player)
  (declare (ignore player))
  (start-talk townsfolk))

(defmethod interact-label ((townsfolk townsfolk))
  (cond ((dead townsfolk) "Search the stall")
        ((provoked townsfolk) (format NIL "Buy off ~a" (npc-name townsfolk)))
        ;; A quarter's keeper names whose quarter it is.
        ((keeper-p townsfolk)
         (format NIL "Talk to ~a (~a)" (townsfolk-title townsfolk) (faction-name (townsfolk-faction townsfolk))))
        ;; A guard names whose it is: the watch's, a quarter's, or off the settlement its faction's.
        ((and (typep townsfolk 'guard) (townsfolk-faction townsfolk))
         (let ((faction (faction-name (townsfolk-faction townsfolk))))
           (format NIL "Talk to ~a (~a)" (townsfolk-title townsfolk)
                   (cond ((null *settlement*) faction)
                         ((townsfolk-quarter townsfolk)
                          (format NIL "~a, ~a quarter" (quarter-name (townsfolk-quarter townsfolk)) (possessive faction)))
                         (T (format NIL "the watch, ~a" faction))))))
        (T (format NIL "Talk to ~a" (townsfolk-title townsfolk)))))

(defun interact-target (player)
  "What E reaches: a townsperson the player looks at, else a faction's cache (LOOKED-AT-CACHE,
pickups.lisp), else the altar they stand at (:ALTAR, forge.lisp; anywhere with *FORGE-ANYWHERE*
in a debug version), else NIL."
  (or (looked-at-creature player *interact-reach* *interact-arc* :test #'interactable-p :dead T)
      (looked-at-cache player)
      (and (or (near-altar-p player) (and *debug-version* *forge-anywhere*)) :altar)))

(defun player-interact (player)
  "E in play: do what the thing looked at offers."
  (let ((target (interact-target player)))
    (when target
      (interact target player))))

;;; The watch. Crimes add up: a broken rule counts 1, a blow at one of the townsfolk 2, a
;;; killing 3. From 1 the watch warns, from 2 the nearest guard comes to fine the player, and
;;; from 3, or on refusing the fine, or letting it go unpaid, every guard turns on them. The
;;; faction says which crimes count (*FACTIONS*' :CRIMES): the Free Company punishes only
;;; killing, and its guards take a bribe.

(defparameter *crime-weights* '(:rule 1 :theft 2 :assault 2 :murder 3))
(defparameter *fine-base* 25 "Gold a fine costs per crime counted, at the first depth.")
(defparameter *fine-time* 60.0 "Seconds of play the player has to pay a fine before the watch turns on them.")
(defparameter *bribe-share* 0.6 "What a Free Company guard takes to look away, as a share of the fine.")
(defparameter *watch-alert* 30.0 "Seconds a hostile watch hunts; the director keeps it up while the watch is hostile.")
(defparameter *fine-reach* 2.5 "Metres from the player at which the guard sent to collect the fine speaks.")

(defun settlement-guards ()
  "The watch's live guards: those of the faction holding the watch, a quarter's own among them if
it is that faction's."
  (loop for c across *creatures* when (and (typep c 'guard) (not (dead c)) (watch-p c)) collect c))

(defun fine-amount (&optional (settlement *settlement*))
  (round (* *fine-base* (max 1 (settlement-strikes settlement)) (gold-scale (settlement-depth-of settlement)))))

(defparameter *crime-standing* 4 "Standing a crime costs with the faction, per point of its weight.")

(defvar *noting-standing* NIL "True inside NOTING-STANDING, so one inside another says it once.")

(defun noting-standing (function)
  "Call FUNCTION, then say how it moved the player's standing: after what it put on the message
line, if it put something there (\"The watch: ... (the Deepwardens -8)\"), else alone."
  (if *noting-standing*
      (funcall function)
      (let ((before (copy-list (reputation *player*)))
            (said (current-message))
            (*noting-standing* T))
        (multiple-value-prog1 (funcall function)
          (note-standing before said)))))

(defun wrong-quarter (victim kind)
  "The player has struck (KIND :ASSAULT) or killed (:MURDER) VICTIM: if it keeps a quarter for a
faction other than the watch's, that faction counts it too, as the watch would (*CRIME-WEIGHTS*)."
  (let ((faction (townsfolk-faction victim)))
    (when (and *settlement* (not (eq faction (settlement-faction *settlement*))))
      (do-deed *player* :crime :faction faction :amount (- (* *crime-standing* (getf *crime-weights* kind)))
                               :quiet T)
      ;; Its quarter's own guards take it up.
      (provoke-quarter (townsfolk-quarter victim)))))

(defun provoke-quarter (quarter)
  "Turn QUARTER's own live guards on the player, unless they are the watch's (the watch goes by
its strikes, REPORT-CRIME). They calm once they lose the player (COOL-QUARTERS)."
  (dolist (c (quarter-people quarter))
    (when (and (typep c 'guard) (not (watch-p c)))
      (setf (provoked c) T (alert c) (max (alert c) *watch-alert*)))))

(defun report-crime (kind &optional victim)
  "The player has committed a crime of KIND (:RULE, :ASSAULT or :MURDER) in the settlement,
against VICTIM (a townsperson) if anyone. How far the watch goes goes by the strikes, less its
patience: a trusted player gets one more warning, a distrusted one none (*STANDING-STEPS*)."
  (let ((s *settlement*))
    (when (and s (not (eq (settlement-condition s) :sacked)) (settlement-guards)
               (member kind (faction-property :crimes s)))
      (noting-standing (lambda ()
         (let* ((weight (getf *crime-weights* kind))
                (standing (faction-reputation *player* (settlement-faction s)))
                (patience (if (<= *patient-reputation* standing) 1 0))
                (warns (not (member (standing-step standing) '(:distrusted :hated)))))
           (incf (settlement-strikes s) weight)
           (incf (settlement-crimes s))
           (do-deed *player* :crime :amount (- (* *crime-standing* weight)) :quiet T)
           (let ((level (- (settlement-strikes s) patience)))
             (cond ((settlement-hostile s))
                   ((or (eq kind :murder) (<= 3 level))
                    (watch-turns-hostile (case kind (:murder "Murderer! Seize them!") (T "That's enough. Take them!"))))
                   ((or (<= 2 level) (not warns))
                    (demand-fine (case kind (:assault "Hold! You'll answer for that.") (:theft "Thief!")
                                   (T (if warns "You were warned." "We know your kind.")))))
                   (T
                    (hud-say "The watch: ~a" (case kind
                                               (:rule (faction-property :rule-text s))
                                               (:theft "Put that back!")
                                               (T "Hands off the townsfolk!")))))))))
      (when victim
        (setf (provoked victim) (and (attacker-p victim) T))))))

(defun demand-fine (shout)
  "Send the nearest guard to the player to collect a fine."
  (let ((s *settlement*))
    (setf (settlement-fine s) (fine-amount s)
          (settlement-fine-left s) *fine-time*)
    (hud-say "The watch: ~a ~d gold." shout (settlement-fine s))))

(defun watch-turns-hostile (shout)
  "Every guard turns on the player; the townsfolk offer nothing until the watch is calmed."
  (let ((s *settlement*))
    (setf (settlement-hostile s) T
          (settlement-fine s) NIL)
    (hud-say "The watch: ~a" shout)
    (dolist (g (settlement-guards))
      (setf (provoked g) T
            (alert g) *watch-alert*))))

(defun calm-watch ()
  "The fine is paid or the watch bought off: the guards go back to their posts."
  (let ((s *settlement*))
    (setf (settlement-hostile s) NIL
          (settlement-fine s) NIL
          (settlement-strikes s) 0)
    (loop for c across *creatures*
          when (and (typep c 'townsfolk) (not (dead c)) (watch-p c))
            do (setf (provoked c) NIL (alert c) 0.0)
               (unless (eq (brain c) :idle) (stop-walking c 0.5)))))

(defun cool-quarters ()
  "A quarter's people set against the player by a crime of theirs (PROVOKE-QUARTER) go back to
their posts once they have lost the player: alert run out, and the faction not hating them."
  (loop for c across *creatures*
        when (and (typep c 'townsfolk) (provoked c) (not (dead c)) (not (watch-p c))
                  (<= (alert c) 0.0) (not (eq (faction-standing (townsfolk-faction c)) :hated)))
          do (setf (provoked c) NIL)))

(defun bribable-p (townsfolk)
  "True if TOWNSFOLK, a guard of the watch set against the player, would take a bribe."
  (and (typep townsfolk 'guard) (watch-p townsfolk) (provoked townsfolk) *settlement*
       (faction-property :bribable) (settlement-hostile *settlement*)))

(defparameter *assault-window* 3.0
  "Seconds of play after the player's blow at one of the townsfolk in which more blows at it,
or a burn's every tick (magic.lisp), are the same assault.")

(defparameter *fought-beside-reach* 12.0 "Metres from a faction's ally within which a monster the player kills is fought beside it.")

;; What the player killed, for the deeds that count it (BROKE-SIEGE-P, RUN-SIEGE). Never a
;; summoned creature: a necromancer raises them again as long as it lives.
(defmethod creature-died :after ((creature creature) (by player))
  (unless (summoned creature)
    (setf (slain-by-player creature) T))
  (note-fought-beside creature))

(defun note-fought-beside (creature)
  "A monster the player killed beside a faction's people off the settlement (its allies, the
champion; PLACE-FACTION-PRESENCE): the deed of fighting beside them, once a faction."
  (when (and (monster-p creature) (not *settlement*) (eq *level* :generated))
    (loop for c across *creatures*
          when (and (typep c 'townsfolk) (not (dead c)) (not (provoked c)) (not (with-boss c))
                    (< (vdistance (location c) (location creature)) *fought-beside-reach*))
            do (let ((faction (townsfolk-faction c)))
                 (noting-standing (lambda () (do-deed *player* :fought-beside :faction faction :key faction :quiet T)))))))

(defmethod harmed ((townsfolk townsfolk) amount by)
  ;; The player's blow is a crime first, which may provoke it; then it fights back as anyone does.
  ;; It has two sides: the watch's, if its rule counts assault, and the victim's own faction's,
  ;; whoever holds the watch (WRONG-QUARTER).
  (when (and (not (dead townsfolk)) by (eq by *player*) (null *settlement*))
    (struck-off-settlement townsfolk))
  (when (and (not (dead townsfolk)) by (eq by *player*) *settlement*)
    (let ((now (run-time *player*)) (last (last-assault townsfolk)))
      (setf (last-assault townsfolk) now)
      (when (or (null last) (< *assault-window* (- now last)))
        (noting-standing (lambda ()
                           (report-crime :assault townsfolk)
                           (wrong-quarter townsfolk :assault))))))
  (unless (dead townsfolk)
    (call-next-method)))

(defmethod creature-died :after ((townsfolk townsfolk) by)
  (when (and (eq by *player*) (null *settlement*))
    (slain-off-settlement townsfolk))
  (when (and (eq by *player*) *settlement*)
    ;; A murder costs with the victim's faction whether the watch is there to count it or not.
    (noting-standing (lambda ()
                       (do-deed *player* :murder :faction (townsfolk-faction townsfolk)
                                                 :key (position townsfolk *creatures*) :quiet T)
                       (report-crime :murder townsfolk)
                       (wrong-quarter townsfolk :murder)
                       (when (keeper-p townsfolk) (drop-purse townsfolk)))))
  (when (and *settlement* (townsfolk-quarter townsfolk))
    (check-plunder (townsfolk-quarter townsfolk)))
  (when (and *settlement* (typep townsfolk 'guard) (watch-p townsfolk) (null (settlement-guards)))
    (sack-town (if (eq by *player*) :player :monsters))))

;;; Plundering a quarter: its keeper and its own guards dead, one of them at least by the player.
;;; Its faction hates them for it, and each of its rivals thanks them (*PLUNDER-FAVOUR*); a keeper
;;; the player kills drops its purse, and its services are gone for the run. A quarter the
;;; monsters took (a raid) has only fallen.

(defparameter *keeper-purse* 60 "Gold a quarter's keeper drops when the player kills it, at the first depth.")

(defun drop-purse (keeper)
  (let* ((loc (location keeper))
         (floor (or (and *nav-grid* (nav-floor-at (vx loc) (+ (vy loc) 0.1) (vz loc))) (vy loc))))
    (drop-loot (container keeper) :gold (vx loc) floor (vz loc)
               (round (* *keeper-purse* (gold-scale (settlement-depth-of *settlement*)))))))

(defun check-plunder (quarter)
  "QUARTER's people have lost one: if none live and the player killed one, it is plundered."
  (let ((people (quarter-people quarter :live NIL))
        (faction (quarter-faction quarter)))
    (when (and people (notany (lambda (c) (not (dead c))) people) (some #'slain-by-player people))
      (noting-standing
       (lambda ()
         (hud-say "You have plundered the ~a." (quarter-name quarter))
         (do-deed *player* :plundered :faction faction :key faction :quiet T)
         (dolist (rival (faction-rivals faction))
           (do-deed *player* :plunder-favour :faction rival :key faction :quiet T)))))))

;;; Sacking: once the last guard is dead the town is the taking. Killed by the player, its
;;; faction hates them, and the townsfolk refuse them (REFUSING-P, dialogue.lisp); the trainer
;;; fights. A dead shopkeeper's stall can be searched either way.

(defparameter *sack-reputation* 100 "Standing the player loses with the faction for sacking its town.")

(defun sack-town (by)
  "The watch is dead, killed last by BY, :PLAYER or :MONSTERS."
  (let ((s *settlement*))
    (unless (eq (settlement-condition s) :sacked)
      (setf (settlement-condition s) :sacked
            (sacked-by s) by
            (settlement-hostile s) NIL
            (settlement-fine s) NIL)
      (cond ((eq by :player)
             (loop for c across *creatures*
                   when (and (typep c 'trainer) (not (dead c)))
                     do (setf (provoked c) T (alert c) *watch-alert*))
             (noting-standing (lambda ()
                                (do-deed *player* :sacked :amount (- *sack-reputation*) :quiet T)
                                (hud-say "The watch is dead. ~a is yours to plunder." (settlement-name s)))))
            (T (hud-say "The watch has fallen!"))))))

;;; The settlement director: what the settlement does in play, ten times a second. On every
;;; level it keeps the HUD's E prompt; in the settlement also the fine's deadline and the guard sent for it, the Deepwardens' rule, a
;;; hostile watch's hunt and the besieged town's raids. The guards see monsters for themselves (NOTICE-TARGETS).

(defparameter *director-step* 0.1 "Seconds between the director's looks.")
(defparameter *rule-grace* 3.0 "Seconds a warned player has to put the blade away before it counts.")
(defparameter *raid-interval* 150.0 "Seconds of play between raids on a besieged town.")
(defparameter *raid-size* '(2 3) "Fewest and most monsters in a raid.")
(defparameter *raid-classes* '(imp knight acolyte skeleton-warrior)
  "The monsters that raid.")

(defclass settlement-director (entity listener)
  ((name :initform :settlement-director)
   (clock :initform 0.0 :accessor director-clock)
   (prompt-target :initform NIL :accessor prompt-target :documentation "What the E prompt names now.")
   (fine-spoken :initform NIL :accessor fine-spoken :documentation "True once the guard sent for this fine has spoken.")
   (town-zone :initform NIL :accessor town-zone :documentation "The part of the town the player was in (TOWN-PART), or NIL before the first look.")))

(defun add-settlement-director (container)
  "The director, on every level: E's prompt is wanted wherever there is something to use."
  (setf *interact-prompt* NIL)
  (when (and *settlement* (zerop (raid-timer *settlement*)))
    (setf (raid-timer *settlement*) *raid-interval*))
  (enter (make-instance 'settlement-director) container))

(defun update-prompt (director)
  (let ((target (and (eq *game-state* :playing) *player* (interact-target *player*))))
    (unless (eq target (prompt-target director))
      (setf (prompt-target director) target
            *interact-prompt* (and target (format NIL "[~a] ~a" (action-key :interact) (interact-label target)))))))

(defun nearest-guard (point)
  (let ((best NIL) (best-d 0.0))
    (dolist (g (settlement-guards) best)
      (let ((d (vdistance (location g) point)))
        (when (or (null best) (< d best-d)) (setf best g best-d d))))))

(defun send-for-fine (director dt)
  "Count down the fine, and walk the nearest guard to the player to ask for it."
  (let ((s *settlement*))
    (cond ((null (settlement-fine s)) (setf (fine-spoken director) NIL))
          ((<= (decf (settlement-fine-left s) dt) 0)
           (watch-turns-hostile "Unpaid! Take them!"))
          ((not (fine-spoken director))
           (let ((guard (nearest-guard (feet *player*))))
             (when guard
               (cond ((< (vdistance (location guard) (feet *player*)) *fine-reach*)
                      (setf (fine-spoken director) T)
                      (stop-walking guard 1.0)
                      (start-talk guard))
                     ((not (eq (brain guard) :walking))
                      (let ((path (nav-path-to (ground-point guard) (feet *player*) (body-radius guard)
                                               (sprite-height guard) (step-height guard) :max-walk *sent-max-walk*)))
                        (when path
                          (setf (path guard) path (brain guard) :walking)))))))))))

(defun check-drawn-blade (dt)
  "The Deepwardens' rule: no weapon in hand (a sword, spear or maul: one the bag holds, not the hands)
in the market or the temple."
  (let* ((s *settlement*)
         (feet (feet *player*))
         (drawn (let ((template (find-weapon (weapon *player*) NIL)))
                  (and template (template-item-p template))))
         (in-zone (and drawn
                       (loop for (name low high) across *level-zones*
                             thereis (and (member name (faction-property :zones s))
                                          (<= (vx low) (vx feet) (vx high)) (<= (vy low) (+ (vy feet) 0.1) (vy high))
                                          (<= (vz low) (vz feet) (vz high)))))))
    (cond ((not in-zone) (setf (rule-grace s) NIL))
          ((null (rule-grace s))
           (setf (rule-grace s) *rule-grace*)
           (hud-say "The watch: ~a Put it away." (faction-property :rule-text s)))
          ((<= (decf (rule-grace s) dt) 0)
           (setf (rule-grace s) (* 2 *rule-grace*))
           (report-crime :rule)))))

(defun raiders ()
  (loop for c across *creatures* when (and (monster-p c) (not (dead c)) (sent c) (typep (quarry c) 'townsfolk)) collect c))

(defun raid-pool ()
  "The wing's monsters that may yet raid: plain fighters outside the town and not raiding now.
Never a summoned one: a necromancer raises skeletons from the same bones as long as it lives, and
they would keep the siege from ever breaking."
  (loop for c across *creatures*
        when (and (monster-p c) (not (dead c)) (not (sent c)) (not (summoned c))
                  (some (lambda (class) (typep c class)) *raid-classes*)
                  (not (in-settlement-p (location c))))
          collect c))

(defun standing-quarters ()
  "The quarters whose keeper still lives, in *QUARTERS*' order."
  (loop for (quarter) in *quarters*
        when (some #'keeper-p (quarter-people quarter)) collect quarter))

(defun nearest-of (people point)
  (let ((best NIL) (best-d 0.0))
    (dolist (c people best)
      (let ((d (vdistance (location c) point)))
        (when (or (null best) (< d best-d)) (setf best c best-d d))))))

(defun start-raid ()
  "Send the wing's nearest raiders at a quarter, each quarter still standing in turn: at the
nearest of its people. With none standing, at the watch's guards."
  (let* ((s *settlement*)
         (centre (let ((b (settlement-block s))) (v* (v+ (map-block-low b) (map-block-high b)) 0.5)))
         (pool (sort (raid-pool) #'< :key (lambda (c) (vdistance (location c) centre))))
         (size (+ (first *raid-size*) (random (1+ (- (second *raid-size*) (first *raid-size*))))))
         (quarters (standing-quarters))
         (quarter (and quarters (nth (mod (raids-started s) (length quarters)) quarters)))
         (targets (if quarter (quarter-people quarter) (settlement-guards))))
    (incf (raids-started s))
    (setf (raid-party s) ()
          (raid-quarter s) quarter)
    (loop for c in pool repeat size
          do (let ((target (nearest-of targets (location c))))
               (when target
                 (set-target c target)
                 (push c (raid-party s))
                 (setf (sent c) T (alert c) (max (alert c) (alert-time))))))
    (if quarter
        (hud-say "The watch: To the ~a! The undercroft is coming!" (quarter-name quarter))
        (hud-say "The watch: To the gates! The undercroft is coming!"))))

(defun run-siege (dt)
  "Raid the town every *RAID-INTERVAL* while the wing has raiders. Once it has none (the player
cleared it, or the raids used them up) the siege is broken for good, which holds the gate."
  (let ((s *settlement*))
    (when (and (eq (settlement-condition s) :besieged) (settlement-guards) (not (siege-broken-p s)))
      (cond ((raid-on-p s)
             (unless (raiders)
               (setf (raid-on-p s) NIL)
               (incf (raids-held s))
               ;; The player's deed only if they fought it: one of its raiders is theirs. It is the
               ;; raided quarter's faction's, which remembers it when the siege breaks.
               (noting-standing
                (lambda ()
                  (hud-say "The watch: They're beaten back!")
                  (when (some #'slain-by-player (raid-party s))
                    (let ((quarter (raid-quarter s)))
                      (when quarter (pushnew quarter (quarters-fought s)))
                      (do-deed *player* :raid-held :key (raids-held s) :quiet T
                                                   :faction (if quarter (quarter-faction quarter) (settlement-faction s)))))))
               (setf (raid-party s) () (raid-quarter s) NIL)))
            ((null (raid-pool))
             (setf (siege-broken-p s) T)
             (noting-standing (lambda ()
                                (hud-say "The undercroft falls quiet. The siege is broken!")
                                (when (broke-siege-p)
                                  (do-deed *player* :siege-broken :quiet T))
                                ;; Each quarter the player fought for and still standing.
                                (dolist (quarter (quarters-fought s))
                                  (when (member quarter (standing-quarters))
                                    (let ((faction (quarter-faction quarter)))
                                      (do-deed *player* :quarter-held :faction faction :key faction :quiet T)))))))
            ((<= (decf (raid-timer s) dt) 0)
             (start-raid)
             (setf (raid-on-p s) T
                   (raid-timer s) *raid-interval*))))))

(defparameter *siege-share* 0.5
  "Of the wing's raiders dead when a siege breaks, the share the player must have killed for the
siege's breaking to be their deed.")

(defun broke-siege-p ()
  "True if the player killed *SIEGE-SHARE* of the wing's raiders now dead: the monsters that could
raid (RAID-POOL's kinds, outside the town), summoned ones never counted."
  (let ((dead 0) (theirs 0))
    (loop for c across *creatures*
          when (and (monster-p c) (dead c) (not (summoned c))
                    (some (lambda (class) (typep c class)) *raid-classes*)
                    (not (in-settlement-p (home c))))
            do (incf dead)
               (when (slain-by-player c) (incf theirs)))
    (and (< 0 theirs) (<= (* *siege-share* dead) theirs))))

(defparameter *zone-message-time* 3.0 "Seconds the line saying whose part of the town the player walks into stays up.")

(defun town-part (point)
  "The part of the town POINT is in: a quarter's zone (*QUARTERS*), :PLAZA for the rest of the town
block, or :WING outside it."
  (let ((zone (zone-at point))
        (block (and *settlement* (settlement-block *settlement*))))
    (cond ((assoc zone *quarters*) zone)
          ((and block (v<= (map-block-low block) point) (v<= point (map-block-high block))) :plaza)
          (T :wing))))

(defun announce-town-part (part)
  "Say whose part of the town the player walked into: a quarter's faction and what it offers, or
the town's name and who holds it."
  (let ((s *settlement*))
    (case part
      (:wing)
      (:plaza (hud-say "~a, held by ~a" (settlement-name s) (faction-property :name s)))
      (T (let ((q (assoc part *quarters*)))
           (hud-say "The ~a, ~a quarter: ~a" (fifth q) (possessive (faction-name (second q))) (sixth q)))))
    (unless (eq part :wing)
      (setf *message-left* (max *message-left* *zone-message-time*)))))

(defun update-town-part (director)
  ;; The first look is silent: arriving, the line has the watch's rule (ANNOUNCE-SETTLEMENT).
  (let ((part (town-part (feet *player*))))
    (unless (eq part (town-zone director))
      (when (town-zone director)
        (announce-town-part part))
      (setf (town-zone director) part))))

(define-handler (settlement-director tick) (dt)
  (when *player*
    (when (<= (decf (director-clock settlement-director) dt) 0)
      (let ((dt *director-step*))
        (setf (director-clock settlement-director) dt)
        (update-prompt settlement-director)
        (when (and *settlement* (eq *game-state* :playing))
          (update-town-part settlement-director))
        (unless (frozen-p) (update-encounters))
        (when (and *settlement* (not (frozen-p)))
          (send-for-fine settlement-director dt)
          (when (eq (faction-property :rule) :no-drawn-weapon)
            (check-drawn-blade dt))
          (when (settlement-hostile *settlement*)
            (dolist (g (settlement-guards))
              (setf (provoked g) T (alert g) (max (alert g) *watch-alert*))))
          (cool-quarters)
          (run-siege dt))))))

;;; The factions follow the player down: on each generated level below the town, what each sends
;;; as the player's standing was on arriving (FACTION-PRESENCE, settlement.lisp, kept in the level's
;;; entry). Guards in the faction's tabard, placed last of all from a random state of the level's,
;;; so the level's own creatures and pickups keep their places:
;;; - :HUNTERS, *HUNTERS* guards sent after the player from a spot mid-level (SENT: they go after
;;;   them as far as they must), hostile as a provoked townsperson is;
;;; - :ALLIES, *ALLIES* guards holding a spot, calm, fighting any monster near their post (monsters
;;;   are hostile to every other side); a monster the player kills near one is the deed of fighting
;;;   beside the faction (:FOUGHT-BESIDE, once a faction);
;;; - :CACHE, the faction's waystone cache on a reward spot (FACTION-CACHE, pickups.lisp), free to
;;;   one it trusts;
;;; - on the boss's level, :CHAMPION, a stronger guard waiting inside the arena's doorway, and
;;;   :BOSS-GUARDS, two guards waiting by the boss on its side (WITH-BOSS): both asleep until the
;;;   arena is sealed (WAKE-ARENA-GUESTS).

(defparameter *hunters* 3 "Guards a faction that hunts the player sends.")
(defparameter *allies* 2 "Guards a faction that honours the player leaves holding a room.")
(defparameter *boss-guards* 2 "Guards each faction that hunts the player stands with the boss.")
(defparameter *champion-health* 140 "The champion's most health.")
(defparameter *champion-damage* '(14 20) "The champion's blow.")

(defun faction-guard (faction at yaw container &key hunting with-boss arena-guest)
  "A guard of FACTION standing at AT facing YAW, off the settlement."
  (let ((guard (make-npc "guard" at yaw :faction faction)))
    (when guard
      (when (or with-boss arena-guest)
        (setf (slot-value guard 'with-boss) with-boss
              (slot-value guard 'arena-guest) arena-guest
              (waiting guard) T))
      (when (or hunting with-boss)
        (setf (provoked guard) T))
      (spawn-creature guard container)
      (when hunting
        (set-target guard *player*)
        (setf (sent guard) T (alert guard) (alert-time)))
      guard)))

(defun points-around (centre n radius height &optional (spacing 1.2))
  "Up to N points round CENTRE, SPACING apart, where a body of RADIUS and HEIGHT fits, clear of
the level's creatures and of each other."
  (let ((points ()))
    (loop for i from 0 below 16
          while (< (length points) n)
          for yaw = (* i (/ (* 2 pi) 8))
          for d = (if (< i 8) spacing (* 2 spacing))
          for at = (vec (+ (vx centre) (* d (sin yaw))) (+ (vy centre) 0.1) (- (vz centre) (* d (cos yaw))))
          do (multiple-value-bind (ci cj ck) (nav-nearest-fitting at radius height :search 1 :reach 0.5)
               (when ci
                 (let ((spot (nav-point ci cj ck)))
                   (when (and (< (abs (- (vy spot) (vy centre))) 1.0)
                              (loop for c across *creatures*
                                    never (< (vdistance (location c) spot) (+ radius (body-radius c) 0.1)))
                              (loop for p in points never (< (vdistance p spot) (+ radius radius 0.1))))
                     (push spot points))))))
    (nreverse points)))

(defun presence-spot (spots random low high)
  "One of SPOTS (by distance from the spawn point) between LOW and HIGH of the way along them,
drawn from RANDOM, or NIL."
  (when spots
    (let* ((n (length spots))
           (from (floor (* low n)))
           (to (max (1+ from) (ceiling (* high n)))))
      (nth (min (1- n) (+ from (random (- to from) random))) spots))))

(defun block-points (radius height)
  "For each placed block but the start and the arena, the cell nearest its middle, on its lowest
storey, that a body of RADIUS and HEIGHT fits and the player can walk to: where the factions'
people stand. By distance from the spawn point."
  (let ((seen (multiple-value-bind (i j k) (nav-nearest-fitting *spawn-point* *player-radius* *player-height*)
                (and i (nav-reached i j k *player-radius* *player-height* *step-height*))))
        (start (map-block-at (vx *spawn-point*) (+ (vy *spawn-point*) 0.1) (vz *spawn-point*)))
        (points ()))
    (when seen
      (loop for block across *map-blocks*
            for low = (map-block-low block) for high = (map-block-high block)
            for at = (vec (* 0.5 (+ (vx low) (vx high))) (+ (vy low) 0.6) (* 0.5 (+ (vz low) (vz high))))
            unless (or (eq block start) (and *arena* (eq block (arena-block *arena*))))
              do (multiple-value-bind (i j k) (nav-nearest-fitting at radius height :search 6 :reach 1.0)
                   (when (and i (= 1 (sbit seen (nav-index i j k))))
                     (push (nav-point i j k) points)))))
    (sort points #'< :key (lambda (p) (vdistance p *spawn-point*)))))

(defun place-faction-presence (container)
  "The factions' people on this level (FACTION-PRESENCE in its entry): see above."
  (let ((presence (getf (current-level-entry) :presence)))
    (when (and presence *nav-grid*)
      (let* ((random (sb-ext:seed-random-state (logxor (or *last-level-seed* 0) #xFAC7)))
             ;; Names and sprites (MAKE-NPC) from it too, so a load makes the same people.
             (*block-random* random)
             (*nav-hazards* :avoid)
             (spots (sort (free-pickup-spots) #'<
                          :key (lambda (spot) (vdistance (getf spot :position) *spawn-point*))))
             (rewards (remove :floor spots :key (lambda (spot) (getf spot :tier))))
             (r 0.35) (h *townsfolk-height*)
             (floors (block-points r h)))
        (loop for (faction what) in presence
              do (ecase what
                   (:hunters
                    (let ((spot (presence-spot floors random 0.4 0.7)))
                      (when spot
                        (dolist (at (points-around spot *hunters* r h))
                          (faction-guard faction at (random (* 2 pi) random) container :hunting T))
                        (setf floors (remove spot floors)))))
                   (:allies
                    (let ((spot (presence-spot floors random 0.25 0.6)))
                      (when spot
                        (dolist (at (points-around spot *allies* r h))
                          (faction-guard faction at (random (* 2 pi) random) container))
                        (setf floors (remove spot floors)))))
                   ((:cache :hidden-cache)
                    ;; A hidden cache (a read letter told of it, encounters.lisp) is marked on the map.
                    ;; On the pedestal of its own room (encounters.lisp), else on a spot.
                    (let* ((room (take-cache-spot faction))
                           (spot (presence-spot rewards random 0.2 0.9))
                           (point (cond (room)
                                        (spot (getf spot :position))
                                        (T (presence-spot floors random 0.2 0.9)))))
                      (when point
                        (add-faction-cache container faction point)
                        (when (eq what :hidden-cache) (reveal-map-at point))
                        (cond (room)
                              (spot (setf rewards (remove spot rewards)))
                              (T (setf floors (remove point floors)))))))
                   ((:champion :boss-guards)
                    (when *arena*
                      (let* ((door (arena-door *arena*))
                             (boss (arena-boss *arena*))
                             (champion (eq what :champion))
                             (centre (if (or champion (null boss))
                                         (multiple-value-bind (dx dz) (direction-step (connector-direction door))
                                           (let ((p (connector-location door)))
                                             (vec (- (vx p) (* 4 dx)) (vy p) (- (vz p) (* 4 dz)))))
                                         (location boss))))
                        (dolist (at (points-around centre (if champion 1 *boss-guards*) r h (if champion 0.6 2.5)))
                          (let ((guard (faction-guard faction at 0.0 container :with-boss (not champion) :arena-guest T)))
                            (when (and guard champion)
                              (setf (max-health guard) *champion-health*
                                    (health guard) *champion-health*
                                    (slot-value guard 'attack-damage) *champion-damage*
                                    (slot-value guard 'npc-name) (format NIL "the champion of ~a" (faction-name faction)))))))))))))))

(defun wake-arena-guests (&optional (wake T))
  "The arena is sealed (WAKE) or open again: those waiting in it wake, or sleep again as built."
  (loop for c across *creatures*
        when (and (typep c 'townsfolk) (arena-guest c) (not (dead c)))
          do (setf (waiting c) (not wake))
             (when (and wake (with-boss c))
               (set-target c *player*)
               (setf (alert c) (alert-time)))))

(defun presence-note ()
  "What the message line says on arriving at a level the factions follow the player down to: a
list of lines, shown one after another."
  (let ((lines (loop for (faction what) in (getf (current-level-entry) :presence)
                     for line = (case what
                                  (:hunters (format NIL "Guards of ~a are hunting you." (faction-name faction)))
                                  (:allies (format NIL "Guards of ~a are holding a room on this level." (faction-name faction)))
                                  (:cache (format NIL "~a left you a cache on this level." (faction-title faction)))
                                  (:hidden-cache (format NIL "The letter's cache of ~a is marked on your map." (faction-name faction)))
                                  (:champion (format NIL "The champion of ~a is waiting inside the boss's arena." (faction-name faction)))
                                  (:boss-guards (format NIL "Guards of ~a stand with the boss." (faction-name faction))))
                     when line collect line)))
    lines))
