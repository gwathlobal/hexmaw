(in-package #:hexmaw)

;;; The imp: small, quick and craven, the monster met most. It hunts in packs and darts in
;;; and out rather than standing to trade blows:
;;;
;;; - Pounce. From 3 to 7 m it crouches (*POUNCE-WINDUP*, the warning) and leaps at the
;;;   player, the ogre's leap (ogre.lisp) made short, low and quick. Reaching the player in
;;;   the air it claws them; the raised shield takes the claw and throws it down, and so
;;;   does any blow that lands while it flies (KNOCK-DOWN): it lies DOWNED a moment. A timed
;;;   bash in the crouch interrupts it like any wind-up.
;;; - Flank leap. An imp in a pack, in front of the player while a packmate holds the front
;;;   or the player's shield faces it, crouches lower and longer, turned to where it will
;;;   land, screeches, and leaps past or over them to a free spot at their side or back
;;;   (PLAN-FLANK-LEAP), with no claw in the air. It claims that spot and claws from there.
;;;   From level 2 of a run on (LEVEL-ABILITY-P, run.lisp).
;;; - Hit and run. After every claw it springs back out of reach (SPRING-FROM-PLAYER) and
;;;   gives up its spot round the player (BAN-SLOT), so it comes in again from elsewhere.
;;; - Morale. Its COURAGE is its health with a bonus for every packmate near. Once in a life,
;;;   when it falls below *IMP-BREAK-COURAGE*, it shrieks (every creature within
;;;   *SHRIEK-RANGE* hears and hunts) and runs for *IMP-FLEE-TIME*, then comes back.
;;; - Thief. A claw that lands may snatch a potion from the player (TAKE-ITEM), and a
;;;   wandering imp takes pickups off the floor. Carrying, it holds the loot over its head
;;;   and keeps away, fighting only when cornered; killed, it drops it (CREATURE-DIED).
;;; - Packs. Each imp a block spawns may bring one or two more (SPREAD-PACKS).
;;;
;;; A boss (boss.lisp) of its kind keeps only the pounce: SKITTISH-P is NIL for it.

(defparameter *imp-height* 1.5
  "Imp height in metres, horns to feet. The player's eye is at 1.6.")

(defparameter *pounce-min* 3.0 "Least distance, in metres across, an imp pounces from.")
(defparameter *pounce-max* 7.0 "Furthest it pounces from.")
(defparameter *pounce-max-rise* 1.5 "Highest, in metres, it pounces up onto.")
(defparameter *pounce-max-drop* 3.0 "Lowest it pounces down to.")
(defparameter *pounce-rise* 0.7 "Metres its feet rise above the higher end of a pounce.")
(defparameter *pounce-min-rise* 0.3 "Lowest rise it still pounces with.")
(defparameter *pounce-gravity* 22.0 "Acceleration, in m/s², along its arc: a flat, quick leap.")
(defparameter *pounce-max-speed* 14.0 "Fastest, in m/s across, it flies.")
(defparameter *pounce-windup* 0.45 "Seconds it crouches before it pounces: the warning.")
(defparameter *pounce-recover* 0.4 "Seconds it stands after landing.")
(defparameter *pounce-cooldown* 5.0 "Seconds from one pounce to the next.")
(defparameter *pounce-reach* 0.2 "Metres between its body and the player's at which the pounce's claw lands.")
(defparameter *pounce-damage-scale* 1.2 "The pounce's damage against its claw's.")
(defparameter *pounce-rebound* 3.0 "Speed in m/s it bounces back off the player its pounce struck.")
(defparameter *pounce-blocked-rebound* 5.0 "Speed in m/s it bounces back off a raised shield.")
(defparameter *imp-downed-time* 1.0 "Seconds it lies knocked down out of a pounce.")

(defparameter *imp-flank-leaps* T "When NIL, no imp leaps round the player: for comparing.")
(defparameter *flank-leap-courage* 1.1
  "Least COURAGE an imp leaps round the player with: more than a lone imp's whole health, so only
an imp with a packmate near does.")
(defparameter *flank-leap-front* 1.1
  "Radians either side of where the player faces within which an imp stands to leap round them,
and within which a packmate holds the front.")
(defparameter *flank-leap-min* 1.5
  "Least distance, in metres across, from the player an imp leaps round them from: just out of
reach, as it is once it has sprung back from a claw.")
(defparameter *flank-leap-max* 7.0 "Furthest it leaps round them from: the pounce's furthest.")
(defparameter *flank-leap-radii* '(1.6 2.4)
  "Metres from the player, besides the attack spot's own, it tries to land: a vault over their
head needs room behind them to come down in.")
(defparameter *vault-rise* 2.5
  "Metres its feet rise above the higher end of a leap that has to go over a body, where the
ceiling allows: 2.4 in a 4 m room, which clears the player's 1.8 m.")
(defparameter *flank-leap-windup* 0.55 "Seconds it crouches before it leaps round: longer than the pounce's.")
(defparameter *flank-leap-crouch* 0.15 "How much lower, as a share of its height, it crouches for it.")
(defparameter *flank-leap-recover* 0.25 "Seconds it stands after landing from it.")
(defparameter *flank-leap-strike-reach* 1.8
  "Metres between its body and the player's within which it claws as soon as it has recovered from
landing, the claw's lunge carrying it in, rather than walking to its spot first.")

(defparameter *imp-spring-speed* 6.0
  "Speed in m/s it springs back after a claw: about 1.3 m, out of the sword's reach.")
(defparameter *imp-spring-angle* '(0.4 0.8)
  "Least and most radians off straight back it springs, to one side or the other: it comes in
again from elsewhere.")

(defparameter *imp-pack-courage* 0.3 "Courage each live packmate within *IMP-PACK-RADIUS* gives an imp.")
(defparameter *imp-pack-radius* 8.0 "Metres within which another imp counts as its pack.")
(defparameter *imp-break-courage* 0.5
  "Courage (its share of health, plus *IMP-PACK-COURAGE* a packmate) below which it breaks and runs.")
(defparameter *shriek-time* 0.7 "Seconds it stands shrieking before it runs.")
(defparameter *shriek-range* 15.0 "Metres within which creatures hear the shriek and hunt the player.")
(defparameter *shriek-rise* 3.0 "Metres above or below it that the shriek is heard: its storey.")
(defparameter *shriek-alert-time* 8.0 "Seconds the creatures that hear it hunt.")
(defparameter *imp-flee-time* 5.0 "Seconds a broken imp runs before it rallies.")
(defparameter *imp-flee-speed* 1.2 "Its running speed while it flees, against its CHASE-SPEED.")
(defparameter *flee-walk* 14.0 "Longest walk, in metres, a flight looks along for where to run to.")
(defparameter *flee-min-walk* 4.0 "Shortest walk a flight takes.")
(defparameter *flee-safe-distance* 10.0 "Metres from the player at which a fleeing imp stops running and watches.")
(defparameter *imp-cornered-time* 3.0 "Seconds an imp with nowhere to run fights before it tries again.")

(defparameter *imp-steal-chance* 35 "Percent chance a claw that lands snatches one of the player's items.")
(defparameter *thief-keep-away* 6.0 "Metres within which an imp carrying loot runs from the player.")
(defparameter *thief-flee-time* 3.0 "Seconds it runs each time.")
(defparameter *thief-sniff-range* 6.0 "Metres within which a wandering imp goes for a pickup on the floor.")
(defparameter *thief-reach* 0.6 "Metres across from a pickup at which it takes it.")
(defparameter *thief-witness-range* 15.0
  "Metres from the player, on their storey, within which a wandering imp goes for a pickup on the
floor: the player sees it happen, and the level's pickups don't drain away out of sight.")

(defparameter *imp-pack-chance* 0.6 "Chance an imp a block spawns brings a pack.")
(defparameter *imp-pack-three* 0.4 "Chance a pack is three imps rather than two.")
(defparameter *pack-spacing* 1.2 "Metres from the first imp that the rest of its pack stand.")

(define-shader-entity imp (leaper creature)
  ((downed :initform 0.0 :accessor downed :documentation "Seconds left lying knocked out of a pounce.")
   (knocked :initform NIL :accessor knocked
            :documentation "True while it falls out of a pounce, knocked: it lands DOWNED.")
   (pounce-struck :initform NIL :accessor pounce-struck
                  :documentation "True once this pounce's claw has landed, or can't any more.")
   (flank-leaping :initform NIL :accessor flank-leaping
                  :documentation "The yaw round what it hunts that it leaps to, from its crouch;
:LANDED once down, until it sets off again; NIL otherwise.")
   (shriek :initform 0.0 :accessor shriek :documentation "Seconds left of its shriek, before it runs.")
   (shrieked :initform NIL :accessor shrieked :documentation "True once it has broken and run, this life.")
   (fleeing :initform 0.0 :accessor fleeing :documentation "Seconds it still runs from the player.")
   (cornered :initform 0.0 :accessor cornered
             :documentation "Seconds it fights on, having found nowhere to run.")
   (stolen :initform NIL :accessor stolen :documentation "The kind of pickup it carries off, or NIL.")
   (stolen-count :initform NIL :accessor stolen-count
                 :documentation "How many of its item that pickup holds: one stolen from the bag, a
floor pickup's own count (a scroll pickup's two); NIL for the kind's usual.")
   (steal-target :initform NIL :accessor steal-target :documentation "The pickup it walks to take, or NIL.")
   (loot-sprite :initform NIL :accessor loot-sprite :documentation "What it shows over its head while it carries loot.")))

(define-monster imp
  :sprites ("imp" :height *imp-height* :px 96
            :strips (;; Sliced so the standing imp in its first frame is as tall as a turnaround cell.
                     (death-animation "death" :fps 10)
                     ;; Four frames per view, every view scaled to a turnaround cell's height. The
                     ;; frame follows the distance walked (STRIDE), so :FPS is unused.
                     (walk-animation "walk" :loop T)
                     ;; The claw swipe: wind-up, lunge, strike, recover, four frames per view. Its
                     ;; cells are 110 px tall to fit the raised claw, with the standing imp 96 px like
                     ;; the walk's. The frames run on the imp's ATTACK-FRAME-TIMES, so :FPS is unused.
                     ;; The pounce shows the first three: the crouch, the lunge in the air, the strike
                     ;; on landing.
                     (attack-animation "attack" :cell 110)
                     ;; The flinch: jolt, then stagger, two frames per view over *STAGGER-TIME*. Its
                     ;; cells are 80 px tall, the buckled jolt at the walk's scale (standing imp 96
                     ;; px). Knocked down, it holds the stagger.
                     (hurt-animation "hurt" :cell 80)
                     ;; Its boss's roar as it turns at half health (turn.lisp): front view only.
                     (NIL "roar" :cell 115)))
  :stats (max-health 30
          pain-chance 30
          attack-damage '(6 10)
          ;; A quick swipe: wind-up, lunge, strike, recover, darting in through the first two.
          attack-frame-times '(0.25 0.1 0.2 0.3)
          ;; Short: it springs away after the blow and comes in again from elsewhere.
          attack-pause 0.3
          lunge-speed 3.5
          chase-speed 3.4
          ;; Quick and small: it darts round a raised shield.
          flanks T
          ;; Its own head and tail, then flesh: two arms, two legs, ribs, an organ, a big
          ;; chunk, two chunks, two scraps.
          gibs '((:imp (:head 0) 3) (:flesh 0 0 1 1 2 4 5 6 6 7 7)))
  ;; The pounce's crouch (:LEAP, TRY-LEAP) is the claw's wind-up; the flank leap's (:VAULT) and the
  ;; shriek are its alert cry.
  :sounds (:alert :imp-alert :pain :imp-pain :death :imp-death :windup :imp-claw :leap :imp-claw
           :vault :imp-alert :shriek :imp-alert :step :step-light)
  :gold 4
  :elite elite-imp
  ;; Its announced moves, as a boss (omens.lisp): their labels and omens.
  :tells ((:pounce "Pounce" :guard))
  :boss (imp-boss :title "Imp Overlord" :scale 2.0 :traits (:charger)
                  :kit (:roar (imp-roar :front) :signature :summon :second (:fire-volley :blink) :phase-two :haste :room :channels :turn 4.0 :rear 1.25)
                  :names (("Skrit" "Vik" "Nazz" "Grib" "Chak" "Zib") ("lash" "ik" "zz" "nik" "snatch" "kle"))))

(defgeneric skittish-p (imp)
  (:documentation "True if IMP breaks, runs, springs back and steals: an imp, but not a boss of its kind.")
  (:method ((imp imp)) T))

;; The Imp Overlord pounces as an imp does, but doesn't run, spring back or steal.
(defmethod skittish-p ((boss imp-boss)) NIL)

;;; The pounce: the ogre's leap, its own size.

(defmethod leap-min-distance ((imp imp)) *pounce-min*)
(defmethod leap-max-distance ((imp imp)) *pounce-max*)
(defmethod leap-max-rise ((imp imp)) *pounce-max-rise*)
(defmethod leap-max-drop ((imp imp)) *pounce-max-drop*)
(defmethod leap-rise ((imp imp)) *pounce-rise*)
(defmethod leap-min-rise ((imp imp)) *pounce-min-rise*)
(defmethod leap-max-speed ((imp imp)) *pounce-max-speed*)
(defmethod leap-gravity ((imp imp)) *pounce-gravity*)
(defmethod leap-windup ((imp imp)) (if (realp (flank-leaping imp)) *flank-leap-windup* *pounce-windup*))
(defmethod leap-recover-time ((imp imp)) *pounce-recover*)
(defmethod leap-cooldown-time ((imp imp)) *pounce-cooldown*)

(defmethod leap-move-name ((imp imp)) :pounce)

(defun start-pounce (imp)
  "Start a pounce at what IMP hunts if it may: true if it did."
  (setf (flank-leaping imp) NIL)
  (when (try-leap imp)
    (setf (pounce-struck imp) NIL
          (knocked imp) NIL)
    T))

(defun spring-from-target (imp speed &optional (turn 0.0))
  "Send IMP sliding away from what it hunts at SPEED m/s, TURN radians off straight back, its own
leap: no KNOCKBACK-SCALE."
  (let* ((loc (location imp))
         (feet (body-feet (hunt-target imp)))
         (dx (- (vx loc) (vx feet)))
         (dz (- (vz loc) (vz feet)))
         (len (sqrt (+ (* dx dx) (* dz dz))))
         (m (momentum imp)))
    (when (< len 1f-3)
      ;; Right on top of them: back the way it faces.
      (setf dx (- (sin (facing imp))) dz (cos (facing imp)) len 1.0))
    (let ((c (cos turn)) (s (sin turn)))
      (setf (vx m) (float (* speed (/ (- (* c dx) (* s dz)) len)) 0f0)
            (vz m) (float (* speed (/ (+ (* s dx) (* c dz)) len)) 0f0)))))

(defun knock-down (imp)
  "IMP is struck out of its pounce: it drops from where it is and lands downed."
  (setf (airborne imp) NIL
        (falling imp) T
        (fall-speed imp) 0.0
        (knocked imp) T
        (pounce-struck imp) T))

(defun pounce-strike (imp)
  "IMP's pounce reaches what it hunts: its claw, then it bounces off, thrown down by a raised shield."
  (setf (pounce-struck imp) T)
  (let* ((target (hunt-target imp))
         (blocked (strike-target target (max 1 (round (* *pounce-damage-scale* (roll (attack-damage imp)))))
                                 (location imp) :by imp)))
    (setf (airborne imp) NIL
          (falling imp) T
          (fall-speed imp) 0.0)
    (spring-from-target imp (if blocked *pounce-blocked-rebound* *pounce-rebound*))
    (when (skittish-p imp)
      (if blocked
          (setf (knocked imp) T)
          (try-steal imp)))))

(defmethod leap-landed ((imp imp))
  (cond ((knocked imp)
         (setf (knocked imp) NIL
               (flank-leaping imp) NIL
               (downed imp) *imp-downed-time*)
         (stop-walking imp *imp-downed-time*))
        ((and (flank-leaping imp) (not (impaled imp)))
         ;; Down at the player's side or back: that is its spot now, and it hunts from there.
         (setf (flank-leaping imp) :landed
               (recover imp) *flank-leap-recover*)
         (stop-walking imp *flank-leap-recover*)
         (let ((target (hunt-target imp)))
           (when target
             (face-target imp)
             (setf (slot-yaw imp) (float (target-bearing target (location imp)) 0f0))))
         (play-sound :step-light (location imp)))
        (T
         ;; A pounce, or a flank leap the spear's counter brought down: no claw to follow.
         (setf (flank-leaping imp) NIL
               (recover imp) (leap-recover-time imp))
         (stop-walking imp (leap-recover-time imp)))))

;;; The flank leap: past or over the player to their side or back, so a pack surrounds them.

(defun front-taken-p (imp)
  "True if another melee hunter of what IMP hunts holds its front: stands in reach there, claims
a spot there, or is an imp pouncing at it."
  (let* ((target (hunt-target imp))
         (facing (target-facing target)))
    (loop for c across *creatures*
          thereis (and (not (eq c imp)) (melee-hunter-p c) (eq (hunt-target c) target)
                       (< (target-distance c) (+ *flank-leap-max* 1.0))
                       (or (and (typep c 'imp) (eq (attack-kind c) :leap) (not (flank-leaping c))
                                (or (eq (brain c) :attacking) (airborne c)))
                           (and (target-within-p c (+ (attack-reach c) 0.5))
                                (< (angle-between (target-bearing target (location c)) facing) *flank-leap-front*))
                           (and (slot-yaw c)
                                (< (angle-between (slot-yaw c) facing) *flank-leap-front*)))))))

(defun flank-leap-ready-p (imp)
  "True if IMP, a pack imp in front of what it hunts, has cause to leap round it: the front held
by a packmate, or a shield raised at it; and no packmate is leaping round the same target already."
  (let ((target (hunt-target imp)))
    (and *imp-flank-leaps* (level-ability-p :flank-leap) (skittish-p imp) (not (stolen imp))
         target (target-live-p target) (not (target-swimming-p target))
         (<= (leap-cooldown imp) 0) (not (airborne imp)) (not (falling imp))
         (<= *flank-leap-min* (target-distance imp) *flank-leap-max*)
         (< (abs (- (vy (body-feet target)) (vy (location imp)))) 1.0)
         (< (angle-between (target-bearing target (location imp)) (target-facing target)) *flank-leap-front*)
         (<= *flank-leap-courage* (courage imp))
         (or (target-guarding-p target (location imp) *flank-margin*)
             (front-taken-p imp))
         (loop for c across *creatures*
               never (and (not (eq c imp)) (typep c 'imp) (flank-leaping c) (not (dead c))
                          (eq (hunt-target c) target))))))

(defun plan-flank-leap (imp)
  "Lay out a leap for IMP to a free spot at the back, back quarter or side of what it hunts, in
that order, on its own side first: low past their body where it can, else over it, and over no
other. True if one fits; FLANK-LEAPING is then the spot's yaw."
  (let* ((*leaper* imp)
         (target (hunt-target imp))
         (feet (body-feet target))
         (facing (target-facing target))
         (side (flank-side imp))
         (free (slot-free-test imp))
         (loc (ground-point imp))
         (r (body-radius imp))
         (h (sprite-height imp))
         (near (+ r (body-radius target) (* 0.9 *attack-start-reach* (attack-reach imp))))
         (gravity (leap-gravity imp)))
    (dolist (turn (list pi (* side 0.75 pi) (* side -0.75 pi) (* side 0.5 pi) (* side -0.5 pi))
                  (leap-refused "no flank spot to leap to"))
      (let ((yaw (float (+ facing turn) 0f0)))
        (when (funcall free yaw NIL)
          (dolist (radius (cons near *flank-leap-radii*))
            (let ((spot (vec (+ (vx feet) (* radius (sin yaw))) (vy feet) (- (vz feet) (* radius (cos yaw))))))
              (when (open-spot-p imp spot)
                (multiple-value-bind (i j k)
                    (let ((*nav-bodies* NIL)) (nav-nearest-fitting spot r h :search 0 :reach (step-height imp)))
                  (let* ((to (nav-point i j k))
                         (distance (sqrt (+ (expt (- (vx to) (vx loc)) 2) (expt (- (vz to) (vz loc)) 2))))
                         (rise (- (vy to) (vy loc)))
                         (last-apex NIL))
                    (when (and (<= 1.5 distance (leap-max-distance imp))
                               (<= (- (leap-max-drop imp)) rise (leap-max-rise imp))
                               (not (body-overlapping (vx to) (+ (vy to) 0.05) (vz to) r (- h 0.05) imp)))
                      (dolist (lift (list (leap-rise imp) *vault-rise*))
                        (multiple-value-bind (apex top) (leap-apex-under imp loc to lift)
                          (let ((duration (arc-time (vy loc) (vy to) apex gravity)))
                            (when (and (not (eql apex last-apex))
                                       (<= (+ top (leap-min-rise imp)) apex)
                                       (<= distance (* (leap-max-speed imp) duration))
                                       (arc-clear-p imp loc to apex duration :bodies T))
                              (v<- (leap-from imp) loc)
                              (v<- (leap-to imp) to)
                              (setf (leap-apex imp) (float apex 0f0)
                                    (leap-duration imp) (float duration 0f0)
                                    (flank-leaping imp) yaw)
                              (leap-log "flank leap ~,2f rad round, ~,1f m off, apex ~,2f over ~,2f"
                                        turn radius (- apex top) top)
                              (return-from plan-flank-leap T))
                            (setf last-apex apex)))))))))))))))

(defun start-flank-leap (imp)
  "Start a leap round what IMP hunts if it may (FLANK-LEAP-READY-P): true if it did."
  (when (and (flank-leap-ready-p imp)
             (try-leap imp :plan #'plan-flank-leap :noise :vault :min *flank-leap-min* :max *flank-leap-max*))
    ;; No claw in the air; the spot is its claim from now, so its pack keeps off it.
    (setf (pounce-struck imp) T
          (knocked imp) NIL
          (slot-yaw imp) (flank-leaping imp))
    T))

(defmethod attack-squash ((imp imp) squash)
  (if (and (realp (flank-leaping imp)) (eq (attack-kind imp) :leap) (not (airborne imp)))
      (max squash (/ *flank-leap-crouch* *stagger-squash*))
      squash))

(defmethod leap-passes-bodies-p ((imp imp))
  (realp (flank-leaping imp)))

(defmethod break-flight :after ((imp imp))
  (setf (flank-leaping imp) NIL))

;;; Morale.

(defun packmates (imp)
  "How many other live imps that run in packs are within *IMP-PACK-RADIUS* of IMP, on its storey."
  (let ((loc (location imp)))
    (loop for c across *creatures*
          count (and (not (eq c imp)) (typep c 'imp) (not (dead c)) (skittish-p c)
                     (let ((at (location c)))
                       (and (< (abs (- (vy at) (vy loc))) *shriek-rise*)
                            (< (+ (expt (- (vx at) (vx loc)) 2) (expt (- (vz at) (vz loc)) 2))
                               (expt *imp-pack-radius* 2))))))))

(defun courage (imp)
  (+ (/ (max 0 (health imp)) (max-health imp))
     (* *imp-pack-courage* (packmates imp))))

(defun test-courage (imp)
  "Break and run if IMP's courage has failed, once in its life."
  (when (and (skittish-p imp) (not (shrieked imp)) (not (dead imp)) (not (dormant-p imp))
             (< (courage imp) *imp-break-courage*))
    (setf (shrieked imp) T
          (shriek imp) *shriek-time*
          (fleeing imp) (+ *shriek-time* *imp-flee-time*)
          (cornered imp) 0.0
          (slot-yaw imp) NIL)
    (creature-noise imp :shriek)
    (stop-walking imp *shriek-time*)))

(defun raise-alarm (imp)
  "IMP's shriek: every creature that can fight within *SHRIEK-RANGE*, on its storey, hunts what
it hunts, if hostile to it and hunting nothing else."
  (let ((loc (location imp))
        (target (hunt-target imp)))
    (loop for c across *creatures*
          for at = (location c)
          when (and (not (eq c imp)) (not (dead c)) (attacker-p c) (not (dormant-p c))
                    (< (abs (- (vy at) (vy loc))) *shriek-rise*)
                    (< (+ (expt (- (vx at) (vx loc)) 2) (expt (- (vz at) (vz loc)) 2))
                       (expt *shriek-range* 2)))
            do (when (<= (alert c) 0)
                 ;; As if it had just seen it (NOTICE-TARGETS).
                 (setf (idle-timer c) (min (idle-timer c) *chase-pause*)
                       (replan-timer c) 0.0)
                 (when (and target (hostile-p c target))
                   (set-target c target)))
               (setf (alert c) (max (alert c) *shriek-alert-time*)))))

(defmethod react-to-hit ((imp imp))
  (call-next-method)
  (when (skittish-p imp)
    (when (airborne imp)
      (knock-down imp))
    (test-courage imp)))

;;; Running away.

(defun path-keeps-off-p (c parent feet closest grid)
  "True if the path to cell C (PARENT, from NAV-FLOOD) never comes within CLOSEST metres of FEET."
  (let ((cell (nav-cell-size grid)))
    (loop for k = c then (aref parent k)
          until (= k -1)
          always (multiple-value-bind (i j) (nav-unindex k grid)
                   (<= (expt closest 2)
                       (+ (expt (- (+ (nav-x0 grid) (* (+ i 0.5) cell)) (vx feet)) 2)
                          (expt (- (+ (nav-z0 grid) (* (+ j 0.5) cell)) (vz feet)) 2)))))))

(defun flee-path (imp)
  "A path for IMP to the cell within *FLEE-WALK* that is furthest from what it hunts, along a
walk that comes no nearer it than it is now. NIL if there is none."
  (let ((grid *nav-grid*))
    (when grid
      (let* ((loc (ground-point imp))
             (r (body-radius imp))
             (h (sprite-height imp))
             (step (step-height imp))
             (feet (body-feet (hunt-target imp)))
             (now (target-distance imp))
             (closest (* 0.8 (min now 2.5))))
        (multiple-value-bind (si sj sk) (nav-nearest-fitting loc r h)
          (when si
            (multiple-value-bind (dist parent) (nav-flood si sj sk *flee-walk* r h step grid)
              (let* ((cell (nav-cell-size grid))
                     (spots (sort (loop for c from 0 below (length dist)
                                        when (<= *flee-min-walk* (aref dist c) *flee-walk*)
                                          collect (cons (multiple-value-bind (i j) (nav-unindex c grid)
                                                          (sqrt (+ (expt (- (+ (nav-x0 grid) (* (+ i 0.5) cell)) (vx feet)) 2)
                                                                   (expt (- (+ (nav-z0 grid) (* (+ j 0.5) cell)) (vz feet)) 2))))
                                                        c))
                                  #'> :key #'car))
                     (goal (loop for (away . c) in spots
                                 repeat 12
                                 when (and (< now away) (path-keeps-off-p c parent feet closest grid))
                                   return c)))
                (when goal
                  (let ((cells ()))
                    (loop for c = goal then (aref parent c)
                          until (= c -1)
                          do (push c cells))
                    (nav-smooth-path loc (nav-path-points (rest cells) grid) r h step grid)))))))))))

(defun flee (imp)
  "Set IMP running from what it hunts: along FLEE-PATH, or a step straight back. True if it did."
  (let ((path (flee-path imp)))
    (cond (path
           (setf (path imp) path
                 (brain imp) :walking
                 (stuck imp) 0.0
                 (replan-timer imp) *chase-replan*)
           T)
          ((retreat imp)))))

(defun keep-fleeing (imp)
  "Go on running while IMP flees: true; NIL if it has nowhere to go, when it turns and fights."
  (cond ((and (eq (brain imp) :walking) (path imp)) T)
        ((< *flee-safe-distance* (target-distance imp))
         ;; Far enough: watch from here.
         (stop-walking imp 0.3)
         T)
        ((flee imp) T)
        (T
         (setf (fleeing imp) 0.0
               (cornered imp) *imp-cornered-time*)
         NIL)))

(defmethod chase-speed :around ((imp imp))
  (let ((speed (call-next-method)))
    (if (and speed (< 0 (fleeing imp)))
        (* speed *imp-flee-speed*)
        speed)))

;;; Thieving. The kind it carries is a pickup's (*PICKUP-KINDS*, pickups.lisp), dropped
;;; again where it dies.

(defun try-steal (imp)
  "Maybe snatch one of the player's items, the claw having landed on them. True if it did."
  (when (and (eq (hunt-target imp) *player*) (not (stolen imp)) (< (random 100 *roll-random*) *imp-steal-chance*))
    (let ((item (steal-item *player*)))
      (when item
        (setf (stolen imp) (item-pickup-kind item)
              (stolen-count imp) 1
              (fleeing imp) *thief-flee-time*
              (cornered imp) 0.0
              (slot-yaw imp) NIL)
        (flash-resource *player* :stolen)
        T))))

(defun seek-loot (imp)
  "Set IMP walking to the nearest pickup within *THIEF-SNIFF-RANGE* it can reach: true if it did."
  (let ((pickup (and *player* (< (target-distance imp *player*) *thief-witness-range*)
                     (< (abs (- (vy (feet *player*)) (vy (location imp)))) *shriek-rise*)
                     (loose-pickup-near (location imp) *thief-sniff-range*))))
    (when (and pickup *nav-grid*)
      (let* ((at (location pickup))
             (to (vec (vx at) (pickup-ground pickup) (vz at)))
             (path (nav-path-to (ground-point imp) to (body-radius imp) (sprite-height imp) (step-height imp)
                                :max-walk (* 1.5 *thief-sniff-range*))))
        (when path
          (setf (path imp) path
                (brain imp) :walking
                (steal-target imp) pickup)
          T)))))

(defun reach-loot (imp)
  "Take the pickup IMP walks to once it is there; forget it if it is gone, or the walk is over."
  (let ((pickup (steal-target imp)))
    (cond ((or (taken pickup) (stolen imp) (hunting-p imp))
           (setf (steal-target imp) NIL))
          ((let ((loc (location imp)) (at (location pickup)))
             (and (< (+ (expt (- (vx at) (vx loc)) 2) (expt (- (vz at) (vz loc)) 2)) (expt *thief-reach* 2))
                  (< (abs (- (vy loc) (pickup-ground pickup))) 0.6)))
           (setf (taken pickup) T
                 (stolen imp) (pickup-kind pickup)
                 (stolen-count imp) (pickup-count pickup)
                 (steal-target imp) NIL))
          ((not (eq (brain imp) :walking))
           (setf (steal-target imp) NIL)))))

(defmethod wander ((imp imp))
  (unless (and (skittish-p imp) (not (stolen imp)) (seek-loot imp))
    (call-next-method)))

(defmethod creature-died :after ((imp imp) by)
  (declare (ignore by))
  (when (stolen imp)
    (let* ((loc (location imp))
           (floor (or (and *nav-grid* (nav-floor-at (vx loc) (+ (vy loc) 0.1) (vz loc))) (vy loc))))
      (drop-loot (container imp) (stolen imp) (vx loc) floor (vz loc) (stolen-count imp)))
    (setf (stolen imp) NIL (stolen-count imp) NIL))
  ;; Its pack loses heart.
  (loop for c across *creatures*
        when (and (typep c 'imp) (not (eq c imp)) (not (dead c))
                  (< (vdistance (location c) (location imp)) *imp-pack-radius*))
          do (test-courage c)))

(defmethod creature-revived ((imp imp))
  (setf (downed imp) 0.0
        (knocked imp) NIL
        (flank-leaping imp) NIL
        (shriek imp) 0.0
        (shrieked imp) NIL
        (fleeing imp) 0.0
        (cornered imp) 0.0
        (stolen imp) NIL
        (stolen-count imp) NIL
        (steal-target imp) NIL))

;;; How it hunts.

(defmethod holds-back-p ((imp imp))
  (and (skittish-p imp)
       (or (< 0 (downed imp))
           (< 0 (shriek imp))
           (< 0 (fleeing imp))
           (and (stolen imp) (<= (cornered imp) 0)))))

(defmethod special-attack ((imp imp))
  (cond ((not (skittish-p imp)) (start-pounce imp))
        ((< 0 (downed imp)) (stop-walking imp (downed imp)) T)
        ((< 0 (shriek imp)) (stop-walking imp (shriek imp)) T)
        ((< 0 (fleeing imp)) (keep-fleeing imp))
        ((and (stolen imp) (<= (cornered imp) 0))
         (cond ((< (target-distance imp) *thief-keep-away*)
                (setf (fleeing imp) *thief-flee-time*
                      (slot-yaw imp) NIL)
                (keep-fleeing imp))
               (T
                (stop-walking imp 0.4)
                T)))
        ((and (eq (flank-leaping imp) :landed) (target-within-p imp *flank-leap-strike-reach*))
         ;; Down from a flank leap: straight into the claw, lunging in.
         (setf (flank-leaping imp) NIL)
         (start-attack imp)
         T)
        (T (or (start-flank-leap imp) (start-pounce imp)))))

;; Hit and run: the claw, then a spring back out of reach, and another spot to come in from.
(defmethod release-attack ((imp imp))
  (if (not (skittish-p imp))
      (call-next-method)
      (progn
        (let ((target (hunt-target imp)))
          (when (and (target-within-p imp (attack-reach imp) target)
                     (< (target-angle imp target) (attack-arc imp))
                     (clear-path-p (location imp) (body-feet target) 1.0))
            (unless (strike-target target (roll (attack-damage imp)) (location imp) :by imp)
              (try-steal imp))))
        (destructuring-bind (lo hi) *imp-spring-angle*
          (spring-from-target imp *imp-spring-speed*
                              (* (if (< (random 2) 1) -1 1) (+ lo (random (float (- hi lo) 0f0))))))
        (ban-slot imp))))

(defmethod keep-height :before ((imp imp) dt)
  (flet ((down (value) (max 0.0 (- value dt))))
    (setf (downed imp) (down (downed imp))
          (fleeing imp) (down (fleeing imp))
          (cornered imp) (down (cornered imp)))
    ;; A flank leap is over once it has landed, recovered and set off again (SPECIAL-ATTACK
    ;; claws at once from close); one broken off in its crouch gives up the far spot it claimed.
    (let ((leap (flank-leaping imp)))
      (cond ((eq leap :landed)
             (when (and (<= (recover imp) 0) (not (eq (brain imp) :idle)))
               (setf (flank-leaping imp) NIL)))
            ((and leap (not (eq (brain imp) :attacking)) (not (airborne imp)) (not (falling imp)))
             (setf (slot-yaw imp) NIL
                   (flank-leaping imp) NIL))))
    (when (< 0 (shriek imp))
      ;; A pale throb while it shrieks.
      (setf (flash imp) (max (flash imp) (* 0.7 *flash-time* (abs (sin (* 18.0 (shriek imp)))))))
      (when (<= (setf (shriek imp) (down (shriek imp))) 0)
        (unless (dead imp)
          (raise-alarm imp)))))
  (unless (dead imp)
    (when (steal-target imp)
      (reach-loot imp))
    (when (and (stolen imp) (not (and (loot-sprite imp) (container (loot-sprite imp)))))
      (setf (loot-sprite imp) (add-carried-loot imp (stolen imp))))))

(defmethod keep-height :after ((imp imp) dt)
  (declare (ignore dt))
  ;; A flank leap flies past packmates that moved into its way, but drops on meeting what it
  ;; hunts, which stepped into it.
  (when (and (realp (flank-leaping imp)) (airborne imp) (not (dead imp))
             (let ((target (hunt-target imp)))
               (and target (target-live-p target) (target-within-p imp 0.0 target))))
    (setf (airborne imp) NIL
          (falling imp) T
          (fall-speed imp) 0.0))
  (when (and (eq (attack-kind imp) :leap) (or (airborne imp) (falling imp))
             (not (pounce-struck imp)) (not (dead imp))
             (let ((target (hunt-target imp)))
               (and target (target-live-p target) (target-within-p imp *pounce-reach* target))))
    (pounce-strike imp)))

(defmethod show-own-pose ((imp imp) squash)
  (cond ((dead imp) (call-next-method))
        ((< 0 (downed imp))
         ;; Sprawled: the flinch's stagger, pressed down.
         (show-view-frame imp 'imp-hurt 1 0.8) T)
        ((< 0 (shriek imp))
         (show-view-frame imp 'imp-attack 1 squash) T)
        (T (call-next-method))))

;;; Packs: an imp a block spawns may bring one or two more. They are spread once the nav
;;; grid is built (SPREAD-PACKS, from BUILD-LEVEL), from a random state of their own, so the
;;; level and its other monsters don't change; a seed always gives the same packs, in the
;;; same order in *CREATURES*, which a save counts on.

(defvar *pack-leaders* (make-array 0 :adjustable T :fill-pointer T)
  "The imps blocks spawned in the level being built, in order. BUILD-LEVEL empties it.")

(defun pack-spot (leader claimed)
  "A free spot *PACK-SPACING* from LEADER, to its sides first, that an imp fits on and walks
straight to, clear of the level's creatures and the points in CLAIMED, or NIL."
  (let ((loc (location leader))
        (r (body-radius leader))
        (h (sprite-height leader)))
    (loop for n from 0 below 8
          for yaw = (+ (facing leader) (/ pi 2) (* (if (evenp n) 1 -1) (ceiling n 2) (/ pi 4)))
          for at = (vec (+ (vx loc) (* *pack-spacing* (sin yaw))) (vy loc) (- (vz loc) (* *pack-spacing* (cos yaw))))
          do (multiple-value-bind (i j k) (nav-nearest-fitting at r h :search 0 :reach 0.5)
               (when i
                 (let ((spot (nav-point i j k)))
                   (when (and (nav-line-clear-p loc spot r h (step-height leader))
                              (loop for c across *creatures*
                                    never (< (vdistance (location c) spot) (+ r (body-radius c) 0.1)))
                              (loop for p in claimed never (< (vdistance p spot) (+ r r 0.1))))
                     (return spot))))))))

(defun spread-packs (container seed)
  "Give the imps blocks spawned their packs, drawn from SEED."
  (let ((random (sb-ext:seed-random-state (logxor (or seed 0) #x1a7e)))
        (*nav-hazards* :avoid))
    (when *nav-grid*
      (loop for leader across *pack-leaders*
            for extra = (if (< (random 1.0 random) *imp-pack-chance*)
                            (if (< (random 1.0 random) *imp-pack-three*) 2 1)
                            0)
            unless (dead leader)
              do (let ((claimed ()))
                   (dotimes (n extra)
                     (let ((spot (pack-spot leader claimed)))
                       (when spot
                         (push spot claimed)
                         (spawn-creature (make-instance 'imp :location spot :facing (facing leader)) container)))))))
    (setf (fill-pointer *pack-leaders*) 0)))
