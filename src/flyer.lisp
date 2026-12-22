(in-package #:hexmaw)

;;; Flyers: creatures that keep to the air. A flyer plans its moves on the nav grid like
;;; any creature, from the floor under it (GROUND-POINT), but hovers HOVER-HEIGHT above
;;; that floor, lower where the ceiling around it is (NAV-ROOM-AROUND), bobbing. Low
;;; solids pass under it.
;;;
;;; It hunts from out of reach (RANGED-P): it keeps KEEP-AWAY from the player and,
;;; within ATTACK-RANGE with a clear line, dives. The dive is the telegraph and the
;;; counterplay: it hangs, rising, for DIVE-WINDUP, then flies a straight line at the
;;; player's head as it was when the dive left, at DIVE-SPEED and DIVE-OVERSHOOT beyond,
;;; so a sidestep makes it miss. Its talons strike once if the player's body comes within
;;; ATTACK-REACH. A hit during the dive itself downs it: it drops to the floor for
;;; *DOWNED-TIME*, in reach of the sword. Dead, it falls.

(defparameter *hover-bob* 0.08 "Metres a hovering flyer bobs up and down.")
(defparameter *hover-bob-rate* 1.6 "Bobs per second.")
(defparameter *hover-headroom* 0.1 "Metres a flyer keeps between its top and the ceiling.")
(defparameter *hover-look-ahead* 1.25
  "Metres around it that a flyer keeps under the lowest ceiling of, so it ducks under a
lintel before it reaches it.")
(defparameter *flyer-sink-speed* 3.0 "Metres per second a flyer sinks to a lower hover.")
(defparameter *flyer-gravity* 12.0 "Acceleration, in m/s², of a dead or downed flyer's fall.")
(defparameter *downed-time* 1.5 "Seconds a flyer hit during its dive lies on the floor.")
(defparameter *crash-time* 0.15 "Seconds a downed flyer shows its crash on landing, before it lies sprawled.")
(defparameter *stir-time* 0.75 "Seconds before it gets up that a downed flyer lifts its head.")
(defparameter *push-time* 0.4 "Seconds before it gets up that a downed flyer pushes itself up on its wings.")
(defparameter *launch-time* 0.35 "Seconds a flyer shows its launch as it leaves the floor.")
(defparameter *dive-floor-margin* 0.15 "Least height above the floor a dive takes a flyer's feet.")
(defparameter *flyer-free-step* 3.0
  "Metres a hunting flyer with no way on the nav grid to its target flies straight at it, if
the air that way is clear: one on a cover block's top is on an island, since no cell beside the
block fits its body.")

(define-shader-entity flyer (creature)
  ((hover-height :initarg :hover-height :initform 2.0 :accessor hover-height
                 :documentation "Metres above the floor its feet keep, where the ceiling allows.")
   (climb-speed :initarg :climb-speed :initform 1.5 :accessor climb-speed
                :documentation "Metres per second it climbs back to its hover.")
   (dive-speed :initarg :dive-speed :initform 9.0 :accessor dive-speed :documentation "Metres per second.")
   (dive-windup :initarg :dive-windup :initform 0.5 :accessor dive-windup
                :documentation "Seconds it hangs before a dive: the warning.")
   (dive-rise :initarg :dive-rise :initform 0.4 :accessor dive-rise
              :documentation "Metres it rises during the wind-up.")
   (dive-overshoot :initarg :dive-overshoot :initform 1.5 :accessor dive-overshoot
                   :documentation "Metres a dive carries on past where it aimed.")
   (strike-height :initarg :strike-height :initform 1.1 :accessor strike-height
                  :documentation "Height above the player's feet that a dive aims its feet at.")
   (dive-direction :initform (vec 0 0 0) :reader dive-direction :documentation "Unit vector of the dive.")
   (dive-left :initform NIL :accessor dive-left
              :documentation "Metres of dive still to fly, or NIL when not diving.")
   (downed :initform 0.0 :accessor downed :documentation "Seconds left on the floor after a hit in its dive.")
   (landed :initform NIL :accessor landed :documentation "True once a downed flyer has hit the floor.")
   (launching :initform 0.0 :accessor launching :documentation "Seconds left of its launch off the floor.")
   (landed-dead :initform NIL :accessor landed-dead
                :documentation "Seconds into its death that it hit the floor, or NIL while it falls (or lives).")
   (fall-speed :initform 0.0 :accessor fall-speed :documentation "Metres per second it falls, dead or downed.")
   (bob-phase :initform (random (float (* 2 pi) 0f0)) :accessor bob-phase
              :documentation "Where it is in its bob, 0 to 2 pi; the wingbeat follows it.")
   (flap-animation :initarg :flap-animation :initform NIL :accessor flap-animation
                   :documentation "Frame animation of the wingbeat, four frames per view like
WALK-ANIMATION (top, downstroke, bottom, upstroke), one beat per bob; NIL to hover in the
standing pose.")
   (dive-animation :initarg :dive-animation :initform NIL :accessor dive-animation
                   :documentation "Frame animation of the dive, two frames per view: the wind-up,
then the dive itself; NIL to dive in the standing pose.")
   (downed-animation :initarg :downed-animation :initform NIL :accessor downed-animation
                     :documentation "Frame animation of being knocked down, seen from the front
whatever the view, like a death: tumbling, crash, sprawled, stirring, pushing up, launching.
NIL to fall and lie in the standing pose.")))

(defun downed-frame (flyer)
  "The frame of the downed animation FLYER shows now."
  (let ((left (downed flyer)))
    (cond ((< 0 (launching flyer)) 5)
          ((not (landed flyer)) 0)
          ((< (- *downed-time* left) *crash-time*) 1)
          ((< left *push-time*) 4)
          ((< left *stir-time*) 3)
          (T 2))))

(defun dead-frame (flyer)
  "The frame of the downed animation a dead FLYER shows: tumbling as it falls, the crash
as it lands, then sprawled, its head down, for the corpse."
  (let ((at (landed-dead flyer)))
    (cond ((null at) 0)
          ((< (- (dead flyer) at) *crash-time*) 1)
          (T 2))))

;; A hit in its dive always breaks it off, and KEEP-HEIGHT downs it.
(defmethod always-pained-p ((flyer flyer))
  (and (dive-left flyer) T))

;; Its flinch is a mid-air one; on the floor it squashes its knockdown pose instead.
(defmethod flinch-p ((flyer flyer))
  (and (<= (downed flyer) 0) (<= (launching flyer) 0)))

(defmethod show-own-pose ((flyer flyer) squash)
  (cond ((dead flyer)
         ;; It dies the way it is knocked down, and stays down.
         (when (downed-animation flyer)
           (show-front-frame flyer (downed-animation flyer) (dead-frame flyer) squash)
           T))
        ((or (< 0 (downed flyer)) (< 0 (launching flyer)))
         (when (downed-animation flyer)
           (show-front-frame flyer (downed-animation flyer) (downed-frame flyer) squash)
           T))
        ((eq (brain flyer) :attacking)
         (when (dive-animation flyer)
           (show-view-frame flyer (dive-animation flyer) (if (dive-left flyer) 1 0) squash)
           T))
        ((flap-animation flyer)
         ;; The bottom of the stroke, frame 2, where the bob is highest (a quarter turn in).
         (show-view-frame flyer (flap-animation flyer)
                          (mod (1+ (floor (+ (bob-phase flyer) #.(float (/ pi 4) 0f0)) #.(float (/ pi 2) 0f0))) 4)
                          squash)
         T)))

(defmethod ranged-p ((flyer flyer)) T)

(defun fly-straight (flyer)
  "Set FLYER flying up to *FLYER-FREE-STEP* straight toward its target, stopping KEEP-AWAY short,
at the height it is at, if its body fits all the way and there is floor under the end. True if it set off."
  (let* ((loc (location flyer))
         (feet (body-feet (hunt-target flyer)))
         (dx (- (vx feet) (vx loc)))
         (dz (- (vz feet) (vz loc)))
         (distance (sqrt (+ (* dx dx) (* dz dz))))
         (reach (min *flyer-free-step* (- distance (keep-away flyer))))
         (r (body-radius flyer))
         (h (sprite-height flyer)))
    (when (and (< 0.5 reach) *nav-grid*)
      (let ((fx (/ dx distance)) (fz (/ dz distance)))
        (when (and (loop for k from 0.25 to reach by 0.25
                         always (fits-at-p (+ (vx loc) (* fx k)) (vy loc) (+ (vz loc) (* fz k)) r h))
                   (nav-floor-at (+ (vx loc) (* fx reach)) (vy loc) (+ (vz loc) (* fz reach))))
          (setf (path flyer) (list (vec (+ (vx loc) (* fx reach)) (vy loc) (+ (vz loc) (* fz reach))))
                (brain flyer) :walking
                (replan-timer flyer) *chase-replan*)
          T)))))

;; A chase that found no way leaves it standing: a flyer flies over what stops a walker.
(defmethod hunt-from-range :after ((flyer flyer))
  (when (and (eq (brain flyer) :idle) (null (path flyer)) (hunting-p flyer)
             (<= (attack-range flyer) (target-distance flyer)))
    (fly-straight flyer)))

(defmethod charging-p ((flyer flyer))
  (and (dive-left flyer) (not (dead flyer)) (hunting-p flyer)))

(defmethod move-lift ((flyer flyer)) 0.05)
;; It hovers over lava and water: its paths treat lava as any floor, and pass over water.
(defmethod nav-hazards ((flyer flyer)) :ignore)
(defmethod floats-p ((flyer flyer)) NIL)
;; In the air it drifts any way it likes, whichever way it faces.
(defmethod walk-share ((flyer flyer) yaw distance) (declare (ignore yaw distance)) 1.0)

(defun lift-flyer (flyer dy)
  "Move FLYER up by DY metres (down if negative) if its body fits there, or up whatever is
there while its body is already in a solid, so one caught in a ledge rises out of it. Returns T
if it moved."
  (let* ((loc (location flyer))
         (y (+ (vy loc) dy))
         (r (body-radius flyer))
         (h (sprite-height flyer)))
    (when (or (fits-at-p (vx loc) y (vz loc) r h)
              (and (< 0 dy) (not (fits-at-p (vx loc) (vy loc) (vz loc) r h))))
      (setf (vy loc) (float y 0f0))
      T)))

(defun hover-y (flyer)
  "The height FLYER's feet hover at where it is, bob included, or NIL over no floor."
  (let ((loc (location flyer)))
    (multiple-value-bind (floor ceiling)
        (and *nav-grid* (nav-room-around (vx loc) (vy loc) (vz loc) *hover-look-ahead* (step-height flyer)))
      (when floor
        (max floor (min (+ (hover-floor flyer floor) (hover-height flyer) (* *hover-bob* (sin (bob-phase flyer))))
                        (- ceiling (sprite-height flyer) *hover-headroom*)))))))

(defun fall (flyer dt)
  "Drop FLYER under gravity onto the floor under it, or onto a ledge its body comes down on
though its centre is past the edge (the floor under a point is the nav grid's, which a ledge
overhung by the body isn't, so it fell into the ledge and stayed there). Returns T once it lies there."
  (let* ((loc (location flyer))
         (floor (and *nav-grid* (nav-floor-at (vx loc) (vy loc) (vz loc)))))
    (cond ((and floor (< floor (vy loc)))
           (let* ((r (body-radius flyer))
                  (h (sprite-height flyer))
                  (y (max floor (- (vy loc) (* (incf (fall-speed flyer) (* *flyer-gravity* dt)) dt))))
                  ;; One already in a solid (a wall it was thrown into) falls as before.
                  (s (and (fits-at-p (vx loc) (vy loc) (vz loc) r h)
                          (solid-overlapping (vx loc) y (vz loc) r h))))
             ;; Something under the body: stand on its top if that is free, else stay.
             (when s
               (setf y (if (and (<= (aref s 4) (vy loc))
                                (fits-at-p (vx loc) (aref s 4) (vz loc) r h))
                           (aref s 4)
                           (vy loc))))
             (cond ((and s (= y (vy loc)))
                    (setf (fall-speed flyer) 0.0)
                    T)
                   (T
                    (setf (vy loc) (float y 0f0))
                    (and s (progn (setf (fall-speed flyer) 0.0) T))))))
          (T
           (setf (fall-speed flyer) 0.0)
           T))))

(defun lie-downed (flyer dt)
  "Fall, then lie on the floor for *DOWNED-TIME*, doing nothing. Getting up, it stands
while it climbs back to its hover, so it never dives from the floor."
  ;; Hold it still: a hit while it lies there must not set it hunting.
  (stop-walking flyer (max (idle-timer flyer) 0.1))
  (let ((was (landed flyer)))
    (when (and (setf (landed flyer) (fall flyer dt)) (not was))
      (creature-noise flyer :crash)))
  (when (and (landed flyer) (<= (decf (downed flyer) dt) 0))
    (setf (downed flyer) 0.0
          (launching flyer) *launch-time*)
    (stop-walking flyer (/ (hover-height flyer) (climb-speed flyer)))))

(defmethod break-flight ((flyer flyer))
  (setf (dive-left flyer) NIL
        (downed flyer) 0.0
        (landed flyer) NIL
        (launching flyer) 0.0
        (fall-speed flyer) 0.0))

;; Thrown to the floor, it lies there as if downed in its dive.
(defmethod land-thrown ((flyer flyer))
  (setf (downed flyer) *downed-time*
        (landed flyer) NIL)
  (stop-walking flyer *downed-time*))

(defgeneric dive-broken (flyer)
  (:documentation "A hit broke off FLYER's dive: it is downed (the Harpy Queen pulls up instead).")
  (:method ((flyer flyer))
    (setf (downed flyer) *downed-time*
          (landed flyer) NIL)))

(defgeneric hover-floor (flyer floor)
  (:documentation "The floor FLYER hovers over, FLOOR being the one under it (the Harpy Queen rises
level with a target on a ledge).")
  (:method ((flyer flyer) floor) floor))

(defmethod keep-height ((flyer flyer) dt)
  ;; A dive broken off by a hit (HURT stops it) downs the flyer.
  (when (and (dive-left flyer) (not (eq (brain flyer) :attacking)))
    (setf (dive-left flyer) NIL)
    (unless (dead flyer)
      (dive-broken flyer)))
  (setf (launching flyer) (max 0.0 (- (launching flyer) dt)))
  (unless (dead flyer)
    (setf (landed-dead flyer) NIL))
  (cond ((dead flyer)
         (setf (downed flyer) 0.0
               (launching flyer) 0.0)
         (when (and (fall flyer dt) (null (landed-dead flyer)))
           (setf (landed-dead flyer) (dead flyer))
           (creature-noise flyer :crash)))
        ((< 0 (downed flyer))
         (lie-downed flyer dt))
        ;; The dive moves it.
        ((eq (brain flyer) :attacking))
        (T
         (setf (fall-speed flyer) 0.0)
         (let ((old (bob-phase flyer)))
           ;; In single floats: the double PI left a boxed double in the slot every tick.
           (setf (bob-phase flyer) (mod (+ (float old 0f0) (* (float dt 0f0) #.(float (* 2 pi) 0f0)
                                                              (float *hover-bob-rate* 0f0)))
                                        #.(float (* 2 pi) 0f0)))
           ;; The downstroke starts (SHOW-OWN-POSE's frame 1) as the phase passes 7/4 pi.
           (when (and (< old #.(float (* 7/4 pi) 0f0)) (or (<= #.(float (* 7/4 pi) 0f0) (bob-phase flyer))
                                                             (< (bob-phase flyer) old)))
             (creature-noise flyer :flap)))
         (let ((y (hover-y flyer))
               (loc (location flyer)))
           (cond ((not (fits-at-p (vx loc) (vy loc) (vz loc) (body-radius flyer) (sprite-height flyer)))
                  ;; Caught in a solid (thrown into a ledge, or a save from before FALL landed on
                  ;; ledges): climb straight out, since no walk leaves one.
                  (lift-flyer flyer (* (climb-speed flyer) dt)))
                 (y
                  (lift-flyer flyer (max (- (* *flyer-sink-speed* dt))
                                         (min (* (climb-speed flyer) dt) (- y (vy loc)))))))))))

(defun aim-dive (flyer)
  "Point FLYER's dive at the head of what it hunts as it is now (STRIKE-HEIGHT up, or the chest
of something shorter)."
  (let* ((loc (location flyer))
         (target (hunt-target flyer))
         (feet (body-feet target))
         (dir (dive-direction flyer)))
    (setf (vx dir) (- (vx feet) (vx loc))
          (vy dir) (- (+ (vy feet) (min (strike-height flyer) (aim-height target))) (vy loc))
          (vz dir) (- (vz feet) (vz loc)))
    (let ((length (vlength dir)))
      (cond ((< length 1f-3)
             (setf (vx dir) 0.0 (vy dir) -1.0 (vz dir) 0.0
                   (dive-left flyer) 0.0))
            (T
             (nv/ dir length)
             (setf (dive-left flyer) (+ length (dive-overshoot flyer))))))
    (face-target flyer)
    (note-move-release flyer)
    (creature-noise flyer :dive)))

(defun end-dive (flyer)
  (setf (dive-left flyer) NIL)
  (unless (chain-dive flyer)
    (stop-walking flyer (attack-pause flyer))))

(defun fly-dive (flyer dt)
  "Fly DT seconds of the dive, striking what it hunts if that is in reach. It ends at its
length, against a wall or a body, or on the strike."
  (let* ((loc (location flyer))
         (dir (dive-direction flyer))
         (step (min (dive-left flyer) (* (dive-speed flyer) dt)))
         (floor (and *nav-grid* (nav-floor-at (vx loc) (vy loc) (vz loc)))))
    (decf (dive-left flyer) step)
    (multiple-value-bind (x-blocked z-blocked)
        (move-creature flyer (* step (vx dir)) (* step (vz dir)) (move-lift flyer))
      ;; Down the line, but skimming the floor rather than going into it.
      (lift-flyer flyer (if floor
                            (max (* step (vy dir)) (- (+ floor *dive-floor-margin*) (vy loc)))
                            (* step (vy dir))))
      (cond ((let ((target (hunt-target flyer)))
               (and target (not (dive-veering-p flyer)) (target-within-p flyer (attack-reach flyer) target)))
             (strike-target (hunt-target flyer) (roll (attack-damage flyer)) loc :by flyer)
             (dive-struck flyer))
            ((or x-blocked z-blocked (<= (dive-left flyer) 0))
             (end-dive flyer))))))

;; Its dive as a move (omens.lisp): the hang is its wind-up, the dive's start its release.
(defmethod starting-move ((flyer flyer)) :dive)

(defmethod move-windup ((flyer flyer) name)
  (if (member name '(:dive :flurry)) (hang-time flyer) (call-next-method)))

(defgeneric hang-time (flyer)
  (:documentation "Seconds FLYER hangs before this dive (the Harpy Queen's flurry has its own).")
  (:method ((flyer flyer)) (dive-windup flyer)))

(defgeneric dive-struck (flyer)
  (:documentation "FLYER's dive has struck its target: it ends (the Harpy Queen's flurry veers off).")
  (:method ((flyer flyer)) (end-dive flyer)))

(defgeneric dive-veering-p (flyer)
  (:documentation "True while FLYER's dive, having struck, carries on off to the side, striking no more.")
  (:method ((flyer flyer)) NIL))

(defgeneric chain-dive (flyer)
  (:documentation "FLYER's dive has ended: true if it goes straight into another (a flurry's), else
it stands its ATTACK-PAUSE.")
  (:method ((flyer flyer)) NIL))

(defmethod attack-step ((flyer flyer) dt)
  (cond ((< (incf (attack-time flyer) dt) (hang-time flyer))
         ;; The warning: it hangs, rising, turned to follow the player.
         (face-target flyer dt)
         (lift-flyer flyer (* dt (/ (dive-rise flyer) (hang-time flyer)))))
        (T
         (unless (dive-left flyer)
           (aim-dive flyer))
         (fly-dive flyer dt))))

;;; The harpy: a winged hag that circles under the ceiling, out of sword reach in a hall,
;;; and dives at the player's head with its talons.

(defparameter *harpy-height* 1.8 "Harpy height in metres, raised wingtips to talons.")

(define-shader-entity queen-mixin ()
  ((flurry :initform NIL :accessor flurry
           :documentation "True while the Harpy Queen's dive flurry runs.")
   (flurry-left :initform 0 :accessor flurry-left :documentation "Dives of it still to come after this one.")
   (flurry-veer :initform NIL :accessor flurry-veer
                :documentation "True while a dive of it that struck veers off to the side.")
   (flurry-timer :initform 6.0 :accessor flurry-timer
                 :documentation "Seconds of the fight until she may flurry (again); the first 6 s in."))
  (:documentation "The Harpy Queen's own state (flyer.lisp)."))

(define-shader-entity harpy (flyer) ())

(define-monster harpy
  ;; Sliced at 116 px tall, so its art pixels are the imp's size (96 px for 1.5 m).
  :sprites ("harpy" :height *harpy-height* :px 116
            :strips (;; The wind-up (rearing back, wings spread high, talons raised) and the dive
                     ;; itself (head low, wings swept back, talons reaching ahead), two frames per
                     ;; view. Its cells are 110 px tall, at the turnaround's scale.
                     (dive-animation "dive" :cell 110)
                     ;; The wingbeat: top (the turnaround's pose), downstroke, bottom, upstroke, four
                     ;; frames per view, one beat per bob, so :FPS is unused. Its cells are 116 px
                     ;; tall like the turnaround's, and 174 wide for the spread wings.
                     (flap-animation "flap" :loop T)
                     ;; Knocked out of its dive: tumbling, crash, sprawled, stirring (head up),
                     ;; pushing up on its wings, launching; front view only, timed by DOWNED-FRAME,
                     ;; so :FPS is unused. Its cells are 100 px tall, at the turnaround's scale.
                     (downed-animation "downed" :cell 100)
                     ;; The flinch in mid-air: jolt (snapped back, screeching, talons clenched), then
                     ;; stagger (sagging, a wing drooping), two frames per view over *STAGGER-TIME*.
                     ;; Its cells are 108 px tall, at the turnaround's scale.
                     ;; Its boss's roar as it turns at half health (turn.lisp): front view only.
                     (NIL "roar" :cell 118)
                     (hurt-animation "hurt" :cell 108)))
  :stats (max-health 20
          pain-chance 25
          ;; It paths onto the platform and up the stairs; flying, it clears both.
          step-height 1.3
          attack-damage '(5 9)
          attack-reach 0.3
          attack-range 6.0
          keep-away 2.5
          attack-pause 0.7
          walk-speed 1.6
          chase-speed 3.0
          wander-radius 5.0
          gibs '((:flesh 0 0 1 2 4 5 6 7 7))
          gib-scale 1.1)
  :sounds (:alert :harpy-alert :pain :harpy-pain :death :harpy-death
           :flap :harpy-flap :dive :harpy-dive :crash :harpy-crash)
  :gold 7
  :elite elite-harpy
  ;; Its announced moves, as a boss (omens.lisp): their labels and omens.
  :tells ((:dive "Dive" :move) (:flurry "Dive flurry" :move))
  :boss (harpy-boss :title "Harpy Queen" :scale 1.7 :traits (:flyer) :strip harpy-flap :supers (queen-mixin)
                    :kit (:arena "arena-nest" :roar (harpy-roar :front) :second (:tornado :skull-barrage) :phase-two :downdraft :room :gutter :turn 2.5)
                    :names (("Kree" "Shri" "Ves" "Tal" "Aer" "Cael") ("ka" "ssa" "ona" "rix" "wen" "ith"))))

;;; The Harpy Queen (boss.lisp). Her signature is her dive, announced each time: three of them before
;;; any power, the window after each between them. Her phase two is a downdraft: a ring marked under
;;; the player through its wind-up (Move), then a blast of wind down onto it that hurts and holds the
;;; player low, slowed and unable to jump, while her dives come.

(defparameter *queen-dive-chain* 3 "Dives the Harpy Queen makes before each of her powers.")
(defparameter *downdraft-radius* 3.0 "Metres across from its middle a downdraft reaches.")
(defparameter *downdraft-damage* '(8 12))
(defparameter *downdraft-pin* 7.0 "Seconds a downdraft holds the player low: no jump or run, slowed.")
(defparameter *downdraft-slow* 45 "Percent a downdraft slows the player.")
(defparameter *downdraft-push* 9.0 "M/s a downdraft drives the player down out of a jump.")

(defmethod holds-powers-p ((boss harpy-boss))
  (< (chain-count boss) *queen-dive-chain*))

(defmethod note-move-release :before ((boss harpy-boss))
  (when (and (winding-p boss) (member (move boss) '(:dive :flurry)))
    (incf (chain-count boss))))

;;; Her dive flurry, her own move: announced once (Move) with a long hang, then dive after dive back
;;; to back, *FLURRY-HANG* between, each overshooting far past the target so the next comes from
;;; another side. A hit that breaks off one of its dives (the spear's counter) ends it.

(defparameter *flurry-dives* 3 "Dives in her flurry; one more enraged.")
(defparameter *flurry-windup* 1.0 "Nominal seconds of the flurry's announced hang.")
(defparameter *flurry-hang* 0.3 "Seconds she hangs between the flurry's dives.")
(defparameter *flurry-overshoot* 4.0 "Metres past the target each of its dives carries her.")
(defparameter *flurry-veer* 4.0 "Metres a flurry's dive that struck carries her off to the side.")
(defparameter *flurry-min-range* 2.5 "Metres off at least her target must be for her to start one.")
(defparameter *flurry-cooldown* 15.0 "Seconds from the end of one flurry to the next (× the enrage scale).")

(defmethod saved-slots append ((boss queen-mixin))
  '(flurry flurry-left flurry-veer flurry-timer))

(defun end-flurry (boss)
  (when (flurry boss)
    (setf (flurry boss) NIL
          (flurry-left boss) 0
          (flurry-veer boss) NIL
          (flurry-timer boss) (* *flurry-cooldown* (if (enraged boss) *boss-enrage-cooldown* 1.0)))))

(defmethod starting-move :around ((boss harpy-boss))
  (if (and (flurry boss) (null (boss-power boss))) :flurry (call-next-method)))

(defmethod hang-time ((boss harpy-boss))
  (cond ((not (flurry boss)) (call-next-method))
        ((winding-p boss) *flurry-windup*)
        (T *flurry-hang*)))

(defmethod dive-overshoot :around ((boss harpy-boss))
  (if (flurry boss) *flurry-overshoot* (call-next-method)))

;; With its target in dive reach and sight, a ready flurry takes the place of a plain dive.
(defmethod special-attack ((boss queen-mixin))
  (or (when (and (<= (flurry-timer boss) 0) (not (flurry boss))
                 (special-ready-p boss :flurry)
                 (<= *flurry-min-range* (target-distance boss))
                 (boss-sees-target-p boss (attack-range boss)))
        (setf (flurry boss) T
              (flurry-left boss) (1- (if (enraged boss) (1+ *flurry-dives*) *flurry-dives*)))
        (start-attack boss)
        T)
      (call-next-method)))

;; A dive of the flurry that strikes swerves off to one side, the next to the other, rising a little:
;; so the next comes in from another angle.
(defmethod dive-struck ((boss harpy-boss))
  (if (and (flurry boss) (< 0 (flurry-left boss)) (not (flurry-veer boss)))
      (let* ((dir (dive-direction boss))
             (loc (location boss))
             (l (max 1f-3 (sqrt (+ (* (vx dir) (vx dir)) (* (vz dir) (vz dir))))))
             (fx (/ (vx dir) l))
             (fz (/ (vz dir) l))
             (r (body-radius boss))
             (h (sprite-height boss)))
        (flet ((clear (x z)
                 ;; How far its body flies clear that way, up to *FLURRY-VEER*.
                 (loop for k from 0.5 to *flurry-veer* by 0.5
                       while (fits-at-p (+ (vx loc) (* x k)) (+ (vy loc) (* 0.3 k)) (+ (vz loc) (* z k)) r h)
                       maximize k into far
                       finally (return (or far 0.0)))))
          ;; Its preferred side by turns, the other if that is the clearer; straight on past if neither.
          (let* ((side (if (evenp (flurry-left boss)) 1.0 -1.0))
                 (ways (list (list (* side (- fz)) (* side fx))
                             (list (* side fz) (* side (- fx)))
                             (list fx fz)))
                 (best (first ways))
                 (best-far (apply #'clear best)))
            (dolist (way (rest ways))
              (let ((far (apply #'clear way)))
                (when (< (+ best-far 0.5) far)
                  (setf best way best-far far))))
            (setf (flurry-veer boss) T
                  (vx dir) (* 0.95 (first best)) (vy dir) 0.3 (vz dir) (* 0.95 (second best))
                  (dive-left boss) (max 1.0 best-far)))))
      (call-next-method)))

(defmethod dive-veering-p ((boss harpy-boss)) (flurry-veer boss))

(defmethod chain-dive ((boss harpy-boss))
  (let ((target (hunt-target boss)))
    (cond ((and (flurry boss) (< 0 (flurry-left boss)) target (target-live-p target) (not (dead boss)))
           (decf (flurry-left boss))
           (setf (flurry-veer boss) NIL
                 (attack-time boss) 0.0
                 (attack-pending boss) T)
           (face-target boss)
           (creature-noise boss :windup)
           T)
          (T (end-flurry boss) NIL))))

(defparameter *queen-ledge-reach* 12.0
  "Metres across within which the Harpy Queen hovers level with a target standing above her floor.")

;; A hit in her dive no longer downs her: it breaks the dive off and she pulls up, missing (the
;; spear's counter still costs her its damage and stagger). Only a break (stagger.lisp) floors her.
(defmethod always-pained-p ((boss harpy-boss)) NIL)
(defmethod dive-broken ((boss harpy-boss))
  (setf (fall-speed boss) 0.0)
  (end-flurry boss))

;; Broken, she falls and lies there for the break.
(defmethod keep-height :before ((boss harpy-boss) dt)
  (unless (dormant-p boss)
    (setf (flurry-timer boss) (max 0.0 (- (flurry-timer boss) dt))))
  ;; A flurry broken off between its dives (a flinch, a break) is over.
  (when (and (flurry boss) (not (eq (brain boss) :attacking)))
    (end-flurry boss))
  (when (and (< 0 (broken boss)) (<= (downed boss) 0) (<= (launching boss) 0) (not (dead boss)))
    (setf (downed boss) (broken boss)
          (landed boss) NIL)))

;; A target on a ledge above her floor: she hovers level with it, so her dive comes in over the edge.
(defmethod hover-floor ((boss harpy-boss) floor)
  (let ((target (and (hunting-p boss) (hunt-target boss))))
    (if (and target (target-live-p target)
             (< (target-distance boss target) *queen-ledge-reach*))
        (max floor (vy (body-feet target)))
        floor)))

(define-boss-power :downdraft
  :label "Downdraft" :cooldown 12.0 :frame-times '(0.4 0.75 0.2 0.4) :pause 1.0 :omen :move :area 0.6
  :deny '(:rooted)
  :usable (lambda (boss) (and (boss-sees-target-p boss 16.0) (not (target-swimming-p (hunt-target boss)))))
  :start (lambda (boss)
           (v<- (power-point boss) (floor-under (body-feet (hunt-target boss))))
           (start-power-attack boss :downdraft)
           T)
  :release (lambda (boss) (downdraft boss)))

(defmethod power-mark ((boss harpy-boss) (name (eql :downdraft)))
  (list :point *downdraft-radius*))

(defun downdraft (boss)
  "The Harpy Queen's downdraft strikes round her POWER-POINT: the player in it, on the floor or in
the air over it, is hurt and held low."
  (let* ((at (power-point boss))
         (player *player*)
         (container (container boss)))
    (play-sound :gust-hit at)
    (kick-dust at (* 0.8 *downdraft-radius*) 8 container)
    (spray-sparks (vec (vx at) (+ (vy at) 3.0) (vz at)) (vec 0 -1 0) 30 :kind :grit :ramp :dust
                  :speed '(6.0 10.0) :spread 0.5)
    (when (and player (< 0 (health player)))
      (let ((feet (feet player)))
        (when (and (< (+ (expt (- (vx feet) (vx at)) 2) (expt (- (vz feet) (vz at)) 2))
                      (expt (+ *downdraft-radius* *player-radius*) 2))
                   (< -0.5 (- (vy feet) (vy at)) 4.0))
          (hurt-player player (roll *downdraft-damage*) (vec (vx feet) (+ (vy feet) 3.0) (vz feet)) :shove NIL :by boss)
          (let ((v (velocity player)))
            (setf (vy v) (min (vy v) (- *downdraft-push*))))
          (afflict player :slow *downdraft-slow* *downdraft-pin* :caster boss)
          (setf (pinned player) (float *downdraft-pin* 0f0)))))))
