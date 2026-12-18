(in-package #:hexmaw)

;;; The forging moment: what the spellforge shows as it makes a rune or enchants a weapon. The panel
;;; gives way (*GAME-STATE* :FORGING, the world still frozen), the view steps back and tilts to the
;;; forge (forge-altar.lisp), and it plays in beats (see "The ceremony" below): the forge wakes, the
;;; hands pour the spell into it, its picture (RUNE-PICTURE-FRAMES, sword.lisp) burns into the rune
;;; bed under a curtain and a pillar of its light, the forge lets its power go, and the rune gathers
;;; over it and flies to its key on the hotbar, which flashes; then the view turns back and the forge
;;; comes up again. Five seconds; a key or a click ends it at once. Nothing of it is saved: the rune
;;; was made before it starts (FORGE-MAKE).

(defparameter *forging-tilt-time* 0.45 "Seconds the view takes to tilt to the altar, and to turn back.")
(defparameter *forging-burn-start* 1.5 "Seconds in when the sigil starts burning.")
(defparameter *forging-burn-time* 1.1 "Seconds the sigil takes to burn in.")
(defparameter *forging-fly-time* 0.4 "Seconds it takes to fly to its key.")
(defparameter *forging-time* 5.0 "Seconds the whole moment takes.")
(defparameter *forging-fade-time* 0.6 "Seconds the sigil takes to fade, as the view turns back.")
(defparameter *forging-cast-rate* 0.45 "How fast the hands' cast plays, against a real cast.")
(defparameter *forging-sigil-size* (/ 20 48.0)
  "Metres across the sigil burnt on the altar: the 20-texel picture at 48 texels a metre, the house
style's least density, so it reads from the altar's step.")
(defparameter *forging-reach* 2.5 "Metres from the player an altar may be to be the one forged at.")
(defparameter *forging-lamp-radius* 4.5)
(defparameter *forging-lamp-peak* 1.6 "How bright the sigil's lamp flares, against its look's light.")
(defparameter *forging-dust-rate* 100.0 "Motes of dust a second poured into the maw through the gather.")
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
      ;; Flat on the stone: the quad faces +Z, so turn it to face up, then about +Y with the viewer
      ;; (Q* turns by its first quaternion first: the other way round, any yaw off square tipped it,
      ;; half of it sunk in the stone).
      (let ((flat (qfrom-angle +vx+ (float (- (/ pi 2)) 0f0))))
        (setf (orientation sigil) (q* flat (qfrom-angle +vy+ (float (- yaw) 0f0)))))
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

;;; A weapon being enchanted, or the rune being forged: its pickup's picture (the shield, which has
;;; none, its icon) extruded into texel cubes, a texel thick (a rune's stone two) (tools/make_voxels.py writes their texels to data/sprites/voxels/),
;;; so laid on the rune bed and turned over it it stays as crisp as the room's art: a flat sprite
;;; turned in 3D smeared into slivers. Drawn at the house's density, lit as the level is; its rim (the
;;; cubes with an empty side) glows in the spell's colour and the whole of it brightens toward it.

(defparameter *voxel-weapons*
  '(:sword (:sword 64) :spear (:spear 64 NIL (:runs 3 :rows ((62 79 2)))) :maul (:maul 64 T (:runs 9))
    :shield (:shield 48)
    :rune-fire (:rune-fire 64 NIL 2) :rune-frost (:rune-frost 64 NIL 2) :rune-shock (:rune-shock 64 NIL 2)
    :rune-drain (:rune-drain 64 NIL 2) :rune-heal (:rune-heal 64 NIL 2) :rune-arcane (:rune-arcane 64 NIL 2)
    :rune-storm (:rune-storm 64 NIL 2))
  "Each picture the forge extrudes: its texels' file in data/sprites/voxels/, its texels a metre (the
shield's icon at the house's least, as the sigil is), true if it hangs upside down (the maul's pickup
lies head down), and how many texels deep it is, 1 if not given (a rune's stone is a disc 2 deep), or
(:RUNS CAP :ROWS ((Y0 Y1 CAP) ...)): each texel as deep as the picture is narrow through it (its
shortest run of texels across or up), at most CAP, or a row's CAP for rows Y0 to Y1 from the bottom,
so a haft is as deep as it is wide and the maul's head a block (the spear's head stays a blade).")

