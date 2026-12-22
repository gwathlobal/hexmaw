(in-package #:hexmaw)

;;; The knight: slow, in heavy plate, behind a tower shield from its feet to its helm.
;;; The shield turns spells away from the front and front-quarter views (and reflects
;;; them back), so the player gets behind it, where it turns only slowly, or closes in
;;; with the sword, which the shield doesn't stop.
;;;
;;; From level 2 of a run on (LEVEL-ABILITY-P :SHIELD-CHARGE) it also charges: its answer to a
;;; player who turtles behind a raised shield or stands off. With its target 3.5 to 10 m off, in
;;; sight and a straight run away on the nav grid, it crouches behind its shield (the tell, still
;;; turning to its target), then runs along the way it faced, hardly turning, to a few metres past
;;; where its target stood. Its shield stays up in front throughout. What it meets:
;;; - its target: a heavy blow that throws them down the line and knocks a raised shield aside;
;;; - another creature: bowled aside, once a charge, and the run goes on;
;;; - a wall: it crashes, and reels with its guard down (REEL), the punish window;
;;; - lava, water or a drop it can't step down: it stops short.
;;; A sidestep makes it miss. The spear set against it from the front stops it (spear.lisp), the
;;; maul's earthshake flinches it out of the run, and a flinch from behind ends it like any attack.

(defparameter *knight-height* 1.95 "Knight height in metres, helm to sabatons, about the shield's height.")
(defparameter *knight-stride* 0.33 "Metres a walk frame, its walk strip's step behind the shield.")
(defparameter *bare-knight-stride* 0.39
  "Metres a walk frame of the Black Knight's walk without its shield: that strip's step, 0.78 m between
the feet in its side view, is longer than the shielded walk's.")
(defparameter *knight-boss-stride-haste* 1.0
  "How much of its walk's speed-up (Haste, enrage: MOVE-SPEED) the Black Knight takes as longer steps
rather than quicker ones, as a power of it: at 0 its legs cycled 1.55 times as fast in phase two, a
sprint's cadence on a walking pose that seemed to get nowhere; at 1 its cadence would never change.")

;;; The shield charge.

(defparameter *charge-min* 3.5 "Least distance, in metres across, the knight charges from: beyond its lunge.")
(defparameter *charge-max* 10.0 "Furthest it charges from.")
(defparameter *charge-rise* 1.0 "Most metres its target's feet may be above or below its own.")
(defparameter *charge-chance* 30
  "Percent chance, each time its hunt asks (every *CHASE-REPLAN*), that it charges a target whose
shield isn't raised at it; one whose is, it always charges.")
(defparameter *charge-cooldown* 10.0 "Seconds from one charge setting off to the next, before the depth's :COOLDOWN.")
(defparameter *charge-first* 3.0 "Seconds before a knight's first charge, so it doesn't charge as it notices the player.")
(defparameter *charge-retry* 3.0 "Seconds before it may try again after a charge broken off in its tell.")
(defparameter *charge-windup* 0.8 "Seconds of the tell, crouched behind its shield.")
(defparameter *charge-speed* 7.5 "Metres per second it runs: a little faster than the player runs.")
(defparameter *charge-turn* 0.3 "Radians per second it turns toward its target once it runs.")
(defparameter *charge-overshoot* 3.0 "Metres it runs past where its target stood as it set off.")
(defparameter *charge-max-run* 14.0 "Most metres it runs.")
(defparameter *charge-reach* 0.15 "Metres between the bodies at which the run strikes its target.")
(defparameter *charge-hit-arc* 0.7 "Radians either side of the way it runs that its target is struck within.")
(defparameter *charge-damage* '(14 20))
(defparameter *charge-shove* 11.0 "Speed in m/s it throws its target, down the line of the run.")
(defparameter *charge-lift* 3.0 "Speed in m/s it throws the player up.")
(defparameter *charge-guard-break* 1.2 "Seconds a raised shield it strikes stays knocked aside (BREAK-GUARD).")
(defparameter *charge-recover* 0.7 "Seconds it stands after a run that crashed into nothing.")
(defparameter *charge-bowl-speed* 8.0 "Speed in m/s it bowls another creature in its way aside, before that one's KNOCKBACK-SCALE.")
(defparameter *charge-bowl-damage* '(3 5))
(defparameter *charge-crash-stagger* 50.0 "Toward breaking the Black Knight (stagger.lisp), its charge into a wall.")
(defparameter *charge-crash-reel* 1.5 "Seconds it reels, guard down, after running into a wall.")
(defparameter *charge-boss-crash-reel* 0.6)
(defparameter *charge-spear-reel* 1.0 "Seconds it reels after the spear set against it stopped its charge.")
(defparameter *charge-boss-spear-reel* 0.5)
(defparameter *charge-stall-time* 0.2 "Seconds it may be held up (a body that won't move) before the run ends.")
(defparameter *charge-stride* 0.9 "Metres per frame of the run, the charge strip's two (the walk's STRIDE is a third of that).")
(defparameter *charge-crash-pose* 0.45
  "Seconds it shows the charge strip's crash frame after running into a wall or onto a set spear,
before its reel shows the flinch's stagger.")
(defparameter *charge-paw-interval* 0.25 "Seconds between the scrapes of grit its feet kick up in the tell.")
(defparameter *charge-scrape-interval* 0.04 "Seconds between the sprays its shield's foot throws off the floor as it runs.")
(defparameter *charge-scrape-sparks* 3 "Sparks a spray throws off stone (others by *WALL-STRIKE-KINDS*' share).")
(defparameter *charge-scrape-grit* 1 "Grit a spray throws, by the same shares.")
(defparameter *charge-scrape-ahead* 0.45 "Metres ahead of its centre that its sprite draws the shield's foot, seen from the side.")
(defparameter *charge-scrape-near* 0.2 "Metres toward the eye the sparks start, so the sprite doesn't hide them.")
(defparameter *charge-scrape-side* 0.1 "Metres to its left, the shield arm's side, that the shield's foot is.")
(defparameter *charge-scrape-soft* 0.45
  "How loud the shield's grating is over a floor that throws no sparks (ice, snow, wood), against stone's.")
(defparameter *charge-scrape-speed* '(2.0 5.5) "Slowest and fastest m/s the shield's sparks leave at.")
(defparameter *charge-scrape-carry* 0.7
  "Share of its run's speed the shield's sparks keep: they spray round its foot as it comes on, seen
from the front (left behind at once, the knight's sprite hid them), and trail it a little from the side.")
(defparameter *charge-scrape-spread* 1.2 "Radians either side of straight up that the shield's sparks fan: any way, so some
come toward the eye whatever the view (thrown back, they went behind the shield seen from the front).")
(defparameter *charge-camera-shake* 0.5 "Strength of the camera kick of its crash, full within 2 m (KICK-CAMERA-FROM).")
(defparameter *charge-shake-reach* 10.0)
(defparameter *charge-crash-hit-stop* 0.05)
(defparameter *charge-debug* NIL "When true, log every charge, refusal and stop.")

;;; The Black Knight's phase two charges without let: a target in range is always charged, the
;;; cooldown is short, a run that misses turns and runs once more, and a wall doesn't stun it.

(defparameter *relentless-charge-cooldown* 4.0
  "Seconds from one charge setting off to the next once the Black Knight has cast its shield aside.")
(defparameter *charge-again-turn* 6.0
  "Radians a second it turns to its target through a second run's tell: it wheels round at once.")

;;; The turning blow, the Black Knight's answer to a player who keeps at its back, where its slow
;;; turn and the shield never reach: lingering there makes it wheel round with the mace in a blow
;;; that strikes all round it. Its own move, so every run's Black Knight has it whatever second
;;; power the run drew.

(defparameter *turning-reach* 2.5 "Metres between the bodies within which a target at its back crowds it.")
(defparameter *turning-behind* 1.2 "Radians off the way it faces past which a target is at its back.")
(defparameter *turning-crowd* 1.2
  "Seconds a target must keep at its back before it turns on it. Anywhere else the count falls as fast.")
(defparameter *turning-cooldown* 7.0 "Seconds from one turning blow to the next.")
(defparameter *turning-first* 3.0)
(defparameter *turning-turn* 6.0 "Radians a second it wheels round through the blow's wind-up.")
(defparameter *turning-hit-reach* 2.0 "Metres between the bodies, all round it, that the blow reaches.")
(defparameter *turning-damage* '(14 20))
(defparameter *turning-shove* 9.0 "Speed in m/s the blow throws its target away.")
(defparameter *turning-lift* 2.5)
(defparameter *turning-guard-break* 1.0 "Seconds a raised shield it strikes stays knocked aside.")

(defun charge-log (knight format &rest args)
  (when *charge-debug*
    (v:info :hexmaw "~:(~a~) at ~,1f ~,1f: ~?" (type-of knight) (vx (location knight)) (vz (location knight)) format args)))

(define-shader-entity knight (ability-user creature)
  ((charge :initform NIL :accessor charge
           :documentation "Where its shield charge is: :WINDUP (the tell), :RUNNING, or NIL.")
   (charge-yaw :initform 0.0 :accessor charge-yaw :documentation "The way it runs.")
   (charge-left :initform 0.0 :accessor charge-left :documentation "Metres it has still to run.")
   (charge-stall :initform 0.0 :accessor charge-stall :documentation "Seconds it has been held up.")
   (charge-bowled :initform () :accessor charge-bowled :documentation "The creatures it has bowled aside this charge.")
   (charge-paw :initform 0.0 :accessor charge-paw
               :documentation "Seconds until its feet scrape again in the tell, or its shield in the run.")
   (crash-pose :initform 0.0 :accessor crash-pose :documentation "Seconds it still shows the crash frame.")
   (charge-again :initform NIL :accessor charge-again
                 :documentation "True once its charge has missed and run again: one more run at most.")
   (rear-crowd :initform 0.0 :accessor rear-crowd
               :documentation "Seconds its target has kept at its back (the Black Knight's turning blow).")
   (planted :initform 0.0 :accessor planted
            :documentation "Seconds it still stands planted in its own Rune Circle, until the blades strike.")
   (scrape-sound :initform NIL :accessor scrape-sound
                 :documentation "Its shield's grating along the floor while its charge runs, or NIL.")
   (scrape-volume :initform 1.0 :accessor scrape-volume
                  :documentation "How loud that grating is over the floor it last dragged over.")))

(define-monster knight
  ;; Sliced at 125 px tall, so its art pixels are the imp's size (96 px for 1.5 m).
  :sprites ("knight" :height *knight-height* :px 125
            :strips (;; The block: impact (the shield's face lit by the splash), then the brace,
                     ;; crouched behind the raised shield; two frames for each of the views the shield
                     ;; covers (front and front-quarter), over *BLOCK-TIME*. Its cells are 112 px
                     ;; tall, at the turnaround's scale. The charge's tell holds the brace.
                     (block-animation "block" :cell 112)
                     ;; A slow, heavy stride, four frames per view, the shield held up in front. Its
                     ;; cells are 132 px tall for the rise on the passing frames, the standing knight
                     ;; 125 px. The frame follows the distance walked (STRIDE), so :FPS is unused.
                     ;; The charge runs on it too, at a longer stride.
                     (walk-animation "walk" :loop T :cell 132)
                     ;; The mace blow over the shield: wind-up, swing, strike, recover, four frames
                     ;; per view. Its cells are 157 px tall to fit the raised mace. The frames run on
                     ;; ATTACK-FRAME-TIMES, so :FPS is unused.
                     (attack-animation "attack" :cell 157)
                     ;; The flinch: jolt, then stagger, two frames per view over *STAGGER-TIME*. Its
                     ;; cells are 124 px tall, at the turnaround's scale.
                     (hurt-animation "hurt" :cell 124)
                     ;; The shield charge: the crouch (the tell), the run on the left foot and on the
                     ;; right, crouched and the shield's foot on the floor throughout, and the crash
                     ;; into a wall, four frames per view. Shown by the charge's state, not a clock
                     ;; (SHOW-OWN-POSE). Its cells are 117 px tall, at the turnaround's scale.
                     (NIL "charge" :cell 117)
                     ;; It kneels, topples onto its hands and crashes down, its eyes and runes going
                     ;; dark; the heap of armour is the corpse. Front view only, the jolted knight in
                     ;; frame 1 125 px tall.
                     (death-animation "death" :fps 9)))
  :stats (max-health 60
          ;; Plate and a steady stance: most blows don't stagger it.
          pain-chance 8
          stride *knight-stride*
          body-radius 0.45
          shield-views 1
          turn-speed 3.0
          knockback-scale 0.35
          attack-damage '(12 18)
          attack-reach 0.8
          attack-arc 0.7
          ;; A heavy blow, stepping in behind the shield as the mace comes over.
          attack-frame-times '(0.4 0.12 0.25 0.4)
          attack-pause 0.6
          lunge-speed 3.0
          ;; The mace beats a raised shield aside.
          guard-break 0.8
          walk-speed 0.9
          chase-speed 2.2
          wander-radius 2.0
          ;; Flesh from inside the plate, drawn bigger for its size. No single blow overkills
          ;; 60 health by the usual fraction, so it tears apart more easily.
          gibs '((:flesh 0 0 1 1 2 3 4 5 5 6 6 7 7))
          gib-scale 1.3
          gib-overkill 0.15)
  ;; The mace first: its usual blow, the one an attack in reach is.
  :abilities ((:mace :animation 'knight-attack :sound :knight-mace
                     :frame-times '(0.4 0.12 0.25 0.4) :hit-frame 2 :pause 0.6)
              ;; No animation: SHOW-OWN-POSE draws the tell and the run. The frames are the tell and
              ;; the run, which ends on its own (CHARGE-STEP), so WINDING-UP-P holds through the tell.
              ;; The tell bellows, its alert.
              (:shield-charge :sound :knight-alert
                              :frame-times (list *charge-windup* 1000.0) :hit-frame 1
                              :pause *charge-recover* :cooldown *charge-cooldown* :first *charge-first*)
              ;; The Black Knight's only: it wheels round with the mace on a target at its back.
              (:turning-blow :animation 'knight-attack :sound :knight-alert
                             :frame-times '(0.5 0.3 0.25 0.4) :hit-frame 2 :pause 0.6
                             :cooldown *turning-cooldown* :first *turning-first*))
  ;; The charge's blow and its crash are a shield bash's and a guard knocked aside.
  :sounds (:alert :knight-alert :pain :knight-pain :death :knight-death :step :step-armour
           :ram :bash-hit :crash :maul-guard-break)
  :gold 10
  :elite elite-knight
  ;; Its front turns spells back already.
  :elite-denies (:warded)
  ;; Its announced moves, as a boss (omens.lisp): their labels and omens.
  :tells ((:shield-charge "Shield charge" :move) (:turning-blow "Turning blow" :move))
  ;; It leaps as a boss, so LEAPER is mixed in.
  :boss (knight-boss :title "Black Knight" :scale 1.6 :traits (:charger)
                     :kit (:arena "arena-lists" :roar (knight-bare-roar :front) :second (:shockwave :grave-circle) :phase-two :cast-shield :room NIL :turn 1.8 :rear 1.25)
                     :names (("Sir Ve" "Sir Mor" "Lord Ca" "Sir Ath" "Dame Ser" "Lord Ul") ("dric" "vane" "drel" "mont" "wyn" "brand"))))

;; The Black Knight's phase two (boss.lisp): at half health it casts its shield aside and takes the
;; mace in both hands. Its shield covers nothing from then on (no reflected spell, no glancing bash,
;; and its charge meets the spear's counter from the front), and it walks and strikes hasted.
(define-boss-power :cast-shield
  :label "Shield cast aside" :passive T :deny '(:flyer :caster :rooted))

(defmethod shield-views ((boss knight-boss))
  (unless (has-power-p boss :cast-shield) (call-next-method)))

(defmethod stride-scale ((boss knight-boss))
  (expt (move-speed boss) *knight-boss-stride-haste*))

(defmethod hasted-p ((boss knight-boss))
  (or (has-power-p boss :cast-shield) (call-next-method)))

(defmethod boss-enraged ((boss knight-boss))
  (when (has-power-p boss :cast-shield)
    (play-sound :shield-block (location boss))
    (shield-sparks boss 40)))

;;; Its ground circle, the Rune Circle (BOSS-CIRCLE): its shield's blue runes drawn in a ring on the
;;; floor (tools/draw_boss_circles.py) under a cold steel-blue curtain; then a palisade of black iron
;;; blades bursts up all over it (art/circles/iron-blades-1.png), and the blow knocks a raised guard
;;; down as its mace does.

(defparameter *rune-circle-aurora-colors*
  (list (vec 0.3 0.85 1.0) (vec 0.45 0.95 1.0) (vec 0.2 0.6 0.9) (vec 0.08 0.2 0.35) (vec 0.8 1.0 1.0))
  "The Rune Circle's curtain, as *GRAVE-AURORA-COLORS*: its shield's runes, cold steel-blue.")
(defparameter *rune-circle-light-color* (vec 0.6 1.6 2.0) "Its lamp's colour just before it strikes.")
(defparameter *rune-circle-guard-break* 1.0 "Seconds its blow keeps the player's guard down.")

(define-fx-animation rune-circle "sprites/circles/rune" :loop T :size (/ 328 64.0))
(define-fx-animation iron-blades "sprites/circles/blades" :fps 12 :size (/ 115 64.0))

(define-spell rune-circle (:delivery :circle :windup 2.5 :title "Rune Circle"
                           :circle-animation 'rune-circle :strike-animation 'iron-blades
                           :aurora-colors *rune-circle-aurora-colors* :circle-light *rune-circle-light-color*)
  (:damage :magnitude '(14 22) :area 2.5)
  (:knockback :magnitude '(3 3) :area 2.5))

(defmethod boss-circle ((boss knight-boss)) (values 'rune-circle "Rune circle"))

;; With its target close at the release, it lays the circle round itself instead, wider and sooner, and
;; stands planted in it until the blades strike: as the Shockwave does, it makes a melee player get out
;; of reach (a step aside from one under their feet kept them in it). It spares its caster.
(defparameter *rune-plant-reach* 4.0
  "Its target's feet within this of its middle at the release: the circle goes round itself.")
(defparameter *rune-plant-radius* 4.0 "The planted circle's radius: past a sword's or maul's reach of it.")

(define-spell rune-plant (:delivery :circle :windup 1.8 :title "Rune Circle"
                          :circle-animation 'rune-circle :strike-animation 'iron-blades
                          :aurora-colors *rune-circle-aurora-colors* :circle-light *rune-circle-light-color*)
  (:damage :magnitude '(14 22) :area 4.0)
  (:knockback :magnitude '(4 4) :area 4.0))

(defmethod lay-boss-circle ((boss knight-boss))
  (let ((target (hunt-target boss)))
    (if (and target (<= (target-distance boss) *rune-plant-reach*))
        (let ((spell (find-spell 'rune-plant)))
          (cast-spell spell (floor-under (location boss)) (vec 0 0 -1) (container boss) :caster boss)
          (setf (planted boss) (spell-windup spell)))
        (call-next-method))))

(defmethod special-attack ((boss knight-boss))
  (if (< 0 (planted boss))
      (progn (setf (boss-power boss) NIL)
             (stop-walking boss (planted boss))
             T)
      (call-next-method)))

(defun rune-struck (circle)
  (let ((c (centre circle)))
    (spray-sparks (vec (vx c) (+ (vy c) 0.1) (vz c)) NIL 24 :ramp :steel :speed '(1.5 4.5))))

(defun rune-victim (target)
  (unless (typep target 'creature)
    (break-guard target *rune-circle-guard-break*)))

(defmethod circle-struck ((name (eql 'rune-circle)) circle) (rune-struck circle))
(defmethod circle-struck ((name (eql 'rune-plant)) circle) (rune-struck circle))

(defmethod circle-victim ((name (eql 'rune-circle)) circle target)
  (call-next-method)
  (rune-victim target))

(defmethod circle-victim ((name (eql 'rune-plant)) circle target)
  (call-next-method)
  (rune-victim target))

;;; Its look without the shield (art/knight-bare/, CLAUDE.md "Monster sprites"): the same knight with
;;; the mace in both hands, every strip drawn again, and the shield lying flat on the floor beside it.
;;; Its look follows its powers each tick (SYNC-BOSS-LOOK), so a load or a reset puts the right one on.

(define-asset (hexmaw knight-bare-turnaround) image #p"sprites/knight-bare/turnaround.png"
  :min-filter :nearest :mag-filter :nearest)
;; Each strip's cells over the turnaround's 125 px, as the knight's own are.
(define-fx-animation knight-bare-walk "sprites/knight-bare/walk" :loop T :size (* *knight-height* 128/125))
(define-fx-animation knight-bare-attack "sprites/knight-bare/attack" :size (* *knight-height* 155/125))
(define-fx-animation knight-bare-hurt "sprites/knight-bare/hurt" :size (* *knight-height* 127/125))
(define-fx-animation knight-bare-charge "sprites/knight-bare/charge" :size (* *knight-height* 120/125))
(define-fx-animation knight-bare-death "sprites/knight-bare/death" :fps 9 :size *knight-height*)
;; The Black Knight's roar as it turns at half health (turn.lisp), its shield thrown down: front view only.
(define-fx-animation knight-bare-roar "sprites/knight-bare/roar" :size (* *knight-height* 143/125))
;; The shield thrown down, seen from above, 110 px long at the monsters' 64 a metre.
(define-fx-animation knight-shield-fallen "sprites/knight-bare/shield" :loop T :size (/ 110 64.0))

(defparameter *knight-looks*
  '((:shield knight-turnaround "sprites/knight/turnaround.lisp"
     knight-walk knight-attack knight-hurt knight-death knight-charge knight-block)
    (:bare knight-bare-turnaround "sprites/knight-bare/turnaround.lisp"
     knight-bare-walk knight-bare-attack knight-bare-hurt knight-bare-death knight-bare-charge NIL))
  "Per look: its turnaround, the turnaround's atlas file, and its walk, attack, flinch, death, charge
and block strips (no block without the shield).")

(defgeneric charge-strip (knight)
  (:documentation "The strip KNIGHT's charge shows: the shield charge's, or the Black Knight's bull rush
once its shield is gone.")
  (:method ((knight knight)) 'knight-charge))

(defmethod charge-strip ((boss knight-boss))
  (if (eq (boss-look boss) :bare) 'knight-bare-charge 'knight-charge))

;; Its mace blow is an ability, and an ability names its own strip (monster.lisp), which the look's
;; attack slot doesn't reach: without its shield it swings the shieldless one.
(defmethod attack-animation ((boss knight-boss))
  (let ((animation (call-next-method)))
    (if (and (eq (boss-look boss) :bare) (eq animation 'knight-attack))
        'knight-bare-attack
        animation)))

(defun apply-knight-look (boss look)
  "Dress BOSS in LOOK of *KNIGHT-LOOKS*."
  (destructuring-bind (turnaround atlas-file walk attack hurt death charge block)
      (rest (assoc look *knight-looks*))
    (declare (ignore charge))
    (let* ((atlas (read-atlas atlas-file))
           (texture (// 'hexmaw turnaround))
           (h (sprite-height boss))
           (base (base-scaling boss)))
      (setf (slot-value boss 'body-texture) texture
            (texture boss) texture
            (atlas boss) atlas
            (walk-animation boss) walk
            (attack-animation boss) attack
            (hurt-animation boss) hurt
            (death-animation boss) death
            (block-animation boss) block
            (boss-look boss) look
            (stride boss) (if (eq look :bare) *bare-knight-stride* *knight-stride*)
            (vx base) (float (* h (/ (getf atlas :cell-width) (getf atlas :cell-height))) 0f0)
            (vy base) (float h 0f0))
      ;; The last of the Wardens' vigil lanterns in its hall burns as long as it keeps its shield.
      (set-prop-lit "lantern" (not (eq look :bare)) :test (lambda (p) (arena-contains-p p 0.0)))
      (when (and (eq look :bare) (container boss))
        (drop-shield boss)))))

(defmethod sync-boss-look ((boss knight-boss))
  (let ((look (if (has-power-p boss :cast-shield) :bare :shield)))
    (unless (eq look (boss-look boss))
      ;; Built with its shield: nothing to change but the record of it.
      (if (and (null (boss-look boss)) (eq look :shield))
          (setf (boss-look boss) :shield)
          (apply-knight-look boss look)))))

(define-shader-entity fallen-shield (fx-sprite) ()
  (:documentation "The Black Knight's shield lying flat on the floor where it threw it. Not saved: its
look puts it down again after a load (APPLY-KNIGHT-LOOK)."))

(defmethod initialize-instance :after ((shield fallen-shield) &key (yaw 0.0))
  ;; Flat on the floor, face up, its length along YAW.
  (!qfrom-angle (orientation shield) +vx+ #.(float (- (/ pi 2)) 0f0))
  (nq* (orientation shield) (qfrom-angle +vy+ (float (- yaw) 0f0))))

;; Its own tick, not FX-SPRITE's: it lies still.
(define-handler (fallen-shield tick) ())

(defun drop-shield (boss)
  "Lay BOSS's shield flat on the floor at its left side, unless one lies there already."
  (let ((container (container boss)))
    (unless (block found
              (for:for ((entity over container))
                (when (typep entity 'fallen-shield) (return-from found T))))
      (let* ((loc (location boss))
             (yaw (facing boss))
             ;; Its left: a quarter turn back from its facing, (sin, -cos).
             (side (- yaw (/ pi 2)))
             (d (+ (body-radius boss) 0.6))
             (at (vec (+ (vx loc) (* d (sin side))) (vy loc) (- (vz loc) (* d (cos side))))))
        (setf (vy at) (+ 0.015 (floor-height-at at)))
        (enter (make-instance 'fallen-shield :animation (find-fx-animation 'knight-shield-fallen)
                                             :location at :yaw (+ yaw 0.4))
               container)))))

(defun preload-bare-knight (scene)
  "Load the Black Knight's look without its shield, which it takes on mid-fight."
  (preload (make-instance 'fallen-shield :animation (find-fx-animation 'knight-shield-fallen)) scene)
  (dolist (name '(knight-bare-walk knight-bare-attack knight-bare-hurt knight-bare-death knight-bare-charge knight-bare-roar))
    (preload (make-instance 'fx-sprite :animation (find-fx-animation name)) scene))
  (preload (make-instance 'billboard :texture (// 'hexmaw 'knight-bare-turnaround)
                                    :atlas (read-atlas "sprites/knight-bare/turnaround.lisp"))
           scene))

;; An ABILITY-USER is a caster by default; the knight closes in for every attack.
(defmethod ranged-p ((knight knight)) NIL)

(defun shield-charging-p (creature)
  "True while CREATURE is a knight running its shield charge."
  (and (typep creature 'knight) (eq (charge creature) :running) (not (dead creature))))

(defmethod charging-p ((knight knight))
  (and (shield-charging-p knight) (hunting-p knight)))

(defgeneric charge-damage (knight)
  (:documentation "The damage KNIGHT's charge does its target: a boss's more (boss.lisp).")
  (:method ((knight knight)) (roll *charge-damage*)))

(defgeneric charge-reel-time (knight cause)
  (:documentation "Seconds KNIGHT reels after its charge was stopped by CAUSE: :CRASH into a wall, or
the :SPEAR set against it. A boss's are shorter (boss.lisp).")
  (:method ((knight knight) cause)
    (ecase cause (:crash *charge-crash-reel*) (:spear *charge-spear-reel*))))

(defun charge-ready-p (knight)
  "True if KNIGHT may start a shield charge at what it hunts now."
  (let ((target (hunt-target knight)))
    (and target *nav-grid*
         (level-ability-p :shield-charge)
         (ready-p knight :shield-charge)
         (not (whirl knight))
         (target-live-p target)
         (not (target-swimming-p target))
         (<= *charge-min* (target-distance knight target) *charge-max*)
         (< (abs (- (vy (body-feet target)) (vy (location knight)))) *charge-rise*)
         ;; A raised shield draws the charge, but not the Black Knight's: a boss answers no
         ;; press (rule 5).
         (or (relentless-p knight)
             (and (not (typep knight 'boss)) (target-guarding-p target (location knight)))
             (< (random 100 *roll-random*) *charge-chance*))
         (clear-path-p (location knight) (body-feet target) (cast-height knight))
         ;; A run that reaches its target: the line to where the bodies meet, since its own body
         ;; may not fit where the target stands (against a wall).
         (let* ((*nav-hazards* :avoid)
                (*nav-bodies* NIL)
                (from (ground-point knight))
                (feet (body-feet target))
                (dx (- (vx feet) (vx from)))
                (dz (- (vz feet) (vz from)))
                (k (/ (+ (body-radius knight) (body-radius target)) (max 1f-3 (sqrt (+ (* dx dx) (* dz dz))))))
                (to (vec (- (vx feet) (* k dx)) (vy feet) (- (vz feet) (* k dz)))))
           (or (nav-line-clear-p from to (body-radius knight) (sprite-height knight) (step-height knight))
               (progn (charge-log knight "no straight run to the target") NIL))))))

(defun relentless-p (knight)
  "True if KNIGHT is the Black Knight with its shield cast aside: its charge is relentless."
  (and (typep knight 'boss) (has-power-p knight :cast-shield)))

(defmethod tell-label ((knight knight) (name (eql :shield-charge)) label)
  (if (relentless-p knight) "Relentless charge" label))

(defun turning-blow-ready-p (knight)
  "True if KNIGHT, the Black Knight, turns on a target that has kept at its back long enough."
  (and (typep knight 'boss)
       (<= *turning-crowd* (rear-crowd knight))
       (ready-p knight :turning-blow)))

(defun turning-p (knight)
  (and (eq (brain knight) :attacking) (current-ability knight)
       (eq :turning-blow (ability-name (current-ability knight)))))

(defun count-rear-crowd (knight dt)
  "Count the seconds KNIGHT's target keeps at its back within *TURNING-REACH*, falling as fast while
it doesn't."
  (let ((target (and (not (dead knight)) (hunting-p knight) (hunt-target knight))))
    (setf (rear-crowd knight)
          (if (and target (target-live-p target) (not (turning-p knight))
                   (target-within-p knight *turning-reach* target)
                   (< *turning-behind* (target-angle knight target)))
              (min (+ (rear-crowd knight) dt) (* 2 *turning-crowd*))
              (max 0.0 (- (rear-crowd knight) dt))))))

(defun turning-strike (knight)
  "The turning blow lands: its target, anywhere round it within reach, struck and thrown away."
  (let ((target (hunt-target knight))
        (loc (location knight)))
    (creature-noise knight :ram)
    (kick-dust loc (+ (body-radius knight) 0.8) 6 (container knight))
    (kick-camera-from loc 0.4 10.0)
    (when (and target (target-live-p target)
               (target-within-p knight *turning-hit-reach* target)
               (blow-clear-p knight target))
      (strike-target target (roll *turning-damage*) loc :shove *turning-shove* :lift *turning-lift*
                                                        :guard-break *turning-guard-break* :by knight))))

(defmethod release-attack ((knight knight))
  (if (turning-p knight)
      (progn (turning-strike knight)
             (setf (getf (cooldowns knight) :turning-blow) *turning-cooldown*))
      (call-next-method)))

;; It stands its ground and wheels round: no lunge, and a fast turn through the wind-up; a second run's
;; tell wheels round as fast.
(defmethod lunge-speed ((knight knight))
  (unless (turning-p knight) (call-next-method)))

(defmethod turn-speed :around ((knight knight))
  (if (or (turning-p knight) (and (charge-again knight) (eq (charge knight) :windup)))
      (max *turning-turn* (or (call-next-method) 0.0))
      (call-next-method)))

(defmethod special-attack ((knight knight))
  (cond ((turning-blow-ready-p knight)
         (setf (rear-crowd knight) 0.0)
         (v<- (power-point knight) (location knight))
         (start-ability knight :turning-blow)
         T)
        ((charge-ready-p knight) (start-charge knight))))

(defun start-charge (knight)
  "Start KNIGHT's shield charge: its tell, crouched behind its shield."
  (progn
    (setf (charge knight) :windup
          (charge-again knight) NIL
          (charge-stall knight) 0.0
          (charge-paw knight) 0.0
          (charge-bowled knight) ()
          ;; Broken off in the tell, it may try again a little later.
          (getf (cooldowns knight) :shield-charge) *charge-retry*)
    (charge-log knight "crouches to charge, ~,1f m off" (target-distance knight))
    (start-ability knight :shield-charge)
    T))

;; The turning blow's reach, ringed round it through the wind-up (omens.lisp).
(defmethod power-mark ((boss knight-boss) (name (eql :turning-blow)))
  (list :point (+ (body-radius boss) *turning-hit-reach*)))

(defun charge-missed (knight pause)
  "KNIGHT's run ended without striking its target. Relentless, it turns and runs once more; else it
stands PAUSE seconds."
  (let ((target (hunt-target knight)))
    (if (and (relentless-p knight) (not (charge-again knight)) target (target-live-p target))
        (progn
          (charge-log knight "misses, and turns to run again")
          (setf (charge knight) :windup
                (charge-again knight) T
                (charge-stall knight) 0.0
                (charge-paw knight) 0.0
                (charge-bowled knight) ()
                (attack-time knight) 0.0
                (attack-pending knight) T))
        (end-charge knight pause))))

(defmethod attack-step ((knight knight) dt)
  (if (eq :shield-charge (ability-name (current-ability knight)))
      (charge-step knight dt)
      (call-next-method)))

(defun end-charge (knight pause)
  "End KNIGHT's charge and stand PAUSE seconds (before the depth's :PAUSE). On ice the run's speed
carries on as its momentum, so it skids."
  (when (and (eq (charge knight) :running) (footing knight))
    (let ((kb (momentum knight))
          (speed (float *charge-speed* 0f0)))
      (setf (vx kb) (* speed (sin (charge-yaw knight)))
            (vz kb) (- (* speed (cos (charge-yaw knight)))))))
  (setf (charge knight) NIL
        (charge-bowled knight) ())
  (stop-walking knight (* pause (depth-scale :pause))))

(defun reel-from-charge (knight cause)
  "KNIGHT's charge was stopped hard by CAUSE (CHARGE-REEL-TIME): it reels, its guard down."
  (let ((time (charge-reel-time knight cause)))
    (end-charge knight 0.0)
    (setf (reel knight) (float time 0f0)
          (crash-pose knight) (float (min time *charge-crash-pose*) 0f0)
          (brace knight) 0.0)
    (stop-walking knight time)))

(defun launch-charge (knight)
  "The tell is over: KNIGHT runs the way it faces, to *CHARGE-OVERSHOOT* past where its target stands."
  (let* ((target (hunt-target knight))
         (yaw (facing knight))
         (along (if target
                    (let* ((loc (location knight))
                           (feet (body-feet target)))
                      (+ (* (- (vx feet) (vx loc)) (sin yaw)) (* (- (vz feet) (vz loc)) (- (cos yaw)))))
                    0.0)))
    (setf (charge knight) :running
          (attack-pending knight) NIL
          (charge-yaw knight) yaw
          (charge-paw knight) 0.0
          (charge-left knight) (float (min *charge-max-run* (+ (max 0.0 along) *charge-overshoot*)) 0f0)
          (getf (cooldowns knight) :shield-charge) (if (relentless-p knight)
                                                        *relentless-charge-cooldown*
                                                        (* *charge-cooldown* (depth-scale :cooldown))))
    (note-move-release knight)
    (charge-log knight "charges, ~,1f m to run" (charge-left knight))))

(defun steer-charge (knight target dt)
  "Turn KNIGHT's run toward TARGET by at most *CHARGE-TURN* radians a second."
  (let* ((loc (location knight))
         (feet (body-feet target))
         (to (atan2f (- (vx feet) (vx loc)) (- (vz loc) (vz feet))))
         (now (float (charge-yaw knight) 0f0))
         (diff (wrap-angle (- to now)))
         (most (float (* *charge-turn* dt) 0f0))
         (yaw (wrap-angle (+ now (max (- most) (min most diff))))))
    (setf (charge-yaw knight) yaw
          (facing knight) yaw)))

(defun charge-edge-ahead-p (knight fx fz)
  "True if just ahead of KNIGHT, running along FX FZ, is a liquid or a drop deeper than it steps."
  (let* ((loc (location knight))
         (out (+ (body-radius knight) 0.3))
         (x (+ (vx loc) (* out fx)))
         (z (+ (vz loc) (* out fz)))
         (floor (nav-floor-at x (+ (vy loc) (step-height knight)) z)))
    (if floor
        (or (< (+ floor (step-height knight)) (vy loc))
            (liquid-at x (+ floor 0.05) z)
            (liquid-at x (- floor 0.1) z))
        ;; No floor in a wall is the wall, which the run crashes into; no floor in the open, a hole.
        (not (solid-at (float x 0f0) (float (+ (vy loc) 1.0) 0f0) (float z 0f0))))))

(defun bowl-aside (knight body fx fz)
  "KNIGHT's charge meets BODY, not what it hunts: hurt a little and shoved off the line, mostly sideways."
  (push body (charge-bowled knight))
  (let* ((loc (location knight))
         (at (body-feet body))
         ;; Which side of the line BODY stands on: its right is (-FZ, FX).
         (side (if (< 0 (- (* (- (vz at) (vz loc)) fx) (* (- (vx at) (vx loc)) fz))) 1.0 -1.0))
         ;; Struck from a point ahead-and-across, so it is thrown to its side and a little on.
         (from (vec (- (vx at) (* 0.45 fx) (* side -1.0 fz)) (vy at) (- (vz at) (* 0.45 fz) (* side fx)))))
    (charge-log knight "bowls ~(~a~) aside" (type-of body))
    (creature-noise knight :ram 0.7)
    (strike-target body (roll *charge-bowl-damage*) from :shove *charge-bowl-speed* :lift 1.0 :by knight)))

(defun charge-strike (knight target fx fz)
  "KNIGHT's charge meets its TARGET: thrown down the line of the run."
  (let* ((feet (body-feet target))
         (from (vec (- (vx feet) fx) (vy feet) (- (vz feet) fz))))
    (creature-noise knight :ram)
    (shield-sparks knight 10)
    (let* ((damage (charge-damage knight))
           (blocked (strike-target target damage from :shove *charge-shove* :lift *charge-lift*
                                                      :guard-break *charge-guard-break* :by knight)))
      (charge-log knight "strikes ~(~a~) for ~d~:[~; on its shield~]" (type-of target) damage blocked))
    (end-charge knight *charge-recover*)))

(defun crash-charge (knight fx fz)
  "KNIGHT ran its shield into a wall: sparks and grit off it, the floor shakes, and it reels."
  (let* ((loc (location knight))
         (r (body-radius knight))
         (y (+ (vy loc) (* *shield-spark-height* (sprite-height knight)))))
    (charge-log knight "crashes into a wall")
    (multiple-value-bind (s hx hy hz nx ny nz) (wall-strike-point (vx loc) y (vz loc) fx 0.0 fz (+ r 0.6))
      (if s
          (wall-sparks hx hy hz nx ny nz fx 0.0 fz (solid-strike s) :sparks 18 :grit 10)
          (shield-sparks knight 14)))
    (creature-noise knight :crash)
    (kick-dust (vec (+ (vx loc) (* r fx)) (vy loc) (+ (vz loc) (* r fz))) 0.3 3 (container knight))
    (kick-camera-from loc *charge-camera-shake* *charge-shake-reach*)
    (hit-stop *charge-crash-hit-stop* knight)
    ;; Relentless, a wall doesn't stun it: it shakes it off and runs again.
    (if (relentless-p knight)
        (progn (setf (crash-pose knight) 0.25)
               (charge-missed knight *charge-recover*))
        (reel-from-charge knight :crash))
    ;; The Black Knight so stopped is well on its way to breaking (stagger.lisp).
    (add-stagger knight *charge-crash-stagger*)))

(defun charge-contact-p (knight target body-ahead fx fz step)
  "True if KNIGHT's run, STEP metres on along FX FZ, meets its TARGET: within reach in front, or the
body in its way."
  (or (eq body-ahead target)
      (and (target-within-p knight (+ *charge-reach* step) target)
           (let* ((loc (location knight))
                  (feet (body-feet target))
                  (dx (- (vx feet) (vx loc)))
                  (dz (- (vz feet) (vz loc)))
                  (d (sqrt (+ (* dx dx) (* dz dz)))))
             (or (< d 1f-3)
                 (< (acos (max -1.0 (min 1.0 (/ (+ (* dx fx) (* dz fz)) d)))) *charge-hit-arc*))))))

(defvar *scrape-point* (vec 0 0 0))
(defvar *scrape-direction* (vec 0 0 0))

(defun scrape-shield (knight fx fz dt)
  "Every *CHARGE-SCRAPE-INTERVAL* of the run, sparks and grit off the floor where KNIGHT's sprite
shows its shield dragging along it, in front of it a little to its left, fanned up and out (the run leaves them behind as a
trail, though they keep *CHARGE-SCRAPE-CARRY* of its speed): as many as the floor's surface throws (*WALL-STRIKE-KINDS*: none off ice, snow or wood, only grit)."
  (when (<= (decf (charge-paw knight) dt) 0)
    (setf (charge-paw knight) *charge-scrape-interval*)
    ;; The sprite is flat, facing the eye: the shield's foot is drawn where its offset from the
    ;; knight's centre lands in that plane, so the part of the offset along the line of sight is
    ;; dropped, and the sparks start a little in front of the plane.
    (let* ((loc (location knight))
           (eye (location *player*))
           (scale (size-scale knight))
           (ahead (* *charge-scrape-ahead* scale))
           (side (* *charge-scrape-side* scale))
           (ox (+ (* ahead fx) (* side fz)))
           (oz (- (* ahead fz) (* side fx)))
           (lx (- (vx eye) (vx loc)))
           (lz (- (vz eye) (vz loc)))
           (ll (max 1e-3 (sqrt (+ (* lx lx) (* lz lz)))))
           (lx (/ lx ll))
           (lz (/ lz ll))
           (along (- *charge-scrape-near* (+ (* ox lx) (* oz lz))))
           (x (float (+ (vx loc) ox (* along lx)) 0f0))
           (z (float (+ (vz loc) oz (* along lz)) 0f0))
           (y (float (vy loc) 0f0))
           (floor (solid-at x (- y 0.05) z)))
      (when floor
        (let* ((kind (rest (or (assoc (solid-strike floor) *wall-strike-kinds*)
                               (assoc :stone *wall-strike-kinds*))))
               (sparks (floor (+ (* *charge-scrape-sparks* (getf kind :sparks)) (random 1.0))))
               (grit (floor (+ (* *charge-scrape-grit* (getf kind :grit)) (random 1.0)))))
          (setf (scrape-volume knight) (if (< 0 (getf kind :sparks)) 1.0 *charge-scrape-soft*))
          (setf (vx *scrape-point*) x (vy *scrape-point*) (+ y 0.03) (vz *scrape-point*) z
                (vx *scrape-direction*) 0.0 (vy *scrape-direction*) 1.0 (vz *scrape-direction*) 0.0)
          (when (< 0 sparks)
            (let ((carry (* *charge-scrape-carry* *charge-speed*)))
              (spray-sparks *scrape-point* *scrape-direction* sparks
                            :speed *charge-scrape-speed* :spread *charge-scrape-spread*
                            :carry-x (* carry fx) :carry-z (* carry fz))))
          (when (< 0 grit)
            (spray-sparks *scrape-point* *scrape-direction* grit
                          :kind :grit :ramp (getf kind :grit-ramp))))))))

(defun run-charge (knight dt)
  (let* ((target (hunt-target knight))
         (target (and target (target-live-p target) target)))
    (when target
      (steer-charge knight target dt))
    (let* ((yaw (charge-yaw knight))
           (fx (sin yaw))
           (fz (- (cos yaw)))
           (step (* *charge-speed* dt))
           (loc (location knight))
           (r (float (body-radius knight) 0f0))
           (h (float (sprite-height knight) 0f0))
           (body (nth-value 1 (body-overlapping (+ (vx loc) (* (+ step 0.1) fx)) (+ (vy loc) 0.05)
                                                (+ (vz loc) (* (+ step 0.1) fz)) r (- h 0.05) knight))))
      (cond ((and target (charge-contact-p knight target body fx fz step))
             (charge-strike knight target fx fz))
            ((charge-edge-ahead-p knight fx fz)
             (charge-log knight "stops short of an edge")
             (charge-missed knight *charge-recover*))
            (T
             (when (and body (not (member body (charge-bowled knight))) (target-live-p body))
               (bowl-aside knight body fx fz))
             (let ((x0 (vx loc))
                   (z0 (vz loc)))
               (move-creature knight (* step fx) (* step fz) (step-height knight))
               (let ((moved (sqrt (+ (expt (- (vx loc) x0) 2) (expt (- (vz loc) z0) 2)))))
                 (incf (walk-distance knight) (* moved (/ (stride knight) *charge-stride*)))
                 (decf (charge-left knight) moved)
                 (cond ((and (< moved (* 0.5 step))
                             (solid-overlapping (+ (vx loc) (* (+ step 0.05) fx)) (+ (vy loc) (step-height knight))
                                                (+ (vz loc) (* (+ step 0.05) fz)) r (- h (step-height knight))))
                        (crash-charge knight fx fz))
                       ((< moved (* step 1/3))
                        (when (< *charge-stall-time* (incf (charge-stall knight) dt))
                          (charge-log knight "held up")
                          (charge-missed knight *charge-recover*)))
                       (T (setf (charge-stall knight) 0.0)
                          (scrape-shield knight fx fz dt)))
                 (when (and (eq (charge knight) :running) (<= (charge-left knight) 0))
                   (charge-log knight "runs out")
                   (charge-missed knight *charge-recover*)))))))))

(defun charge-step (knight dt)
  "Run DT seconds of KNIGHT's shield charge: the tell, then the run."
  (let ((time (incf (attack-time knight) dt)))
    (case (charge knight)
      (:windup
       (face-attack-target knight dt)
       (when (<= (decf (charge-paw knight) dt) 0)
         ;; It scrapes its feet, kicking up grit behind it.
         (setf (charge-paw knight) *charge-paw-interval*)
         (let ((loc (location knight))
               (yaw (facing knight))
               (back (* 0.4 (body-radius knight))))
           (kick-grit (- (vx loc) (* back (sin yaw))) (vy loc) (+ (vz loc) (* back (cos yaw))) 4)
           (creature-noise knight :step 0.6)))
       (when (<= *charge-windup* time)
         (launch-charge knight)))
      (:running (run-charge knight dt))
      ;; An attack with the charge's ability and no charge (a save from mid-switch): over.
      (T (end-charge knight 0.0)))))

;; The spear's counter on the run from behind or the side (spear.lisp): the charge is over.
(defmethod impale ((knight knight))
  (when (eq (charge knight) :running)
    (charge-log knight "impaled")
    (end-charge knight 0.0)))

;; A vortex took it (vortex.lisp).
(defmethod break-flight :after ((knight knight))
  (setf (charge knight) NIL
        (charge-bowled knight) ()))

;; The crash frame holds while it shows (CRASH-POSE), its reel's stagger after.
(defmethod flinch-p ((knight knight))
  (and (<= (crash-pose knight) 0) (call-next-method)))

(defun charge-frame (knight)
  "The charge strip's frame KNIGHT shows now, or NIL: 0 the crouch, 1 and 2 the run, 3 the crash."
  (cond ((dead knight) NIL)
        ((< 0 (crash-pose knight)) 3)
        ((not (and (eq (brain knight) :attacking)
                   (eq :shield-charge (ability-name (current-ability knight)))))
         NIL)
        ((eq (charge knight) :windup) 0)
        ((eq (charge knight) :running) (+ 1 (mod (floor (walk-distance knight) (stride-length knight)) 2)))))

(defmethod show-own-pose ((knight knight) squash)
  (let ((frame (charge-frame knight)))
    (if frame
        (progn (show-view-frame knight (charge-strip knight) frame squash) T)
        (call-next-method))))

(defmethod leave :after ((knight knight) container)
  (setf (scrape-sound knight) (stop-loop (scrape-sound knight))))

(define-handler (knight tick :after) (dt)
  (unless (frozen-p)
    (run-cooldowns knight dt)
    (when (typep knight 'boss)
      (count-rear-crowd knight dt))
    (setf (crash-pose knight) (max 0.0 (- (crash-pose knight) dt))
          (planted knight) (max 0.0 (- (planted knight) dt)))
    ;; Its shield's foot grates along the floor while it runs.
    (setf (scrape-sound knight)
          (hold-loop (scrape-sound knight)
                     (and (eq (charge knight) :running) (not (dead knight)) :shield-scrape)
                     (location knight) (scrape-volume knight)))
    ;; Back to the mace once an attack is over, so the next blow in reach is one; a charge
    ;; broken off (a flinch, a reel, its death) is forgotten.
    (unless (eq (brain knight) :attacking)
      (setf (current-ability knight) (first (abilities knight)))
      (when (charge knight)
        (setf (charge knight) NIL
              (charge-bowled knight) ())))))
