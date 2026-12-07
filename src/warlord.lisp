(in-package #:hexmaw)

;;; The Ogre Warlord's boulder volley: its second power :FIRE-VOLLEY (boss.lisp), in its kind's look
;;; (BOSS-VOLLEY). It tears slabs out of the floor and lobs them in arcs, one at where the player is
;;; going and the others either side, so a player keeping their distance is answered. Plain stone:
;;; Absorb can't take it, but a raised shield can. Its own file since it needs the spells and the boss,
;;; which load after ogre.lisp.

(defparameter *boulder-count* 3 "Boulders a volley lobs.")
(defparameter *boulder-spread* 3.4 "Metres apart across the throw the boulders come down: a gap of a
metre between their bursts, to step into.")
(defparameter *boulder-speed* 9.5 "Metres a second across a boulder flies, which sets its flight's time.")
(defparameter *boulder-flight* '(1.0 1.8) "Least and most seconds a boulder flies.")
(defparameter *boulder-gravity* 14.0 "Metres a second squared a boulder falls at.")
(defparameter *boulder-lead* 0.25 "Share of the player's velocity over its flight a volley leads them by.")
(defparameter *boulder-aim-height* 0.3 "Metres over the target's feet a boulder is aimed at.")
(defparameter *boulder-band* '(:far 4.0 22.0) "Where the player must stand for the volley.")
(defparameter *boulder-camera-shake* 0.35 "The camera kick a boulder's landing gives within 2 m.")

;; Sliced at 64 px a metre: tumbling (63 px cells) and smashing on the floor (55 px).
(define-fx-animation boulder-flight "sprites/boulder/flight" :fps 10 :loop T :size (/ 63 64.0))
(define-fx-animation boulder-burst "sprites/boulder/burst" :fps 10 :size (/ 55 64.0))

(define-spell boulder (:delivery :projectile :projectile-speed *boulder-speed* :title "Boulder"
                       :projectile-animation 'boulder-flight :impact-animation 'boulder-burst
                       :light-color (vec 0.02 0.02 0.02) :light-radius 0.5 :lifetime 4.0)
  (:damage :magnitude '(12 18) :area 1.2)
  (:knockback :magnitude '(7 7) :area 1.2))

(define-shader-entity boulder-projectile (spell-projectile) ()
  (:documentation "A boulder the Warlord lobs: a projectile that falls, tumbling (its strip), and
bursts on whatever it strikes."))

(define-handler (boulder-projectile tick :before) (dt)
  (unless (frozen-p)
    (decf (vy (projectile-velocity boulder-projectile)) (* (float *boulder-gravity* 0f0) (float dt 0f0)))))

;; Stone isn't magic: Absorb has nothing to take.
(defmethod absorbs-p ((player player) (projectile boulder-projectile)) NIL)

(defmethod boss-volley ((boss ogre-boss)) (values 'boulder "Boulder volley"))
(defmethod volley-band ((boss ogre-boss)) *boulder-band*)

(defun lob-velocity (from to time gravity)
  "The velocity that carries a body from FROM to TO in TIME seconds under GRAVITY."
  (vec (/ (- (vx to) (vx from)) time)
       (/ (+ (- (vy to) (vy from)) (* 0.5 gravity time time)) time)
       (/ (- (vz to) (vz from)) time)))

(defmethod release-volley ((boss ogre-boss))
  (let* ((target (hunt-target boss))
         (loc (location boss))
         (yaw (facing boss))
         (out (+ (body-radius boss) 0.2))
         (origin (vec (+ (vx loc) (* out (sin yaw))) (+ (vy loc) (* 0.85 (sprite-height boss)))
                      (- (vz loc) (* out (cos yaw)))))
         (feet (body-feet target))
         (distance (sqrt (+ (expt (- (vx feet) (vx origin)) 2) (expt (- (vz feet) (vz origin)) 2))))
         (time (max (first *boulder-flight*) (min (second *boulder-flight*) (/ distance *boulder-speed*))))
         (vel (and (typep target 'player) (velocity target)))
         (k (* *boulder-lead* time))
         (aim (vec (+ (vx feet) (if vel (* k (vx vel)) 0.0)) (+ (vy feet) *boulder-aim-height*)
                   (+ (vz feet) (if vel (* k (vz vel)) 0.0))))
         (dx (- (vx aim) (vx origin))) (dz (- (vz aim) (vz origin)))
         (across (max 1f-3 (sqrt (+ (* dx dx) (* dz dz)))))
         ;; Across the throw, for the boulders either side.
         (sx (/ (- dz) across)) (sz (/ dx across))
         (spell (find-spell 'boulder)))
    (play-sound :maul-swing origin)
    (kick-dust loc (+ (body-radius boss) 0.3) 4 (container boss))
    (dotimes (i *boulder-count*)
      (let* ((side (* *boulder-spread* (- i (/ (1- *boulder-count*) 2.0))))
             (to (vec (+ (vx aim) (* side sx)) (vy aim) (+ (vz aim) (* side sz))))
             (p (launch-projectile spell (vcopy origin) (vec (sin yaw) 0 (- (cos yaw))) (container boss) boss
                                   :class 'boulder-projectile)))
        (v<- (projectile-velocity p) (lob-velocity origin to time *boulder-gravity*))))))

(defmethod spell-impact ((name (eql 'boulder)) spell at caster container victim)
  (declare (ignore spell caster victim))
  (play-sound :maul-hit-stone at)
  (kick-dust at 0.5 3 container)
  (floor-sparks (vx at) (vy at) (vz at) 4)
  (kick-camera-from at *boulder-camera-shake* 10.0))

(defun preload-warlord (scene)
  "Load what the Warlord's boulders show, which only appear mid-game."
  (preload (make-instance 'boulder-projectile :spell (find-spell 'boulder)
                                              :animation (find-fx-animation 'boulder-flight))
           scene)
  (preload (make-instance 'fx-sprite :animation (find-fx-animation 'boulder-burst)) scene))