(defun voxel-depths (cells spec)
  "Each texel's depth in CELLS (a table by (X Y)) under SPEC, the fourth of a *VOXEL-WEAPONS* entry."
  (let ((depths (make-hash-table :test 'equal)))
    (flet ((run (x y dx dy)
             (1+ (loop for i from 1 while (gethash (list (+ x (* i dx)) (+ y (* i dy))) cells) count T))))
      (maphash (lambda (key color)
                 (declare (ignore color))
                 (destructuring-bind (x y) key
                   (setf (gethash key depths)
                         (if (listp spec)
                             (let ((cap (or (loop for (y0 y1 c) in (getf spec :rows) when (<= y0 y y1) return c)
                                            (getf spec :runs))))
                               (min cap (+ (run x y 1 0) (run x y -1 0) -1) (+ (run x y 0 1) (run x y 0 -1) -1)))
                             spec))))
               cells))
    depths))
(defparameter *voxel-fill* 0.6
  "How much of its spell's colour lights a weapon being enchanted, at full glow: hanging before the
forge, the forge's lamp behind it, it was a dark shape.")

(defvar *voxel-meshes* NIL "Each weapon's mesh, made once (VOXEL-MESH): (vertex-array . corners), by name.")

(defun voxel-vertices (name)
  "NAME's texels as boxes a texel a side and their depth (*VOXEL-WEAPONS*, VOXEL-DEPTHS) deep, the
picture's middle at the origin, in texels: 10 floats a corner (position, normal, colour, rim), only
the faces and the parts of sides nothing beside them covers."
  (let* ((data (with-open-file (in (data-path (format NIL "sprites/voxels/~(~a~).lisp" name)))
                 (let ((*read-eval* NIL)) (read in))))
         (w (getf data :width)) (h (getf data :height))
         (depths NIL)
         (cells (make-hash-table :test 'equal))
         (out (make-array 0 :element-type 'single-float :adjustable T :fill-pointer T)))
    (dolist (c (getf data :texels)) (setf (gethash (list (first c) (second c)) cells) (cddr c)))
    (setf depths (voxel-depths cells (or (fourth (getf *voxel-weapons* name)) 1)))
    (maphash
     (lambda (key color)
       (destructuring-bind (x y) key
         (let* ((x0 (- x (/ w 2.0))) (x1 (+ x0 1)) (y0 (- y (/ h 2.0))) (y1 (+ y0 1))
                (z1 (/ (gethash key depths) 2.0)) (z0 (- z1))
                (rim (if (every (lambda (d) (gethash (list (+ x (first d)) (+ y (second d))) cells))
                                '((1 0) (-1 0) (0 1) (0 -1)))
                         0.0 1.0)))
           (flet ((quad (corners normal shade)
                    (dolist (i '(0 1 2 0 2 3))
                      (dolist (v (append (nth i corners) normal (mapcar (lambda (c) (* shade c)) color) (list rim)))
                        (vector-push-extend (float v 0f0) out))))
                  (beside (dx dy)
                    ;; How far the neighbour reaches either way in depth: its sides hide ours that far.
                    (/ (or (gethash (list (+ x dx) (+ y dy)) depths) 0) 2.0)))
             (quad (list (list x0 y0 z1) (list x1 y0 z1) (list x1 y1 z1) (list x0 y1 z1)) '(0 0 1) 1.0)
             (quad (list (list x1 y0 z0) (list x0 y0 z0) (list x0 y1 z0) (list x1 y1 z0)) '(0 0 -1) 1.0)
             ;; Each side shows only past its neighbour's depth: front and back strips of it.
             (let ((n (beside -1 0)))
               (when (< n z1)
                 (quad (list (list x0 y0 n) (list x0 y0 z1) (list x0 y1 z1) (list x0 y1 n)) '(-1 0 0) 0.8)
                 (quad (list (list x0 y0 z0) (list x0 y0 (- n)) (list x0 y1 (- n)) (list x0 y1 z0)) '(-1 0 0) 0.8)))
             (let ((n (beside 1 0)))
               (when (< n z1)
                 (quad (list (list x1 y0 z1) (list x1 y0 n) (list x1 y1 n) (list x1 y1 z1)) '(1 0 0) 0.8)
                 (quad (list (list x1 y0 (- n)) (list x1 y0 z0) (list x1 y1 z0) (list x1 y1 (- n))) '(1 0 0) 0.8)))
             (let ((n (beside 0 1)))
               (when (< n z1)
                 (quad (list (list x0 y1 z1) (list x1 y1 z1) (list x1 y1 n) (list x0 y1 n)) '(0 1 0) 0.9)
                 (quad (list (list x0 y1 (- n)) (list x1 y1 (- n)) (list x1 y1 z0) (list x0 y1 z0)) '(0 1 0) 0.9)))
             (let ((n (beside 0 -1)))
               (when (< n z1)
                 (quad (list (list x0 y0 n) (list x1 y0 n) (list x1 y0 z1) (list x0 y0 z1)) '(0 -1 0) 0.7)
                 (quad (list (list x0 y0 z0) (list x1 y0 z0) (list x1 y0 (- n)) (list x0 y0 (- n))) '(0 -1 0) 0.7)))))))
     cells)
    (values (coerce out '(simple-array single-float (*))) h w)))

(defun voxel-mesh (name)
  "NAME's mesh, made once: its vertex array, its corners, and its height and width in texels."
  (or (getf *voxel-meshes* name)
      (multiple-value-bind (data height width) (voxel-vertices name)
        (let* ((vbo (make-instance 'vertex-buffer :buffer-data data :data-usage :static-draw))
               (stride (* 4 10))
               (vao (make-instance 'vertex-array :vertex-form :triangles
                                                 :bindings `((,vbo :size 3 :offset 0 :stride ,stride :index 0)
                                                             (,vbo :size 3 :offset 12 :stride ,stride :index 1)
                                                             (,vbo :size 3 :offset 24 :stride ,stride :index 2)
                                                             (,vbo :size 1 :offset 36 :stride ,stride :index 3)))))
          (setf (getf *voxel-meshes* name) (list vao (floor (length data) 10) height width))))))

(define-shader-entity voxel-weapon (lit-entity renderable listener)
  ((name :initarg :name :reader voxel-name)
   (spell :initarg :spell :initform NIL :reader enchanting-spell)
   (place :initform (vec 0 0 0) :reader voxel-place :documentation "Where its middle is.")
   (turn :initform (quat) :accessor voxel-turn)
   (size :initform 1.0 :accessor voxel-size :documentation "Its scale over its texels' own size.")
   (strength :initform 0.0 :accessor rim-strength :documentation "How strongly it glows: 0 to about 2.4.")
   (glow :initform (vec4 0 0 0 0) :reader voxel-glow)
   (dissolve :initform 0.0 :accessor voxel-dissolve :documentation "0 whole to 1 gone, a column of texels at a time."))
  (:documentation "A weapon being enchanted, its picture extruded into texel cubes."))

(defun voxel-texel (weapon)
  (/ 1.0 (second (getf *voxel-weapons* (voxel-name weapon)))))

(defun voxel-length (weapon)
  "Metres from its picture's foot to its top, at its own size."
  (* (third (voxel-mesh (voxel-name weapon))) (voxel-texel weapon)))

(defmethod stage :after ((weapon voxel-weapon) (area staging-area))
  (stage (first (voxel-mesh (voxel-name weapon))) area))

(defparameter *enchant-shade* 0.45 "How far a weapon being enchanted brightens toward its spell's colour at full glow.")

(defmethod render ((weapon voxel-weapon) (program shader-program))
  (destructuring-bind (vao count height width) (voxel-mesh (voxel-name weapon))
    (let ((glow (voxel-glow weapon)))
      (if (enchanting-spell weapon) (spell-tint (enchanting-spell weapon) glow 1.0) (vsetf glow 1 1 1 0))
      (setf (vw glow) (float (rim-strength weapon) 0f0)))
    (setf (uniform program "view_matrix") (view-matrix)
          (uniform program "projection_matrix") (projection-matrix))
    (set-fog-uniforms program)
    (setf (uniform program "light_snap") 0.0 (uniform program "light_bands") 0.0
          (uniform program "model_offset") (voxel-place weapon)
          (uniform program "model_turn") (qmat (voxel-turn weapon))
          (uniform program "model_scale") (float (* (voxel-texel weapon) (voxel-size weapon)) 0f0)
          (uniform program "glow") (voxel-glow weapon)
          (uniform program "dissolve") (float (voxel-dissolve weapon) 0f0)
          (uniform program "half_size") (vec2 (/ width 2.0) (/ height 2.0))
          (uniform program "shade") (float (* *enchant-shade* (min 1.0 (rim-strength weapon))) 0f0)
          ;; Lit by its spell's glow and, while the room is dark, by the forge's braziers.
          (uniform program "fill") (v+ (v* (vxyz (voxel-glow weapon)) (* *voxel-fill* (min 1.0 (rim-strength weapon))))
                                       (v* *forge-light-color* (* *forge-fill* (- 1.0 *world-light*)))))
    (render-array vao :vertex-count count)))

(define-class-shader (voxel-weapon :vertex-shader)
  "layout (location = 0) in vec3 position;
layout (location = 1) in vec3 in_normal;
layout (location = 2) in vec3 in_color;
layout (location = 3) in float in_rim;
uniform mat4 view_matrix;
uniform mat4 projection_matrix;
uniform vec3 model_offset;
uniform mat3 model_turn;
uniform float model_scale;
out vec3 v_world_position;
out vec3 v_view_position;
out vec3 v_normal;
out vec3 v_color;
out float v_rim;
out vec3 v_model;
out vec3 v_model_normal;

void main(){
  v_model = position;
  v_model_normal = in_normal;
  vec3 world = model_offset + model_turn * (position * model_scale);
  vec4 view_position = view_matrix * vec4(world, 1.0);
  gl_Position = projection_matrix * view_position;
  v_world_position = world;
  v_view_position = view_position.xyz;
  v_normal = model_turn * in_normal;
  v_color = in_color;
  v_rim = in_rim;
}")

(define-class-shader (voxel-weapon :fragment-shader)
  "in vec3 v_world_position;
in vec3 v_view_position;
in vec3 v_normal;
in vec3 v_color;
in float v_rim;
in vec3 v_model;
in vec3 v_model_normal;
uniform vec4 glow;
uniform float shade;
uniform vec3 fill;
uniform float dissolve;
uniform vec2 half_size;
out vec4 color;

void main(){
  // Crumbling away a column of texels at a time, those about to go burning in its light.
  float gone = 0.0;
  if(0.0 < dissolve){
    vec2 cell = floor(v_model.xy - v_model_normal.xy * 0.5 + half_size);
    float h = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
    if(h < dissolve) discard;
    gone = 1.0 - smoothstep(0.0, 0.12, h - dissolve);
  }
  vec3 n = normalize(v_normal);
  vec3 p = v_world_position;
  vec3 light = band_light(light_at(snap_position(p), n, 1.0, p + n * 0.05));
  vec3 lamp = lamp_part(light);
  // Brightened toward its spell's colour, its rim lit in it: a lit edge, as RIM-GLOW's is.
  vec3 surface = v_color * (vec3(1.0) + shade * glow.rgb);
  vec3 lit = fog_lit(surface * (light - lamp), surface * (lamp + fill), length(v_view_position));
  float edge = v_rim * min(1.0, glow.a) * 0.85;
  color = vec4(mix(lit, max(glow.rgb * 0.9 * (0.6 + 0.4 * min(1.0, glow.a)), lit), edge), 1.0);
  color.rgb = mix(color.rgb, glow.rgb * 1.3 + 0.2, gone);
}")

(defun make-voxel-rune (spell)
  "The texel-cube stone of SPELL's rune, being forged."
  (make-instance 'voxel-weapon :name (rune-voxel spell) :spell spell))

(defun make-voxel-weapon (sink spell)
  "The texel-cube picture of SINK's weapon being enchanted with SPELL."
  (make-instance 'voxel-weapon :name (if (guard-sink-p sink) :shield (sink-weapon sink)) :spell spell))

(defun rune-voxel (spell)
  "The name of SPELL's rune's texel cubes in *VOXEL-WEAPONS*, by its look."
  (let ((name (intern (format NIL "RUNE-~a" (spell-look spell)) :keyword)))
    (if (getf *voxel-weapons* name) name :rune-arcane)))

;;; The ceremony, in beats (the times are seconds in):
;;;  - the wake (*FORGING-WAKE*): the forge's braziers flare one after another and its floor ring's
;;;    runes light round it, embers drawn in from it to the rune bed;
;;;  - the gather (*FORGING-GATHER*): the hands cast, a stream of the spell's light pours from them
;;;    into the forge, the view pushes in and shakes, and the rings spin up;
;;;  - the burn (*FORGING-BURN-START*): the sigil burns into the rune bed, a curtain of the spell's
;;;    light rises round the dais and a pillar of it climbs over the rune bed;
;;;  - the release (*FORGING-RELEASE*): a white flash, a kick and a boom, a band of light sweeping
;;;    out over the floor and walls as a nova's does, and the spell's own touch (FORGING-TOUCH);
;;;  - the rune: motes gather into it over the rune bed, it hangs there turning, then streaks to its
;;;    key, which flashes.

(defparameter *forging-wake* '(0.15 1.1) "When the forge wakes: its braziers flare, its floor ring lights round.")
(defparameter *forging-gather* '(0.9 1.8) "When the spell's light pours from the hands into the forge.")
(defparameter *forging-release* 2.7 "When the forge lets the spell's power go.")
(defparameter *forging-sweep-time* 0.7 "Seconds the release's band takes to sweep out.")
(defparameter *forging-sweep-reach* 9.0 "Metres the release's band sweeps out to.")
(defparameter *forging-trail-time* 1.4 "Seconds a fire release's scorch or a frost one's rime lasts after.")
(defparameter *forging-condense* '(2.85 3.1) "When the motes gather into the rune, which shows at the end.")
(defparameter *forging-hang* 0.6 "Metres over the rune bed the rune hangs.")
(defparameter *forging-fly-start* 3.85 "When the rune streaks to its key.")
(defparameter *forging-dark* 0.12
  "What share of the room's light (*WORLD-LIGHT*: the ambient light and every lamp but the forge's)
is left from the wake's end to the rune's flight, so the forge lights the room.")
(defparameter *forging-forge-light* 1.6 "How much brighter the forge's lamp burns at the release.")
(defparameter *forging-rune-scale* 1.6 "How much bigger than its pickup the rune hangs over the forge.")
(defparameter *forging-rune-glow* 1.6 "How strongly the forged rune's outline glows in its light as it hangs.")
(defparameter *forging-pull* 1.1 "Metres the view steps back from the forge, as far as no wall is in the way.")
(defparameter *forging-lift* 0.3 "Metres the view rises as it steps back.")
(defparameter *forging-push-fov* 52.0 "Degrees the view narrows to through the gather and the burn.")
(defparameter *forging-wide-fov* 62.0 "Degrees the view takes in the forge at, at most: its own if narrower.")
(defparameter *forging-gold* (list (vec 1.0 0.8 0.3) (vec 1.0 0.65 0.15) (vec 0.95 0.9 0.5) (vec 0.6 0.4 0.1) (vec 1.0 0.95 0.7))
  "The curtain's colours for a ward, as *GRAVE-AURORA-COLORS*.")

(defclass forge-ceremony (entity listener)
  ((name :initform :forge-ceremony)
   (spell :initarg :spell :reader ceremony-spell)
   (slot :initarg :slot :initform NIL :reader ceremony-slot
         :documentation "The hotbar slot its rune or weapon is on, or NIL: it flies to the bag.")
   (altar :initarg :altar :reader ceremony-altar :documentation "Where the sigil lies.")
   (forge :initarg :forge :initform NIL :reader ceremony-forge :documentation "The FORGE-ALTAR, or NIL with none near.")
   (sink :initarg :sink :initform NIL :reader ceremony-sink
         :documentation "The weapon being enchanted (a weapon's stack or a guard's name), or NIL for a rune.")
   (weapon :initform NIL :accessor ceremony-weapon :documentation "Its FORGE-WEAPON, once laid.")
   (touch :initarg :touch :reader ceremony-touch :documentation "Its spell's touch (FORGING-TOUCH).")
   (time :initform 0.0 :accessor ceremony-time)
   (pitch :initarg :pitch :reader start-pitch)
   (fov :initarg :fov :reader start-fov)
   (yaw :initarg :yaw :reader start-yaw)
   (look-pitch :initarg :look-pitch :reader look-pitch)
   (look-yaw :initarg :look-yaw :reader look-yaw)
   (sigil :initform NIL :accessor ceremony-sigil)
   (rune :initform NIL :accessor ceremony-rune)
   (lamp :initform NIL :accessor ceremony-lamp)
   (curtain :initform NIL :accessor ceremony-curtain)
   (pillar :initform NIL :accessor ceremony-pillar)
   (kindled :initform 0 :accessor ceremony-kindled :documentation "How many braziers have flared.")
   (released :initform NIL :accessor released-p)
   (pull :initarg :pull :initform (vec 0 0 0) :reader ceremony-pull
         :documentation "Where the view steps back to, from the eye, through the whole moment.")
   (shaken :initform 0.0 :accessor ceremony-shaken :documentation "When the gather's shake was last kicked.")
   (bolted :initform 0.0 :accessor ceremony-bolted :documentation "When its lightning was last drawn.")
   (light :initarg :light :reader ceremony-light :documentation "Its look's light colour.")
   (ramp :initarg :ramp :reader ceremony-ramp)
   (undo :initarg :undo :initform NIL :reader ceremony-undo
         :documentation "NIL for a forging; :UNWEAVE or :DISENCHANT for the moment a rune or enchantment is destroyed.")
   (grand :initarg :grand :initform 1.0 :reader ceremony-grand
          :documentation "0 to 1: how strong what is forged is (FORGING-GRANDEUR), which the moment follows.")
   (flashed :initform NIL :accessor flashed-p)))

(defparameter *forging-pace* '(1.3 0.9)
  "How fast the moment plays for the weakest spell and for the strongest: a free bolt's is quick.")

(defun forging-grandeur (spell sink)
  "0 to 1: how strong SPELL, forged for SINK, is: by its tier and power, or for a weapon by what a
blow of it costs against the most a blow may."
  (float (if (weapon-sink-p sink)
             (+ 0.3 (* 0.7 (min 1.0 (/ (enchant-cost spell) *max-enchant-cost*))))
             (case (spell-tier spell)
               (:free 0.15)
               (:stamina 0.5)
               (T (+ 0.75 (* 0.25 (min 1.0 (/ (spell-power spell) 80.0)))))))
         0f0))

(defun ceremony-pace (ceremony)
  "How many of CEREMONY's seconds pass in a second of play (*FORGING-PACE*)."
  (if (ceremony-undo ceremony)
      1.0
      (destructuring-bind (weak strong) *forging-pace*
        (+ weak (* (- strong weak) (ceremony-grand ceremony))))))

(defun passed-p (time dt at)
  "True on the tick whose DT took TIME past AT."
  (and (< (- time dt) at) (<= at time)))

(defparameter *forging-ring-sound* 1.25
  "Seconds the runes' whirl (FORGE-RING) lasts: it starts that long before the release, at the pace.")

(defun grand-scale (ceremony least)
  "A scale for CEREMONY's grandeur: LEAST for the weakest forging, LEAST + 1.2 (1 - LEAST) for the
strongest, about 1 for a strong mana spell."
  (+ least (* 1.2 (- 1.0 least) (ceremony-grand ceremony))))

(defun forging-touch (spell)
  "What SPELL's forging looks like where it differs: its element's (:FIRE :FROST :SHOCK), :DRAIN,
:HEAL, :WARD, :ABSORB, else :FORCE (knockback, slow)."
  (let ((style (nova-style spell)))
    (if (member style '(:fire :frost :shock :drain))
        style
        (case (and (spell-effects spell) (effect-kind (first (spell-effects spell))))
          (:heal :heal) (:ward :ward) (:absorb :absorb) (T :force)))))

(defun touch-colors (touch)
  "The curtain's and pillar's colours for TOUCH, as *GRAVE-AURORA-COLORS*."
  (case touch
    (:heal *grave-aurora-colors*)
    (:ward *forging-gold*)
    (T (third (assoc (if (member touch '(:fire :frost :shock :drain)) touch :force) *nova-styles*)))))

(defun nearest-forge (point)
  (loop for forge across *forges*
        when (< (vdistance (forge-top forge) point) 0.5) return forge))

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

(defun start-forging (spell sink &key (player *player*) undo (slot NIL slot-p))
  "Show SPELL, just made at the forge for SINK (a rune's stack or a weapon), being forged; or with
UNDO (:UNWEAVE, :DISENCHANT), being destroyed, the rune or weapon from hotbar SLOT."
  (when (and player (eq *game-state* :forge) (null *forging*))
    (let* ((altar (forging-altar player))
           (key (if slot-p slot (and (consp sink) (stack-key player sink))))
           (look (if (spell-effects spell) (effect-mark-key (first (spell-effects spell))) :fire))
           (light (fourth (assoc (spell-look spell) *spell-looks*))))
      (place-camera player)
      ;; Stepping back and looking a little over the rune bed, so the rings and braziers are in view.
      (multiple-value-bind (pitch yaw) (view-angles (v+ (location player) (forging-pull-offset player altar))
                                                    (v+ altar (vec 0 0.1 0)))
        (let ((ceremony (make-instance 'forge-ceremony
                                       :spell spell :slot key :altar altar :undo undo
                                       :forge (nearest-forge altar) :touch (forging-touch spell)
                                       :pull (forging-pull-offset player altar)
                                       :sink (and (weapon-sink-p sink) sink)
                                       :pitch (vx (rotation player)) :yaw (vy (rotation player))
                                       :fov (fov (camera (scene +main+)))
                                       :look-pitch pitch :look-yaw yaw
                                       :light (if light (apply #'vec light) (vec 1 0.8 0.4))
                                       :ramp (getf *forging-ramps* look :fire)
                                       :grand (forging-grandeur spell sink))))
          ;; The hands cast it in the gather (FORGING-TICK runs their clock).
          (setf *forging* ceremony
                *game-state* :forging)
          (enter ceremony (scene +main+))
          (play-sound :forge-wake altar *forge-volume*)
          ceremony)))))

(defun ease (k) (let ((k (max 0.0 (min 1.0 k)))) (* k k (- 3.0 (* 2.0 k)))))

(defun forging-pull-offset (player altar)
  "How far the view steps back from ALTAR and up, from PLAYER's eye, short of any wall: tested every
10 cm, with a margin."
  (let* ((eye (location player))
         (dx (- (vx eye) (vx altar))) (dz (- (vz eye) (vz altar)))
         (d (max 0.01 (sqrt (+ (* dx dx) (* dz dz)))))
         (ux (/ dx d)) (uz (/ dz d))
         (clear 0.0))
    (loop for s from 0.1 to (+ *forging-pull* 0.35) by 0.1
          for y = (+ (vy eye) (* *forging-lift* (/ (min s *forging-pull*) *forging-pull*)))
          while (not (solid-at (float (+ (vx eye) (* ux s)) 0f0) (float y 0f0) (float (+ (vz eye) (* uz s)) 0f0)))
          do (setf clear s))
    (let ((s (max 0.0 (min *forging-pull* (- clear 0.35)))))
      (vec (* ux s) (* *forging-lift* (/ s *forging-pull*)) (* uz s)))))

(defun angle-lerp (a b k)
  "From angle A toward B by K, the short way round."
  (let ((d (- (mod (+ (- b a) pi) (* 2 pi)) pi)))
    (float (+ a (* d k)) 0f0)))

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

(defun span-k (time span)
  "0 to 1 through SPAN, (START END), at TIME."
  (max 0.0 (min 1.0 (/ (- time (first span)) (- (second span) (first span))))))

(defun forging-flare (time)
  "How far the forge flares at TIME: up to its height at the release, down again by the rune's flight."
  (float (if (< time *forging-release*)
             (ease (/ (- time (first *forging-wake*)) (- *forging-release* (first *forging-wake*))))
             (- 1.0 (ease (/ (- time *forging-release*) (- *forging-fly-start* *forging-release*)))))
         0f0))

(defun hand-point (side)
  "Where the casting hand on SIDE (-1 left, 1 right) is, in the world, a little in front of the eye."
  (let* ((rot (rotation *player*))
         (pitch (vx rot)) (yaw (vy rot))
         (forward (vec (* (sin yaw) (cos pitch)) (- (sin pitch)) (- (* (cos yaw) (cos pitch)))))
         (right (vec (cos yaw) 0 (sin yaw))))
    (v+ (location *player*) (v* forward 0.5) (v* right (* side 0.22)) (vec 0 -0.28 0))))

(defun ring-point (ceremony angle)
  "A point on the forge's floor ring at ANGLE, or round the rune bed with no forge."
  (let* ((forge (ceremony-forge ceremony))
         (at (if forge (forge-base forge) (v- (ceremony-altar ceremony) (vec 0 1.0 0))))
         (r (if forge (* 0.92 *forge-ring*) 1.2)))
    (vec (+ (vx at) (* r (cos angle))) (+ (vy at) 0.05) (+ (vz at) (* r (sin angle))))))

(defun forging-wake (ceremony time dt)
  "The forge waking: its braziers flaring one after another, its floor ring lighting round, embers
drawn in from it to the rune bed."
  (let* ((forge (ceremony-forge ceremony))
         (k (span-k time *forging-wake*))
         (braziers (and forge (forge-braziers forge)))
         (due (floor (* k (length braziers) 1.15))))
    (when forge
      (setf (forge-wake forge) (float (ease k) 0f0)))
    (loop while (< (ceremony-kindled ceremony) (min due (length braziers)))
          do (let ((brazier (nth (ceremony-kindled ceremony) braziers)))
               (incf (ceremony-kindled ceremony))
               (spray-sparks (location brazier) NIL 14 :ramp :fire :speed '(1.5 3.5) :spread 0.5)
               ;; No crackle of its own: FORGE-WAKE is the braziers flaring, and four on it buried it.
               (spray-sparks (location brazier) NIL 5 :kind :ember :ramp :fire :speed '(0.5 1.2))))
    (when (< 0.1 k 0.98)
      (loop repeat (floor (+ (* 30 dt) (random 1.0)))
            do (draw-mote (ring-point ceremony (random (* 2 pi))) (ceremony-altar ceremony) 0.6 (ceremony-ramp ceremony))))))

(defun enchant-point (ceremony)
  "Where a weapon being enchanted lies: on the rune bed, over the sigil."
  (ceremony-altar ceremony))

(defparameter *gather-reach* '(1.2 2.4) "Metres from the rune bed the spell's light is drawn in from, least and most.")

(defun gather-point (top)
  "A point in the open round TOP, *GATHER-REACH* off and mostly above it, or NIL after a few tries."
  (destructuring-bind (r0 r1) *gather-reach*
    (loop repeat 4
          do (let* ((a (random (* 2 pi)))
                    (b (- (random 1.3) 0.3))
                    (r (+ r0 (random (- r1 r0))))
                    (x (float (+ (vx top) (* r (cos a) (cos b))) 0f0))
                    (y (float (+ (vy top) (* r (sin b))) 0f0))
                    (z (float (+ (vz top) (* r (sin a) (cos b))) 0f0)))
               (unless (solid-at x y z)
                 (return (vec x y z)))))))

(defun forging-gather (ceremony time dt)
  "The spell's light pouring from the hands into the forge, or into the weapon on its rune bed, the view
shaking harder as it does."
  (let ((k (span-k time *forging-gather*))
        (top (if (ceremony-sink ceremony) (enchant-point ceremony) (ceremony-altar ceremony)))
        (forge (ceremony-forge ceremony)))
    (when (< 0.0 k 1.0)
      ;; The spell's light drawn in to the rune bed from the air all round it (the hands give only
      ;; the dust, below): from a point in the open, not in a wall.
      (loop repeat (floor (+ (* 70 dt) (random 1.0)))
            do (let ((from (gather-point top)))
                 (when from (draw-mote from top (+ 0.35 (random 0.2)) (ceremony-ramp ceremony)))))
      ;; Its price: the arcane dust poured from the hands down into the maw, its motes stirring as it feeds.
      (when (and forge (forge-mouth forge))
        (loop repeat (floor (+ (* *forging-dust-rate* (grand-scale ceremony 0.5) dt) (random 1.0)))
              do (draw-mote (v+ (hand-point (if (< (random 1.0) 0.5) -1 1)) (vec 0 -0.1 0))
                            (v+ (forge-mouth forge) (vec (- (random 0.6) 0.3) (- (random 0.2) 0.1) 0))
                            (+ 0.3 (random 0.2)) :ward)))
      (when (< 0.12 (- time (ceremony-shaken ceremony)))
        (setf (ceremony-shaken ceremony) time)
        (kick-camera (* 0.12 (+ 0.5 k) (grand-scale ceremony 0.6)))))
    (when forge
      (setf (forge-feed forge)
            (float (* (ease k) (- 1.0 (ease (span-k time (list (second *forging-gather*) (+ (second *forging-gather*) 0.9))))))
                   0f0)))))

(defun forging-curtain (ceremony time)
  "The curtain round the dais and the pillar over the rune bed: rising through the burn, at their
height at the release, gone by the rune's flight."
  (let* ((rise (span-k time (list (+ *forging-burn-start* 0.2) *forging-release*)))
         (fall (span-k time (list *forging-release* (+ *forging-release* 1.0))))
         (strength (float (* (ease rise) (- 1.0 (ease fall))) 0f0))
         (forge (ceremony-forge ceremony))
         (top (ceremony-altar ceremony))
         (scene (scene +main+)))
    (when (and (< 0.0 rise) (null (ceremony-curtain ceremony)))
      (let ((colors (touch-colors (ceremony-touch ceremony))))
        (setf (ceremony-curtain ceremony)
              (make-instance 'aurora :centre (if forge (vcopy (forge-base forge)) (v- top (vec 0 1.0 0)))
                                     :radius (if forge 1.9 1.2) :colors colors :spin 0.3)
              (ceremony-pillar ceremony)
              (make-instance 'aurora :centre (vcopy top) :radius 0.14 :colors colors :spin 0.8 :twist 0.5))
        (enter (ceremony-curtain ceremony) scene)
        ;; Enchanting has no pillar: the weapon over the rune bed is the light there.
        (unless (ceremony-sink ceremony)
          (enter (ceremony-pillar ceremony) scene))))
    (dolist (aurora (list (ceremony-curtain ceremony) (ceremony-pillar ceremony)))
      (when aurora
        (incf (aurora-clock aurora) 0.016)
        (setf (aurora-strength aurora) strength)))
    (when (ceremony-curtain ceremony)
      (setf (aurora-height (ceremony-curtain ceremony)) (float (+ 0.3 (* 2.2 (ease rise) (grand-scale ceremony 0.6))) 0f0)
            (aurora-height (ceremony-pillar ceremony)) (float (+ 0.5 (* 2.8 (ease rise) (grand-scale ceremony 0.6))) 0f0)))))

(defun forging-lightning (ceremony time)
  "A shock spell's arcs between the braziers and down into the rune bed, through the burn and the release."
  (let ((forge (ceremony-forge ceremony)))
    (when (and forge (eq :shock (ceremony-touch ceremony))
               (< (+ *forging-burn-start* 0.3) time (+ *forging-release* 0.5))
               (< 0.06 (- time (ceremony-bolted ceremony))))
      (setf (ceremony-bolted ceremony) time)
      (let* ((braziers (forge-braziers forge))
             (top (ceremony-altar ceremony)))
        (loop for (a b) on (append braziers (list (first braziers)))
              while b
              when (< (random 1.0) 0.6)
                do (let ((p (location a)) (q (location b)))
                     (bolt-line (vx p) (+ (vy p) 0.15) (vz p) (vx q) (+ (vy q) 0.15) (vz q) 4
                                :roughness 0.18 :width 1.5 :life 0.07 :drop 0.1)))
        (let ((p (location (nth (random (length braziers)) braziers))))
          (bolt-line (vx p) (+ (vy p) 0.15) (vz p) (vx top) (vy top) (vz top) 4 :roughness 0.2 :width 2.0 :life 0.07))))))

(defun forging-burn-touch (ceremony dt)
  "Through the burn, the spell's touch on the forge: blood drawn in for a drain, green motes rising
for a heal, a void's pull for an Absorb."
  (let ((top (ceremony-altar ceremony)))
    (case (ceremony-touch ceremony)
      (:drain (loop repeat (floor (+ (* 40 dt) (random 1.0)))
                    do (draw-mote (ring-point ceremony (random (* 2 pi))) top 0.5 :drain)))
      (:absorb (loop repeat (floor (+ (* 50 dt) (random 1.0)))
                     do (draw-mote (v+ top (vec (- (random 4.0) 2.0) (random 2.0) (- (random 4.0) 2.0))) top 0.35 :glass-blue)))
      (:heal (when (< (random 1.0) (* 30 dt))
               (spray-sparks (ring-point ceremony (random (* 2 pi))) NIL 1 :kind :ember :ramp :wildfire :speed '(0.6 1.4)))))))

(defun forging-release (ceremony)
  "The forge letting the spell's power go: a flash, a kick and a boom, the band of light sweeping
out (FORGING-SWEEP), and the spell's touch burst out of it."
  (let* ((forge (ceremony-forge ceremony))
         (top (ceremony-altar ceremony))
         (touch (ceremony-touch ceremony))
         (ramp (ceremony-ramp ceremony)))
    (setf (released-p ceremony) T
          (restored *player*) :forge
          (restore-flash *player*) *restore-flash-time*)
    (kick-camera (* 0.7 (grand-scale ceremony 0.5)))
    (play-sound :forge-release top *forge-volume*)
    (play-sound :forge-scatter (v+ top (vec 0 *forging-hang* 0)) *forge-volume*)
    (spray-sparks top NIL (round (* 40 (grand-scale ceremony 0.4))) :ramp ramp :speed '(2.0 5.0))
    (when forge
      (dolist (brazier (forge-braziers forge))
        (spray-sparks (location brazier) NIL (if (eq touch :fire) 30 10) :ramp (if (eq touch :fire) :fire ramp)
                      :speed (if (eq touch :fire) '(3.0 6.0) '(1.5 3.5)) :spread 0.4)))
    (case touch
      (:frost (spray-sparks (v+ top (vec 0 1.2 0)) (vec 0 -1 0) 60 :ramp :frost :speed '(1.0 3.0) :spread 1.4)
              (spray-sparks top NIL 25 :kind :grit :ramp :snow-chips :speed '(1.0 3.0)))
      (:ward (loop for i below 24
                   for a = (* 2 pi (/ i 24))
                   do (spray-sparks (v+ top (vec (* 1.4 (cos a)) 0.6 (* 1.4 (sin a)))) (vec (cos a) 0.4 (sin a)) 2
                                    :ramp :glass-gold :speed '(1.0 2.0))))
      (:force (when forge
                (loop for i below 16
                      for a = (* 2 pi (/ i 16))
                      do (let ((p (ring-point ceremony a))) (kick-grit (vx p) (vy p) (vz p) 3))))))))

(defun forging-sweep (ceremony time)
  "The release's band of light sweeping out over the floor and walls, as a nova's does (the lit
shaders' NOVA_SWEEP), a fire spell's scorch or a frost one's rime after it."
  (let ((k (/ (- time *forging-release*) *forging-sweep-time*))
        (touch (ceremony-touch ceremony)))
    (when (<= 0.0 k)
      (destructuring-bind (code colors band ramp)
          (rest (assoc (if (member touch '(:fire :frost :shock :drain)) touch :force) *nova-styles*))
        (declare (ignore colors ramp))
        (let ((forge (ceremony-forge ceremony)))
          (v<- *nova-sweep-centre* (if forge (forge-base forge) (ceremony-altar ceremony))))
        (v<- *nova-sweep-color* (if (eq touch :ward) (first *forging-gold*) band))
        (setf *nova-sweep-style* code
              *nova-sweep-radius* (let ((reach (* *forging-sweep-reach* (grand-scale ceremony 0.5))))
                                    (float (if (< k 1.0) (* reach (- 1.0 (expt (- 1.0 k) 2))) reach) 0f0))
              *nova-sweep-width* (if (< k 1.0) *nova-band-width* 0.0)
              *nova-sweep-trail* (if (member code '(1 2))
                                     (float (max 0.0 (min 1.0 (- 1.0 (/ (- time *forging-release* *forging-sweep-time*)
                                                                          *forging-trail-time*))))
                                            0f0)
                                     0.0))))))

(defun forging-rune (ceremony time dt)
  "The rune: motes gathering into it over the rune bed, then its stone (texel cubes, as an enchanted
weapon's) hanging there upright turning about its upright, then streaking to its key, turning still,
a trail of sparks behind it."
  (let* ((top (ceremony-altar ceremony))
         (hang (v+ top (vec 0 *forging-hang* 0)))
         (spell (ceremony-spell ceremony))
         (ramp (ceremony-ramp ceremony)))
    (when (< (first *forging-condense*) time (second *forging-condense*))
      (loop repeat (floor (+ (* 90 dt) (random 1.0)))
            do (let ((a (random (* 2 pi))) (b (- (random 1.6) 0.8)))
                 (draw-mote (v+ hang (vec (* 0.9 (cos a) (cos b)) (* 0.9 (sin b)) (* 0.9 (sin a) (cos b)))) hang
                            (+ 0.12 (random 0.12)) ramp))))
    (when (and (<= (second *forging-condense*) time) (null (ceremony-rune ceremony)))
      (let ((rune (make-voxel-rune spell)))
        (v<- (voxel-place rune) hang)
        (enter rune (scene +main+))
        (setf (ceremony-rune ceremony) rune)
        (spray-sparks hang NIL 20 :ramp ramp :speed '(0.8 2.0))
        (play-sound :forge-rune hang *forge-volume*)))
    (let ((rune (ceremony-rune ceremony)))
      (when rune
        (let* ((since (- time (second *forging-condense*)))
               (grow (ease (/ since 0.18)))
               (fly (ease (/ (- time *forging-fly-start*) *forging-fly-time*)))
               (loc (voxel-place rune)))
          (multiple-value-bind (target across) (slot-world-point (ceremony-slot ceremony) 0.6)
            (let ((over (v+ hang (vec 0 (* 0.05 (sin (* 3.0 since))) 0))))
              (v<- loc (v+ over (v* (v- target over) fly)))
              (setf (voxel-turn rune) (qfrom-angle +vy+ (float (- (forging-spin time) (vy (rotation *player*))) 0f0))
                    (rim-strength rune) (* *forging-rune-glow* grow)
                    (voxel-size rune) (float (+ (* *forging-rune-scale* grow (- 1.0 fly))
                                                (* (/ (* across 0.8) (voxel-length rune)) fly))
                                             0f0))))
          (when (< 0.0 fly 1.0)
            (spray-sparks (vcopy loc) NIL 2 :ramp ramp :speed '(0.1 0.4))))
        (when (and (not (flashed-p ceremony)) (<= (+ *forging-fly-start* *forging-fly-time*) time))
          (setf (flashed-p ceremony) T)
          (leave rune (container rune))
          (setf *slot-flash* (ceremony-slot ceremony)
                *slot-flash-left* *slot-flash-time*)
          (play-sound :forge-rise NIL *forge-volume*))))))

(defparameter *enchant-lay-time* 0.7 "Seconds the weapon takes from the hands to over the rune bed, from the gather's start.")
(defparameter *enchant-rim* '(0.25 1.6 2.4)
  "Its outline's strength as it is brought down, at the burn's end, and at the release.")
(defparameter *enchant-span* 0.95 "Metres the weapon is long at most over the rune bed: a spear is shrunk to fit.")
(defparameter *enchant-spin* 1.4 "Radians a second the weapon turns about its upright as it hangs.")
(defparameter *enchant-spin-release* 2.5
  "Radians a second more it turns from the release, easing in over a quarter of a second.")

(defun forging-spin (time)
  "The angle the weapon or rune over the rune bed has turned through TIME seconds in: from the
gather's start, faster from the release."
  (let ((since (max 0.0 (- time (first *forging-gather*))))
        (after (max 0.0 (- time *forging-release*))))
    (+ (* *enchant-spin* since)
       (* *enchant-spin-release* (- after (* 0.25 (- 1.0 (exp (- (/ after 0.25))))))))))

(defun forging-weapon (ceremony time dt burn)
  "The weapon being enchanted: brought down out of the hands to hang upright over the rune bed, turning
about its upright from the first, its outline glowing in the spell's colour as the sigil's light rises
into it, blazing at the release; then carried to its key, turning still and shrinking to a slot's size."
  (let* ((sink (ceremony-sink ceremony))
         (spell (ceremony-spell ceremony))
         (ramp (ceremony-ramp ceremony))
         (top (ceremony-altar ceremony))
         (start (first *forging-gather*))
         (hang (v+ top (vec 0 *forging-hang* 0))))
    (when (and (<= start time) (null (ceremony-weapon ceremony)))
      (let ((weapon (make-voxel-weapon sink spell)))
        (enter weapon (scene +main+))
        (setf (ceremony-weapon ceremony) weapon)))
    (let ((weapon (ceremony-weapon ceremony)))
      (when weapon
        (destructuring-bind (laid burnt released) *enchant-rim*
          (let* ((lay (ease (/ (- time start) *enchant-lay-time*)))
                 (fly (ease (/ (- time *forging-fly-start*) *forging-fly-time*)))
                 (length (min *enchant-span* (voxel-length weapon)))
                 (fit (/ length (voxel-length weapon)))
                 (since (max 0.0 (- time start)))
                 ;; Facing the viewer as it comes out of the hands, then turning, faster from the release.
                 (angle (forging-spin time))
                 (loc (voxel-place weapon)))
            ;; Its outline: faint as it comes down, filling through the burn, blazing at the release.
            (setf (rim-strength weapon)
                  (cond ((< time *forging-release*) (+ laid (* (- burnt laid) (max 0.0 (min 1.0 burn)))))
                        (T (max burnt (- released (* 2.0 (- time *forging-release*)))))))
            (multiple-value-bind (target across) (slot-world-point (ceremony-slot ceremony) 0.6)
              (let ((hand (hand-point 1))
                    (over (v+ hang (vec 0 (* 0.04 (sin (* 2.5 since))) 0))))
                (v<- loc (if (< fly 0.0001)
                             (v+ hand (v* (v- over hand) lay))
                             (v+ over (v* (v- target over) fly))))
                (let ((spin (qfrom-angle +vy+ (float (- angle (vy (rotation *player*))) 0f0))))
                  (setf (voxel-turn weapon)
                        ;; The maul's picture lies head down: turned head up about its depth first.
                        (if (third (getf *voxel-weapons* (voxel-name weapon)))
                            (q* (qfrom-angle +vz+ (float pi 0f0)) spin)
                            spin)
                        (voxel-size weapon) (float (+ (* fit (- 1.0 fly)) (* (/ (* across 0.8) (voxel-length weapon)) fly)) 0f0)))))
            ;; The sigil's light rising into it from round the rune bed, up its length.
            (when (and (< 0.0 burn 1.0) (< fly 0.0001))
              (loop repeat (floor (+ (* 45 dt) (random 1.0)))
                    do (let ((a (random (* 2 pi))))
                         (draw-mote (v+ top (vec (* 0.22 (cos a)) 0.02 (* 0.22 (sin a))))
                                    (v+ hang (vec 0 (* length (- (random 0.9) 0.45)) 0))
                                    0.3 ramp))))
            (when (and (released-p ceremony) (< (- time *forging-release*) dt))
              (spray-sparks hang NIL 25 :ramp ramp :speed '(1.0 3.0)))
            (when (< 0.0 fly 1.0)
              (spray-sparks (vcopy loc) NIL 2 :ramp ramp :speed '(0.1 0.4)))
            (when (and (not (flashed-p ceremony)) (<= (+ *forging-fly-start* *forging-fly-time*) time))
              (setf (flashed-p ceremony) T)
              (leave weapon (container weapon))
              (setf *slot-flash* (ceremony-slot ceremony)
                    *slot-flash-left* *slot-flash-time*)
              (play-sound :forge-rise NIL *forge-volume*))))))))

(defun forging-view (ceremony time)
  "The player's view at TIME: tilting to the forge and taking it in, pushing in on it through the
gather and the burn, thrown back out at the release, and turning back at the end."
  (let* ((in (ease (/ time *forging-tilt-time*)))
         (out (ease (/ (- time (- *forging-time* *forging-tilt-time*)) *forging-tilt-time*)))
         (k (* in (- 1.0 out)))
         (start (start-fov ceremony))
         (wide (min start *forging-wide-fov*))
         (push (ease (span-k time (list (first *forging-gather*) *forging-release*))))
         (back (ease (span-k time (list *forging-release* (+ *forging-release* 0.5)))))
         (held (+ (* (- 1.0 push) wide) (* push *forging-push-fov*)))
         (fov (+ (* (- 1.0 back) held) (* back wide)))
         (rot (rotation *player*))
         (camera (camera (scene +main+))))
    (setf (fov camera) (float (+ start (* k (- fov start))) 0f0))
    (setf (vx rot) (float (+ (start-pitch ceremony) (* k (- (look-pitch ceremony) (start-pitch ceremony)))) 0f0)
          (vy rot) (angle-lerp (start-yaw ceremony) (look-yaw ceremony) k))))

(defun forging-tick (ceremony dt)
  (when (ceremony-undo ceremony)
    (return-from forging-tick (unforging-tick ceremony dt)))
  (let* ((player *player*)
         (time (incf (ceremony-time ceremony) dt))
         (burn (/ (- time *forging-burn-start*) *forging-burn-time*))
         (spell (ceremony-spell ceremony)))
    ;; The forge flares with it (forge-altar.lisp), most at the release.
    (setf *forge-flare* (forging-flare time)
          *forge-flare-color* (ceremony-light ceremony)
          ;; The forge's runes ring what hangs over the rune bed (forge-altar.lisp).
          *glyph-ring-time* time
          *glyph-ring-burst* *forging-release*
          *glyph-ring-height* *forging-hang*
          *glyph-ring-ramp* (ceremony-ramp ceremony)
          *glyph-ring-scale* (ceremony-grand ceremony))
    (v<- *glyph-ring-centre* (ceremony-altar ceremony))
    ;; The room goes dark as the forge wakes and comes back as the rune flies; the forge's lamp
    ;; burns brighter as it flares.
    (let ((dark (* (ease (span-k time *forging-wake*))
                   (- 1.0 (ease (span-k time (list *forging-fly-start* (- *forging-time* 0.3))))))))
      (setf *world-light* (float (- 1.0 (* dark (- 1.0 *forging-dark*))) 0f0)))
    (let ((forge (ceremony-forge ceremony)))
      (when (and forge (forge-lamp forge))
        (v<- (color (forge-lamp forge)) (v* *forge-light-color* (+ 1.0 (* *forging-forge-light* *forge-flare*))))))
    (forging-view ceremony time)
    (update-camera-shake player dt)
    (place-camera player)
    ;; The view stepped back, eased in and out with the tilt (PLACE-CAMERA puts it back after).
    (let ((k (* (ease (/ time *forging-tilt-time*))
                (- 1.0 (ease (/ (- time (- *forging-time* *forging-tilt-time*)) *forging-tilt-time*))))))
      (nv+ (location player) (v* (ceremony-pull ceremony) k)))
    (setf (restore-flash player) (max 0.0 (- (restore-flash player) dt)))
    ;; The hands' cast, slowed, through the gather; done, they go back to rest.
    (when (and (null (cast-time player)) (< (first *forging-gather*) time (+ (first *forging-gather*) 0.05)))
      (setf (last-cast player) spell (cast-time player) 0.0)
      (play-sound :forge-gather (ceremony-altar ceremony) *forge-volume*)
      ;; The dust it costs, trickling into the maw.
      (let ((forge (ceremony-forge ceremony)))
        (when (and forge (forge-mouth forge)) (play-sound :forge-dust (forge-mouth forge) *forge-volume*))))
    ;; The runes' whirl, timed to end at the release, rising as the ring spins up.
    (when (passed-p time dt (max 0.05 (- *forging-release* (* *forging-ring-sound* (ceremony-pace ceremony)))))
      (play-sound :forge-ring (v+ (ceremony-altar ceremony) (vec 0 *forging-hang* 0)) *forge-volume*))
    (when (cast-time player)
      (incf (cast-time player) (* dt *forging-cast-rate*))
      (unless (cast-position) (setf (cast-time player) NIL)))
    (forging-wake ceremony time dt)
    (forging-gather ceremony time dt)
    (forging-curtain ceremony time)
    (forging-lightning ceremony time)
    (when (< 0.0 burn 1.2) (forging-burn-touch ceremony dt))
    (when (and (<= *forging-release* time) (not (released-p ceremony)))
      (forging-release ceremony))
    (forging-sweep ceremony time)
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
                                                 (vec 0 0 0) *forging-lamp-radius* :altar T))
        (play-sound :forge-burn (ceremony-altar ceremony) *forge-volume*)))
    (let ((sigil (ceremony-sigil ceremony)))
      (when sigil
        (setf (sigil-progress sigil) (float (min 1.0 burn) 0f0)
              (sigil-fade sigil) (float (max 0.0 (min 1.0 (/ (- time (- *forging-time* *forging-fade-time*))
                                                               *forging-fade-time*)))
                                        0f0))
        ;; The light flares with the burn, at its brightest at the release, and dies with the fade.
        (let* ((strength (* *forging-lamp-peak*
                            (if (< burn 1.0) (ease burn) 1.0)
                            (- 1.0 (sigil-fade sigil))
                            (+ 1.0 (* 0.8 (max 0.0 (- 1.0 (abs (/ (- time *forging-release*) 0.3))))))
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
    (if (ceremony-sink ceremony)
        (forging-weapon ceremony time dt burn)
        (forging-rune ceremony time dt))
    ;; The world is frozen, so the sparks and the lightning are stepped here.
    (when *spark-pool* (step-sparks *spark-pool* (float (min dt 0.05) 0f0)))
    (when (<= *forging-time* time)
      (end-forging))))

;;; Unweaving a rune or disenchanting a weapon (FORGE-DESTROY-AND-SHOW): the same forge, a shorter
;;; moment. The rune's stone or the weapon flies from its key to hang over the rune bed, its sigil
;;; showing burnt in under it, the forge's runes ring it, and it shakes and spits sparks as the forge
;;; flares; then it cracks. A rune crumbles away a column of texels at a time; a weapon's enchantment
;;; is torn out of it in a burst of its light, and the plain weapon flies back to its key. The dust
;;; given back streams from it into the hands.

(defparameter *unweave-time* 3.2 "Seconds the moment takes.")
(defparameter *unweave-arrive* '(0.25 0.85) "When the rune or weapon flies from its key to over the rune bed.")
(defparameter *unweave-crack* 1.9 "When it cracks.")
(defparameter *unweave-crumble* 0.45 "Seconds a rune takes to crumble away.")
(defparameter *unweave-return* '(2.35 2.75) "When a disenchanted weapon flies back to its key.")
(defparameter *unweave-shake* 0.035 "Metres it shakes either way just before it cracks.")
(defparameter *unweave-strain-sound* 0.75 "Seconds the strain (FORGE-STRAIN) lasts: it ends at the crack.")
(defparameter *unweave-dark* 0.5 "How far the room goes dark, against a forging's.")
(defparameter *unweave-dust* '(0.15 0.9 70.0)
  "The dust given back: from how long after the crack, until when, and motes a second.")

(defun unforging-view (ceremony time)
  "The view tilting to the forge, stepped back as for a forging, and turning back at the end."
  (let* ((in (ease (/ time *forging-tilt-time*)))
         (out (ease (/ (- time (- *unweave-time* *forging-tilt-time*)) *forging-tilt-time*)))
         (k (* in (- 1.0 out)))
         (start (start-fov ceremony))
         (wide (min start *forging-wide-fov*))
         (rot (rotation *player*)))
    (setf (fov (camera (scene +main+))) (float (+ start (* k (- wide start))) 0f0))
    (setf (vx rot) (float (+ (start-pitch ceremony) (* k (- (look-pitch ceremony) (start-pitch ceremony)))) 0f0)
          (vy rot) (angle-lerp (start-yaw ceremony) (look-yaw ceremony) k))
    k))

(defun unforging-thing (ceremony)
  "The rune's stone or the weapon being undone, made once."
  (or (ceremony-weapon ceremony)
      (let* ((spell (ceremony-spell ceremony))
             (thing (if (eq (ceremony-undo ceremony) :disenchant)
                        (make-voxel-weapon (ceremony-sink ceremony) spell)
                        (make-voxel-rune spell))))
        (enter thing (scene +main+))
        (setf (ceremony-weapon ceremony) thing))))

(defun unforging-size (ceremony thing)
  "THING's size over its texels' own as it hangs over the rune bed."
  (if (eq (ceremony-undo ceremony) :disenchant)
      (min 1.0 (/ *enchant-span* (voxel-length thing)))
      *forging-rune-scale*))

(defun unforging-crack (ceremony thing)
  "The moment it cracks: a flash, a kick and a boom, and its light or its stone bursting from it."
  (let* ((at (voxel-place thing))
         (ramp (ceremony-ramp ceremony))
         (length (* (voxel-length thing) (voxel-size thing))))
    (setf (released-p ceremony) T
          (restored *player*) :forge
          (restore-flash *player*) (* 0.6 *restore-flash-time*))
    (kick-camera (* 0.5 (grand-scale ceremony 0.5)))
    (play-sound :forge-release at *forge-volume*)
    (play-sound :forge-scatter at *forge-volume*)
    (play-sound (if (eq (ceremony-undo ceremony) :disenchant) :forge-tear :forge-crumble) at *forge-volume*)
    (loop repeat 8
          do (spray-sparks (v+ at (vec 0 (* length (- (random 1.0) 0.5)) 0)) NIL
                           (round (* 6 (grand-scale ceremony 0.5))) :ramp ramp :speed '(1.5 4.0)))
    (if (eq (ceremony-undo ceremony) :disenchant)
        ;; Its enchantment torn out: plain steel from now on.
        (progn (setf (slot-value thing 'spell) NIL)
               (spray-sparks at NIL 12 :kind :ember :ramp ramp :speed '(0.6 1.6)))
        (spray-sparks at NIL 25 :kind :grit :ramp :dust :speed '(1.0 3.0)))))

(defun unforging-tick (ceremony dt)
  (let* ((player *player*)
         (time (incf (ceremony-time ceremony) dt))
         (spell (ceremony-spell ceremony))
         (top (ceremony-altar ceremony))
         (hang (v+ top (vec 0 *forging-hang* 0)))
         (ramp (ceremony-ramp ceremony))
         (disenchant (eq (ceremony-undo ceremony) :disenchant))
         (crack *unweave-crack*)
         (after (- time crack))
         (forge (ceremony-forge ceremony)))
    ;; The forge flares as it strains, most as it cracks, and settles after; the runes ring it.
    (setf *forge-flare* (float (if (< after 0.0)
                                   (ease (span-k time (list 0.2 crack)))
                                   (- 1.0 (ease (/ after 0.9))))
                               0f0)
          *forge-flare-color* (ceremony-light ceremony)
          *glyph-ring-time* time
          *glyph-ring-burst* crack
          *glyph-ring-height* *forging-hang*
          *glyph-ring-ramp* ramp
          *glyph-ring-scale* (ceremony-grand ceremony))
    (v<- *glyph-ring-centre* top)
    (let ((dark (* *unweave-dark*
                   (ease (span-k time (list 0.05 0.6)))
                   (- 1.0 (ease (span-k time (list (+ crack 0.5) (- *unweave-time* 0.2))))))))
      (setf *world-light* (float (- 1.0 (* dark (- 1.0 *forging-dark*))) 0f0)))
    (when (and forge (forge-lamp forge))
      (v<- (color (forge-lamp forge)) (v* *forge-light-color* (+ 1.0 (* *forging-forge-light* *forge-flare*)))))
    (let ((k (unforging-view ceremony time)))
      (update-camera-shake player dt)
      (place-camera player)
      (nv+ (location player) (v* (ceremony-pull ceremony) k)))
    (setf (restore-flash player) (max 0.0 (- (restore-flash player) dt)))
    ;; Its sigil, burnt in under it, fading once it has cracked.
    ;; Its strain builds to the crack (the clip is cut at its height, *UNWEAVE-STRAIN-SOUND*).
    (when (passed-p time dt (- crack *unweave-strain-sound*))
      (play-sound :forge-strain hang *forge-volume*))
    (when (and (<= (second *unweave-arrive*) time) (null (ceremony-sigil ceremony)))
      (let ((sigil (make-forge-sigil spell top (look-yaw ceremony))))
        (setf (sigil-progress sigil) 1.0)
        (enter sigil (scene +main+))
        (setf (ceremony-sigil ceremony) sigil)))
    (let ((sigil (ceremony-sigil ceremony)))
      (when sigil
        (setf (sigil-fade sigil) (float (max 0.0 (min 1.0 (/ after 0.7))) 0f0))))
    ;; The rune or weapon: from its key to over the rune bed, shaking harder, cracking.
    (when (<= (first *unweave-arrive*) time)
      (let* ((thing (unforging-thing ceremony))
             (full (unforging-size ceremony thing))
             (arrive (ease (span-k time *unweave-arrive*)))
             (back (if disenchant (ease (span-k time *unweave-return*)) 0.0))
             (strain (if (< after 0.0) (expt (span-k time (list (second *unweave-arrive*) crack)) 2) 0.0))
             (loc (voxel-place thing)))
        (multiple-value-bind (slot across) (slot-world-point (ceremony-slot ceremony) 0.6)
          (let ((small (/ (* across 0.8) (voxel-length thing)))
                (shake (* *unweave-shake* strain)))
            (cond ((< arrive 1.0)
                   (v<- loc (v+ slot (v* (v- hang slot) arrive))))
                  ((< 0.0 back)
                   (v<- loc (v+ hang (v* (v- slot hang) back))))
                  (T
                   (v<- loc (v+ hang (vec (- (random (* 2 shake)) shake) (- (random (* 2 shake)) shake)
                                          (- (random (* 2 shake)) shake))))))
            (setf (voxel-size thing) (float (+ small (* (- full small) arrive (- 1.0 back))) 0f0)
                  (voxel-turn thing)
                  (let ((spin (qfrom-angle +vy+ (float (- (+ (* 1.6 time) (* 2.5 strain)) (vy (rotation player))) 0f0))))
                    (if (third (getf *voxel-weapons* (voxel-name thing)))
                        (q* (qfrom-angle +vz+ (float pi 0f0)) spin)
                        spin))
                  ;; Its light straining, flickering as it nears the crack; a rune's blazing as it
                  ;; crumbles, a weapon's gone.
                  (rim-strength thing) (float (cond ((< after 0.0) (+ 0.8 (* 1.4 strain) (random (* 0.6 strain))))
                                                    (disenchant 0.0)
                                                    (T (max 0.0 (- 2.4 (* 3.0 after)))))
                                              0f0)
                  (voxel-dissolve thing) (if (and (not disenchant) (<= 0.0 after))
                                             (float (min 1.0 (/ after *unweave-crumble*)) 0f0)
                                             0.0))))
        ;; Sparks spitting off it as it strains.
        (when (< 0.0 strain)
          (loop repeat (floor (+ (* 45 strain dt) (random 1.0)))
                do (spray-sparks (v+ loc (vec 0 (* (voxel-length thing) (voxel-size thing) (- (random 1.0) 0.5)) 0))
                                 NIL 1 :ramp ramp :speed '(0.8 2.5))))
        (when (and (<= 0.0 after) (not (released-p ceremony)))
          (unforging-crack ceremony thing))
        (when (and disenchant (not (flashed-p ceremony)) (<= (second *unweave-return*) time))
          (setf (flashed-p ceremony) T)
          (leave thing (container thing))
          (setf *slot-flash* (ceremony-slot ceremony)
                *slot-flash-left* *slot-flash-time*)
          (play-sound :forge-rise NIL *forge-volume*))))
    ;; The dust given back, streaming from it into the hands.
    (destructuring-bind (from to rate) *unweave-dust*
      (when (< from after to)
        (loop repeat (floor (+ (* rate dt) (random 1.0)))
              do (draw-mote (v+ hang (vec (- (random 0.3) 0.15) (- (random 0.4) 0.2) (- (random 0.3) 0.15)))
                            (hand-point (if (< (random 1.0) 0.5) -1 1)) (+ 0.35 (random 0.2)) :ward))))
    (when *spark-pool* (step-sparks *spark-pool* (float (min dt 0.05) 0f0)))
    (when (<= *unweave-time* time)
      (end-forging))))

(defparameter *forging-rate* 1.0 "How fast the forging plays: below 1 to look at its beats.")

(define-handler (forge-ceremony tick) (dt)
  (when (eq *forging* forge-ceremony)
    (forging-tick forge-ceremony
                  (float (* *forging-rate* (min dt 0.05)
                            (ceremony-pace forge-ceremony))
                         0f0))))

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
      (setf *forging* NIL *forge-flare* 0.0 *world-light* 1.0 *glyph-ring-time* NIL
            *nova-sweep-radius* 0.0 *nova-sweep-trail* 0.0)
      (let ((forge (ceremony-forge ceremony)))
        (when forge
          (setf (forge-wake forge) 0.0 (forge-feed forge) 0.0)
          (when (forge-lamp forge) (v<- (color (forge-lamp forge)) *forge-light-color*))))
      (when *player* (setf (restore-flash *player*) 0.0))
      (let ((sigil (ceremony-sigil ceremony)))
        (when (and sigil (container sigil)) (despawn sigil)))
      (dolist (thing (list (ceremony-curtain ceremony) (ceremony-pillar ceremony) (ceremony-weapon ceremony)
                           (ceremony-rune ceremony)))
        (when (and thing (container thing)) (leave thing (container thing))))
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

(defun forge-destroy-and-show ()
  "The Unweave or Disenchant button: arm it (FORGE-DESTROY) or, armed, destroy the rune or the
weapon's enchantment and show it destroyed."
  (let* ((player *player*)
         (sink *forge-sink*)
         (spell (sink-spell player sink))
         (weapon (weapon-sink-p sink))
         (armed (and spell (eq *forge-armed* sink)))
         (slot (and armed (consp sink) (stack-key player sink))))
    (when (and (forge-destroy player) armed)
      (start-forging spell sink :player player :slot slot :undo (if weapon :disenchant :unweave)))))

(defun preload-forging (scene)
  "Load what the forging moment shows, which only appears mid-game; a new scene has none under way."
  (setf *forging* NIL)
  (preload (make-instance 'forge-sigil) scene)
  ;; Each weapon's and rune's texel cubes, made once and staged with every scene.
  (loop for (name) on *voxel-weapons* by #'cddr
        do (preload (make-instance 'voxel-weapon :name name) scene)))
