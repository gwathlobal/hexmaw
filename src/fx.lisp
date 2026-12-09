(in-package #:hexmaw)

;;; Animated effect sprites: projectiles, impact bursts. An animation is a strip
;;; of frames from tools/slice_frames.py, shown on a quad that always faces the
;;; camera. Fire is its own light, so effects skip fog and stay bright in the dark.

;; A unit quad centred on its origin, so an effect's location is its middle.
(define-asset (hexmaw centered-quad) mesh
    (make-rectangle-mesh 1 1))

(define-shader-entity fx-sprite (vertex-entity textured-entity transformed-entity listener)
  ((vertex-array :initform (// 'hexmaw 'centered-quad))
   (animation :initarg :animation :reader sprite-animation)
   (age :initform 0.0 :accessor age)
   (frame-uv :initform (vec4 0 0 1 1) :reader frame-uv)))

(defgeneric faces-camera-p (sprite)
  (:documentation "Whether SPRITE turns to face the camera as it is made: not a HUD piece (hud.lisp),
drawn flat on the screen, which turned so showed edge-on or from behind, and so not at all.")
  (:method ((sprite T)) T))

(defmethod initialize-instance :after ((sprite fx-sprite) &key)
  (let* ((animation (sprite-animation sprite))
         (atlas (animation-atlas animation))
         (h (float (animation-size animation) 0f0)))
    (setf (texture sprite) (animation-texture animation)
          (scaling sprite) (vec (* h (/ (getf atlas :cell-width) (getf atlas :cell-height))) h 1))
    ;; Its first frame and facing now, not at its first tick: one entered during a tick is drawn
    ;; before it, and showed the whole strip squeezed into one cell (the wildfire's flames, many a
    ;; second, as vertical stripes).
    (strip-uv (frame-uv sprite) atlas 0 (getf atlas :frames))
    (let ((camera (and +main+ (scene +main+) (camera (scene +main+)))))
      (when (and (typep camera 'fps-camera) (faces-camera-p sprite))
        (face-camera sprite camera)))))

(defun swap-animation (sprite animation)
  "Show ANIMATION's strip on SPRITE from now on. Its texture must be loaded already: in use by
an entity in the scene, or preloaded."
  (unless (eq animation (sprite-animation sprite))
    (setf (slot-value sprite 'animation) animation
          (texture sprite) (animation-texture animation))))

(defun spawn-fx (name location container)
  "Play effect animation NAME once at LOCATION. Returns the effect sprite."
  (let ((sprite (make-instance 'fx-sprite :animation (find-fx-animation name) :location (vcopy location))))
    (enter sprite container)
    sprite))

(defun despawn (entity)
  (when (container entity)
    (leave entity (container entity))))

(defvar *yaw-quat* (quat))

(defun face-camera (entity camera)
  "Turn ENTITY parallel to the view plane of fps-camera CAMERA: about X by the pitch, then
about +Y by the yaw, as the camera turns. (NQ* A B turns by A first, so the pitch goes in A:
the other way round turned it about world X after the yaw, which at any yaw but 0 laid it
over toward the ceiling or floor.)"
  (let ((rotation (rotation camera)))
    (!qfrom-angle (orientation entity) +vx+ (- (vx rotation)))
    (!qfrom-angle *yaw-quat* +vy+ (- (vy rotation)))
    (nq* (orientation entity) *yaw-quat*)))

(define-handler (fx-sprite tick) (dt)
  (unless (frozen-p)
    (incf (age fx-sprite) dt))
  (let* ((animation (sprite-animation fx-sprite))
         (atlas (animation-atlas animation))
         (count (getf atlas :frames))
         (frame (floor (* (age fx-sprite) (animation-fps animation))))
         (camera (camera (scene +main+))))
    (cond ((animation-loop-p animation)
           (setf frame (mod frame count)))
          ((<= count frame)
           (despawn fx-sprite)
           (setf frame (1- count))))
    (strip-uv (frame-uv fx-sprite) atlas frame count)
    (when (typep camera 'fps-camera)
      (face-camera fx-sprite camera))))

(defmethod render :before ((sprite fx-sprite) (program shader-program))
  (setf (uniform program "frame_uv") (frame-uv sprite)))

(define-class-shader (fx-sprite :vertex-shader)
  "layout (location = TRIAL_V_UV) in vec2 in_uv;
out vec2 uv;
uniform vec4 frame_uv;

void main(){
  maybe_call_next_method();
  uv = frame_uv.xy + in_uv * frame_uv.zw;
}")

(define-class-shader (fx-sprite :fragment-shader)
  "out vec4 color;

void main(){
  maybe_call_next_method();
  if(color.a < 0.5) discard;
}")
