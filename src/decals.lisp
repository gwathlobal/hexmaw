(in-package #:hexmaw)

;;; Decals: moss, cracks, scorch marks, chains, plaques, damp, a bloody handprint and roots lying flat
;;; on a level's walls (a blueprint's `decal NAME Y [SKIP]`, hexmaw.blueprint:*DECAL-KINDS*). Each
;;; lies on the wall nearest its cells, its bottom Y over the floor, a hair out from the face, and is
;;; lit as that wall is. They never move, so the pool writes them all into one vertex buffer as the
;;; level is entered and draws them in one call. A decal may be left out of a generated level by
;;; chance, rolled from where it is as a prop's is (PROP-SKIPPED-P). Nothing is saved: the level
;;; lays them again as it is built.

(define-asset (hexmaw decals) image #p"sprites/decals/decals.png"
  :min-filter :nearest :mag-filter :nearest)

(defparameter *decal-stand-off* 0.012 "Metres off its wall a decal lies, clear of the wall's depth.")
(defparameter *decal-wall-reach* 1.0 "Metres within which a decal looks for its wall.")

(defvar *decal-spots* (make-array 0 :adjustable T :fill-pointer T)
  "The level's decals, each (FRAME X Y Z NX NZ): its frame in the strip, the middle of its bottom
edge on the wall, and the wall's outward normal. CLEAR-LEVEL empties it, ADD-DECAL-POOL draws them.")

(defvar *decal-atlas* NIL "The decals' strip's index (tools/assemble_props.py), read once.")

(defun decal-atlas ()
  (or *decal-atlas*
      (setf *decal-atlas*
            (with-open-file (in (data-path "sprites/decals/decals.lisp"))
              (let ((*read-eval* NIL)) (read in))))))

(defun decal-frame (name)
  "NAME's frame in the decals' strip."
  (let ((entry (assoc name (getf (decal-atlas) :props) :test #'string-equal)))
    (unless entry (error "No decal ~s in the decals' strip." name))
    (second entry)))

(defun add-decal (name point &optional (skip 0))
  "A decal NAME on the wall nearest POINT (PLACE-BLOCK, from a block's decal_ empty), its bottom at
POINT's height, unless left out by chance; none without a wall within *DECAL-WALL-REACH*."
  (unless (prop-skipped-p point skip)
    (let ((middle (+ (vy point) (* 0.5 (/ (getf (decal-atlas) :cell-height) 64.0)))))
      (multiple-value-bind (distance nx nz) (wall-near (vx point) middle (vz point) *decal-wall-reach*)
        (when distance
          (let ((off (- *decal-stand-off* distance)))
            (vector-push-extend (list (decal-frame name)
                                      (+ (vx point) (* nx off)) (vy point) (+ (vz point) (* nz off))
                                      nx nz)
                                *decal-spots*)))))))

(defparameter *decal-vertex-floats* 8 "Position (3), texel (2), frame (1), the wall's normal X and Z (2).")

(define-shader-entity decal-pool (lit-entity renderable listener)
  ((count :initform 0 :reader pool-count :documentation "Vertices.")
   (vao :reader pool-vao)))

(defmethod initialize-instance :after ((pool decal-pool) &key)
  (let* ((atlas (decal-atlas))
         (cw (getf atlas :cell-width)) (ch (getf atlas :cell-height))
         (w (/ cw 64.0)) (h (/ ch 64.0))
         (n (max 1 (length *decal-spots*)))
         (data (make-array (* n 6 *decal-vertex-floats*) :element-type 'single-float :initial-element 0f0))
         (stride (* 4 *decal-vertex-floats*))
         (k 0))
    (loop for (frame x y z nx nz) across *decal-spots*
          ;; Across the wall as one faces it: right of the outward normal.
          for rx = nz for rz = (- nx)
          do (loop for (u v) in '((0 0) (1 0) (1 1) (0 0) (1 1) (0 1))
                   for o = (* k *decal-vertex-floats*)
                   for across = (* (- u 0.5) w)
                   do (setf (aref data o) (float (+ x (* rx across)) 0f0)
                            (aref data (+ o 1)) (float (+ y (* v h)) 0f0)
                            (aref data (+ o 2)) (float (+ z (* rz across)) 0f0)
                            (aref data (+ o 3)) (float (* u cw) 0f0)
                            (aref data (+ o 4)) (float (* v ch) 0f0)
                            (aref data (+ o 5)) (float frame 0f0)
                            (aref data (+ o 6)) (float nx 0f0)
                            (aref data (+ o 7)) (float nz 0f0))
                      (incf k)))
    (let ((vbo (make-instance 'vertex-buffer :buffer-data data :data-usage :static-draw)))
      (setf (slot-value pool 'count) k
            (slot-value pool 'vao) (make-instance 'vertex-array
                                                  :vertex-form :triangles
                                                  :bindings `((,vbo :size 3 :offset 0 :stride ,stride :index 0)
                                                              (,vbo :size 2 :offset 12 :stride ,stride :index 1)
                                                              (,vbo :size 3 :offset 20 :stride ,stride :index 2)))))))

(defmethod stage :after ((pool decal-pool) (area staging-area))
  (stage (pool-vao pool) area)
  (stage (// 'hexmaw 'decals) area))

(defmethod bind-textures :after ((pool decal-pool))
  (bind (// 'hexmaw 'decals) :texture0))

(defun add-decal-pool (scene)
  "Enter the level's decals, *DECAL-SPOTS*, into SCENE as one pool (SETUP-SCENE), if it has any."
  (when (< 0 (length *decal-spots*))
    (enter (make-instance 'decal-pool) scene)))

(defmethod render ((pool decal-pool) (program shader-program))
  (when (< 0 (pool-count pool))
    (let ((atlas (decal-atlas)))
      (setf (uniform program "view_matrix") (view-matrix))
      (setf (uniform program "projection_matrix") (projection-matrix))
      (set-fog-uniforms program)
      (setf (uniform program "light_snap") (float *wall-light-snap* 0f0))
      (setf (uniform program "light_bands") (float *wall-light-bands* 0f0))
      (setf (uniform program "decals") 0
            (uniform program "cell") (vec2 (getf atlas :cell-width) (getf atlas :cell-height)))
      (render-array (pool-vao pool) :vertex-count (pool-count pool)))))

(define-class-shader (decal-pool :vertex-shader)
  "layout (location = 0) in vec3 position;
layout (location = 1) in vec2 in_texel;
layout (location = 2) in vec3 in_frame_normal;
uniform mat4 view_matrix;
uniform mat4 projection_matrix;
out vec2 v_texel;
flat out float v_frame;
flat out vec3 v_normal;
out vec3 v_world_position;
out vec3 v_view_position;

void main(){
  vec4 view_position = view_matrix * vec4(position, 1.0);
  gl_Position = projection_matrix * view_position;
  v_texel = in_texel;
  v_frame = in_frame_normal.x;
  v_normal = vec3(in_frame_normal.y, 0.0, in_frame_normal.z);
  v_world_position = position;
  v_view_position = view_position.xyz;
}")

(define-class-shader (decal-pool :fragment-shader)
  "in vec2 v_texel;
flat in float v_frame;
flat in vec3 v_normal;
in vec3 v_world_position;
in vec3 v_view_position;
uniform sampler2D decals;
uniform vec2 cell;
out vec4 color;

void main(){
  // The image's first row is its bottom, as Trial loads it.
  ivec2 t = ivec2(clamp(floor(v_texel), vec2(0.0), cell - 1.0)) + ivec2(int(v_frame) * int(cell.x), 0);
  vec4 c = texelFetch(decals, t, 0);
  if(c.a < 0.5) discard;
  // Lit as the wall it lies on.
  vec3 light = band_light(light_at(snap_position(v_world_position), v_normal, 1.0, v_world_position + v_normal * 0.05));
  vec3 lamp = lamp_part(light);
  color = vec4(fog_lit(c.rgb * (light - lamp), c.rgb * lamp, length(v_view_position)), 1.0);
  color.rgb = nova_sweep(color.rgb, v_world_position, false);
}")
