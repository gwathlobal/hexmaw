(in-package #:hexmaw)

;;; Saving and loading generated runs, as a roguelike does: a run has one save, which the game
;;; writes itself (as each level is reached, and when the player leaves the run) and deletes
;;; when the run ends, in death or victory. A save doesn't store the level: the generator
;;; draws only from its seeded state, so the seed and the generator's settings build it
;;; again, with the same monsters in the same order in *CREATURES*. What changed in play
;;; is laid over it: the player, every creature, every effect in flight (projectiles,
;;; circles, impacts), the blood pool, hit-stop and the random state, so a load is the
;;; moment it was saved, and nothing coming at the player goes away with it.
;;;
;;; A save is two plists, printed readably and read back with *READ-EVAL* NIL: a small header
;;; (RUN-HEADER), all the menus read, then what the run holds (RUN-RECORD). Objects are
;;; saved as alists of their SAVED-SLOTS; references between them are tagged lists
;;; (ENCODE-VALUE), so a list whose first element is :VEC, :PLAYER, :CREATURE, :SPELL,
;;; :ABILITY or :ANIMATION is a reference, not data. A new kind of state that changes in
;;; play needs its slot in SAVED-SLOTS, and a new kind of object an ENCODE-VALUE case.

(defun default-save-directory ()
  "The checkout's saves/ in development, so a test game never touches the player's runs or another
checkout's; in a release version saves/ in the user directory."
  (if *debug-version*
      (merge-pathnames "saves/" (root))
      (merge-pathnames "saves/" (user-directory))))

(defparameter *save-directory* (default-save-directory)
  "Where saves live. A standalone build finds it again as it starts (dist.lisp).")
(defparameter *save-version* 5 "Bumped when old saves can no longer be read.")
(defparameter *autosave* T "Whether a new run gets a save. The self-test (dist.lisp) turns it off.")
(defparameter *saved-generator-settings*
  '(*generator-rooms* *generator-attempts* *corridor-run* *generator-storeys* *generator-blocks* *spawn-pool*
    *river-length* *max-rivers* *high-length* *max-high-networks* *flooded-length* *max-flooded-networks*
    *canal-length* *max-canals* *frozen-length* *max-frozen-rivers* *start-clearance* *spawn-skip-scale* *elite-chance*)
  "The variables besides the seed that decide a generated level.")

(defparameter *level-setting-keys*
  '((:rooms . *generator-rooms*) (:pool . *spawn-pool*) (:skip-scale . *spawn-skip-scale*)
    (:elite-chance . *elite-chance*))
  "Which of *SAVED-GENERATOR-SETTINGS* a level of *RUN-LEVELS* sets, by its key.")

