(in-package #:hexmaw)

;;; The necromancer and the skeletons it raises. The necromancer keeps its distance as
;;; the acolyte does, but has three abilities, each with its own wind-up and cooldown:
;;; it raises a skeleton from an intact corpse (a long channel a hit breaks), draws a
;;; grave circle under the player that strikes everything living in it a few seconds
;;; later (spells.lisp), and between them throws homing grave skulls. Raising tears the
;;; corpse apart, so each body gives one skeleton; a skeleton cut down leaves a pile of
;;; bones that can be raised again, unless the blow shattered it (its gibs).

;;; The skeleton (SKELETON-WARRIOR: Trial already has a SKELETON, for skeletal animation).

(defparameter *skeleton-height* 1.8 "Skeleton height in metres, skull to feet.")

(define-shader-entity skeleton-warrior (creature) ())

(define-monster skeleton-warrior
  ;; Sliced at 115 px tall, so its art pixels are the imp's size (96 px for 1.5 m).
  :sprites ("skeleton" :height *skeleton-height* :px 115
            :strips (;; It falls apart into a pile of bones, the corpse; played backwards, it gets up
                     ;; out of one (SHOW-RISING). Front view only, the jolted skeleton in frame 1 115 px.
                     (death-animation "death" :fps 8)
                     ;; A loping walk, four frames per view; its cells are 119 px tall, the standing
                     ;; skeleton 115 px. The frame follows the distance walked (STRIDE), so :FPS is unused.
                     (walk-animation "walk" :loop T :cell 119)
                     ;; An overhead chop: sword raised, the swing, the blow low, recover. Its cells
                     ;; are 153 px tall to fit the raised sword. The frames run on ATTACK-FRAME-TIMES.
                     (attack-animation "attack" :cell 153)
                     ;; The flinch: jolt, then stagger, two frames per view over *STAGGER-TIME*.
                     (hurt-animation "hurt" :cell 116)))
  :stats (max-health 20
          pain-chance 20
          bleeds NIL
          undead T
          ;; Dry bones are brittle: most killing blows shatter them.
          gibs '((:bones (:head 0) 1 2 3 3 4 4 5 6 7 7))
          gib-overkill 0.1
          attack-damage '(7 11)
          attack-reach 0.7
          attack-frame-times '(0.35 0.1 0.25 0.35)
          attack-pause 0.45
          lunge-speed 3.0
          stride 0.26
          walk-speed 1.1
          chase-speed 3.0
          wander-radius 3.0
          knockback-scale 0.8
          ;; Raised in numbers: they spread round a raised shield.
          flanks T)
  :sounds (:alert :skeleton-alert :pain :skeleton-pain :death :skeleton-collapse :windup :skeleton-chop
           :step :step-bone)
  :resists (:frost 0.5)
  :gold 3)

(defun spawn-raised-skeleton (corpse container &optional summoner)
  "Raise a skeleton where CORPSE lies, on SUMMONER's side, getting up and already hunting what
SUMMONER hunts (or the player). Returns it."
  (let* ((loc (location corpse))
         (target (if summoner (hunt-target summoner) *player*))
         (feet (and target (body-feet target)))
         (skeleton (make-instance 'skeleton-warrior :location (vcopy loc) :summoned T :summoner summoner
                                            :facing (if feet
                                                        (atan (- (vx feet) (vx loc)) (- (vz loc) (vz feet)))
                                                        (facing corpse)))))
    (when (and target (hostile-p skeleton target))
      (set-target skeleton target))
    (setf (rising skeleton) (death-duration skeleton)
          (alert skeleton) (alert-time))
    (spawn-creature skeleton container)
    (update-creature-look skeleton)
    (play-sound :skeleton-rise loc)
    skeleton))

;;; The necromancer.

(defparameter *necromancer-height* 2.0 "Necromancer height in metres, staff top to feet.")
(defparameter *raise-range* 10.0 "Metres from the necromancer a corpse can be raised.")
(defparameter *raise-light-color* (vec 0.3 1.4 0.4) "The glow over a corpse being raised, at its brightest.")
(defparameter *raise-light-radius* 3.0)
(defparameter *nova-range* 9.0 "Metres from the necromancer the player can be for it to draw its grave circle.")
(defparameter *exhume-cooldown* 16.0 "Seconds from one exhume (the Archnecromancer's) to the next.")
(defparameter *exhume-first* 6.0 "Seconds of cooldown its exhume starts with.")
(defparameter *grave-walk-cooldown* 9.0 "Seconds from one grave-walk (the Archnecromancer's) to the next.")
(defparameter *corpse-burst-cooldown* 10.0 "Seconds from one corpse burst (the Archnecromancer's) to the next.")

(define-shader-entity necromancer (ability-user creature)
  ((raise-target :initform NIL :accessor raise-target :documentation "The corpse it is raising.")
   (raise-extras :initform () :accessor raise-extras
                 :documentation "The other corpses it raises with RAISE-TARGET (the Archnecromancer's phase two).")
   (raise-lamps :initform () :accessor raise-lamps :documentation "A lamp over each corpse being raised.")
   (exhume-points :initform () :accessor exhume-points
                  :documentation "Where the graves of the Archnecromancer's exhume tear open, on the floor.")
   (raise-sound :initform NIL :accessor raise-sound :documentation "The channel's loop while it runs.")
   (crowding :initform 0.0 :accessor crowding
             :documentation "Seconds its target has kept within *GRAVE-WALK-REACH* (the Archnecromancer's).")
   (grave-walk-to :initform NIL :accessor grave-walk-to
                  :documentation "The bier its grave-walk comes up on, on its top.")
   (burst-corpses :initform () :accessor burst-corpses
                  :documentation "The corpses its corpse burst (the Archnecromancer's) is filling, to burst.")
   (burst-points :initform () :accessor burst-points :documentation "Where they lie, on the floor: its rings.")
   (burst-lamps :initform () :accessor burst-lamps :documentation "A lamp over each, through the wind-up.")
   (burst-sound :initform NIL :accessor burst-sound :documentation "The wind-up's loop while it runs.")))

(define-monster necromancer
  ;; Sliced at 128 px tall for its 2 m, staff included, at the imp's art pixel size.
  :sprites ("necromancer" :height *necromancer-height* :px 128
            :strips (;; It falls face down beside its staff. Front view only; its cells are 131 px
                     ;; tall, the jolted necromancer in frame 1 128 px, staff and all.
                     (death-animation "death" :fps 9 :cell 131)
                     ;; A shuffling walk leaning on the staff, four frames per view; its cells are
                     ;; 131 px tall, the standing necromancer 128 px.
                     (walk-animation "walk" :loop T :cell 131)
                     ;; The raise and the grave circle: the staff raised high, the free hand flaring
                     ;; green (the frame the raise's channel holds), the hand thrust out, recover. Its
                     ;; cells are 170 px tall to fit the raised staff.
                     (NIL "cast" :cell 170)
                     ;; The grave skull: the staff swung back, then forward with the skull on it
                     ;; blazing (the release), follow-through, recover. Cells 142 px tall.
                     (NIL "thrust" :cell 142)
                     ;; The flinch: jolt, then stagger, two frames per view over *STAGGER-TIME*.
                     ;; Its boss's roar as it turns at half health (turn.lisp): front view only.
                     (NIL "roar" :cell 146)
                     (hurt-animation "hurt" :cell 130)))
  :stats (max-health 35
          ;; Frail: a hit usually breaks its cast, the raise's channel too.
          pain-chance 35
          attack-range 12.0
          keep-away 5.0
          ;; The staff is in its right hand.
          cast-offset 0.35
          stride 0.27
          walk-speed 1.0
          chase-speed 1.6
          wander-radius 2.0
          gibs '((:flesh 0 0 1 1 2 3 4 5 6 6 7 7))
          gib-scale 1.15)
  :abilities ((:skull :spell 'grave-skull :animation 'necromancer-thrust
                      :frame-times '(0.25 0.12 0.2 0.3) :hit-frame 1 :pause 1.0)
              ;; The channel's held frame is the warning: two seconds to break it with a hit.
              (:raise :animation 'necromancer-cast
                      :frame-times '(0.3 1.7 0.25 0.35) :hit-frame 2 :pause 0.8 :cooldown 7.0 :first 0.0)
              (:nova :spell 'grave-spikes :animation 'necromancer-cast
                     :frame-times '(0.3 0.25 0.25 0.35) :hit-frame 2 :pause 1.0 :cooldown 14.0 :first 0.0)
              ;; The Archnecromancer's only: the staff driven into the floor, and graves tear open.
              (:exhume :animation 'necromancer-cast
                       :frame-times '(0.3 0.9 0.25 0.35) :hit-frame 2 :pause 0.8
                       :cooldown *exhume-cooldown* :first *exhume-first*)
              ;; The Archnecromancer's only: it sinks into the floor and comes up on another bier.
              (:grave-walk :animation 'necromancer-cast
                           :frame-times '(0.35 0.65 0.15 0.35) :hit-frame 2 :pause 0.6
                           :cooldown *grave-walk-cooldown* :first 0.0)
              ;; The Archnecromancer's, in its phase two: corpses round the player fill with green light
              ;; and burst.
              (:corpse-burst :animation 'necromancer-cast
                             :frame-times '(0.3 1.2 0.2 0.4) :hit-frame 2 :pause 0.8
                             :cooldown *corpse-burst-cooldown* :first 0.0))
  ;; Its casts sound from the abilities (RELEASE-ATTACK), not a wind-up.
  :sounds (:alert :necro-alert :pain :necro-pain :death :necro-death :step :step-light)
  :gold 14
  :elite elite-necromancer
  ;; Its announced moves, as a boss (omens.lisp): their labels and omens.
  :tells ((:raise "Raise dead" :strike) (:nova "Grave circle" :move :area 2.5) (:exhume "Exhume" :move :area 0.3)
          (:grave-walk "Grave-walk" :strike :area 0.3) (:corpse-burst "Corpse burst" :move :area 0.3))
  :boss (necromancer-boss :title "Archnecromancer" :scale 1.5 :traits (:caster) :strip necromancer-cast
                          :kit (:arena "arena-crypt" :roar (necromancer-roar :front) :second (:summon) :phase-two :bone-prison :room :gutter :turn 2.0 :rear 1.25)
                          :names (("Mor" "Vel" "Ossu" "Thren" "Kaz" "Ulm") ("dath" "gorn" "ary" "odin" "mire" "esk"))))

(defmethod spares-p ((n necromancer) target) (undead target))

;;; The Archnecromancer (boss.lisp). Its signature is its raise: corpses lie in its arena for it
;;; (DRESS-ARENA), and while any it raised stands its front is warded, threads of green light running
;;; from each to it. Its second power is Summon, which calls up skeletons (MINION-CLASS); all its dead
;;; standing count against MAX-MINIONS. Its phase two is the bone prison (Move): a ring under the player,
;;; then a cage of bone bars bursting up on it; and its corpse burst (Move): corpses round the player fill
;;; with green light, then burst.

(defparameter *arena-corpses* 4 "Corpses laid in an Archnecromancer's arena for it to raise.")
(defparameter *boss-raise-frame-times* '(0.3 0.7 0.25 0.35)
  "The Archnecromancer's raise: 1 s to the release, half its kind's channel.")
(defparameter *phase-two-raises* 2 "Corpses the Archnecromancer raises at once in its phase two.")

(defmethod attack-frame-times ((boss necromancer-boss))
  (let ((ability (current-ability boss)))
    (if (and (null (boss-power boss)) ability (eq :raise (ability-name ability)))
        *boss-raise-frame-times*
        (call-next-method))))

(defparameter *thread-interval* 0.06 "Seconds between the motes of light its standing dead send it.")
(defparameter *grave-walk-rise* 0.5 "Seconds it takes to rise out of the floor at a grave-walk's end.")
(defparameter *archnecro-max-dead* 5
  "Most of the Archnecromancer's dead standing at once, raised or summoned: its Summon calls no more.")

(defmethod minion-class ((boss necromancer-boss)) 'skeleton-warrior)
(defmethod max-minions ((boss necromancer-boss)) *archnecro-max-dead*)

;; Its summoning sigils are the necromancer's green (tools/draw_summon_sigil.py --look grave), and
;; the flame that bursts up from them its grave circles' greens.
(define-fx-animation summon-sigil-grave "sprites/summon/sigil-grave" :loop T :size (/ 139 64.0))
(defparameter *grave-sigil-light* (vec 0.4 1.8 0.5) "Its sigils' lamp at full strength, before the burst.")
(defparameter *grave-sigil-flames*
  (list (vec 0.1 1.0 0.35) (vec 0.5 1.0 0.15) (vec 0.15 0.95 0.65) (vec 0.05 0.55 0.25) (vec 0.8 1.0 0.7))
  "The flame bursting up from them, as *SIGIL-FLAME-COLORS* (boss.lisp): the grave circle's greens.")
(defmethod summon-look ((boss necromancer-boss))
  (values 'summon-sigil-grave *grave-sigil-light* *grave-sigil-flames* :necro-sigil :necro-summon-burst))

(defun lay-corpse (boss at facing container &key summoned)
  "Lay a skeleton long dead at AT, BOSS's to raise. Its summoner BOSS, so the test level doesn't revive
it (STAYS-DEAD-P); SUMMONED for one laid in play, so a save recreates it and a reset takes it away."
  (let ((corpse (make-instance 'skeleton-warrior :location (vcopy at) :facing facing
                                                 :summoner boss :summoned summoned)))
    (setf (dead corpse) 100.0 (health corpse) 0)
    (spawn-creature corpse container)
    corpse))

(defparameter *bier-corpses* 2 "Corpses laid by each bier of the Archnecromancer's crypt.")
(defparameter *bier-corpse-distance* 2.6 "Metres from a bier's middle its corpses lie.")

(defun biers ()
  "The biers of the Archnecromancer's crypt (arena-crypt.txt): each its zone's low and high corners."
  (loop for (name low high) across *level-zones*
        when (eq name :bier) collect (cons low high)))

(defun bier-point (bier)
  "The middle of BIER's top."
  (let ((low (car bier)) (high (cdr bier)))
    (floor-under (vec (* 0.5 (+ (vx low) (vx high))) (+ (vy low) 0.6) (* 0.5 (+ (vz low) (vz high)))))))

(defun on-bier-p (point)
  "True if POINT is over one of the biers, a little margin round it included."
  (loop for (low . high) in (biers)
        thereis (and (< (- (vx low) 0.4) (vx point) (+ (vx high) 0.4))
                     (< (- (vz low) 0.4) (vz point) (+ (vz high) 0.4)))))

(defun lay-bier-corpses (boss container)
  "Lay *BIER-CORPSES* by each bier, on the side toward the room's middle (the biers' mean), either
side of the line to it. True if the arena has biers."
  (let ((biers (mapcar #'bier-point (biers))))
    (when biers
      (let ((mx (/ (reduce #'+ biers :key #'vx) (length biers)))
            (mz (/ (reduce #'+ biers :key #'vz) (length biers)))
            (loc (location boss))
            (n 0))
        (dolist (at biers)
          (let ((toward (atan (- mx (vx at)) (- (vz at) mz))))
            (dotimes (i *bier-corpses*)
              (let* ((a (+ toward (* (- i (/ (1- *bier-corpses*) 2.0)) 1.4)))
                     (p (vec (+ (vx at) (* *bier-corpse-distance* (sin a))) (vy loc)
                             (- (vz at) (* *bier-corpse-distance* (cos a))))))
                (multiple-value-bind (ci cj ck) (and *nav-grid* (nav-nearest-fitting p 0.4 1.8 :search 3))
                  (when ci
                    (let ((spot (nav-point ci cj ck)))
                      (when (and (same-arena-side-p loc spot 0.5) (not (on-bier-p spot)))
                        (lay-corpse boss spot (* (incf n) 1.7) container)))))))))
        T))))

(defmethod dress-arena ((boss necromancer-boss) container)
  ;; Skeletons long dead: by its crypt's biers, else fanned out in front of it. Its to raise. Built
  ;; with the level, so not summoned (a save finds them in the rebuild).
  (unless (lay-bier-corpses boss container)
    (fan-corpses boss container)))

(defun fan-corpses (boss container)
  (let ((loc (location boss))
        (yaw (facing boss)))
    (dotimes (i *arena-corpses*)
      (let* ((a (+ yaw (* (- i (/ (1- *arena-corpses*) 2.0)) 0.55)))
             (d (if (evenp i) 5.0 7.5))
             (p (vec (+ (vx loc) (* d (sin a))) (vy loc) (- (vz loc) (* d (cos a))))))
        (multiple-value-bind (ci cj ck) (and *nav-grid* (nav-nearest-fitting p 0.4 1.8 :search 3))
          (when ci
            (let ((at (nav-point ci cj ck)))
              (when (same-arena-side-p loc at 0.5)
                (lay-corpse boss at (+ yaw (* i 1.7)) container)))))))))

;;; Exhume, the Archnecromancer's own move (Move): it drives its staff into the floor and graves tear
;;; open round the player, one under their feet and others either side (and, enraged, behind them),
;;; ringed through the wind-up. At its release bone spikes burst up out of each (the spell
;;; EXHUME-GRAVE, spells.lisp): what stands in one is struck and the player held a moment, as a
;;; bloodroot's snare holds (the player's SNARE, its :ROOT the boss); and each grave leaves a corpse
;;; lying in it, its to raise, where the player stood.

(defparameter *exhume-radius* 0.9 "Metres across from its middle that a grave strikes.")
(defparameter *exhume-spread* 3.0 "Metres from the grave under the player to the others.")
(defparameter *exhume-graves* 3 "Graves it tears open, the first under the player.")
(defparameter *exhume-enraged-graves* 4 "Graves it tears open in its phase two.")
(defparameter *exhume-range* 14.0 "Metres off, in sight, the player can be for it to exhume.")
(defparameter *exhume-corpse-cap* 5
  "Corpses it may raise that may lie round it for it to exhume: no more, so no army is laid up.")
(defparameter *exhume-count-reach* 20.0 "Metres round it that a corpse counts against the cap.")
(defparameter *exhume-hold* 1.0 "Seconds a grave's spikes hold the player: no walk, run or jump.")
(defparameter *exhume-mark-height* 1.0 "Metres each grave's ring rises through the wind-up.")

(defun corpses-near (boss)
  "How many corpses BOSS could raise lie within *EXHUME-COUNT-REACH* of it."
  (let ((loc (location boss)))
    (count-if (lambda (c)
                (and (raisable-p c)
                     (< (+ (expt (- (vx (location c)) (vx loc)) 2) (expt (- (vz (location c)) (vz loc)) 2))
                        (expt *exhume-count-reach* 2))))
              *creatures*)))

(defgeneric exhume-ready-p (necromancer)
  (:documentation "True if NECROMANCER tears graves open round what it hunts now: only the Archnecromancer.")
  (:method ((necromancer necromancer)) NIL)
  (:method ((boss necromancer-boss))
    (let ((target (hunt-target boss)))
      (and target
           (ready-p boss :exhume)
           (on-a-floor-p target)
           (boss-sees-target-p boss *exhume-range*)
           (< (corpses-near boss) *exhume-corpse-cap*)))))

(defun grave-spot (boss point near)
  "A floor a corpse fits on near POINT, on BOSS's side of its arena's walls and within a step of NEAR's
height, or NIL."
  (multiple-value-bind (ci cj ck) (and *nav-grid* (nav-nearest-fitting point 0.4 1.8 :search 2))
    (when ci
      (let ((at (nav-point ci cj ck)))
        (when (and (same-arena-side-p (location boss) at 0.5)
                   (< (abs (- (vy at) (vy near))) 1.0))
          at)))))

(defun exhume-spots (boss)
  "Where BOSS's graves tear open: under what it hunts, then either side of it across BOSS's line to it,
and, enraged, behind it."
  (let* ((feet (body-feet (hunt-target boss)))
         (loc (location boss))
         (dx (- (vx feet) (vx loc)))
         (dz (- (vz feet) (vz loc)))
         (len (max 1f-3 (sqrt (+ (* dx dx) (* dz dz)))))
         (ux (/ dx len)) (uz (/ dz len))
         (count (if (enraged boss) *exhume-enraged-graves* *exhume-graves*))
         (spots (list (floor-under feet))))
    (loop for (ox oz) in (list (list (- uz) ux) (list uz (- ux)) (list ux uz))
          repeat (1- count)
          ;; Where a pillar or wall stands that far off, nearer.
          do (let ((spot (loop for d in (list *exhume-spread* (* 0.6 *exhume-spread*))
                                 thereis (grave-spot boss (vec (+ (vx feet) (* d ox)) (vy feet) (+ (vz feet) (* d oz)))
                                                     feet))))
               (when spot (push spot spots))))
    (nreverse spots)))

(defun begin-exhume (boss)
  ;; Where they open is chosen now, so their rings (POWER-MARK) show through the wind-up.
  (setf (exhume-points boss) (exhume-spots boss))
  (start-ability boss :exhume))

(defmethod mark-points ((boss necromancer-boss))
  (if (eq (move boss) :corpse-burst) (burst-points boss) (exhume-points boss)))

(defmethod power-mark ((boss necromancer-boss) (name (eql :exhume)))
  (list :points *exhume-radius* :height *exhume-mark-height*))

(defun exhume (boss)
  "The exhume's release: the graves tear open (EXHUME-GRAVE strikes at once, then CIRCLE-STRUCK lays a corpse)."
  (play-sound :grave-cast (location boss))
  (dolist (at (exhume-points boss))
    (cast-spell (find-spell 'exhume-grave) (vcopy at) (vec 0 0 -1) (container boss) :caster boss))
  (setf (exhume-points boss) ()))

(defmethod circle-struck ((name (eql 'exhume-grave)) circle)
  (let ((c (centre circle))
        (boss (caster circle)))
    (kick-dust c (* 0.5 *exhume-radius*) 4 (container circle))
    (spray-sparks (vec (vx c) (+ (vy c) 0.1) (vz c)) NIL 14 :ramp :dust :speed '(1.5 4.0))
    (when (and boss (not (dead boss)) (container boss))
      (lay-corpse boss c (random (float (* 2 pi) 0f0)) (container circle) :summoned T)
      (play-sound :skeleton-collapse c))))

(defmethod circle-victim ((name (eql 'exhume-grave)) circle target)
  (call-next-method)
  (unless (typep target 'creature)
    ;; Bone spikes close round the feet: held as a bloodroot's snare holds, unless a snare already does.
    (unless (snare target)
      (setf (snare target) (list :root (caster circle) :phase :held :left *exhume-hold* :hold *exhume-hold*
                                 :at (vcopy (feet target))))
      (play-sound :snare-grab))
    ;; Spikes round the feet, so the hold shows.
    (let ((at (feet target)))
      (dotimes (k 6)
        (let ((a (* k (/ (* 2 pi) 6))))
          (spawn-standing-fx 'grave-spikes (+ (vx at) (* 0.75 (cos a))) (vy at) (+ (vz at) (* 0.75 (sin a)))
                             (container circle)))))))

(defun update-exhume-hold (boss dt)
  "Count down the hold BOSS's graves put on the player, and let go at its end."
  (let* ((player *player*)
         (snare (and player (snare player))))
    (when (and snare (eq boss (getf snare :root)))
      (when (<= (decf (getf (snare player) :left) dt) 0)
        (break-snare player NIL)))))

(defun standing-dead (boss)
  "True if any of BOSS's raised dead stands."
  (loop for c across *creatures*
        thereis (and (eq (summoner c) boss) (undead c) (not (dead c)))))

(defmethod boss-warded-p ((boss necromancer-boss))
  (or (call-next-method) (standing-dead boss)))

(defmethod power-tick ((boss necromancer-boss) dt)
  ;; The threads its standing dead feed its ward by: motes of green running from each to it.
  (when (and (container boss) (< (random 1.0) (/ dt *thread-interval*)))
    (let ((to (location boss)))
      (loop for c across *creatures*
            do (when (and (eq (summoner c) boss) (undead c) (not (dead c)))
                 (let* ((from (location c))
                        (k (random 1.0))
                        (at (vec (+ (vx from) (* k (- (vx to) (vx from))))
                                 (+ (vy from) 1.0 (* k (- (+ (vy to) 1.6) (vy from) 1.0)))
                                 (+ (vz from) (* k (- (vz to) (vz from)))))))
                   (spray-sparks at (v- (vec (vx to) (+ (vy to) 1.6) (vz to)) at) 1 :ramp :grave
                                 :speed '(3.0 5.0) :spread 0.05))))))
  (update-exhume-hold boss dt)
  (update-corpse-burst boss dt)
  ;; Its rise, after a grave-walk's release.
  (when (<= 0 (power-run boss))
    (when (< *grave-walk-rise* (incf (power-run boss) dt))
      (setf (power-run boss) -1.0))))

(defmethod draw-sink ((boss necromancer-boss))
  (let ((h (sprite-height boss)))
    (cond ((and (eq (move boss) :grave-walk) (winding-p boss))
           ;; Through the wind-up, deeper and deeper: under by the release.
           (* h (expt (move-progress boss (move boss)) 2)))
          ((<= 0 (power-run boss))
           (* h (max 0.0 (- 1.0 (/ (power-run boss) *grave-walk-rise*)))))
          (T (call-next-method)))))

;;; The grave-walk, the Archnecromancer's answer to a player who keeps on top of it (Strike): crowded
;;; for *GRAVE-WALK-CROWD* seconds, it sinks into the floor through its wind-up and comes up on the bier
;;; of its crypt (arena-crypt.txt) furthest from them, rising out of the floor there. Its grave circle
;;; (a WALK-CIRCLE) draws itself in round it through the wind-up and strikes as it goes. A blow that makes
;;; it flinch in the wind-up keeps it where it is and the circle fades out; the count starts again from
;;; nothing either way.

(defparameter *grave-walk-reach* 4.0 "Metres from it within which its target crowds it.")
(defparameter *grave-walk-crowd* 2.5 "Seconds crowded before it grave-walks.")
(defparameter *grave-walk-min* 7.0 "Metres from its target that a bier it comes up on is at least.")
(defparameter *walk-circle-fade* 0.4 "Seconds a broken grave-walk's circle takes to draw itself out.")

;; Its circle, WALK-CIRCLE, is in spells.lisp, after SPELL-CIRCLE.

(defun walk-circle-of (boss)
  "BOSS's grave-walk circle being drawn, if any."
  (let ((found NIL))
    (for:for ((e over (container boss)))
      (when (and (typep e 'walk-circle) (eq (caster e) boss) (not (struck e)) (not (fading e)))
        (setf found e)))
    found))

(defun count-grave-crowding (necromancer dt)
  "Count the seconds the Archnecromancer's target stands within *GRAVE-WALK-REACH* of it, falling as
fast while it doesn't."
  (when (typep necromancer 'boss)
    (let ((target (and (not (dead necromancer)) (hunting-p necromancer) (hunt-target necromancer))))
      (setf (crowding necromancer)
            (if (and target (target-live-p target)
                     (< (target-distance necromancer target) *grave-walk-reach*))
                (min (+ (crowding necromancer) dt) (* 2 *grave-walk-crowd*))
                (max 0.0 (- (crowding necromancer) dt)))))))

(defun furthest-bier (boss)
  "The top of the bier furthest from BOSS's target, if one is *GRAVE-WALK-MIN* off it, on BOSS's side
of the arena's walls."
  (let* ((target (hunt-target boss))
         (feet (and target (body-feet target)))
         (best NIL)
         (best-d *grave-walk-min*))
    (when feet
      (dolist (bier (biers) best)
        (let* ((at (bier-point bier))
               (d (sqrt (+ (expt (- (vx at) (vx feet)) 2) (expt (- (vz at) (vz feet)) 2)))))
          (when (and (< best-d d) (same-arena-side-p (location boss) at 0.5))
            (setf best at best-d d)))))))

(defgeneric grave-walk-ready-p (necromancer)
  (:documentation "The bier top NECROMANCER grave-walks to now, or NIL: only the Archnecromancer does.")
  (:method ((necromancer necromancer)) NIL))

(defmethod grave-walk-ready-p ((boss necromancer-boss))
  (and (<= *grave-walk-crowd* (crowding boss))
       (ready-p boss :grave-walk)
       (furthest-bier boss)))

(defun begin-grave-walk (boss)
  (setf (grave-walk-to boss) (grave-walk-ready-p boss)
        (crowding boss) 0.0)
  (kick-dust (vcopy (location boss)) 0.8 4 (container boss))
  (start-ability boss :grave-walk)
  (let* ((loc (location boss))
         (c (floor-under (vec (vx loc) (+ (vy loc) 0.3) (vz loc)))))
    (play-sound :grave-sink loc)
    (enter (make-instance 'walk-circle :spell (find-spell 'grave-walk-circle) :caster boss
                                       :centre c :location (vcopy c)
                                       :animation (find-fx-animation 'grave-circle))
           (container boss)))
  T)

(defun grave-walk (boss)
  "The grave-walk's release: BOSS, sunk under the floor, comes up on its bier."
  (let ((to (grave-walk-to boss))
        (loc (location boss)))
    (setf (grave-walk-to boss) NIL)
    (when to
      ;; Its grave circle strikes where it went down.
      (let ((circle (walk-circle-of boss)))
        (when circle
          (strike-circle circle)
          (burst-ring circle (pop (rings-left circle)))))
      (kick-dust (vcopy loc) 1.0 5 (container boss))
      (play-sound :grave-surface to)
      (v<- loc to)
      (let ((kb (momentum boss))) (setf (vx kb) 0.0 (vy kb) 0.0 (vz kb) 0.0))
      (setf (path boss) ()
            (power-run boss) 0.0)
      (kick-dust (vcopy to) 1.2 6 (container boss))
      (spray-sparks (vec (vx to) (+ (vy to) 0.3) (vz to)) NIL 24 :ramp :grave :speed '(2.0 5.0))
      (face-target boss))))

;;; The bone prison, the Archnecromancer's phase two (Move): a ring stands round where the player is,
;;; then a cage of *PRISON-BARS* bone bars (BONE-BAR) bursts up on it, too close together to pass. A
;;; player on the ring as it closes is hurt and thrown in. The bars stand *PRISON-TIME*, or till its
;;; death; each breaks to a blow or two, and its skulls and circles pass them by (they are undead), so a
;;; player who stays in the cage is a mark. It never closes the cage round itself: its target must be
;;; *PRISON-MIN* off.

(defparameter *prison-radius* 2.4 "Metres from the ring's middle to its bars.")
(defparameter *prison-bars* 20
  "Bars round the ring: with *BAR-BODY*, the gaps between them (bodies are upright boxes) under the player's
width whichever way the ring runs.")
(defparameter *prison-time* 7.0 "Seconds the bars stand.")
(defparameter *prison-min* 5.0 "Metres off its target must be for it to raise the prison.")
(defparameter *prison-range* 14.0 "Metres off, in sight, its target may be.")
(defparameter *prison-damage* '(8 12) "Harm to one on the ring as the bars burst up; no shield takes it.")
(defparameter *prison-throw* 4.0 "M/s one on the ring is thrown in by.")
(defparameter *prison-mark-height* 2.2 "Metres the ring's curtain rises through the wind-up.")
(defparameter *bar-height* 2.4 "Metres a bar stands.")
(defparameter *bar-body* 0.3 "Metres a bar's body reaches from its middle (to its square's sides).")
(defparameter *bar-health* 12 "A sword's blow or two; a Fire Bolt and a bit. One broken opens a way out.")

(define-shader-entity bone-bar (creature)
  ((warden :initarg :warden :initform NIL :accessor warden :documentation "The Archnecromancer that raised it.")
   (bar-age :initform 0.0 :accessor bar-age :documentation "Seconds since it burst up.")
   (crumbling :initform NIL :accessor crumbling
              :documentation "True once the prison falls apart: the whole cage plays one sound, not each bar.")))

(define-monster bone-bar
  ;; One view: a column of fused bones looks the same from every side. Its death crumbles it to a heap,
  ;; and played backwards (SHOW-RISING) assembles it out of the floor.
  :sprites ("bone-bar" :height *bar-height* :views (:front)
            :strips ((death-animation "death" :fps 16 :size (/ 154 64.0))))
  :stats (max-health *bar-health*
          pain-chance 0
          body-radius *bar-body*
          walk-speed 0.0
          wander-radius 0.0
          knockback-scale 0.0
          undead T
          bleeds NIL
          death-blood 0)
  :sounds (:pain :bone-hit :death :bone-shatter))

(defmethod rooted-p ((bar bone-bar)) T)
(defmethod creature-sound :around ((bar bone-bar) event)
  (unless (and (eq event :death) (crumbling bar))
    (call-next-method)))
(defmethod wander ((bar bone-bar)) (setf (idle-timer bar) (wander-pause)))

(define-handler (bone-bar tick :before) ()
  (let ((m (momentum bone-bar)))
    (setf (vx m) 0.0 (vy m) 0.0 (vz m) 0.0)))

(define-handler (bone-bar tick :after) (dt)
  (unless (frozen-p)
    (cond ((dead bone-bar)
           ;; Crumbled: gone once its heap has fallen.
           (when (and (container bone-bar) (< (+ (death-duration bone-bar) 0.3) (dead bone-bar)))
             (despawn bone-bar)))
          (T
           (let ((warden (warden bone-bar)))
             (when (or (< *prison-time* (incf (bar-age bone-bar) dt))
                       (null warden) (dead warden) (null (container warden)))
               (crumble-prison bone-bar)))))))

(defun crumble-prison (bar)
  "BAR's prison falls apart: every bar of its warden's still standing crumbles at once, to one sound."
  (let ((bars (loop for c across *creatures*
                    when (and (typep c 'bone-bar) (eq (warden c) (warden bar)) (not (dead c)) (container c))
                      collect c)))
    (when bars
      (let ((x 0.0) (y 0.0) (z 0.0) (n (float (length bars) 0f0)))
        (dolist (b bars)
          (let ((at (location b))) (incf x (vx at)) (incf y (vy at)) (incf z (vz at))))
        (play-sound :prison-crumble (vec (/ x n) (/ y n) (/ z n))))
      (dolist (b bars)
        (setf (crumbling b) T)
        (burn b (health b))))))

(defun prison-up-p (boss)
  "True while any bar of BOSS's prison stands."
  (loop for c across *creatures*
        thereis (and (typep c 'bone-bar) (eq (warden c) boss) (not (dead c)) (container c))))

(defmethod power-mark ((boss necromancer-boss) (name (eql :bone-prison)))
  (list :point *prison-radius* :height *prison-mark-height*))

(defparameter *bar-radii* '(2.4 2.15 1.9 2.65)
  "Metres from the ring's middle a bar may stand, tried in turn: where a pillar or a sarcophagus stands on
the ring, the bar stands just in front of it or behind it, so no gap opens beside it.")

(defun bar-spot (centre angle)
  "Where the prison's bar at ANGLE round CENTRE stands: on a floor within a metre of CENTRE's, out of rock,
at the first of *BAR-RADII* that has room; or NIL where rock fills them all (and closes the ring itself)."
  (loop for r in *bar-radii*
        for x = (+ (vx centre) (* r (sin angle)))
        for z = (- (vz centre) (* r (cos angle)))
        for y = (or (and *nav-grid* (nav-floor-at x (+ (vy centre) 0.5) z))
                    (and (solid-at x (- (vy centre) 0.1) z) (vy centre)))
        when (and y (< (abs (- y (vy centre))) 1.0)
                  (not (solid-at x (+ y 0.2) z))
                  (not (solid-at x (+ y 1.0) z)))
          return (vec x y z)))

(defun bar-spots (centre)
  "Where the prison's bars round CENTRE stand."
  (loop for i below *prison-bars*
        for spot = (bar-spot centre (float (* i (/ (* 2 pi) *prison-bars*)) 0f0))
        when spot collect spot))

(defun close-prison (boss)
  "The bone prison's release: its bars burst up round its POWER-POINT, one on the ring thrown in."
  (let* ((at (vcopy (power-point boss)))
         (container (container boss))
         (player *player*))
    ;; One on the ring is hurt and thrown in, out from under the bars.
    (when (and player (< 0 (health player)))
      (let* ((feet (feet player))
             (dx (- (vx feet) (vx at))) (dz (- (vz feet) (vz at)))
             (d (sqrt (+ (* dx dx) (* dz dz)))))
        (when (and (< (abs (- d *prison-radius*)) (+ *bar-body* *player-radius* 0.1))
                   (< -0.6 (- (vy feet) (vy at)) 2.0))
          (let* ((ux (/ dx (max d 1f-3))) (uz (/ dz (max d 1f-3)))
                 (in (- *prison-radius* *bar-body* *player-radius* 0.15)))
            (setf (vx feet) (+ (vx at) (* in ux)) (vz feet) (+ (vz at) (* in uz)))
            (hurt-player player (roll *prison-damage*)
                         (vec (+ (vx at) (* 2 *prison-radius* ux)) (vy feet) (+ (vz at) (* 2 *prison-radius* uz)))
                         :shove *prison-throw* :unblockable T :by boss)))))
    (dolist (spot (bar-spots at))
      (let ((bar (make-instance 'bone-bar :location spot :summoned T :warden boss)))
        (setf (rising bar) (death-duration bar))
        (spawn-creature bar container)
        (update-creature-look bar)
        (kick-grit (vx spot) (vy spot) (vz spot) 4)))
    (kick-dust at *prison-radius* 8 container)
    (play-sound :prison-close at)
    (kick-camera-from at 0.5 14.0)))

(define-boss-power :bone-prison
  :label "Bone prison" :cooldown 15.0 :frame-times '(0.3 1.0 0.2 0.4) :pause 0.8 :omen :move
  :deny '(:flyer :rooted)
  :band (lambda (boss) (declare (ignore boss)) (list :far *prison-min* *prison-range*))
  :usable (lambda (boss)
            (let ((target (hunt-target boss)))
              (and (boss-sees-target-p boss *prison-range*) (on-a-floor-p target)
                   (not (target-swimming-p target)) (not (prison-up-p boss)))))
  :start (lambda (boss)
           (v<- (power-point boss) (floor-under (body-feet (hunt-target boss))))
           (start-power-attack boss :bone-prison)
           T)
  :release #'close-prison)

;;; The corpse burst, its other phase two (Move, its own move): the corpses lying round the player,
;;; up to *CORPSE-BURST-COUNT* within *CORPSE-BURST-REACH* (the nearest within *CORPSE-BURST-TRIGGER*),
;;; fill with its green light through the wind-up, motes of it streaming into each from all round and
;;; above, at the height of the player's eye, so it shows looking straight ahead; a ring stands round
;;; each. Then each bursts (the spell CORPSE-BURST), bone shrapnel striking all round it. A corpse
;;; pulped by the maul or raised meanwhile doesn't burst.

(defparameter *corpse-burst-reach* 7.0 "Metres from its target a corpse it bursts may lie.")
(defparameter *corpse-burst-trigger* 4.0 "Metres from its target the nearest such corpse must lie.")
(defparameter *corpse-burst-count* 3 "Most corpses it bursts at once.")
(defparameter *corpse-burst-radius* 2.5 "The burst's reach, for its ring (the spell's area).")
(defparameter *corpse-burst-mark-height* 1.8 "Metres each ring's curtain rises.")
(defparameter *burst-motes* '(40.0 150.0) "Motes a second streaming into each corpse, at the wind-up's start and end.")
(defparameter *burst-mote-from* '(1.2 2.8) "Metres across from the corpse its motes start.")
(defparameter *burst-mote-height* '(0.9 2.9) "Metres over its floor its motes start.")
(defparameter *burst-mote-time* '(0.35 0.6) "Seconds a mote takes to reach the corpse.")
(defparameter *burst-light-radius* 3.5)
(defparameter *burst-mote-clearance* 1.2 "Metres from the player's eye no mote starts.")

(defun corpses-round (boss target)
  "Up to *CORPSE-BURST-COUNT* corpses lying within *CORPSE-BURST-REACH* of TARGET, nearest first, on
BOSS's side of its arena's walls."
  (let ((feet (body-feet target))
        (found ()))
    (loop for c across *creatures*
          for at = (location c)
          for d = (sqrt (+ (expt (- (vx at) (vx feet)) 2) (expt (- (vz at) (vz feet)) 2)))
          when (and (< d *corpse-burst-reach*) (raisable-p c)
                    (< (abs (- (vy at) (vy feet))) 1.5)
                    (same-arena-side-p (location boss) at 0.5))
            do (push (cons d c) found))
    (setf found (sort found #'< :key #'car))
    (when (and found (< (car (first found)) *corpse-burst-trigger*))
      (mapcar #'cdr (subseq found 0 (min *corpse-burst-count* (length found)))))))

(defgeneric corpse-burst-ready-p (necromancer)
  (:documentation "The corpses NECROMANCER bursts now, or NIL: only the Archnecromancer, in its phase two.")
  (:method ((necromancer necromancer)) NIL))

(defmethod corpse-burst-ready-p ((boss necromancer-boss))
  (let ((target (hunt-target boss)))
    (and target
         (enraged boss)
         (ready-p boss :corpse-burst)
         (on-a-floor-p target)
         (corpses-round boss target))))

(defun begin-corpse-burst (boss)
  (let ((corpses (corpses-round boss (hunt-target boss))))
    (setf (burst-corpses boss) corpses
          (burst-points boss) (mapcar (lambda (c)
                                        (let ((at (location c)))
                                          (floor-under (vec (vx at) (+ (vy at) 0.3) (vz at)))))
                                      corpses))
    (play-sound :grave-cast (location boss))
    (start-ability boss :corpse-burst)))

(defun corpse-bursting-p (boss)
  "True while BOSS's corpse burst winds up."
  (and (not (dead boss)) (eq (move boss) :corpse-burst) (winding-p boss) (burst-corpses boss)))

(defun draw-mote (from to time ramp)
  "Throw one spark from FROM that comes to TO in TIME seconds, under the sparks' gravity and drag
(sparks.lisp), and goes out there."
  (let* ((c (float *spark-drag* 0f0))
         (g (float *spark-gravity* 0f0))
         (time (float time 0f0))
         (f (/ (- 1f0 (exp (- (* c time)))) c)))
    (spawn-spark 1 (spark-ramp-index ramp) (vx from) (vy from) (vz from)
                 (/ (- (vx to) (vx from)) f)
                 (- (/ (+ (- (vy to) (vy from)) (/ (* g time) c)) f) (/ g c))
                 (/ (- (vz to) (vz from)) f)
                 time)))

(defun update-corpse-burst (boss dt)
  "The corpse burst's tell: each corpse lit, stirring, motes of green light streaming into it; put
out once the wind-up is over or broken."
  (cond ((corpse-bursting-p boss)
         (let* ((k (move-progress boss :corpse-burst))
                (rate (+ (first *burst-motes*) (* k (- (second *burst-motes*) (first *burst-motes*)))))
                (lamps (burst-lamps boss))
                (eye (and *player* (v+ (feet *player*) (vec 0 (eye *player*) 0)))))
           (unless (and lamps (every (lambda (lamp) (find lamp *lamps*)) lamps))
             (dolist (lamp lamps) (remove-lamp lamp))
             (setf lamps (loop for at in (burst-points boss)
                               collect (add-lamp (vec (vx at) (+ (vy at) 0.6) (vz at)) (vec 0 0 0)
                                                 *burst-light-radius* :flicker 0.3))
                   (burst-lamps boss) lamps))
           (loop for corpse in (burst-corpses boss)
                 for at in (burst-points boss)
                 for lamp in lamps
                 do (let ((color (color lamp))
                          (live (raisable-p corpse))
                          (glow (* 1.4 (+ 0.2 k))))
                      (setf (vx color) (if live (* glow (vx *raise-light-color*)) 0.0)
                            (vy color) (if live (* glow (vy *raise-light-color*)) 0.0)
                            (vz color) (if live (* glow (vz *raise-light-color*)) 0.0))
                      (when live
                        (setf (stirring corpse) 0.1)
                        (let ((to (vec (vx at) (+ (vy at) 0.25) (vz at))))
                          (loop repeat (floor (+ (* rate dt) (random 1.0)))
                                do (let* ((a (random (float (* 2 pi) 0f0)))
                                          (r (range-random *burst-mote-from*))
                                          (from (vec (+ (vx at) (* r (sin a)))
                                                     (+ (vy at) (range-random *burst-mote-height*))
                                                     (+ (vz at) (* r (cos a))))))
                                     ;; None from right by the eye, where a streak fills the view.
                                     (unless (or (solid-at (vx from) (vy from) (vz from))
                                                 (and eye (< (vdistance from eye) *burst-mote-clearance*)))
                                       (draw-mote from to (range-random *burst-mote-time*) :grave))))))))
           (let ((first-at (first (burst-points boss))))
             (if (burst-sound boss)
                 (move-loop (burst-sound boss) first-at)
                 (setf (burst-sound boss) (start-loop :corpse-swell first-at))))))
        (T
         (setf (burst-sound boss) (stop-loop (burst-sound boss)))
         (when (burst-lamps boss)
           (dolist (lamp (burst-lamps boss)) (remove-lamp lamp))
           (setf (burst-lamps boss) ()))
         ;; Broken off: the corpses lie as they were.
         (unless (and (eq (move boss) :corpse-burst) (winding-p boss))
           (setf (burst-corpses boss) () (burst-points boss) ())))))

(defmethod power-mark ((boss necromancer-boss) (name (eql :corpse-burst)))
  (list :points *corpse-burst-radius* :height *corpse-burst-mark-height*))

(defun burst-corpses-now (boss)
  "The corpse burst's release: each corpse still whole bursts, bone shrapnel all round it."
  (let ((spell (find-spell 'corpse-burst))
        (container (container boss)))
    (loop for corpse in (burst-corpses boss)
          for at in (burst-points boss)
          do (when (and corpse container (raisable-p corpse))
               (let ((mid (vec (vx at) (+ (vy at) 0.5) (vz at))))
                 (tear-apart corpse :from (vec (vx at) (- (vy at) 1.0) (vz at)))
                 (burst-spell spell mid boss)
                 (play-impact spell mid container)
                 (play-sound :corpse-burst mid)
                 (spray-sparks mid NIL 40 :ramp :grave :speed '(4.0 10.0))
                 (spray-sparks (vec (vx at) (+ (vy at) 0.1) (vz at)) NIL 16 :kind :grit :speed '(2.0 6.0))
                 (kick-camera-from mid 0.5 12.0))))
    (setf (burst-corpses boss) () (burst-points boss) ())))

(defun raisable-p (corpse)
  "True if CORPSE can be raised: dead and done falling, whole, and of flesh or bone."
  (and (dead corpse)
       (not (whirl corpse))
       (not (flung corpse))
       (not (gibbed corpse))
       (gibs corpse)
       (< (death-duration corpse) (dead corpse))))

(defgeneric raise-count (necromancer)
  (:documentation "How many corpses NECROMANCER raises in one channel.")
  (:method ((necromancer necromancer)) 1)
  (:method ((boss necromancer-boss)) (if (enraged boss) *phase-two-raises* 1)))

(defun corpses-to-raise (necromancer &optional (count 1))
  "The COUNT nearest corpses NECROMANCER can raise, nearest first: within *RAISE-RANGE* and in sight."
  (let ((loc (location necromancer))
        (found ()))
    (loop for c across *creatures*
          for at = (location c)
          for d = (sqrt (+ (expt (- (vx at) (vx loc)) 2) (expt (- (vz at) (vz loc)) 2)))
          when (and (< d *raise-range*) (raisable-p c)
                    (< (abs (- (vy at) (vy loc))) 1.0)
                    (clear-path-p loc at 1.0))
            do (push (cons d c) found))
    (mapcar #'cdr (subseq (sort found #'< :key #'car) 0 (min count (length found))))))

(defmethod hunt-from-range ((necromancer necromancer))
  "Back off from a target too close; raise a corpse if one is in reach; draw the grave
circle under a target in range and sight, standing (not swimming: it is drawn on a floor);
else throw skulls, or close in."
  (let* ((distance (target-distance necromancer))
         (target (hunt-target necromancer))
         (feet (body-feet target))
         (corpses ()))
    (cond ((grave-walk-ready-p necromancer)
           (begin-grave-walk necromancer))
          ((and (backs-off-p necromancer distance) (retreat necromancer)))
          ((exhume-ready-p necromancer)
           (begin-exhume necromancer))
          ((corpse-burst-ready-p necromancer)
           (begin-corpse-burst necromancer))
          ((and (ready-p necromancer :raise)
                (setf corpses (corpses-to-raise necromancer (raise-count necromancer))))
           (setf (raise-target necromancer) (first corpses)
                 (raise-extras necromancer) (rest corpses))
           (start-ability necromancer :raise))
          ((and (ready-p necromancer :nova) (< distance *nova-range*) (not (target-swimming-p target))
                (clear-path-p (location necromancer) feet (cast-height necromancer)))
           (start-ability necromancer :nova))
          ((and (< distance (attack-range necromancer))
                (clear-path-p (location necromancer) feet (cast-height necromancer)))
           (start-ability necromancer :skull))
          (T (chase necromancer)))))

(defmethod face-attack-target ((necromancer necromancer) dt)
  (let ((corpse (raise-target necromancer)))
    (if (and corpse (eq :raise (ability-name (current-ability necromancer))))
        (let ((loc (location necromancer))
              (at (location corpse)))
          (turn-to necromancer (atan (- (vx at) (vx loc)) (- (vz loc) (vz at))) dt))
        (face-target necromancer dt))))

(defun raise-corpse (necromancer)
  "Tear each corpse NECROMANCER channelled into apart, and stand a skeleton up out of it."
  (let ((corpses (cons (raise-target necromancer) (raise-extras necromancer))))
    (setf (raise-target necromancer) NIL
          (raise-extras necromancer) ())
    (dolist (corpse corpses)
      ;; Another necromancer, or a revival, may have got there first.
      (when (and corpse (raisable-p corpse) (container necromancer))
        (play-sound :raise-release (location corpse))
        (tear-apart corpse :from (location necromancer))
        (spawn-raised-skeleton corpse (container necromancer) necromancer)))))

(defun cast-grave-circle (necromancer)
  "Draw NECROMANCER's grave circle on the floor under what it hunts as it stands now."
  (let* ((feet (body-feet (hunt-target necromancer)))
         (floor (or (and *nav-grid* (nav-floor-at (vx feet) (vy feet) (vz feet))) (vy feet))))
    (play-sound :grave-cast (location necromancer))
    (cast-spell (find-spell (ability-spell (current-ability necromancer)))
                (vec (vx feet) floor (vz feet)) (vec 0 0 -1) (container necromancer)
                :caster necromancer)))

(defmethod release-attack ((necromancer necromancer))
  (let ((ability (current-ability necromancer)))
    (ecase (ability-name ability)
      (:skull (release-attack-spell necromancer))
      (:raise (raise-corpse necromancer))
      (:nova (cast-grave-circle necromancer))
      (:exhume (exhume necromancer))
      (:grave-walk (grave-walk necromancer))
      (:corpse-burst (burst-corpses-now necromancer)))
    (when (< 0 (ability-cooldown ability))
      (setf (getf (cooldowns necromancer) (ability-name ability)) (* (ability-cooldown ability) (depth-scale :cooldown))))))

(defun channelling-p (necromancer)
  "True while NECROMANCER is in the middle of raising a corpse."
  (and (eq (brain necromancer) :attacking)
       (not (dead necromancer))
       (raise-target necromancer)
       (eq :raise (ability-name (current-ability necromancer)))))

(defun update-raise-glow (necromancer)
  "Light and stir each corpse being raised, brighter as the channel goes on; put the lights
out when the channel ends or breaks."
  (cond ((channelling-p necromancer)
         (let ((k (min 1.0 (/ (attack-time necromancer) (attack-hit-time necromancer))))
               (lamps (raise-lamps necromancer))
               (first-at (location (raise-target necromancer))))
           ;; A lamp a corpse, made once as the channel starts (or again after a reset took them).
           (unless (and lamps (every (lambda (lamp) (find lamp *lamps*)) lamps))
             (dolist (lamp lamps) (remove-lamp lamp))
             (setf lamps (loop for corpse in (cons (raise-target necromancer) (raise-extras necromancer))
                               for at = (location corpse)
                               collect (add-lamp (vec (vx at) (+ (vy at) 0.5) (vz at)) *raise-light-color*
                                                 *raise-light-radius* :flicker 0.3))
                   (raise-lamps necromancer) lamps))
           (flet ((stir (corpse lamp)
                    (let ((color (color lamp)))
                      (setf (vx color) (* k (vx *raise-light-color*))
                            (vy color) (* k (vy *raise-light-color*))
                            (vz color) (* k (vz *raise-light-color*))))
                    (setf (stirring corpse) 0.1)))
             (stir (raise-target necromancer) (first lamps))
             (loop for corpse in (raise-extras necromancer)
                   for lamp in (rest lamps)
                   do (stir corpse lamp)))
           (if (raise-sound necromancer)
               (move-loop (raise-sound necromancer) first-at)
               (setf (raise-sound necromancer) (start-loop :raise-channel first-at)))))
        (T
         ;; A hit broke the channel: the corpses stay as they were, to be tried again.
         (when (and (raise-target necromancer) (not (eq (brain necromancer) :attacking)))
           (setf (raise-target necromancer) NIL
                 (raise-extras necromancer) ()))
         (setf (raise-sound necromancer) (stop-loop (raise-sound necromancer)))
         (when (raise-lamps necromancer)
           (dolist (lamp (raise-lamps necromancer)) (remove-lamp lamp))
           (setf (raise-lamps necromancer) ())))))

(define-handler (necromancer tick :after) (dt)
  (unless (frozen-p)
    (run-cooldowns necromancer dt)
    (count-grave-crowding necromancer dt)
    (update-raise-glow necromancer)))
