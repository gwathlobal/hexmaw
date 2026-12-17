(in-package #:hexmaw)

;;; The boss at the end of a run: an empowered form of one of the monsters, waiting
;;; in the arena block the last level ends in. It is drawn about 3 m tall, glowing, and
;;; keeps its kind's own attacks, with its kind's kit of powers on top (KIT-POWERS): its signature
;;; and a second power from the start, its phase-two power when it enrages at half health. Which
;;; kind, which second power and its name come from the run's seed (BOSS-FOR-RUN), so a run always
;;; meets the same boss, and knows it before its last level is built.
;;;
;;; It sleeps (DORMANT-P: it neither thinks nor takes harm) until the player is
;;; *ARENA-TRIGGER-DEPTH* inside the arena's doorway. Then the gate drops behind them
;;; (SEAL-ARENA), and it hunts for good. Killing it wins the run (WIN-RUN): the victory
;;; screen comes up *VICTORY-DELAY* after its death animation is over.
;;;
;;; A power is a BOSS-POWER: an attack with its own frame times and cooldown, run through
;;; the creature's attack machinery (SPECIAL-ATTACK starts it, the attack readers answer for
;;; it while BOSS-POWER names it), or a passive that changes the boss while it has it. The shared
;;; powers are here; a kind's own (its phase two, mostly) are in its file, with DEFINE-BOSS-POWER
;;; (monster.lisp). DENY says which kinds and traits a power never suits, which *BOSS-OVERRIDE*'s
;;; tests may still give.
;;;
;;; Its fight has a grammar (omens.lisp): every announced move (a power, or one of its kind's own
;;; that its template's :TELLS names) winds up for one fixed time, at least *BOSS-MIN-WINDUP*,
;;; coloured by its omen, and leaves a window after it; its powers come in the order they were
;;; drawn (the rotation), each when the player stands in its band.

(defparameter *boss-kinds*
  '("imp" "acolyte" "knight" "harpy" "necromancer" "ogre" "gale-wraith" "riftwalker" "rime-hag" "arc-votary"
    "bloodroot")
  "The kinds a boss can be, as a spawn names them, in the order a seed draws from: changing it
changes every seed's boss. Every kind is as likely. What each is as a boss (its class, title, size and
traits) is its template's (DEFINE-MONSTER's :BOSS, monster.lisp).")