(defun level-settings (entry)
  "The generator's settings for a level of a run, ENTRY (of RUN-LEVELS), as an alist of those
variables: what the entry sets by key (*LEVEL-SETTING-KEYS*), its own :SETTINGS (the
settlement's), else their values."
  (let ((own (getf entry :settings)))
    (loop for var in *saved-generator-settings*
          for key = (car (rassoc var *level-setting-keys*))
          collect (cons var (cond ((assoc var own) (cdr (assoc var own)))
                                  (key (getf entry key (symbol-value var)))
                                  (T (symbol-value var)))))))

;;; A run's save is run-<n>.sav.

(defun run-save-number (path)
  "The N of PATH if it names a run's save, run-<n>.sav, or NIL."
  (let ((name (pathname-name path)))
    (when (and (stringp name) (equal (pathname-type path) "sav")
               (< 4 (length name)) (string= "run-" name :end2 4)
               (every #'digit-char-p (subseq name 4)))
      (parse-integer name :start 4))))

(defun run-save-files ()
  (remove-if-not #'run-save-number (uiop:directory-files *save-directory*)))

(defun new-run-save-path ()
  (let ((highest (reduce #'max (run-save-files) :key #'run-save-number :initial-value 0)))
    (merge-pathnames (format NIL "run-~d.sav" (1+ highest)) *save-directory*)))

(defun begin-run-save ()
  "Give the run being started a save of its own. The file is first written once its level is up."
  (setf *run-save* (when *autosave* (new-run-save-path))))

;;; Object state.

(defgeneric saved-slots (object)
  (:documentation "The slots of OBJECT that change in play, which a save keeps.")
  (:method-combination append :most-specific-last))

(defmethod saved-slots append ((actor whirlable))
  '(whirl-angle whirl-radius whirl-lift whirl-time whirl-hold whirl-stuck flung spat-timer))

(defmethod saved-slots append ((player player))
  '(feet rotation velocity grounded eye health pain restore-flash restored burn-timer wading swimming climbing breath drown-timer
    mana inventory quickslot stamina winded cast-timer cast-time
    pending-spell weapon wanted-weapon weapon-lower swing-time swing-pending
    charge-time blow-charge
    block-raise bash-time bash-pending weapon-jolt guard-broken run-time damage-taken level-records
    reputation max-health max-mana max-stamina blessed
    known-effects hotbar-cells offhand-cells wanted-slot held-rune enchantments cast-hand cast-held overcharge
    snare snare-guard))

;; Preserve the spell on screen independently of a queued switch. A forged spell in
;; the bag must remain the very same object for WEAPON-IN-HAND-P after loading.
(defun held-rune (player)
  (let ((spell (held-spell player)))
    (when spell
      (or (position spell (inventory player) :key #'stack-spell) spell))))

(defun (setf held-rune) (value player)
  (setf (held-spell player) (if (integerp value)
                                (stack-spell (nth value (inventory player)))
                                value)))

(defmethod saved-slots append ((actor afflicted))
  '(statuses))

(defmethod saved-slots append ((creature creature))
  '(location facing home health brain alert look-timer replan-timer attack-time attack-pending
    idle-timer path stuck walk-distance momentum flight stagger flash brace burn-timer dead bleeding
    drip-timer gibbed rising stirring thaw reel bash-poise flanking flank-timer
    sidestep sidestep-side sidestep-flipped slot-yaw slot-bans slot-ban-timer quarry sent summoner
    grudge grudge-from grudge-count grudge-time))

(defmethod saved-slots append ((flyer flyer))
  '(dive-direction dive-left downed landed launching landed-dead fall-speed bob-phase))

(defmethod saved-slots append ((user ability-user))
  '(ability cooldowns))

;; Its roots are ROOT-STATE, an accessor that turns its carpets into plain data and back
;; (bloodroot.lisp).
(defmethod saved-slots append ((bloodroot bloodroot))
  '(root-state glut drain-carry drain-timer stand heal-carry last-bloom drinks gulp burrow))


(defmethod saved-slots append ((knight knight))
  '(charge charge-yaw charge-left charge-stall charge-bowled crash-pose))

(defmethod saved-slots append ((necromancer necromancer))
  '(raise-target))

(defmethod saved-slots append ((hag rime-hag))
  '(wary blizzard blizzard-sense))

(defmethod saved-slots append ((wraith gale-wraith))
  '(tempest-point))

(defmethod saved-slots append ((riftwalker riftwalker))
  '(blink-cooldown blink-timer pounce call-target call-point))

(defmethod saved-slots append ((votary arc-votary))
  '(pulse-timer lost-timer static-charge recoil charge-idle))

(defmethod saved-slots append ((sign rift-sign))
  '(caster centre))

(defmethod saved-slots append ((sigil summon-sigil))
  '(caster centre burst))

(defmethod saved-slots append ((boss boss))
  '(powers dormant enraged boss-power power-cooldowns power-gap power-point roar))

(defmethod saved-slots append ((imp imp))
  '(downed knocked pounce-struck flank-leaping shriek shrieked fleeing cornered stolen))

(defmethod saved-slots append ((leaper leaper))
  '(attack-kind leap-from leap-to leap-apex leap-duration leap-time airborne falling fall-speed
    impaled recover leap-cooldown))

(defmethod saved-slots append ((sprite fx-sprite))
  '(animation location age))

(defmethod saved-slots append ((projectile spell-projectile))
  '(spell caster launcher homing homing-target projectile-velocity submerged evade-asked gust))

(defmethod saved-slots append ((circle spell-circle))
  '(spell caster centre struck rings-left))

(defmethod saved-slots append ((storm firestorm))
  '(target burning fading pulse-timer))

(defmethod saved-slots append ((acolyte acolyte))
  '(swallowed))

(defmethod saved-slots append ((nova spell-nova))
  '(spell caster centre floor-y reach victims))

;; CAUGHT isn't a slot: what it holds is noted on them, and it links them up again.
(defmethod saved-slots append ((vortex spell-vortex))
  '(spell caster centre heading route replan ceiling puff-timer caught))

(defmethod saved-slots append ((sign gale-sign))
  '(caster centre))

(defmethod saved-slots append ((settlement settlement))
  '(condition strikes fine fine-left hostile sacked-by stock trained quest raid-timer raids-held raid-on siege-broken rule-grace))

(defmethod saved-slots append ((townsfolk townsfolk))
  '(provoked last-assault))

(defun settlement-record (settlement)
  "What a save keeps of SETTLEMENT: what it was built as, and what has changed since."
  (list :built (list :faction (settlement-faction settlement) :condition (built-condition settlement))
        :state (object-state settlement)))

(defun animation-name (animation)
  (loop for name being the hash-keys of *fx-animations* using (hash-value value)
        when (eq value animation) return name
        finally (error "~s isn't a defined effect animation." animation)))

(defun encode-value (value)
  "VALUE as data that prints readably: vectors as (:VEC ...), objects as references."
  (typecase value
    ((or number symbol string character) value)
    (vec2 (list :vec (vx value) (vy value)))
    (vec3 (list :vec (vx value) (vy value) (vz value)))
    (vec4 (list :vec (vx value) (vy value) (vz value) (vw value)))
    (player (list :player))
    (creature (list :creature (or (position value *creatures*)
                                  (error "~a isn't in *CREATURES*." value))))
    ;; A spell of *SPELLS* by name, one the player forged by what it holds.
    (spell (if (eq value (gethash (spell-name value) *spells*))
               (list :spell (spell-name value))
               (list :forged (spell-spec value))))
    (status (list :status (status-kind value) (status-element value) (status-magnitude value)
                  (status-left value) (status-timer value) (status-owed value)
                  (encode-value (status-caster value)) (status-duration value)))
    (ability (list :ability (ability-name value)))
    ;; A weapon the player owns (weapons.lisp), by its template's name.
    (weapon-item (list :weapon-item (weapon-item-kind value) (encode-value (weapon-item-enchantment value))))
    (fx-animation (list :animation (animation-name value)))
    (cons (mapcar #'encode-value value))
    (T (error "Don't know how to save ~s." value))))

(defun decode-value (data owner)
  "The value DATA was encoded from. OWNER is the object whose slot it fills, for
references that are relative to it (an ability)."
  (if (consp data)
      (case (first data)
        (:vec (apply #'vec (rest data)))
        (:player *player*)
        (:creature (aref *creatures* (second data)))
        (:spell (find-spell (second data)))
        (:forged (spec-spell (second data)))
        ;; A save from before statuses kept their duration has none: LEFT stands in.
        (:status (destructuring-bind (kind element magnitude left timer owed caster &optional duration) (rest data)
                   (make-instance 'status :kind kind :element element :magnitude magnitude :left left
                                          :duration (or duration left)
                                          :timer timer :owed owed :caster (decode-value caster owner))))
        (:ability (or (find-ability owner (second data)) (error "~a has no ability ~s." owner (second data))))
        (:animation (find-fx-animation (second data)))
        (:weapon-item (make-weapon-item (second data) (decode-value (third data) owner)))
        (T (mapcar (lambda (d) (decode-value d owner)) data)))
      data))

;; A saved name is a slot, or where the object has no slot by that name an accessor:
;; Trial keeps an entity's LOCATION in its transform.
(defun saved-value (object name)
  (if (slot-exists-p object name)
      (and (slot-boundp object name) (slot-value object name))
      (funcall name object)))

(defun (setf saved-value) (value object name)
  (if (slot-exists-p object name)
      (setf (slot-value object name) value)
      (funcall (fdefinition (list 'setf name)) value object)))

(defun object-state (object)
  (loop for name in (saved-slots object)
        collect (cons name (encode-value (saved-value object name)))))

(defparameter *renamed-saved-slots* '((spear-jolt . weapon-jolt))
  "Saved names an older save may have, each with the name it is saved by now.")

(defun restore-state (object state)
  "Set OBJECT's slots from STATE (OBJECT-STATE's alist), skipping those it no longer has. A name an
older save used is read as its new one (*RENAMED-SAVED-SLOTS*). A vector is written in place, since
some slots have only a reader."
  (loop for (saved . data) in state
        for name = (or (cdr (assoc saved *renamed-saved-slots*)) saved)
        when (or (slot-exists-p object name) (fboundp name))
          do (let ((value (decode-value data object))
                   (old (saved-value object name)))
               (if (and (typep old '(or vec2 vec3 vec4)) (eq (class-of old) (class-of value)))
                   (v<- old value)
                   (setf (saved-value object name) value)))))

;; SBCL prints a random state with #., which a save can't be read with, so it keeps the
;; state's words.
(defun random-state-words (state)
  (coerce (sb-kernel::random-state-state state) 'simple-vector))

(defun (setf random-state-words) (words state)
  (replace (sb-kernel::random-state-state state) words)
  words)

;;; What a save holds.

(defun level-layout ()
  "The generated level's cells and the block in each, in a fixed order."
  (sort (loop for cell being the hash-keys of *level-cells* using (hash-value name)
              collect (cons cell name))
        (lambda (a b)
          (loop for x in (car a) for y in (car b)
                do (cond ((< x y) (return T))
                         ((> x y) (return NIL)))))))

(defun level-effects ()
  "The effects in flight: projectiles, circles, impacts and bursts; not the HUD, torches, pickups or
status auras, which come back from their statuses."
  (let ((effects ()))
    (when (and +main+ (scene +main+))
      (for:for ((entity over (scene +main+)))
        (when (and (typep entity 'fx-sprite) (not (typep entity '(or hud-element torch pickup status-aura carried-loot
                                                                       storm-flame falling-cinder snare-sprite burrow-root)))
                   (container entity))
          (push entity effects))))
    (nreverse effects)))

(defun effect-record (effect)
  (let ((glow (find effect *lamps* :key #'source)))
    (list :class (type-of effect)
          :state (object-state effect)
          :glow (when glow (list (encode-value (color glow)) (radius glow))))))

(defun blood-record (pool)
  (flet ((v (array) (coerce array 'simple-vector)))
    (list :state (v (pool-state pool)) :frame (v (pool-frame pool)) :side (v (pool-side pool))
          :scales (v (pool-scales pool)) :positions (v (pool-positions pool))
          :velocities (v (pool-velocities pool)) :ages (v (pool-ages pool))
          :cursor (pool-cursor pool) :splat-count (splat-count pool) :gib-count (gib-count pool))))

(defun run-summary ()
  (let ((built (remove-if-not #'monster-p *creatures*)))
    (list :slain (count-if #'dead built) :monsters (length built))))

(defun run-header ()
  "What the menus show of the run, read without the rest of its save."
  (list :version *save-version*
        :saved (get-universal-time)
        :depth *run-depth*
        :run-length (run-length)
        :summary (run-summary)
        :run-seed (current-run-seed)))

(defun run-record ()
  (list :seed *last-level-seed*
        :depth *run-depth*
        :run-seed (current-run-seed)
        ;; What the level was built with and from, not RUN-LEVELS now: a load builds the same.
        :generator *level-generator-settings*
        ;; The level's entry in the run (RUN-LEVELS): its core and exit, and its rules.
        :level *level-entry*
        :layout (level-layout)
        :globals (list :hit-stop *hit-stop*
                       :light-clock *light-clock*
                       :random (random-state-words *random-state*)
                       :roll-random (random-state-words *roll-random*))
        :player (object-state *player*)
        :creatures (loop for creature across *creatures*
                         collect (list :class (type-of creature)
                                       :summoned (summoned creature)
                                       :state (object-state creature)))
        :effects (mapcar #'effect-record (level-effects))
        :blood (when *blood-pool* (blood-record *blood-pool*))
        ;; The skins over floors and walls (skins.lisp): a rime hag's ice.
        :skins (mapcar #'skin-record (remove-if-not #'container *skins*))
        ;; The blocks the automap shows, by placement order (map-view.lisp).
        :map (revealed-block-indices)
        ;; The seed places the pickups again; a save older than them has none taken.
        :pickups (taken-pickup-indices)
        ;; What those indices name, so a save from before the pickups were scattered another
        ;; way doesn't mark the wrong ones taken (SAVE-MATCHES-LEVEL-P).
        :pickup-kinds (built-pickup-kinds)
        ;; The windows broken (glass.lisp), by index, and how many the level has, so a level
        ;; built with other windows breaks none.
        :panes (broken-pane-indices)
        :pane-count (length *panes*)
        ;; What imps dropped (imp.lisp), which the seed doesn't place.
        :drops (dropped-pickups)
        ;; Whether the gate has dropped behind the player (boss.lisp).
        :arena (when *arena* (list :sealed (sealed *arena*)))
        ;; What the settlement was built as, so the load places the same townsfolk, and what
        ;; has happened to it since (settlement.lisp).
        :settlement (when *settlement* (settlement-record *settlement*))))

;;; Files.

(defmacro with-save-syntax (&body body)
  `(with-standard-io-syntax
     (let ((*package* (find-package '#:hexmaw))
           (*read-eval* NIL))
       ,@body)))

(defun write-save (path header record)
  "Write HEADER and then RECORD to PATH through a temporary file, so a crash leaves the old save whole."
  (let ((tmp (make-pathname :type "tmp" :defaults path)))
    (ensure-directories-exist path)
    (with-open-file (out tmp :direction :output :if-exists :supersede)
      (with-save-syntax
        (prin1 header out)
        (terpri out)
        (prin1 record out)
        (terpri out)))
    (uiop:rename-file-overwriting-target tmp path)))

(defun read-header (in path)
  "The header at the start of the save open on IN, or NIL if it isn't one of this version's."
  (let ((header (with-save-syntax (read in))))
    (if (and (listp header) (eql *save-version* (getf header :version)) (integerp (getf header :saved)))
        header
        (progn (v:warn :hexmaw "~a isn't a save of version ~d; ignored." path *save-version*)
               NIL))))

(defun read-save-header (path)
  "The header of the save at PATH, or NIL if there is none or it can't be read."
  (handler-case (with-open-file (in path :if-does-not-exist NIL)
                  (when in (read-header in path)))
    (error (e)
      (v:warn :hexmaw "Can't read ~a: ~a" path e)
      NIL)))

(defun read-save (path)
  "The run saved at PATH (RUN-RECORD), or NIL if there is none or it can't be read."
  (handler-case (with-open-file (in path :if-does-not-exist NIL)
                  (when (and in (read-header in path))
                    (with-save-syntax (read in))))
    (error (e)
      (v:warn :hexmaw "Can't read ~a: ~a" path e)
      NIL)))

(defun run-saves ()
  "Every run's save that can be read, as (PATH . HEADER), the one played last first."
  (flet ((later-p (a b)
           (let ((a-saved (getf (cdr a) :saved))
                 (b-saved (getf (cdr b) :saved)))
             (if (= a-saved b-saved)        ; the same second
                 (> (run-save-number (car a)) (run-save-number (car b)))
                 (> a-saved b-saved)))))
    (sort (loop for path in (run-save-files)
                for header = (read-save-header path)
                when header collect (cons path header))
          #'later-p)))

(defun save-label (header)
  "A Load game row: how far the run had got and when it was saved."
  (multiple-value-bind (s min h d mon) (decode-universal-time (getf header :saved))
    (declare (ignore s))
    (let ((summary (getf header :summary)))
      (format NIL "Level ~d of ~d, ~d/~d slain, ~d ~a ~2,'0d:~2,'0d"
              (getf header :depth) (getf header :run-length) (getf summary :slain) (getf summary :monsters)
              d (aref #("Jan" "Feb" "Mar" "Apr" "May" "Jun" "Jul" "Aug" "Sep" "Oct" "Nov" "Dec") (1- mon))
              h min))))

(defun remove-old-saves ()
  "Delete what versions before a save a run left in *SAVE-DIRECTORY*: the three slots and the
quicksave, by those names only."
  (dolist (name '("slot-1" "slot-2" "slot-3" "quick"))
    (dolist (type '("sav" "tmp"))
      (let ((path (merge-pathnames (make-pathname :name name :type type) *save-directory*)))
        (handler-case (when (uiop:delete-file-if-exists path)
                        (v:info :hexmaw "Deleted ~a, a save from before runs had their own." path))
          (error (e)
            (v:warn :hexmaw "Can't delete ~a: ~a" path e)))))))

;;; Saving.

(defun can-save-p ()
  "True if the run in play has a save and there is something to put in it: not on the menu, while a
level is built or a save restored, nor once the run is over."
  (and *run-save* (eq *level* :generated) *last-level-seed*
       *player* (< 0 (health *player*))
       (not *pending-load*)
       (member *game-state* '(:playing :paused :map :inventory :talk :forge))))

(defun save-run ()
  "Write the run in play to its save (*RUN-SAVE*). True if it was written."
  (when (can-save-p)
    (handler-case (progn (write-save *run-save* (run-header) (run-record))
                         (v:info :hexmaw "Saved to ~a." *run-save*)
                         T)
      (error (e)
        (v:warn :hexmaw "Saving to ~a failed: ~a" *run-save* e)
        NIL))))

(defun delete-run-save ()
  "The run is over: its save goes, and it saves no more."
  (when *run-save*
    (handler-case (when (uiop:delete-file-if-exists *run-save*)
                    (v:info :hexmaw "The run is over: deleted ~a." *run-save*))
      (error (e)
        (v:warn :hexmaw "Can't delete ~a: ~a" *run-save* e)))
    (setf *run-save* NIL)))

;;; Loading: LOAD-GAME starts a run as START-LEVEL does; BUILD-LEVEL builds the saved
;;; seed (GENERATE-SAVED-LEVEL), and SETUP-SCENE ends with RESTORE-RUN.

(defun load-game (path)
  "Load the run saved at PATH, which goes on saving there. True if there was one to load."
  (let ((save (read-save path)))
    (cond (save
           ;; After START-LEVEL, which drops any load still pending and starts at the top.
           (start-level :generated)
           (setf *pending-load* save
                 *run-save* path
                 *run-depth* (getf save :depth)
                 *run-seed* (getf save :run-seed))
           T)
          (T
           (v:warn :hexmaw "~a holds no run that can be loaded." path)
           NIL))))

(defun save-apart ()
  "For a run whose save couldn't be restored, so its level started fresh: a save of its own, or the
next autosave would write the fresh start over all the run had."
  (when *run-save*
    (v:warn :hexmaw "~a is left as it was; the fresh start saves apart from it." *run-save*)
    (setf *run-save* (new-run-save-path)
          *autosave-due* T)))

(defun generate-saved-level (container save)
  (generate-run-level container (getf save :depth) (getf save :seed) (getf save :generator)
                      :settlement (getf (getf save :settlement) :built)
                      :entry (getf save :level)))

(defun built-pickup-kinds ()
  "The kinds of the pickups the level was built with, in order: what a save's taken indices name."
  (loop for i from 0 below (min *built-pickups* (length *pickups*))
        collect (pickup-kind (aref *pickups* i))))

(defun save-matches-level-p (save)
  "True if the level just built is the one SAVE was made on: the same cells and creatures, and the
same pickups, which a save older than :PICKUP-KINDS can't tell, so its level starts fresh."
  (let ((built (getf save :creatures)))
    (and (equal (getf save :layout) (level-layout))
         (equal (loop for c in built unless (getf c :summoned) collect (getf c :class))
                (map 'list #'type-of *creatures*))
         (equal (getf save :pickup-kinds '(:none)) (built-pickup-kinds)))))

(defun restore-effect (record scene)
  (let* ((state (getf record :state))
         (class (getf record :class))
         (initargs (loop for (slot initarg) in '((animation :animation) (spell :spell) (centre :centre))
                         for entry = (assoc slot state)
                         when entry append (list initarg (decode-value (cdr entry) NIL))))
         (effect (apply #'make-instance class initargs)))
    (restore-state effect state)
    ;; Before saves kept the launcher, the current caster was the only shooter recorded.
    (when (and (typep effect 'spell-projectile) (not (assoc 'launcher state)))
      (setf (launcher effect) (caster effect)))
    (enter effect scene)
    (destructuring-bind (&optional color radius) (getf record :glow)
      (when color
        (attach-glow effect (decode-value color NIL) radius)))
    ;; A circle lights itself on its first tick until it strikes; after, it keeps the
    ;; lamp it had, and its aurora is already gone.
    (when (and (typep effect 'spell-circle) (struck effect))
      (light-circle effect)
      (drop-aurora effect))))

(defun restore-blood (pool record)
  (loop for (key array) on '(:state pool-state :frame pool-frame :side pool-side :scales pool-scales
                             :positions pool-positions :velocities pool-velocities :ages pool-ages)
          by #'cddr
        do (let* ((target (funcall array pool))
                  (type (array-element-type target)))
             (fill target (coerce 0 type))
             (map-into target (lambda (x) (coerce x type)) (getf record key))))
  (setf (pool-cursor pool) (mod (getf record :cursor) (pool-size pool))
        (splat-count pool) (getf record :splat-count)
        (gib-count pool) (getf record :gib-count)))

(defun restore-saved-objects (save scene)
  (let ((records (getf save :creatures)))
    ;; Raised skeletons first, so every creature reference has its index.
    (dolist (record records)
      (when (getf record :summoned)
        (spawn-creature (make-instance (getf record :class) :summoned T) scene)))
    (restore-state *player* (getf save :player))
    (migrate-bindings *player*)
    (migrate-weapon-items *player*)
    (migrate-enchantments *player*)
    (migrate-known-effects *player*)
    ;; A save keeps what is on screen (HELD-RUNE) apart from a switch queued to the wanted slot.
    ;; One older than that kept only the wanted slot's rune: take what that slot holds in hand,
    ;; or its weapon and spell might not agree (the casting hands up with no spell).
    (if (assoc 'held-rune (getf save :player))
        (sync-wanted *player*)
        (settle-held *player*))
    (place-camera *player*)
    (loop for record in records
          for creature across *creatures*
          do (restore-state creature (getf record :state))
             (update-creature-look creature)))
  (dolist (record (getf save :effects))
    (restore-effect record scene))
  (when (and *blood-pool* (getf save :blood))
    (restore-blood *blood-pool* (getf save :blood)))
  (dolist (record (getf save :skins))
    (restore-skin (getf record :class) record scene))
  (reveal-block-indices (getf save :map))
  ;; Before the pickups: what the settlement holds decides which of them are there.
  (let ((settlement (getf (getf save :settlement) :state)))
    (when (and settlement *settlement*)
      (restore-state *settlement* settlement)))
  (take-pickups-at (getf save :pickups))
  (when (eql (getf save :pane-count) (length *panes*))
    (break-panes-at (getf save :panes)))
  (restore-dropped-pickups scene (getf save :drops))
  (let ((globals (getf save :globals)))
    (setf *hit-stop* (getf globals :hit-stop)
          *light-clock* (getf globals :light-clock))
    ;; Last: making the effects above draws on RANDOM.
    (setf (random-state-words *random-state*) (getf globals :random)
          (random-state-words *roll-random*) (getf globals :roll-random))))

(defun restore-run (scene)
  "Lay the pending save over the level SETUP-SCENE has just built, and pause there."
  (let ((save *pending-load*))
    (setf *pending-load* NIL)
    (cond ((not (save-matches-level-p save))
           (v:warn :hexmaw "This save's level has changed since (the blocks, generator or pickups differ); starting it fresh.")
           NIL)
          (T
           (handler-case (progn (restore-saved-objects save scene)
                                (when (getf (getf save :arena) :sealed)
                                  (seal-arena :instant T)))
             (error (e)
               (v:warn :hexmaw "Restoring the save failed: ~a" e)
               (return-from restore-run NIL)))
           ;; Paused, so the player sees where they are before anything moves.
           (setf *game-state* :paused)
           (release-mouse *player*)
           T))))
