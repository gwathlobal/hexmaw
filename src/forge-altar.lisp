(in-package #:hexmaw)

;;; The spellforge's altar (forge.lisp): a forge-altar shaped like a maw. A stone body on a low
;;; dais, its front a carved maw, its fangs round a dark cavity with an iron lip in it where a weapon is laid, its top the rune
;;; bed where a rune's sigil burns (forging.lisp), a squat pillar at each corner with a horned
;;; brazier on it, three bronze rings turning over it, and a ring of runes cut in the floor round
;;; it. Built of boxes, as the levels are, but drawn as one mesh with a texture of its own
;;; (data/textures/forge/atlas.png, tools/make_forge_atlas.py): each face a panel painted for it,
;;; which the levels' world-space texturing can't lay on a box placed anywhere. Its texels whose
;;; alpha is half are runes' grooves, which glow (*FORGE-GLOW*); none are cut away, but the floor
;;; ring's, whose alpha is 0 between its runes.
;;;
;;; A blueprint's `altar FACING [bare]` stands one on the floor of its cells, its maw toward
;;; FACING; `bare` leaves out its dais and floor ring (the town's, on the temple's own dais).
;;; *LEVEL-ALTARS* holds its rune bed's middle, the top everything else asks about.

;; Sizes in metres. The forge's own frame: +X its right as one faces its maw, +Y up, +Z out of
;; its maw.
(defparameter *forge-dais* '(3.4 2.7 0.2) "Width, depth and height of the dais it stands on.")
(defparameter *forge-body* '(1.8 1.1 0.95) "Width, depth and height of its body: the maw and the rune bed.")
(defparameter *forge-lip* '(1.0 0.05 0.09 0.44 0.22)
  "The iron lip lying in its maw on the lower fangs' tips (where the front panel's painted bar was,
0.35 to 0.44 m up): width, how far it juts out of the face (barely: further, it hid the lower fangs
from above), thickness, its top's height over the body's foot, and how far into the mouth it reaches.")
(defparameter *forge-mouth-depth* 0.35
  "Metres the mouth's cavity reaches into the body behind the face: the front panel's mouth is cut
away (its box is the atlas's :MOUTH), so the fangs stand in front of it.")
(defparameter *forge-pillars* '(0.36 1.2 1.24 0.72)
  "Its corner pillars: side, height, and how far right and out of the middle their middles stand.")
(defparameter *forge-ring* 2.55 "Metres from its middle to the outside of the ring of runes on the floor.")
(defparameter *forge-ring-probes* 16 "Points round the floor ring checked for a wall: with one, no ring.")

(defparameter *forge-light-color* (vec 1.3 0.62 0.3) "Its lamp, over the rune bed, from the braziers.")
(defparameter *forge-light-radius* 6.0)
(defparameter *forge-glow-color* (vec 1.0 0.32 0.1) "The runes' grooves' glow.")
(defparameter *forge-glow* 0.55 "How bright the grooves glow at rest.")
(defparameter *forge-glow-pulse* 0.25 "How far the glow at rest swells and fades.")

(defvar *forge-flare* 0.0
  "0 to 1: how far the forges flare while a rune is forged (forging.lisp sets it): their runes glow,
their rings spin up and burn.")
(defparameter *forge-fill* 0.55
  "How much of its braziers' light (*FORGE-LIGHT-COLOR*) lights every face of the forge while the room
is dark (*WORLD-LIGHT*), so it shows as the light: its lamp over the rune bed lights only its tops.")
(defparameter *flare-glow* 0.9 "How much brighter the runes glow at the flare's height.")
(defvar *forge-flare-color* (vec 1 0.6 0.3) "The light of the rune being forged, which the flare turns the glow to.")
(defparameter *flare-spin* 8.0 "How much faster the rings turn at the flare's height.")
(defparameter *flare-ring-glow* 0.9 "How bright the rings burn at the flare's height.")

(defparameter *brazier-size* 0.84 "Metres from a brazier's foot to the top of its strip's cells (54 texels).")

(defparameter *orrery-height* 1.05 "Metres over the rune bed the rings' middle hangs.")
(defparameter *orrery-rings* '((0.62 0.0 0.45 0.35) (0.52 1.1 -0.62 0.9) (0.42 2.2 0.8 1.4))
  "Each ring: radius, its tilt's heading, its tilt, and how fast it turns (radians a second).")
(defparameter *orrery-band* 0.05 "Metres across a ring's band.")
(defparameter *orrery-color* (vec 0.62 0.43 0.22) "The rings' bronze.")

(define-asset (hexmaw forge-atlas) image #p"textures/forge/atlas.png"
  :min-filter :nearest :mag-filter :nearest)

(defvar *forge-regions* NIL "The atlas's regions, read once from atlas.lisp: name, then (X Y W H) in texels from its bottom left.")

(defun forge-region (name)
  (unless *forge-regions*
    (with-open-file (in (data-path "textures/forge/atlas.lisp"))
      (setf *forge-regions* (let ((*read-eval* NIL)) (read in)))))
  (or (getf (getf *forge-regions* :regions) name) (error "No forge atlas region ~s." name)))

(defun forge-atlas-size ()
  (forge-region :front)
  (getf *forge-regions* :size))

;;; The mesh: each face two triangles, each corner its world position, its normal and its texel
;;; in the atlas.

(defun forge-boxes (bare)
  "The forge's boxes in its own frame: each (X0 Y0 Z0 X1 Y1 Z1 FACES), FACES a plist of :FRONT
:BACK :LEFT :RIGHT :TOP to the atlas region drawn there (a face not named isn't drawn)."
  (destructuring-bind (dw dd dh) *forge-dais*
    (declare (ignore dw dd))
    (destructuring-bind (bw bd bh) *forge-body*
      (destructuring-bind (lw lout lthick ltop lin) *forge-lip*
        (destructuring-bind (ps ph px pz) *forge-pillars*
          (let ((y (if bare 0.0 dh))
                (hw (/ bw 2)) (hd (/ bd 2)) (s (/ ps 2)))
            (append
             (list (list (- hw) y (- hd) hw (+ y bh) hd
                         '(:front :front :back :back :left :side :right :side :top :top))
                   (list (- (/ lw 2)) (+ y ltop (- lthick)) (- hd lin) (/ lw 2) (+ y ltop) (+ hd lout)
                         '(:front :lip :left :iron :right :iron :top :iron)))
             (loop for (sx sz) in '((-1 -1) (1 -1) (-1 1) (1 1))
                   for cx = (* sx px) for cz = (* sz pz)
                   collect (list (- cx s) y (- cz s) (+ cx s) (+ y ph) (+ cz s)
                                 '(:front :pillar :back :pillar :left :pillar :right :pillar :top :cap))))))))))

(defun forge-frame (base yaw)
  "Functions of the forge standing at BASE (its floor's middle) with its maw toward YAW (the
player's convention, a quarter turn): its own frame's point to the world's, and a direction."
  (let* ((fx (float (round (sin yaw)) 0f0)) (fz (float (- (round (cos yaw))) 0f0))
         ;; Its right as one faces its maw: up x out.
         (rx fz) (rz (- fx)))
    (values (lambda (x y z) (vec (+ (vx base) (* x rx) (* z fx)) (+ (vy base) y) (+ (vz base) (* x rz) (* z fz))))
            (lambda (x y z) (vec (+ (* x rx) (* z fx)) y (+ (* x rz) (* z fz)))))))

(defun forge-face-corners (box face)
  "FACE of BOX in the forge's frame: its corners bottom left, bottom right, top right, top left
as seen from outside it, and its normal."
  (destructuring-bind (x0 y0 z0 x1 y1 z1 &rest _) box
    (declare (ignore _))
    (ecase face
      (:front (values (list (list x0 y0 z1) (list x1 y0 z1) (list x1 y1 z1) (list x0 y1 z1)) '(0 0 1)))
      (:back (values (list (list x1 y0 z0) (list x0 y0 z0) (list x0 y1 z0) (list x1 y1 z0)) '(0 0 -1)))
      (:right (values (list (list x1 y0 z1) (list x1 y0 z0) (list x1 y1 z0) (list x1 y1 z1)) '(1 0 0)))
      (:left (values (list (list x0 y0 z0) (list x0 y0 z1) (list x0 y1 z1) (list x0 y1 z0)) '(-1 0 0)))
      ;; From above, its maw at the bottom.
      (:top (values (list (list x0 y1 z1) (list x1 y1 z1) (list x1 y1 z0) (list x0 y1 z0)) '(0 1 0))))))

(defun forge-vertices (base yaw bare ring)
  "The forge's mesh at BASE facing YAW, as floats: 8 a corner (position, normal, texel), 6 corners
a face. With RING, the ring of runes on the floor round it too."
  (multiple-value-bind (point direction) (forge-frame base yaw)
    (let ((out (make-array 0 :element-type 'single-float :adjustable T :fill-pointer T))
          (size (forge-atlas-size)))
      (flet ((quad (corners normal region)
               ;; The region's texels laid over the face, bottom left to top right.
               (destructuring-bind (rx ry rw rh) (forge-region region)
                 (let ((uvs (list (list rx ry) (list (+ rx rw) ry) (list (+ rx rw) (+ ry rh)) (list rx (+ ry rh))))
                       (n (apply direction normal)))
                   (dolist (i '(0 1 2 0 2 3))
                     (let ((p (apply point (nth i corners)))
                           (uv (nth i uvs)))
                       (dolist (x (list (vx p) (vy p) (vz p) (vx n) (vy n) (vz n)
                                        (/ (first uv) (float (first size))) (/ (second uv) (float (second size)))))
                         (vector-push-extend (float x 0f0) out))))))))
        (dolist (box (forge-boxes bare))
          (loop for (face region) on (seventh box) by #'cddr
                do (multiple-value-bind (corners normal) (forge-face-corners box face)
                     (quad corners normal region))))
        ;; The mouth's cavity, seen through the cut-out face: its back, floor, roof and ends, each
        ;; facing into it.
        (forge-region :front)
        (destructuring-bind (mx0 my0 mx1 my1) (getf *forge-regions* :mouth)
          (let* ((y (if bare 0.0 (third *forge-dais*)))
                 (my0 (+ y my0)) (my1 (+ y my1))
                 (zf (/ (second *forge-body*) 2)) (zb (- zf *forge-mouth-depth*)))
            (quad (list (list mx0 my0 zb) (list mx1 my0 zb) (list mx1 my1 zb) (list mx0 my1 zb)) '(0 0 1) :cavity)
            (quad (list (list mx0 my0 zf) (list mx1 my0 zf) (list mx1 my0 zb) (list mx0 my0 zb)) '(0 1 0) :cavity)
            (quad (list (list mx0 my1 zb) (list mx1 my1 zb) (list mx1 my1 zf) (list mx0 my1 zf)) '(0 -1 0) :cavity)
            (quad (list (list mx0 my0 zf) (list mx0 my0 zb) (list mx0 my1 zb) (list mx0 my1 zf)) '(1 0 0) :cavity)
            (quad (list (list mx1 my0 zb) (list mx1 my0 zf) (list mx1 my1 zf) (list mx1 my1 zb)) '(-1 0 0) :cavity)))
        (when ring
          (let ((r *forge-ring*) (y 0.006))
            (quad (list (list (- r) y r) (list r y r) (list r y (- r)) (list (- r) y (- r))) '(0 1 0) :ring))))
      (coerce out '(simple-array single-float (*))))))

(defvar *forges* (make-array 0 :adjustable T :fill-pointer T)
  "Every FORGE-ALTAR on the level, for the forging (forging.lisp). BUILD-LEVEL empties it.")

(define-shader-entity forge-altar (lit-entity renderable listener)
  ((vao :reader forge-vao)
   (count :reader forge-count)
   ;; Not BASE, which is a slot of Trial's.
   (foot :initarg :foot :reader forge-base :documentation "Its foot's middle, on the floor.")
   (top :initarg :top :reader forge-top :documentation "Its rune bed's middle.")
   (glow :initform 1.0 :accessor forge-glow :documentation "Its grooves' glow over *FORGE-GLOW*, for the forging.")
   (wake :initform 0.0 :accessor forge-wake
         :documentation "0 to 1: how far round its floor ring the runes have woken, for the forging.")
   (braziers :initform () :accessor forge-braziers)
   (lamp :initform NIL :accessor forge-lamp :documentation "Its lamp over the rune bed, from the braziers.")
   (facing :initarg :yaw :reader forge-yaw :documentation "The way its maw faces (the player's convention).")
   (bare :initarg :bare :initform NIL :reader forge-bare)
   (orrery :initform NIL :accessor forge-orrery))
  (:documentation "The spellforge's altar, its boxes drawn as one mesh (FORGE-VERTICES)."))

(defmethod initialize-instance :after ((forge forge-altar) &key base yaw bare ring)
  (let* ((data (forge-vertices base yaw bare ring))
         (vbo (make-instance 'vertex-buffer :buffer-data data :data-usage :static-draw))
         (stride (* 4 8)))
    (setf (slot-value forge 'count) (floor (length data) 8)
          (slot-value forge 'vao) (make-instance 'vertex-array
                                                 :vertex-form :triangles
                                                 :bindings `((,vbo :size 3 :offset 0 :stride ,stride :index 0)
                                                             (,vbo :size 3 :offset 12 :stride ,stride :index 1)
                                                             (,vbo :size 2 :offset 24 :stride ,stride :index 2))))))

(defmethod stage :after ((forge forge-altar) (area staging-area))
  (stage (forge-vao forge) area)
  (stage (// 'hexmaw 'forge-atlas) area))

(defmethod bind-textures :after ((forge forge-altar))
  (bind (// 'hexmaw 'forge-atlas) :texture0))

(defmethod render ((forge forge-altar) (program shader-program))
  (setf (uniform program "view_matrix") (view-matrix)
        (uniform program "projection_matrix") (projection-matrix))
  (set-fog-uniforms program)
  (setf (uniform program "light_snap") (float *wall-light-snap* 0f0)
        (uniform program "light_bands") (float *wall-light-bands* 0f0)
        (uniform program "glow_color") (vlerp *forge-glow-color* *forge-flare-color* *forge-flare*)
        (uniform program "glow") (float (* (forge-glow forge) (+ 1.0 (* *flare-glow* *forge-flare*))
                                           (+ *forge-glow* (* *forge-glow-pulse* (sin (* 1.7 *light-clock*)))))
                                        0f0)
        (uniform program "fill") (v* *forge-light-color* (* *forge-fill* (- 1.0 *world-light*)))
        (uniform program "wake_centre") (forge-base forge)
        (uniform program "wake_turn") (float (forge-wake forge) 0f0))
  (render-array (forge-vao forge) :vertex-count (forge-count forge)))

(define-class-shader (forge-altar :vertex-shader)
  "layout (location = 0) in vec3 position;
layout (location = 1) in vec3 in_normal;
layout (location = 2) in vec2 in_uv;
uniform mat4 view_matrix;
uniform mat4 projection_matrix;
out vec3 v_world_position;
out vec3 v_view_position;
out vec3 v_normal;
out vec2 v_uv;

void main(){
  vec4 view_position = view_matrix * vec4(position, 1.0);
  gl_Position = projection_matrix * view_position;
  v_world_position = position;
  v_view_position = view_position.xyz;
  v_normal = in_normal;
  v_uv = in_uv;
}")

(define-class-shader (forge-altar :fragment-shader)
  "in vec3 v_world_position;
in vec3 v_view_position;
in vec3 v_normal;
in vec2 v_uv;
uniform sampler2D texture_image;
uniform vec3 glow_color;
uniform float glow;
uniform vec3 wake_centre;
uniform float wake_turn;
uniform vec3 fill;
out vec4 color;

void main(){
  vec4 tex = texture(texture_image, v_uv);
  if(tex.a < 0.25) discard;
  vec3 n = normalize(v_normal);
  vec3 p = v_world_position;
  vec3 light = band_light(light_at(snap_position(p), n, 1.0, p + n * 0.05));
  vec3 lamp = lamp_part(light);
  // A rune's groove (alpha a half) glows, its brightest texels most.
  float rune = step(tex.a, 0.75);
  // As the forge wakes, its floor ring's runes light up round it, a texel's angle at a time.
  float awake = 1.0;
  if(0.0 < wake_turn && n.y > 0.5 && p.y < wake_centre.y + 0.05){
    vec2 d = floor((p.xz - wake_centre.xz) * 64.0) + 0.5;
    float turn = atan(d.y, d.x) / 6.2831853 + 0.5;
    awake = 1.0 + 2.5 * step(turn, wake_turn) * (1.0 - 0.6 * smoothstep(0.0, 0.08, wake_turn - turn));
  }
  vec3 own = rune * glow * awake * glow_color * (0.5 + 0.8 * max(tex.r, max(tex.g, tex.b)));
  color = vec4(fog_lit(tex.rgb * (light - lamp), tex.rgb * (lamp + fill) + own, length(v_view_position)), 1.0);
  color.rgb = nova_sweep(color.rgb, p, true);
}")

;;; The braziers: a horned iron bowl with its fire, one sprite turned to face the camera as a
;;; torch is (lights.lisp), but in no torch's lists: no arena puts it out.

(define-fx-animation forge-brazier "sprites/forge/brazier" :fps 10 :loop T :size *brazier-size*)

(define-shader-entity forge-brazier (torch) ()
  (:documentation "A brazier on one of the forge's pillars."))

;;; The rings: three bronze hoops over the rune bed, each turning about its own tilted axis.

(defparameter *orrery-segments* 40)

(defun orrery-vertices ()
  "Every ring's band as quads round its axis, in its own frame (a hoop in XZ): position, then the
ring's index in the next float."
  (let ((out (make-array 0 :element-type 'single-float :adjustable T :fill-pointer T))
        (h (/ *orrery-band* 2)))
    (loop for (radius) in *orrery-rings*
          for index from 0
          do (loop for s below *orrery-segments*
                   for a0 = (* 2 pi (/ s *orrery-segments*))
                   for a1 = (* 2 pi (/ (1+ s) *orrery-segments*))
                   do (let ((corners (list (list (* radius (cos a0)) (- h) (* radius (sin a0)))
                                           (list (* radius (cos a1)) (- h) (* radius (sin a1)))
                                           (list (* radius (cos a1)) h (* radius (sin a1)))
                                           (list (* radius (cos a0)) h (* radius (sin a0))))))
                        (dolist (i '(0 1 2 0 2 3))
                          (dolist (x (append (nth i corners) (list index)))
                            (vector-push-extend (float x 0f0) out))))))
    (coerce out '(simple-array single-float (*)))))

(define-shader-entity forge-orrery (lit-entity renderable listener)
  ((vao :reader orrery-vao)
   (count :reader orrery-count)
   (centre :initarg :centre :reader orrery-centre)
   (spin :initform 1.0 :accessor orrery-spin :documentation "How fast it turns, over its rings' own speeds.")
   (angle :initform (vec 0 0 0) :reader orrery-angles :documentation "Each ring's turn so far.")
   (glow :initform 0.0 :accessor orrery-glow :documentation "How bright it glows, for the forging."))
  (:documentation "The forge's rings."))

(defmethod initialize-instance :after ((orrery forge-orrery) &key)
  (let* ((data (orrery-vertices))
         (vbo (make-instance 'vertex-buffer :buffer-data data :data-usage :static-draw))
         (stride (* 4 4)))
    (setf (slot-value orrery 'count) (floor (length data) 4)
          (slot-value orrery 'vao) (make-instance 'vertex-array
                                                  :vertex-form :triangles
                                                  :bindings `((,vbo :size 3 :offset 0 :stride ,stride :index 0)
                                                              (,vbo :size 1 :offset 12 :stride ,stride :index 1))))))

(defmethod stage :after ((orrery forge-orrery) (area staging-area))
  (stage (orrery-vao orrery) area))

(define-handler (forge-orrery tick) (dt)
  ;; Through the forging the world is frozen, but the rings spin up with it.
  (setf (orrery-spin forge-orrery) (+ 1.0 (* *flare-spin* *forge-flare*))
        (orrery-glow forge-orrery) (* *flare-ring-glow* *forge-flare*))
  (unless (and (frozen-p) (not (eq *game-state* :forging)))
    (let ((angles (orrery-angles forge-orrery)))
      (loop for (nil nil nil speed) in *orrery-rings*
            for i from 0
            do (let ((a (+ (case i (0 (vx angles)) (1 (vy angles)) (T (vz angles))) (* dt speed (orrery-spin forge-orrery)))))
                 (setf a (float (mod a (* 2 pi)) 0f0))
                 (case i (0 (setf (vx angles) a)) (1 (setf (vy angles) a)) (T (setf (vz angles) a))))))))

(defmethod render ((orrery forge-orrery) (program shader-program))
  (setf (uniform program "view_matrix") (view-matrix)
        (uniform program "projection_matrix") (projection-matrix))
  (set-fog-uniforms program)
  (setf (uniform program "light_snap") (float *wall-light-snap* 0f0)
        (uniform program "light_bands") (float *wall-light-bands* 0f0)
        (uniform program "centre") (orrery-centre orrery)
        (uniform program "angles") (orrery-angles orrery)
        (uniform program "bronze") *orrery-color*
        (uniform program "glow_color") (vlerp *forge-glow-color* *forge-flare-color* 0.7)
        (uniform program "glow") (float (orrery-glow orrery) 0f0))
  (destructuring-bind (a b c) *orrery-rings*
    (setf (uniform program "headings") (vec (second a) (second b) (second c))
          (uniform program "tilts") (vec (third a) (third b) (third c))))
  (gl:disable :cull-face)
  (render-array (orrery-vao orrery) :vertex-count (orrery-count orrery))
  (gl:enable :cull-face))

(define-class-shader (forge-orrery :vertex-shader)
  "layout (location = 0) in vec3 position;
layout (location = 1) in float in_ring;
uniform mat4 view_matrix;
uniform mat4 projection_matrix;
uniform vec3 centre;
uniform vec3 angles;
uniform vec3 headings;
uniform vec3 tilts;
out vec3 v_world_position;
out vec3 v_view_position;

vec3 turn_y(vec3 p, float a){ return vec3(p.x * cos(a) + p.z * sin(a), p.y, -p.x * sin(a) + p.z * cos(a)); }
vec3 turn_x(vec3 p, float a){ return vec3(p.x, p.y * cos(a) - p.z * sin(a), p.y * sin(a) + p.z * cos(a)); }

void main(){
  int i = int(in_ring + 0.5);
  float spin = i == 0 ? angles.x : (i == 1 ? angles.y : angles.z);
  float heading = i == 0 ? headings.x : (i == 1 ? headings.y : headings.z);
  float tilt = i == 0 ? tilts.x : (i == 1 ? tilts.y : tilts.z);
  // Turning about its own axis, which is tilted off upright, toward its heading.
  vec3 p = turn_y(turn_x(turn_y(position, spin), tilt), heading);
  vec3 world = centre + p;
  vec4 view_position = view_matrix * vec4(world, 1.0);
  gl_Position = projection_matrix * view_position;
  v_world_position = world;
  v_view_position = view_position.xyz;
}")

(define-class-shader (forge-orrery :fragment-shader)
  "in vec3 v_world_position;
in vec3 v_view_position;
uniform vec3 bronze;
uniform vec3 glow_color;
uniform float glow;
out vec4 color;

void main(){
  // Flat faces, turned toward the eye, as the icicles' are.
  vec3 face = normalize(cross(dFdx(v_world_position), dFdy(v_world_position)));
  vec3 to_eye = camera_position - v_world_position;
  if(dot(face, to_eye) < 0.0) face = -face;
  // Bronze in three hard tones, lighter where it faces up.
  float tone = face.y > 0.5 ? 1.25 : (face.y > -0.3 ? 1.0 : 0.7);
  vec3 surface = bronze * tone;
  vec3 light = band_light(light_at(snap_position(v_world_position), face, 1.0, v_world_position + face * 0.05));
  vec3 lamp = lamp_part(light);
  color = vec4(fog_lit(surface * (light - lamp), surface * lamp + glow * glow_color, length(v_view_position)), 1.0);
}")

;;; Its lip, where a weapon is laid to be enchanted (forging.lisp).

(defun forge-lip (forge)
  "The middle of the top of FORGE's lip, and the way across it (its right, as one faces its maw)."
  (destructuring-bind (lw lout lthick ltop lin) *forge-lip*
    (declare (ignore lw lthick))
    (multiple-value-bind (point direction) (forge-frame (forge-base forge) (forge-yaw forge))
      (let ((y (+ (if (forge-bare forge) 0.0 (third *forge-dais*)) ltop 0.004))
            (z (+ (/ (second *forge-body*) 2) (/ (- lout lin) 2))))
        (values (funcall point 0 y z) (funcall direction 1 0 0))))))

;;; Placing one.

(defun forge-solid (container lo hi)
  "A solid box from LO to HI, the world's corners, with its twin on the automap: the forge draws itself."
  (let ((lo (vmin lo hi)) (hi (vmax lo hi)))
    (vector-push-extend (make-solid (vx lo) (vy lo) (vz lo) (vx hi) (vy hi) (vz hi)) *solids*)
    (add-map-piece container (// 'trial 'unit-cube) (v* (v+ lo hi) 0.5) (quat) (v- hi lo) lo hi
                   :surface :stone)))

(defun forge-ring-fits-p (base)
  "True if the floor round BASE is clear of walls out to the floor ring."
  (loop for i below *forge-ring-probes*
        for a = (float (* 2 pi (/ i *forge-ring-probes*)) 0f0)
        never (solid-at (float (+ (vx base) (* *forge-ring* (cos a))) 0f0) (+ (vy base) 0.3)
                        (float (+ (vz base) (* *forge-ring* (sin a))) 0f0))))

(defun add-altar (container base &key (yaw 0.0) bare)
  "A spellforge altar standing on the floor at BASE, its maw toward YAW (the player's convention):
its solids, its mesh, its braziers, its rings and its lamp. BARE leaves out its dais and floor
ring. Notes its rune bed's middle in *LEVEL-ALTARS* and returns it."
  (let* ((dh (if bare 0.0 (third *forge-dais*)))
         (top (vec (vx base) (+ (vy base) dh (third *forge-body*)) (vz base)))
         (ring (and (not bare) (forge-ring-fits-p base))))
    (vector-push-extend (vcopy top) *level-altars*)
    (multiple-value-bind (point) (forge-frame base yaw)
      ;; The dais, textured as the levels' are, and the rest's solids.
      (unless bare
        (destructuring-bind (w d h) *forge-dais*
          (let ((a (funcall point (- (/ w 2)) 0 (- (/ d 2)))) (b (funcall point (/ w 2) h (/ d 2))))
            (let ((lo (vmin a b)) (hi (vmax a b)))
              (add-box container (vx lo) (vy lo) (vz lo) (vx hi) (vy hi) (vz hi) :surface :dais)))))
      (dolist (box (forge-boxes bare))
        (destructuring-bind (x0 y0 z0 x1 y1 z1 &rest _) box
          (declare (ignore _))
          (forge-solid container (funcall point x0 y0 z0) (funcall point x1 y1 z1))))
      (let ((forge (make-instance 'forge-altar :base base :foot (vcopy base) :yaw yaw :bare bare :ring ring :top top)))
        (vector-push-extend forge *forges*)
        (enter forge container))
      ;; A brazier on each pillar, embers rising from it.
      (destructuring-bind (ps ph px pz) *forge-pillars*
        (declare (ignore ps))
        (loop for (sx sz) in '((-1 -1) (1 -1) (-1 1) (1 1))
              for foot = (funcall point (* sx px) (+ dh ph) (* sz pz))
              do (let ((brazier (make-instance 'forge-brazier
                                               :animation (find-fx-animation 'forge-brazier)
                                               :location (vec (vx foot) (+ (vy foot) (* 0.5 *brazier-size*)) (vz foot)))))
                   (add-torch-embers (vx foot) (+ (vy foot) (* 0.3 *brazier-size*)) (vz foot) (* 0.6 *brazier-size*))
                   (setf (torch-embers brazier) (aref *ember-sources* (1- (fill-pointer *ember-sources*))))
                   (push brazier (forge-braziers (aref *forges* (1- (fill-pointer *forges*)))))
                   (enter brazier container))))
      (let ((orrery (make-instance 'forge-orrery :centre (v+ top (vec 0 *orrery-height* 0)))))
        (setf (forge-orrery (aref *forges* (1- (fill-pointer *forges*)))) orrery)
        (enter orrery container))
      (setf (forge-lamp (aref *forges* (1- (fill-pointer *forges*))))
            (add-lamp (v+ top (vec 0 0.6 0)) *forge-light-color* *forge-light-radius* :flicker 0.15 :altar T))
      top)))
