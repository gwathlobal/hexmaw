(in-package #:hexmaw)

;;; Props: urns, crates, bones, braziers and the like, standing on a level's floors (a
;;; blueprint's `prop NAME`, hexmaw.blueprint:*PROP-KINDS*). They never move, so the pool writes
;;; them into one vertex buffer once, as the level is entered, and draws them all in one call:
;;; each a quad the vertex shader turns to the camera's plane as a billboard is, lit as the
;;; monsters are (at the middle of its body, the angle ignored). One that blocks the way has a
;;; box round it, solid and never drawn (SOLID-HIDDEN-P). A brazier burns: its flame is frames of
;;; the strip played on the pool's own clock, with a lamp and embers as a torch has. A prop may be
;;; left out of a generated level by chance, rolled from where it stands so a seed keeps it.

(define-asset (hexmaw props) image #p"sprites/props/props.png"
  :min-filter :nearest :mag-filter :nearest)

(defparameter *prop-fps* 10.0 "Frames a second of a prop with several (the brazier's flame).")
(defparameter *brazier-color* (vec 1.05 0.62 0.28) "The light of a brazier's coals.")
(defparameter *brazier-radius* 7.0 "How far a brazier's lamp reaches.")
(defparameter *brazier-flicker* 0.18 "How much a brazier's lamp flickers.")

(defvar *prop-spots* (make-array 0 :adjustable T :fill-pointer T)
  "The props of the level built: (NAME . POINT) each, its point on the floor it stands on.
CLEAR-LEVEL empties it, and ADD-PROP-POOL draws them.")

(defvar *prop-atlas* NIL "The props' strip's index (tools/assemble_props.py), read once.")

(defun prop-atlas ()
  (or *prop-atlas*
      (setf *prop-atlas*
            (with-open-file (in (data-path "sprites/props/props.lisp"))
              (let ((*read-eval* NIL)) (read in))))))

(defun prop-frames (name)
  "NAME's first frame in the props' strip and how many it has."
  (let ((entry (assoc name (getf (prop-atlas) :props) :test #'string-equal)))
    (unless entry (error "No prop ~s in the props' strip." name))
    (values (second entry) (third entry))))

(defun prop-kind (name)
  (rest (assoc name hexmaw.blueprint:*prop-kinds* :test #'string-equal)))

(defun prop-skipped-p (point skip)
  "True if a prop at POINT is left out, SKIP percent of the time on a generated level: rolled from
the point, so the same level always has the same props, and the level's random states untouched."
  (and (eq *level* :generated) (plusp skip)
       ;; Its own hash, not SXHASH, which may change between SBCL's versions and so builds.
       (< (mod (logxor (* 73856093 (round (* 4 (vx point))))
                       (* 19349663 (round (* 4 (vy point))))
                       (* 83492791 (round (* 4 (vz point)))))
               100)
          skip)))

(defun add-prop (name point &optional (skip 0))
  "A prop NAME standing at POINT (PLACE-BLOCK, from a block's prop_ empty), unless left out by
chance (PROP-SKIPPED-P). One that blocks the way gets its box; a brazier burns."
  (when (prop-skipped-p point skip)
    (return-from add-prop))
  (vector-push-extend (cons name (vcopy point)) *prop-spots*)
  (let* ((kind (prop-kind name)) (r (getf kind :solid)))
    (when r
      (vector-push-extend (make-solid (- (vx point) r) (vy point) (- (vz point) r)
                                      (+ (vx point) r) (+ (vy point) (getf kind :height)) (+ (vz point) r)
                                      0 0 (surface-strike (getf kind :material)) T)
                          *solids*)))
  (when (string-equal name "brazier")
    (let* ((top (* 0.8 (getf (prop-kind name) :height)))
           (x (vx point)) (y (+ (vy point) top)) (z (vz point)))
      (add-torch-embers x y z 0.5)
      (vector-push-extend (location (add-lamp (vec x (+ y 0.3) z) *brazier-color* *brazier-radius*
                                              :flicker *brazier-flicker*))
                          *torch-points*))))

(defparameter *prop-vertex-floats* 7 "Position (3), corner across and up (2), first frame, frames.")

(define-shader-entity prop-pool (lit-entity renderable listener)
  ((count :initform 0 :reader pool-count :documentation "Vertices.")
   (clock :initform 0.0 :accessor prop-clock)
   (data :reader pool-data)
   (vbo :reader pool-vbo)
   (vao :reader pool-vao)))

(defmethod initialize-instance :after ((pool prop-pool) &key)
  (let* ((n (max 1 (length *prop-spots*)))
         (data (make-array (* n 6 *prop-vertex-floats*) :element-type 'single-float :initial-element 0f0))
         (stride (* 4 *prop-vertex-floats*))
         (corners '((-0.5 0.0) (0.5 0.0) (0.5 1.0) (-0.5 0.0) (0.5 1.0) (-0.5 1.0)))
         (k 0))
    (loop for (name . p) across *prop-spots*
          do (multiple-value-bind (first frames) (prop-frames name)
               (loop for (u v) in corners
                     for o = (* k *prop-vertex-floats*)
                     do (setf (aref data o) (vx p) (aref data (+ o 1)) (vy p) (aref data (+ o 2)) (vz p)
                              (aref data (+ o 3)) (float u 0f0) (aref data (+ o 4)) (float v 0f0)
                              (aref data (+ o 5)) (float first 0f0) (aref data (+ o 6)) (float frames 0f0))
                        (incf k))))
    (let ((vbo (make-instance 'vertex-buffer :buffer-data data :data-usage :static-draw)))
      (setf (slot-value pool 'count) k
            (slot-value pool 'data) data
            (slot-value pool 'vbo) vbo
            (slot-value pool 'vao) (make-instance 'vertex-array
                                                  :vertex-form :triangles
                                                  :bindings `((,vbo :size 3 :offset 0 :stride ,stride :index 0)
                                                              (,vbo :size 2 :offset 12 :stride ,stride :index 1)
                                                              (,vbo :size 2 :offset 20 :stride ,stride :index 2)))))))

(defmethod stage :after ((pool prop-pool) (area staging-area))
  (stage (pool-vao pool) area)
  (stage (// 'hexmaw 'props) area))

(defmethod bind-textures :after ((pool prop-pool))
  (bind (// 'hexmaw 'props) :texture0))

(defun add-prop-pool (scene)
  "Enter the level's props, *PROP-SPOTS*, into SCENE as one pool (SETUP-SCENE), if it has any."
  (when (< 0 (length *prop-spots*))
    (enter (make-instance 'prop-pool) scene)))

(define-handler (prop-pool tick) (dt)
  ;; Wrapped long after any strip's loop, so the clock stays a small float.
  (unless (frozen-p)
    (setf (prop-clock prop-pool) (mod (+ (prop-clock prop-pool) (float dt 0f0)) 3600.0))))

(defmethod render ((pool prop-pool) (program shader-program))
  (when (< 0 (pool-count pool))
    (let* ((atlas (prop-atlas))
           (camera (camera (scene +main+)))
           (yaw (vy (rotation camera))))
      (setf (uniform program "view_matrix") (view-matrix))
      (setf (uniform program "projection_matrix") (projection-matrix))
      (set-fog-uniforms program)
      (setf (uniform program "light_snap") (float *sprite-light-snap* 0f0))
      (setf (uniform program "light_bands") (float *sprite-light-bands* 0f0))
      (setf (uniform program "props") 0
            (uniform program "cell") (vec2 (getf atlas :cell-width) (getf atlas :cell-height))
            (uniform program "texels_per_metre") (float *texels-per-metre* 0f0)
            (uniform program "right") (vec3 (cos yaw) 0 (sin yaw))
            (uniform program "frame_clock") (* (prop-clock pool) (float *prop-fps* 0f0)))
      (render-array (pool-vao pool) :vertex-count (pool-count pool)))))

(define-class-shader (prop-pool :vertex-shader)
  "layout (location = 0) in vec3 position;
layout (location = 1) in vec2 in_corner;
layout (location = 2) in vec2 in_frames;
uniform mat4 view_matrix;
uniform mat4 projection_matrix;
uniform vec2 cell;
uniform float texels_per_metre;
uniform vec3 right;
uniform float frame_clock;
out vec2 v_texel;
flat out float v_frame;
out vec3 v_world_position;
out vec3 v_view_position;
flat out vec3 v_probe;

void main(){
  vec2 size = cell / texels_per_metre;
  vec3 world = position + right * (in_corner.x * size.x) + vec3(0.0, in_corner.y * size.y, 0.0);
  vec4 view_position = view_matrix * vec4(world, 1.0);
  gl_Position = projection_matrix * view_position;
  // The image's first row is its bottom, as Trial loads it.
  v_texel = vec2((in_corner.x + 0.5) * cell.x, in_corner.y * cell.y);
  // Each prop its own phase from where it stands, so braziers don't flicker in step.
  float phase = floor(fract(sin(dot(position.xz, vec2(12.9898, 78.233))) * 43758.5453) * 16.0);
  v_frame = in_frames.x + mod(floor(frame_clock) + phase, in_frames.y);
  v_world_position = world;
  v_view_position = view_position.xyz;
  // Rooms decide the light at the middle of its body, so the whole prop is lit alike.
  v_probe = position + vec3(0.0, 0.5 * size.y, 0.0);
}")

(define-class-shader (prop-pool :fragment-shader)
  "in vec2 v_texel;
flat in float v_frame;
in vec3 v_world_position;
in vec3 v_view_position;
flat in vec3 v_probe;
uniform sampler2D props;
uniform vec2 cell;
out vec4 color;

void main(){
  ivec2 t = ivec2(clamp(floor(v_texel), vec2(0.0), cell - 1.0)) + ivec2(int(v_frame) * int(cell.x), 0);
  vec4 c = texelFetch(props, t, 0);
  if(c.a < 0.5) discard;
  vec3 light = band_light(light_at(snap_position(v_world_position), vec3(0), 0.0, v_probe));
  vec3 lamp = lamp_part(light);
  vec3 glow = c.rgb * lamp;
  color = vec4(fog_lit(c.rgb * (light - lamp), glow, length(v_view_position)), 1.0);
  color.rgb = nova_sweep(color.rgb, v_world_position, false);
}")
