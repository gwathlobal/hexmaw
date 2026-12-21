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

(defparameter *decal-slide* 0.6 "How far along its wall a decal may move from its spot to lie wholly on it.")

(defun decal-fits-p (x y z nx nz w h)
  "True if a decal W wide and H tall whose bottom middle is X Y Z, on a face whose outward normal is
NX NZ, lies wholly on that face: solid just behind it everywhere and nothing just in front of it.
Laid on the nearest wall alone, one hung past a pillar's corner into the air."
  (let ((rx nz) (rz (- nx)))
    ;; To within a centimetre of its edges: the art reaches them.
    (loop for i from 0 to 8
          for across = (* (- (/ i 8) 0.5) (- w 0.02))
          always (loop for j from 0 to 5
                       for up = (+ 0.01 (* (/ j 5) (- h 0.02)))
                       for px = (+ x (* rx across)) for pz = (+ z (* rz across)) for py = (+ y up)
                       always (and (solid-at (float (- px (* nx 0.03)) 0f0) (float py 0f0) (float (- pz (* nz 0.03)) 0f0))
                                   (not (solid-at (float (+ px (* nx 0.03)) 0f0) (float py 0f0) (float (+ pz (* nz 0.03)) 0f0))))))))

(defun add-decal (name point &optional (skip 0) (slide *decal-slide*))
  "A decal NAME on the wall nearest POINT (PLACE-BLOCK, from a block's decal_ empty), its bottom at
POINT's height, unless left out by chance; none without a wall within *DECAL-WALL-REACH*. It moves
along the wall, up to SLIDE (*DECAL-SLIDE*), to lie wholly on it (DECAL-FITS-P), and is left out if it can't."
  (unless (prop-skipped-p point skip)
    (let* ((atlas (decal-atlas))
           ;; Its own picture's width where the index has it (its half-width), else the cell's.
           (entry (assoc name (getf atlas :props) :test #'string-equal))
           (half (fourth entry)) (tall (fifth entry))
           (w (if half (* 2 half) (/ (getf atlas :cell-width) 64.0)))
           (h (or tall (/ (getf atlas :cell-height) 64.0)))
           (middle (+ (vy point) (* 0.5 h))))
      (multiple-value-bind (distance nx nz) (wall-near (vx point) middle (vz point) *decal-wall-reach*)
        (when distance
          (let* ((off (- *decal-stand-off* distance))
                 (x (+ (vx point) (* nx off))) (z (+ (vz point) (* nz off)))
                 ;; The face itself, where the fit is tested from.
                 (fx (- x (* nx *decal-stand-off*))) (fz (- z (* nz *decal-stand-off*)))
                 (slide (loop for k from 0 to (round slide 0.1)
                              thereis (loop for d in (if (= k 0) '(0.0) (list (* 0.1 k) (* -0.1 k)))
                                            when (decal-fits-p (+ fx (* nz d)) (vy point) (- fz (* nx d)) nx nz w h)
                                              return d))))
            (when slide
              (vector-push-extend (list (decal-frame name)
                                        (+ x (* nz slide)) (vy point) (- z (* nx slide))
                                        nx nz)
                                  *decal-spots*))))))))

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

;;; Wrung holes: the wyrm theme's black holes in its walls, the wall round each twisted down into it,
;;; and behind the mouth a tunnel narrowing away into the wall, red motes drifting far down it. The
;;; twist is the wall's own texture (*WYRM-HOLE-WALL*), read where the shader turns and drags each texel
;;; toward the mouth, the more the nearer, and not at all at *WYRM-HOLE-REACH*: so its courses, joints and
;;; cracks run on into the spiral, with no edge. The wall is solid behind: the tunnel is drawn by the
;;; shader alone, the view's ray stepped through planes behind the wall (*WYRM-HOLE-LAYERS*), so it
;;; shifts as one moves, as a hole would. One pool draws them all, as the decals' does.

(defparameter *wyrm-hole-size* 1.6 "Metres across the hole's picture, rim and all.")
(defparameter *wyrm-hole-radius* 0.33 "Metres from the hole's middle to its mouth: the tunnel's width there.")
(defparameter *wyrm-hole-rise* 0.7 "How high over its floor the hole's picture starts.")
(defparameter *wyrm-hole-reach* 0.78 "Metres from the hole's middle at which the wall is no longer twisted.")
(defparameter *wyrm-hole-twist* 2.6 "Radians the wall is turned at the mouth, falling to none at the reach.")
(defparameter *wyrm-hole-pull* 0.45 "Metres the wall is dragged in at the mouth: it is read that much further out.")
(defparameter *wyrm-hole-wall* 'wyrm-wall "The texture of the walls the holes are in, which the twist is made of.")
(defparameter *wyrm-hole-layers* '(10 0.15 0.33)
  "The planes the tunnel is drawn through: how many, the first's depth behind the wall, and the step.")
(defparameter *wyrm-hole-narrowing* 0.6 "How much of its width the tunnel has lost at its deepest plane.")
(defparameter *wyrm-mote-color* (vec 1.0 0.16 0.08) "The motes' red, as bright as they burn.")

(defvar *wyrm-holes* (make-array 0 :adjustable T :fill-pointer T)
  "The level's wrung holes, each (X Y Z NX NZ): its picture's bottom middle, on its wall, and the wall's
outward normal. CLEAR-LEVEL empties it.")

(defparameter *wyrm-hole-spacing* 5.0 "Metres a wrung hole keeps from another: two in a room's corner stared.")

(defun add-wyrm-hole (point)
  "A wrung hole on the wall nearest POINT, its picture *WYRM-HOLE-RISE* over POINT's height, if it lies
wholly on that wall there (DECAL-FITS-P), moving along it as a decal does, and no other is within
*WYRM-HOLE-SPACING*."
  (let* ((size *wyrm-hole-size*)
         (y (+ (vy point) *wyrm-hole-rise*)))
    (multiple-value-bind (distance nx nz) (wall-near (vx point) (+ y (* 0.5 size)) (vz point) *decal-wall-reach*)
      (when (and distance
                 (notany (lambda (hole) (destructuring-bind (x hy z &rest rest) hole
                                          (declare (ignore rest))
                                          (< (+ (expt (- x (vx point)) 2) (expt (- hy y) 2) (expt (- z (vz point)) 2))
                                             (expt *wyrm-hole-spacing* 2))))
                         *wyrm-holes*))
        (let* ((off (- *decal-stand-off* distance))
               (x (+ (vx point) (* nx off))) (z (+ (vz point) (* nz off)))
               (fx (- x (* nx *decal-stand-off*))) (fz (- z (* nz *decal-stand-off*)))
               (slide (loop for k from 0 to (round *decal-slide* 0.1)
                            thereis (loop for d in (if (= k 0) '(0.0) (list (* 0.1 k) (* -0.1 k)))
                                          when (decal-fits-p (+ fx (* nz d)) y (- fz (* nx d)) nx nz size size)
                                            return d))))
          (when slide
            (vector-push-extend (list (+ x (* nz slide)) y (- z (* nx slide)) nx nz) *wyrm-holes*)))))))

(define-shader-entity wyrm-hole-pool (lit-entity renderable listener)
  ((count :initform 0 :reader pool-count :documentation "Vertices.")
   (vao :reader pool-vao)))

(defmethod initialize-instance :after ((pool wyrm-hole-pool) &key)
  (let* ((size *wyrm-hole-size*)
         (n (max 1 (length *wyrm-holes*)))
         (data (make-array (* n 6 7) :element-type 'single-float :initial-element 0f0))
         (k 0))
    (loop for (x y z nx nz) across *wyrm-holes*
          for rx = nz for rz = (- nx)
          do (loop for (u v) in '((0 0) (1 0) (1 1) (0 0) (1 1) (0 1))
                   for o = (* k 7)
                   for across = (* (- u 0.5) size)
                   do (setf (aref data o) (float (+ x (* rx across)) 0f0)
                            (aref data (+ o 1)) (float (+ y (* v size)) 0f0)
                            (aref data (+ o 2)) (float (+ z (* rz across)) 0f0)
                            (aref data (+ o 3)) (float (* u size) 0f0)
                            (aref data (+ o 4)) (float (* v size) 0f0)
                            (aref data (+ o 5)) (float nx 0f0)
                            (aref data (+ o 6)) (float nz 0f0))
                      (incf k)))
    (let ((vbo (make-instance 'vertex-buffer :buffer-data data :data-usage :static-draw)))
      (setf (slot-value pool 'count) k
            (slot-value pool 'vao) (make-instance 'vertex-array
                                                  :vertex-form :triangles
                                                  :bindings `((,vbo :size 3 :offset 0 :stride 28 :index 0)
                                                              (,vbo :size 2 :offset 12 :stride 28 :index 1)
                                                              (,vbo :size 2 :offset 20 :stride 28 :index 2)))))))

(defmethod stage :after ((pool wyrm-hole-pool) (area staging-area))
  (stage (pool-vao pool) area)
  (stage (// 'hexmaw *wyrm-hole-wall*) area))

(defmethod bind-textures :after ((pool wyrm-hole-pool))
  (bind (// 'hexmaw *wyrm-hole-wall*) :texture0))

(defun add-wyrm-hole-pool (scene)
  "Enter the level's wrung holes, *WYRM-HOLES*, into SCENE as one pool (SETUP-SCENE), if it has any."
  (when (< 0 (length *wyrm-holes*))
    (enter (make-instance 'wyrm-hole-pool) scene)))

(defmethod render ((pool wyrm-hole-pool) (program shader-program))
  (when (< 0 (pool-count pool))
    (setf (uniform program "view_matrix") (view-matrix))
    (setf (uniform program "projection_matrix") (projection-matrix))
    (set-fog-uniforms program)
    (setf (uniform program "light_snap") (float *wall-light-snap* 0f0))
    (setf (uniform program "light_bands") (float *wall-light-bands* 0f0))
    (destructuring-bind (layers first step) *wyrm-hole-layers*
      (setf (uniform program "wall") 0
            (uniform program "hole_size") (float *wyrm-hole-size* 0f0)
            (uniform program "reach") (float *wyrm-hole-reach* 0f0)
            (uniform program "twist") (float *wyrm-hole-twist* 0f0)
            (uniform program "pull") (float *wyrm-hole-pull* 0f0)
            (uniform program "hole_radius") (float *wyrm-hole-radius* 0f0)
            (uniform program "layers") layers
            (uniform program "first_layer") (float first 0f0)
            (uniform program "layer_step") (float step 0f0)
            (uniform program "narrowing") (float *wyrm-hole-narrowing* 0f0)
            (uniform program "mote_color") *wyrm-mote-color*
            (uniform program "clock") (float *light-clock* 0f0)
            (uniform program "texels_per_metre") (float *texels-per-metre* 0f0)))
    (render-array (pool-vao pool) :vertex-count (pool-count pool))))

(define-class-shader (wyrm-hole-pool :vertex-shader)
  "layout (location = 0) in vec3 position;
layout (location = 1) in vec2 in_local;
layout (location = 2) in vec2 in_normal;
uniform mat4 view_matrix;
uniform mat4 projection_matrix;
out vec2 v_local;
flat out vec3 v_normal;
out vec3 v_world_position;
out vec3 v_view_position;

void main(){
  vec4 view_position = view_matrix * vec4(position, 1.0);
  gl_Position = projection_matrix * view_position;
  v_local = in_local;
  v_normal = vec3(in_normal.x, 0.0, in_normal.y);
  v_world_position = position;
  v_view_position = view_position.xyz;
}")

(define-class-shader (wyrm-hole-pool :fragment-shader)
  "in vec2 v_local;
flat in vec3 v_normal;
in vec3 v_world_position;
in vec3 v_view_position;
uniform sampler2D wall;
uniform float hole_size;
uniform float reach;
uniform float twist;
uniform float pull;
uniform float hole_radius;
uniform int layers;
uniform float first_layer;
uniform float layer_step;
uniform float narrowing;
uniform vec3 mote_color;
uniform float clock;
uniform float texels_per_metre;
out vec4 color;

float hash(float n){ return fract(sin(n) * 43758.5453); }

void main(){
  float dist = length(v_view_position);
  // Where it is on the wall as greybox.lisp's FACE_TEXEL lays the wall's texture (along, up), the
  // hole's middle there, and its texel's middle's offset from it, in the quad's (right, up).
  vec2 tangent = vec2(v_normal.z, -v_normal.x);
  if(tangent.x + tangent.y < -0.5 || (abs(tangent.x + tangent.y) <= 0.5 && tangent.x < 0.0)) tangent = -tangent;
  float sign_along = dot(vec2(v_normal.z, -v_normal.x), tangent);
  vec2 st_frag = vec2(dot(v_world_position.xz, tangent), v_world_position.y);
  vec2 q = v_local - vec2(0.5 * hole_size);
  vec2 middle = st_frag - vec2(sign_along * q.x, q.y);
  vec2 st_texel = (floor(st_frag * texels_per_metre) + 0.5) / texels_per_metre;
  vec2 qs = vec2(sign_along * (st_texel.x - middle.x), st_texel.y - middle.y);
  float rho = length(qs);
  if(reach < rho) discard;
  if(hole_radius < length(q)){
    // The wall, read turned and dragged toward the mouth: none of it at REACH, all at the mouth; so
    // beyond the twist it is the wall itself, texel for texel.
    float k = clamp(1.0 - (rho - hole_radius) / (reach - hole_radius), 0.0, 1.0);
    float a = atan(qs.y, qs.x) + twist * k * k;
    float r = rho + pull * k * k;
    vec2 turned = r * vec2(cos(a), sin(a));
    vec2 st = middle + vec2(sign_along * turned.x, turned.y);
    vec2 size = vec2(textureSize(wall, 0));
    vec3 c = texelFetch(wall, ivec2(mod(floor(st * texels_per_metre), size)), 0).rgb;
    // Shaded as the wall is by its facing, and darker in steps toward the mouth.
    c *= v_normal.x * v_normal.x * 0.75 + v_normal.z * v_normal.z * 0.6;
    c *= 1.0 - 0.6 * floor(k * k * k * 4.0) / 4.0;
    vec3 light = band_light(light_at(snap_position(v_world_position), v_normal, 1.0, v_world_position + v_normal * 0.05));
    vec3 lamp = lamp_part(light);
    color = vec4(fog_lit(c * (light - lamp), c * lamp, dist), 1.0);
    color.rgb = nova_sweep(color.rgb, v_world_position, false);
    return;
  }
  // The hole: the view's ray, stepped through planes behind the wall, meets the tunnel's twisted side
  // or a mote, in whole texels of each plane; else nothing, black.
  vec3 right = vec3(v_normal.z, 0.0, -v_normal.x);
  vec3 d = normalize(v_world_position - camera_position);
  float s = max(dot(d, -v_normal), 0.05);
  vec2 slope = vec2(dot(d, right), d.y) / s;
  float deepest = first_layer + layer_step * float(layers - 1);
  vec3 own = vec3(0.0);
  for(int k = 0; k < layers; k++){
    float z = first_layer + layer_step * float(k);
    float fade = 1.0 - z / (deepest + layer_step);
    vec2 p = floor((q + slope * z) * texels_per_metre) / texels_per_metre;
    float r = hole_radius * (1.0 - narrowing * z / deepest);
    if(r < length(p)){
      // The tunnel's side, dimmer the deeper: a ring a plane.
      own = vec3(0.10, 0.06, 0.10) * fade * fade;
      break;
    }
    bool hit = false;
    for(int i = 0; i < 2; i++){
      float n = float(k) * 7.31 + float(i) * 3.17;
      float a = hash(n) * 6.2831853 + 0.7 * sin(clock + hash(n + 1.0) * 6.2831853);
      float rad = r * (0.2 + 0.6 * hash(n + 2.0)) * (1.0 + 0.15 * sin(clock * 2.0 + hash(n + 3.0) * 6.2831853));
      float on = sin(clock + hash(n + 4.0) * 6.2831853);
      vec2 m = floor(rad * vec2(cos(a), sin(a)) * texels_per_metre);
      vec2 t = abs(floor(p * texels_per_metre) - m);
      if(0.2 < on && t.x + t.y <= 1.0){
        own = mote_color * (0.4 + 0.6 * on) * (0.3 + 0.7 * fade);
        hit = true;
      }
    }
    if(hit) break;
  }
  color = vec4(fog_lit(vec3(0.0), own, dist), 1.0);
}")
