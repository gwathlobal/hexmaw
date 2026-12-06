(in-package #:hexmaw)

;;; The riftwalker: a masked assassin that steps through rifts in the air. It fights up close
;;; with a curved dagger, and moves things about. It blinks: a short jump to a random spot near
;;; it, every few seconds while it hunts, and often when it is hit or the player's projectile is
;;; about to reach it. And it throws rifts, slow projectiles that move whoever they strike (a
;;; sidestep dodges them, a raised shield stops them): a PULL puts the player in front of it,
;;; where its stab follows at once; a SWAP trades places with the player, who keeps facing the
;;; way they did, and a moment later it blinks in right behind them; a PUSH, when the player is on top of it, sends them
;;; off to a spot a medium walk away. It also CALLS an ally from across the level to stand in
;;; front of the player, a cast that a sign on the floor gives away and a flinch breaks.

(defparameter *riftwalker-height* 1.8 "Riftwalker height in metres, hood to feet.")
(defparameter *blink-range* '(3.0 6.0) "Metres a blink carries it, least and most.")
(defparameter *blink-cooldown* 3.0 "Seconds after a blink before the next one.")
(defparameter *blink-interval* '(4.0 8.0) "Seconds between the blinks it makes of its own accord while hunting.")
(defparameter *blink-dodge-chance* 35 "Percent chance it blinks away after a hit it lives through.")
(defparameter *blink-evade-chance* 50 "Percent chance it blinks out of the way of the player's projectile.")
(defparameter *rift-pull-range* '(6.0 16.0) "Metres from the player it throws a pull.")
(defparameter *rift-swap-range* '(5.0 14.0) "Metres from the player it throws a swap.")
(defparameter *pounce-delay* 0.4 "Seconds after a swap that it blinks in behind the player.")
(defparameter *rift-push-reach* 3.0 "Metres from its body's edge the player must be for a push.")
(defparameter *rift-pull-gap* 0.3 "Metres between its body and the player's where a pull puts them: inside its stab's reach.")
(defparameter *rift-away-walk* '(10.0 25.0)
  "Least and most metres of walking from where they stood to where a push sends the player.")
(defparameter *rift-away-within* 20.0 "Most metres, in a straight line, a push sends the player.")
(defparameter *call-min-distance* 8.0 "Metres an ally must be from the player to be worth calling.")
(defparameter *call-reach* 25.0 "Metres from the riftwalker an ally can be called from.")
(defparameter *call-distance* 2.0 "Metres from the player's body's edge to the called ally's.")
(defparameter *call-cast-time* 1.0 "Seconds from the call's start to the ally stepping through.")
(defparameter *rift-light-color* (vec 0.5 0.65 1.3) "The flash of light where something steps through a rift.")
(defparameter *rift-light-radius* 4.0)
(defparameter *call-light-color* (vec 0.8 1.0 2.2) "The call's sign's lamp, just before the ally steps through.")
(defparameter *call-light-radius* 4.0)

;; A rift in flight, a jagged diamond of void rimmed with light, one strip per colour
;; (tools/recolor_hue.py from one sheet), and the shards it bursts into.
(define-fx-animation rift-pull-flight "sprites/rift/pull" :fps 10 :loop T :size 0.45)
(define-fx-animation rift-swap-flight "sprites/rift/swap" :fps 10 :loop T :size 0.45)
(define-fx-animation rift-push-flight "sprites/rift/push" :fps 10 :loop T :size 0.45)
;; 0.6 m, 48 px a metre, the least the house style allows: its art is coarse, and at 0.8 its
;; pixels stood out against the riftwalker's.
(define-fx-animation rift-burst "sprites/rift/burst" :fps 14 :size 0.6)
;; What is left in the air where something stepped through a rift: a crack as tall as a
;; body tearing open into void, snapping shut and scattering.
(define-fx-animation rift-flash "sprites/rift/flash" :fps 14 :size 1.8)
;; The call's sign under where the ally will step out (tools/draw_rift_sign.py).
(define-fx-animation rift-sign "sprites/rift/sign" :loop T :size (/ 139 64.0))

;; Each rift has its own colour, so the player can tell which is coming.
(define-spell rift-pull (:delivery :projectile :projectile-speed 10.0
                         :projectile-animation 'rift-pull-flight :impact-animation 'rift-burst
                         :light-color (vec 1.4 0.5 2.2) :light-radius 4.0)
  (:teleport-to))

(define-spell rift-swap (:delivery :projectile :projectile-speed 10.0
                         :projectile-animation 'rift-swap-flight :impact-animation 'rift-burst
                         :light-color (vec 2.0 1.7 0.8) :light-radius 4.0)
  (:swap))

(define-spell rift-push (:delivery :projectile :projectile-speed 10.0
                         :projectile-animation 'rift-push-flight :impact-animation 'rift-burst
                         :light-color (vec 0.4 1.6 2.0) :light-radius 4.0)
  (:teleport-away))

(define-shader-entity riftwalker (ability-user creature)
  ((blink-cooldown :initform 0.0 :accessor blink-cooldown :documentation "Seconds before it can blink again.")
   (blink-timer :initform 5.0 :accessor blink-timer
                :documentation "Seconds of hunting until it blinks of its own accord.")
   (pounce :initform 0.0 :accessor pounce
           :documentation "Seconds until it blinks in behind the player after a swap; 0 for none.")
   (call-target :initform NIL :accessor call-target :documentation "The ally it is calling.")
   (call-point :initform (vec 0 0 0) :reader call-point
               :documentation "Where on the floor the ally it is calling will step out.")
   (flurry-step :initform -1 :accessor flurry-step
                :documentation "The Rift Lord's flurry: the next of its blinks and stabs (-1 for none running).")
   (flurry-clock :initform 0.0 :accessor flurry-clock :documentation "Seconds since the flurry's release.")
   (flurry-spot :initform (vec 0 0 0) :accessor flurry-spot
                :documentation "Where the flurry's next blink comes out; marked by a rift sign.")
   (flurry-sign :initform NIL :accessor flurry-sign :documentation "That sign.")))

(define-monster riftwalker
  ;; Sliced at 115 px tall, so its art pixels are the imp's size (96 px for 1.5 m).
  :sprites ("riftwalker" :height *riftwalker-height* :px 115
            :strips (;; A prowling stalk, four frames per view; its cells are 120 px tall for the rise
                     ;; on the passing frames, the standing riftwalker 115 px. The frame follows the
                     ;; distance walked (STRIDE).
                     (walk-animation "walk" :loop T :cell 120)
                     ;; A low, quick thrust of the dagger: wind-up, lunge, strike, recover. Four
                     ;; frames per view; its cells are 114 px tall, the riftwalker crouched lower than
                     ;; standing (115 px) in all of them. The frames run on the stab's frame times, so
                     ;; :FPS is unused.
                     (NIL "stab" :cell 114)
                     ;; The rift torn open in the left hand and thrown (every rift and the call):
                     ;; gather, the crack held up (what the call's cast holds), release, recover. Its
                     ;; cells are 126 px tall to fit the rift held over the hood.
                     (NIL "cast" :cell 126)
                     ;; The flinch: jolt, then stagger, two frames per view over *STAGGER-TIME*.
                     ;; Its boss's roar as it turns at half health (turn.lisp): front view only.
                     (NIL "roar" :cell 126)
                     (hurt-animation "hurt" :cell 120)
                     ;; The mask cracks, the dagger falls, and it folds to the floor face down: the
                     ;; corpse. Front view only; its cells are 120 px tall, the jolted riftwalker in
                     ;; frame 1 at the turnaround's 115.
                     (death-animation "death" :fps 9 :cell 120)))
  :stats (max-health 45
          ;; Its casts are hard to break with a blow: a sidestep is the answer to a rift.
          pain-chance 11
          attack-damage '(6 10)
          attack-reach 0.8
          cast-offset -0.25
          walk-speed 1.3
          chase-speed 2.6
          wander-radius 3.0
          flanks T
          gibs '((:flesh 0 0 1 1 2 4 5 6 6 7)))
  ;; The stab first: an ability with no spell answers ATTACK-SPELL with the first's, so it stays a
  ;; melee attacker. Only it has a wind-up's sound: the rifts sound as they leave (*SPELL-SOUNDS*).
  :abilities ((:stab :animation 'riftwalker-stab :sound :riftwalker-stab
                     :frame-times '(0.3 0.1 0.2 0.3) :hit-frame 2 :pause 0.5)
              ;; A pull or a swap leads straight into the stab: a short pause after.
              (:pull :spell 'rift-pull :animation 'riftwalker-cast
                     :frame-times '(0.35 0.35 0.2 0.3) :hit-frame 2 :pause 0.2 :cooldown 8.0 :first 0.0)
              (:swap :spell 'rift-swap :animation 'riftwalker-cast
                     :frame-times '(0.35 0.35 0.2 0.3) :hit-frame 2 :pause 0.2 :cooldown 10.0 :first 0.0)
              (:push :spell 'rift-push :animation 'riftwalker-cast
                     :frame-times '(0.25 0.25 0.2 0.3) :hit-frame 2 :pause 0.6 :cooldown 12.0 :first 0.0)
              (:call :animation 'riftwalker-cast
                     :frame-times (list 0.3 (- *call-cast-time* 0.3) 0.25 0.35)
                     :hit-frame 2 :pause 0.6 :cooldown 14.0 :first 0.0)
              ;; The Rift Lord's alone, from its phase two: the rift held up through the wind-up, then
              ;; the blinks and stabs run on their own clock (the flurry, below), so the frames after
              ;; the release are a moment.
              (:flurry :animation 'riftwalker-cast
                       :frame-times '(0.3 0.5 0.01 0.01) :hit-frame 2 :pause 0.0 :cooldown 9.0 :first 0.0))
  :sounds (:alert :riftwalker-alert :pain :riftwalker-pain :death :riftwalker-death :step :step-light)
  :gold 12
  :elite elite-riftwalker
  ;; Its announced moves, as a boss (omens.lisp): their labels and omens.
  :tells ((:pull "Rift pull" :guard) (:swap "Rift swap" :guard) (:push "Rift push" :guard)
          (:call "Call" :strike) (:flurry "Rift flurry" :strike))
  :boss (riftwalker-boss :title "Rift Lord" :scale 1.6 :strip riftwalker-cast :gold 120
                         :kit (:roar (riftwalker-roar :front) :second (:summon :fire-volley) :phase-two :minion-swap :room :gutter :turn 3.0 :rear 1.25)
                         :names (("Ves" "Ny" "Ix" "Sol" "Quel" "Thae") ("per" "ane" "ith" "oss" "aris" "ol"))))

;; A melee hunter, but its casts turn after the player until they leave, as a caster's do.
(defmethod ranged-p ((riftwalker riftwalker))
  (and (eq (brain riftwalker) :attacking)
       (not (eq :stab (ability-name (current-ability riftwalker))))))

;; Its rifts are meant for the player: they pass through every creature on the way.
(defmethod spares-p ((riftwalker riftwalker) target) T)

(defun random-between (range)
  (destructuring-bind (lo hi) range
    (+ lo (* (- hi lo) (/ (random 1000 *roll-random*) 1000.0)))))

;;; Where a rift puts things.

(defun actor-step (actor)
  (if (typep actor 'player) *step-height* (step-height actor)))

(defun bearing (from to)
  "The yaw from point FROM toward point TO."
  (atan (- (vx to) (vx from)) (- (vz from) (vz to))))

(defun spot-around (centre yaw distance actor &key sight-of from)
  "A free spot for ACTOR's body DISTANCE metres from CENTRE, as near the bearing YAW as can
be: in sight of SIGHT-OF if given, on FROM's side of the arena's walls. Or NIL."
  (loop for turn in '(0.0 0.5 -0.5 1.0 -1.0 1.6 -1.6 2.3 -2.3 3.1)
        for a = (+ yaw turn)
        for p = (vec (+ (vx centre) (* distance (sin a))) (vy centre) (- (vz centre) (* distance (cos a))))
        for to = (free-spot p (body-radius actor) (body-height actor) :search 1 :ignore actor
                                                                        :sight-of sight-of :from (or from centre))
        when to return to))

(defun spot-away (actor)
  "A free spot ACTOR can walk back from, *RIFT-AWAY-WALK* metres of walking away from where
it stands and no more than *RIFT-AWAY-WITHIN* in a straight line, dry, on its side of the
arena's walls. Or NIL."
  (let* ((*nav-hazards* :avoid)
         (from (body-feet actor))
         (r (body-radius actor))
         (h (body-height actor)))
    (destructuring-bind (least most) *rift-away-walk*
      (car (last (nav-reachable-spot from r h (actor-step actor)
                                     :within *rift-away-within* :min-distance least :max-walk most
                                     :test (lambda (p)
                                             (and (same-arena-side-p from p (+ r 0.5))
                                                  (fits-at-p (vx p) (+ (vy p) 0.01) (vz p) r h)
                                                  (not (body-overlapping (vx p) (+ (vy p) 0.05) (vz p) (float r 0f0)
                                                                         (- (float h 0f0) 0.05) actor))))))))))

;;; Moving through a rift.

(defgeneric teleport-actor (actor to &key yaw)
  (:documentation "Put ACTOR at the floor point TO at once, turned to YAW if given."))

(defmethod teleport-actor ((player player) to &key yaw)
  (teleport-player player to :yaw yaw))

(defmethod teleport-actor ((creature creature) to &key yaw)
  (clear-whirl creature)
  (v<- (location creature) to)
  (let ((kb (momentum creature))) (setf (vx kb) 0.0 (vy kb) 0.0 (vz kb) 0.0))
  (when yaw
    (setf (facing creature) (float yaw 0f0)))
  (stop-walking creature 0.25))

(defun rift-flash (actor container)
  "Light and a burst at the middle of ACTOR's body, where it is stepping through a rift. Not
for the player, whose view flashes instead: the burst would stand in front of the camera."
  (when (and container (not (typep actor 'player)))
    (let ((feet (body-feet actor)))
      (attach-glow (spawn-fx 'rift-flash (vec (vx feet) (+ (vy feet) (* 0.5 (body-height actor))) (vz feet)) container)
                   *rift-light-color* *rift-light-radius*))))

(defun rift-spot-ok-p (actor to)
  "True if a rift may put ACTOR at TO: a floor of the nav grid under it, within a step, its body
touching no solid, and on ACTOR's side of the arena's walls. A push once put the player in an
arena's groove overlapping its rim, inside the floor slab, and collision pushed them out through
it past the walls, and they fell out of the world."
  (let ((floor (and *nav-grid* (nav-floor-at (vx to) (+ (vy to) 0.2) (vz to)))))
    (and floor
         (< (abs (- floor (vy to))) 0.5)
         (fits-at-p (vx to) (+ (vy to) 0.01) (vz to) (body-radius actor) (body-height actor))
         (same-arena-side-p (body-feet actor) to 0.0))))

(defun rift-move (actor to &key yaw (container (and *player* (container *player*))))
  "Step ACTOR through a rift to TO, a flash where it leaves and where it arrives. True if it went;
a TO that RIFT-SPOT-OK-P refuses is logged with a backtrace, and nothing moves."
  (cond ((rift-spot-ok-p actor to)
         (rift-flash actor container)
         (play-sound :rift-blink (vcopy (body-feet actor)))
         (teleport-actor actor to :yaw yaw)
         (rift-flash actor container)
         (play-sound :rift-blink (vcopy (body-feet actor)))
         T)
        (T
         (v:warn :hexmaw "A rift refused to move ~a from ~a to ~a: no floor there, or across the arena's walls.~%~a"
                 (type-of actor) (body-feet actor) to
                 (with-output-to-string (s) (sb-debug:print-backtrace :count 15 :stream s)))
         NIL)))

;;; The rifts' effects, on the player, and on a creature one strikes once a knight's shield has
;;; sent it back as the knight's own.

(defun rift-stopped-p (target source)
  "True if TARGET, the player, stops the rift SOURCE brings with a raised shield; or TARGET
is a creature that nothing moves (a sleeping boss)."
  (if (typep target 'player)
      (and (not (effect-unblockable-p source)) (shield-blocks-p target (effect-origin source)))
      (or (dormant-p target) (dead target))))

(defun live-caster (source)
  (let ((caster (caster source)))
    (and (typep caster 'creature) (not (dead caster)) caster)))

;; What each rift does to what it strikes, or to the player stepping into a lingering one (below).

(defun rift-pull-move (caster target)
  "Put TARGET in front of CASTER, turned to it. True if it went."
  (let* ((at (location caster))
         (to (spot-around at (bearing at (body-feet target))
                          (+ (body-radius caster) (body-radius target) *rift-pull-gap*) target
                          :sight-of at :from (body-feet target))))
    (when (and to (rift-move target to :yaw (bearing to at)))
      (when (typep caster 'riftwalker)
        (face-target caster))
      T)))

(defun rift-push-move (target)
  "Send TARGET off to a spot a walk away (SPOT-AWAY). True if it went."
  (let ((to (spot-away target)))
    (and to (rift-move target to))))

(defun rift-swap-move (caster target)
  "Trade CASTER's and TARGET's places, TARGET keeping its facing; a riftwalker then blinks in
behind it (POUNCE). True if they went."
  (let* ((here (vcopy (body-feet target)))
         (there (vcopy (location caster)))
         (to-there (free-spot there (body-radius target) (body-height target) :search 1 :ignore caster
                                                                               :from here))
         (to-here (free-spot here (body-radius caster) (body-height caster) :search 1 :ignore target
                                                                             :from there)))
    (when (and to-there to-here (rift-spot-ok-p target to-there) (rift-spot-ok-p caster to-here))
      ;; The target keeps its facing, so the caster ends up behind it.
      (rift-move target to-there)
      (rift-move caster to-here :yaw (bearing to-here to-there))
      (when (and (typep caster 'riftwalker) (eq target (hunt-target caster)))
        (setf (pounce caster) *pounce-delay*))
      T)))

(defmethod apply-effect ((kind (eql :teleport-to)) effect target source)
  (let ((caster (live-caster source)))
    (unless (or (null caster) (rift-stopped-p target source))
      (rift-pull-move caster target))))

(defmethod apply-effect ((kind (eql :teleport-away)) effect target source)
  (unless (rift-stopped-p target source)
    (rift-push-move target)))

(defmethod apply-effect ((kind (eql :swap)) effect target source)
  (let ((caster (live-caster source)))
    (unless (or (null caster) (rift-stopped-p target source))
      (rift-swap-move caster target))))

;;; The blink.

(defun can-blink-p (riftwalker)
  (and (not (dead riftwalker))
       ;; Not out of a boss's window after a move (omens.lisp).
       (not (and (typep riftwalker 'boss) (< 0 (spent riftwalker))))
       (not (dormant-p riftwalker))
       (<= (blink-cooldown riftwalker) 0)
       (not (whirl riftwalker))
       (not (flung riftwalker))
       (not (afloat-p riftwalker))
       (<= (rising riftwalker) 0)
       (let ((target (hunt-target riftwalker)))
         (and target (target-live-p target)))))

(defun blink-spot (riftwalker)
  "A random free spot *BLINK-RANGE* metres from RIFTWALKER, with a clear line from it and to
what it hunts, and not on top of that. Or NIL."
  (let* ((loc (location riftwalker))
         (target (hunt-target riftwalker))
         (feet (body-feet target))
         (start (* 2 pi (/ (random 360 *roll-random*) 360.0)))
         (d (random-between *blink-range*)))
    (loop for i below 8
          for yaw = (+ start (* i (/ pi 4)))
          for p = (vec (+ (vx loc) (* d (sin yaw))) (vy loc) (- (vz loc) (* d (cos yaw))))
          for to = (free-spot p (body-radius riftwalker) (sprite-height riftwalker)
                              :search 1 :ignore riftwalker :sight-of feet :from loc)
          when (and to
                    (clear-path-p loc to 1.0)
                    (< (+ (body-radius riftwalker) (body-radius target) 1.0)
                       (sqrt (+ (expt (- (vx to) (vx feet)) 2) (expt (- (vz to) (vz feet)) 2)))))
            return to)))

(defun pounce-spot (riftwalker)
  "A free spot right behind what RIFTWALKER hunts, in its stab's reach; or NIL."
  (let* ((target (hunt-target riftwalker))
         (feet (and target (body-feet target))))
    (when feet
      (spot-around feet (+ (target-facing target) pi) (+ (body-radius riftwalker) (body-radius target) 0.3) riftwalker
                   :sight-of feet :from feet))))

(defun blink (riftwalker &optional (to (blink-spot riftwalker)))
  "Step RIFTWALKER through a rift to TO, by default a random spot near it, breaking off
whatever it was doing. True if it went."
  (when to
    (setf (blink-cooldown riftwalker) *blink-cooldown*
          (blink-timer riftwalker) (random-between *blink-interval*)
          (stagger riftwalker) 0.0
          (call-target riftwalker) NIL)
    (rift-move riftwalker to :container (container riftwalker))
    (face-target riftwalker)
    T))

(defmethod react-to-hit ((riftwalker riftwalker))
  (when (and (can-blink-p riftwalker) (< (random 100 *roll-random*) *blink-dodge-chance*))
    (blink riftwalker)))

(defmethod evade-projectile ((riftwalker riftwalker) projectile)
  (when (and (can-blink-p riftwalker) (< (random 100 *roll-random*) *blink-evade-chance*))
    (setf (alert riftwalker) (max (alert riftwalker) (alert-time)))
    (blink riftwalker)))

;; As a boss, the Rift Lord reacts to where the player stands, never to a press (omens.lisp): no
;; blink when hit, no evading a projectile.
(defmethod react-to-hit ((boss riftwalker-boss)) NIL)
(defmethod evade-projectile ((boss riftwalker-boss) projectile)
  (declare (ignore projectile))
  NIL)

;;; The Rift Lord's signature marks: through the wind-up of its pull, swap or push, a rift sign at
;;; each end of the move (omens.lisp's :RIFTS), the player's feet and where they would be put (the pull's
;;; spot in front of it, the swap's its own feet; a push's end is found only as it strikes). Its phase
;;; two: it swaps places with one of its minions (a Strike: hit it in the wind-up), and with none
;;; standing it calls them instead.

(defmethod power-mark ((boss riftwalker-boss) name)
  (case name
    ((:pull :swap :push :minion-swap) (list :rifts))
    (T (call-next-method))))

;;; Its second power may be the Rift volley: the boss's volley (boss.lisp's :FIRE-VOLLEY) as five
;;; rifts, each a pull, swap or push drawn as it leaves, so which one comes at the player can't be
;;; known. A sidestep through the fan or a raised shield is the answer; one that strikes moves them,
;;; and the rest fly past.

(defparameter *rift-volley-spells* '(rift-pull rift-swap rift-push))

(defmethod boss-volley ((boss riftwalker-boss))
  (values (lambda (i)
            (declare (ignore i))
            (nth (random (length *rift-volley-spells*) *roll-random*) *rift-volley-spells*))
          "Rift volley"))

;;; Lingering rifts: a rift of the Rift Lord's that misses (bursting on a wall, a floor or a pillar,
;;; striking no one) stays open on the floor nearest where it burst for *RIFT-LINGER* seconds, a rift
;;; hanging over a low curtain in its colour. The player stepping into one gets what it would have
;;; done: violet pulls them to the boss, gold swaps them with it, cyan sends them off. So sidestepping
;;; still answers a rift, but every miss mines the floor. Only the player sets one off, and only its
;;; boss's: a minion's rifts don't linger.

(defparameter *rift-linger* 6.0 "Seconds a missed rift stays open on the floor.")
(defparameter *rift-linger-arm* 0.5 "Seconds after it opens before stepping in sets it off.")
(defparameter *rift-linger-reach* 0.55 "Metres across from its middle to the edge of a lingering rift.")
(defparameter *rift-linger-height* 0.8 "Metres over the floor the rift hangs.")
(defparameter *rift-linger-close* 0.5 "Seconds it takes to close at the end, shrinking.")
(defparameter *max-lingering-rifts* 8 "Most open at once; the oldest closes for a new one.")

(define-shader-entity lingering-rift (fx-sprite)
  ((kind :initarg :kind :initform 'rift-pull :accessor rift-kind :documentation "The rift spell's name.")
   (caster :initarg :caster :initform NIL :accessor caster)
   (floor-point :initarg :floor-point :initform (vec 0 0 0) :accessor floor-point)
   (curtain :initform NIL :accessor rift-curtain)))

(defmethod saved-slots append ((rift lingering-rift))
  '(kind caster floor-point))

(defun lingering-rifts ()
  (let ((rifts ()))
    (when (and +main+ (scene +main+))
      (for:for ((entity over (scene +main+)))
        (when (and (typep entity 'lingering-rift) (container entity))
          (push entity rifts))))
    rifts))

(defun rift-color (kind)
  (light-color (find-spell kind)))

(defun open-lingering-rift (kind at caster container)
  "Open a lingering rift of KIND (a rift spell's name) on the floor nearest AT, where the player's
body fits, on CASTER's side of the arena's walls. NIL if there is no such floor near."
  (let ((spot (free-spot at *player-radius* *player-height* :search 3 :from (location caster))))
    (when spot
      (let ((open (sort (lingering-rifts) #'> :key #'age)))
        (when (<= *max-lingering-rifts* (length open))
          (close-lingering-rift (first open))))
      (let ((rift (make-instance 'lingering-rift :kind kind :caster caster :floor-point (vcopy spot)
                                                 :location (vec (vx spot) (+ (vy spot) *rift-linger-height*) (vz spot))
                                                 :animation (find-fx-animation (projectile-animation (find-spell kind))))))
        (enter rift container)
        (attach-glow rift (v* (rift-color kind) 0.6) 3.0)
        (play-sound :rift-blink (vcopy spot))
        rift))))

(defun close-lingering-rift (rift)
  (when (container rift)
    (spawn-fx 'rift-burst (vcopy (location rift)) (container rift))
    (despawn rift)))

(defmethod leave :after ((rift lingering-rift) container)
  (when (rift-curtain rift)
    (despawn (rift-curtain rift))
    (setf (rift-curtain rift) NIL)))

(defun rift-linger-strength (rift)
  "How open RIFT is, 0 to 1: growing over its arming time, shrinking over its last moments."
  (let ((age (age rift)))
    (max 0.0 (min 1.0 (/ age *rift-linger-arm*) (/ (- *rift-linger* age) *rift-linger-close*)))))

(defun player-in-rift-p (rift)
  (let* ((feet (feet *player*))
         (p (floor-point rift)))
    (and (< (+ (expt (- (vx feet) (vx p)) 2) (expt (- (vz feet) (vz p)) 2))
            (expt (+ *rift-linger-reach* *player-radius*) 2))
         (< -0.5 (- (vy feet) (vy p)) 1.0))))

(defun step-into-rift (rift)
  "The player has stepped into RIFT: it does to them what its rift would have, and closes."
  (let ((caster (caster rift)))
    (when (and caster (not (dead caster)) (container caster))
      (case (rift-kind rift)
        (rift-pull (rift-pull-move caster *player*))
        (rift-swap (rift-swap-move caster *player*))
        (rift-push (rift-push-move *player*))))
    (close-lingering-rift rift)))

(define-handler (lingering-rift tick :after) ()
  (let ((caster (caster lingering-rift))
        (k (rift-linger-strength lingering-rift)))
    ;; Its sprite grows in and shrinks away; its curtain marks the floor it covers.
    (let* ((s (scaling lingering-rift))
           (animation (sprite-animation lingering-rift))
           (atlas (animation-atlas animation))
           (h (* (max 0.01 k) (float (animation-size animation) 0f0))))
      (setf (vx s) (* h (/ (getf atlas :cell-width) (getf atlas :cell-height))) (vy s) h))
    (when (and (null (rift-curtain lingering-rift)) (container lingering-rift))
      (let ((color (rift-color (rift-kind lingering-rift))))
        (setf (rift-curtain lingering-rift)
              (make-instance 'aurora :centre (vcopy (floor-point lingering-rift)) :radius *rift-linger-reach*
                                     :colors (mark-colors (v/ color (max (vx color) (vy color) (vz color))))
                                     :spin 0.6 :twist 0.15))
        (enter (rift-curtain lingering-rift) (container lingering-rift))))
    (let ((curtain (rift-curtain lingering-rift)))
      (when curtain
        (setf (aurora-height curtain) 0.7
              (aurora-strength curtain) (* 0.8 k))))
    (unless (frozen-p)
      (cond ((or (null caster) (dead caster) (<= *rift-linger* (age lingering-rift)))
             (close-lingering-rift lingering-rift))
            ((and *player* (<= *rift-linger-arm* (age lingering-rift)) (player-in-rift-p lingering-rift)
                  (not (whirl *player*)))
             (step-into-rift lingering-rift))))))

(defun rift-missed (name at caster container victim)
  (when (and (null victim) (typep caster 'riftwalker-boss) (not (dead caster)) container)
    (open-lingering-rift name at caster container)))

(defmethod spell-impact ((name (eql 'rift-pull)) spell at caster container victim)
  (rift-missed name at caster container victim))
(defmethod spell-impact ((name (eql 'rift-swap)) spell at caster container victim)
  (rift-missed name at caster container victim))
(defmethod spell-impact ((name (eql 'rift-push)) spell at caster container victim)
  (rift-missed name at caster container victim))

;;; Its phase two adds the Rift flurry, a move of its kind's own (a Strike: a good blow in the
;;; wind-up breaks it): the rift held up, a sign where it will come out behind the player; then it
;;; blinks there and stabs, and twice more, to one side and the other, each next spot's sign showing
;;; *FLURRY-LEAD* before it comes out. Keep moving, or turn the raised shield to the sign.

(defparameter *flurry-blinks* 3 "Blinks, each followed by a stab, in a flurry.")
(defparameter *flurry-beat* 0.6 "Seconds from one of the flurry's blinks to the next.")
(defparameter *flurry-strike-delay* 0.2 "Seconds from a blink to its stab.")
(defparameter *flurry-range* 12.0 "Most metres off the player may be for a flurry to start.")
(defparameter *flurry-gap* 0.3 "Metres between its body and the player's where it comes out.")
(defparameter *flurry-damage-scale* 0.7 "Each of the flurry's stabs against its plain stab.")

(defun flurry-running-p (riftwalker)
  (and (typep riftwalker 'riftwalker) (<= 0 (flurry-step riftwalker))))

(defun flurry-winding-p (riftwalker)
  (and (typep riftwalker 'riftwalker)
       (eq (brain riftwalker) :attacking)
       (eq :flurry (ability-name (current-ability riftwalker)))
       (winding-up-p riftwalker)))

(defun flurry-active-p (riftwalker)
  "True while RIFTWALKER's flurry winds up or runs: how long its sign stays."
  (and (not (dead riftwalker))
       (or (flurry-winding-p riftwalker) (flurry-running-p riftwalker))))

(defun flurry-blink-time (k) (* k *flurry-beat*))
(defun flurry-stab-time (k) (+ (* k *flurry-beat*) *flurry-strike-delay*))

(defun choose-flurry-spot (riftwalker k)
  "Where RIFTWALKER's Kth blink of a flurry comes out, round what it hunts: the first behind it, the
second to a side at random, the third to the other side from where it stands then. Or NIL."
  (let* ((target (hunt-target riftwalker))
         (feet (and target (body-feet target))))
    (when feet
      (let* ((facing (target-facing target))
             (side (if (= k 1)
                       (if (zerop (random 2 *roll-random*)) 1.0 -1.0)
                       ;; Away from the side it is on now, measured round the player's facing.
                       (let ((rel (- (bearing feet (location riftwalker)) facing)))
                         (if (< 0 (sin rel)) -1.0 1.0))))
             (yaw (+ facing (if (= k 0) pi (* side (/ pi 2))))))
        (spot-around feet yaw (+ (body-radius riftwalker) (body-radius target) *flurry-gap*) riftwalker
                     :sight-of feet :from feet)))))

(defun begin-flurry (riftwalker)
  "Start RIFTWALKER's flurry if there is somewhere for its first blink. True if it started."
  (let ((spot (choose-flurry-spot riftwalker 0)))
    (when spot
      (v<- (flurry-spot riftwalker) spot)
      (setf (flurry-step riftwalker) -1)
      (start-ability riftwalker :flurry)
      T)))

(defun release-flurry (riftwalker)
  (setf (flurry-step riftwalker) 0
        (flurry-clock riftwalker) 0.0)
  (run-flurry riftwalker 0.0))

(defun flurry-blink (riftwalker)
  (let* ((target (hunt-target riftwalker))
         (to (flurry-spot riftwalker)))
    (unless (and target (rift-spot-ok-p riftwalker to))
      ;; Something stands there now, or the player has gone: the nearest spot round them that will do.
      (setf to (and target (spot-around (body-feet target) (bearing (body-feet target) to)
                                        (+ (body-radius riftwalker) (body-radius target) *flurry-gap*) riftwalker
                                        :sight-of (body-feet target) :from (body-feet target)))))
    (when to
      (rift-move riftwalker to :yaw (and target (bearing to (body-feet target))) :container (container riftwalker)))))

(defun flurry-stab (riftwalker)
  (let ((target (hunt-target riftwalker)))
    (play-sound :riftwalker-stab (vcopy (location riftwalker)))
    (when (and target (target-live-p target)
               (target-within-p riftwalker (attack-reach riftwalker) target)
               (< (target-angle riftwalker target) (attack-arc riftwalker))
               (clear-path-p (location riftwalker) (body-feet target) 1.0))
      (strike-target target (max 1 (round (* *flurry-damage-scale* (roll (attack-damage riftwalker)))))
                     (location riftwalker) :guard-break (guard-break riftwalker) :by riftwalker))))

(defun run-flurry (riftwalker dt)
  "Run RIFTWALKER's flurry DT seconds on: its blinks and stabs as their times come. Broken off by a
flinch, a reel, sleep or death."
  (cond ((or (dead riftwalker) (creature-hurting-p riftwalker) (dormant-p riftwalker))
         (setf (flurry-step riftwalker) -1))
        (T
         (incf (flurry-clock riftwalker) (* dt (if (typep riftwalker 'boss) (attack-speed riftwalker) 1.0)))
         (loop for step = (flurry-step riftwalker)
               while (<= 0 step)
               for k = (floor step 2)
               do (cond ((<= (* 2 *flurry-blinks*) step)
                         (setf (flurry-step riftwalker) -1))
                        ((< (flurry-clock riftwalker) (if (evenp step) (flurry-blink-time k) (flurry-stab-time k)))
                         (return))
                        (T
                         (if (evenp step)
                             (flurry-blink riftwalker)
                             (progn
                               (flurry-stab riftwalker)
                               (when (< (1+ k) *flurry-blinks*)
                                 (let ((next (choose-flurry-spot riftwalker (1+ k))))
                                   (when next (v<- (flurry-spot riftwalker) next))))))
                         (incf (flurry-step riftwalker)))))
         ;; It stands while the flurry runs: no walking, no blow of its own between.
         (when (flurry-running-p riftwalker)
           (if (eq (brain riftwalker) :idle)
               (setf (idle-timer riftwalker) (max (idle-timer riftwalker) 0.1))
               (stop-walking riftwalker 0.1))))))

(defun flurry-sign-progress (riftwalker)
  "How far the flurry's next blink is drawn in, 0 to 1."
  (if (flurry-running-p riftwalker)
      (let* ((step (flurry-step riftwalker))
             (k (floor step 2)))
        (if (and (evenp step) (< 0 k))
            (min 1.0 (max 0.0 (/ (- (flurry-clock riftwalker) (flurry-stab-time (1- k)))
                                 (- *flurry-beat* *flurry-strike-delay*))))
            1.0))
      (if (and (typep riftwalker 'boss) (move riftwalker))
          (move-progress riftwalker (move riftwalker))
          1.0)))

(defun flurry-sign-shown-p (riftwalker)
  "True while the next blink is yet to come: through the wind-up, and from each stab to the blink after."
  (or (flurry-winding-p riftwalker)
      (and (flurry-running-p riftwalker) (evenp (flurry-step riftwalker)) (< 0 (flurry-step riftwalker)))))

;; Its stab's frames through the flurry: the lunge out of the rift, the strike, the recovery.
(defmethod show-own-pose ((riftwalker riftwalker) squash)
  (if (flurry-running-p riftwalker)
      (let* ((step (flurry-step riftwalker))
             (k (max 0 (floor (1- step) 2)))
             (e (- (flurry-clock riftwalker) (flurry-blink-time k))))
        (show-view-frame riftwalker 'riftwalker-stab
                         (cond ((< e *flurry-strike-delay*) 1) ((< e (+ *flurry-strike-delay* 0.15)) 2) (T 3))
                         squash)
        T)
      (call-next-method)))

(defmethod move-in-progress-p ((riftwalker riftwalker))
  (or (flurry-running-p riftwalker) (call-next-method)))

;; Where the flurry comes out next: the rift sign, lying on the floor, drawn in as its blink nears.
(define-shader-entity flurry-sign (blink-sign)
  ((lamp :initform NIL :accessor sign-lamp)))

(defmethod leave :after ((sign flurry-sign) container)
  (when (sign-lamp sign)
    (remove-lamp (sign-lamp sign))
    (setf (sign-lamp sign) NIL)))

;; One sign a blink, made as its lead begins where the blink will come out, gone once it has come.
(define-handler (flurry-sign tick) ()
  (let* ((boss (caster flurry-sign))
         (atlas (animation-atlas (sprite-animation flurry-sign)))
         (count (getf atlas :frames)))
    (cond ((not (and boss (container boss) (flurry-active-p boss) (flurry-sign-shown-p boss)
                     ;; Its blink's: a lead moved on within a tick leaves it at the spot before.
                     (< (vdistance (centre flurry-sign) (flurry-spot boss)) 0.01)))
           (despawn flurry-sign))
          (T
           (let ((k (flurry-sign-progress boss))
                 (c (centre flurry-sign)))
             (when (and (null (sign-lamp flurry-sign)) (container flurry-sign))
               (setf (sign-lamp flurry-sign)
                     (add-lamp (vec (vx c) (+ (vy c) 0.6) (vz c)) (vec 0 0 0) *call-light-radius* :flicker 0.2)))
             (let ((lamp (sign-lamp flurry-sign)))
               (when lamp
                 (let ((color (color lamp)))
                   (setf (vx color) (* k (vx *call-light-color*)) (vy color) (* k (vy *call-light-color*))
                         (vz color) (* k (vz *call-light-color*))))))
             (strip-uv (frame-uv flurry-sign) atlas (min (1- count) (floor (* k count))) count))))))

(defun update-flurry-sign (riftwalker)
  "Make RIFTWALKER's flurry sign while its next blink is yet to come and it has none."
  (when (and (flurry-active-p riftwalker) (flurry-sign-shown-p riftwalker) (container riftwalker)
             (not (and (flurry-sign riftwalker) (container (flurry-sign riftwalker))
                       (< (vdistance (centre (flurry-sign riftwalker)) (flurry-spot riftwalker)) 0.01))))
    (let ((spot (flurry-spot riftwalker)))
      (setf (flurry-sign riftwalker)
            (make-instance 'flurry-sign :caster riftwalker :centre (vcopy spot) :location (vcopy spot)
                                        :animation (find-fx-animation 'rift-sign)))
      (enter (flurry-sign riftwalker) (container riftwalker)))))

(defun rift-end (boss i)
  "The Ith end of BOSS's rift move marked now: (values X Y Z), or NIL if there is none."
  (let ((target (hunt-target boss))
        (move (move boss))
        (point NIL))
    (cond ((eq move :minion-swap)
           (let ((minion (call-target boss)))
             (setf point (if (= i 0)
                             (location boss)
                             (and minion (not (dead minion)) (location minion))))))
          ((null target))
          ((= i 0) (setf point (body-feet target)))
          ((eq move :swap) (setf point (location boss)))
          ((eq move :pull)
           (let* ((loc (location boss))
                  (yaw (bearing loc (body-feet target)))
                  (d (+ (body-radius boss) (body-radius target) *rift-pull-gap*)))
             (return-from rift-end
               (values (+ (vx loc) (* d (sin yaw))) (vy loc) (- (vz loc) (* d (cos yaw))))))))
    (and point (values (vx point) (vy point) (vz point)))))

(defun rift-end-count (boss)
  (if (eq (move boss) :push) 1 2))

(defparameter *minion-swap-reach* 5.0 "Metres from the Rift Lord the player must be for it to swap with a minion.")

(defun swap-minion (boss)
  "The minion of BOSS's furthest from what it hunts, on its side of the arena, or NIL."
  (let ((target (hunt-target boss))
        (best NIL) (far -1.0))
    (loop for c across *creatures*
          do (when (and (summoned c) (eq (summoner c) boss) (not (dead c)) (not (whirl c)) (not (flung c))
                        (same-arena-side-p (location boss) (location c) 0.5))
               (let ((d (if target (vdistance (location c) (body-feet target)) 0.0)))
                 (when (< far d)
                   (setf far d best c)))))
    best))

(define-boss-power :minion-swap
  :label "Rift swap" :cooldown 9.0 :frame-times '(0.35 0.75 0.15 0.35) :pause 0.8 :omen :strike
  :deny '(:rooted)
  :band (constantly (list :near 0.0 *minion-swap-reach*))
  :usable (lambda (boss) (or (swap-minion boss) (< (live-minions boss) *boss-max-minions*)))
  :start (lambda (boss)
           (let ((minion (swap-minion boss)))
             (cond (minion
                    (setf (call-target boss) minion)
                    (start-power-attack boss :minion-swap)
                    (play-sound :rift-call (location minion))
                    T)
                   ;; None to trade places with: it calls them.
                   (T (begin-summon boss)))))
  :release (lambda (boss) (swap-with-minion boss)))

(defun swap-with-minion (boss)
  "The rift swap's release: BOSS and the minion it chose trade places."
  (let ((minion (call-target boss)))
    (setf (call-target boss) NIL)
    (when (and minion (not (dead minion)))
      (let* ((here (vcopy (location boss)))
             (there (vcopy (location minion)))
             (target (hunt-target boss)))
        (rift-move minion here :yaw (and target (bearing here (body-feet target))) :container (container boss))
        (rift-move boss there :yaw (and target (bearing there (body-feet target))) :container (container boss))
        (setf (path boss) ())))))

;;; The call.

(defun callable-p (riftwalker c)
  (and (not (eq c riftwalker))
       (not (rooted-p c))
       (not (dead c))
       (not (dormant-p c))
       (not (typep c 'boss))
       (attacker-p c)
       (eq (allegiance c) (allegiance riftwalker))
       (not (hostile-p riftwalker c))
       (<= (rising c) 0)
       (not (whirl c))
       (not (flung c))
       (not (afloat-p c))
       (< *call-min-distance* (target-distance c (hunt-target riftwalker)))
       ;; Never through the arena's walls: a sealed arena keeps out who isn't in it.
       (same-arena-side-p (location riftwalker) (location c) 0.5)
       ;; Not one another riftwalker is calling already.
       (loop for other across *creatures*
             never (and (typep other 'riftwalker) (not (eq other riftwalker)) (eq c (call-target other))))))

(defun call-spot (riftwalker c)
  "Where an ally C called to what RIFTWALKER hunts steps out: in front of it, in its sight, but
to the side of the way from RIFTWALKER to it, so it doesn't stand in the riftwalker's line."
  (let* ((target (hunt-target riftwalker))
         (feet (body-feet target))
         (facing (target-facing target))
         (toward (bearing feet (location riftwalker)))
         ;; Of the player's front quarters, the one further from the riftwalker.
         (yaw (if (< (angle-between (+ facing 0.8) toward) (angle-between (- facing 0.8) toward))
                  (- facing 0.8)
                  (+ facing 0.8))))
    (spot-around feet yaw (+ (body-radius target) (body-radius c) *call-distance*) c
                 :sight-of feet :from feet)))

(defun ally-to-call (riftwalker)
  "The ally nearest RIFTWALKER worth calling to what it hunts, within *CALL-REACH*, and the spot
it would step out on; or NIL."
  (let ((loc (location riftwalker))
        (best NIL) (spot NIL) (best-d *call-reach*))
    (loop for c across *creatures*
          for at = (location c)
          for d = (sqrt (+ (expt (- (vx at) (vx loc)) 2) (expt (- (vz at) (vz loc)) 2)))
          when (and (< d best-d) (callable-p riftwalker c))
            do (let ((to (call-spot riftwalker c)))
                 (when to (setf best c spot to best-d d))))
    (values best spot)))

(defun begin-call (riftwalker ally spot)
  (setf (call-target riftwalker) ally)
  (v<- (call-point riftwalker) spot)
  (start-ability riftwalker :call)
  (play-sound :rift-call spot)
  (enter (make-instance 'rift-sign :caster riftwalker :centre (vcopy spot) :location (vcopy spot)
                                   :animation (find-fx-animation 'rift-sign))
         (container riftwalker)))

(defun release-call (riftwalker)
  (let ((ally (call-target riftwalker))
        (spot (call-point riftwalker)))
    (setf (call-target riftwalker) NIL)
    (when (and ally (not (dead ally)) (not (whirl ally)) (not (flung ally)))
      ;; Something may have stepped onto the spot since.
      (let ((to (free-spot spot (body-radius ally) (sprite-height ally) :search 1 :ignore ally)))
        (when to
          (let ((target (hunt-target riftwalker)))
            (rift-move ally to :yaw (and target (bearing to (body-feet target))) :container (container riftwalker))
            (when (and target (hostile-p ally target))
              (set-target ally target)))
          (setf (alert ally) (max (alert ally) (alert-time))))))))

(defun calling-p (riftwalker)
  "True while RIFTWALKER's call has yet to bring its ally: how long its sign stays."
  (and (typep riftwalker 'riftwalker)
       (not (dead riftwalker))
       (call-target riftwalker)
       (eq :call (ability-name (current-ability riftwalker)))
       (winding-up-p riftwalker)))

;;; Hunting.

(defun in-range-p (distance range)
  (destructuring-bind (lo hi) range (<= lo distance hi)))


(defmethod special-attack ((riftwalker riftwalker))
  "Call an ally; push away a target on top of it while it is hurt or the target hides behind a
shield; or throw a pull or a swap at one in range. True if it started one."
  (let* ((target (hunt-target riftwalker))
         (distance (target-distance riftwalker target))
         (seen (clear-path-p (location riftwalker) (body-feet target) (cast-height riftwalker))))
    (or (and (typep riftwalker 'boss) (enraged riftwalker) seen
             (< distance *flurry-range*)
             (ready-p riftwalker :flurry)
             (begin-flurry riftwalker))
        (and (ready-p riftwalker :call)
             (multiple-value-bind (ally spot) (ally-to-call riftwalker)
               (when ally
                 (begin-call riftwalker ally spot)
                 T)))
        (and seen
             (ready-p riftwalker :push)
             (< distance (+ (body-radius riftwalker) (body-radius target) *rift-push-reach*))
             ;; The Rift Lord pushes whoever stands on top of it: a boss answers where the
             ;; player is, never what they hold up (rule 5).
             (or (typep riftwalker 'boss)
                 (< (health riftwalker) (* 0.5 (max-health riftwalker)))
                 ;; Raised at all, whichever way it faces.
                 (target-guarding-p target (location riftwalker) pi))
             (progn (start-ability riftwalker :push) T))
        (let ((pull (and (ready-p riftwalker :pull) (in-range-p distance *rift-pull-range*)))
              (swap (and (ready-p riftwalker :swap) (in-range-p distance *rift-swap-range*))))
          (when (and seen (or pull swap))
            (start-ability riftwalker (cond ((and pull swap) (if (= 0 (random 2 *roll-random*)) :pull :swap))
                                            (pull :pull)
                                            (T :swap)))
            T)))))

(defmethod release-attack ((riftwalker riftwalker))
  (let ((ability (current-ability riftwalker)))
    (case (ability-name ability)
      (:stab (call-next-method))
      (:call (release-call riftwalker))
      (:flurry (release-flurry riftwalker))
      (T (release-attack-spell riftwalker)))
    (when (< 0 (ability-cooldown ability))
      (setf (getf (cooldowns riftwalker) (ability-name ability))
            (* (ability-cooldown ability) (depth-scale :cooldown))))))

(define-handler (riftwalker tick :after) (dt)
  (unless (frozen-p)
    (run-cooldowns riftwalker dt)
    (when (flurry-running-p riftwalker)
      (run-flurry riftwalker dt))
    (update-flurry-sign riftwalker)
    (setf (blink-cooldown riftwalker) (max 0.0 (- (blink-cooldown riftwalker) dt)))
    ;; Back to the stab once an ability is over, so the next blow in reach is one.
    (unless (eq (brain riftwalker) :attacking)
      (setf (current-ability riftwalker) (first (abilities riftwalker))
            (call-target riftwalker) NIL))
    ;; The swap's follow-up, whatever the blink's cooldown.
    (when (and (< 0 (pounce riftwalker)) (<= (decf (pounce riftwalker) dt) 0))
      (setf (pounce riftwalker) 0.0)
      (let ((to (and (not (dead riftwalker)) (not (whirl riftwalker)) (pounce-spot riftwalker))))
        (when to (blink riftwalker to))))
    (when (and (hunting-p riftwalker) (not (eq (brain riftwalker) :attacking)) (can-blink-p riftwalker)
               (<= (decf (blink-timer riftwalker) dt) 0))
      (unless (blink riftwalker)
        (setf (blink-timer riftwalker) 1.0)))))

;;; The call's sign: it draws itself in on the floor where the ally will step out, under a
;;; brightening lamp, and goes when the call does, brought or broken.

(define-shader-entity rift-sign (fx-sprite)
  ((caster :initarg :caster :initform NIL :reader caster)
   (centre :initarg :centre :reader centre)
   (lamp :initform NIL :accessor sign-lamp)))

(defmethod initialize-instance :after ((sign rift-sign) &key)
  ;; Flat on the floor, facing up, just off it.
  (!qfrom-angle (orientation sign) +vx+ #.(float (- (/ pi 2)) 0f0))
  (incf (vy (location sign)) 0.01))

(defmethod leave :after ((sign rift-sign) container)
  (when (sign-lamp sign)
    (remove-lamp (sign-lamp sign))
    (setf (sign-lamp sign) NIL)))

;; Its own tick, not FX-SPRITE's: the frame follows the cast, and it lies flat.
(define-handler (rift-sign tick) (dt)
  (let ((c (centre rift-sign)))
    (when (and (null (sign-lamp rift-sign)) (container rift-sign))
      (setf (sign-lamp rift-sign)
            (add-lamp (vec (vx c) (+ (vy c) 0.6) (vz c)) (vec 0 0 0) *call-light-radius* :flicker 0.2))))
  (unless (frozen-p)
    (incf (age rift-sign) (* dt (cast-pace (caster rift-sign))))
    (unless (calling-p (caster rift-sign))
      (despawn rift-sign)))
  (let* ((atlas (animation-atlas (sprite-animation rift-sign)))
         (count (getf atlas :frames))
         (k (min 1.0 (/ (age rift-sign) *call-cast-time*)))
         (lamp (sign-lamp rift-sign)))
    (strip-uv (frame-uv rift-sign) atlas (sign-frame (age rift-sign) *call-cast-time* count) count)
    (when lamp
      (let ((color (color lamp)))
        (setf (vx color) (* k (vx *call-light-color*))
              (vy color) (* k (vy *call-light-color*))
              (vz color) (* k (vz *call-light-color*)))))))

(defun preload-riftwalker (scene)
  "Load what a riftwalker spawns mid-game: the flash of a rift and the call's sign."
  (preload (make-instance 'fx-sprite :animation (find-fx-animation 'rift-flash)) scene)
  (preload (make-instance 'rift-sign :centre (vec 0 0 0) :animation (find-fx-animation 'rift-sign)) scene)
  (preload (make-instance 'flurry-sign :centre (vec 0 0 0) :animation (find-fx-animation 'rift-sign)) scene)
  (dolist (kind *rift-volley-spells*)
    (preload (make-instance 'lingering-rift :animation (find-fx-animation (projectile-animation (find-spell kind))))
             scene)))
