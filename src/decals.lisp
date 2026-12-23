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

;;; Bites: the maw theme's places where the world stops, a wall bitten away in overlapping crescents onto
;;; nothing. Each is a quad on its wall drawn by its shader alone, as a wrung hole is: its shape a disc
;;; and lobes round it (*MAW-BITE-LOBES*, drawn from its own seed), so its edge is scalloped as a bite
;;; mark is; a rim of the wall's own stone (*MAW-BITE-WALL*) cut along that edge, lit as a cut face; and
;;; inside, black, with broken stones on planes behind the wall drifting in toward its middle and
;;; shrinking away, and red motes, the magic, drawn in after them. Outside its shape the wall shows.

(defparameter *maw-bite-size* 2.4 "Metres across a bite's quad.")
(defparameter *maw-bite-rise* 0.35 "How high over its floor a bite's quad starts.")
(defparameter *maw-bite-radius* 0.36
  "Metres of the bite's middle disc, small: its shape is the bites round it, which meet in horns of stone
pointing in.")
(defparameter *maw-bite-lobes* '(6 0.62 0.34 0.5)
  "The lobes round its middle disc: the most of them (each bite has 4 up to this), their middles' distance
from its middle, and their smallest and largest radii, metres. Overlapping a little, they meet in deep
horns of stone.")
(defparameter *maw-bite-rim* 1.0 "Texels of pale lip along a bite's edge, where the wall's face is broken.")
(defparameter *maw-bite-depth* 0.5 "Metres of the wall's thickness the bite's cut sides show, before the void.")
(defparameter *maw-bite-wall* 'maw-wall "The texture of the walls the bites are in.")
(defparameter *maw-bite-layers* '(12 0.2 0.3)
  "The planes the void's stones and motes lie on: how many, the first's depth behind the wall, the step.")
(defparameter *maw-bite-trips* 2
  "How many trips the stones and motes make while the light clock goes round once (2 pi seconds): a whole
number, or every one of them jumped as the clock wrapped.")
(defparameter *maw-bite-spacing* 8.0 "Metres a bite keeps from another.")
(defparameter *maw-mote-color* (vec 1.0 0.12 0.06) "The motes' red.")

(defvar *maw-bites* (make-array 0 :adjustable T :fill-pointer T)
  "The level's bites, each (X Y Z NX NZ SEED SCALE): its quad's bottom middle, on its wall, the wall's
outward normal, its shape's seed and how many times *MAW-BITE-SIZE* it is. CLEAR-LEVEL empties it.")

(defparameter *maw-bite-least* 0.7
  "The smallest a bite is shrunk to to fit under a cornice or ceiling; one that would be smaller isn't made.")

(defun wall-headroom (x y z nx nz)
  "How high, from Y, the wall at X Z (its face, NX NZ its normal into the room) is clear in front: the foot
of a cornice, a beam or the ceiling over it, whatever stands out from it first (6 m at most)."
  (let ((fx (+ x (* nx 0.08))) (fz (+ z (* nz 0.08))))
    (loop for h from 0.0 to 6.0 by 0.05
          when (or (solid-at fx (+ y h) fz) (debris-solid-at fx (+ y h) fz))
            return h
          finally (return 6.0))))

(defun add-maw-bite (point)
  "A bite on the wall nearest POINT, its quad *MAW-BITE-RISE* over POINT's height, if it lies wholly on
that wall there (DECAL-FITS-P), moving along it as a decal does, and no other is within
*MAW-BITE-SPACING*."
  (let* ((size *maw-bite-size*)
         (y (+ (vy point) *maw-bite-rise*)))
    (multiple-value-bind (distance nx nz) (wall-near (vx point) (+ y (* 0.5 size)) (vz point) *decal-wall-reach*)
      (when (and distance
                 (notany (lambda (bite) (destructuring-bind (x by z &rest rest) bite
                                          (declare (ignore rest))
                                          (< (+ (expt (- x (vx point)) 2) (expt (- by y) 2) (expt (- z (vz point)) 2))
                                             (expt *maw-bite-spacing* 2))))
                         *maw-bites*))
        (let* ((off (- *decal-stand-off* distance))
               (x (+ (vx point) (* nx off))) (z (+ (vz point) (* nz off)))
               (fx (- x (* nx *decal-stand-off*))) (fz (- z (* nz *decal-stand-off*)))
               (slide (loop for k from 0 to (round *decal-slide* 0.1)
                            thereis (loop for d in (if (= k 0) '(0.0) (list (* 0.1 k) (* -0.1 k)))
                                          when (decal-fits-p (+ fx (* nz d)) y (- fz (* nx d)) nx nz size size)
                                            return d))))
          (when slide
            ;; Under the cornice: its top, its middle a half size up and the shape's reach more, not
            ;; past the cornice's foot, which stands out in front of it and hid its top.
            (let* ((bx (+ x (* nz slide))) (bz (- z (* nx slide)))
                   (room (- (wall-headroom bx y bz nx nz) 0.05))
                   (scale (min 1.0 (/ room (+ (* 0.5 size) (min (maw-bite-reach) (* 0.5 size)))))))
              (when (<= *maw-bite-least* scale)
                (vector-push-extend (list bx y bz nx nz (float (point-roll point 61) 0f0) scale)
                                    *maw-bites*)))))))))

(defparameter *eaten-doorway-bites* '(1 1)
  "How few and how many bites eat a sealed doorway (EAT-DOORWAY), rolled for each.")
(defparameter *eaten-doorway-scales* '(0.95 1.15)
  "Their sizes, against a wall's bite: the smallest and the largest.")
(defparameter *eaten-doorway-sill* 0.75
  "Metres of wall each keeps under it, so no eaten doorway reads as a way through to jump into.")
(defparameter *eaten-doorway-chance* 60 "Percent of a maw block's sealed doorways that are eaten.")
(defparameter *eaten-doorway-kinds* '("door" "narrow") "The doorways that may be eaten.")

(defun maw-bite-reach ()
  "The farthest a bite of scale 1 reaches from its middle (metres): its farthest lobe's far side, and
a little for a lobe grown to meet its neighbour (MAKE-LOBES in its shader)."
  (destructuring-bind (lobes out least most) *maw-bite-lobes*
    (declare (ignore lobes least))
    (+ (* 1.15 out) most 0.02)))

(defun eat-doorway (connector)
  "Bite CONNECTOR's sealed doorway, on its room side: two or three bites of the void of uneven sizes
(*EATEN-DOORWAY-BITES*, *EATEN-DOORWAY-SCALES*) scattered over it and the wall round it, stone left between
them and under them (*EATEN-DOORWAY-SILL*): eaten, but plainly no way through. *EATEN-DOORWAY-CHANCE* of the
maw theme's sealed doorways; none within *MAW-BITE-SPACING* of a bite already there. True if it was bitten."
  (let* ((before (length *maw-bites*))
         (at (connector-location connector))
         (out (ecase (connector-direction connector)
                (:north (vec 0 0 -1)) (:south (vec 0 0 1)) (:west (vec -1 0 0)) (:east (vec 1 0 0))))
         (across (vec (- (vz out)) 0 (vx out)))
         (width (connector-size (connector-kind connector)))
         ;; Its room side: the wall's thickness in from the doorway's outer face, a hair off it.
         (face (v- at (v* out (+ hexmaw.blueprint::*border* *decal-stand-off*)))))
    (when (and (member (connector-kind connector) *eaten-doorway-kinds* :test #'string-equal)
               (< (point-roll at 67) *eaten-doorway-chance*)
               (notany (lambda (bite) (destructuring-bind (x by z &rest rest) bite
                                        (declare (ignore rest))
                                        (< (+ (expt (- x (vx face)) 2) (expt (- by (vy face)) 2) (expt (- z (vz face)) 2))
                                           (expt *maw-bite-spacing* 2))))
                       *maw-bites*))
      (destructuring-bind (fewest most) *eaten-doorway-bites*
        (destructuring-bind (smallest largest) *eaten-doorway-scales*
          (let ((count (+ fewest (mod (point-roll at 73) (1+ (- most fewest)))))
                (placed ())
                ;; The wall clear over its sill, at the doorway's middle.
                (room (- (wall-headroom (vx face) (+ (vy at) *eaten-doorway-sill*) (vz face) (- (vx out)) (- (vz out)))
                         0.05)))
            ;; Each a size and a place of its own, rolled until it keeps clear of the others: where two
            ;; overlapped, each drew its cut stone over the other's void.
            (loop for i below count
                  do (loop for try below 16
                           for roll = (lambda (salt) (/ (point-roll at (+ 80 (* 31 i) (* 7 try) salt)) 100.0))
                           ;; Within the doorway's width: a hole set off to one side, or too big for a
                           ;; narrow doorway, ran past its jamb, where a corridor's side wall hid it.
                           ;; Under the cornice (or the ceiling) too, which stood out over its top.
                           for scale = (min (+ smallest (* (- largest smallest) (funcall roll 1)))
                                            (/ width 2 (maw-bite-reach))
                                            (/ room 2 (maw-bite-reach)))
                           for reach = (* (maw-bite-reach) scale)
                           for along = (* 2 (- (funcall roll 2) 0.5) (max 0.0 (- (/ width 2) reach)))
                           for middle = (+ *eaten-doorway-sill* reach (* (funcall roll 3)
                                                                         (max 0.0 (- room (* 2 reach)))))
                           when (and (<= (* *maw-bite-least* smallest) scale)
                                     (every (lambda (other) (destructuring-bind (a m r) other
                                                         (< (+ r reach 0.08) (sqrt (+ (expt (- a along) 2) (expt (- m middle) 2))))))
                                       placed))
                             do (push (list along middle reach) placed)
                                (let ((p (v+ face (v* across along)))
                                      (size (* scale *maw-bite-size*)))
                                  (vector-push-extend (list (vx p) (- (+ (vy at) middle) (* 0.5 size)) (vz p)
                                                            (- (vx out)) (- (vz out)) (float (point-roll at (+ 71 i)) 0f0) scale)
                                                      *maw-bites*))
                                (return)))))))
    (< before (length *maw-bites*))))

(define-shader-entity maw-bite-pool (lit-entity renderable listener)
  ((count :initform 0 :reader pool-count :documentation "Vertices.")
   (vao :reader pool-vao)))

(defmethod initialize-instance :after ((pool maw-bite-pool) &key)
  (let* ((size *maw-bite-size*)
         (n (max 1 (length *maw-bites*)))
         (data (make-array (* n 6 9) :element-type 'single-float :initial-element 0f0))
         (k 0))
    (loop for (x y z nx nz seed scale) across *maw-bites*
          for rx = nz for rz = (- nx)
          for side = (* size scale)
          do (loop for (u v) in '((0 0) (1 0) (1 1) (0 0) (1 1) (0 1))
                   for o = (* k 9)
                   for across = (* (- u 0.5) side)
                   do (setf (aref data o) (float (+ x (* rx across)) 0f0)
                            (aref data (+ o 1)) (float (+ y (* v side)) 0f0)
                            (aref data (+ o 2)) (float (+ z (* rz across)) 0f0)
                            (aref data (+ o 3)) (float (* u side) 0f0)
                            (aref data (+ o 4)) (float (* v side) 0f0)
                            (aref data (+ o 5)) (float nx 0f0)
                            (aref data (+ o 6)) (float nz 0f0)
                            (aref data (+ o 7)) (float seed 0f0)
                            (aref data (+ o 8)) (float scale 0f0))
                      (incf k)))
    (let ((vbo (make-instance 'vertex-buffer :buffer-data data :data-usage :static-draw)))
      (setf (slot-value pool 'count) k
            (slot-value pool 'vao) (make-instance 'vertex-array
                                                  :vertex-form :triangles
                                                  :bindings `((,vbo :size 3 :offset 0 :stride 36 :index 0)
                                                              (,vbo :size 2 :offset 12 :stride 36 :index 1)
                                                              (,vbo :size 2 :offset 20 :stride 36 :index 2)
                                                              (,vbo :size 2 :offset 28 :stride 36 :index 3)))))))

(defmethod stage :after ((pool maw-bite-pool) (area staging-area))
  (stage (pool-vao pool) area)
  (stage (// 'hexmaw *maw-bite-wall*) area))

(defmethod bind-textures :after ((pool maw-bite-pool))
  (bind (// 'hexmaw *maw-bite-wall*) :texture0))

(defun add-maw-bite-pool (scene)
  "Enter the level's bites, *MAW-BITES*, into SCENE as one pool (SETUP-SCENE), if it has any."
  (when (< 0 (length *maw-bites*))
    (enter (make-instance 'maw-bite-pool) scene)))

(defmethod render ((pool maw-bite-pool) (program shader-program))
  (when (< 0 (pool-count pool))
    (setf (uniform program "view_matrix") (view-matrix))
    (setf (uniform program "projection_matrix") (projection-matrix))
    (set-fog-uniforms program)
    (setf (uniform program "light_snap") (float *wall-light-snap* 0f0))
    (setf (uniform program "light_bands") (float *wall-light-bands* 0f0))
    (destructuring-bind (layers first step) *maw-bite-layers*
      (destructuring-bind (lobes lobe-out lobe-min lobe-max) *maw-bite-lobes*
        (setf (uniform program "wall") 0
              (uniform program "bite_size") (float *maw-bite-size* 0f0)
              (uniform program "bite_radius") (float *maw-bite-radius* 0f0)
              (uniform program "lobes") lobes
              (uniform program "lobe_out") (float lobe-out 0f0)
              (uniform program "lobe_min") (float lobe-min 0f0)
              (uniform program "lobe_max") (float lobe-max 0f0)
              (uniform program "rim") (float *maw-bite-rim* 0f0)
              (uniform program "cut_depth") (float *maw-bite-depth* 0f0)
              (uniform program "layers") layers
              (uniform program "first_layer") (float first 0f0)
              (uniform program "layer_step") (float step 0f0)
              (uniform program "drift") (float (/ *maw-bite-trips* (* 2 pi)) 0f0)
              (uniform program "mote_color") *maw-mote-color*
              (uniform program "clock") (float *light-clock* 0f0)
              (uniform program "texels_per_metre") (float *texels-per-metre* 0f0))))
    (render-array (pool-vao pool) :vertex-count (pool-count pool))))

(define-class-shader (maw-bite-pool :vertex-shader)
  "layout (location = 0) in vec3 position;
layout (location = 1) in vec2 in_local;
layout (location = 2) in vec2 in_normal;
layout (location = 3) in vec2 in_seed;
uniform mat4 view_matrix;
uniform mat4 projection_matrix;
out vec2 v_local;
flat out vec3 v_normal;
flat out float v_seed;
flat out float v_scale;
out vec3 v_world_position;
out vec3 v_view_position;

void main(){
  vec4 view_position = view_matrix * vec4(position, 1.0);
  gl_Position = projection_matrix * view_position;
  v_local = in_local;
  v_normal = vec3(in_normal.x, 0.0, in_normal.y);
  v_seed = in_seed.x;
  v_scale = in_seed.y;
  v_world_position = position;
  v_view_position = view_position.xyz;
}")

(define-class-shader (maw-bite-pool :fragment-shader)
  "in vec2 v_local;
flat in vec3 v_normal;
flat in float v_seed;
flat in float v_scale;
in vec3 v_world_position;
in vec3 v_view_position;
uniform sampler2D wall;
uniform float bite_size;
uniform float bite_radius;
uniform int lobes;
uniform float lobe_out;
uniform float lobe_min;
uniform float lobe_max;
uniform float rim;
uniform float cut_depth;
uniform int layers;
uniform float first_layer;
uniform float layer_step;
uniform float drift;
uniform vec3 mote_color;
uniform float clock;
uniform float texels_per_metre;
out vec4 color;

float hash(float n){ return fract(sin(n) * 43758.5453); }

// The bite's lobes, worked out once a fragment (MAKE-LOBES): each one's centre and radius, in the
// shape's own metres.
vec3 lobe_shape[8];
int lobe_n;

// Lobes round the middle, from the bite's seed. Two neighbours whose sides, seen from the middle, all but
// meet (a gap of under 0.12 rad) grow to overlap: the sliver of wall between them, thinner than a texel,
// showed as a dotted crack across the hole.
void make_lobes(){
  lobe_n = min(lobes, 4 + int(hash(v_seed * 1.7) * 3.0));
  float angle[8];
  float far[8];
  for(int i = 0; i < 8; i++){
    if(i >= lobe_n) break;
    float n = v_seed * 13.7 + float(i) * 5.31;
    angle[i] = (float(i) + 0.5 * hash(n)) * 6.2831853 / float(lobe_n);
    far[i] = lobe_out * (0.85 + 0.3 * hash(n + 2.0));
    lobe_shape[i] = vec3(far[i] * cos(angle[i]), far[i] * sin(angle[i]), mix(lobe_min, lobe_max, hash(n + 1.0)));
  }
  for(int i = 0; i < 8; i++){
    if(i >= lobe_n) break;
    int j = i + 1;
    if(j >= lobe_n) j = 0;
    float si = asin(min(lobe_shape[i].z / far[i], 1.0));
    float sj = asin(min(lobe_shape[j].z / far[j], 1.0));
    float gap = mod(angle[j] - angle[i], 6.2831853) - si - sj;
    if(0.0 < gap && gap < 0.12){
      lobe_shape[i].z = far[i] * sin(min(si + 0.5 * gap + 0.02, 1.5));
      lobe_shape[j].z = far[j] * sin(min(sj + 0.5 * gap + 0.02, 1.5));
    }
  }
}

// How far from the middle, along the way W, the shape reaches (its own metres): the middle disc, or the
// far side of a lobe the way crosses. Everything nearer is cut, so the shape is star-shaped from its middle:
// two lobes overlapping past the disc no longer leave an island of wall between them and it.
float reach(vec2 w){
  float far = bite_radius;
  for(int i = 0; i < 8; i++){
    if(i >= lobe_n) break;
    vec3 l = lobe_shape[i];
    float p = dot(l.xy, w);
    float h = l.z * l.z - (dot(l.xy, l.xy) - p * p);
    if(0.0 < h) far = max(far, p + sqrt(h));
  }
  return far;
}

// How far inside the bite's shape a point Q (metres from its middle) lies: the most of the middle disc
// and the lobes round it, each a circle, and of how far short of the shape's reach that way it is
// (REACH); below 0 outside. A texel more, so the tip of a sharp spike of wall doesn't stand alone.
float inside(vec2 q_metres){
  // Its shape drawn at its scale (a bite over a doorway is bigger), the answer in metres.
  vec2 q = q_metres / v_scale;
  float len = length(q);
  float d = bite_radius - len;
  for(int i = 0; i < 8; i++){
    if(i >= lobe_n) break;
    vec3 l = lobe_shape[i];
    d = max(d, l.z - length(q - l.xy));
  }
  d = max(d, reach(q / max(len, 0.00001)) - len);
  return d * v_scale + 1.0 / texels_per_metre;
}

// Where, along the way at angle A from the middle, the bite's edge is (metres).
float edge(float a){
  return reach(vec2(cos(a), sin(a))) * v_scale;
}

void main(){
  make_lobes();
  float dist = length(v_view_position);
  vec2 tangent = vec2(v_normal.z, -v_normal.x);
  if(tangent.x + tangent.y < -0.5 || (abs(tangent.x + tangent.y) <= 0.5 && tangent.x < 0.0)) tangent = -tangent;
  float sign_along = dot(vec2(v_normal.z, -v_normal.x), tangent);
  vec2 st_frag = vec2(dot(v_world_position.xz, tangent), v_world_position.y);
  vec2 q = v_local - vec2(0.5 * bite_size * v_scale);
  vec2 middle = st_frag - vec2(sign_along * q.x, q.y);
  // Decided a texel of the wall's grid at a time, so the edge steps in whole texels.
  vec2 st_texel = (floor(st_frag * texels_per_metre) + 0.5) / texels_per_metre;
  vec2 qs = vec2(sign_along * (st_texel.x - middle.x), st_texel.y - middle.y);
  float d = inside(qs);
  float texel = 1.0 / texels_per_metre;
  vec2 size = vec2(textureSize(wall, 0));
  vec3 right = vec3(v_normal.z, 0.0, -v_normal.x);
  vec3 dir = normalize(v_world_position - camera_position);
  float s = max(dot(dir, -v_normal), 0.05);
  vec2 slope = vec2(dot(dir, right), dir.y) / s;
  vec3 light = band_light(light_at(snap_position(v_world_position), v_normal, 1.0, v_world_position + v_normal * 0.05));
  vec3 lamp = lamp_part(light);
  float facing = v_normal.x * v_normal.x * 0.75 + v_normal.z * v_normal.z * 0.6;
  // Where the view's ray first meets the bite's cut side, stepped a texel at a time back through the
  // wall's thickness (1000000000.0: it doesn't, or the texel is on the wall).
  float cut_at = 1000000000.0;
  vec2 cut_point = vec2(0.0);
  if(0.0 <= d){
    for(int k = 1; k <= 48; k++){
      float z = float(k) * texel;
      if(z > cut_depth) break;
      vec2 pt = (floor((q + slope * z) * texels_per_metre) + 0.5) * texel;
      if(inside(pt) < 0.0){ cut_at = z; cut_point = pt; break; }
    }
  }
  // The wall: outside the bite, nothing is drawn, and its broken lip covers what is behind it.
  if(d < 0.0) discard;
  if(d < rim * texel){
    // The broken lip of the wall's face, a little lighter.
    vec3 c = texelFetch(wall, ivec2(mod(floor(st_frag * texels_per_metre), size)), 0).rgb * 1.15 * facing;
    color = vec4(fog_lit(c * (light - lamp), c * lamp, dist), 1.0);
    color.rgb = nova_sweep(color.rgb, v_world_position, false);
    return;
  }
  // Stones torn from the wall's far face, the one toward the void, round the bite: each comes away from
  // behind the edge, hidden by the wall at first, and drifts in and away into the void, shrinking, on the
  // motes' clock: seen only through the hole. The nearest one the ray meets.
  float best = 1000000000.0;
  vec3 stone = vec3(0.0);
  // Only a texel that sees past the wall's thickness into the void can show one.
  int stones = 7;
  if(d < 0.0 || cut_at < 1000000000.0) stones = 0;
  for(int i = 0; i < stones; i++){
    float n = v_seed * 3.1 + float(i) * 11.7;
    float t = fract(clock * drift + hash(n + 1.0));
    float a = hash(n + 2.0) * 6.2831853;
    vec2 way = vec2(cos(a), sin(a));
    vec2 home = way * (edge(a) + texel * (3.0 + 10.0 * hash(n + 3.0)));
    float half_side = floor(4.0 + 6.0 * hash(n + 4.0));
    // Off the far face, then in toward the middle and away, slowly at first.
    vec2 c = home * (1.0 - 0.9 * t);
    float z = cut_depth + 0.05 + 3.0 * t * t;
    // Shrinking to nothing by the end of its trip, so it is gone before it starts again.
    half_side = floor(half_side * (1.0 - t) + 0.5);
    if(z >= best || half_side < 1.0) continue;
    vec2 o = floor((q + slope * z - c) * texels_per_metre + 0.5);
    float ring = max(abs(o.x), abs(o.y));
    if(ring <= half_side){
      best = z;
      vec2 at = floor((middle + vec2(sign_along * home.x, home.y)) * texels_per_metre) + vec2(sign_along * o.x, o.y);
      vec3 col = texelFetch(wall, ivec2(mod(at, size)), 0).rgb;
      // A cube: its top and left faces lit, its bottom and right dark, and dimmer the deeper it is.
      float shade = (o.y >= half_side || o.x <= -half_side) ? 1.15 : (o.y <= -half_side || o.x >= half_side) ? 0.55 : 0.9;
      // The wall's far side, in the dark: dimmer than its face, and dimmer the further it has gone.
      stone = col * shade * facing * 0.6 * (1.0 - 0.75 * clamp((z - cut_depth) / 3.0, 0.0, 1.0));
    }
  }
  if(best < 1000000000.0){
    color = vec4(fog_lit(stone * (light - lamp), stone * lamp, dist), 1.0);
    color.rgb = nova_sweep(color.rgb, v_world_position, false);
    return;
  }
  if(cut_at < 1000000000.0){
    // The cut side: the wall's stone, lit as it faces (the shape's slope there), turned up and left
    // lighter, in steps, darker the deeper.
    vec2 pt = cut_point;
    vec2 g = vec2(inside(pt + vec2(texel, 0.0)) - inside(pt - vec2(texel, 0.0)),
                  inside(pt + vec2(0.0, texel)) - inside(pt - vec2(0.0, texel)));
    vec2 out_dir = -normalize(g + vec2(0.00001));
    float around = atan(pt.y, pt.x) * bite_radius;
    vec3 c = texelFetch(wall, ivec2(mod(vec2(floor(around * texels_per_metre), floor(cut_at * texels_per_metre) * 3.0), size)), 0).rgb;
    float lit = dot(-out_dir, normalize(vec2(-0.6, 0.8)));
    c *= (0.35 + 0.45 * floor((lit * 0.5 + 0.5) * 3.0) / 3.0) * (1.0 - 0.7 * cut_at / cut_depth);
    color = vec4(fog_lit(c * (light - lamp), c * lamp, dist), 1.0);
    return;
  }
  // The void beyond: motes, the magic, drawn in from the rim on the stones' clock, a short streak
  // each, on planes behind the wall; else nothing.
  vec3 own = vec3(0.0);
  for(int k = 0; k < 16; k++){
    if(k >= layers) break;
    float z = cut_depth + first_layer + layer_step * float(k);
    vec2 pt = floor((q + slope * z) * texels_per_metre);
    bool hit = false;
    for(int i = 0; i < 3; i++){
      float n = v_seed * 7.7 + float(k) * 5.13 + float(i) * 2.91;
      float t = fract(clock * drift + hash(n + 1.0));
      float a = hash(n + 2.0) * 6.2831853;
      vec2 way = vec2(cos(a), sin(a));
      vec2 m = floor((bite_radius + lobe_out) * v_scale * (1.0 - t) * way * texels_per_metre);
      vec2 o = pt - m;
      float along = dot(o, way);
      float across = abs(o.x * way.y - o.y * way.x);
      if(across < 0.75 && 0.0 <= along && along <= 2.0){
        // Fading in off the rim and out at the middle, so its trip starts and ends in the dark.
        own = mote_color * (1.0 - along / 3.0) * (1.0 - 0.6 * float(k) / float(layers)) * min(t * 8.0, 1.0) * (1.0 - t);
        hit = true;
      }
    }
    if(hit) break;
  }
  color = vec4(fog_lit(vec3(0.0), own, dist), 1.0);
}")
