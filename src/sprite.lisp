(in-package #:hexmaw)

;;; Doom-style billboard sprites. A billboard turns to face the camera plane and
;;; picks one of five views (front, front-quarter, side, back-quarter, back) from
;;; the angle between the way it faces and the direction to the camera. Atlases
;;; come from tools/slice_turnaround.py, whose turned views all face image-left;
;;; they are mirrored when the camera is on the sprite's other side.

;; A unit quad standing on its bottom edge, so a billboard's location is its feet.
(define-asset (hexmaw billboard-quad) mesh
    (make-rectangle-mesh 1 1 :y 0.5))

(defun read-atlas (file)
  "Read an atlas index written by tools/slice_turnaround.py, FILE under data/: a plist."
  (with-open-file (in (data-path file))
    (let ((*read-eval* NIL))
      (read in))))

;;; Frame animations: a strip of frames from tools/slice_frames.py, played by effect
;;; sprites (fx.lisp) and by creatures as they die.

(defclass fx-animation ()
  ((texture :initarg :texture :reader animation-texture)
   (atlas :initarg :atlas :reader animation-atlas)
   (fps :initarg :fps :reader animation-fps)
   (loop-p :initarg :loop :reader animation-loop-p
           :documentation "Loop forever; otherwise the sprite leaves after the last frame.")
   (size :initarg :size :reader animation-size :documentation "Frame height in metres.")))

(defvar *fx-animations* (make-hash-table :test 'eq))

(defun find-fx-animation (name)
  (or (gethash name *fx-animations*) (error "No effect animation named ~s." name)))

(defmacro define-fx-animation (name strip &key (fps 12) loop (size 1.0))
  "Define effect animation NAME from STRIP, a path under data/ without extension:
the STRIP.png and STRIP.lisp that tools/slice_frames.py writes."
  `(progn
     (define-asset (hexmaw ,name) image
         ,(pathname (format NIL "~a.png" strip))
       :min-filter :nearest :mag-filter :nearest)
     (setf (gethash ',name *fx-animations*)
           (make-instance 'fx-animation :texture (// 'hexmaw ',name)
                                        :atlas (read-atlas ,(format NIL "~a.lisp" strip))
                                        :fps ,fps :loop ,loop :size ,size))))

(define-shader-entity billboard (lit-entity vertex-entity textured-entity transformed-entity listener)
  ((vertex-array :initform (// 'hexmaw 'billboard-quad))
   (atlas :initarg :atlas :accessor atlas)
   (facing :initarg :facing :initform 0.0 :accessor facing
           :documentation "Yaw the sprite faces, as for the player: 0 faces -Z, pi/2 faces +X.")
   (sprite-height :initarg :sprite-height :initform 1.5 :accessor sprite-height)
   (view-index :initform 0 :accessor view-index)
   (mirrored :initform NIL :accessor mirrored)
   (frame-uv :initform (vec4 0 0 1 1) :reader frame-uv)
   (tint :initform (vec4 0 0 0 0) :reader tint
         :documentation "RGB mixed over the sprite by A, for hit flashes and the like.")))

(defmethod initialize-instance :after ((sprite billboard) &key)
  (let ((atlas (atlas sprite))
        (h (float (sprite-height sprite) 0f0)))
    (setf (scaling sprite) (vec (* h (/ (getf atlas :cell-width) (getf atlas :cell-height))) h 1))))

(declaim (inline atan2f wrap-angle))
(defun atan2f (y x)
  "ATAN of Y over X in single floats. Per-frame code uses it: ATAN on arguments the compiler
doesn't know are single floats boxes a double."
  (atan (float y 0f0) (float x 0f0)))

(defun wrap-angle (angle)
  "ANGLE in radians brought within -pi to pi, in single floats: PI is a double, and arithmetic
with it boxes one."
  (- (mod (+ (float angle 0f0) #.(float pi 0f0)) #.(float (* 2 pi) 0f0)) #.(float pi 0f0)))

(defun billboard-view (sprite camera-location)
  "The view index (0 front .. 4 back) for a camera at CAMERA-LOCATION, and whether
the camera is on the side that needs the mirrored view. Allocates nothing."
  (let* ((loc (location sprite))
         (facing (float (facing sprite) 0f0))
         (dx (- (float (vx camera-location) 0f0) (float (vx loc) 0f0)))
         (dz (- (float (vz camera-location) 0f0) (float (vz loc) 0f0)))
         (fx (sin facing))
         (fz (- (cos facing)))
         ;; Signed angle from the facing direction to the camera, around +Y.
         (angle (atan2f (- (* fz dx) (* fx dz)) (+ (* fx dx) (* fz dz)))))
    (declare (type single-float facing dx dz fx fz)
             (type (single-float #.(float (- pi) 0f0) #.(float pi 0f0)) angle))
    (values (min 4 (round (abs angle) #.(float (/ pi 4) 0f0)))
            (< angle 0))))

(defun strip-uv (uv atlas index count &optional mirrored)
  "Point UV (u, v, du, dv) at cell INDEX of ATLAS, a strip of COUNT cells side by
side; negative du mirrors."
  (let* ((cell (getf atlas :cell-width))
         (gap (getf atlas :gap))
         (width (float (+ (* count cell) (* (1- count) gap)) 0f0))
         (u0 (/ (* index (+ cell gap)) width))
         (du (/ cell width)))
    (if mirrored
        (setf (vx uv) (+ u0 du) (vz uv) (- du))
        (setf (vx uv) u0 (vz uv) du))
    (setf (vy uv) 0.0 (vw uv) 1.0)
    uv))

(defun update-frame-uv (sprite)
  "Point FRAME-UV at the current view's atlas cell."
  (let ((atlas (atlas sprite)))
    (strip-uv (frame-uv sprite) atlas (view-index sprite) (length (getf atlas :views)) (mirrored sprite))))

(define-handler (billboard tick) ()
  (let ((camera (camera (scene +main+))))
    (when (typep camera 'fps-camera)
      (multiple-value-bind (index mirrored) (billboard-view billboard (location camera))
        ;; A sprite with one view (the townsfolk) shows it from every side.
        (when (null (rest (getf (atlas billboard) :views)))
          (setf index 0 mirrored NIL))
        (setf (view-index billboard) index
              ;; Front and back are symmetric; mirroring them would only make them flicker.
              (mirrored billboard) (and mirrored (< 0 index 4))))
      ;; Face the camera plane rather than the camera position, as Doom does.
      (!qfrom-angle (orientation billboard) +vy+ (- (vy (rotation camera))))))
  (update-frame-uv billboard))

(defvar *light-probe* (vec3) "Scratch: the point a sprite's light is decided at.")

(defmethod render :before ((sprite billboard) (program shader-program))
  (when (first-this-frame-p program)
    (set-fog-uniforms program)
    (setf (uniform program "light_snap") (float *sprite-light-snap* 0f0))
    (setf (uniform program "light_bands") (float *sprite-light-bands* 0f0)))
  (setf (uniform program "frame_uv") (frame-uv sprite))
  (setf (uniform program "tint") (tint sprite))
  ;; Rooms decide the light at the middle of the body, so the whole sprite is lit alike.
  (let ((probe *light-probe*))
    (v<- probe (location sprite))
    (incf (vy probe) (* 0.5 (sprite-height sprite)))
    (setf (uniform program "light_probe") probe)))

(define-class-shader (billboard :vertex-shader)
  "layout (location = TRIAL_V_UV) in vec2 in_uv;
out vec2 uv;
uniform vec4 frame_uv;

void main(){
  maybe_call_next_method();
  uv = frame_uv.xy + in_uv * frame_uv.zw;
}")

(define-class-shader (billboard :fragment-shader)
  "in vec3 v_view_position;
in vec3 v_world_position;
uniform vec4 tint;
uniform vec3 light_probe;
// A wall carving's outward normal, and 1 for one lit as its wall is (banner.lisp); left at 0, a sprite
// takes the light whatever its angle.
uniform vec4 wall_light;
out vec4 color;

void main(){
  maybe_call_next_method();
  if(color.a < 0.5) discard;
  vec3 light = band_light(light_at(snap_position(v_world_position), wall_light.xyz, wall_light.w, light_probe));
  vec3 lamp = lamp_part(light);
  // The tint (a hit's flash) covers both parts, and fogs with the ambient one.
  vec3 glow = color.rgb * lamp * (1.0 - tint.a);
  color.rgb = mix(color.rgb * light, tint.rgb, tint.a) - glow;
  color.rgb = fog_lit(color.rgb, glow, length(v_view_position));
  color.rgb = nova_sweep(color.rgb, v_world_position, false);
}")
