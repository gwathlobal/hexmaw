(in-package #:hexmaw)

;;; The acolyte: a robed caster that keeps its distance and throws cinders (spells.lisp). It
;;; has no walk: it glides in the standing pose, the robe hiding its feet.
;;;
;;; From the second level of a run on (LEVEL-ABILITY-P, run.lisp), and on the debug level, it
;;; also calls down a firestorm. A sun wheel of fire draws itself on the floor under the player
;;; while the acolyte holds its fireball up; then the storm comes down on it, and burns as long
;;; as the acolyte holds its hand out, drifting after the player. Absorb (magic.lisp) takes only
;;; projectiles, so a player who stood swallowing its cinders for mana has to walk out, and
;;; walking with Absorb held is slower than the storm. A flinch or its death puts the storm out.

(defparameter *acolyte-height* 1.8 "Acolyte height in metres, cowl tip to hem.")

(defparameter *firestorm-telegraph* 1.6
  "Seconds from the start of its cast to the storm coming down: the sign drawing itself in, the
time to step out of it.")
(defparameter *firestorm-time* 8.0 "Seconds the storm burns while the acolyte holds it.")
(defparameter *firestorm-fade* 1.0 "Seconds the storm takes to die down once it is no longer held.")
(defparameter *firestorm-cooldown* 16.0 "Seconds from one storm coming down to the next cast.")
(defparameter *firestorm-retry* 4.0 "Seconds before it tries again after a broken cast.")
(defparameter *firestorm-first* 4.0 "Seconds of cooldown an acolyte starts with, so a fight opens with cinders.")
(defparameter *firestorm-range* 10.0 "Metres from the acolyte its target may be for a storm.")
(defparameter *firestorm-swallow-trigger* 2
  "Cinders of its that the player's Absorb swallows (NOTE-ABSORBED) after which its next storm comes at once.")
(defparameter *firestorm-chance* 30
  "Percent chance it calls a storm that is ready when nothing provokes one, each time it would
throw a cinder.")
(defparameter *firestorm-pulse* 0.5 "Seconds between the storm's burns.")
(defparameter *firestorm-afterburn* '(2 2.0)
  "Damage a second, and seconds, of the burn each of the storm's burns leaves on what it strikes.")
(defparameter *firestorm-drift* 2.5
  "M/s the storm drifts after its target: less than a walk, more than a walk holding Absorb.")
(defparameter *firestorm-drift-turns* '(0.5 1.0 1.5 2.0)
  "Radians off the way to its target the storm tries, on its side, when that way is shut: so it slides
round a pillar rather than sticking on it.")
(defparameter *firestorm-avoid-lava* NIL
  "True keeps the storm out of lava, as out of deep water. Off for now (the author's call), to see it
drift through lava again.")
(defparameter *firestorm-drift-climb* 1.5
  "M/s its centre eases up or down to a new floor: snapped there, a step looked like a jump.")
(defparameter *firestorm-pain-bonus* 20 "Percent added to the acolyte's pain chance while it holds a storm.")
(defparameter *firestorm-light-color* (vec 1.8 0.7 0.25) "Its lamp's colour at full strength.")
(defparameter *firestorm-light-radius* 7.0)
(defparameter *firestorm-flash* 1.5 "How much brighter the lamp flashes as the storm comes down.")
(defparameter *firestorm-flash-time* 0.4)
(defparameter *firestorm-aurora-colors*
  (mapcar #'nova-hex '("fb6403" "fcb918" "fe901f" "ac0f07" "fceab6"))
  "The colours of the aurora round its rim, as *GRAVE-AURORA-COLORS*: the fire nova's.")
(defparameter *firestorm-aurora-spin* 0.15 "Turns a second its aurora's streaks run round. Read when a storm is lit.")
(defparameter *firestorm-aurora-twist* 0.1 "Whole turns they lean, foot to top. Read when a storm is lit.")
(defparameter *firestorm-cinders* 5.0 "Cinders a second falling on the storm.")
(defparameter *firestorm-cinder-height* 4.0 "Metres over the floor they fall from, or from under the ceiling.")
(defparameter *firestorm-cinder-speed* 9.0 "M/s they fall at.")
(defparameter *firestorm-cinder-sparks* 6 "Sparks each throws as it strikes the floor.")
(defparameter *firestorm-embers* 8.0 "Embers a second rising round its rim.")
(defparameter *firestorm-rim-height* 1.5
  "Metres its rim's aurora sinks to once it burns, so the column shows over it.")
(defparameter *firestorm-flames* 14.0 "Flame wisps a second flaring up round the column's foot.")
(defparameter *firestorm-flame-reach* 1.3 "Metres out past the column's foot the flame wisps stand, at most.")
(defparameter *firestorm-flame-life* '(0.5 1.0) "Least and most seconds a flame wisp lasts.")
(defparameter *firestorm-whirl* 5.3
  "Radians a second the flames and the falling cinders go round its centre, the way the column turns:
about 0.6 of its spin (at 1.4 they lagged far behind it).")
(defparameter *firestorm-whirl-sparks* 36.0 "Embers and sparks a second whirling round inside it.")
(defparameter *firestorm-whirl-speed* '(1.5 3.0) "Least and most m/s they leave at, round the centre.")

;;; The backdraft, the High Acolyte's answer to a player who keeps close, poking at it: crowded for
;;; *BACKDRAFT-CROWD* seconds, its robe flares (a Move, 0.8 s) and fire bursts out round it.

(defparameter *backdraft-reach* 3.2 "Metres from its middle to its target's within which the target crowds it.")
(defparameter *backdraft-crowd* 1.5
  "Seconds a target must crowd it before it bursts. Out of reach, the count falls as fast.")
(defparameter *backdraft-cooldown* 8.0 "Seconds from one backdraft to the next.")
(defparameter *backdraft-first* 3.0 "Seconds of cooldown it starts with.")
;; Its fire beam: the damage it takes kindles it (spells count double, so a blade fills it slower),
;; and full it winds up and holds a beam of fire, which Absorb can't take: cover can.
(defparameter *pyre-full* 32.0
  "Kindling at which it casts its fire beam: about four starter Fire Bolts at its fire resistance.")
(defparameter *pyre-magic-scale* 2.0 "How much a point of a spell's damage kindles it.")
(defparameter *pyre-blow-scale* 0.5 "How much a point of any other damage (a blow) kindles it.")
(defparameter *pyre-cooldown* 8.0 "Seconds from one beam's release before its kindling counts again.")
(defparameter *pyre-hold* 3.0 "Seconds it holds the beam at most.")
(defparameter *pyre-turn* 0.9 "Radians a second it turns while it holds the beam: running round it outpaces it.")
(defparameter *pyre-lost-time* 0.75 "Seconds of its beam striking nothing hostile before it lets go.")
(defparameter *pyre-block-stamina* 12 "Stamina a raised shield pays for each strike of the beam.")
(defparameter *pyre-width* 0.2 "Metres from the beam's middle to its edge (the player's is 0.07).")
(defparameter *pyre-aim-time* 0.1 "Seconds between the beam's light following its aim, between strikes.")
;; Its phase two's ring of fire: a wall round the player, crossing it burns.
(defparameter *fire-ring-radius* 5.0 "Metres from its middle to the wall: about a third of its lair's floor inside.")
(defparameter *fire-ring-time* 7.0 "Seconds the wall stands.")
(defparameter *fire-ring-band* 0.45 "Metres either side of the ring a body's edge burns within.")
(defparameter *fire-ring-pulse* 0.25 "Seconds between its burns.")
(defparameter *fire-ring-damage* '(3 4) "Damage a burn, to what stands in the wall.")
(defparameter *fire-ring-height* 2.6 "Metres its curtain of fire rises.")
(defparameter *fire-ring-flames* 65.0 "Tongues of flame a second standing up along the wall.")
(defparameter *fire-ring-flame-size* '(1.3 2.0) "Least and most metres a tongue of flame stands.")
(defparameter *fire-ring-flame-life* '(0.6 1.0) "Least and most seconds a tongue of flame stands.")
(defparameter *fire-ring-light* (vec 2.2 0.9 0.3) "The ring's lamp, over its middle.")
;; Its ash step, for a player who keeps off and pelts it: it crumbles into ash and comes up beside
;; them, its backdraft ready, so the far band is no safer than the near one.
(defparameter *ash-step-reach* 4.5
  "Metres off its target must stand for the ash step's count; within *BACKDRAFT-REACH* it starts again.")
(defparameter *ash-step-wait* 5.0 "Seconds its target must keep off before it steps.")
(defparameter *ash-step-burst* 0.6
  "Seconds from coming up to its backdraft bursting, the ring still standing: the same move, no window.")
(defparameter *ash-step-cooldown* 12.0)
(defparameter *ash-step-first* 8.0 "Seconds of cooldown it starts with.")
(defparameter *ash-step-gaps* '(1.2 2.2) "Metres between its body and its target's where it comes up, tried in turn.")

(define-spell backdraft (:delivery :nova :nova-radius 3.5 :title "Backdraft")
  (:damage :magnitude '(10 15) :element :fire)
  (:knockback :magnitude '(8 8)))

;; The sign: a sun wheel for a 2.5 m radius (tools/draw_fire_sign.py), its cell 348 px at 64 px
;; a metre, tongues of flame round it.
(define-fx-animation firestorm-sign "sprites/firestorm/sign" :loop T :size (/ 348 64.0))
;; The flames flaring up inside it: the burn aura's wisps (magic.lisp), at the monsters' 64 px a
;; metre, so 1.36 m tall.
(define-fx-animation storm-flame "sprites/status/burn" :fps 12 :loop T :size (/ 87 64.0))

;; What the storm burns with: its magnitude a burn, its area the sign's radius. The acolyte lays
;; the storm itself (BEGIN-FIRESTORM); the spell is its data, its sounds and its preloading.
(define-spell firestorm (:delivery :circle :windup *firestorm-telegraph* :title "Firestorm"
                         :circle-animation 'firestorm-sign
                         :light-color *firestorm-light-color* :light-radius *firestorm-light-radius*)
  (:damage :magnitude '(3 4) :area 2.5 :element :fire))

(define-shader-entity acolyte (ability-user creature)
  ((swallowed :initform 0 :accessor swallowed
              :documentation "Its cinders the player's Absorb has swallowed since its last storm.")
   (storm :initform NIL :accessor acolyte-storm :documentation "Its firestorm while one is up.")
   (crowded :initform 0.0 :accessor crowded
            :documentation "Seconds its target has crowded it (the High Acolyte's backdraft).")
   (distant :initform 0.0 :accessor distant
            :documentation "Seconds its target has kept off past *ASH-STEP-REACH* (the High Acolyte's ash step).")
   (ash-burst :initform -1.0 :accessor ash-burst
              :documentation "Seconds to its ash step's backdraft bursting, or negative for none coming.")
   (pyre :initform 0.0 :accessor pyre :documentation "Its kindling toward its fire beam (*PYRE-FULL*).")
   (pyre-pulse :initform 0.0 :accessor pyre-pulse :documentation "Seconds to its held beam's next strike.")
   (pyre-lost :initform 0.0 :accessor pyre-lost :documentation "Seconds its beam has struck nothing hostile.")
   (pyre-aim :initform 0.0 :accessor pyre-aim)
   (pyre-ribbon :initform NIL :accessor pyre-ribbon :documentation "Its beam's light while held.")
   (pyre-sound :initform NIL :accessor pyre-sound)
   (pyre-origin :initform (vec 0 0 0) :reader pyre-origin)
   (pyre-direction :initform (vec 0 0 -1) :reader pyre-direction)
   (ring-left :initform 0.0 :accessor ring-left :documentation "Seconds its ring of fire stands, or 0.")
   (ring-centre :initform (vec 0 0 0) :accessor ring-centre)
   (ring-timer :initform 0.0 :accessor ring-timer :documentation "Seconds to the ring's next burn.")
   (ring-flame-timer :initform 0.0 :accessor ring-flame-timer)
   (ring-lamp :initform NIL :accessor ring-lamp :documentation "The ring's lamp, made from its state.")
   (ring-sound :initform NIL :accessor ring-sound :documentation "The ring's roar, held from its state.")))

(define-monster acolyte
  ;; Sliced at 115 px tall, so its art pixels are the imp's size (96 px for 1.5 m).
  :sprites ("acolyte" :height *acolyte-height* :px 115
            :strips (;; The cast: wind-up (a flame kindles in the hand), raised hand (a fireball held
                     ;; beside the cowl), release, recover; four frames per view. Its cells are 125 px
                     ;; tall to fit the fire, with the standing acolyte 115 px like the turnaround.
                     ;; The frames run on ATTACK-FRAME-TIMES, so :FPS is unused. The firestorm holds
                     ;; the raised hand through the sign's draw-in and the release through the storm.
                     ;; In the slot for a boss's powers (POWER-ANIMATION, boss.lisp); the abilities
                     ;; answer otherwise.
                     (attack-animation "cast" :cell 125)
                     ;; The flinch: jolt, then stagger, two frames per view over *STAGGER-TIME*. Its
                     ;; cells are 116 px tall, at the turnaround's scale.
                     ;; Its boss's roar as it turns at half health (turn.lisp): front view only.
                     (NIL "roar" :cell 118)
                     (hurt-animation "hurt" :cell 116)
                     ;; The fire inside burns it away, leaving the empty robe as the corpse. Its cells
                     ;; are 133 px tall to fit the flames, the jolted acolyte in frame 1 115 px.
                     (death-animation "death" :fps 10 :cell 133)))
  :stats (max-health 24
          pain-chance 25
          attack-range 12.0
          keep-away 4.0
          cast-offset 0.25
          walk-speed 1.2
          chase-speed 1.8
          wander-radius 2.0
          ;; Up with the fire bursting out (frame 2), fading as the robe burns down (frames 5 to 8).
          death-glow (vec 1.4 0.55 0.2)
          ;; It burns from inside rather than bleeding out.
          death-blood 0)
  :abilities ((:cinder :spell 'cinder :animation 'acolyte-cast
                       ;; The fireball is held up longest, as the warning; it leaves on the release frame.
                       :frame-times '(0.3 0.25 0.3 0.3) :hit-frame 2 :pause 1.2)
              ;; The raised hand held while the sign draws in, the release held while the storm burns.
              (:firestorm :animation 'acolyte-cast
                          :frame-times (list 0.35 (- *firestorm-telegraph* 0.35) *firestorm-time* 0.4)
                          :hit-frame 2 :pause 1.2 :cooldown *firestorm-cooldown* :first *firestorm-first*)
              ;; The High Acolyte's only: the fireball raised as its robe flares, then the burst.
              (:backdraft :animation 'acolyte-cast :sound :acolyte-cast
                          :frame-times '(0.3 0.5 0.25 0.35) :hit-frame 2 :pause 0.8
                          :cooldown *backdraft-cooldown* :first *backdraft-first*)
              ;; The High Acolyte's only: kindled by the damage it takes, a held beam of fire.
              (:pyre-beam :animation 'acolyte-cast :sound :acolyte-cast
                          :frame-times (list 0.3 1.0 *pyre-hold* 0.4) :hit-frame 2 :pause 0.8
                          :cooldown *pyre-cooldown* :first 0.0)
              ;; The High Acolyte's only: it crumbles into ash and comes up by a player who keeps off.
              (:ash-step :animation 'acolyte-cast :sound :acolyte-cast
                         :frame-times '(0.3 0.6 0.8 0.3) :hit-frame 2 :pause 0.4
                         :cooldown *ash-step-cooldown* :first *ash-step-first*))
  :sounds (:alert :acolyte-alert :pain :acolyte-pain :death :acolyte-death :windup :acolyte-cast)
  :resists (:fire 0.5)
  :gold 7
  :elite elite-acolyte
  ;; Its announced moves, as a boss (omens.lisp): their labels and omens.
  :tells ((:firestorm "Firestorm" :move :area 0 :field T) (:backdraft "Backdraft" :move) (:ash-step "Ash step" :move) (:pyre-beam "Fire beam" :move))
  :boss (acolyte-boss :title "High Acolyte" :scale 1.7 :traits (:caster)
                      :kit (:arena "arena-pyre" :roar (acolyte-roar :front) :second (:fire-volley :blink) :phase-two :ring-of-fire :room :channels :turn 2.6 :rear 1.25)
                      :names (("Ash" "Ember" "Cind" "Pyr" "Sol" "Kal") ("eth" "is" "ora" "ane" "ix" "ume"))))

(defmethod note-absorbed ((acolyte acolyte) projectile)
  (incf (swallowed acolyte)))

(defun ability-p (creature name)
  (and (current-ability creature) (eq name (ability-name (current-ability creature)))))

(defun casting-firestorm-p (acolyte)
  "True while ACOLYTE's firestorm has yet to come down: the sign's draw-in."
  (and acolyte (not (dead acolyte)) (ability-p acolyte :firestorm) (winding-up-p acolyte)))

(defun storming-p (acolyte)
  "True while ACOLYTE holds its firestorm: past the release, within the frame held for it."
  (and acolyte (not (dead acolyte))
       (eq (brain acolyte) :attacking)
       (ability-p acolyte :firestorm)
       (not (attack-pending acolyte))
       (let ((time (attack-time acolyte))
             (hit (attack-hit-time acolyte)))
         (and time (<= hit time) (< time (+ hit (third (attack-frame-times acolyte))))))))

;; Holding the storm, it is easier to break; not the High Acolyte, whose storm is a Move (omens.lisp)
;; and burns on alone once lit.
(defmethod pain-chance :around ((acolyte acolyte))
  (if (and (storming-p acolyte) (not (typep acolyte 'boss)))
      (+ (call-next-method) *firestorm-pain-bonus*)
      (call-next-method)))

;; The High Acolyte holds its hand out only a moment as its storm comes down, then fights on: its
;; storm burns its whole time alone (STORM-HELD-P), so its cinders and volleys come at a player
;; walking out of it, and Absorb's slow walk can't do both.
(defparameter *boss-storm-frame-times* (list 0.35 (- *firestorm-telegraph* 0.35) 0.5 0.4)
  "The High Acolyte's firestorm frames: the release held 0.5 s, not the storm's whole time.")

(defmethod attack-frame-times ((boss acolyte-boss))
  (if (and (null (boss-power boss)) (ability-p boss :firestorm))
      *boss-storm-frame-times*
      (call-next-method)))

(defun storm-held-p (storm caster)
  "True while STORM burns on: while its acolyte holds it, or, a boss's, for its whole time while
the boss lives."
  (if (typep caster 'boss)
      (and (not (dead caster)) (< (burning storm) *firestorm-time*))
      (storming-p caster)))

(defun absorbing-at-p (acolyte target)
  "True if TARGET is the player holding Absorb with ACOLYTE in front of them, where it swallows."
  (and (eq target *player*)
       (channel target) (absorb-spell-p (channel target))
       (facing-point-p target (location acolyte) *block-arc*)))

(defun firestorm-ready-p (acolyte target)
  "True if ACOLYTE may call a firestorm on TARGET now: the level allows it, it is off cooldown,
none of its own is up, and TARGET stands on a floor, neither swimming nor whirled."
  (and (level-ability-p :firestorm)
       (ready-p acolyte :firestorm)
       (null (acolyte-storm acolyte))
       (not (target-swimming-p target))
       (not (whirl target))
       *nav-grid*
       (let ((feet (body-feet target)))
         (nav-floor-at (vx feet) (vy feet) (vz feet)))))

(defun wants-firestorm-p (acolyte target)
  "True if ACOLYTE calls its firestorm rather than a cinder: TARGET swallows its cinders, or a roll."
  ;; The High Acolyte answers cinders swallowed, not Absorb held up (a boss answers no press).
  (or (and (not (typep acolyte 'boss)) (absorbing-at-p acolyte target))
      (<= *firestorm-swallow-trigger* (swallowed acolyte))
      (< (random 100 *roll-random*) *firestorm-chance*)))

(defmethod hunt-from-range ((acolyte acolyte))
  "Back off from a target too close; with one in range and sight, call a firestorm on it if it
may and wants to, else throw a cinder; or close in."
  (let* ((distance (target-distance acolyte))
         (target (hunt-target acolyte))
         (seen (and (< distance (attack-range acolyte))
                    (clear-path-p (location acolyte) (body-feet target) (cast-height acolyte)))))
    (cond ((backdraft-ready-p acolyte)
           (setf (crowded acolyte) 0.0)
           (start-ability acolyte :backdraft))
          ((and seen (pyre-ready-p acolyte))
           (setf (pyre acolyte) 0.0)
           (start-ability acolyte :pyre-beam))
          ((and (ash-step-ready-p acolyte) (begin-ash-step acolyte)))
          ((and (backs-off-p acolyte distance) (retreat acolyte)))
          ((and seen (< distance *firestorm-range*)
                (firestorm-ready-p acolyte target) (wants-firestorm-p acolyte target))
           (begin-firestorm acolyte))
          (seen (start-ability acolyte :cinder))
          (T (chase acolyte)))))

(defun begin-firestorm (acolyte)
  "Start casting the firestorm at the floor under what ACOLYTE hunts, marked there by its sign."
  (let* ((target (hunt-target acolyte))
         (point (floor-under (body-feet target)))
         (storm (make-instance 'firestorm :spell (find-spell 'firestorm) :caster acolyte :target target
                                          :centre point :location (vcopy point)
                                          :animation (find-fx-animation 'firestorm-sign))))
    (setf (getf (cooldowns acolyte) :firestorm) *firestorm-retry*)
    (start-ability acolyte :firestorm)
    (setf (acolyte-storm acolyte) storm)
    (enter storm (container acolyte))))

(defmethod release-attack ((acolyte acolyte))
  (let ((ability (current-ability acolyte)))
    (ecase (ability-name ability)
      (:cinder (release-attack-spell acolyte))
      (:pyre-beam
       (setf (pyre-pulse acolyte) 0.0
             (pyre-lost acolyte) 0.0
             (getf (cooldowns acolyte) :pyre-beam) (* (ability-cooldown ability) (depth-scale :cooldown)))
       (play-sound :beam-cast (location acolyte)))
      (:ash-step
       (ash-step acolyte)
       (setf (getf (cooldowns acolyte) :ash-step) (* (ability-cooldown ability) (depth-scale :cooldown))))
      (:backdraft
       (burst-backdraft acolyte)
       (setf (getf (cooldowns acolyte) :backdraft) (* (ability-cooldown ability) (depth-scale :cooldown))))
      (:firestorm
       (let ((storm (acolyte-storm acolyte)))
         (when (and storm (container storm))
           (ignite-firestorm storm)))
       (setf (swallowed acolyte) 0
             (getf (cooldowns acolyte) :firestorm) (* (ability-cooldown ability) (depth-scale :cooldown)))))))

;; A burning storm is a standing field: a boss holds one at a time (omens.lisp).
(defmethod standing-field-p ((acolyte acolyte))
  (let ((storm (acolyte-storm acolyte)))
    (or (and storm (container storm) (burning storm) (not (fading storm)) T)
        (< 0.0 (ring-left acolyte))
        (call-next-method))))

(defun backdraft-ready-p (acolyte)
  "True if ACOLYTE, the High Acolyte, bursts its backdraft now: crowded from behind long enough."
  (and (typep acolyte 'boss)
       (<= *backdraft-crowd* (crowded acolyte))
       (ready-p acolyte :backdraft)))

(defun burst-backdraft (acolyte)
  (let* ((loc (location acolyte))
         (chest (vec (vx loc) (+ (vy loc) (* 0.5 (sprite-height acolyte))) (vz loc))))
    (play-sound :backdraft chest)
    (cast-spell (find-spell 'backdraft) chest (vec 0 0 -1) (container acolyte) :caster acolyte)))

(defun ash-step-ready-p (acolyte)
  "True if ACOLYTE, the High Acolyte, steps to its target now: kept off long enough."
  (and (typep acolyte 'boss)
       (<= *ash-step-wait* (distant acolyte))
       (ready-p acolyte :ash-step)))

(defun ash-step-spot (acolyte)
  "Where ACOLYTE's ash step brings it: *ASH-STEP-GAP* from its target's body, on its own side of
them or round it, a cell its body fits on its side of the arena's walls, in sight of the target. Or NIL."
  (let* ((target (hunt-target acolyte))
         (feet (body-feet target))
         (loc (location acolyte))
         (r (body-radius acolyte))
         (base (atan (- (vx loc) (vx feet)) (- (vz feet) (vz loc))))
         (near (+ r (body-radius target))))
    (dolist (gap *ash-step-gaps*)
      (let ((d (+ near gap)))
        (loop for turn in '(0.0 0.7 -0.7 1.4 -1.4 2.2 -2.2 3.14)
              for yaw = (+ base turn)
              for p = (vec (+ (vx feet) (* d (sin yaw))) (vy feet) (- (vz feet) (* d (cos yaw))))
              for to = (free-spot p r (sprite-height acolyte) :ignore acolyte :sight-of feet :from loc)
              when to do (return-from ash-step-spot to))))))

(defun begin-ash-step (acolyte)
  "Start the ash step, marking where it will come up (POWER-MARK). NIL if there is nowhere."
  (let ((to (ash-step-spot acolyte)))
    (when to
      (v<- (power-point acolyte) to)
      (setf (distant acolyte) 0.0)
      (start-ability acolyte :ash-step)
      T)))

;; The ring is the backdraft's reach round where it comes up, standing through the wind-up and on
;; to the burst (POWER-RUN keeps a mark up past the release, omens.lisp).
(defmethod power-mark ((boss acolyte-boss) (name (eql :ash-step)))
  (list :point (spell-nova-radius (find-spell 'backdraft))))

(defun ash-puff (acolyte at)
  (let ((p (vec (vx at) (+ (vy at) (* 0.4 (sprite-height acolyte))) (vz at))))
    (spray-sparks p NIL 40 :kind :ember :ramp :fire :speed '(1.0 4.0))
    (spray-sparks p NIL 30 :kind :grit :ramp :dust :speed '(1.0 3.0))
    (play-sound :ash-step p)))

(defun ash-step (acolyte)
  "The ash step: ACOLYTE bursts into ash and comes up by its target, and *ASH-STEP-BURST* later its
backdraft bursts there (UPDATE-ASH-BURST), the ring standing till then: a player who hasn't left it
takes it."
  (let* ((loc (location acolyte))
         (target (hunt-target acolyte))
         (point (power-point acolyte))
         (to (and target (or (free-spot point (body-radius acolyte) (sprite-height acolyte)
                                         :ignore acolyte :sight-of (body-feet target) :from loc)
                             (ash-step-spot acolyte)))))
    (when to
      (ash-puff acolyte loc)
      (v<- loc to)
      (let ((kb (momentum acolyte))) (setf (vx kb) 0.0 (vz kb) 0.0))
      (setf (path acolyte) ()
            (crowded acolyte) 0.0
            (ash-burst acolyte) *ash-step-burst*
            (power-run acolyte) 0.0)
      (face-target acolyte)
      (ash-puff acolyte loc))))

(defun update-ash-burst (acolyte dt)
  "Count down to the ash step's backdraft and burst it, unless ACOLYTE died or was broken meanwhile."
  (when (<= 0.0 (ash-burst acolyte))
    (when (< (decf (ash-burst acolyte) dt) 0.0)
      (setf (ash-burst acolyte) -1.0
            (power-run acolyte) -1.0)
      (unless (or (dead acolyte) (< 0.0 (reel acolyte)))
        (burst-backdraft acolyte)
        (setf (getf (cooldowns acolyte) :backdraft)
              (* *backdraft-cooldown* (depth-scale :cooldown)))))))

;;; The fire beam (the High Acolyte's): kindled by what it takes, held as the arc votary's is
;;; (votary.lisp), a strike every *BEAM-PULSE* along its facing, slow to turn, gone when it strikes
;;; nothing for a while. A beam is no projectile: Absorb can't take it; a pillar or a shield can.

(define-spell pyre-beam (:delivery :beam :title "Fire Beam" :impact-animation 'bolt-burst
                         :light-color (vec 2.0 0.7 0.2) :light-radius 3.0)
  (:damage :magnitude '(3 4) :element :fire))

(define-shader-entity pyre-ribbon (beam) ()
  (:documentation "The fire beam's light: the player's beam's ribbon, broader."))

(defmethod render :around ((ribbon pyre-ribbon) program)
  (let ((*beam-width* *pyre-width*))
    (call-next-method)))

(defun spell-source-p (source)
  "True if SOURCE, a *DAMAGE-SOURCE*, is magic: a spell, an enchantment or a status."
  (or (typep source 'spell)
      (and (consp source) (eq (first source) :enchant))))

(defun holding-pyre-p (acolyte)
  "True while ACOLYTE holds its fire beam: past the release, within the frame held for it."
  (and (not (dead acolyte))
       (eq (brain acolyte) :attacking)
       (ability-p acolyte :pyre-beam)
       (typep acolyte 'boss) (null (boss-power acolyte))
       (not (attack-pending acolyte))
       (let ((time (attack-time acolyte))
             (hit (attack-hit-time acolyte)))
         (and time (<= hit time) (< time (+ hit (third (attack-frame-times acolyte))))))))

(defun pyre-ready-p (acolyte)
  (and (typep acolyte 'boss)
       (<= *pyre-full* (pyre acolyte))
       (ready-p acolyte :pyre-beam)))

(defmethod harmed :after ((acolyte acolyte) amount by)
  (declare (ignore by))
  (when (and (typep acolyte 'boss) (not (dead acolyte))
             (<= (getf (cooldowns acolyte) :pyre-beam 0.0) 0.0)
             (not (holding-pyre-p acolyte)))
    (setf (pyre acolyte)
          (min *pyre-full* (+ (pyre acolyte)
                              (* amount (if (spell-source-p *damage-source*) *pyre-magic-scale* *pyre-blow-scale*)))))))

(defmethod turn-speed :around ((acolyte acolyte))
  (if (holding-pyre-p acolyte) *pyre-turn* (call-next-method)))

(defun pyre-aim-at (acolyte)
  "Where ACOLYTE's beam leaves from, before its chest, and its way: the way it faces, tipped to its
target's chest. Both are ACOLYTE's own vecs."
  (let* ((loc (location acolyte))
         (yaw (facing acolyte))
         (fx (sin yaw)) (fz (- (cos yaw)))
         (out (+ (body-radius acolyte) 0.15))
         (o (pyre-origin acolyte))
         (d (pyre-direction acolyte))
         (target (hunt-target acolyte))
         (across 1.0) (dy 0.0))
    (setf (vx o) (+ (vx loc) (* out fx))
          (vy o) (+ (vy loc) (* 0.55 (sprite-height acolyte)))
          (vz o) (+ (vz loc) (* out fz)))
    (when target
      (let ((feet (body-feet target)))
        (setf across (max 0.5 (sqrt (+ (expt (- (vx feet) (vx o)) 2) (expt (- (vz feet) (vz o)) 2))))
              dy (- (+ (vy feet) (aim-height target)) (vy o)))))
    (let ((len (sqrt (+ (* across across) (* dy dy)))))
      (setf (vx d) (float (/ (* fx across) len) 0f0)
            (vy d) (float (/ dy len) 0f0)
            (vz d) (float (/ (* fz across) len) 0f0)))
    (values o d)))

(defun pyre-strike (acolyte)
  "One strike of ACOLYTE's beam on what it reaches. Returns where it stopped."
  (multiple-value-bind (origin dir) (pyre-aim-at acolyte)
    (multiple-value-bind (end victim) (beam-end origin dir acolyte)
      (let ((spell (find-spell 'pyre-beam)))
        (cond ((null victim))
              ((and (typep victim 'creature) (shielded-p victim origin))
               (block-hit victim))
              (T
               (let ((source (make-instance 'beam-pulse :spell spell :caster acolyte :origin origin
                                                        :block-cost *pyre-block-stamina*)))
                 (dolist (effect (spell-effects spell))
                   (when (target-effect-p effect)
                     (apply-effect (effect-kind effect) effect victim source))))))
        (setf (pyre-lost acolyte) (if (and victim (hostile-p acolyte victim)) 0.0
                                      (+ (pyre-lost acolyte) *beam-pulse*)))
        (strike-skins :fire end *impact-skin-reach* acolyte)
        (if (typep victim 'player)
            (spray-sparks end NIL 3 :kind :ember :ramp :fire :speed '(0.5 2.0))
            (play-impact spell end (container acolyte) :quiet T))
        end))))

(defun end-pyre (acolyte)
  (setf (attack-time acolyte) (+ (attack-hit-time acolyte) (third (attack-frame-times acolyte)))))

(defun hold-pyre (acolyte dt)
  (let ((target (hunt-target acolyte)))
    (if (or (not (and target (target-live-p target)))
            (<= *pyre-lost-time* (pyre-lost acolyte)))
        (end-pyre acolyte)
        (progn
          (face-target acolyte dt target)
          (multiple-value-bind (origin dir) (pyre-aim-at acolyte)
            (setf (pyre-sound acolyte) (hold-loop (pyre-sound acolyte) :beam-channel origin))
            (let ((ribbon (pyre-ribbon acolyte)))
              (unless (and ribbon (container ribbon))
                (setf ribbon (make-instance 'pyre-ribbon :start (vcopy origin) :end (vcopy origin) :held T
                                                         :color (light-color (find-spell 'pyre-beam)))
                      (pyre-ribbon acolyte) ribbon)
                (enter ribbon (container acolyte)))
              (v<- (beam-start ribbon) origin)
              (cond ((<= (decf (pyre-pulse acolyte) dt) 0.0)
                     (incf (pyre-pulse acolyte) *beam-pulse*)
                     (setf (pyre-aim acolyte) *pyre-aim-time*)
                     (v<- (beam-end-point ribbon) (pyre-strike acolyte)))
                    ((<= (decf (pyre-aim acolyte) dt) 0.0)
                     (setf (pyre-aim acolyte) *pyre-aim-time*)
                     (v<- (beam-end-point ribbon) (beam-end origin dir acolyte))))))))))

(defun let-go-pyre (acolyte)
  "Out of its hold: the beam's light fades and its loop stops."
  (let ((ribbon (pyre-ribbon acolyte)))
    (when ribbon
      (setf (beam-held ribbon) NIL
            (pyre-ribbon acolyte) NIL)))
  (setf (pyre-sound acolyte) (stop-loop (pyre-sound acolyte))))

(defun update-pyre (acolyte dt)
  (if (holding-pyre-p acolyte)
      (hold-pyre acolyte dt)
      (when (or (pyre-ribbon acolyte) (pyre-sound acolyte))
        (let-go-pyre acolyte))))

;;; The ring of fire (the High Acolyte's phase two): through its wind-up a ring round where the
;;; player stands, then a wall of fire there for *FIRE-RING-TIME*: crossing it, or standing in it,
;;; burns. Inside, a pillar it takes in may be the only cover from the beam; out, the ash step waits.
;;; Its state is the boss's (saved); the curtain and flames are made from it.

(define-boss-power :ring-of-fire
  :label "Ring of fire" :cooldown 16.0 :frame-times '(0.3 0.9 0.25 0.4) :pause 0.6 :omen :move :field T
  :usable (lambda (boss) (and (boss-sees-target-p boss 20.0) (not (target-swimming-p (hunt-target boss)))
                              (<= (ring-left boss) 0.0)))
  :start (lambda (boss)
           (v<- (power-point boss) (floor-under (body-feet (hunt-target boss))))
           (start-power-attack boss :ring-of-fire)
           T)
  :release (lambda (boss) (raise-fire-ring boss)))

(defmethod power-mark ((boss acolyte-boss) (name (eql :ring-of-fire)))
  (list :point *fire-ring-radius*))

(defun raise-fire-ring (boss)
  (v<- (ring-centre boss) (power-point boss))
  (setf (ring-left boss) *fire-ring-time*
        (ring-timer boss) 0.0)
  (let ((c (ring-centre boss)))
    (play-sound :firestorm-ignite c)
    (loop repeat 24
          for a = (random (float (* 2 pi) 0f0))
          do (spray-sparks (vec (+ (vx c) (* *fire-ring-radius* (cos a))) (+ (vy c) 0.2)
                                (+ (vz c) (* *fire-ring-radius* (sin a))))
                           NIL 3 :kind :ember :ramp :fire :speed '(1.0 3.0)))))

(defun in-fire-ring-p (boss feet radius)
  (let* ((c (ring-centre boss))
         (d (sqrt (+ (expt (- (vx feet) (vx c)) 2) (expt (- (vz feet) (vz c)) 2)))))
    (and (< (abs (- d *fire-ring-radius*)) (+ *fire-ring-band* radius))
         (< -0.5 (- (vy feet) (vy c)) *fire-ring-height*))))

(defun burn-fire-ring (boss)
  "Burn what stands in BOSS's ring of fire but BOSS."
  (destructuring-bind (rate time) *firestorm-afterburn*
    (let ((*damage-source* "Ring of fire"))
      (loop for c across *creatures*
            when (and (not (dead c)) (not (eq c boss)) (in-fire-ring-p boss (location c) (body-radius c)))
              do (burn c (resisted c :fire (roll *fire-ring-damage*)) :by boss)
                 (unless (dead c)
                   (afflict c :damage rate time :element :fire :caster boss)))
      (let ((player *player*))
        (when (and player (< 0 (health player)) (in-fire-ring-p boss (feet player) *player-radius*))
          (play-sound :player-burn)
          (hurt-player player (roll *fire-ring-damage*) (ring-centre boss) :shove NIL :unblockable T :by boss)
          (when (< 0 (health player))
            (afflict player :damage rate time :element :fire :caster boss)))))))

;; The wall is tongues of the torch's flame, stood up tall along the ring, each a while and gone, as
;; the wildfire flask's burning ground's are.
(define-fx-animation fire-ring-tongue "sprites/firering/tongue" :fps 10 :loop T :size (/ 48 64.0))

(define-shader-entity ring-flame (upright-fx)
  ((life :initarg :life :reader flame-life)))

(define-handler (ring-flame tick :after) ()
  (when (< (flame-life ring-flame) (age ring-flame))
    (despawn ring-flame)))

(defun fire-ring-flame (boss k)
  "Stand a tongue of flame up at a random point of BOSS's ring, K (0 to 1) of its full height."
  (let* ((c (ring-centre boss))
         (r (+ *fire-ring-radius* (* 0.6 (- (random (* 2 *fire-ring-band*)) *fire-ring-band*))))
         (a (random (float (* 2 pi) 0f0)))
         (x (+ (vx c) (* r (cos a))))
         (z (+ (vz c) (* r (sin a)))))
    (unless (solid-at x (+ (vy c) 0.5) z)
      (let* ((animation (find-fx-animation 'fire-ring-tongue))
             (size (* (max 0.3 k) (range-random *fire-ring-flame-size*)))
             (flame (make-instance 'ring-flame :animation animation :life (range-random *fire-ring-flame-life*)
                                               :location (vec x (+ (vy c) (* 0.5 size)) z))))
        (nv* (scaling flame) (float (/ size (animation-size animation)) 0f0))
        (enter flame (container boss))))))

(defun fire-ring-strength (boss)
  "0 to 1: the wall rising over its first 0.3 s and dying down over its last second."
  (let ((left (ring-left boss)))
    (float (max 0.0 (min 1.0 (/ (- *fire-ring-time* left) 0.3) left)) 0f0)))

(defun fire-ring-flames (boss dt)
  (let ((k (fire-ring-strength boss)))
    (when (<= (decf (ring-flame-timer boss) dt) 0.0)
      (incf (ring-flame-timer boss) (/ (+ 0.5 (random 1.0)) (* *fire-ring-flames* (max 0.3 k))))
      (fire-ring-flame boss k))
    (when (< (random 1.0) (* dt 20 k))
      (let* ((c (ring-centre boss))
             (a (random (float (* 2 pi) 0f0))))
        (spray-sparks (vec (+ (vx c) (* *fire-ring-radius* (cos a))) (+ (vy c) 0.3)
                           (+ (vz c) (* *fire-ring-radius* (sin a))))
                      NIL 1 :kind :ember :ramp :fire)))
    (let ((lamp (ring-lamp boss)))
      (when lamp
        (let ((color (color lamp)))
          (setf (vx color) (* k (vx *fire-ring-light*))
                (vy color) (* k (vy *fire-ring-light*))
                (vz color) (* k (vz *fire-ring-light*))))))))

(defun drop-fire-ring (boss)
  (setf (ring-sound boss) (stop-loop (ring-sound boss)))
  (when (ring-lamp boss)
    (remove-lamp (ring-lamp boss))
    (setf (ring-lamp boss) NIL)))

(defun update-fire-ring (boss dt)
  (cond ((or (<= (ring-left boss) 0.0) (dead boss) (null (container boss)))
         (setf (ring-left boss) 0.0)
         (drop-fire-ring boss))
        (T
         (unless (and (ring-lamp boss) (find (ring-lamp boss) *lamps*))
           (let ((c (ring-centre boss)))
             (setf (ring-lamp boss) (add-lamp (vec (vx c) (+ (vy c) 1.2) (vz c)) (vcopy *fire-ring-light*)
                                              (+ *fire-ring-radius* 3.0) :flicker 0.4))))
         (setf (ring-sound boss) (hold-loop (ring-sound boss) :fire-ring (location (ring-lamp boss))))
         (decf (ring-left boss) dt)
         (when (<= (decf (ring-timer boss) dt) 0.0)
           (incf (ring-timer boss) *fire-ring-pulse*)
           (burn-fire-ring boss))
         (fire-ring-flames boss dt))))

(defun count-crowding (acolyte dt)
  "Count the seconds the High Acolyte's target stands within *BACKDRAFT-REACH* of it, on any side,
falling as fast while it doesn't. (Behind it only, it counted almost nothing: it turns after a player
at its back, who stands 40 degrees off its facing more than at its back.)"
  (let ((target (and (not (dead acolyte)) (hunting-p acolyte) (hunt-target acolyte))))
    (setf (crowded acolyte)
          (if (and target (target-live-p target)
                   (< (target-distance acolyte target) *backdraft-reach*))
              (min (+ (crowded acolyte) dt) (* 2 *backdraft-crowd*))
              (max 0.0 (- (crowded acolyte) dt))))
    ;; Kept off past *ASH-STEP-REACH* it counts up, held between, and starts again only once they
    ;; come within the backdraft's reach: a player pelting from 6 m stays a player who keeps off.
    (when (and target (target-live-p target))
      (let ((d (target-distance acolyte target)))
        (cond ((< *ash-step-reach* d) (incf (distant acolyte) dt))
              ((< d *backdraft-reach*) (setf (distant acolyte) 0.0)))))))

(define-handler (acolyte tick :after) (dt)
  (unless (frozen-p)
    (run-cooldowns acolyte dt)
    (when (typep acolyte 'boss)
      (count-crowding acolyte dt)
      (update-ash-burst acolyte dt)
      (update-pyre acolyte dt)
      (update-fire-ring acolyte dt))))

(defmethod leave :after ((acolyte acolyte) container)
  (declare (ignore container))
  (let-go-pyre acolyte)
  (drop-fire-ring acolyte))

;;; The storm: a spell circle (spells.lisp) whose sign draws itself in while the acolyte holds
;;; its fireball up, then burns while it holds its hand out, and dies down when it stops. It
;;; follows the caster's state as the gale sign does (wraith.lisp), so a flinch, the caster's
;;; death or a reset end it at one stroke.

(define-shader-entity firestorm (spell-circle)
  ((target :initarg :target :initform NIL :accessor storm-target :documentation "What it drifts after.")
   (burning :initform NIL :accessor burning :documentation "Seconds since it came down, or NIL before.")
   (fading :initform NIL :accessor fading :documentation "Seconds since it began to die down, or NIL.")
   (pulse-timer :initform 0.0 :accessor pulse-timer :documentation "Seconds to its next burn.")
   (cinder-timer :initform 0.0 :accessor cinder-timer :documentation "Seconds to the next cinder falling.")
   (ember-timer :initform 0.0 :accessor ember-timer)
   (flame-timer :initform 0.0 :accessor flame-timer)
   (whirl-timer :initform 0.0 :accessor whirl-timer)
   (debris-timer :initform 0.0 :accessor debris-timer)
   (column :initform NIL :accessor storm-column :documentation "The column of fire whirling in its middle.")
   (scorch :initform NIL :accessor storm-scorch :documentation "Its burnt floor (firestorm-look.lisp).")
   (drift-side :initform 1.0 :accessor drift-side
               :documentation "Which way it turns off its way to get round something: 1 or -1.")
   (room-timer :initform 0.0 :accessor room-timer :documentation "Seconds to the next look at the ceiling.")
   (ceiling :initform NIL :accessor storm-ceiling :documentation "The lowest ceiling over it, or NIL.")
   (scratch :initform (vec 0 0 0) :reader storm-scratch :documentation "A point for the sparks, reused.")
   (direction :initform (vec 0 0 0) :reader storm-direction :documentation "A way for the sparks, reused.")))

(defmethod leave :after ((storm firestorm) container)
  (when (storm-scorch storm)
    (despawn (storm-scorch storm))
    (setf (storm-scorch storm) NIL))
  (when (storm-column storm)
    (despawn (storm-column storm))
    (setf (storm-column storm) NIL))
  (let ((caster (caster storm)))
    (when (and caster (eq storm (acolyte-storm caster)))
      (setf (acolyte-storm caster) NIL))))

(defun light-firestorm (storm)
  "Raise STORM's aurora, lamp and loop, the first time it ticks in the scene (or after a load)."
  (let ((c (centre storm)))
    (setf (circle-sound storm) (start-loop (spell-sound (spell storm) (if (burning storm) :storm :circle)) c)
          ;; Its centre is the storm's own, so the aurora drifts with it.
          (circle-aurora storm) (make-instance 'aurora :centre c :radius (circle-radius (spell storm))
                                                       :colors *firestorm-aurora-colors*
                                                       :spin *firestorm-aurora-spin* :twist *firestorm-aurora-twist*)
          (circle-lamp storm) (add-lamp (vec (vx c) (+ (vy c) 0.8) (vz c)) *firestorm-light-color*
                                        *firestorm-light-radius* :flicker 0.35)
          (storm-column storm) (make-instance 'fire-column :centre c)
          (storm-scorch storm) (make-instance 'storm-scorch :centre c :radius (circle-radius (spell storm))))
    ;; The ceiling over it now, so the smoke rising through the telegraph stops under it.
    (update-storm-room storm)
    (enter (circle-aurora storm) (container storm))
    (enter (storm-column storm) (container storm))
    (setf (column-room (storm-column storm)) (scorch-room-uniforms (storm-scorch storm)))
    (enter (storm-scorch storm) (container storm))))

(defun ignite-firestorm (storm)
  "The storm comes down: it burns from now on."
  (let ((c (centre storm)))
    (setf (burning storm) 0.0
          (pulse-timer storm) 0.0
          (cinder-timer storm) 0.0
          (circle-sound storm) (stop-loop (circle-sound storm)))
    (setf (circle-sound storm) (start-loop (spell-sound (spell storm) :storm) c))
    (play-sound (spell-sound (spell storm) :ignite) c)
    (let ((at (storm-scratch storm)))
      (setf (vx at) (vx c) (vy at) (+ (vy c) 0.2) (vz at) (vz c))
      (spray-sparks at NIL 24 :kind :ember :ramp :fire :speed '(1.0 3.0)))))

(defun storm-strength (storm)
  "How bright STORM is: rising through the draw-in, a flash as it comes down, dying down at the end."
  (let ((burning (burning storm))
        (fading (fading storm)))
    (cond (fading (max 0.0 (- 1.0 (/ fading *firestorm-fade*))))
          (burning (+ 1.0 (* *firestorm-flash* (max 0.0 (- 1.0 (/ burning *firestorm-flash-time*))))))
          (T (expt (min 1.0 (/ (age storm) *firestorm-telegraph*)) 1.5)))))

(defun storm-pulse (storm)
  "Burn everything with feet in STORM but its caster."
  (let* ((caster (caster storm))
         (damage (effect-magnitude (first (spell-effects (spell storm))))))
    ;; Fire melts what rime lies in it (skins.lisp).
    (strike-skins :fire (centre storm) (effect-area (first (spell-effects (spell storm)))) caster)
    (destructuring-bind (rate time) *firestorm-afterburn*
     (let ((*damage-source* (spell storm)))
      (loop for c across *creatures*
            when (and (not (dead c)) (not (eq c caster)) (in-circle-p storm (location c) (body-radius c)))
              do (burn c (resisted c :fire (roll damage)) :by caster)
                 (unless (dead c)
                   (afflict c :damage rate time :element :fire :caster caster)))
      (let ((player *player*))
        (when (and player (< 0 (health player)) (in-circle-p storm (feet player) *player-radius*))
          (play-sound :player-burn)
          ;; From underfoot, so no band shows a direction (NOTE-PAIN, hud.lisp).
          (hurt-player player (roll damage) (feet player) :shove NIL :unblockable T :by caster)
          (when (< 0 (health player))
            (afflict player :damage rate time :element :fire :caster caster))))))))

(defun storm-floor-ahead (base x z)
  "The floor a storm's centre, over the floor at BASE, could drift onto at X Z, or NIL: no ledge up
or down, no deep water or lava (in a lava pit its scorch and column shrank to the pit and sprang out
again as it left it) and no solid."
  (let ((floor (nav-floor-at x (+ base 0.5) z)))
    (when (and floor
               (< (abs (- floor base)) 0.5)
               (not (swim-liquid-at x (- floor 0.1) z))
               (not (and *firestorm-avoid-lava*
                         (let ((liquid (liquid-at x (+ floor 0.05) z)))
                           (and liquid (eq :lava (liquid-kind liquid))))))
               ;; Over the floor it is on by more than a step: a riser isn't in the way, a wall is.
               ;; (Over the floor ahead, the nav grid's 0.5 m cells put the stair's next tread
               ;; inside the test, and it stuck halfway up the annex's flight.)
               (not (solid-at x (+ (max base floor) 0.5) z)))
      floor)))

(defun drift-storm (storm dt)
  "Move STORM's centre toward its target's feet, along the floor. With the way shut (a pillar, a wall,
lava) it turns off it, further and further on its side (DRIFT-SIDE), and slides round; with every
way shut it tries the other side next time. Its height eases to the floor under it, every tick, and
steps are judged from that floor, so a flight of stairs never leaves it behind."
  (let* ((target (storm-target storm))
         (c (centre storm))
         (base (or (and *nav-grid* (nav-floor-at (vx c) (+ (vy c) 0.5) (vz c))) (vy c))))
    (when (and target *nav-grid* (target-live-p target))
      (let* ((feet (body-feet target))
             (dx (- (vx feet) (vx c)))
             (dz (- (vz feet) (vz c)))
             (d (sqrt (+ (* dx dx) (* dz dz)))))
        (when (< 0.05 d)
          (let ((step (min d (* *firestorm-drift* dt)))
                (heading (atan dz dx))
                (side (drift-side storm)))
            (loop for turn in (cons 0.0 *firestorm-drift-turns*)
                  for a = (+ heading (* side turn))
                  for x = (+ (vx c) (* step (cos a)))
                  for z = (+ (vz c) (* step (sin a)))
                  for floor = (storm-floor-ahead base x z)
                  when floor
                    do (setf (vx c) (float x 0f0) (vz c) (float z 0f0) base floor)
                       (return)
                  finally (setf (drift-side storm) (- side)))))))
    (let ((climb (* *firestorm-drift-climb* dt)))
      (setf (vy c) (float (+ (vy c) (max (- climb) (min climb (- base (vy c))))) 0f0)))))

(defun update-storm-room (storm)
  (let ((c (centre storm)))
    (setf (storm-ceiling storm) (and *nav-grid* (nth-value 1 (nav-room-around (vx c) (+ (vy c) 0.3) (vz c) 1.0 0.5))))))

(defun rain-cinders (storm dt)
  "Now and then a cinder falls on a random point of STORM."
  (when (<= (decf (cinder-timer storm) dt) 0)
    (incf (cinder-timer storm) (/ (+ 0.5 (random 1.0)) *firestorm-cinders*))
    (let* ((c (centre storm))
           (column (storm-column storm))
           (r (* (circle-radius (spell storm)) (sqrt (random 1.0))))
           (a (random (float (* 2 pi) 0f0)))
           (x (+ (vx c) (* r (cos a))))
           (z (+ (vz c) (* r (sin a))))
           (floor (vy c))
           (top (+ floor (if column (* 0.9 (column-height column)) *firestorm-cinder-height*))))
      (when (storm-ceiling storm)
        (setf top (min top (- (storm-ceiling storm) 0.3))))
      ;; Thrown out of the column's flared top, to land on a random point of the storm.
      (let* ((from (min r (if column (column-radius column (- top floor)) 1.0)))
             (sx (+ (vx c) (* from (cos a))))
             (sz (+ (vz c) (* from (sin a))))
             (time (/ (- top floor) *firestorm-cinder-speed*)))
        (unless (or (< top (+ floor 1.0)) (solid-at x (+ floor 0.5) z) (solid-at sx top sz))
          (enter (make-instance 'falling-cinder :animation (find-fx-animation 'cinder-flight)
                                                :location (vec sx top sz) :floor-y floor
                                                :drift-x (/ (- x sx) time) :drift-z (/ (- z sz) time))
                 (container storm)))))))

(defun storm-flames (storm dt)
  "Now and then a flame wisp flares up on a random point of STORM's floor, to go round its centre."
  (when (<= (decf (flame-timer storm) dt) 0)
    (incf (flame-timer storm) (/ (+ 0.5 (random 1.0)) *firestorm-flames*))
    (let* ((c (centre storm))
           ;; Gathered round the column's foot, a burning ring, thinning out.
           (r (+ *fire-column-foot* (* *firestorm-flame-reach* (expt (random 1.0) 1.5))))
           (a (random (float (* 2 pi) 0f0)))
           (x (+ (vx c) (* r (cos a))))
           (z (+ (vz c) (* r (sin a)))))
      (unless (solid-at x (+ (vy c) 0.5) z)
        (let ((animation (find-fx-animation 'storm-flame)))
          (enter (make-instance 'storm-flame :animation animation :storm-centre c :angle a :radius r
                                             :life (range-random *firestorm-flame-life*)
                                             :location (vec x (+ (vy c) (* 0.5 (animation-size animation))) z))
                 (container storm)))))))

(defun storm-whirl (storm dt)
  "Embers and sparks thrown round STORM's centre, low and high inside it."
  (when (<= (decf (whirl-timer storm) dt) 0)
    (incf (whirl-timer storm) (/ (+ 0.5 (random 1.0)) *firestorm-whirl-sparks*))
    (let* ((c (centre storm))
           (r (* (circle-radius (spell storm)) (+ 0.2 (random 0.75))))
           (a (random (float (* 2 pi) 0f0)))
           (at (storm-scratch storm))
           (dir (storm-direction storm)))
      (setf (vx at) (+ (vx c) (* r (cos a))) (vy at) (+ (vy c) 0.2 (random 1.8)) (vz at) (+ (vz c) (* r (sin a)))
            (vx dir) (- (sin a)) (vy dir) 0.25 (vz dir) (cos a))
      (if (< (random 1.0) 0.6)
          (spray-sparks at dir 1 :kind :ember :ramp :fire :speed *firestorm-whirl-speed* :spread 0.3)
          (spray-sparks at dir 1 :kind :spark :ramp :lava :speed *firestorm-whirl-speed* :spread 0.3)))))

(defun storm-embers (storm dt)
  "Embers rising from round STORM's rim."
  (when (<= (decf (ember-timer storm) dt) 0)
    (incf (ember-timer storm) (/ (+ 0.5 (random 1.0)) *firestorm-embers*))
    (let* ((c (centre storm))
           (r (* (circle-radius (spell storm)) (+ 0.7 (random 0.3))))
           (a (random (float (* 2 pi) 0f0)))
           (at (storm-scratch storm)))
      (setf (vx at) (+ (vx c) (* r (cos a))) (vy at) (+ (vy c) 0.1) (vz at) (+ (vz c) (* r (sin a))))
      (spray-sparks at NIL 1 :kind :ember :ramp :fire))))

(defun storm-debris (storm dt)
  "Now and then a piece of debris is caught up into the wind round STORM's column."
  (when (and (storm-column storm) (<= (decf (debris-timer storm) dt) 0))
    (incf (debris-timer storm) (/ (+ 0.5 (random 1.0)) *storm-debris*))
    (throw-up-debris (storm-column storm) (container storm))))

(defun burn-storm (storm dt)
  "Run DT seconds of STORM burning."
  (incf (burning storm) dt)
  (drift-storm storm dt)
  (when (<= (decf (pulse-timer storm) dt) 0)
    (incf (pulse-timer storm) *firestorm-pulse*)
    (storm-pulse storm))
  (when (<= (decf (room-timer storm) dt) 0)
    (setf (room-timer storm) 1.0)
    (update-storm-room storm))
  (rain-cinders storm dt)
  (storm-flames storm dt)
  (storm-whirl storm dt)
  (storm-embers storm dt)
  (storm-debris storm dt))

(defun show-firestorm (storm)
  "STORM's sign, aurora, lamp and loop where its centre is now, as bright as it is."
  (let* ((c (centre storm))
         (loc (location storm))
         (atlas (animation-atlas (sprite-animation storm)))
         (count (getf atlas :frames))
         (k (storm-strength storm))
         (aurora (circle-aurora storm))
         (lamp (circle-lamp storm)))
    (setf (vx loc) (vx c) (vy loc) (+ (vy c) 0.01) (vz loc) (vz c))
    (strip-uv (frame-uv storm) atlas (sign-frame (age storm) *firestorm-telegraph* count) count)
    (when aurora
      (raise-aurora aurora (age storm) *firestorm-telegraph* (min 1.0 k))
      (let ((ceiling (storm-ceiling storm)))
        (when ceiling
          (setf (aurora-height aurora) (max 0.3 (min (aurora-height aurora) (- ceiling (vy c) 0.2))))))
      ;; Once it burns the rim's curtain sinks, so the column shows over it.
      (when (burning storm)
        (let ((low (min 1.0 (/ (burning storm) *fire-column-grow*))))
          (setf (aurora-height aurora) (+ (* (- 1.0 low) (aurora-height aurora))
                                          (* low (min (aurora-height aurora) *firestorm-rim-height*))))))
      (when (fading storm)
        (setf (aurora-height aurora) (* (aurora-height aurora) k))))
    ;; The column: through the telegraph a funnel of smoke rises out of the floor; as the storm
    ;; comes down fire catches at its foot and climbs it; as it dies it lifts off the floor and
    ;; turns back to smoke, thinning away (firestorm-look.lisp).
    (let ((column (storm-column storm)))
      (when column
        (let* ((burning (burning storm))
               (fade (if (fading storm) (min 1.0 (/ (fading storm) *firestorm-fade*)) 0.0))
               (rise (if burning 1.0 (expt (min 1.0 (/ (age storm) *firestorm-telegraph*)) 0.8)))
               (ceiling (storm-ceiling storm))
               (full (if ceiling
                         (max 1.0 (min *fire-column-height* (- ceiling (vy c) 0.05)))
                         *fire-column-height*)))
          (setf (column-height column) (* (max 0.15 rise) full)
                ;; Its top spreads into a cloud: along a ceiling that stops it short, or domed in
                ;; the open (in a high hall it ended in ragged billows and looked cut off).
                (column-spread column) (* rise *fire-column-spread*)
                ;; Its dome and billows reach about 1.4 m over its height, so they shrink with less room.
                (column-open column) (if ceiling
                                         (max 0.0 (min 1.0 (/ (- ceiling (vy c) *fire-column-height*) 1.6)))
                                         1.0)
                (column-strength column) (cond ((fading storm) (- 1.0 (* 0.7 fade)))
                                               (burning 1.0)
                                               ;; The telegraph's smoke is thin: the sign shows through it.
                                               (T (min 0.75 (* 1.5 rise))))
                (column-fire column) (if burning (min 1.0 (/ burning *fire-column-ignite*)) 0.0)
                (column-lift column) (* 0.9 fade)
                (column-smoke column) (* fade fade))
          (when (storm-scorch storm)
            (setf (scorch-strength (storm-scorch storm))
                  (cond ((fading storm) (- 1.0 fade))
                        (burning (min 1.0 (/ burning *fire-column-grow*)))
                        (T 0.0)))))))
    (when lamp
      (let ((at (location lamp))
            (color (color lamp)))
        (setf (vx at) (vx c) (vy at) (+ (vy c) 0.8) (vz at) (vz c)
              (vx color) (* k (vx *firestorm-light-color*))
              (vy color) (* k (vy *firestorm-light-color*))
              (vz color) (* k (vz *firestorm-light-color*)))))
    (move-loop (circle-sound storm) c)))

;; Its own tick, not SPELL-CIRCLE's: what it does follows its caster, and it lies flat.
(define-handler (firestorm tick) (dt)
  (let ((caster (caster firestorm)))
    (when (and (null (circle-lamp firestorm)) (null (fading firestorm)) (container firestorm))
      (light-firestorm firestorm))
    ;; A load restores the storm and its caster apart: link them again.
    (when (and caster (null (acolyte-storm caster)) (null (fading firestorm)) (container firestorm))
      (setf (acolyte-storm caster) firestorm))
    (unless (frozen-p)
      ;; At its caster's pace, so it is drawn in as the cast comes down (a boss's, omens.lisp).
      (incf (age firestorm) (* dt (cast-pace caster)))
      (cond ((fading firestorm)
             (when (< *firestorm-fade* (incf (fading firestorm) dt))
               (despawn firestorm)))
            ((burning firestorm)
             (if (storm-held-p firestorm caster)
                 (burn-storm firestorm dt)
                 (setf (fading firestorm) 0.0
                       (circle-sound firestorm) (stop-loop (circle-sound firestorm)))))
            ((not (casting-firestorm-p caster))
             (despawn firestorm))))
    (when (container firestorm)
      (show-firestorm firestorm))))

;; The sign gives way to the scorch once it burns.
(defmethod render :around ((storm firestorm) (program shader-program))
  (unless (burning storm)
    (call-next-method)))

;;; The cinders falling on it: the cinder's own sprite, straight down, bursting on the floor.
;;; Only a look: the storm's burns do the harm.

(define-shader-entity falling-cinder (fx-sprite)
  ((floor-y :initarg :floor-y :initform 0.0 :reader floor-y)
   (drift-x :initarg :drift-x :initform 0.0 :reader drift-x :documentation "M/s it slants along x.")
   (drift-z :initarg :drift-z :initform 0.0 :reader drift-z)))

(defvar *cinder-sound-turn* NIL "Every other falling cinder sounds as it strikes.")

(define-handler (falling-cinder tick :after) (dt)
  (unless (frozen-p)
    (let ((loc (location falling-cinder)))
      (decf (vy loc) (* *firestorm-cinder-speed* dt))
      (incf (vx loc) (* (drift-x falling-cinder) dt))
      (incf (vz loc) (* (drift-z falling-cinder) dt))
      (when (<= (vy loc) (+ (floor-y falling-cinder) 0.2))
        (setf (vy loc) (+ (floor-y falling-cinder) 0.2))
        (spawn-fx 'bolt-burst loc (container falling-cinder))
        (spray-sparks loc NIL *firestorm-cinder-sparks* :ramp :lava)
        (when (setf *cinder-sound-turn* (not *cinder-sound-turn*))
          (play-sound :cinder-impact loc 0.7))
        (despawn falling-cinder)))))

;;; The flames flaring up inside it: a wisp of fire standing upright on the floor, going round the
;;; storm's centre for its short life. Only a look, as the cinders are.

(define-shader-entity storm-flame (upright-fx)
  ((storm-centre :initarg :storm-centre :reader storm-centre :documentation "The storm's centre, shared.")
   (angle :initarg :angle :accessor flame-angle :documentation "Radians round the centre, from +X toward +Z.")
   (radius :initarg :radius :reader flame-radius)
   (life :initarg :life :reader flame-life)))

(define-handler (storm-flame tick :after) (dt)
  (unless (frozen-p)
    (let* ((c (storm-centre storm-flame))
           (a (incf (flame-angle storm-flame) (* *firestorm-whirl* dt)))
           (r (flame-radius storm-flame))
           (loc (location storm-flame)))
      (setf (vx loc) (+ (vx c) (* r (cos a)))
            (vz loc) (+ (vz c) (* r (sin a))))
      (when (< (flame-life storm-flame) (age storm-flame))
        (despawn storm-flame)))))

(defun preload-firestorm (scene)
  "Load what an acolyte's firestorm spawns mid-game: the storm, its falling cinders and its flames."
  (preload (make-instance 'firestorm :spell (find-spell 'firestorm) :centre (vec 0 0 0)
                                     :animation (find-fx-animation 'firestorm-sign))
           scene)
  (preload (make-instance 'falling-cinder :animation (find-fx-animation 'cinder-flight)) scene)
  (preload (make-instance 'fire-column :centre (vec 0 0 0)) scene)
  (preload (make-instance 'pyre-ribbon) scene)
  (preload (make-instance 'ring-flame :animation (find-fx-animation 'fire-ring-tongue) :life 1.0) scene)
  (preload (make-instance 'storm-flame :animation (find-fx-animation 'storm-flame) :storm-centre (vec 0 0 0)
                                       :angle 0.0 :radius 0.0 :life 1.0)
           scene))