(defparameter *boss-override* NIL
  "For testing, what every boss then is: a kind from *BOSS-KINDS*, with its kit's first second power,
(\"ogre\"); with the second power named, (\"ogre\" :summon); or with its powers named whatever its kit,
the last its phase two, (\"ogre\" :fire-volley :summon :blink). NIL for the run's.")

(defparameter *boss-health* 575)
(defparameter *boss-pain-chance* 1
  "Percent: hardly a hit makes it flinch, so it can't be held; a weapon's pain bonus still adds.")
(defparameter *boss-damage-scale* 1.5 "Its melee blow's damage against its kind's.")
(defparameter *boss-max-knockback* 0.2 "Most of a blow's knockback it takes.")
(defparameter *boss-max-radius* 1.3 "Widest its body gets, scaled up.")
(defparameter *boss-hover* 1.0 "Metres over the floor a flying boss keeps, so its body is in the sword's reach.")
(defparameter *boss-power-gap* 1.5 "Seconds after a power before it may start another: its own attacks get a turn.")
(defparameter *boss-enrage-at* 0.5 "Share of its health at which it enrages.")
(defparameter *boss-enrage-speed* 1.25 "How much faster it moves enraged.")
(defparameter *boss-enrage-attack-speed* 1.15 "How much faster its attacks run enraged.")
(defparameter *boss-enrage-pause* 0.6 "Its pauses after attacks, enraged, against before.")
(defparameter *boss-enrage-cooldown* 0.75 "Its powers' cooldowns, enraged, against before.")
(defparameter *boss-roar-time* 1.0 "Seconds it stands roaring when it enrages.")
(defparameter *haste-speed* 1.35 "How much faster Haste makes its walk and its attacks.")
(defparameter *boss-max-minions* 3 "Most of its minions alive at once: Summon calls no more than makes that.")
(defmethod max-minions (boss) (declare (ignore boss)) *boss-max-minions*)
(defparameter *minion-shards* 4 "Most mana shards its minions drop in a fight, one each as they die.")
(defparameter *boss-quake-radius* 5.0 "Metres its Shockwave reaches.")
(defparameter *boss-quake-camera-shake* 1.0 "Strength of the camera shake its Shockwave gives up close (KICK-CAMERA-FROM).")
(defparameter *boss-quake-shake-reach* 20.0 "Metres off its Shockwave shakes the view no more.")
(defparameter *boss-quake-damage* '(12 20))
(defparameter *boss-quake-full* 0.75
  "Share of its Shockwave's reach within which it strikes whole, fading to nothing over the rest. It
faded from the boss's body out, so a player 3 or 4 m off, where its band starts it, took a third of it.")
(defparameter *victory-delay* 2.0 "Seconds from the end of its death animation to the victory screen.")
(defparameter *arena-trigger-depth* 2.0 "Metres inside the arena's doorway at which the gate drops.")
(defparameter *gate-drop-time* 0.3 "Seconds the gate takes to fall.")

(defparameter *boss-glow-color* (vec 1.0 0.42 0.12) "The rim's colour, and its lamp's.")
(defparameter *boss-shade* (vec 1.0 0.78 0.7) "What its whole body is multiplied by, a warm cast.")
(defparameter *boss-light-radius* 7.0)
(defparameter *ward-colors*
  (list (vec 0.55 0.25 1.0) (vec 0.75 0.4 1.0) (vec 0.4 0.3 1.0) (vec 0.3 0.1 0.65) (vec 0.85 0.7 1.0))
  "Warded's arc, as *GRAVE-AURORA-COLORS*: violets. Read when the arc is made.")
(defparameter *ward-reach* 0.6 "Metres outside its body that Warded's arc stands.")
(defparameter *ward-height* 1.4 "Metres Warded's arc rises.")
(defparameter *ward-strength* 0.8)

(defun boss-template (kind)
  "The template of the boss kind KIND."
  (let ((template (monster-of-kind kind)))
    (if (and template (monster-boss template))
        template
        (error "No boss kind ~s." kind))))

;;; The arena: the block the boss waits in, and the gate across its doorway.

(defclass arena ()
  ((block :initarg :block :reader arena-block :documentation "Its MAP-BLOCK.")
   (door :initarg :door :reader arena-door :documentation "The CONNECTOR of its one doorway.")
   (boss :initarg :boss :initform NIL :accessor arena-boss)
   (gate :initform NIL :accessor arena-gate :documentation "The gate's GATE-SPRITE, once SETUP-SCENE has made it.")
   (gate-solid :initform NIL :accessor gate-solid)
   (sealed :initform NIL :accessor sealed :documentation "True once the gate has dropped.")
   (gate-drop :initform 0.0 :accessor gate-drop :documentation "How far it has fallen, 0 up to 1 down.")
   (theme :initform NIL :accessor arena-theme
          :documentation "Which of *BOSS-THEMES* its fight plays (music.lisp, BOSS-THEME), once asked.")
   (fight :initform NIL :accessor arena-fight
          :documentation "The fight's tally for its log (fight-log.lisp), from the seal, or NIL.")
   ;; What its boss's turn made of it (turn.lisp).
   (turned :initform NIL :accessor turned
           :documentation "What it turned into at its boss's turn (:CHANNELS, :GUTTER, :RIME, :NONE), or NIL.")
   (turn-liquids :initform () :accessor turn-liquids :documentation "The lava its grooves filled with.")
   (turn-embers :initform NIL :accessor turn-embers
                :documentation "How many ember sources there were before the grooves filled.")
   (guttered :initform () :accessor guttered :documentation "Its torches' lamps, guttering.")
   (gutter :initform 0.0 :accessor gutter :documentation "How far they have guttered, 0 to 1.")
   ;; Its boss's entrance and end (entrance.lisp). Not saved: a load seals it at once, lit.
   (wake :initform NIL :accessor arena-wake
         :documentation "Seconds since the gate dropped while its boss wakes, or NIL.")
   (kindling :initform () :accessor kindling
             :documentation "Its torches as (TORCH SECONDS) for its boss's wake: when each kindles.")
   (beat :initform NIL :accessor death-beat
         :documentation "Seconds since its boss died, for the beat its death has (entrance.lisp), or NIL.")
   (beat-ring :initform NIL :accessor beat-ring :documentation "The curtain its boss's death bursts out.")))

(defvar *arena* NIL "The level's ARENA, or NIL. BUILD-LEVEL forgets it.")

(defun note-arena (map-block connectors)
  "PLACE-BLOCK has just placed an arena: remember it, with the boss it spawned."
  (setf *arena* (make-instance 'arena :block map-block :door (first connectors)
                                      :boss (find-if (lambda (c) (typep c 'boss)) *creatures* :from-end T))))

(defun direction-step (direction)
  "DIRECTION as a step across, X then Z."
  (ecase direction
    (:north (values 0 -1)) (:south (values 0 1)) (:west (values -1 0)) (:east (values 1 0))))

(defun gate-box (arena)
  "The corners of ARENA's gate let down, as six values: across the doorway, in the middle of
its wall, from the floor into the lintel, and a little into each jamb."
  (let* ((door (arena-door arena))
         (p (connector-location door)))
    (multiple-value-bind (dx dz) (direction-step (connector-direction door))
      (multiple-value-bind (width height) (connector-size (connector-kind door))
        ;; The doorway's wall runs 0.5 m inward from the block's face, where P is.
        (let* ((cx (- (vx p) (* 0.25 dx)))
               (cz (- (vz p) (* 0.25 dz)))
               (across (+ (/ width 2) 0.05))
               (hx (if (= 0 dx) across 0.1))
               (hz (if (= 0 dz) across 0.1)))
          (values (- cx hx) (vy p) (- cz hz) (+ cx hx) (+ (vy p) height 0.5) (+ cz hz)))))))

(defparameter *gate-raise* 3.52 "Metres the gate stands up in the wall over the doorway while it is open.")

;; An ornate iron portcullis, flat-on, its gaps see-through: art/gate/portcullis-2.png
;; (art/prompts/gate-portcullis.txt), sliced at the monsters' 64 px per metre.
(define-asset (hexmaw arena-gate) image
    #p"sprites/gate/gate.png"
  :min-filter :nearest :mag-filter :nearest)

(define-shader-entity gate-sprite (billboard)
  ((texture :initform (// 'hexmaw 'arena-gate))
   (atlas :initform (read-atlas "sprites/gate/gate.lisp")))
  (:documentation "The arena's gate: a sprite lit like the monsters, but turned for good to face
into the arena instead of toward the camera, standing in the middle of the doorway's wall."))

;; Its own tick, not BILLBOARD's: it never turns, and it has one frame.
(define-handler (gate-sprite tick) ()
  (let ((atlas (atlas gate-sprite)))
    (strip-uv (frame-uv gate-sprite) atlas 0 (getf atlas :frames))))

(defun add-arena-gate (container)
  "Make the gate of the level's arena, up in the wall over its doorway. SETUP-SCENE calls
it once the level is built."
  (when *arena*
    (multiple-value-bind (x0 y0 z0 x1 y1 z1) (gate-box *arena*)
      (multiple-value-bind (dx dz) (direction-step (connector-direction (arena-door *arena*)))
        (let ((gate (make-instance 'gate-sprite :location (vec (/ (+ x0 x1) 2) y0 (/ (+ z0 z1) 2))
                                                ;; As wide as the doorway and a little into each jamb.
                                                :sprite-height (max (- x1 x0) (- z1 z0)))))
          ;; The quad faces +Z; turn it to face in, against the doorway's way out.
          (!qfrom-angle (orientation gate) +vy+ (float (atan (- dx) (- dz)) 0f0))
          (setf (arena-gate *arena*) gate
                (gate-solid *arena*) (make-solid x0 y0 z0 x1 y1 z1)
                (gate-drop *arena*) (if (sealed *arena*) 1.0 0.0))
          (enter gate container)
          (place-gate *arena*)
          ;; Its boss sleeps in the dark (entrance.lisp).
          (unless (sealed *arena*)
            (douse-arena *arena*)))))))

(defun place-gate (arena)
  (let ((gate (arena-gate arena)))
    (when gate
      (setf (vy (location gate))
            (float (+ (vy (connector-location (arena-door arena))) (* *gate-raise* (- 1 (gate-drop arena)))) 0f0)))))

(defun seal-arena (&key instant)
  "Drop the gate behind the player and wake the boss. INSTANT drops it at once (a load)."
  (let ((arena *arena*))
    (when (and arena (not (sealed arena)))
      (setf (sealed arena) T)
      (if instant
          (setf (gate-drop arena) 1.0)
          (progn (play-sound :gate-drop (connector-location (arena-door arena)))
                 (start-fight-log arena)))
      (place-gate arena)
      ;; Solid at once, while it still falls: the player is already through.
      (vector-push-extend (gate-solid arena) *solids*)
      (index-solids)
      (let ((boss (arena-boss arena)))
        (when boss
          ;; It wakes as its torches kindle (entrance.lisp), or at once on a load; the factions'
          ;; people waiting in it wake with it (WAKE-BOSS).
          (if instant
              (wake-boss arena boss)
              (begin-wake arena boss)))))))

(defun unseal-arena ()
  "Raise the gate and put the boss back to sleep, as the level was built."
  (let ((arena *arena*))
    (when arena
      (when (sealed arena)
        (let ((i (position (gate-solid arena) *solids*)))
          (when i
            (replace *solids* *solids* :start1 i :start2 (1+ i))
            (decf (fill-pointer *solids*))
            (index-solids))))
      (unturn-room arena)
      (setf (sealed arena) NIL
            (gate-drop arena) 0.0
            (arena-fight arena) NIL)
      (place-gate arena)
      (end-death-beat arena)
      (douse-arena arena)
      (let ((boss (arena-boss arena)))
        (when boss (reset-boss boss)))
      (wake-arena-guests NIL))))

(defun player-in-arena-p (arena depth)
  "True if the player stands in ARENA's block, at least DEPTH metres in from its doorway."
  (let* ((feet (feet *player*))
         (door (arena-door arena))
         (p (connector-location door))
         (low (map-block-low (arena-block arena)))
         (high (map-block-high (arena-block arena))))
    (multiple-value-bind (dx dz) (direction-step (connector-direction door))
      (and (< (vx low) (vx feet) (vx high))
           (< (vz low) (vz feet) (vz high))
           (< (vy low) (vy feet) (vy high))
           ;; Inward is against the doorway's facing.
           (< depth (- (+ (* dx (- (vx feet) (vx p))) (* dz (- (vz feet) (vz p))))))))))

(defun arena-contains-p (point margin)
  "True if POINT is in the arena's block at least MARGIN metres from its bounds (T with no arena)."
  (or (null *arena*)
      (let ((low (map-block-low (arena-block *arena*)))
            (high (map-block-high (arena-block *arena*))))
        (and (< (+ (vx low) margin) (vx point) (- (vx high) margin))
             (< (+ (vz low) margin) (vz point) (- (vz high) margin))))))

(defun run-won-p ()
  "True once a run's boss is dead: nothing hurts the player any more. Not on the test level,
whose boss is only a try."
  (let ((boss (and (eq *level* :generated) *arena* (arena-boss *arena*))))
    (and boss (dead boss) T)))

(defun win-run ()
  "The boss is dead: the run is over, won, and its save goes. The world freezes and the victory
screen comes up."
  (when (eq *game-state* :playing)
    (delete-run-save)
    (setf *game-state* :victory)
    (when *player* (release-mouse *player*))))

;;; Powers: the class and DEFINE-BOSS-POWER are in monster.lisp, so a kind's file can define its own.

(defun power-allowed-p (name kind)
  (let ((deny (power-deny (find-power name))))
    (not (or (member kind deny :test #'equalp)
             (intersection (monster-boss-traits (boss-template kind)) deny)))))

(defun kit-problems ()
  "What is wrong with the boss kinds' kits: a power that doesn't exist, or one its kind is denied."
  (loop for kind in *boss-kinds*
        for kit = (boss-kit kind)
        append (loop for name in (list* (getf kit :signature) (getf kit :phase-two) (getf kit :second))
                     when name
                       append (cond ((null (gethash name *boss-powers*))
                                     (list (format NIL "~a's kit names ~s, which is no power" kind name)))
                                    ((not (power-allowed-p name kind))
                                     (list (format NIL "~a's kit names ~s, which it is denied" kind name)))))
        when (null (getf kit :second))
          collect (format NIL "~a's kit has no second power" kind)
        when (let ((strip (first (getf kit :roar))))
               (not (or (eq strip :attack) (and strip (gethash strip *fx-animations*)))))
          collect (format NIL "~a's kit's roar names ~s, which is no strip" kind (first (getf kit :roar)))
        when (and (getf kit :arena) (not (probe-file (data-path (format NIL "blocks/~a.glb" (getf kit :arena))))))
          collect (format NIL "~a's kit's arena ~s is no block" kind (getf kit :arena))))

;;; Kits: each kind is one boss. Its template's kit (DEFINE-MONSTER's :BOSS :KIT, monster.lisp) names
;;; its signature power (or none, when its kind's own abilities are its signature), the second powers
;;; one of which a run gives it, and the power it takes on at half health. Its powers are those three in
;;; that order, the last coming in as it enrages (ACTIVE-POWER-COUNT). Kind, second power and name are
;;; drawn from the run's seed on a random state of their own (BOSS-FOR-RUN), so the run knows its boss
;;; before the last level is built.

(defun boss-kit (kind)
  (monster-boss-kit (boss-template kind)))

(defun kit-powers (kind second)
  "The powers KIND's boss has with the second power SECOND: its signature, SECOND, its phase two."
  (let ((kit (boss-kit kind)))
    (loop for name in (list (getf kit :signature) second (getf kit :phase-two))
          when name
            do (find-power name)            ; A kit naming no power is an error now, not mid-fight.
            and collect name)))

(defun draw-boss-name (kind random)
  (format NIL "~{~a~}" (mapcar (lambda (parts) (nth (random (length parts) random) parts))
                               (monster-boss-names (boss-template kind)))))

(defun draw-boss (random)
  "A boss drawn from RANDOM: its kind, its second power and its name."
  (let* ((kind (nth (random (length *boss-kinds*) random) *boss-kinds*))
         (seconds (getf (boss-kit kind) :second))
         (second (and seconds (nth (random (length seconds) random) seconds))))
    (values kind second (draw-boss-name kind random))))

(defun boss-for-run (&optional (run-seed *run-seed*))
  "The run's boss: its kind, second power and name, drawn from RUN-SEED alone."
  (draw-boss (sb-ext:seed-random-state (logxor run-seed #xB055))))

(defvar *drawn-boss* NIL
  "The boss of the level being built, (KIND SECOND NAME), once LEVEL-BOSS has drawn it, so its arena
and its spawn agree. CLEAR-LEVEL forgets it.")

(defun level-boss ()
  "The level's boss, (KIND SECOND NAME): the run's (BOSS-FOR-RUN) on a generated level, else drawn from
*BLOCK-RANDOM*, once a build."
  (or *drawn-boss*
      (setf *drawn-boss* (multiple-value-list (if (and (eq *level* :generated) *run-seed*)
                                                  (boss-for-run)
                                                  (draw-boss *block-random*))))))

(defun level-boss-kind ()
  "The kind of the level's boss, *BOSS-OVERRIDE*'s if it names one."
  (or (first *boss-override*) (first (level-boss))))

;;; Its lair (slice 7): an arena by its traits. A leaper or charger fights on open floor, a caster
;;; among pillars, a flyer over a gallery and perches; a boss with none of those traits, in `arena`.
;;; All have the same doorway, and all but the Archnecromancer's crypt (5 x 5) are 4 x 4 cells; one that
;;; doesn't fit falls back to `arena` (LEVEL-EXIT).

(defparameter *trait-arenas* '((:flyer "arena-aerie") (:caster "arena-sanctum") (:charger "arena-pit"))
  "The arena of a boss with each trait, the first of its traits in this order: the Storm Wraith, a
flyer and a caster, fights over the gallery.")

(defun boss-arena (kind)
  "The block KIND's boss fights in: its kit's :ARENA, a lair of its own, else its traits'
(*TRAIT-ARENAS*), else `arena`."
  (let ((traits (monster-boss-traits (boss-template kind))))
    (or (getf (boss-kit kind) :arena)
        (loop for (trait block) in *trait-arenas*
              when (member trait traits) return block)
        "arena")))

(defun level-exit (exit)
  "What the generator puts on the far doorway for an entry's :EXIT: the boss's arena for \"arena\",
`arena` itself if that doesn't fit; else EXIT."
  (if (and (stringp exit) (string-equal exit "arena"))
      (remove-duplicates (list (boss-arena (level-boss-kind)) "arena") :test #'string-equal)
      exit))

(defun planned-boss ()
  "The boss MAKE-BOSS makes on this level, as three values: its kind, its powers and its name: the
level's (LEVEL-BOSS), or *BOSS-OVERRIDE*'s. The name is NIL when the override changes the kind, and
MAKE-BOSS draws one then. What the augury shrines foretell (augury.lisp)."
  (destructuring-bind (kind second name) (level-boss)
    (let ((powers (kit-powers kind second)))
      (when *boss-override*
        (destructuring-bind (o-kind &rest o-powers) *boss-override*
          (unless (equalp o-kind kind)
            (setf kind o-kind name NIL))
          (setf powers (cond ((null o-powers) (kit-powers kind (first (getf (boss-kit kind) :second))))
                             ((null (rest o-powers)) (kit-powers kind (first o-powers)))
                             (T o-powers)))))
      (values kind powers name))))

(defun make-boss (at facing)
  "The boss for a spawn at AT facing FACING: the level's (LEVEL-BOSS), or *BOSS-OVERRIDE*'s."
  (multiple-value-bind (kind powers name) (planned-boss)
    (make-instance (monster-boss (boss-template kind)) :location at :facing facing :kind kind
                                                   :powers powers
                                                   :given-name (or name (draw-boss-name kind *block-random*)))))

(defun dress-arenas (container)
  "Let each boss lay what its kind wants in its arena (DRESS-ARENA): from BUILD-LEVEL, the nav grid built."
  (loop for c across *creatures*
        do (when (typep c 'boss) (dress-arena c container))))

(defun boss-sees-target-p (boss range)
  (let ((target (hunt-target boss)))
    (and target
         (< (target-distance boss target) range)
         (clear-path-p (location boss) (body-feet target) (cast-height boss)))))

(defgeneric volley-aim-height (boss target)
  (:documentation "Metres over TARGET's feet that BOSS's volley is aimed at: its chest, but the Winter
Crone's shards go at the shins (hag.lisp).")
  (:method ((boss boss) target) (aim-height target)))

(defun cast-fan (boss spell count spread)
  "Cast COUNT of SPELL from in front of BOSS at what it hunts, fanned over SPREAD radians. SPELL may
be a function of the projectile's index giving its spell (the Rift Lord's volley, each rift drawn as
it leaves)."
  (let* ((loc (location boss))
         (target (hunt-target boss))
         (feet (body-feet target))
         (out (+ (body-radius boss) 0.15))
         (yaw (facing boss))
         (origin (vec (+ (vx loc) (* out (sin yaw))) (+ (vy loc) (cast-height boss)) (- (vz loc) (* out (cos yaw)))))
         (aim (v- (vec (vx feet) (+ (vy feet) (volley-aim-height boss target)) (vz feet)) origin)))
    (when (< 1f-4 (vlength aim))
      (nvunit aim)
      (dotimes (i count)
        (let* ((a (if (< 1 count) (* spread (- (/ i (1- count)) 0.5)) 0.0))
               (c (cos a)) (s (sin a)))
          (cast-spell (find-spell (if (functionp spell) (funcall spell i) spell)) (vcopy origin)
                      (vec (- (* c (vx aim)) (* s (vz aim))) (vy aim) (+ (* s (vx aim)) (* c (vz aim))))
                      (container boss) :caster boss))))))

(defun live-minions (boss)
  "BOSS's minions alive: those it summoned of its MINION-CLASS (for the Archnecromancer, every skeleton it
stood up, raised or summoned), not anyone else's summons."
  (let ((class (minion-class boss)))
    (count-if (lambda (c) (and (summoned c) (eq (summoner c) boss) (typep c class) (not (dead c))))
              *creatures*)))

;; A minion slain while its boss lives drops a mana shard, up to *MINION-SHARDS* a fight: what a boss
;; that summons gives back.
;; :BEFORE, since pickups.lisp has the :AFTER method on CREATURE.
(defmethod creature-died :before ((creature creature) by)
  (declare (ignore by))
  (let ((boss (summoner creature)))
    (when (and (summoned creature) (typep boss 'boss) (not (dead boss)) (container creature)
               (< (minion-shards boss) *minion-shards*))
      (incf (minion-shards boss))
      (let* ((loc (location creature))
             (floor (or (and *nav-grid* (nav-floor-at (vx loc) (+ (vy loc) 0.3) (vz loc))) (vy loc))))
        (drop-loot (container creature) :shard (vx loc) floor (vz loc))))))

(defun summon-spots (boss)
  "Where BOSS's minions will rise: two, three enraged, fanned out in front of it, each on the
floor a body of its kind fits, or fewer where none does."
  (let* ((class (minion-class boss))
         (n (min (if (enraged boss) 3 2) (- (max-minions boss) (live-minions boss))))
         (loc (location boss))
         (yaw (facing boss))
         (d (+ (body-radius boss) 1.5))
         ;; One of its kind, to measure the room a minion needs.
         (sample (make-instance class))
         (spots ()))
    (dotimes (i n (nreverse spots))
      ;; 1.3 rad apart: their sigils, 1.8 m across, don't touch.
      (let* ((a (+ yaw (* (- i (/ (1- n) 2.0)) 1.3)))
             (p (vec (+ (vx loc) (* d (sin a))) (vy loc) (- (vz loc) (* d (cos a))))))
        (multiple-value-bind (ci cj ck)
            (and *nav-grid* (nav-nearest-fitting p (body-radius sample) (sprite-height sample) :search 2))
          (when ci
            (push (nav-point ci cj ck) spots)))))))

(defun begin-summon (boss)
  "Start BOSS's Summon: a sigil draws itself on the floor at each spot a minion will rise
from, through the cast. True if there was room for any."
  (let ((spots (summon-spots boss)))
    (when spots
      (start-power-attack boss :summon)
      (dolist (at spots T)
        (enter (make-instance 'summon-sigil :caster boss :centre at :location (vcopy at)
                                            :animation (find-fx-animation (summon-look boss)))
               (container boss))))))

(defun summoning-p (boss)
  "True while BOSS's Summon has yet to be released, which is how long its sigils stay."
  (and boss
       (not (dead boss))
       (eq (boss-power boss) :summon)
       (winding-up-p boss)))

(defun summon-minions (boss)
  "Summon's release: from each of BOSS's sigils flame bursts up, and one of its kind, at its
normal size (its MINION-CLASS), gets up out of it."
  (let ((class (minion-class boss))
        (sigils ()))
    (for:for ((entity over (container boss)))
      (when (and (typep entity 'summon-sigil) (eq (caster entity) boss) (not (burst entity)))
        (push entity sigils)))
    (dolist (sigil sigils)
      (let* ((at (centre sigil))
             (minion (make-instance class :location (vcopy at) :facing (facing boss) :summoned T
                                          :summoner boss))
             (target (hunt-target boss)))
        (when (and target (hostile-p minion target))
          (set-target minion target))
        (play-sound (nth-value 4 (summon-look boss)) at)
        (setf (burst sigil) 0.0
              (rising minion) (death-duration minion)
              (alert minion) (alert-time))
        (spawn-creature minion (container boss))
        (update-creature-look minion)))))

;;; The sigil, flat on the floor; at the release, a column of flame stands up on it.

(defparameter *sigil-burst-time* 1.1 "Seconds the flame takes to rise, flare and die away.")
(defparameter *sigil-flame-height* '(0.6 3.0) "Metres the flame stands at the burst and at its tallest.")
(defparameter *sigil-flame-radius* 0.55 "Metres across from its middle that the flame stands.")
(defparameter *sigil-light-color* (vec 2.0 0.75 0.2) "Its lamp at full strength, just before the burst.")
(defparameter *sigil-light-radius* 4.0)
(defparameter *sigil-flash* 2.0 "How much brighter the lamp flares at the burst.")
(defparameter *sigil-flame-colors*
  (list (vec 1.0 0.45 0.08) (vec 1.0 0.7 0.2) (vec 0.95 0.25 0.05) (vec 0.6 0.1 0.03) (vec 1.0 0.85 0.5))
  "The flame, as *GRAVE-AURORA-COLORS*: fire. Read when it bursts.")

(define-fx-animation summon-sigil "sprites/summon/sigil" :loop T :size (/ 139 64.0))

(defmethod summon-look (boss)
  (declare (ignore boss))
  (values 'summon-sigil *sigil-light-color* *sigil-flame-colors* :summon-sigil :summon-burst))

(define-shader-entity summon-sigil (fx-sprite)
  ((caster :initarg :caster :initform NIL :reader caster)
   (centre :initarg :centre :reader centre)
   (burst :initform NIL :accessor burst :documentation "Seconds since the flame burst up, or NIL.")
   (lamp :initform NIL :accessor sigil-lamp)
   (flame :initform NIL :accessor sigil-flame)
   (sound :initform NIL :accessor sigil-sound :documentation "Its loop through the cast, or NIL.")))

(defmethod initialize-instance :after ((sigil summon-sigil) &key)
  ;; Flat on the floor, facing up, just off it.
  (!qfrom-angle (orientation sigil) +vx+ #.(float (- (/ pi 2)) 0f0))
  (incf (vy (location sigil)) 0.01))

(defmethod leave :after ((sigil summon-sigil) container)
  (setf (sigil-sound sigil) (stop-loop (sigil-sound sigil)))
  (when (sigil-flame sigil)
    (despawn (sigil-flame sigil))
    (setf (sigil-flame sigil) NIL))
  (when (sigil-lamp sigil)
    (remove-lamp (sigil-lamp sigil))
    (setf (sigil-lamp sigil) NIL)))

(defun sigil-strength (sigil)
  "How bright SIGIL's lamp is: rising through the cast, flaring at the burst, then dying."
  (let ((burst (burst sigil)))
    (if burst
        (* (+ 1 *sigil-flash*) (max 0.0 (- 1 (/ burst *sigil-burst-time*))))
        (min 1.0 (/ (age sigil) (max 0.1 (power-hit-time :summon)))))))

(defun power-hit-time (name)
  (let ((power (find-power name)))
    (loop for time in (power-frame-times power)
          repeat (power-hit-frame power)
          sum time)))

;; Its own tick, not FX-SPRITE's: the frame follows the cast, and it lies flat.
(define-handler (summon-sigil tick) (dt)
  (let ((c (centre summon-sigil)))
    (when (and (null (sigil-lamp summon-sigil)) (container summon-sigil))
      (setf (sigil-lamp summon-sigil)
            (add-lamp (vec (vx c) (+ (vy c) 0.6) (vz c)) (vec 0 0 0) *sigil-light-radius* :flicker 0.2)))
    (when (and (burst summon-sigil) (null (sigil-flame summon-sigil)) (container summon-sigil))
      (setf (sigil-flame summon-sigil)
            (make-instance 'aurora :centre (vcopy c) :radius *sigil-flame-radius*
                                   :colors (nth-value 2 (summon-look (caster summon-sigil)))
                                   :spin 0.6 :twist 0.35))
      (enter (sigil-flame summon-sigil) (container summon-sigil)))
    (setf (sigil-sound summon-sigil)
          (hold-loop (sigil-sound summon-sigil)
                     (and (container summon-sigil) (not (burst summon-sigil))
                          (nth-value 3 (summon-look (caster summon-sigil))))
                     c))
    (unless (frozen-p)
      ;; At its caster's pace, so it is drawn in as the cast's release comes (omens.lisp).
      (incf (age summon-sigil) (* dt (cast-pace (caster summon-sigil))))
      (cond ((burst summon-sigil)
             (when (< *sigil-burst-time* (incf (burst summon-sigil) dt))
               (despawn summon-sigil)))
            ;; A broken cast takes its sigils with it.
            ((not (summoning-p (caster summon-sigil)))
             (despawn summon-sigil))))
    (let* ((atlas (animation-atlas (sprite-animation summon-sigil)))
           (count (getf atlas :frames))
           (k (sigil-strength summon-sigil))
           (lamp (sigil-lamp summon-sigil))
           (light (nth-value 1 (summon-look (caster summon-sigil))))
           (flame (sigil-flame summon-sigil))
           (burst (burst summon-sigil)))
      (strip-uv (frame-uv summon-sigil) atlas (sign-frame (age summon-sigil) (power-hit-time :summon) count) count)
      (when lamp
        (let ((color (color lamp)))
          (setf (vx color) (* k (vx light))
                (vy color) (* k (vy light))
                (vz color) (* k (vz light)))))
      (when (and flame burst)
        ;; Up fast and tall, then guttering out.
        (let ((u (/ burst *sigil-burst-time*)))
          (destructuring-bind (low high) *sigil-flame-height*
            (setf (aurora-height flame) (+ low (* (- high low) (min 1.0 (* 4.0 u))))
                  (aurora-strength flame) (* (min 1.0 (* 8.0 u)) (- 1.0 (* u u))))))))))

(defun same-arena-side-p (from to margin)
  "True if TO is on the same side of the arena's walls as FROM: both in it, TO at least
MARGIN metres in, or both outside it, TO at least MARGIN out. T with no arena."
  (or (null *arena*)
      (if (arena-contains-p from 0.0)
          (arena-contains-p to margin)
          (not (arena-contains-p to (- margin))))))

(defun free-spot (point radius height &key (search 2) ignore sight-of from)
  "The floor point of the nav cell nearest POINT, within SEARCH columns, that a body RADIUS
by HEIGHT fits: dry, no other body than IGNORE in it, a clear line to point SIGHT-OF if
given, and on the same side of the arena's walls as point FROM (default POINT). Or NIL."
  (when *nav-grid*
    (multiple-value-bind (i j k) (let ((*nav-hazards* :avoid)) (nav-nearest-fitting point radius height :search search))
      (when i
        (let ((to (nav-point i j k)))
          ;; The body must touch no solid there: the nav grid ignores a step's height, so a cell in
          ;; a groove may fit a body that overlaps its rim, and one put there was pushed out through
          ;; the floor slab, past the arena's walls.
          (when (and (same-arena-side-p (or from point) to (+ radius 0.5))
                     (fits-at-p (vx to) (+ (vy to) 0.01) (vz to) radius height)
                     (or (null sight-of) (clear-path-p to sight-of 1.0))
                     (not (body-overlapping (vx to) (+ (vy to) 0.05) (vz to) (float radius 0f0)
                                            (- (float height 0f0) 0.05) ignore)))
            to))))))

(defun blink-destination (boss)
  "Where BOSS's Blink takes it: a ranged kind 9 m from what it hunts on its own side of it, a
melee kind right behind it. A cell its body fits in the arena, in sight of the target, or NIL."
  (let* ((target (hunt-target boss))
         (feet (body-feet target))
         (loc (location boss))
         (r (body-radius boss))
         (h (sprite-height boss))
         (ranged (ranged-p boss))
         (base (if ranged
                   (atan (- (vx loc) (vx feet)) (- (vz feet) (vz loc)))
                   (+ (target-facing target) pi)))
         (d (if ranged 9.0 (+ r (body-radius target) 1.0))))
    (loop for turn in '(0.0 0.7 -0.7 1.4 -1.4 2.2 -2.2)
          for yaw = (+ base turn)
          for p = (vec (+ (vx feet) (* d (sin yaw))) (vy feet) (- (vz feet) (* d (cos yaw))))
          for to = (free-spot p r h :ignore boss :sight-of feet :from loc)
          when to return to)))

(defun boss-blink (boss)
  "The boss's Blink: a burst where it leaves and where it arrives. Not BLINK, the riftwalker's
(riftwalker.lisp): one name for both had whichever file loaded last answer for both."
  (let* ((loc (location boss))
         (target (hunt-target boss))
         (point (power-point boss))
         ;; Where it chose as it started, if it is still free; else anywhere it may go now.
         (to (or (and target (free-spot point (body-radius boss) (sprite-height boss)
                                        :ignore boss :sight-of (body-feet target) :from loc))
                 (and target (blink-destination boss)))))
    (when to
      ;; A rift where it leaves and where it arrives, as its mark on the floor is the rift sign
      ;; (RIFT-FLASH, riftwalker.lisp, which loads later; called only in play).
      (rift-flash boss (container boss))
      (play-sound :blink-out loc)
      (play-sound :blink-in to)
      (v<- loc to)
      (let ((kb (momentum boss))) (setf (vx kb) 0.0 (vz kb) 0.0))
      (setf (path boss) ())
      (face-target boss)
      (rift-flash boss (container boss)))))

(defgeneric volley-band (boss)
  (:documentation "Where BOSS's target must stand for its volley: a band (WORD LOW HIGH), or NIL for
anywhere in sight (the High Acolyte's, the Imp Overlord's, and the Storm Wraith's: point blank too, its
sparks are its answer to a player who comes in to poke it).")
  (:method ((boss boss)) '(:far 4.0 14.0))
  (:method ((boss acolyte-boss)) NIL)
  (:method ((boss imp-boss)) NIL)
  (:method ((boss wraith-boss)) NIL))

(define-boss-power :fire-volley
  :label "Fire volley" :cooldown 6.0 :frame-times '(0.5 0.3 0.25 0.35) :omen :guard
  :band #'volley-band
  :usable (lambda (boss) (boss-sees-target-p boss (or (third (volley-band boss)) 1000.0)))
  :release (lambda (boss) (release-volley boss)))

(defgeneric release-volley (boss)
  (:documentation "Throw BOSS's volley: five of its BOSS-VOLLEY fanned at its target, or its kind's own
throw (the Ogre Warlord's lobbed boulders, warlord.lisp).")
  (:method ((boss boss)) (cast-fan boss (boss-volley boss) 5 0.6)))

;; A volley in its kind's element (BOSS-VOLLEY): the acolyte's cinders unless its kind has its own.
(defmethod boss-volley ((boss boss)) (values 'cinder "Fire volley"))
(defmethod boss-volley ((boss wraith-boss)) (values 'arc-spark "Spark volley"))

(defgeneric barrage-band (boss)
  (:documentation "Where BOSS's target must stand for its skull barrage: a band (WORD LOW HIGH), or NIL
for anywhere in sight (a flyer, always close after its dive; the Archnecromancer, as the other casters'
volleys).")
  (:method ((boss boss)) (unless (typep boss 'flyer) '(:far 5.0 16.0)))
  (:method ((boss necromancer-boss)) NIL))

(define-boss-power :skull-barrage
  :label "Skull barrage" :cooldown 8.0 :frame-times '(0.5 0.35 0.25 0.35) :omen :guard
  :band #'barrage-band
  :usable (lambda (boss) (boss-sees-target-p boss (if (typep boss 'flyer)
                                                      16.0
                                                      (or (third (barrage-band boss)) 1000.0))))
  :release (lambda (boss) (cast-fan boss 'grave-skull 3 0.8)))

(define-boss-power :grave-circle
  :label "Grave circle" :cooldown 12.0 :frame-times '(0.4 0.45 0.25 0.35) :deny '("necromancer")
  :omen :move :area 2.5
  :usable (lambda (boss) (and (boss-sees-target-p boss 12.0) (not (target-swimming-p (hunt-target boss)))))
  :release (lambda (boss) (lay-boss-circle boss)))

(defgeneric lay-boss-circle (boss)
  (:documentation "Lay BOSS's ground circle (:GRAVE-CIRCLE) as its release comes: under its target's
feet, or as its kind lays its own (the Black Knight's round itself when the target is close, knight.lisp).")
  (:method ((boss boss))
    (cast-spell (find-spell (boss-circle boss)) (floor-under (body-feet (hunt-target boss))) (vec 0 0 -1)
                (container boss) :caster boss)))

;; A ground circle in its kind's look (BOSS-CIRCLE): the necromancer's grave circle unless its kind has
;; its own, the Black Knight's Rune Circle, the Storm Wraith's Thunder Ring, the Mother Root's Upheaval.
(defmethod boss-circle ((boss boss)) (values 'grave-spikes "Grave circle"))

;; The ogre's leap (ogre.lisp), on its own cooldown, LEAP-COOLDOWN. The ogre and the imp leap
;; already, each its own way.
(define-boss-power :leap
  :label "Leap" :deny '(:flyer :caster "ogre" "imp") :omen :move
  :band (constantly '(:far 4.0 12.0))
  :fits (lambda (boss) (typep boss 'leaper))
  :usable (lambda (boss) (typep boss 'leaper))
  :start #'try-leap)

(define-boss-power :shockwave
  :label "Shockwave" :cooldown 9.0 :frame-times '(0.9 0.15 0.2 0.5) :pause 1.0 :deny '(:flyer) :omen :move
  :band (lambda (boss) (list :near 0.0 (+ (body-radius boss) 3.5)))
  :usable (lambda (boss) (< (target-distance boss) (+ (body-radius boss) 3.5)))
  :release (lambda (boss)
             (let ((at (location boss)))
               (play-sound :ogre-land at)
               (quake boss at *boss-quake-radius* *boss-quake-damage* *quake-shove* *quake-player-shove*
                      *quake-player-lift* :inner (max (body-radius boss) (* *boss-quake-full* *boss-quake-radius*)))
               (kick-dust at (* 0.6 *boss-quake-radius*) *ogre-dust-puffs* (container boss))
               (kick-camera-from at *boss-quake-camera-shake* *boss-quake-shake-reach*)
               (hit-stop *leap-hit-stop* boss))))

;; The wraith's tornado: the sign is drawn under the player when the cast begins, and the
;; tornado forms on it at the release (wraith.lisp). Only one of its own up at a time.
(define-boss-power :tornado
  :label "Tornado" :cooldown 16.0 :frame-times '(0.3 1.2 0.25 0.35) :pause 1.0 :deny '("gale-wraith" :rooted)
  :omen :move :field T
  :usable (lambda (boss)
            (and (boss-sees-target-p boss 14.0) (not (own-vortex boss))
                 (not (target-swimming-p (hunt-target boss))) (not (whirl (hunt-target boss)))))
  :start (lambda (boss)
           (let ((point (power-point boss)))
             (v<- point (floor-under (body-feet (hunt-target boss))))
             (start-power-attack boss :tornado)
             (enter (make-instance 'gale-sign :caster boss :centre (vcopy point) :location (vcopy point)
                                              :animation (find-fx-animation 'gale-sign))
                    (container boss))
             T))
  :release (lambda (boss)
             (cast-spell (find-spell 'tempest) (power-point boss) (vec 0 0 -1) (container boss) :caster boss)))

(define-boss-power :summon
  :label "Summoner" :cooldown 15.0 :frame-times '(0.4 0.7 0.25 0.35) :pause 1.0 :omen :strike
  :usable (lambda (boss) (< (live-minions boss) (max-minions boss)))
  :start #'begin-summon
  :release #'summon-minions)

(defgeneric blink-band (boss)
  (:documentation "Where BOSS's target must stand for its Blink: a band (WORD LOW HIGH), or NIL for anywhere
(the Imp Overlord's: its pounce covers 3 to 7 m, so a Blink kept to 9 m and over never came, and up close
it appears behind its target).")
  (:method ((boss boss)) (if (ranged-p boss) '(:near 0.0 4.0) '(:far 9.0 1000.0)))
  (:method ((boss imp-boss)) NIL))

(define-boss-power :blink
  :label "Blink" :cooldown 10.0 :frame-times '(0.8 0.1 0.15 0.25) :hit-frame 1 :pause 0.4 :deny '("riftwalker" :rooted)
  :band #'blink-band
  ;; Where it will arrive is chosen as it starts, so the mark can stand there (omens.lisp).
  :start (lambda (boss)
           (let ((to (blink-destination boss)))
             (when to
               (v<- (power-point boss) to)
               (start-power-attack boss :blink)
               T)))
  :release #'boss-blink)

(define-boss-power :warded
  :label "Warded" :passive T :deny '("knight" :rooted))

(define-boss-power :haste
  :label "Haste" :passive T)

;;; The rim's lamp: a glowing rim (RIM-GLOW, monster.lisp) has one of its colour, the boss's
;;; look and an elite's (elite.lisp).

(defun light-rim (entity color strength radius &optional (lamp-scale 1.0))
  "Set ENTITY's rim to COLOR at STRENGTH, and its lamp of RADIUS metres to match, LAMP-SCALE times as
bright, making the lamp when it has none in *LAMPS*."
  (let ((glow (glow entity)))
    (setf (vx glow) (vx color) (vy glow) (vy color) (vz glow) (vz color)
          (vw glow) strength))
  (let ((lamp (glow-lamp entity)))
    (when (and (container entity) (not (and lamp (find lamp *lamps*))))
      (setf lamp (add-lamp (location entity) (vcopy color) radius :flicker 0.1 :source entity)
            (glow-lamp entity) lamp))
    (when lamp
      (let ((c (color lamp)))
        (setf (vx c) (* lamp-scale strength (vx color))
              (vy c) (* lamp-scale strength (vy color))
              (vz c) (* lamp-scale strength (vz color)))))))

;;; The boss (the class BOSS, monster.lisp).

;;; Warded's arc: a violet curtain of light on the floor round the front that turns spells back,
;;; over exactly the sector its reflection covers, turning with its facing. The boss's Warded and
;;; a warded elite's (elite.lisp) show it.

(defgeneric ward-up-p (entity)
  (:documentation "True while ENTITY's front turns spells back, so its arc shows."))

(defgeneric ward-hum-p (entity)
  (:documentation "True while ENTITY's ward should hum, besides being up.")
  (:method ((entity ward-arc-mixin)) T))

(defmethod initialize-instance :after ((boss boss) &key)
  (let* ((template (creature-template boss))
         (k (float (monster-boss-scale template) 0f0)))
    (grow-creature boss k)
    (setf (body-radius boss) (min *boss-max-radius* (* k (body-radius boss)))
          (knockback-scale boss) (min *boss-max-knockback* (knockback-scale boss))
          (max-health boss) *boss-health*
          (health boss) *boss-health*
          (slot-value boss 'pain-chance) *boss-pain-chance*
          ;; Its death always plays: no blow tears it apart.
          (slot-value boss 'gib-overkill) 100.0)
    (when (< *nav-clearance-height* (sprite-height boss))
      (setf (step-height boss) (max (step-height boss) *nav-tall-lift*)))
    (when (attack-damage boss)
      (setf (attack-damage boss) (mapcar (lambda (d) (round (* d *boss-damage-scale*))) (attack-damage boss))))
    (when (member :flyer (monster-boss-traits template))
      (setf (hover-height boss) (min (hover-height boss) *boss-hover*)))
    ;; Its kit's turn: what lets the player get behind it.
    (let ((turn (getf (monster-boss-kit template) :turn)))
      (when turn
        (setf (turn-speed boss) (float turn 0f0)))))
  (reset-boss boss))

(defparameter *rear-arc* (float (* 0.6 pi) 0f0)
  "Radians from its facing past which a blow comes from behind a boss.")

(defmethod rear-scale ((boss boss) from)
  (let ((scale (getf (monster-boss-kit (creature-template boss)) :rear)))
    (if (and scale (or from *player*))
        (let* ((at (or from (feet *player*)))
               (loc (location boss))
               (dx (- (vx at) (vx loc))) (dz (- (vz at) (vz loc))))
          (if (and (< 1f-4 (+ (* dx dx) (* dz dz)))
                   ;; Facing is (sin, -cos): the angle off it to where the blow came from.
                   (< (+ (* dx (sin (facing boss))) (* dz (- (cos (facing boss)))))
                      (* (cos *rear-arc*) (sqrt (+ (* dx dx) (* dz dz))))))
              scale
              1.0))
        1.0)))

(defun reset-boss (boss)
  "BOSS as it waits for the player: asleep, calm, every power ready."
  (setf (dormant boss) T
        (enraged boss) NIL
        (boss-power boss) NIL
        (power-gap boss) 0.0
        (roar boss) 0.0
        (turning boss) 0.0
        (chained boss) NIL
        (minion-shards boss) 0
        (chain-count boss) 0
        (power-step boss) 0
        (power-run boss) -1.0
        (power-cooldowns boss) (loop for name in (boss-powers boss) collect name collect 0.0))
  (reset-boss-grammar boss)
  (reset-boss-stagger boss))

;; Asleep, or turning at half health (turn.lisp): it neither thinks nor takes harm, a hit only flashing it.
(defmethod dormant-p ((boss boss)) (and (not (dead boss)) (or (dormant boss) (< 0 (turning boss)))))

;; On the test level a dead boss stays dead: a reset brings another.
(defmethod stays-dead-p ((boss boss)) T)

(defun boss-title (boss)
  "What the boss bar and the victory screen call BOSS: its name and its kind's boss title."
  (let ((title (monster-boss-title (creature-template boss))))
    (if (given-name boss) (format NIL "~a, ~a" (given-name boss) title) title)))

(defun active-power-count (boss)
  "How many of BOSS's powers it has now: all but the last, its phase two, until it enrages."
  (let ((n (length (boss-powers boss))))
    (if (enraged boss) n (max 0 (1- n)))))

(defun active-powers (boss)
  "The powers BOSS has now."
  (subseq (boss-powers boss) 0 (active-power-count boss)))

(defun has-power-p (boss name)
  ;; Asked several times a frame (its walk, its shield, its ward): ACTIVE-POWERS would cons.
  (loop for power in (boss-powers boss)
        repeat (active-power-count boss)
        thereis (eq power name)))

(defun attack-speed (boss)
  (* (if (hasted-p boss) *haste-speed* 1.0) (if (enraged boss) *boss-enrage-attack-speed* 1.0)))

(defun move-speed (boss)
  (* (if (hasted-p boss) *haste-speed* 1.0) (if (enraged boss) *boss-enrage-speed* 1.0)))

;; Warded: its front turns spells back, as the knight's shield does.
(defmethod hasted-p ((boss boss)) (has-power-p boss :haste))

(defmethod boss-warded-p ((boss boss)) (has-power-p boss :warded))

(defmethod shield-views ((boss boss))
  (if (boss-warded-p boss) (max 1 (or (call-next-method) 0)) (call-next-method)))

(defmethod walk-speed ((boss boss)) (* (move-speed boss) (call-next-method)))

(defmethod chase-speed ((boss boss))
  (let ((speed (call-next-method)))
    (and speed (* (move-speed boss) speed))))

(defun current-power (boss)
  (let ((name (boss-power boss)))
    (and name (find-power name))))

(defmethod attack-frame-times ((boss boss))
  (let ((power (current-power boss)))
    (if power (power-frame-times power) (call-next-method))))

(defmethod attack-hit-frame ((boss boss))
  (let ((power (current-power boss)))
    (if power (power-hit-frame power) (call-next-method))))

;; Enraged, its own attacks pause less; a power's window is the grammar's (omens.lisp), never cut.
(defmethod attack-pause ((boss boss))
  (let ((power (current-power boss)))
    (if power
        (power-pause power)
        (* (if (enraged boss) *boss-enrage-pause* 1.0) (call-next-method)))))

(defgeneric power-animation (boss)
  (:documentation "The strip, four frames per view, a power's attack shows: its kind's attack or cast (its
template's BOSS-STRIP, or else its attack's).")
  (:method ((boss boss))
    (or (monster-boss-strip (creature-template boss)) (slot-value boss 'attack-animation))))

(defmethod attack-animation ((boss boss))
  (if (boss-power boss) (power-animation boss) (call-next-method)))

;; A power's crouch or cast stands its ground; only its kind's own blow lunges.
(defmethod lunge-speed ((boss boss))
  (unless (boss-power boss) (call-next-method)))

(defmethod face-attack-target ((boss boss) dt)
  (if (boss-power boss) (face-target boss dt) (call-next-method)))

;; Its attacks run faster with Haste and enraged; a power's runs as a plain attack, a flyer's
;; too (a cast in place, as the wraith's).
(defmethod attack-step ((boss boss) dt)
  ;; An announced move's wind-up runs at its fixed pace, whatever Haste and enrage do (omens.lisp).
  (let ((dt (* dt (boss-step-rate boss))))
    (if (boss-power boss) (attack boss dt) (call-next-method boss dt))))

(defmethod release-attack ((boss boss))
  (note-move-release boss)
  (let ((power (current-power boss)))
    (cond (power
           (funcall (power-release power) boss)
           (setf (getf (power-cooldowns boss) (power-name power))
                 (* (power-cooldown power) (if (enraged boss) *boss-enrage-cooldown* 1.0))))
          (T (call-next-method)))))

(defun start-power-attack (boss name)
  (setf (boss-power boss) name)
  ;; Its kind's last ability would otherwise still answer for it: a Crone's volley after her nova
  ;; showed the nova's gather.
  (when (typep boss 'ability-user)
    (setf (current-ability boss) (first (abilities boss))))
  (start-attack boss))

(defmethod special-attack ((boss boss))
  (setf (boss-power boss) NIL)
  (cond ((< 0 (spent boss))
         ;; Its window after a move: it stands, turning slowly (omens.lisp).
         (stop-walking boss (spent boss))
         T)
        ((start-next-power boss))
        ;; Its kind's own moves, which the window and its budget gate (SPECIAL-READY-P).
        (T (call-next-method))))

(defun start-power (boss name)
  "Start BOSS's power NAME: true if it did."
  (let* ((power (find-power name))
         (started (if (power-start power)
                      (funcall (power-start power) boss)
                      (progn (start-power-attack boss name) T))))
    (when started
      (setf (chain-count boss) 0))
    started))

;; A power's wind-up sounds its omen's cue (omens.lisp), not its kind's own wind-up.
(defmethod creature-sound ((boss boss) (event (eql :windup)))
  (if (boss-power boss) NIL (call-next-method)))

(defmethod casting-tempest-p ((boss boss))
  (or (and (eq (boss-power boss) :tornado) (not (dead boss)) (winding-up-p boss))
      (call-next-method)))

;; Big and heavy: no tornado lifts it, its own or the player's.
(defmethod vortex-proof-p ((boss boss)) T)

(defun enrage (boss)
  ;; It enrages between moves (its tick waits for one to end), and leaves the gap as it is. Then it
  ;; turns (turn.lisp): it roars, can't be hurt, and the room turns.
  (setf (enraged boss) T)
  (note-fight-enrage boss)
  (begin-turn boss)
  (play-sound :boss-enrage (location boss))
  (kick-dust (location boss) (* 0.6 *boss-quake-radius*) *ogre-dust-puffs* (container boss))
  (hit-stop 0.3 boss)
  (boss-enraged boss))

(defun update-boss-glow (boss)
  "The rim, the lamp and Warded's arc: dim asleep, pulsing awake, flaring as it roars, going out as it dies."
  (let* ((d (dead boss))
         (k (cond (d (max 0.0 (- 1.0 (/ d (max 0.1 (death-duration boss))))))
                  ;; Dim asleep, coming up as it rises (entrance.lisp).
                  ((dormant boss) (+ *sleep-glow* (* (- 1.0 *sleep-glow*) (sleep-lift boss))))
                  (T 1.0)))
         (pulse (+ 0.75 (* 0.25 (sin (* (if (enraged boss) 7.0 3.5) *light-clock*)))))
         (strength (* k (min 1.0 (+ pulse (* 1.5 (roar boss)))))))
    (cond ((and (not d) (< 0 (broken boss)))
           ;; Broken (stagger.lisp): its rim gutters like a dying flame.
           (light-rim boss (boss-glow-color boss) (+ 0.1 (random 0.45)) *boss-light-radius* 0.5))
          ((and (not d) (not (dormant boss)) (light-omen boss)))
          (T (light-rim boss (boss-glow-color boss) strength *boss-light-radius*)))
    (update-ward boss k)))

(defun ward-arc (entity)
  "Radians either side of ENTITY's facing that its warded front turns spells back from: the
billboard views its SHIELD-VIEWS covers (SHIELDED-P), each a quarter of pi wide."
  (* (+ (shield-views entity) 0.5) #.(float (/ pi 4) 0f0)))

(defun update-ward (entity k)
  "Show ENTITY's ward as a violet curtain of light on the floor round its front, over the sector
its reflection covers, turning with it; K dims it as the rim is dimmed."
  (let ((ward (ward entity))
        (up (ward-up-p entity)))
    (when (and (null ward) (container entity) up (not (dead entity)))
      (setf ward (make-instance 'aurora :centre (vcopy (location entity)) :radius (+ (body-radius entity) *ward-reach*)
                                        :colors *ward-colors* :spin 0.15 :twist 0.05 :arc (ward-arc entity))
            (ward entity) ward)
      (enter ward (container entity)))
    (setf (ward-sound entity)
          (hold-loop (ward-sound entity)
                     (and ward (container entity) up (not (dead entity)) (ward-hum-p entity) :ward-hum)
                     (location entity) k))
    (when ward
      (let* ((loc (location entity))
             (floor (and *nav-grid* (nav-floor-at (vx loc) (vy loc) (vz loc))))
             (centre (centre ward)))
        (setf (vx centre) (vx loc) (vy centre) (float (or floor (vy loc)) 0f0) (vz centre) (vz loc)
              ;; Round the ring from +X toward +Z: the facing's (sin, -cos) is a quarter turn back.
              (aurora-arc-middle ward) (float (- (facing entity) (/ pi 2)) 0f0)
              (aurora-height ward) *ward-height*
              (aurora-strength ward) (if up (* *ward-strength* k) 0.0))))))

(defmethod leave :after ((entity ward-arc-mixin) container)
  (setf (ward-sound entity) (stop-loop (ward-sound entity)))
  (when (ward entity)
    (despawn (ward entity))
    (setf (ward entity) NIL)))

;; Down while it reels (REEL: the maul knocked it aside, or it is broken), as SHIELDED-P says.
(defmethod ward-up-p ((boss boss)) (and (boss-warded-p boss) (<= (reel boss) 0.0)))

;; Not while it sleeps: a sound carries up to *HEARING-REACH* through the doorways, so a
;; sleeping boss's hum would be heard well before its arena.
(defmethod ward-hum-p ((boss boss)) (not (dormant-p boss)))

(define-handler (boss tick :after) (dt)
  (let ((arena *arena*))
    (unless (frozen-p)
      (let ((dt (min dt 0.05)))
        (setf (roar boss) (max 0.0 (- (roar boss) dt)))
        (cond ((dead boss)
               (follow-move boss dt)
               ;; Its summons die with it.
               (loop for c across *creatures*
                     do (when (and (summoned c) (eq (summoner c) boss) (not (dead c)))
                          (burn c (health c))))
               (when (and arena (eq (arena-boss arena) boss) (or (death-beat arena) (sealed arena)))
                 (update-death-beat arena boss dt))
               (when (and (eq *game-state* :playing) (< (+ (death-duration boss) *victory-delay*) (dead boss)))
                 (if (eq *level* :generated)
                     (win-run)
                     ;; Elsewhere (the test level) there is no run to win: the gate goes up
                     ;; again, so the player can leave.
                     (when (and arena (sealed arena))
                       (play-sound :gate-rise (connector-location (arena-door arena)))
                       (unseal-arena)))))
              ((and arena (eq (arena-boss arena) boss) (arena-wake arena))
               (update-wake arena boss dt))
              ((dormant boss)
               (when (and arena (eq (arena-boss arena) boss) *player* (< 0 (health *player*))
                          (player-in-arena-p arena *arena-trigger-depth*))
                 (seal-arena)))
              (T
               (setf (alert boss) (max (alert boss) *alert-time*)
                     (power-gap boss) (max 0.0 (- (power-gap boss) dt)))
               (loop for (name left) on (power-cooldowns boss) by #'cddr
                     do (setf (getf (power-cooldowns boss) name) (max 0.0 (- left dt))))
               (update-turn boss dt)
               (follow-move boss dt)
               (update-stagger boss dt)
               (power-tick boss dt)
               (unless (eq (brain boss) :attacking)
                 (setf (boss-power boss) NIL))
               ;; Between moves, and not while broken: enraging breaks off nothing.
               (when (and (not (enraged boss)) (null (move boss)) (<= (broken boss) 0.0)
                          (<= (health boss) (* *boss-enrage-at* (max-health boss))))
                 (enrage boss)))))
      (when (and arena (eq (arena-boss arena) boss))
        (update-gutter arena dt))
      (when (and arena (sealed arena) (< (gate-drop arena) 1.0))
        (setf (gate-drop arena) (min 1.0 (+ (gate-drop arena) (/ dt *gate-drop-time*))))
        (place-gate arena)))
    (update-boss-glow boss)
    (update-boss-mark boss)
    (sync-boss-look boss)))

;;; Its look: a warm cast over the whole body and a pulsing rim (RIM-GLOW).

(defmethod rim-shade ((boss boss)) (sleep-shade boss *boss-shade*))

;;; What a kind's boss does otherwise is in its kind's file (its class is DEFINE-MONSTER's), but the
;;; knight's, whose numbers are the boss's.

;; Its shield charge (knight.lisp) hits as hard as its mace does, and a crash shakes it less.
(defmethod charge-damage ((boss knight-boss)) (round (* *boss-damage-scale* (call-next-method))))
(defmethod charge-reel-time ((boss knight-boss) cause)
  (ecase cause (:crash *charge-boss-crash-reel*) (:spear *charge-boss-spear-reel*)))
