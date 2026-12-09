(in-package #:hexmaw)

;;; Consumables for the quickslot (inventory.lisp's USE-QUICKSLOT), the warrior's answers that need
;;; no mana: the Scroll of Tornado and the wildfire flask.
;;;
;;; The Scroll of Tornado (item :TORNADO-SCROLL) raises the spell TEMPEST (vortex.lisp) where the
;;; aim meets the floor (VORTEX-AIM-POINT), costing nothing; one scroll, one tornado. It was a rune
;;; found once a run (loot.lisp's *LOOT-SPELLS*): an older save's rune becomes scrolls
;;; (MIGRATE-TEMPEST-RUNES).
;;;
;;; The wildfire flask (item :WILDFIRE-FLASK) is Hexen's flechette: thrown along the aim, a little
;;; up, it falls under *FLASK-GRAVITY* and bursts on whatever it strikes (a body, a wall, the floor,
;;; a liquid), as the spell WILDFIRE: fire over *FLASK-BURST-AREA*, through BURST-SPELL like any
;;; area spell, so windows break, rime melts and roots burn. Its burst spares no one, the thrower
;;; included (*SELF-HARMING-SPELLS*, spells.lisp). Where it bursts the ground burns (a FIRE-PATCH,
;;; a skin of kind :WILDFIRE, skins.lisp): every *FLASK-PATCH-TICK* it burns what stands in it, the
;;; player at *FLASK-PATCH-SELF-SHARE*, and strikes the skins and roots under it with fire, so a
;;; rime patch on it melts and a bloodroot's carpet burns away (TOUCH-ROOTS), which frees a player
;;; its roots hold. Its fire is green, alchemical: its pitch's hot texels glow (the skin kind's
;;; :GLOW), tongues of green flame stand up off it (GROUND-FLAME), green embers and sparks rise, and
;;; a green lamp flickers over it. Its damage is still fire's, for resistances.

(define-fx-animation wildfire-flight "sprites/wildfire/flight" :fps 12 :loop T :size (/ 37 64.0))
(define-fx-animation wildfire-burst "sprites/wildfire/burst" :fps 14 :size (/ 71 64.0))
;; The torch's flame (art/torch/strips/flame) turned green.
(define-fx-animation wildfire-tongue "sprites/wildfire/tongue" :fps 10 :loop T :size (/ 48 64.0))

;; Its splash where water puts it out (art/wildfire/splash-2.png, the water band under it cut away):
;; its waterline is *SPLASH-WATERLINE* art pixels under the cell's middle.
(define-fx-animation wildfire-splash "sprites/wildfire/splash" :fps 12 :size (/ 86 64.0))
(defparameter *splash-waterline* 37 "Art pixels from the splash's middle down to its waterline.")
(defparameter *splash-droplets* 18 "Droplets a doused flask throws up.")

(define-asset (hexmaw wildfire-pitch) image #p"textures/wildfire.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)

(define-skin-kind :wildfire :texture wildfire-pitch :rim '(0.09 0.11 0.06) :inner '(0.14 0.32 0.08)
                            :glow 1.1 :wall-height 1.0)

(defparameter *wildfire-light* (vec 0.45 1.7 0.35) "The flask's light, its burst's and its burning ground's.")
(defparameter *flask-speed* 13.0 "Metres a second a wildfire flask leaves the hand at.")
(defparameter *flask-loft* 0.12 "How far up (as a share of the aim's length) a flask is thrown over the aim.")
(defparameter *flask-gravity* 14.0 "Metres a second squared a thrown flask falls at.")
(defparameter *flask-lifetime* 4.0 "Seconds a flask flies before it bursts where it is, if it struck nothing.")
(defparameter *flask-burst-area* 2.0 "Metres round where a flask bursts that its fire reaches.")
(defparameter *flask-patch-radius* 2.0 "Metres round its burst the ground burns.")
(defparameter *flask-patch-time* 7.0 "Seconds the ground burns; it shrinks away over its last second.")
(defparameter *flask-patch-tick* 0.5 "Seconds between the burning ground's burns.")
(defparameter *flask-patch-dps* 6.0 "Health a second the burning ground takes from a creature standing in it.")
(defparameter *flask-patch-self-share* 0.5 "The share of that the player takes, standing in it.")
(defparameter *flask-patch-feet* 0.4 "Metres over the burning ground's floor the player's feet may be and still burn.")
(defparameter *flask-patch-flames* 16.0"Tongues of flame a second standing up off the burning ground.")
(defparameter *flask-flame-life* '(0.5 1.1) "Least and most seconds a tongue of flame stands.")
(defparameter *flask-patch-sparks* 14.0 "Embers and sparks a second rising off the burning ground.")
(defparameter *flask-patch-light* 5.5 "Metres the burning ground's lamp reaches.")
(defparameter *flask-patch-volume* 0.8 "The burning ground's crackle, against the loop's full volume.")

;; Its numbers: fire over the burst, 14 to 20, as a strong stamina spell's. The patch adds up to 6 a
;; second for those who stay; the bloodroot takes half again of fire.
(define-spell wildfire (:delivery :projectile :projectile-speed *flask-speed* :title "Wildfire"
                        :projectile-animation 'wildfire-flight :impact-animation 'wildfire-burst
                        :light-color *wildfire-light* :light-radius 3.5 :lifetime *flask-lifetime*)
  (:damage :element :fire :magnitude '(14 20) :area *flask-burst-area*))

;;; The throw.

(define-shader-entity flask-projectile (spell-projectile) ()
  (:documentation "A thrown wildfire flask: a projectile that falls, tumbling (its strip), and
bursts on whatever it strikes as any projectile does."))

;; Before the projectile's own tick moves it: so it falls as it flies.
(define-handler (flask-projectile tick :before) (dt)
  (unless (frozen-p)
    (decf (vy (projectile-velocity flask-projectile)) (* (float *flask-gravity* 0f0) (float dt 0f0)))))

(defun throw-flask (player)
  "Throw a wildfire flask from PLAYER's right hand, along the aim and a little up."
  (let* ((dir (look-direction player))
         (yaw (vy (rotation player)))
         (origin (v+ (location player) (v* dir 0.4) (vec (* 0.2 (cos yaw)) -0.25 (* 0.2 (sin yaw))))))
    (incf (vy dir) *flask-loft*)
    (nvunit dir)
    ;; It leaves the hands, as a spell does: roots holding the player tear (bloodroot.lisp).
    (break-snare player)
    (play-sound :flask-throw)
    (launch-projectile (find-spell 'wildfire) origin dir (container player) player :class 'flask-projectile)))

(defmethod use-item ((use (eql :flask)) player kind)
  (declare (ignore kind))
  (throw-flask player)
  T)

(defmethod consumable-lines ((use (eql :flask)))
  (let ((damage (first (spell-effects (find-spell 'wildfire)))))
    (destructuring-bind (lo hi) (effect-magnitude damage)
      (list (format NIL "Thrown: bursts for ~d-~d fire over ~,1f m, you too if you're in it" lo hi (effect-area damage))
            (format NIL "The ground burns ~d s, ~d a second (half to you)" (round *flask-patch-time*)
                    (round *flask-patch-dps*))
            "It melts rime and burns a bloodroot's roots, freeing you from them"))))

;;; Where it bursts: the burning ground. Not into deep water, which puts it out.

(defmethod projectile-doused-p ((flask flask-projectile) liquid)
  ;; Water puts it out, deep or shallow: no burst, no fire. Lava doesn't.
  (member (liquid-kind liquid) '(:water :shallows)))

(defmethod douse-projectile ((flask flask-projectile) liquid)
  ;; A splash standing on the surface, its steam where the fire goes out, droplets thrown up.
  (let* ((loc (location flask))
         (surface (aref (liquid-bounds liquid) 4))
         (at (vec (vx loc) surface (vz loc))))
    (enter (make-instance 'upright-fx :animation (find-fx-animation 'wildfire-splash)
                                      :location (vec (vx loc) (+ surface (/ *splash-waterline* 64.0)) (vz loc)))
           (container flask))
    (incf (vy at) 0.05)
    (spray-sparks at NIL *splash-droplets* :kind :grit :ramp :water :speed '(1.5 3.5))
    (play-sound :flask-splash at)
    (despawn flask)))

(defun water-under-p (at)
  "True if water lies at AT or within half a metre under it: the impact point is pulled back along
the flight, so over water it is above the surface."
  (loop for dy in '(0.0 0.25 0.5)
        thereis (let ((liquid (liquid-at (vx at) (- (vy at) dy) (vz at))))
                  (and liquid (member (liquid-kind liquid) '(:water :shallows))))))

(defmethod spell-impact ((name (eql 'wildfire)) spell at caster container victim)
  (declare (ignore spell victim))
  ;; On a body standing in water, or over it: the burst, but no fire on the water.
  (unless (water-under-p at)
    ;; The fireball's boom, under the flask's smash (its impact sound, *SPELL-SOUNDS*).
    (play-sound :flask-explosion at)
    (lay-fire-patch at container :caster caster)))

(defclass fire-patch (skin)
  ((tick-timer :initarg :tick-timer :initform 0.0 :accessor patch-tick-timer
               :documentation "Seconds to its next burn.")
   (owed :initarg :owed :initform 0.0 :accessor patch-owed
         :documentation "The fraction of a point each creature would have taken by now, carried over.")
   (self-owed :initarg :self-owed :initform 0.0 :accessor patch-self-owed
              :documentation "The same for the player.")
   (flame-timer :initform 0.0 :accessor flame-timer)
   (spark-timer :initform 0.0 :accessor spark-timer)
   (lamp :initform NIL :accessor patch-lamp :documentation "Its green lamp, made on its first tick.")
   (sound :initform NIL :accessor patch-sound :documentation "Its crackle's loop, held while it burns."))
  (:default-initargs :kind :wildfire)
  (:documentation "Burning wildfire on the floor round where a flask burst. A save keeps it (its
SKIN-RECORD); its lamp, flames and crackle come back on its first tick."))

(defun lay-fire-patch (at container &key caster (radius *flask-patch-radius*) (time *flask-patch-time*))
  "Set the floor under point AT burning, RADIUS metres round for TIME seconds, for CASTER; with no
floor within *PATCH-REACH* under AT, nothing burns. Returns the patch, or NIL."
  (when container
    (let ((floor (patch-floor-under (vx at) (vy at) (vz at))))
      (when floor
        (play-sound :fire-patch-ignite (vec (vx at) (+ floor 0.3) (vz at)))
        (lay-skin (make-instance 'fire-patch :location (vec (vx at) floor (vz at)) :ground floor
                                             :radius radius :time time :caster caster)
                  container)))))

(defmethod skin-record ((patch fire-patch))
  (list* :tick-timer (patch-tick-timer patch) :owed (patch-owed patch) :self-owed (patch-self-owed patch)
         (call-next-method)))

(defmethod leave :after ((patch fire-patch) container)
  (declare (ignore container))
  (when (patch-lamp patch)
    (remove-lamp (patch-lamp patch))
    (setf (patch-lamp patch) NIL))
  (setf (patch-sound patch) (stop-loop (patch-sound patch))))

(defun patch-strength (patch)
  "How fiercely PATCH burns now, 0 to 1: dying down over its last second."
  (min 1.0 (max 0.0 (skin-left patch))))

(defun patch-cell-point (patch)
  "A random point on one of PATCH's floor cells within the radius it burns to now, or NIL."
  (let* ((entry (skin-entry patch))
         (n (aref entry 6)) (c (aref entry 7)) (heights (aref entry 8))
         (r (aref entry 3)) (at (location patch)))
    (when (< 0 n)
      (loop repeat 6
            do (let* ((a (random n)) (b (random n))
                      (h (aref heights (+ a (* b n)))))
                 (when (< most-negative-single-float h)
                   (let ((x (+ (aref entry 4) (* c (+ a (random 1.0)))))
                         (z (+ (aref entry 5) (* c (+ b (random 1.0))))))
                     (when (< (+ (expt (- x (vx at)) 2) (expt (- z (vz at)) 2)) (* r r))
                       (return (vec x h z))))))))))

(define-shader-entity ground-flame (upright-fx)
  ((life :initarg :life :initform 1.0 :reader flame-life))
  (:documentation "A tongue of green flame standing on burning ground for a moment. Only a look: a
save leaves it out, and the patch sends up more."))

(define-handler (ground-flame tick :after) ()
  (when (< (flame-life ground-flame) (age ground-flame))
    (despawn ground-flame)))

(defun animation-aspect (animation)
  "ANIMATION's cell's width over its height."
  (let ((atlas (animation-atlas animation)))
    (/ (float (getf atlas :cell-width)) (getf atlas :cell-height))))

(defun flame-spot (p half-width height)
  "Where an upright sprite HALF-WIDTH metres either side of point P on the floor, and HEIGHT tall,
can stand: P pushed straight out from any wall or pillar its width would sink into, so it stands
flush against it (a flat sprite turned to the camera, half in a wall, showed as a vertical sliver
of flame); NIL if there is no such spot within its width, or the floor there isn't P's."
  (let ((x (vx p)) (z (vz p)) (y (vy p)))
    (flet ((blocked (x z a)
             (let ((bx (+ x (* half-width (cos a)))) (bz (+ z (* half-width (sin a)))))
               (or (solid-at bx (+ y 0.15) bz) (solid-at bx (+ y (* 0.8 height)) bz)))))
      (loop repeat 4
            do (let ((dx 0f0) (dz 0f0))
                 (dotimes (i 8)
                   (let ((a (* i #.(float (/ pi 4) 0f0))))
                     (when (blocked x z a)
                       (decf dx (cos a)) (decf dz (sin a)))))
                 (when (and (= dx 0f0) (= dz 0f0))
                   (let ((floor (and *nav-grid* (nav-floor-at x (+ y 0.3) z))))
                     (return (and floor (< (abs (- floor y)) 0.2) (vec x y z)))))
                 (let ((len (sqrt (+ (* dx dx) (* dz dz)))))
                   (when (< 1f-4 len)
                     (setf x (+ x (* 0.5 half-width (/ dx len)))
                           z (+ z (* 0.5 half-width (/ dz len)))))))))))

(defun patch-flames (patch dt)
  "Now and then a tongue of flame stands up on PATCH, and embers and sparks rise off it."
  (let ((k (patch-strength patch)))
    (when (<= (decf (flame-timer patch) dt) 0)
      (incf (flame-timer patch) (/ (+ 0.5 (random 1.0)) (* *flask-patch-flames* (max 0.2 k))))
      (let* ((p (patch-cell-point patch))
             (animation (find-fx-animation 'wildfire-tongue))
             (size (* (animation-size animation) (+ 0.6 (* 0.5 (random 1.0))) (max 0.4 k))))
        ;; Flush against a wall or pillar, never into it (FLAME-SPOT).
        (when (and p (setf p (flame-spot p (* 0.5 size (animation-aspect animation)) size)))
          (let ((flame (make-instance 'ground-flame :animation animation
                                                    :life (range-random *flask-flame-life*)
                                                    :location (vec (vx p) (+ (vy p) (* 0.5 size)) (vz p)))))
            (setf (age flame) (random 1.0))
            (nv* (scaling flame) (/ size (animation-size animation)))
            (enter flame (container patch))))))
    (when (<= (decf (spark-timer patch) dt) 0)
      (incf (spark-timer patch) (/ (+ 0.5 (random 1.0)) (* *flask-patch-sparks* (max 0.2 k))))
      (let ((p (patch-cell-point patch)))
        (when p
          (incf (vy p) 0.1)
          (if (< (random 1.0) 0.65)
              (spray-sparks p NIL 1 :kind :ember :ramp :wildfire)
              (spray-sparks p NIL 1 :kind :spark :ramp :wildfire :speed '(1.0 2.5))))))))

(defun patch-light (patch)
  "PATCH's green lamp over its middle, flickering, fading as it dies down."
  (let ((lamp (or (patch-lamp patch)
                  (setf (patch-lamp patch)
                        (add-lamp (v+ (location patch) (vec 0 0.6 0)) *wildfire-light* *flask-patch-light*
                                  :flicker 1.0)))))
    (let ((k (patch-strength patch))
          (color (color lamp)))
      (setf (vx color) (* k (vx *wildfire-light*))
            (vy color) (* k (vy *wildfire-light*))
            (vz color) (* k (vz *wildfire-light*))))))

(defun patch-burn (patch)
  "Burn what stands in PATCH: every live creature (but a dormant boss) and the player, and the
skins and roots under it."
  (let* ((caster (caster patch))
         (dt *flask-patch-tick*)
         (owed (+ (patch-owed patch) (* *flask-patch-dps* dt)))
         (whole (floor owed))
         (self-owed (+ (patch-self-owed patch) (* *flask-patch-dps* *flask-patch-self-share* dt)))
         (self-whole (floor self-owed)))
    (setf (patch-owed patch) (- owed whole)
          (patch-self-owed patch) (- self-owed self-whole))
    ;; Fire on what lies there: rime melts (skins.lisp), roots burn (bloodroot.lisp).
    (strike-skins :fire (location patch) (aref (skin-entry patch) 3) caster)
    (when (< 0 whole)
      (loop for c across *creatures*
            when (and (not (dead c)) (not (dormant-p c)) (in-skin-p patch c))
              do (burn c (resisted c :fire whole) :by caster)))
    (let ((player *player*))
      (when (and player (< 0 self-whole) (< 0 (health player)))
        (let ((feet (feet player))
              (at (location patch))
              (r (+ (aref (skin-entry patch) 3) (* 0.5 *player-radius*))))
          (when (and (< -0.2 (- (vy feet) (skin-ground patch)) *flask-patch-feet*)
                     (< (+ (expt (- (vx feet) (vx at)) 2) (expt (- (vz feet) (vz at)) 2)) (* r r)))
            (play-sound :player-burn)
            ;; From underfoot, so no band shows a direction (NOTE-PAIN, hud.lisp).
            (hurt-player player self-whole feet :shove NIL :unblockable T
                                              :by (if (eq caster player) :own-fire caster))))))))

(defmethod skin-tick :after ((patch fire-patch) dt)
  (when (container patch)
    (patch-light patch)
    (setf (patch-sound patch) (hold-loop (patch-sound patch) :fire-patch (location patch)
                                         (* *flask-patch-volume* (patch-strength patch))))
    (patch-flames patch dt)
    (when (<= (decf (patch-tick-timer patch) dt) 0.0)
      (incf (patch-tick-timer patch) *flask-patch-tick*)
      (patch-burn patch))))

;;; The scroll.

(defun player-vortex (player)
  (find player *vortices* :key #'caster))

(defmethod use-item ((use (eql :tornado)) player kind)
  (declare (ignore kind))
  ;; One of theirs at a time: a held Q mustn't stack them.
  (unless (player-vortex player)
    (let* ((dir (look-direction player))
           (origin (v+ (location player) (v* dir 0.5) (vec 0 -0.2 0))))
      (break-snare player)
      (play-sound :tempest-cast)
      (cast-spell (find-spell 'tempest) origin dir (container player) :caster player)
      ;; The Ashen Temple's rule: no spell within the town's walls (settlement.lisp).
      (when (and *settlement* (eq (faction-property :rule) :no-casting) (in-settlement-p (feet player)))
        (report-crime :rule))
      T)))

(defmethod consumable-lines ((use (eql :tornado)))
  (let ((whirl (first (spell-effects (find-spell 'tempest)))))
    (list (format NIL "Read: a tornado where you aim, for ~d s, costing no mana" (round (effect-duration whirl)))
          "It pulls in what comes near, whirls it, and throws it; it takes you too"
          "One scroll, one tornado; one of yours at a time")))

(defun preload-flask (scene)
  "Load what a thrown flask and its burning ground show, which only appear mid-game."
  (preload (make-instance 'flask-projectile :spell (find-spell 'wildfire)
                                            :animation (find-fx-animation 'wildfire-flight))
           scene)
  (preload (make-instance 'fx-sprite :animation (find-fx-animation 'wildfire-burst)) scene)
  (preload (make-instance 'upright-fx :animation (find-fx-animation 'wildfire-splash)) scene)
  (preload (make-instance 'ground-flame :animation (find-fx-animation 'wildfire-tongue)) scene))
