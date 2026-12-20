(in-package #:hexmaw)

;;; Invisible platforms, for the starbridge's jumping puzzle (data/blueprints/starbridge.txt). A
;;; blueprint's `phantom Y0 Y1` is a box that is solid but never drawn, its edges outlined by stars
;;; (pink and blue, the forge maw's motes' diamond in other colours); `phantom Y0 Y1 false` is the
;;; stars alone with nothing under them, a trap for the eye. Standing on a real one shows it as half
;;; see-through stone (the stair's slabs, lit as walls are), which fades again once the player leaves
;;; it; nothing shows as they come near. The level's platforms are *PHANTOMS*; one PHANTOM-POOL draws them all, the stars
;;; from a static buffer written once, the glow from a small stream buffer while any glows.
;;;
;;; The nav grid knows the platforms as floors, but no walk joins them: a jump does. BUILD-JUMP-LINKS
;;; (from BUILD-LEVEL, after the nav grid) links every cell on a platform's top with every cell a
;;; player could jump to from it or onto it from (*JUMP-ACROSS*, *JUMP-RISE*), and NAV-REACHED
;;; follows the links for the player's body only, so the level's checks see the puzzle's reward and
;;; doorways as reachable. Monsters never use them. Nothing is saved: the level builds them again.

(defclass phantom ()
  ((low :initarg :low :reader phantom-low)
   (high :initarg :high :reader phantom-high)
   (false :initarg :false :initform NIL :reader phantom-false-p
          :documentation "True for stars with nothing under them.")
   (glow :initform 0.0 :accessor phantom-glow :documentation "0 to 1: how far it glows now.")))

(defvar *phantoms* (make-array 0 :adjustable T :fill-pointer T)
  "The level's invisible platforms and false ones (PHANTOM). CLEAR-LEVEL empties it.")

(defparameter *phantom-star-spacing* 0.3 "Metres between the stars along a platform's top edges.")
(defparameter *phantom-under-spacing* 0.6 "Metres between the stars along its bottom edges.")
(defparameter *phantom-glow-in* 0.25 "Seconds a platform takes to show fully once stood on.")
(defparameter *phantom-glow-out* 1.2 "Seconds it takes to fade once left.")
(defparameter *phantom-opacity* 0.5 "How opaque a platform stood on is shown, 0 to 1.")
(defparameter *phantom-pink* (list (vec 0.937 0.788 0.988) (vec 0.976 0.518 0.592) (vec 0.808 0.196 0.424))
  "A pink star's core, arms and edge (the glass's pinks, *SPARK-RAMPS*).")
(defparameter *phantom-blue* (list (vec 0.871 0.922 0.992) (vec 0.580 0.741 0.996) (vec 0.271 0.694 0.961))
  "A blue star's core, arms and edge.")
(defparameter *jump-across* 3.0
  "Metres between cell centres a jump link spans at most: a running jump carries about 4.5 m.")
(defparameter *jump-rise* 0.8 "Metres up a jump link climbs at most: a jump reaches 1.06 m.")

(defun add-phantom (low high &optional false)
  "An invisible platform from LOW to HIGH (PLACE-BLOCK), its solid hidden (nothing lies on it or
climbs it), or with FALSE its stars alone."
  (unless false
    (vector-push-extend (make-solid (vx low) (vy low) (vz low) (vx high) (vy high) (vz high) 0 0 0 T)
                        *solids*))
  (vector-push-extend (make-instance 'phantom :low (vcopy low) :high (vcopy high) :false false) *phantoms*))

(defun standing-on-phantom-p (phantom)
  "True if the player stands on PHANTOM's top."
  (let ((feet (feet *player*))
        (r *player-radius*)
        (lo (phantom-low phantom)) (hi (phantom-high phantom)))
    (and (grounded *player*)
         (< (- (vx lo) r) (vx feet) (+ (vx hi) r))
         (< (- (vz lo) r) (vz feet) (+ (vz hi) r))
         (< (abs (- (vy feet) (vy hi))) 0.08))))

;;; The starbridge, the room built round them, is a set piece (GENERATE-LEVEL): a level whose entry
;;; has :STARBRIDGE-CHANCE rolls for one from its seed, on a random state of its own, so the roll
;;; moves nothing else and a save's seed rolls it again.

(defparameter *starbridge-blocks* '("starbridge") "The rooms built round the invisible platforms.")
(defparameter *starbridge-everywhere* NIL "Debug: every level that may have a starbridge tries for one.")
(defparameter *starbridge-min-depth* 3 "The first level of a run (*RUN-DEPTH*) a starbridge may be on.")

(defun starbridge-pieces (entry seed)
  "The starbridge as a set piece for the level of ENTRY built from SEED, if its roll comes up, from
level *STARBRIDGE-MIN-DEPTH* of a run on: from 35% of the level's rooms on and 5 blocks in."
  (let ((chance (getf entry :starbridge-chance)))
    ;; Never the settlement's level: it borrows the next level's keys, and its small wing ran out of
    ;; pickup spots round a starbridge.
    (when (and chance (not (getf entry :core)) (<= *starbridge-min-depth* *run-depth*) (or *starbridge-everywhere*
                          (< (random 1.0 (sb-ext:seed-random-state (logxor seed #x5BB1D))) chance)))
      (list (list "a starbridge" *starbridge-blocks* 0.35 5)))))

;;; Who lives on the island: its caster never leaves it, and can't walk anywhere. STRANDED-CREATURES
;;; (kit.lisp) doesn't count it, as it doesn't an imp behind glass.

(defparameter *island-reach* 3.0 "Metres across from a treasure spot within which a creature lives on its island.")

(defun on-island-p (creature)
  "True if CREATURE lives on a starbridge's island: within *ISLAND-REACH* across of a treasure spot
(a blueprint's `pickup treasure`), at its height."
  (let ((home (home creature)))
    (loop for spot across *pickup-spots*
          for p = (getf spot :position)
          thereis (and (eq :treasure (getf spot :tier))
                       (< (abs (- (vy home) (vy p))) 0.6)
                       (< (sqrt (+ (expt (- (vx home) (vx p)) 2) (expt (- (vz home) (vz p)) 2))) *island-reach*)))))

;;; Jump links.

(defun build-jump-links ()
  "Link every cell on a real platform's top with every cell the player could jump to from it or
onto it from: within *JUMP-ACROSS* across, no more than *JUMP-RISE* up, a clear line between, not
water. *NAV-JUMP-LINKS* (nav.lisp) maps a cell's NAV-INDEX to those it is linked to."
  (setf *nav-jump-links* NIL)
  (when (and *nav-grid* (find-if-not #'phantom-false-p *phantoms*))
    (let* ((grid *nav-grid*) (links (make-hash-table))
           (r *player-radius*) (h *player-height*)
           (cell (nav-cell-size grid))
           (reach (ceiling *jump-across* cell))
           (water (nav-water grid)))
      (labels ((centre (i j) (values (+ (nav-x0 grid) (* (+ i 0.5) cell)) (+ (nav-z0 grid) (* (+ j 0.5) cell))))
               (link (a b) (pushnew b (gethash a links)))
               (top-cells (phantom)
                 (let ((lo (phantom-low phantom)) (hi (phantom-high phantom)) (cells ()))
                   (multiple-value-bind (i0 j0) (nav-cell (+ (vx lo) 0.01) (+ (vz lo) 0.01) grid)
                     (multiple-value-bind (i1 j1) (nav-cell (- (vx hi) 0.01) (- (vz hi) 0.01) grid)
                       (when (and i0 i1)
                         (loop for i from i0 to i1
                               do (loop for j from j0 to j1
                                        do (loop for k from 0 below (nav-layers grid)
                                                 for f = (nav-floor i j k grid)
                                                 while f
                                                 when (and (< (abs (- f (vy hi))) 0.05) (nav-fits-p i j k r h grid))
                                                   do (push (list i j k) cells)))))))
                   cells)))
        (loop for phantom across *phantoms*
              unless (phantom-false-p phantom)
                do (loop for (i j k) in (top-cells phantom)
                         for a = (nav-index i j k grid)
                         for fa = (nav-floor i j k grid)
                         do (multiple-value-bind (xa za) (centre i j)
                              (loop for ni from (- i reach) to (+ i reach)
                                    do (loop for nj from (- j reach) to (+ j reach)
                                             when (and (< -1 ni (nav-width grid)) (< -1 nj (nav-depth grid)))
                                               do (multiple-value-bind (xb zb) (centre ni nj)
                                                    (when (<= (+ (expt (- xb xa) 2) (expt (- zb za) 2)) (expt *jump-across* 2))
                                                      (loop for nk from 0 below (nav-layers grid)
                                                            for fb = (nav-floor ni nj nk grid)
                                                            while fb
                                                            when (and (not (and (= ni i) (= nj j) (= nk k)))
                                                                      (= 0 (aref water ni nj nk))
                                                                      (nav-fits-p ni nj nk r h grid)
                                                                      (<= (- fb fa) *jump-rise*)
                                                                      (clear-path-p (vec xa fa za) (vec xb fb zb)
                                                                                    (+ 1.0 (max 0.0 (- fb fa)))))
                                                              do (let ((b (nav-index ni nj nk grid)))
                                                                   (link a b)
                                                                   ;; Back the other way, if that isn't too high a jump.
                                                                   (when (<= (- fa fb) *jump-rise*)
                                                                     (link b a))))))))))))
      (setf *nav-jump-links* links
            *nav-jump-body* (list r h)))))

;;; Drawing.

(defparameter *phantom-vertex-floats* 11
  "Position (3), then for a star its corner (2), seed and colour (pink 0, blue 1), for the glow its
place on its face in metres (2) and the face's size (2); then for the glow how far it shows, a seed
and its face (0 the top, 1 the underside, 2 north, 3 south, 4 west, 5 east).")

(define-shader-entity phantom-pool (lit-entity renderable listener)
  ((stars :reader pool-stars :documentation "The stars' vertex array.")
   (star-count :initform 0 :reader pool-star-count :documentation "Their vertices.")
   (glow-data :reader pool-glow-data :documentation "The glow's vertex data, rewritten while any glows.")
   (glow-vbo :reader pool-glow-vbo)
   (glow-vao :reader pool-glow-vao)
   (clock :initform 0.0 :accessor pool-clock :documentation "Seconds run, wrapped, for the twinkle.")))

(defun phantom-star-points (phantom random)
  "The stars along PHANTOM's edges, each (X Y Z SEED COLOUR): every *PHANTOM-STAR-SPACING* along the
top's four edges, every *PHANTOM-UNDER-SPACING* along the bottom's, a little jittered."
  (let ((lo (phantom-low phantom)) (hi (phantom-high phantom)) (points ()))
    (flet ((edge (x0 z0 x1 z1 y spacing)
             (let* ((length (sqrt (+ (expt (- x1 x0) 2) (expt (- z1 z0) 2))))
                    (n (max 1 (round length spacing))))
               (loop for s from 0 below n
                     for k = (/ (+ s (random 0.6 random) 0.2) n)
                     do (push (list (+ x0 (* k (- x1 x0))) (+ y (random 0.04 random) -0.02) (+ z0 (* k (- z1 z0)))
                                    (random 6.2831855 random) (random 2 random))
                              points)))))
      (loop for (y spacing) in (list (list (vy hi) *phantom-star-spacing*) (list (vy lo) *phantom-under-spacing*))
            do (edge (vx lo) (vz lo) (vx hi) (vz lo) y spacing)
               (edge (vx hi) (vz lo) (vx hi) (vz hi) y spacing)
               (edge (vx hi) (vz hi) (vx lo) (vz hi) y spacing)
               (edge (vx lo) (vz hi) (vx lo) (vz lo) y spacing)))
    points))

(defmethod initialize-instance :after ((pool phantom-pool) &key)
  (let* ((random (sb-ext:seed-random-state 5713))
         (points (loop for phantom across *phantoms* append (phantom-star-points phantom random)))
         (floats *phantom-vertex-floats*)
         (stride (* 4 floats))
         (data (make-array (* (max 1 (length points)) 6 floats) :element-type 'single-float :initial-element 0f0))
         (k 0))
    (loop for (x y z seed colour) in points
          do (loop for (u v) in '((0 0) (1 0) (1 1) (0 0) (1 1) (0 1))
                   for o = (* k floats)
                   do (setf (aref data o) (float x 0f0) (aref data (+ o 1)) (float y 0f0) (aref data (+ o 2)) (float z 0f0)
                            (aref data (+ o 3)) (float u 0f0) (aref data (+ o 4)) (float v 0f0)
                            (aref data (+ o 5)) (float seed 0f0) (aref data (+ o 6)) (float colour 0f0))
                      (incf k)))
    (flet ((vao (vbo)
             (make-instance 'vertex-array
                            :vertex-form :triangles
                            :bindings `((,vbo :size 3 :offset 0 :stride ,stride :index 0)
                                        (,vbo :size 4 :offset 12 :stride ,stride :index 1)
                                        (,vbo :size 4 :offset 28 :stride ,stride :index 2)))))
      (let* ((stars (make-instance 'vertex-buffer :buffer-data data :data-usage :static-draw))
             (real (max 1 (count-if-not #'phantom-false-p *phantoms*)))
             (glow-data (make-array (* real 36 floats) :element-type 'single-float :initial-element 0f0))
             (glow (make-instance 'vertex-buffer :buffer-data glow-data :data-usage :stream-draw)))
        (setf (slot-value pool 'stars) (vao stars)
              (slot-value pool 'star-count) k
              (slot-value pool 'glow-data) glow-data
              (slot-value pool 'glow-vbo) glow
              (slot-value pool 'glow-vao) (vao glow))))))

(defmethod stage :after ((pool phantom-pool) (area staging-area))
  (stage (pool-stars pool) area)
  (stage (pool-glow-vao pool) area)
  (stage (// 'hexmaw 'stair-tread) area)
  (stage (// 'hexmaw 'stair-side) area))

(defmethod bind-textures :after ((pool phantom-pool))
  (bind (// 'hexmaw 'stair-tread) :texture0)
  (bind (// 'hexmaw 'stair-side) :texture1))

(defmethod late-rank ((pool phantom-pool)) 0.25)

(defun add-phantom-pool (scene)
  "Enter the level's invisible platforms, *PHANTOMS*, into SCENE as one pool (SETUP-SCENE), if it has any."
  (when (< 0 (length *phantoms*))
    (enter (make-instance 'phantom-pool) scene)))

(define-handler (phantom-pool tick) (dt)
  (unless (frozen-p)
    (setf (pool-clock phantom-pool) (mod (+ (pool-clock phantom-pool) dt) 1000.0))
    (loop for phantom across *phantoms*
          unless (phantom-false-p phantom)
            do (setf (phantom-glow phantom)
                     (if (standing-on-phantom-p phantom)
                         (min 1.0 (+ (phantom-glow phantom) (/ dt *phantom-glow-in*)))
                         (max 0.0 (- (phantom-glow phantom) (/ dt *phantom-glow-out*))))))))

(defun write-phantom-glow (pool)
  "Write the faces of every glowing platform into POOL's glow data; returns the vertices written."
  (let ((data (pool-glow-data pool))
        (floats *phantom-vertex-floats*)
        (k 0)
        (index 0))
    (declare (type (simple-array single-float (*)) data) (type fixnum k index))
    (loop for phantom across *phantoms*
          unless (phantom-false-p phantom)
            do (incf index)
               (let ((glow (phantom-glow phantom)))
                 (when (< 0.0 glow)
                   (let* ((lo (phantom-low phantom)) (hi (phantom-high phantom))
                          (x0 (vx lo)) (y0 (vy lo)) (z0 (vz lo)) (x1 (vx hi)) (y1 (vy hi)) (z1 (vz hi)))
                     (flet ((face (side ax ay az bx by bz cx cy cz w h)
                              ;; A face from corner A, along B and C (offsets), W by H metres.
                              (loop for c from 0 below 6
                                    for u = (aref #(0 1 1 0 1 0) c)
                                    for v = (aref #(0 0 1 0 1 1) c)
                                    for o = (* k floats)
                                    do (setf (aref data o) (+ ax (* u bx) (* v cx))
                                             (aref data (+ o 1)) (+ ay (* u by) (* v cy))
                                             (aref data (+ o 2)) (+ az (* u bz) (* v cz))
                                             (aref data (+ o 3)) (* u w) (aref data (+ o 4)) (* v h)
                                             (aref data (+ o 5)) w (aref data (+ o 6)) h
                                             (aref data (+ o 7)) glow (aref data (+ o 8)) (float index 0f0)
                                             (aref data (+ o 9)) side (aref data (+ o 10)) 0f0)
                                       (incf k))))
                       (let ((dx (- x1 x0)) (dy (- y1 y0)) (dz (- z1 z0)))
                         (face 0f0 x0 y1 z0 dx 0f0 0f0 0f0 0f0 dz dx dz)    ; top
                         (face 1f0 x0 y0 z0 dx 0f0 0f0 0f0 0f0 dz dx dz)    ; underside
                         (face 2f0 x0 y0 z0 dx 0f0 0f0 0f0 dy 0f0 dx dy)    ; north
                         (face 3f0 x0 y0 z1 dx 0f0 0f0 0f0 dy 0f0 dx dy)    ; south
                         (face 4f0 x0 y0 z0 0f0 0f0 dz 0f0 dy 0f0 dz dy)    ; west
                         (face 5f0 x1 y0 z0 0f0 0f0 dz 0f0 dy 0f0 dz dy))))))) ; east
    k))

(defmethod render ((pool phantom-pool) (program shader-program))
  (setf (uniform program "view_matrix") (view-matrix))
  (setf (uniform program "projection_matrix") (projection-matrix))
  (setf (uniform program "texels_per_metre") (float *texels-per-metre* 0f0))
  (setf (uniform program "view_rows") (float (render-size (height *context*)) 0f0))
  (setf (uniform program "time") (pool-clock pool))
  (set-fog-uniforms program)
  (setf (uniform program "light_snap") (float *wall-light-snap* 0f0))
  (setf (uniform program "light_bands") (float *wall-light-bands* 0f0))
  (setf (uniform program "tread") 0 (uniform program "side_texture") 1
        (uniform program "opacity") (float *phantom-opacity* 0f0))
  (destructuring-bind (core arm edge) *phantom-pink*
    (setf (uniform program "pink_core") core (uniform program "pink_arm") arm (uniform program "pink_edge") edge))
  (destructuring-bind (core arm edge) *phantom-blue*
    (setf (uniform program "blue_core") core (uniform program "blue_arm") arm (uniform program "blue_edge") edge))
  (when (< 0 (pool-star-count pool))
    (setf (uniform program "mode") 0)
    (render-array (pool-stars pool) :vertex-count (pool-star-count pool)))
  (let ((count (write-phantom-glow pool)))
    (when (< 0 count)
      (stream-vertex-data (pool-glow-vbo pool) (pool-glow-data pool) (* count *phantom-vertex-floats* 4))
      (setf (uniform program "mode") 1)
      ;; Half see-through, seen from above and below; writing no depth, so what is behind shows.
      (gl:disable :cull-face)
      (gl:depth-mask NIL)
      (render-array (pool-glow-vao pool) :vertex-count count)
      (gl:depth-mask T)
      (gl:enable :cull-face))))

(define-class-shader (phantom-pool :vertex-shader)
  "layout (location = 0) in vec3 position;
layout (location = 1) in vec4 in_a;
layout (location = 2) in vec4 in_b;
uniform mat4 view_matrix;
uniform mat4 projection_matrix;
uniform float texels_per_metre;
uniform float view_rows;
uniform int mode;
out vec2 texel_pos;
out vec2 face_pos;
flat out vec2 face_size;
flat out float seed;
flat out float colour;
flat out float glow;
flat out float side;
out vec3 v_world_position;
out vec3 v_view_position;

void main(){
  vec4 view_position = view_matrix * vec4(position, 1.0);
  v_world_position = position;
  if(mode == 0){
    // A star: a quad of 5 by 5 texels facing the view, a texel never smaller than a pixel.
    texel_pos = mix(vec2(-2.5), vec2(2.5), in_a.xy);
    float pixels_per_metre = projection_matrix[1][1] * 0.5 * view_rows / max(0.001, -view_position.z);
    view_position.xy += texel_pos * max(1.0 / texels_per_metre, 1.0 / pixels_per_metre);
    seed = in_a.z;
    colour = in_a.w;
  }else{
    face_pos = in_a.xy;
    face_size = in_a.zw;
    glow = in_b.x;
    seed = in_b.y;
    side = in_b.z;
  }
  v_view_position = view_position.xyz;
  gl_Position = projection_matrix * view_position;
}")

(define-class-shader (phantom-pool :fragment-shader)
  "in vec2 texel_pos;
in vec2 face_pos;
flat in vec2 face_size;
flat in float seed;
flat in float colour;
flat in float glow;
flat in float side;
in vec3 v_world_position;
in vec3 v_view_position;
uniform sampler2D tread;
uniform sampler2D side_texture;
uniform float opacity;
uniform int mode;
uniform float time;
uniform float texels_per_metre;
uniform vec3 pink_core, pink_arm, pink_edge, blue_core, blue_arm, blue_edge;
out vec4 color;

float hash(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void main(){
  if(mode == 0){
    // The forge maw's mote: a diamond of texels, its core, arms and edge burning in and out.
    vec2 cell = floor(texel_pos + 0.5);
    float r = abs(cell.x) + abs(cell.y);
    if(2.0 < r || (max(abs(cell.x), abs(cell.y)) > 1.5 && r > 1.5)) discard;
    float rate = 1.2 + 2.3 * fract(seed * 7.31);
    float w = 0.6 + 0.4 * sin(time * rate + seed);
    // Now and then a star dims to its core for a moment.
    if(sin(time * 0.37 * rate + seed * 13.0) > 0.85) w *= 0.3;
    float h = hash(cell + seed);
    float need = r < 0.5 ? 0.1 : (r < 1.5 ? 0.3 + 0.4 * h : 0.6 + 0.35 * h);
    if(w < need) discard;
    bool pink = colour < 0.5;
    vec3 c = r < 0.5 ? (pink ? pink_core : blue_core)
           : (r < 1.5 ? (pink ? pink_arm : blue_arm) : (pink ? pink_edge : blue_edge));
    color = vec4(c, 1.0);
  }else{
    // A platform stood on: plain stone, the stair's slabs on its top and courses on its sides, 2 m a
    // texture, lit as a wall is, half see-through.
    vec3 n = side < 0.5 ? vec3(0.0, 1.0, 0.0) : (side < 1.5 ? vec3(0.0, -1.0, 0.0)
           : (side < 2.5 ? vec3(0.0, 0.0, -1.0) : (side < 3.5 ? vec3(0.0, 0.0, 1.0)
           : (side < 4.5 ? vec3(-1.0, 0.0, 0.0) : vec3(1.0, 0.0, 0.0)))));
    vec2 uv = face_pos / 2.0;
    vec3 c = side < 0.5 ? texture(tread, uv).rgb : texture(side_texture, uv).rgb;
    vec3 light = band_light(light_at(snap_position(v_world_position), n, 1.0, v_world_position + n * 0.05));
    vec3 lamp = lamp_part(light);
    color = vec4(fog_lit(c * (light - lamp), c * lamp, length(v_view_position)), opacity * glow);
  }
}")
