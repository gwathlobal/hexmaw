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

(define-shader-entity necromancer (ability-user creature)
  ((raise-target :initform NIL :accessor raise-target :documentation "The corpse it is raising.")
   (raise-lamp :initform NIL :accessor raise-lamp)
   (raise-sound :initform NIL :accessor raise-sound :documentation "The channel's loop while it runs.")))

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
                     :frame-times '(0.3 0.25 0.25 0.35) :hit-frame 2 :pause 1.0 :cooldown 14.0 :first 0.0))
  ;; Its casts sound from the abilities (RELEASE-ATTACK), not a wind-up.
  :sounds (:alert :necro-alert :pain :necro-pain :death :necro-death :step :step-light)
  :gold 14
  :elite elite-necromancer
  ;; Its announced moves, as a boss (omens.lisp): their labels and omens.
  :tells ((:raise "Raise dead" :strike) (:nova "Grave circle" :move :area 2.5))
  :boss (necromancer-boss :title "Archnecromancer" :scale 1.5 :traits (:caster) :strip necromancer-cast
                          :kit (:roar (necromancer-roar :front) :second (:skull-barrage :blink) :phase-two :grave-rise :room :gutter :turn 2.0 :rear 1.25)
                          :names (("Mor" "Vel" "Ossu" "Thren" "Kaz" "Ulm") ("dath" "gorn" "ary" "odin" "mire" "esk"))))

(defmethod spares-p ((n necromancer) target) (undead target))

;;; The Archnecromancer (boss.lisp). Its signature is its raise: corpses lie in its arena for it
;;; (DRESS-ARENA), and while any it raised stands its front is warded, threads of green light running
;;; from each to it. Its phase two is the grave rise: it sinks into the floor through the wind-up, a
;;; ring marked under the player (Move), and rises there, bone spikes bursting up round it.

(defparameter *arena-corpses* 4 "Corpses laid in an Archnecromancer's arena for it to raise.")
(defparameter *thread-interval* 0.06 "Seconds between the motes of light its standing dead send it.")
(defparameter *grave-rise-radius* 2.5)
(defparameter *grave-rise-up* 0.5 "Seconds it takes to rise out of the floor.")

(defmethod dress-arena ((boss necromancer-boss) container)
  ;; Skeletons long dead, fanned out in front of it: its to raise. Built with the level, so not
  ;; summoned (a save finds them in the rebuild); its as their summoner, so the test level doesn't
  ;; revive them (STAYS-DEAD-P).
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
                (let ((corpse (make-instance 'skeleton-warrior :location at :facing (+ yaw (* i 1.7))
                                                               :summoner boss)))
                  (setf (dead corpse) 100.0 (health corpse) 0)
                  (spawn-creature corpse container))))))))))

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
  ;; Its rise, after the grave rise's release.
  (when (<= 0 (power-run boss))
    (when (< *grave-rise-up* (incf (power-run boss) dt))
      (setf (power-run boss) -1.0))))

(define-boss-power :grave-rise
  :label "Grave rise" :cooldown 14.0 :frame-times '(0.4 1.1 0.2 0.5) :pause 1.0 :omen :move :area 0.5
  :deny '(:flyer :rooted)
  :usable (lambda (boss) (and (boss-sees-target-p boss 14.0) (not (target-swimming-p (hunt-target boss)))))
  :start (lambda (boss)
           (v<- (power-point boss) (floor-under (body-feet (hunt-target boss))))
           (start-power-attack boss :grave-rise)
           T)
  :release (lambda (boss) (grave-rise boss)))

(defmethod power-mark ((boss necromancer-boss) (name (eql :grave-rise)))
  (list :point *grave-rise-radius*))

