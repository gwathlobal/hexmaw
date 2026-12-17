(in-package #:hexmaw)

;;; The forging moment: what the spellforge shows as it makes a rune or enchants a weapon. The panel
;;; gives way (*GAME-STATE* :FORGING, the world still frozen), the view tilts down to the altar, the
;;; hands cast the new spell, its picture (RUNE-PICTURE-FRAMES, sword.lisp) burns itself onto the
;;; altar stone ring first, glyph last, in a flare of its light and sparks, and the rune rises out of
;;; it and flies to its key on the hotbar, which flashes; then the view turns back and the forge
;;; comes up again. About three seconds; a key or a click ends it at once. Nothing of it is saved:
;;; the rune was made before it starts (FORGE-MAKE).

(defparameter *forging-tilt-time* 0.45 "Seconds the view takes to tilt to the altar, and to turn back.")
(defparameter *forging-burn-start* 0.35 "Seconds in when the sigil starts burning.")
(defparameter *forging-burn-time* 1.1 "Seconds the sigil takes to burn in.")
(defparameter *forging-rise-start* 1.55 "Seconds in when the rune rises out of the sigil.")
(defparameter *forging-rise-time* 0.55 "Seconds the rune takes to rise.")
(defparameter *forging-rise* 0.45 "Metres it rises over the altar.")
(defparameter *forging-fly-time* 0.4 "Seconds it takes to fly to its key.")
(defparameter *forging-time* 2.95 "Seconds the whole moment takes.")
(defparameter *forging-fade-time* 0.6 "Seconds the sigil takes to fade, as the view turns back.")
(defparameter *forging-cast-rate* 0.45 "How fast the hands' cast plays, against a real cast.")
(defparameter *forging-sigil-size* (/ 20 48.0)
  "Metres across the sigil burnt on the altar: the 20-texel picture at 48 texels a metre, the house
style's least density, so it reads from the altar's step.")
(defparameter *forging-reach* 2.5 "Metres from the player an altar may be to be the one forged at.")
(defparameter *forging-lamp-radius* 4.5)
(defparameter *forging-zoom-fov* 48.0
  "Degrees the view narrows to as it tilts to the altar, from the camera's own, so the sigil fills
more of it: a camera's zoom.")
(defparameter *forging-lamp-peak* 1.6 "How bright the sigil's lamp flares, against its look's light.")
(defparameter *forging-sparks* 70.0 "Sparks a second off the burning front.")
(defparameter *slot-flash-time* 0.7 "Seconds a hotbar slot flashes gold as a rune reaches it.")
(defparameter *forging-ramps*
  '(:fire :fire :frost :frost :shock :shock :drain :drain :heal :wildfire :ward :glass-gold
    :slow :dust :knockback :ward :absorb :glass-blue)
  "The spark ramp (*SPARK-RAMPS*) each look of a rune's picture (*PIP-KEYS*) burns in.")

(defvar *forging* NIL "The FORGE-CEREMONY under way, or NIL.")

;;; The sigil: the rune's picture lying on the altar's top, burning in.

(define-shader-entity forge-sigil (fx-sprite)
  ((animation :initform (find-fx-animation 'weapon-icons))
   (disc :initarg :disc :initform 0 :accessor sigil-disc)
   (marks :initform (vec3 -1 -1 -1) :reader sigil-marks
          :documentation "The u where its glyph and gems start in the strip, -1 for none.")
   (progress :initform 0.0 :accessor sigil-progress :documentation "0 unburnt to 1 burnt in.")
   (fade :initform 0.0 :accessor sigil-fade :documentation "0 whole to 1 gone.")
   (hot :initform (vec3 1 1 1) :reader sigil-hot :documentation "The burning front's colour.")))

(defun strip-u (atlas frame)
  (let* ((step (float (+ (getf atlas :cell-width) (getf atlas :gap)) 0f0))
         (width (- (* (getf atlas :frames) step) (getf atlas :gap))))
    (if frame (/ (* frame step) width) -1.0)))

(defun make-forge-sigil (spell at yaw)
  "The sigil of SPELL's rune lying flat at AT, its top turned away from a viewer at YAW."
  (multiple-value-bind (disc glyph pip0 pip1) (rune-picture-frames spell)
    (let* ((sigil (make-instance 'forge-sigil :disc disc :location (vcopy at)))
           (atlas (animation-atlas (sprite-animation sigil)))
           (marks (sigil-marks sigil))
           (size (float *forging-sigil-size* 0f0)))
      (setf (vx marks) (strip-u atlas glyph) (vy marks) (strip-u atlas pip0) (vz marks) (strip-u atlas pip1))
      (strip-uv (frame-uv sigil) atlas disc (getf atlas :frames))
      (setf (scaling sigil) (vec size size 1.0))
      ;; Flat on the stone: the quad faces +Z, so turn it to face up, then about +Y with the viewer.
      (let ((flat (qfrom-angle +vx+ (float (- (/ pi 2)) 0f0))))
        (setf (orientation sigil) (nq* (qfrom-angle +vy+ (float (- yaw) 0f0)) flat)))
      sigil)))

;; It lies still: FX-SPRITE's tick would turn it to the camera and end the strip.
(define-handler (forge-sigil tick) ())

(defmethod faces-camera-p ((sigil forge-sigil)) NIL)

(defmethod render :before ((sigil forge-sigil) (program shader-program))
  (setf (uniform program "marks_u") (sigil-marks sigil)
        (uniform program "progress") (float (sigil-progress sigil) 0f0)
        (uniform program "fade") (float (sigil-fade sigil) 0f0)
        (uniform program "hot") (sigil-hot sigil)))

;; The whole fragment, as WEAPON-ICON's: the glyph and gems lie over the disc. Each texel shows once
;; the burn has passed it, the ring by its angle, then the glyph from its middle out, and glows white
;; hot just behind the front; fading, it goes a texel at a time.
(define-class-shader (forge-sigil :fragment-shader)
  "uniform sampler2D texture_image;
uniform vec4 frame_uv;
uniform vec3 marks_u;
uniform float progress;
uniform float fade;
uniform vec3 hot;
in vec2 uv;
out vec4 color;

float texel_hash(vec2 p){
  return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void main(){
  float local = uv.x - frame_uv.x;
  color = texture(texture_image, uv);
  for(int i = 0; i < 3; i++){
    if(0.0 <= marks_u[i]){
      vec4 mark = texture(texture_image, vec2(marks_u[i] + local, uv.y));
      if(0.5 <= mark.a) color = mark;
    }
  }
  if(color.a < 0.5) discard;
  vec2 texel = floor(vec2(local / frame_uv.z, uv.y) * 20.0);
  vec2 p = texel + 0.5 - vec2(10.0);
  float r = length(p);
  float turn = atan(p.y, p.x) / 6.2831853 + 0.5;
  float due = (6.5 < r) ? turn * 0.55 : 0.6 + (r / 6.5) * 0.3;
  due += texel_hash(texel) * 0.05;
  if(progress < due) discard;
  if(texel_hash(texel + 7.31) < fade) discard;
  float heat = 1.0 - clamp((progress - due) / 0.14, 0.0, 1.0);
  color.rgb = mix(color.rgb, hot, heat * 0.85) * (1.0 + 0.5 * heat);
  color.a = 1.0;
}")

;;; The rune rising out of it: its pickup's picture, turned to the camera.

(define-shader-entity forge-rune (fx-sprite) ())

;; Placed by the ceremony; it only turns to the camera and plays its loop.
(define-handler (forge-rune tick) (dt)
  (incf (age forge-rune) dt)
  (let* ((animation (sprite-animation forge-rune))
         (atlas (animation-atlas animation))
         (count (getf atlas :frames)))
    (strip-uv (frame-uv forge-rune) atlas (mod (floor (* (age forge-rune) (animation-fps animation))) count) count))
  (let ((camera (camera (scene +main+))))
    (when (typep camera 'fps-camera)
      (face-camera forge-rune camera))))

(defun rune-animation (spell)
  (find-fx-animation (getf *loot-rune-animations* (spell-look spell) 'loot-rune-arcane)))

;;; The ceremony.

(defclass forge-ceremony (entity listener)
  ((name :initform :forge-ceremony)
   (spell :initarg :spell :reader ceremony-spell)
   (slot :initarg :slot :initform NIL :reader ceremony-slot
         :documentation "The hotbar slot its rune or weapon is on, or NIL: it flies to the bag.")
   (altar :initarg :altar :reader ceremony-altar :documentation "Where the sigil lies.")
   (time :initform 0.0 :accessor ceremony-time)
   (pitch :initarg :pitch :reader start-pitch)
   (fov :initarg :fov :reader start-fov)
   (yaw :initarg :yaw :reader start-yaw)
   (look-pitch :initarg :look-pitch :reader look-pitch)
   (look-yaw :initarg :look-yaw :reader look-yaw)
   (sigil :initform NIL :accessor ceremony-sigil)
   (rune :initform NIL :accessor ceremony-rune)
   (lamp :initform NIL :accessor ceremony-lamp)
   (light :initarg :light :reader ceremony-light :documentation "Its look's light colour.")
   (ramp :initarg :ramp :reader ceremony-ramp)
   (flashed :initform NIL :accessor flashed-p)))

(defun forging-altar (player)
  "The top of the altar PLAYER forges at, or, with none near (*FORGE-ANYWHERE*), a point in front
of them at an altar's height."
  (let* ((feet (feet player))
         (best (loop for top across *level-altars*
                     for d = (sqrt (+ (expt (- (vx top) (vx feet)) 2) (expt (- (vz top) (vz feet)) 2)))
                     when (< d *forging-reach*)
                       minimize d into least and collect (cons d top) into near
                     finally (return (cdr (assoc least near))))))
    (if best
        (vec (vx best) (+ (vy best) 0.004) (vz best))
        (let ((yaw (vy (rotation player))))
          (vec (+ (vx feet) (* 1.3 (sin yaw))) (+ (vy feet) 0.9) (- (vz feet) (* 1.3 (cos yaw))))))))

(defun view-angles (eye point)
  "The pitch and yaw that look from EYE at POINT (the player's convention: pitch down positive,
yaw 0 to -Z)."
  (let* ((dx (- (vx point) (vx eye)))
         (dy (- (vy point) (vy eye)))
         (dz (- (vz point) (vz eye)))
         (across (sqrt (+ (* dx dx) (* dz dz)))))
    (values (float (atan (- dy) (max 0.01 across)) 0f0)
            (float (atan dx (- dz)) 0f0))))

(defun start-forging (spell sink &optional (player *player*))
  "Show SPELL, just made at the forge for SINK (a rune's stack or a weapon), being forged."
  (when (and player (eq *game-state* :forge) (null *forging*))
    (let* ((altar (forging-altar player))
           (key (and (consp sink) (stack-key player sink)))
           (look (if (spell-effects spell) (effect-mark-key (first (spell-effects spell))) :fire))
           (light (fourth (assoc (spell-look spell) *spell-looks*))))
      (place-camera player)
      (multiple-value-bind (pitch yaw) (view-angles (location player) altar)
        (let ((ceremony (make-instance 'forge-ceremony
                                       :spell spell :slot key :altar altar
                                       :pitch (vx (rotation player)) :yaw (vy (rotation player))
                                       :fov (fov (camera (scene +main+)))
                                       :look-pitch pitch :look-yaw yaw
                                       :light (if light (apply #'vec light) (vec 1 0.8 0.4))
                                       :ramp (getf *forging-ramps* look :fire))))
          (setf *forging* ceremony
                *game-state* :forging
                ;; The hands cast it, slowed (FORGING-TICK runs their clock).
                (last-cast player) spell
                (cast-time player) 0.0)
          (enter ceremony (scene +main+))
          (play-sound :bolt-cast)
          ceremony)))))

(defun ease (k) (let ((k (max 0.0 (min 1.0 k)))) (* k k (- 3.0 (* 2.0 k)))))

(defun angle-lerp (a b k)
  "From angle A toward B by K, the short way round."
  (let ((d (- (mod (+ (- b a) pi) (* 2 pi)) pi)))
    (float (+ a (* d k)) 0f0)))

(defun forging-view (ceremony time)
  "The player's view at TIME: tilting to the altar and narrowing on it, held, and turning back at
the end."
  (let* ((in (ease (/ time *forging-tilt-time*)))
         (out (ease (/ (- time (- *forging-time* *forging-tilt-time*)) *forging-tilt-time*)))
         (k (* in (- 1.0 out)))
         (rot (rotation *player*))
         (camera (camera (scene +main+))))
    (setf (fov camera) (float (+ (start-fov ceremony) (* k (- *forging-zoom-fov* (start-fov ceremony)))) 0f0))
    (setf (vx rot) (float (+ (start-pitch ceremony) (* k (- (look-pitch ceremony) (start-pitch ceremony)))) 0f0)
          (vy rot) (angle-lerp (start-yaw ceremony) (look-yaw ceremony) k))))

(defun slot-world-point (slot distance)
  "The point DISTANCE metres in front of the eye that hotbar SLOT's middle is drawn over, and the
metres across a slot is at that distance."
  (let* ((camera (camera (scene +main+)))
         (context (context +main+))
         (w (float (width context) 0f0))
         (h (float (height context) 0f0))
         (half (tan (/ (* (float (fov camera) 0f0) (/ pi 180)) 2)))
         (rot (rotation *player*))
         (pitch (vx rot)) (yaw (vy rot))
         (forward (vec (* (sin yaw) (cos pitch)) (- (sin pitch)) (- (* (cos yaw) (cos pitch)))))
         (right (vec (cos yaw) 0 (sin yaw)))
         (up (vc right forward))
         (size (item-cell-size)))
    (multiple-value-bind (x y) (if slot (hot-position slot) (panel-box))
      (let ((nx (- (/ (* 2 (+ x (/ size 2))) w) 1.0))
            (ny (- (/ (* 2 (+ y (/ size 2))) h) 1.0)))
        (values (v+ (location *player*)
                    (v* forward distance)
                    (v* right (* nx distance half (/ w h)))
                    (v* up (* ny distance half)))
                (* size (/ (* 2 distance half) h)))))))

(defun place-forge-rune (ceremony time)
  "The rune rising out of the sigil, then flying to its key, shrinking to a slot's size."
  (let* ((rune (ceremony-rune ceremony))
         (altar (ceremony-altar ceremony))
         (rise (ease (/ (- time *forging-rise-start*) *forging-rise-time*)))
         (fly (ease (/ (- time *forging-rise-start* *forging-rise-time*) *forging-fly-time*)))
         (full (float (animation-size (sprite-animation rune)) 0f0))
         (loc (location rune)))
    (multiple-value-bind (target across) (slot-world-point (ceremony-slot ceremony) 0.6)
      (let ((over (vec (vx altar) (+ (vy altar) 0.05 (* rise *forging-rise*)) (vz altar))))
        (v<- loc (v+ over (v* (v- target over) fly)))
        (let ((s (+ (* full (- 1.0 fly)) (* across 0.8 fly)))
              (scale (scaling rune)))
          (setf (vx scale) s (vy scale) s))))))

(defun forging-tick (ceremony dt)
  (let* ((player *player*)
         (time (incf (ceremony-time ceremony) dt))
         (burn (/ (- time *forging-burn-start*) *forging-burn-time*))
         (spell (ceremony-spell ceremony)))
    ;; The forge flares with it, most at the moment's middle (forge-altar.lisp).
    (setf *forge-flare* (float (sin (* pi (min 1.0 (/ time *forging-time*)))) 0f0)
          *forge-flare-color* (ceremony-light ceremony))
    (forging-view ceremony time)
    (place-camera player)
    ;; The hands' cast, slowed; done, they go back to rest.
    (when (cast-time player)
      (incf (cast-time player) (* dt *forging-cast-rate*))
      (unless (cast-position) (setf (cast-time player) NIL)))
    ;; The sigil and its light, once the burn starts.
    (when (and (<= 0.0 burn) (null (ceremony-sigil ceremony)))
      (let ((sigil (make-forge-sigil spell (ceremony-altar ceremony) (look-yaw ceremony))))
        (let ((light (ceremony-light ceremony)) (hot (sigil-hot sigil)))
          (setf (vx hot) (min 1.0 (+ 0.55 (* 0.45 (vx light))))
                (vy hot) (min 1.0 (+ 0.55 (* 0.45 (vy light))))
                (vz hot) (min 1.0 (+ 0.55 (* 0.45 (vz light))))))
        (enter sigil (scene +main+))
        (setf (ceremony-sigil ceremony) sigil
              (ceremony-lamp ceremony) (add-lamp (v+ (ceremony-altar ceremony) (vec 0 0.35 0))
                                                 (vec 0 0 0) *forging-lamp-radius*))
        (play-sound :forge-burn (ceremony-altar ceremony))))
    (let ((sigil (ceremony-sigil ceremony)))
      (when sigil
        (setf (sigil-progress sigil) (float (min 1.0 burn) 0f0)
              (sigil-fade sigil) (float (max 0.0 (min 1.0 (/ (- time (- *forging-time* *forging-fade-time*))
                                                               *forging-fade-time*)))
                                        0f0))
        ;; The light flares with the burn and dies with the fade.
        (let* ((strength (* *forging-lamp-peak*
                            (if (< burn 1.0) (ease burn) 1.0)
                            (- 1.0 (sigil-fade sigil))
                            (if (< 1.0 burn) (max 0.45 (- 1.0 (* 0.6 (- burn 1.0)))) 1.0)))
               (color (color (ceremony-lamp ceremony)))
               (light (ceremony-light ceremony)))
          (setf (vx color) (* strength (vx light)) (vy color) (* strength (vy light)) (vz color) (* strength (vz light))))
        ;; Sparks off the burning front: round the ring as it burns, then from the glyph.
        (when (< 0.0 burn 1.0)
          (let* ((count (floor (+ (* *forging-sparks* dt) (random 1.0))))
                 (front (* 2 pi (min 1.0 (/ burn 0.55))))
                 (r (if (< burn 0.55) (* 0.38 *forging-sigil-size*) (* 0.15 *forging-sigil-size*)))
                 (altar (ceremony-altar ceremony))
                 (yaw (look-yaw ceremony))
                 (a (+ front yaw)))
            (when (< 0 count)
              (spray-sparks (vec (+ (vx altar) (* r (cos a))) (+ (vy altar) 0.02) (+ (vz altar) (* r (sin a))))
                            NIL count :ramp (ceremony-ramp ceremony) :speed '(0.6 1.8))
              (when (< (random 1.0) 0.3)
                (spray-sparks (vec (vx altar) (+ (vy altar) 0.03) (vz altar)) NIL 1
                              :kind :ember :ramp (ceremony-ramp ceremony) :speed '(0.3 0.7))))))))
    ;; The world is frozen, so the sparks are stepped here.
    (when *spark-pool* (step-sparks *spark-pool* (float (min dt 0.05) 0f0)))
    ;; The rune rises and flies to its key.
    (when (and (<= *forging-rise-start* time) (null (ceremony-rune ceremony)))
      (let ((rune (make-instance 'forge-rune :animation (rune-animation spell)
                                             :location (vcopy (ceremony-altar ceremony)))))
        (enter rune (scene +main+))
        (setf (ceremony-rune ceremony) rune)
        (play-sound :forge-rise (ceremony-altar ceremony))))
    (when (ceremony-rune ceremony)
      (place-forge-rune ceremony time)
      (when (and (not (flashed-p ceremony))
                 (<= (+ *forging-rise-start* *forging-rise-time* *forging-fly-time*) time))
        (setf (flashed-p ceremony) T)
        (despawn (ceremony-rune ceremony))
        (setf *slot-flash* (ceremony-slot ceremony)
              *slot-flash-left* *slot-flash-time*)
        (play-sound :item-drop)))
    (when (<= *forging-time* time)
      (end-forging))))

(define-handler (forge-ceremony tick) (dt)
  (when (eq *forging* forge-ceremony)
    (forging-tick forge-ceremony (float (min dt 0.05) 0f0))))

;; A key or a click ends it at once.
(define-handler (forge-ceremony key-press) ()
  (when (eq *forging* forge-ceremony) (end-forging)))

(define-handler (forge-ceremony mouse-press) ()
  (when (eq *forging* forge-ceremony) (end-forging)))

(defun end-forging ()
  "End the forging moment, whenever: everything it made goes, the view turns back, and the forge
comes up again."
  (let ((ceremony *forging*))
    (when ceremony
      (setf *forging* NIL *forge-flare* 0.0)
      (dolist (thing (list (ceremony-sigil ceremony) (ceremony-rune ceremony)))
        (when (and thing (container thing)) (despawn thing)))
      (when (ceremony-lamp ceremony) (remove-lamp (ceremony-lamp ceremony)))
      (unless (flashed-p ceremony)
        (setf *slot-flash* (ceremony-slot ceremony) *slot-flash-left* *slot-flash-time*))
      (let ((camera (and +main+ (scene +main+) (camera (scene +main+)))))
        (when camera (setf (fov camera) (float (start-fov ceremony) 0f0))))
      (when *player*
        (setf (vx (rotation *player*)) (float (start-pitch ceremony) 0f0)
              (vy (rotation *player*)) (float (start-yaw ceremony) 0f0)
              (cast-time *player*) NIL)
        (place-camera *player*))
      (despawn ceremony)
      (when (eq *game-state* :forging)
        (setf *game-state* :forge)
        (forge-changed)))))

(defun forge-make-and-show ()
  "The Make button: make the draft (FORGE-MAKE) and, if it was made, show it forged."
  (let* ((sink *forge-sink*)
         (spell (forge-make)))
    (when spell
      (start-forging spell (if (weapon-sink-p sink) sink *forge-sink*)))))

(defun preload-forging (scene)
  "Load what the forging moment shows, which only appears mid-game; a new scene has none under way."
  (setf *forging* NIL)
  (preload (make-instance 'forge-sigil) scene)
  (loop for (nil name) on *loot-rune-animations* by #'cddr
        do (preload (make-instance 'forge-rune :animation (find-fx-animation name)) scene)))
