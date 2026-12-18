(in-package #:hexmaw)

;;; The ogre: big (2.7 m, a body 1 m out from its centre), slow, and the monster that
;;; pushes the player around. It fits the 3 m doorways and corridors but not narrow ones
;;; or tight stairs, so it is the creature that can't follow the player everywhere.
;;;
;;; From 4 to 12 m away it leaps (SPECIAL-ATTACK): PLAN-LEAP finds a cell its body fits
;;; under the player, and an arc to it that its body fits all the way, lowered under the
;;; ceiling (in a 4 m room its feet rise about 1.2 m; in a 3 m corridor there is no room
;;; to leap). It crouches for *LEAP-WINDUP*, the warning, then flies at where the player
;;; stood then. Landing, it QUAKEs: everything with its feet on the floor within
;;; *QUAKE-RADIUS*, the player and its own allies, is hurt and thrown back, less toward
;;; the rim; a player in the air is untouched. It then stands *LEAP-RECOVER*, the opening.
;;; Up close it slams its maul down: a hit throws the player back off their feet, and the
;;; impact shoves whatever stands beside it, hit or not.
;;;
;;; The flight runs in KEEP-HEIGHT, which runs every tick, so a hit (which stops a
;;; creature's thinking for its flinch) never leaves it hanging in the air.
;;;
;;; The leap itself belongs to LEAPER, a mixin, so that a boss (boss.lisp) of another kind
;;; can leap too; the ogre is a leaper that tries it whenever it can (SPECIAL-ATTACK). Its
;;; limits and timing are generics (LEAP-MIN-DISTANCE and the rest) whose defaults are the
;;; ogre's parameters below, and what a landing does is LEAP-LANDED, so the imp (imp.lisp)
;;; pounces with the same arc: shorter, lower and quicker, a claw at the end.

(defparameter *ogre-height* 2.7 "Ogre height in metres.")

(defparameter *leap-min* 4.0 "Least distance, in metres across, the ogre leaps.")
(defparameter *leap-max* 12.0 "Furthest it leaps.")
(defparameter *leap-max-rise* 2.5 "Highest, in metres, it leaps up onto.")
(defparameter *leap-max-drop* 6.0 "Lowest it leaps down to.")
(defparameter *leap-apex* 2.0 "Metres its feet rise above the higher end of a leap, where the ceiling allows.")
(defparameter *leap-min-apex* 0.5 "Lowest rise over the higher end it still leaps with.")
(defparameter *leap-headroom* 0.1 "Metres it keeps between its head and the ceiling in a leap.")
(defparameter *leap-gravity* 15.0 "Acceleration, in m/s², along a leap's arc and of a fall.")
(defparameter *leap-max-speed* 16.0 "Fastest, in m/s across, it flies: a low ceiling limits how far it leaps.")
(defparameter *leap-sample* 0.25 "Metres between the points of an arc that are checked against solids.")
(defparameter *leap-windup* 0.45 "Seconds it crouches before it leaps.")
(defparameter *leap-recover* 1.2 "Seconds it stands after landing.")
(defparameter *leap-cooldown* 6.0 "Seconds from one leap to the next.")
(defparameter *leap-hit-stop* 0.12 "Hit-stop on landing.")
(defparameter *quake-camera-shake* 1.0
  "Strength of the camera shake (KICK-CAMERA-FROM, player.lisp) a landing's quake gives the
player within 2 m of it, falling off to nothing *QUAKE-SHAKE-REACH* off.")
(defparameter *quake-shake-reach* 16.0)
(defparameter *slam-camera-shake* 0.7 "The same for the slam's impact, felt out to *SLAM-SHAKE-REACH*.")
(defparameter *slam-shake-reach* 10.0)
(defparameter *leap-debug* NIL "When true, log why each leap was refused.")

(defparameter *quake-radius* 3.5 "Metres from its centre that the landing's shockwave reaches.")
(defparameter *quake-reach-height* 0.4 "Metres above the floor feet can be and still be struck: a jump dodges it.")
(defparameter *quake-damage* '(10 18) "Damage at the centre of the shockwave, falling off to nothing at its rim.")
(defparameter *quake-shove* 9.0 "Speed in m/s the shockwave throws creatures at its centre, before their KNOCKBACK-SCALE.")
(defparameter *quake-player-shove* 9.0 "Speed in m/s it throws the player standing against it.")
(defparameter *quake-player-lift* 5.0 "Speed in m/s it throws the player standing against it up.")
(defparameter *quake-direct-hit* 1.5 "Damage factor when it lands on the player, or right against them.")
(defparameter *direct-hit-margin* 0.25 "Metres between the bodies that still count as landing on the player.")

(defparameter *slam-shove* 9.0 "Speed in m/s the slam throws the player it hits.")
(defparameter *slam-lift* 4.0 "Speed in m/s the slam throws the player up.")
(defparameter *slam-quake-radius* 1.5 "Metres from the maul's impact that the slam shoves.")
(defparameter *slam-quake-shove* 6.0 "Speed in m/s the impact shoves creatures, and the player it missed.")
(defparameter *slam-quake-lift* 2.0 "Speed in m/s the impact throws a missed player up.")
(defparameter *slam-impact* 1.5 "Metres in front of its centre that the maul lands.")

(defparameter *ogre-dust* 'ogre-dust
  "Effect animation of the dust kicked up where it lands and where the maul strikes, or NIL for none.")
(defparameter *ogre-dust-puffs* 8 "Puffs of dust round a landing.")

;; A burst of dust and grit, standing on the floor: 66 px cells, about 1 m.
(define-fx-animation ogre-dust "sprites/ogre/dust" :fps 14 :size (/ 66 64.0))

(defclass leaper ()
  ((leap-times :initform NIL :accessor leap-times
               :documentation "ATTACK-FRAME-TIMES' list for a leap, kept: asked every tick of one.")
   (leap-animation :initform NIL :reader leap-animation
                   :documentation "Crouch, airborne and landed frames, one sequence per view; NIL
for the first three frames of the attack animation.")
   ;; Which attack ATTACK-STEP runs: its usual one, or a leap PLAN-LEAP laid out.
   (attack-kind :initform :slam :accessor attack-kind)
   (leap-from :initform (vec 0 0 0) :reader leap-from)
   (leap-to :initform (vec 0 0 0) :reader leap-to)
   (leap-apex :initform 0.0 :accessor leap-apex
              :documentation "Height its feet reach at the top of the arc.")
   (leap-duration :initform 0.0 :accessor leap-duration)
   (leap-time :initform 0.0 :accessor leap-time)
   (airborne :initform NIL :accessor airborne
             :documentation "True while it flies a leap's arc.")
   (falling :initform NIL :accessor falling
            :documentation "True while it drops, a leap cut short by a wall or a body.")
   (fall-speed :initform 0.0 :accessor fall-speed)
   (impaled :initform NIL :accessor impaled
            :documentation "True while it drops out of a leap the spear's counter broke: it lands with no quake.")
   (recover :initform 0.0 :accessor recover
            :documentation "Seconds it still stands after landing.")
   (leap-cooldown :initform 0.0 :accessor leap-cooldown))
  (:documentation "A creature that leaps at the player and quakes the floor where it lands.
List it before CREATURE or a subclass in the superclasses."))

(define-shader-entity ogre (leaper creature) ())

;;; The Ogre Warlord's state of its own (its boss's :SUPERS): a target kept at its back in melee
;;; makes it wheel round. Its methods are with its phase two, below.

(define-shader-entity warlord-mixin ()
  ((rear-time :initform 0.0 :accessor rear-time
              :documentation "Seconds its target has kept at its back within *WARLORD-REAR-REACH*, falling as fast while it doesn't.")
   (wheel :initform 0.0 :accessor wheel
          :documentation "Seconds left of its wheel round, turning at *WARLORD-WHEEL-TURN*.")
   (bounding :initform NIL :accessor bounding
             :documentation "True while its leap is a bound, the second of two: it bounds no further.")
   (pound-time :initform 0.0 :accessor pound-time
               :documentation "Seconds its target has kept near it but out of its slam's reach (*POUND-NEAR*),
falling as fast while it doesn't.")
   (pound-cooldown :initform 0.0 :accessor pound-cooldown
                   :documentation "Seconds before it may pound the ground again.")
   (stalled :initform 0.0 :accessor stalled
            :documentation "Seconds it has stood hunting with no way to its target (APPROACH-POCKET).")))

(define-monster ogre
  ;; Sliced at 173 px tall, so its art pixels are the imp's size (64 per metre). The strips' cells
  ;; are measured against that standing height.
  :sprites ("ogre" :height *ogre-height* :px 173
            :strips (;; A heavy stride, four frames per view, 190 px cells for the rise on the passing
                     ;; frames. The frame follows the distance walked (STRIDE), so :FPS is unused.
                     (walk-animation "walk" :loop T :cell 190)
                     ;; Wind-up with the maul high overhead (274 px cells), swing, the maul in the
                     ;; floor (the blow lands), recover. The frames run on ATTACK-FRAME-TIMES.
                     (attack-animation "slam" :cell 274)
                     ;; Crouch, in the air with the maul raised, landed with it driven down: three
                     ;; frames per view, shown by the leap's state, not a clock. The airborne frame
                     ;; stands on its cell's ground line; the arc lifts the ogre itself.
                     (leap-animation "leap" :cell 207)
                     ;; The flinch: jolt, then stagger, two frames per view over *STAGGER-TIME*.
                     ;; Its boss's roar as it turns at half health (turn.lisp): front view only.
                     (NIL "roar" :cell 241)
                     (hurt-animation "hurt" :cell 180)
                     ;; It falls face down beside its maul, the corpse. Front view only.
                     (death-animation "death" :fps 9 :cell 172)))
  :stats (max-health 120
          ;; Its bulk shrugs off most blows, nearly as the knight's plate does.
          pain-chance 9
          stride 0.4
          body-radius 1.0
          ;; Its stride: the nav grid's tall clearance ignores what it steps over
          ;; (*NAV-TALL-LIFT*), which takes in two of a stair's steps under its bulk.
          step-height *nav-tall-lift*
          turn-speed 1.4
          knockback-scale 0.15
          attack-damage '(14 22)
          attack-reach 1.0
          attack-arc 0.9
          ;; Wind-up overhead, swing, the maul in the floor (the blow lands), recover.
          attack-frame-times '(0.5 0.12 0.2 0.45)
          attack-pause 0.7
          lunge-speed 2.5
          ;; The maul knocks a raised shield aside; its shockwave comes up through the floor,
          ;; under it (QUAKE).
          guard-break 1.2
          walk-speed 0.8
          chase-speed 2.0
          wander-radius 2.0
          gibs '((:flesh 0 0 1 1 2 3 4 5 5 6 6 7 7))
          gib-scale 1.8
          gib-overkill 0.12)
  ;; Its slam sounds where the maul lands (RELEASE-ATTACK), its landing as it quakes (LAND-LEAP).
  :sounds (:alert :ogre-alert :pain :ogre-pain :death :ogre-death :leap :ogre-leap :step :step-heavy)
  :gold 16
  :elite elite-ogre
  ;; Its announced moves, as a boss (omens.lisp): their labels and omens.
  :tells ((:leap "Leap" :move :area 0) (:pound "Ground pound" :move :area 0))
  :boss (ogre-boss :title "Ogre Warlord" :scale 1.3 :traits (:charger) :supers (warlord-mixin)
                   :kit (:roar (ogre-roar :front) :second (:fire-volley :summon) :phase-two :quake-line :room :channels :turn 2.4 :rear 1.25)
                   :names (("Gor" "Mag" "Hruk" "Brog" "Ur" "Dun") ("rak" "gul" "dosh" "nar" "gash" "mok"))))

;;; The Ogre Warlord's phase two (boss.lisp): a line of quakes from its maul toward where the player
;;; stood as it began, each ring marked through the wind-up. Step off the line.

(defparameter *quake-line-step* 2.2 "Metres between the quakes of an Ogre Warlord's quake line.")
(defparameter *quake-line-radius* 1.8 "Metres each quake of the line reaches.")
(defparameter *quake-line-reach* 16.0 "Metres from the Warlord the line runs at most.")
(defparameter *quake-line-past* 3.0 "Metres past where the player stood the line runs on.")
(defparameter *quake-line-delay* 0.12 "Seconds from one quake of the line to the next.")
(defparameter *quake-line-damage* '(12 18))

(define-boss-power :quake-line
  :label "Quake line" :cooldown 11.0 :frame-times '(0.45 0.65 0.2 0.5) :pause 1.0 :omen :move :area 1.5
  :deny '(:flyer :rooted)
  ;; Any distance: the Warlord is mostly close, and close by a sidestep still clears the line.
  :usable (lambda (boss) (and (boss-sees-target-p boss *quake-line-reach*)
                              (not (target-swimming-p (hunt-target boss)))))
  :start (lambda (boss) (begin-quake-line boss))
  :release (lambda (boss) (setf (power-run boss) 0.0) (line-quake boss 0)))

(defmethod power-mark ((boss ogre-boss) (name (eql :quake-line)))
  (list :line *quake-line-radius* *quake-line-step*))

;;; The Warlord doesn't swing blind. Its slam turns after what it hunts only through the wind-up's
;;; first frame, so begun with the player at its back it struck air, and a player who kept behind it
;;; was never hit. A slam starts only where that turn and the blow's arc can reach; from further
;;; round it stands *WARLORD-TURN-PAUSE* turning (standing, it faces its target at its TURN-SPEED).

(defparameter *warlord-turn-pause* 0.1 "Seconds the Warlord stands turning before it tries its slam again.")

(defmethod attack-step :around ((boss ogre-boss) dt)
  (let ((target (hunt-target boss)))
    (if (and target (eq (attack-kind boss) :slam) (null (boss-power boss))
             (eql (attack-time boss) 0.0)
             (< (+ (attack-arc boss) (* (or (turn-speed boss) 100.0) (first (attack-frame-times boss))))
                (target-angle boss target)))
        (stop-walking boss *warlord-turn-pause*)
        (call-next-method))))

;;; Its wheel round. It turns at its kit's :TURN, which a run round it outpaces; but kept at its back
;;; in melee for *WARLORD-WARY-TIME* it roars and wheels round at *WARLORD-WHEEL-TURN* for
;;; *WARLORD-WHEEL-TIME*. Not while it stands spent after a move: that opening is earned.

(defparameter *warlord-rear-reach* 2.5 "Metres between the bodies within which a target at its back counts.")
(defparameter *warlord-behind* 1.2 "Radians off the way it faces past which a target is at its back.")
(defparameter *warlord-wary-time* 5.0 "Seconds kept at its back before it wheels round.")
(defparameter *warlord-wheel-time* 1.5 "Seconds its wheel round lasts.")
(defparameter *warlord-wheel-turn* 6.0 "Radians a second it turns while it wheels round.")

(defmethod turn-speed :around ((boss warlord-mixin))
  (let ((speed (call-next-method)))
    (if (and (< 0 (wheel boss)) (<= (spent boss) 0))
        (max *warlord-wheel-turn* (or speed 0.0))
        speed)))

(defun count-warlord-rear (boss dt)
  "Count the seconds BOSS's target keeps at its back; at *WARLORD-WARY-TIME*, wheel round."
  (let ((target (and (not (dead boss)) (not (dormant-p boss)) (hunting-p boss) (hunt-target boss))))
    (setf (rear-time boss)
          (if (and target (target-live-p target) (<= (spent boss) 0) (<= (wheel boss) 0)
                   (target-within-p boss *warlord-rear-reach* target)
                   (< *warlord-behind* (target-angle boss target)))
              (+ (rear-time boss) dt)
              (max 0.0 (- (rear-time boss) dt))))
    (when (<= *warlord-wary-time* (rear-time boss))
      (setf (rear-time boss) 0.0
            (wheel boss) *warlord-wheel-time*)
      (creature-noise boss :alert)
      (kick-dust (location boss) (+ (body-radius boss) 0.4) 5 (container boss)))))

(define-handler (warlord-mixin tick :after) (dt)
  (unless (frozen-p)
    (setf (wheel warlord-mixin) (max 0.0 (- (wheel warlord-mixin) dt))
          (pound-cooldown warlord-mixin) (max 0.0 (- (pound-cooldown warlord-mixin) dt)))
    (count-warlord-rear warlord-mixin dt)
    (count-pound warlord-mixin dt)
    (approach-pocket warlord-mixin dt)))

(defmethod saved-slots append ((boss warlord-mixin))
  '(rear-time wheel bounding pound-time pound-cooldown stalled))

;;; A target where its body doesn't fit (a corner pocket behind a pillar) has no path to it, and a
;;; hunter with no path stands where it is: the Warlord stood at its spawn while the player threw Fire
;;; Bolts from a corner. Stood so for *STALL-TIME*, it walks to the cell its body fits nearest its
;;; target, within *STALL-SEARCH* cells, so its ground pound reaches in.

(defparameter *stall-time* 1.0 "Seconds it stands with no way to its target before it closes in.")
(defparameter *stall-search* 12 "Cells round its target it looks for one its body fits.")
(defparameter *stall-walk* 3.0 "Seconds it walks that way before it hunts afresh.")

(defun approach-pocket (boss dt)
  (let ((target (and (not (dead boss)) (not (dormant-p boss)) (hunting-p boss) (hunt-target boss))))
    (setf (stalled boss)
          (if (and target (target-live-p target) (eq (brain boss) :idle) (<= (spent boss) 0)
                   (not (target-within-p boss (attack-reach boss) target)))
              (+ (stalled boss) dt)
              0.0))
    (when (and *nav-grid* (<= *stall-time* (stalled boss)))
      (setf (stalled boss) 0.0)
      (let ((r (body-radius boss)) (h (sprite-height boss)))
        (multiple-value-bind (i j k) (nav-nearest-fitting (body-feet target) r h :search *stall-search*)
          (when i
            (let* ((goal (nav-point i j k))
                   (from (ground-point boss))
                   ;; Already there: it stands, and pounds.
                   (route (and (< 1.0 (sqrt (+ (expt (- (vx goal) (vx from)) 2) (expt (- (vz goal) (vz from)) 2))))
                               (nav-path-to from goal r h (step-height boss) :max-walk *chase-max-walk*))))
              (when route
                (setf (path boss) route
                      (brain boss) :walking
                      (replan-timer boss) *stall-walk*)))))))))

;;; Its ground pound, its own move (a Move): a player near it whom its slam can't reach while it
;;; stands, kept from it by a pillar (the lair's corner pockets, 1.5 m wide, where its body doesn't
;;; fit), for *POUND-WAIT* (falling as fast while it walks or attacks), and it heaves its maul up (its slam's strip, slower) and drives it
;;; into the floor: a quake round itself out to *POUND-RADIUS*, through pillars and walls, whole within
;;; *POUND-FULL* (it can't come nearer a pocket it doesn't fit: at 5.5 m and falling off from its body,
;;; it pounded a player in one and missed). No shield takes it; a jump clears it, as every quake.

(defparameter *pound-near* 7.5 "Metres from its middle within which a target its slam can't reach counts.")
(defparameter *pound-full* 6.5 "Metres round it the ground pound does all its damage.")
(defparameter *pound-damage* '(12 20) "The ground pound's damage, whole within *POUND-FULL*.")
(defparameter *pound-wait* 2.5 "Seconds a target keeps near it, out of reach, before it pounds the ground.")
(defparameter *pound-cooldown* 8.0 "Seconds from one ground pound to the next.")
(defparameter *pound-radius* 8.0 "Metres round it the ground pound's quake reaches.")
(defparameter *pound-frame-times* '(0.7 0.35 0.2 0.5)
  "Its slam's strip, slower: the maul heaved up, held, in the floor (the quake), recover.")

(defun count-pound (boss dt)
  "Count the seconds BOSS's target keeps near it out of its slam's reach; at *POUND-WAIT*, pound."
  (let ((target (and (not (dead boss)) (not (dormant-p boss)) (hunting-p boss) (hunt-target boss))))
    (setf (pound-time boss)
          ;; Only while it stands (with no way in, or turning): walking up to its target, it will slam.
          (if (and target (target-live-p target) (eq (brain boss) :idle)
                   (< (target-distance boss target) *pound-near*)
                   (not (target-within-p boss (attack-reach boss) target)))
              (+ (pound-time boss) dt)
              (max 0.0 (- (pound-time boss) dt))))
    (when (and target (<= *pound-wait* (pound-time boss)) (<= (pound-cooldown boss) 0)
               (not (eq (brain boss) :attacking)) (not (airborne boss)) (not (falling boss))
               (<= (reel boss) 0) (<= (stagger boss) 0)
               (special-ready-p boss :pound))
      (setf (pound-time boss) 0.0
            (pound-cooldown boss) *pound-cooldown*
            (attack-kind boss) :pound)
      (v<- (power-point boss) (location boss))
      (start-attack boss))))

(defmethod starting-move :around ((boss ogre-boss))
  (if (eq (attack-kind boss) :pound) :pound (call-next-method)))

(defmethod attack-frame-times :around ((boss ogre-boss))
  (if (and (eq (attack-kind boss) :pound) (null (boss-power boss))) *pound-frame-times* (call-next-method)))

(defmethod lunge-speed :around ((boss ogre-boss))
  (unless (eq (attack-kind boss) :pound) (call-next-method)))

(defmethod power-mark ((boss ogre-boss) (name (eql :pound)))
  (list :point *pound-radius*))

(defmethod release-attack :around ((boss ogre-boss))
  (if (and (eq (attack-kind boss) :pound) (null (boss-power boss)))
      (let ((at (location boss)))
        (note-move-release boss)
        (play-sound :ogre-land at)
        (let ((yaw (facing boss)))
          (floor-sparks (+ (vx at) (* *slam-impact* (sin yaw))) (vy at) (- (vz at) (* *slam-impact* (cos yaw))) 10))
        (quake boss at *pound-radius* *pound-damage* *quake-shove* *quake-player-shove* *quake-player-lift*
               :inner *pound-full*)
        (kick-dust at (* 0.6 *pound-radius*) *ogre-dust-puffs* (container boss))
        (kick-camera-from at *quake-camera-shake* *quake-shake-reach*)
        (hit-stop *leap-hit-stop* boss))
      (call-next-method)))

;; Its attack over, its next is a slam again unless a leap or a pound says otherwise.
(define-handler (ogre-boss tick :after) (dt)
  (declare (ignore dt))
  (when (and (eq (attack-kind ogre-boss) :pound) (not (eq (brain ogre-boss) :attacking)))
    (setf (attack-kind ogre-boss) :slam)))

;;; Its leap: as hard as its slam, wider, led, and bounding. The quake does the boss's melee scale of
;;; the ogre's, all of it within *WARLORD-QUAKE-INNER*; it aims again as it takes off, *WARLORD-LEAP-LEAD*
;;; of the player's velocity over the flight ahead (LEAP-LEAD, LAUNCH-LEAP), so a sidestep in the air
;;; still dodges it but a straight run away doesn't; and landing with its target still in a leap's
;;; reach it leaps again at once, once, with no window between (a bound).

(defparameter *warlord-quake-radius* 4.5 "Metres the Warlord's landing quake reaches.")
(defparameter *warlord-quake-inner* 2.0 "Metres from its centre the Warlord's landing quake does all its damage.")
(defparameter *warlord-quake-damage* '(15 27) "The Warlord's landing quake's damage at its middle.")
(defparameter *warlord-leap-lead* 0.5 "Share of the player's velocity over the flight the Warlord leads its leap by.")

(defmethod leap-quake-radius ((boss warlord-mixin)) *warlord-quake-radius*)
(defmethod leap-quake-inner ((boss warlord-mixin)) *warlord-quake-inner*)
(defmethod leap-quake-damage ((boss warlord-mixin)) *warlord-quake-damage*)
(defmethod leap-lead ((boss warlord-mixin)) *warlord-leap-lead*)
;; A player in a pocket its body doesn't fit (the lair's corners) is more than 2 m from any cell it
;; does: it lands at the pocket's mouth, its quake reaching in.
(defmethod leap-search ((boss warlord-mixin)) 8)

(defmethod leap-landed :after ((boss warlord-mixin))
  (let ((target (hunt-target boss)))
    (cond ((bounding boss)
           (setf (bounding boss) NIL))
          ((and target (target-live-p target) (not (impaled boss)) (not (dead boss))
                (<= (reel boss) 0) (<= (stagger boss) 0))
           ;; TRY-LEAP asks the cooldown its first leap set, which a bound skips.
           (setf (leap-cooldown boss) 0.0
                 (recover boss) 0.0)
           (if (try-leap boss)
               (setf (bounding boss) T)
               (setf (recover boss) (leap-recover-time boss)
                     (leap-cooldown boss) (* (leap-cooldown-time boss) (depth-scale :cooldown))))))))

(defun begin-quake-line (boss)
  "Aim BOSS's quake line: from in front of it, through where what it hunts stands, *QUAKE-LINE-PAST*
on, at most *QUAKE-LINE-REACH* from it."
  (let* ((target (hunt-target boss))
         (loc (location boss))
         (feet (body-feet target))
         (dx (- (vx feet) (vx loc))) (dz (- (vz feet) (vz loc)))
         (d (sqrt (+ (* dx dx) (* dz dz)))))
    (when (< 1f-3 d)
      (let* ((ux (/ dx d)) (uz (/ dz d))
             (start (+ (body-radius boss) 1.0))
             (end (min *quake-line-reach* (+ d *quake-line-past*))))
        (setf (power-run boss) -1.0)
        (v<- (power-from boss) (floor-under (vec (+ (vx loc) (* start ux)) (vy loc) (+ (vz loc) (* start uz)))))
        (v<- (power-point boss) (floor-under (vec (+ (vx loc) (* end ux)) (vy feet) (+ (vz loc) (* end uz)))))
        (start-power-attack boss :quake-line)
        T))))

(defmethod power-tick ((boss ogre-boss) dt)
  ;; The quakes of a released line, one every *QUAKE-LINE-DELAY*, out from the Warlord.
  (when (<= 0 (power-run boss))
    (let* ((count (line-mark-count boss *quake-line-radius* *quake-line-step*))
           (before (floor (power-run boss) *quake-line-delay*))
           (after (floor (incf (power-run boss) dt) *quake-line-delay*)))
      (loop for i from (1+ before) to (min (1- count) after)
            do (line-quake boss i))
      (when (<= (1- count) after)
        (setf (power-run boss) -1.0)))))

(defun line-quake (boss i)
  "The Ith quake of BOSS's quake line."
  (multiple-value-bind (x z) (line-mark-point boss i *quake-line-step*)
    (let ((at (vec x (floor-height-at (vec x (vy (power-from boss)) z)) z)))
      (play-sound :ogre-land at)
      (quake boss at *quake-line-radius* *quake-line-damage* *quake-shove* *quake-player-shove*
             *quake-player-lift* :inner 0.6)
      (kick-dust at (* 0.6 *quake-line-radius*) 3 (container boss))
      (floor-sparks x (vy at) z 4)
      (kick-camera-from at 0.6 12.0))))

;;; What a leaper's leap is like: the ogre's, unless its class says otherwise.

(defgeneric leap-min-distance (leaper) (:method ((leaper leaper)) *leap-min*))
(defgeneric leap-max-distance (leaper) (:method ((leaper leaper)) *leap-max*))
(defgeneric leap-max-rise (leaper) (:method ((leaper leaper)) *leap-max-rise*))
(defgeneric leap-max-drop (leaper) (:method ((leaper leaper)) *leap-max-drop*))
(defgeneric leap-rise (leaper)
  (:documentation "Metres its feet rise above the higher end of a leap, where the ceiling allows.")
  (:method ((leaper leaper)) *leap-apex*))
(defgeneric leap-min-rise (leaper) (:method ((leaper leaper)) *leap-min-apex*))
(defgeneric leap-max-speed (leaper) (:method ((leaper leaper)) *leap-max-speed*))
(defgeneric leap-gravity (leaper) (:method ((leaper leaper)) *leap-gravity*))
(defgeneric leap-windup (leaper) (:method ((leaper leaper)) *leap-windup*))
(defgeneric leap-recover-time (leaper) (:method ((leaper leaper)) *leap-recover*))
(defgeneric leap-cooldown-time (leaper) (:method ((leaper leaper)) *leap-cooldown*))
(defgeneric leap-quake-radius (leaper)
  (:documentation "Metres from its centre its landing's quake reaches.")
  (:method ((leaper leaper)) *quake-radius*))
(defgeneric leap-quake-damage (leaper)
  (:documentation "Its landing's quake's damage at its middle, falling off to nothing at the rim.")
  (:method ((leaper leaper)) *quake-damage*))
(defgeneric leap-quake-inner (leaper)
  (:documentation "Metres from its centre its landing's quake does all of its damage.")
  (:method ((leaper leaper)) (body-radius leaper)))
(defgeneric leap-search (leaper)
  (:documentation "Cells round its target it looks for a landing cell its body fits.")
  (:method ((leaper leaper)) 4))
(defgeneric leap-lead (leaper)
  (:documentation "Share of its target's velocity, over the flight, that it leads its leap by: it aims
again as it takes off. 0, by default, for none: it lands where the target stood as it crouched.")
  (:method ((leaper leaper)) 0.0))
(defgeneric leap-move-name (leaper)
  (:documentation "What its leap is called as a move (omens.lisp): the ogre's leap, the imp's pounce.")
  (:method ((leaper leaper)) :leap))

;; Its leap as a move (omens.lisp): the crouch is its wind-up, the take-off its release, and it is
;; under way until it lands.
(defmethod starting-move ((leaper leaper))
  (if (eq (attack-kind leaper) :leap) (leap-move-name leaper) (call-next-method)))

(defmethod move-windup ((leaper leaper) name)
  (if (eq name (leap-move-name leaper)) (leap-windup leaper) (call-next-method)))

(defmethod move-in-progress-p ((leaper leaper))
  (or (airborne leaper) (falling leaper) (call-next-method)))

(defmethod attack-frame-times ((leaper leaper))
  ;; A leap's only timed part is the crouch; the flight doesn't run on the attack's clock.
  (if (eq (attack-kind leaper) :leap)
      (let ((windup (leap-windup leaper))
            (times (leap-times leaper)))
        (if (and times (= windup (first times)))
            times
            (setf (leap-times leaper) (list windup 1000.0))))
      (call-next-method)))
(defmethod attack-animation ((leaper leaper))
  (if (eq (attack-kind leaper) :leap)
      (or (leap-animation leaper) (call-next-method))
      (call-next-method)))

(defvar *leaper* NIL "The leaper LEAP-LOG speaks of.")

(defun leap-log (format &rest args)
  (when *leap-debug*
    (v:info :hexmaw "~:(~a~): ~?" (if *leaper* (type-of *leaper*) "leaper") format args)))

(defun leap-refused (format &rest args)
  (leap-log "leap refused, ~?" format args)
  NIL)

(defvar *leap-peak* 0.0 "Highest its feet got in the last leap, for *LEAP-DEBUG*.")

;;; The arc. Its feet rise from LEAP-FROM to LEAP-APEX and fall to LEAP-TO under GRAVITY,
;;; the leaper's LEAP-GRAVITY, moving across at a steady speed.

(defun rise-time (from-y apex gravity)
  (sqrt (/ (* 2 (max 0.0 (- apex from-y))) gravity)))

(defun arc-time (from-y to-y apex gravity)
  (+ (rise-time from-y apex gravity) (rise-time to-y apex gravity)))

(defun arc-point (from to apex duration time gravity out)
  "Set OUT to where the arc from FROM to TO over APEX, DURATION long, is TIME seconds in."
  (let* ((k (if (< 0 duration) (min 1.0 (/ time duration)) 1.0))
         (up (rise-time (vy from) apex gravity))
         (d (- (min time duration) up)))
    (setf (vx out) (float (+ (vx from) (* k (- (vx to) (vx from)))) 0f0)
          (vy out) (float (- apex (* 0.5 gravity d d)) 0f0)
          (vz out) (float (+ (vz from) (* k (- (vz to) (vz from)))) 0f0))
    out))

(defun lowest-ceiling-along (from to y)
  "The lowest ceiling over the line FROM TO above height Y, or NIL under open sky."
  (let* ((dx (- (vx to) (vx from)))
         (dz (- (vz to) (vz from)))
         (steps (max 1 (ceiling (sqrt (+ (* dx dx) (* dz dz))) 0.5)))
         (lowest NIL))
    (loop for i from 0 to steps
          for k = (/ (float i 0f0) steps)
          for c = (ceiling-above (+ (vx from) (* k dx)) y (+ (vz from) (* k dz)))
          when (and c (or (null lowest) (< c lowest)))
            do (setf lowest c))
    lowest))

(defparameter *arc-body-margin* 0.1
  "Metres an arc that must miss bodies (ARC-CLEAR-P's BODIES) keeps from them.")

(defun arc-lift (leaper from to y)
  "Metres above its feet at height Y that LEAPER's body may ignore on its arc from FROM to TO: a
step's worth while its feet are within a step of either end's floor, falling to none a step above
both, so it takes off from a pit or lands in one as it would step out of it walking."
  (let ((step (float (step-height leaper) 0f0)))
    (max 0.0 (min step (- (+ (max (vy from) (vy to)) step) y)))))

(defun arc-clear-p (ogre from to apex duration &key bodies)
  "True if OGRE's body fits all along the arc. Bodies don't count (the landing throws them)
unless BODIES: then its body must also miss every other, the one it hunts too, by
*ARC-BODY-MARGIN*."
  (let* ((distance (sqrt (+ (expt (- (vx to) (vx from)) 2) (expt (- (vz to) (vz from)) 2))))
         (steps (max 2 (ceiling distance *leap-sample*)))
         (r (body-radius ogre))
         (h (sprite-height ogre))
         (p (vec 0 0 0)))
    ;; Both ends stand on a floor; the points between are in the air.
    (loop for i from 1 below steps
          do (arc-point from to apex duration (* duration (/ i steps)) (leap-gravity ogre) p)
             (unless (let ((lift (arc-lift ogre from to (vy p))))
                       (fits-at-p (vx p) (+ (vy p) lift) (vz p) r (- h lift)))
               (return (leap-refused "arc blocked at ~,2f ~,2f ~,2f" (vx p) (vy p) (vz p))))
             (when (and bodies
                        (body-overlapping (vx p) (- (vy p) *arc-body-margin*) (vz p)
                                          (float (+ r *arc-body-margin*) 0f0)
                                          (float (+ h *arc-body-margin* *arc-body-margin*) 0f0)
                                          ogre))
               (return (leap-refused "arc meets a body at ~,2f ~,2f ~,2f" (vx p) (vy p) (vz p))))
          finally (return T))))

(defun leap-apex-under (leaper from to rise)
  "Height LEAPER's feet reach over the arc from FROM to TO, RISE metres above the higher end,
lowered under the lowest ceiling along it; and the higher end's height."
  (let* ((top (max (vy from) (vy to)))
         (ceiling (lowest-ceiling-along from to top)))
    (values (if ceiling
                (min (+ top rise) (- ceiling (sprite-height leaper) *leap-headroom*))
                (+ top rise))
            top)))

(defun leap-lead-point (ogre target lead)
  "Where TARGET will be, LEAD of its velocity over a leap's flight from now: its feet if it isn't the
player, who alone keeps a velocity."
  (let ((feet (body-feet target)))
    (if (and (< 0 lead) (typep target 'player))
        (let* ((vel (velocity target))
               (flight (* 2 (sqrt (/ (* 2 (leap-rise ogre)) (leap-gravity ogre)))))
               (k (* lead flight)))
          (vec (+ (vx feet) (* k (vx vel))) (vy feet) (+ (vz feet) (* k (vz vel)))))
        feet)))

(defun plan-leap (ogre &key (lead 0.0))
  "Lay out a leap at what OGRE hunts, into LEAP-FROM, LEAP-TO, LEAP-APEX and LEAP-DURATION:
true if there is a landing cell and an arc OGRE's body fits. LEAD aims ahead of the target by that
share of its velocity over the flight (LEAP-LEAD-POINT)."
  (let* ((*leaper* ogre)
         (loc (ground-point ogre))
         (r (body-radius ogre))
         (h (sprite-height ogre))
         (target (hunt-target ogre))
         (feet (body-feet target))
         (aim (leap-lead-point ogre target lead)))
    (multiple-value-bind (i j k) (and *nav-grid* (nav-nearest-fitting aim r h :search (leap-search ogre)))
      (unless i
        (return-from plan-leap (leap-refused "no cell under the target fits")))
      (let* ((to (nav-point i j k))
             (distance (sqrt (+ (expt (- (vx to) (vx loc)) 2) (expt (- (vz to) (vz loc)) 2))))
             (rise (- (vy to) (vy loc))))
        (cond ((not (<= (leap-min-distance ogre) distance (leap-max-distance ogre)))
               (leap-refused "landing ~,1f m away" distance))
              ((< (leap-max-rise ogre) rise) (leap-refused "~,1f m up" rise))
              ((< (leap-max-drop ogre) (- rise)) (leap-refused "~,1f m down" (- rise)))
              ((not (clear-path-p (location ogre) feet (cast-height ogre)))
               (leap-refused "no line to the target"))
              (T
               (multiple-value-bind (apex top) (leap-apex-under ogre loc to (leap-rise ogre))
                 (let ((duration (arc-time (vy loc) (vy to) apex (leap-gravity ogre))))
                   (cond ((< apex (+ top (leap-min-rise ogre)))
                          (leap-refused "ceiling too low, apex ~,2f over ~,2f" apex top))
                         ((< (* (leap-max-speed ogre) duration) distance)
                          (leap-refused "~,1f m too far for a ~,2f s arc" distance duration))
                         ((arc-clear-p ogre loc to apex duration)
                          (v<- (leap-from ogre) loc)
                          (v<- (leap-to ogre) to)
                          (setf (leap-apex ogre) (float apex 0f0)
                                (leap-duration ogre) (float duration 0f0))
                          T))))))))))

(defun try-leap (leaper &key (plan #'plan-leap) (noise :leap)
                             (min (leap-min-distance leaper)) (max (+ (leap-max-distance leaper) 1.0)))
  "Start a leap if LEAPER may leap again, what it hunts is MIN to MAX metres across, and PLAN (a
function of LEAPER, by default PLAN-LEAP at what it hunts) lays one out: true if it did. Its NOISE
event sounds as it crouches."
  (when (and (<= (leap-cooldown leaper) 0) (not (airborne leaper)) (not (falling leaper))
             (special-ready-p leaper (leap-move-name leaper))
             (<= min (target-distance leaper) max)
             (funcall plan leaper))
    (setf (attack-kind leaper) :leap)
    (start-attack leaper)
    ;; As it crouches, not as it leaves: the roar is the warning.
    (creature-noise leaper noise)
    T))

(defmethod special-attack ((ogre ogre))
  (try-leap ogre))

;;; The attack.

(defun launch-leap (ogre)
  ;; A leaper that leads aims again as it takes off, ahead of where its target is going; if no arc
  ;; fits there, it keeps the leap it crouched for.
  (when (and (< 0 (leap-lead ogre)) (hunt-target ogre) (not (falling ogre)))
    (plan-leap ogre :lead (leap-lead ogre)))
  (let ((from (leap-from ogre))
        (to (leap-to ogre)))
    ;; It may have been shoved in the crouch: the arc leaves from where it is.
    (v<- from (location ogre))
    (setf (airborne ogre) T
          (leap-time ogre) 0.0
          (leap-cooldown ogre) (* (leap-cooldown-time ogre) (depth-scale :cooldown))
          (leap-duration ogre) (float (arc-time (vy from) (vy to) (leap-apex ogre) (leap-gravity ogre)) 0f0))
    (turn-to ogre (atan (- (vx to) (vx from)) (- (vz from) (vz to))) 100.0)
    (setf *leap-peak* (vy from))
    (note-move-release ogre)
    (let ((*leaper* ogre))
      (leap-log "leaps from ~,2f ~,2f ~,2f to ~,2f ~,2f ~,2f, apex ~,2f, ~,2f s"
                (vx from) (vy from) (vz from) (vx to) (vy to) (vz to) (leap-apex ogre) (leap-duration ogre)))))

(defmethod attack-step ((ogre leaper) dt)
  (if (eq (attack-kind ogre) :leap)
      (let ((to (leap-to ogre))
            (loc (location ogre)))
        (unless (airborne ogre)
          (turn-to ogre (atan (- (vx to) (vx loc)) (- (vz loc) (vz to))) dt)
          (when (<= (leap-windup ogre) (incf (attack-time ogre) dt))
            (launch-leap ogre))))
      (call-next-method)))

(defmethod release-attack ((ogre ogre))
  (let* ((loc (location ogre))
         (yaw (facing ogre))
         (impact (vec (+ (vx loc) (* *slam-impact* (sin yaw))) (vy loc)
                      (- (vz loc) (* *slam-impact* (cos yaw)))))
         (target (hunt-target ogre))
         (hit (and target
                   (target-within-p ogre (attack-reach ogre) target)
                   (< (target-angle ogre target) (attack-arc ogre))
                   (clear-path-p loc (body-feet target) 1.0))))
    (when hit
      (strike-target target (roll (attack-damage ogre)) loc :shove *slam-shove* :lift *slam-lift*
                     :guard-break (guard-break ogre) :by ogre))
    (play-sound :ogre-slam impact)
    (floor-sparks (vx impact) (vy impact) (vz impact))
    (kick-camera-from impact *slam-camera-shake* *slam-shake-reach*)
    ;; What the blow struck flies on its shove: the maul's impact shakes the rest.
    (quake ogre impact *slam-quake-radius* NIL *slam-quake-shove*
           (unless (and hit (eq target *player*)) *slam-quake-shove*) *slam-quake-lift*
           :spare (and hit target))
    (kick-dust impact 0.0 1 (container ogre))))

;;; The shockwave.

(defun quake (ogre centre radius damage shove player-shove player-lift &key (inner 0.0) spare)
  "Shake the floor at CENTRE out to RADIUS: everything but OGRE (and SPARE) with its feet on that
floor takes DAMAGE (a roll, NIL for none) and is thrown away at SHOVE m/s (the player at
PLAYER-SHOVE, NIL to leave them, and up at PLAYER-LIFT). All of it is full within INNER
of CENTRE (the ogre's own body, when it lands) and falls off to nothing at RADIUS. Windows
within RADIUS shatter (glass.lisp)."
  (strike-panes centre radius :quake T)
  (flet ((falloff (point margin)
           (let* ((dx (- (vx point) (vx centre)))
                  (dz (- (vz point) (vz centre)))
                  (d (- (sqrt (+ (* dx dx) (* dz dz))) margin)))
             (when (and (< d radius) (< (abs (- (vy point) (vy centre))) *quake-reach-height*))
               (min 1.0 (- 1.0 (/ (- d inner) (- radius inner))))))))
    (loop for c across *creatures*
          for f = (and (not (eq c ogre)) (not (eq c spare)) (not (dead c)) (falloff (location c) (body-radius c)))
          when f
            do (leap-log "quake hits ~a at ~,2f" (type-of c) f)
               (when damage
                 (let ((amount (round (* f (roll damage)))))
                   (when (<= 1 amount)
                     (hurt c amount :from centre :by ogre))))
               (let ((away (v- (location c) centre)))
                 (when (< (+ (expt (vx away) 2) (expt (vz away) 2)) 1f-4)
                   (setf (vx away) (sin (facing ogre)) (vz away) (- (cos (facing ogre)))))
                 (push-creature c away (* f shove))))
    (let ((f (and player-shove *player* (< 0 (health *player*))
                  (falloff (feet *player*) *player-radius*))))
      (when f
        (leap-log "quake hits the player at ~,2f" f)
        (let ((from (if (< (+ (expt (- (vx (feet *player*)) (vx centre)) 2)
                              (expt (- (vz (feet *player*)) (vz centre)) 2))
                           1f-4)
                        ;; Right under it: thrown the way it faces.
                        (vec (- (vx centre) (sin (facing ogre))) (vy centre) (+ (vz centre) (cos (facing ogre))))
                        centre)))
          (if damage
              (let ((direct (< (sqrt (+ (expt (- (vx (feet *player*)) (vx centre)) 2)
                                        (expt (- (vz (feet *player*)) (vz centre)) 2)))
                               (+ (body-radius ogre) *player-radius* *direct-hit-margin*))))
                (hurt-player *player* (max 1 (round (* f (if direct *quake-direct-hit* 1.0) (roll damage))))
                             from :shove (* f player-shove) :lift (* f player-lift) :unblockable T :by ogre))
              (shove-player *player* from (* f player-shove) (* f player-lift))))))))

(defun kick-dust (centre radius count container)
  "Puffs of dust round CENTRE, RADIUS out, if the ogre has a dust animation."
  (when *ogre-dust*
    (let ((turn (random (float (* 2 pi) 0f0))))
      (dotimes (k count)
        (let ((a (+ turn (* k (/ (* 2 pi) count)))))
          (spawn-standing-fx *ogre-dust* (+ (vx centre) (* radius (cos a))) (vy centre)
                             (+ (vz centre) (* radius (sin a))) container)
          (kick-grit (+ (vx centre) (* radius (cos a))) (vy centre) (+ (vz centre) (* radius (sin a)))))))))

(defgeneric leap-landed (leaper)
  (:documentation "LEAPER, alive, has just come down from a leap, or from a fall that cut one
short: the ogre's quake, by default.")
  (:method ((ogre leaper))
    (let ((at (location ogre)))
      (setf (recover ogre) (leap-recover-time ogre))
      (stop-walking ogre (leap-recover-time ogre))
      (play-sound :ogre-land at)
      ;; Its maul comes down in front of it.
      (let ((yaw (facing ogre)))
        (floor-sparks (+ (vx at) (* *slam-impact* (sin yaw))) (vy at) (- (vz at) (* *slam-impact* (cos yaw)))))
      ;; Brought down by the spear's counter, it lands in a heap: no quake.
      (unless (impaled ogre)
        (quake ogre at (leap-quake-radius ogre) (leap-quake-damage ogre) *quake-shove* *quake-player-shove*
               *quake-player-lift* :inner (leap-quake-inner ogre))
        (kick-camera-from at *quake-camera-shake* *quake-shake-reach*)
        (hit-stop *leap-hit-stop* ogre))
      (kick-dust at (* 0.6 (leap-quake-radius ogre)) *ogre-dust-puffs* (container ogre)))))

;; Off the ground, its leap; else whatever charge its kind has (the knight boss's shield charge).
(defmethod charging-p ((leaper leaper))
  (or (and (airborne leaper) (not (dead leaper)) (hunting-p leaper))
      (call-next-method)))

(defmethod impale ((leaper leaper))
  (if (airborne leaper)
      (setf (airborne leaper) NIL
            (falling leaper) T
            (fall-speed leaper) 0.0
            (impaled leaper) T)
      (call-next-method)))

(defun land-leap (ogre)
  (setf (airborne ogre) NIL
        (falling ogre) NIL
        (fall-speed ogre) 0.0
        (attack-kind ogre) :slam)
  (unless (dead ogre)
    (let ((at (location ogre))
          (*leaper* ogre))
      (leap-log "lands at ~,2f ~,2f ~,2f, its feet at most ~,2f up"
                (vx at) (vy at) (vz at) (- *leap-peak* (vy at))))
    (leap-landed ogre))
  (setf (impaled ogre) NIL))

(defvar *arc-point* (vec 0 0 0) "Where FLY-LEAP is on the arc this tick, reused.")

(defgeneric leap-passes-bodies-p (leaper)
  (:documentation "True if LEAPER's leap flies past bodies rather than being cut short by them:
one planned clear of them (the imp's flank leap), which they may have walked into since.")
  (:method ((leaper leaper)) NIL))

(defun fly-leap (ogre dt)
  "Move OGRE DT seconds along its leap's arc. A wall, ceiling or body in the way cuts
the leap short: it drops from there."
  (let* ((loc (location ogre))
         (p (arc-point (leap-from ogre) (leap-to ogre) (leap-apex ogre) (leap-duration ogre)
                       (incf (leap-time ogre) dt) (leap-gravity ogre) *arc-point*))
         (floor (and *nav-grid* (nav-floor-at (vx loc) (vy loc) (vz loc))))
         (y (if floor (max floor (vy p)) (vy p)))
         (lift (arc-lift ogre (leap-from ogre) (leap-to ogre) y)))
    (if (fits-at-p (vx loc) (+ y lift) (vz loc) (body-radius ogre) (- (sprite-height ogre) lift))
        (setf (vy loc) (float y 0f0)
              *leap-peak* (max *leap-peak* (vy loc)))
        (setf (falling ogre) T))
    (unless (falling ogre)
      (multiple-value-bind (x-blocked z-blocked)
          (let ((*ignore-bodies* (or *ignore-bodies* (leap-passes-bodies-p ogre))))
            (move-creature ogre (- (vx p) (vx loc)) (- (vz p) (vz loc)) (max 0.05 lift)))
        (when (or x-blocked z-blocked)
          (let ((*leaper* ogre))
            (leap-log "leap cut short at ~,2f ~,2f ~,2f" (vx loc) (vy loc) (vz loc)))
          (setf (falling ogre) T))))
    (cond ((falling ogre)
           (setf (airborne ogre) NIL))
          ((<= (leap-duration ogre) (leap-time ogre))
           (land-leap ogre)))))

(defun drop-ogre (ogre dt)
  "Drop OGRE under gravity onto the floor under it, and land there."
  (let* ((loc (location ogre))
         (floor (and *nav-grid* (nav-floor-at (vx loc) (vy loc) (vz loc)))))
    (if (and floor (< floor (vy loc)))
        (setf (vy loc) (float (max floor (- (vy loc) (* (incf (fall-speed ogre) (* (leap-gravity ogre) dt)) dt))) 0f0))
        (land-leap ogre))))

(defmethod break-flight ((ogre leaper))
  (setf (airborne ogre) NIL
        (falling ogre) NIL
        (fall-speed ogre) 0.0
        (recover ogre) 0.0
        (attack-kind ogre) :slam))

(defmethod keep-height ((ogre leaper) dt)
  (setf (leap-cooldown ogre) (max 0.0 (- (leap-cooldown ogre) dt))
        (recover ogre) (max 0.0 (- (recover ogre) dt)))
  (cond ((or (airborne ogre) (falling ogre))
         ;; The flight moves it: hold its thinking still, hit or not.
         (unless (dead ogre)
           (stop-walking ogre (max 0.1 (idle-timer ogre))))
         (if (airborne ogre) (fly-leap ogre dt) (drop-ogre ogre dt)))
        (T
         ;; A leap broken off in its crouch (a hit) is forgotten; the next attack is a slam.
         (unless (eq (brain ogre) :attacking)
           (setf (attack-kind ogre) :slam))
         (call-next-method))))

(defun leap-pose-animation (leaper)
  "The strip LEAPER's crouch, flight and landing are frames 0, 1 and 2 of."
  (or (leap-animation leaper) (slot-value leaper 'attack-animation)))

(defmethod show-own-pose ((ogre leaper) squash)
  (cond ((dead ogre) NIL)
        ((or (airborne ogre) (falling ogre))
         (show-view-frame ogre (leap-pose-animation ogre) 1 squash) T)
        ((< 0 (recover ogre))
         (show-view-frame ogre (leap-pose-animation ogre) 2 squash) T)
        (T (call-next-method))))

;; It sees down off a balcony's ledge, as far as it leaps down.
(defmethod sight-rise ((ogre ogre)) (+ *leap-max-drop* 0.5))