(defun grave-rise (boss)
  "The grave rise's release: BOSS comes up at its POWER-POINT, bone spikes bursting round it."
  (let ((to (power-point boss))
        (loc (location boss)))
    (play-sound :skeleton-rise loc)
    (v<- loc to)
    (let ((kb (momentum boss))) (setf (vx kb) 0.0 (vy kb) 0.0 (vz kb) 0.0))
    (setf (path boss) ()
          (power-run boss) 0.0)
    (face-target boss)
    (cast-spell (find-spell 'grave-rise) (vcopy to) (vec 0 0 -1) (container boss) :caster boss)))

(defmethod draw-sink ((boss necromancer-boss))
  (let ((h (sprite-height boss)))
    (cond ((and (eq (move boss) :grave-rise) (winding-p boss))
           ;; Through the wind-up, deeper and deeper: under by the release.
           (* h (expt (move-progress boss :grave-rise) 2)))
          ((<= 0 (power-run boss))
           (* h (max 0.0 (- 1.0 (/ (power-run boss) *grave-rise-up*)))))
          (T (call-next-method)))))

(defun raisable-p (corpse)
  "True if CORPSE can be raised: dead and done falling, whole, and of flesh or bone."
  (and (dead corpse)
       (not (whirl corpse))
       (not (flung corpse))
       (not (gibbed corpse))
       (gibs corpse)
       (< (death-duration corpse) (dead corpse))))

(defun corpse-to-raise (necromancer)
  "The nearest corpse NECROMANCER can raise: within *RAISE-RANGE* and in sight."
  (let ((loc (location necromancer))
        (best NIL)
        (best-distance *raise-range*))
    (loop for c across *creatures*
          for at = (location c)
          for d = (sqrt (+ (expt (- (vx at) (vx loc)) 2) (expt (- (vz at) (vz loc)) 2)))
          when (and (< d best-distance) (raisable-p c)
                    (< (abs (- (vy at) (vy loc))) 1.0)
                    (clear-path-p loc at 1.0))
            do (setf best c best-distance d))
    best))

(defmethod hunt-from-range ((necromancer necromancer))
  "Back off from a target too close; raise a corpse if one is in reach; draw the grave
circle under a target in range and sight, standing (not swimming: it is drawn on a floor);
else throw skulls, or close in."
  (let* ((distance (target-distance necromancer))
         (target (hunt-target necromancer))
         (feet (body-feet target))
         (corpse NIL))
    (cond ((and (< distance (keep-away necromancer)) (retreat necromancer)))
          ((and (ready-p necromancer :raise) (setf corpse (corpse-to-raise necromancer)))
           (setf (raise-target necromancer) corpse)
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
  "Tear the corpse NECROMANCER channelled into apart, and stand a skeleton up out of it."
  (let ((corpse (raise-target necromancer)))
    (setf (raise-target necromancer) NIL)
    ;; Another necromancer, or a revival, may have got there first.
    (when (and corpse (raisable-p corpse) (container necromancer))
      (play-sound :raise-release (location corpse))
      (tear-apart corpse :from (location necromancer))
      (spawn-raised-skeleton corpse (container necromancer) necromancer))))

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
      (:nova (cast-grave-circle necromancer)))
    (when (< 0 (ability-cooldown ability))
      (setf (getf (cooldowns necromancer) (ability-name ability)) (* (ability-cooldown ability) (depth-scale :cooldown))))))

(defun channelling-p (necromancer)
  "True while NECROMANCER is in the middle of raising a corpse."
  (and (eq (brain necromancer) :attacking)
       (not (dead necromancer))
       (raise-target necromancer)
       (eq :raise (ability-name (current-ability necromancer)))))

(defun update-raise-glow (necromancer)
  "Light and stir the corpse being raised, brighter as the channel goes on; put the light
out when the channel ends or breaks."
  (let ((lamp (raise-lamp necromancer))
        (corpse (raise-target necromancer)))
    (cond ((channelling-p necromancer)
           (let* ((at (location corpse))
                  (k (min 1.0 (/ (attack-time necromancer) (attack-hit-time necromancer)))))
             (unless (and lamp (find lamp *lamps*))
               (setf lamp (add-lamp (vec (vx at) (+ (vy at) 0.5) (vz at)) *raise-light-color*
                                    *raise-light-radius* :flicker 0.3)
                     (raise-lamp necromancer) lamp))
             (let ((color (color lamp)))
               (setf (vx color) (* k (vx *raise-light-color*))
                     (vy color) (* k (vy *raise-light-color*))
                     (vz color) (* k (vz *raise-light-color*))))
             (setf (stirring corpse) 0.1)
             (if (raise-sound necromancer)
                 (move-loop (raise-sound necromancer) at)
                 (setf (raise-sound necromancer) (start-loop :raise-channel at)))))
          (T
           ;; A hit broke the channel: the corpse stays as it was, to be tried again.
           (when (and corpse (not (eq (brain necromancer) :attacking)))
             (setf (raise-target necromancer) NIL))
           (setf (raise-sound necromancer) (stop-loop (raise-sound necromancer)))
           (when lamp
             (remove-lamp lamp)
             (setf (raise-lamp necromancer) NIL))))))

(define-handler (necromancer tick :after) (dt)
  (unless (frozen-p)
    (run-cooldowns necromancer dt)
    (update-raise-glow necromancer)))
