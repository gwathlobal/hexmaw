(in-package #:hexmaw)

;;; How the acolyte's firestorm looks once it burns (acolyte.lisp has what it does): a twister of
;;; flame in its middle, the ground scorched and cracked under it, debris going round it. After a
;;; fire tornado the author found, held to the house style: the column is opaque texels of the
;;; palette's fire ramp, cut out rather than see-through; the scorch's cracks are whole texels of
;;; the floor's grid. Here before acolyte.lisp, which only makes these and keeps them up to date.

(defparameter *fire-column-height* 4.5 "Metres the column of fire in its middle rises, or to under the ceiling.")
(defparameter *fire-column-foot* 0.45 "Radius in metres of the column's foot.")
(defparameter *fire-column-mouth* 0.95 "Radius in metres of its body's top, before it flares.")
(defparameter *fire-column-flare* 0.6 "Metres its top flares out past the mouth, in the open.")
(defparameter *fire-column-spread* 1.7
  "Metres more its top spreads into a cloud: along a ceiling that stops it short of its full height,
as flame rolls along a ceiling, or in the open at its full height.")
(defparameter *fire-column-dome* '(0.4 0.9)
  "In the open, metres its cloud's rim curls up and its middle domes over the column: lying flat
with nothing over it, it read as a plate.")
(defparameter *fire-column-grow* 0.5 "Seconds the column takes to rise from the floor as the storm comes down.")
(defparameter *fire-column-texels* 1.0
  "Share of *TEXELS-PER-METRE* its cells are: 1 makes each one texel of the grid, the house's
finest; 0.5 two texels square.")
(defparameter *fire-column-inside-detail* 4.0
  "How many times finer its cells are seen from inside, where the usual ones are hand-sized on screen.")
(defparameter *fire-column-spin* 1.4 "Turns a second its streaks race round it.")
(defparameter *fire-column-streaks* 9.0 "Rows of streaks a metre up it, each climbing one row a turn.")
(defparameter *fire-column-sway* 0.45 "Metres its top sways off its foot as it bends.")
(defparameter *fire-column-ignite* 0.7 "Seconds the fire takes to climb it from the foot as the storm comes down.")
(defparameter *fire-column-colors*
  (mapcar #'nova-hex '("4b1d16" "6b301c" "8c3d24" "bb3a0f" "c76733" "d08b47" "e0a16f" "e6bc82" "fceab6" "f9f9f3"))
  "Its fire's ramp, darkest first, from art/style/palette.txt: rust, brown-orange and peach, the
saturated reds and yellows left out. Each texel of fire is one of these.")
(defparameter *fire-column-smoke-colors*
  (mapcar #'nova-hex '("211b16" "3f3430" "5c5247" "8c6d54" "a4a19a"))
  "Its smoke's ramp, darkest first: warm greys, browner where the fire lights it.")

(defparameter *storm-scorch-char* '(0.32 0.45 0.62)
  "What the scorch multiplies the floor by: the charred middle, the patches in it, the singed rim.")
(defparameter *storm-scorch-cracks* 9 "Cracks running out from the column's foot to the rim.")
(defparameter *storm-scorch-colors*
  (mapcar #'nova-hex '("890b08" "cd1106" "fb6403" "fcb918"))
  "Light the cracks and the rim add over the char, coolest first.")

;; The debris: tools/turn_frames.py's strip of 2 small stones at 64 px a metre, each a quarter turn a
;; frame; STORM-DEBRIS picks the frames.
(define-fx-animation storm-debris "sprites/firestorm/debris" :loop T :size (/ 61 64.0))

(defparameter *storm-debris* 3.0 "Pieces of debris a second caught up into the storm's wind.")
(defparameter *storm-debris-most* 14 "Pieces of debris up at once, at most.")
(defparameter *storm-debris-spin* 1.15
  "How fast a piece goes round, as a share of the column's spin: a little faster, as a vortex's wind
is fastest close to its core. At 2.6 rad/s, slowing further out, it looked becalmed beside the column.")
(defparameter *storm-debris-fling-most* 8.0 "Most m/s a piece is thrown with along its way round.")
(defparameter *storm-debris-rise* '(0.4 0.9) "Least and most m/s a piece climbs while it goes round.")
(defparameter *storm-debris-gap* '(0.6 1.5) "Least and most metres a piece keeps outside the column.")
(defparameter *storm-debris-fling* 3.5 "M/s a piece is thrown out with at the top.")
(defparameter *storm-debris-gravity* 12.0)
(defparameter *storm-debris-stones* 0.35
  "Share of what the storm whirls round that is small stones (the debris strip), bursting into grit;
the rest are fireballs, the acolyte's cinder, bursting where they land. Stones alone looked out of
place, and the strip's wood (planks, a beam end, a brand) had no business in a dungeon.")

;;; The column: the tornado's funnel mesh (FUNNEL-VAO, vortex.lisp) with shaders of its own. Rows
;;; of streaks race round it, each length its own brightness, over a body of orange; it darkens
;;; toward its edges and on its inside, so it reads as round; it bends as it goes, and its top flares
;;; out and frays. Smoke takes it above its fire's line (FIRE): all of it through the telegraph, none
;;; once the fire has climbed it, and all again as it lifts off the floor (LIFT) and dies (SMOKE).
;;; Every texel is a colour of *FIRE-COLUMN-COLORS* or *FIRE-COLUMN-SMOKE-COLORS*, or not drawn
;;; (its wisps, in clumps), and it writes depth like anything solid. From inside only broken streaks
;;; draw, so the player caught in it can still see out.

(define-shader-entity fire-column (renderable listener)
  ((centre :initarg :centre :reader centre :documentation "The storm's centre, shared.")
   (height :initform 0.0 :accessor column-height)
   (spread :initform 0.0 :accessor column-spread :documentation "Metres its top spreads into its cloud.")
   (open :initform 0.0 :accessor column-open
         :documentation "1 with no ceiling over its top, its cloud domed; 0 under one, flat along it.")
   (strength :initform 0.0 :accessor column-strength :documentation "0 (none) to 1 (full).")
   (fire :initform 0.0 :accessor column-fire
         :documentation "Share of its height burning, from the foot up; smoke above (0: all smoke).")
   (lift :initform 0.0 :accessor column-lift
         :documentation "Share of its height gone from the foot, as it lifts off the floor dying.")
   (smoke :initform 0.0 :accessor column-smoke :documentation "How far its fire has turned to smoke, 0 to 1.")
   (room :initform NIL :accessor column-room
         :documentation "The scorch's room radii (four vec4s), which its flare keeps within, or NIL.")
   (clock :initform (random 100.0) :accessor column-clock)))

(defmethod late-rank ((column fire-column)) 0.5)

(defvar *open-room* (list (vec4 100 100 100 100) (vec4 100 100 100 100) (vec4 100 100 100 100) (vec4 100 100 100 100)))

;; It stages what a burning storm makes mid-game, too, so nothing else need preload them.
(defmethod stage :after ((column fire-column) (area staging-area))
  (stage (funnel-vao) area)
  (stage (make-instance 'storm-scorch :centre (vec 0 0 0)) area)
  (let ((debris (gethash 'storm-debris *fx-animations*)))
    (when debris
      (stage (make-instance 'storm-debris :animation debris :centre (vec 0 0 0)) area))))

(define-handler (fire-column tick) (dt)
  (unless (frozen-p)
    (incf (column-clock fire-column) dt)))

(defun column-radius (column y)
  "The column's radius Y metres over its foot, as its vertex shader makes it, bulges left out."
  (let* ((h (max 0.1 (column-height column)))
         (f (max 0.0 (min 1.0 (/ y h))))
         (s (let ((x (max 0.0 (min 1.0 (/ (- f 0.7) 0.3))))) (* x x (- 3 (* 2 x))))))
    (+ *fire-column-foot* (* (- *fire-column-mouth* *fire-column-foot*) (expt f 1.4))
       (* (+ *fire-column-flare* (column-spread column)) s s))))

(defun camera-inside-column-p (column)
  (and *player*
       (let* ((c (centre column))
              (eye (location *player*))
              (r (column-radius column (- (vy eye) (vy c)))))
         (< (+ (expt (- (vx eye) (vx c)) 2) (expt (- (vz eye) (vz c)) 2)) (* r r)))))

(defmethod render ((column fire-column) (program shader-program))
  (when (and (< 0 (column-strength column)) (< 0.1 (column-height column)))
    (setf (uniform program "view_matrix") (view-matrix)
          (uniform program "projection_matrix") (projection-matrix)
          (uniform program "centre") (centre column)
          (uniform program "height") (float (column-height column) 0f0)
          (uniform program "foot") (float *fire-column-foot* 0f0)
          (uniform program "mouth") (float *fire-column-mouth* 0f0)
          (uniform program "flare") (float (+ *fire-column-flare* (column-spread column)) 0f0)
          (uniform program "roll") (float (/ (column-spread column) (max 0.01 *fire-column-spread*)) 0f0)
          (uniform program "dome") (vec2 (* (column-open column) (first *fire-column-dome*))
                                         (* (column-open column) (second *fire-column-dome*)))
          (uniform program "rim_r") (float (+ *fire-column-mouth* *fire-column-flare* (column-spread column)) 0f0)
          (uniform program "strength") (float (column-strength column) 0f0)
          (uniform program "inside") (if (camera-inside-column-p column) 1.0 0.0)
          (uniform program "texels_per_metre") (float (* *texels-per-metre* *fire-column-texels*
                                                          (if (camera-inside-column-p column) *fire-column-inside-detail* 1.0))
                                                       0f0)
          (uniform program "spin") (float *fire-column-spin* 0f0)
          (uniform program "streaks") (float *fire-column-streaks* 0f0)
          (uniform program "sway_reach") (float *fire-column-sway* 0f0)
          (uniform program "fire") (float (column-fire column) 0f0)
          (uniform program "lift") (float (column-lift column) 0f0)
          (uniform program "smoke") (float (column-smoke column) 0f0)
          (uniform program "time") (float (column-clock column) 0f0))
    (loop for color in *fire-column-colors*
          for name in '("c0" "c1" "c2" "c3" "c4" "c5" "c6" "c7" "c8" "c9")
          do (setf (uniform program name) color))
    (loop for color in *fire-column-smoke-colors*
          for name in '("s0" "s1" "s2" "s3" "s4")
          do (setf (uniform program name) color))
    (loop for v in (or (column-room column) *open-room*)
          for name in '("room_a" "room_b" "room_c" "room_d")
          do (setf (uniform program name) v))
    (gl:disable :cull-face)
    (render-array (funnel-vao))
    (gl:enable :cull-face)))

(define-class-shader (fire-column :vertex-shader)
  "layout (location = 0) in vec2 in_ah;
uniform mat4 view_matrix;
uniform mat4 projection_matrix;
uniform vec3 centre;
uniform float height;
uniform float foot;
uniform float mouth;
uniform float flare;
uniform float roll;
uniform vec2 dome;
uniform float time;
uniform float sway_reach;
uniform vec4 room_a;
uniform vec4 room_b;
uniform vec4 room_c;
uniform vec4 room_d;
out vec2 v_ah;
out float v_r;
out float v_facing;

float room_at(int i){
  vec4 v = i < 4 ? room_a : i < 8 ? room_b : i < 12 ? room_c : room_d;
  int k = i - (i / 4) * 4;
  return k == 0 ? v.x : k == 1 ? v.y : k == 2 ? v.z : v.w;
}

void main(){
  float a = in_ah.x * 6.2831853;
  // Under a ceiling the last rows of the mesh fold back in along the ceiling to the middle (CAP,
  // 0 to 1), closing the funnel: open, looking up it showed the ceiling through a hole.
  float fold = 1.0 - 0.08 * roll;
  float y = min(in_ah.y / fold, 1.0);
  float cap = clamp((in_ah.y - fold) / max(1.0 - fold, 0.001), 0.0, 1.0);
  float s = smoothstep(0.7, 1.0, y);
  float r = mix(foot, mouth, pow(y, 1.4)) + flare * s * s;
  // How fast it widens a metre up, for the slope of its wall.
  float dr = ((mouth - foot) * 1.4 * pow(max(y, 0.001), 0.4) + flare * 2.0 * s * 6.0 * (y - 0.7) * (1.0 - (y - 0.7) / 0.3) / 0.09 * step(0.7, y)) / max(height, 0.1);
  // Bulges that climb it, and a sway that grows toward the top: the foot stays put.
  r *= 1.0 + 0.09 * sin(3.0 * a + 9.0 * y - time * 7.0) + 0.04 * sin(5.0 * a - 13.0 * y - time * 5.0);
  // It bends as it goes, a wave running up it: the foot stays put, the top swings furthest.
  vec3 sway = vec3(sin(time * 1.3 + y * 3.6) + 0.4 * sin(time * 2.9 - y * 5.0), 0.0,
                   cos(time * 1.1 + y * 3.1) + 0.4 * cos(time * 2.3 - y * 4.4))
              * sway_reach * (0.25 * y + 0.75 * y * y) / 1.4;
  // Its flare keeps inside the room's walls (the scorch's look round the floor).
  float k = in_ah.x * 16.0;
  int i = int(floor(k));
  float f = k - float(i);
  i = i - (i / 16) * 16;
  r = min(r, max(foot, mix(room_at(i), room_at(i == 15 ? 0 : i + 1), f) - 0.1));
  float rim_r = r;
  r *= 1.0 - cap;
  // Its top rolls out flat into its cloud rather than on up: along a ceiling, or in the open with
  // its rim curling up and its middle domed over the column (DOME, metres), so it has a body.
  float h = mix(y, y < 0.8 ? y : 0.8 + (y - 0.8) * 0.25 + 0.15 * smoothstep(0.8, 0.88, y), roll);
  float rise = dome.x * smoothstep(0.84, 1.0, y) * (1.0 - cap) + mix(dome.x, dome.y, sin(cap * 1.5707963)) * step(0.001, cap);
  // Billows rolling over it, turning with the flame, so its outline is lumpy, not a lampshade's.
  float lumps = 0.5 + 0.3 * sin(5.0 * a - time * 2.2 + cap * 5.0) + 0.2 * sin(9.0 * a + time * 3.1 - cap * 7.0);
  rise += dome.y * 0.55 * lumps * smoothstep(0.85, 1.0, y) * (0.4 + 0.6 * step(0.001, cap));
  vec3 p = centre + sway * (1.0 - 0.7 * roll) + vec3(cos(a) * r, h * height + rise, sin(a) * r);
  vec4 view = view_matrix * vec4(p, 1.0);
  vec3 normal = normalize(mat3(view_matrix) * normalize(mix(vec3(cos(a), -dr, sin(a)), vec3(0.0, -1.0, 0.0), step(0.001, cap))));
  v_facing = dot(normal, normalize(-view.xyz));
  v_r = r;
  // The cap goes on past the top in the fragment's coordinate, by as far as it reaches in metres.
  v_ah = vec2(in_ah.x, y + cap * rim_r / max(height, 0.1));
  gl_Position = projection_matrix * view;
}")

(define-class-shader (fire-column :fragment-shader)
  "in vec2 v_ah;
in float v_r;
in float v_facing;
uniform float strength;
uniform float height;
uniform float inside;
uniform float time;
uniform float texels_per_metre;
uniform float spin;
uniform float streaks;
uniform float fire;
uniform float lift;
uniform float smoke;
uniform float roll;
uniform float rim_r;
uniform vec3 c0;
uniform vec3 c1;
uniform vec3 c2;
uniform vec3 c3;
uniform vec3 c4;
uniform vec3 c5;
uniform vec3 c6;
uniform vec3 c7;
uniform vec3 c8;
uniform vec3 c9;
uniform vec3 s0;
uniform vec3 s1;
uniform vec3 s2;
uniform vec3 s3;
uniform vec3 s4;
out vec4 color;

float hash(float n){ return fract(sin(n * 127.1) * 43758.5453); }

// Smooth noise along the ring, repeating every PERIOD cells, so it meets itself.
float ring_noise(float x, float period){
  float i = floor(x);
  float f = fract(x);
  f = f * f * (3.0 - 2.0 * f);
  return mix(hash(mod(i, period)), hash(mod(i + 1.0, period)), f);
}

// Smooth noise over the column's wall, repeating round it every PERIOD cells.
float wall_noise(vec2 p, float period){
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  float x0 = mod(i.x, period);
  float x1 = mod(i.x + 1.0, period);
  float a = hash(x0 + i.y * 17.31);
  float b = hash(x1 + i.y * 17.31);
  float c = hash(x0 + (i.y + 1.0) * 17.31);
  float d = hash(x1 + (i.y + 1.0) * 17.31);
  return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

vec3 fire_color(int i){
  if (i <= 0) return c0; if (i == 1) return c1; if (i == 2) return c2; if (i == 3) return c3;
  if (i == 4) return c4; if (i == 5) return c5; if (i == 6) return c6; if (i == 7) return c7;
  if (i == 8) return c8; return c9;
}

vec3 smoke_color(int i){
  if (i <= 0) return s0; if (i == 1) return s1; if (i == 2) return s2; if (i == 3) return s3; return s4;
}

void main(){
  // Whole cells of the grid round it, as wide as it is here, and up it.
  float cols = max(24.0, 8.0 * floor(6.2831853 * v_r * texels_per_metre / 8.0));
  float rows = max(8.0, floor(height * texels_per_metre));
  float ci = floor(v_ah.x * cols);
  float cj = floor(v_ah.y * rows);
  float u = (ci + 0.5) / cols;
  float y = (cj + 0.5) / rows;
  float m = y * height;
  float still = hash(ci * 3.7 + cj * 17.3);
  // Going round it fast: rows of streaks race round it and climb one row a turn. Each row is
  // broken into lengths, each a streak of its own brightness that changes a couple of times a
  // second, brightest along its middle and tapering to its ends, over a body of orange.
  // It turns the way its debris, flames and sparks go round: from +X toward +Z, angle growing.
  float turn = u - time * spin;
  float s = m * streaks + turn;
  float k = floor(s);
  float f = fract(s);
  // Where along the one helical streak this is: rows are its successive turns, so K - TURN runs on
  // unbroken round the seam (giving each row lengths of its own showed a seam down the column).
  float q = k - turn;
  float along = q * 3.0 + 0.6 * sin(q * 1.7);
  float piece = floor(along);
  float shade = hash(piece * 1.13 + floor(time * 2.0 + hash(piece + 0.3) * 2.0) * 0.71);
  float taper = sin(3.1415927 * fract(along)) * (1.0 - abs(f - 0.5) * 2.0);
  float glow = shade * taper;
  float streak = step(0.3, glow);
  float between = 0.0;
  float blob = ring_noise(turn * 3.0 + m * 0.7 - time * 0.9, 3.0);
  float edge = clamp(abs(v_facing), 0.0, 1.0);
  float heat = 3.7 + 1.3 * blob + 5.5 * glow + 0.6 * (1.0 - y) - 2.3 * (1.0 - edge);
  if (!gl_FrontFacing) heat -= 1.5;
  // Its top breaks up into billows that rise off it and come apart: blobs of noise over its wall
  // climbing faster than it turns, so nothing at the top stands still or runs straight up.
  // In the open, smaller tongues licking up faster break the billows' edges.
  float billow = 0.6 * wall_noise(vec2(turn * 9.0, (m - time * 1.6) * 2.2), 9.0)
               + 0.4 * wall_noise(vec2(turn * 23.0, (m - time * 2.8) * 4.5), 23.0);
  float top = smoothstep(0.6, 1.0, y);
  if (billow < 1.05 * top * (1.0 - roll)) discard;
  // Under a ceiling its top flares out along the ceiling into a wide whirling sheet, the funnel
  // of the reference opening into its cloud: fire into the flare, smoke as it spreads (HAZE), and
  // only its outermost rim fading away, in four steps the billows move. A separate disc under the
  // ceiling, seen through a column that faded before it, looked wrong.
  // On the cap (past the top) it goes by distance instead: fire over the column, the fire's own top,
  // and smoke further out (smoke all over it read as a dark hole in the funnel).
  float spread_out = mix(smoothstep(0.8, 0.95, y), smoothstep(0.3 * rim_r, 0.75 * rim_r, v_r), step(1.0, y));
  float haze = roll * clamp(spread_out + 0.4 * (0.5 - billow), 0.0, 1.0);
  // Its sheet fades over its outer half, by distance from the middle, ragged with the billows.
  float rim = roll * smoothstep(0.75, 0.9, y)
              * clamp(1.4 * smoothstep(0.45 * rim_r, rim_r, v_r) + 1.1 * (0.5 - billow) - 0.1, 0.0, 1.0);
  // Its sheet thins with the storm as it forms and dies by this fade too, never by holes.
  float sheet = roll * smoothstep(0.74, 0.84, y);
  float fade = 1.0 - floor(max(rim, sheet * (1.0 - strength) * 1.5) * 4.0 + 0.5) / 4.0;
  if (fade < 0.01) discard;
  // A ragged foot as it lifts off the floor.
  if (y < lift * (1.0 + 0.15 * ring_noise(u * 12.0 - time * 1.7, 12.0))) discard;
  // Wispy in clumps of cells that go round with the flame and rise: its edges and all of it as it
  // fades. Clumps, never a scatter of single cells, which read as noise.
  float clump = wall_noise(vec2(turn * 10.0, m * 3.0 - time * 0.8), 10.0);
  float thin = 0.75 * (1.0 - smoothstep(0.15, 0.45, edge)) + (1.0 - strength);
  // Not on its sheet under a ceiling, which the fade thins: holes there showed the ceiling.
  if (clump < thin * (1.0 - sheet)) discard;
  // Where it is smoke: above the fire's line (ragged), or all of it as it dies.
  float line = fire * height * (1.0 + 0.2 * (ring_noise(u * 9.0 + time * 1.2, 9.0) - 0.5)) + 0.01;
  float smoky = clamp((m - line) / 0.6, 0.0, 1.0) + smoke + 0.35 * smoothstep(0.75, 1.0, y) + 1.2 * haze;
  float puff = wall_noise(vec2(turn * 6.0 + 0.5, m * 2.5 - time * 0.9), 6.0);
  bool is_smoke = puff < smoky;
  // Smoke is thinner than flame: more of its cells let the view through.
  if (is_smoke && clump < 0.35 * (1.0 - sheet)) discard;
  // From inside, only broken streaks, so the player caught in it can see out.
  if (0.5 < inside && (streak < 0.5 || still < 0.5 || is_smoke)) discard;
  if (is_smoke){
    // Lit from below by the fire, browner near it.
    float lit = clamp(1.0 - (m - line) / 1.5, 0.0, 1.0) * (1.0 - smoke);
    // Its sheet under the ceiling is lit by the fire under it, fading toward its rim: unlit, its
    // darkest smoke against the dark ceiling read as holes.
    lit = max(lit, sheet * (1.0 - 0.6 * smoothstep(0.4 * rim_r, rim_r, v_r)) * (1.0 - 0.7 * smoke));
    // Rolling: lumps of its own over the wall, rising, so it is never one flat grey.
    float roil = wall_noise(vec2(turn * 14.0, m * 5.0 - time * 1.4), 14.0);
    color = vec4(smoke_color(int(floor(-0.4 + 1.2 * blob + 2.2 * roil + 1.3 * lit + 1.2 * streak
                                       - 1.0 * (1.0 - edge)))), fade);
  } else {
    // Toward its smoke the fire burns down to rust first, so flame never meets grey.
    color = vec4(fire_color(int(floor(heat - 2.0 * clamp(smoky, 0.0, 1.0)))), fade);
  }
}")

;;; The scorch: the storm's floor, burnt. A disc of the storm's radius on the floor under its
;;; centre (the funnel mesh again, laid flat), drawn twice: first multiplying the floor by its
;;; char, then adding the light of cracks running out from the column's foot, glowing and
;;; flickering in steps, and a bright ring of texels on the rim, which is where the storm burns.
;;; It is cut to the room: ROOM holds the metres to the nearest solid in 16 directions round its
;;; centre, looked for every tick (FIT-SCORCH), so it never shows through a wall.

(defparameter *scorch-directions* 16)
(defparameter *scorch-probe-step* 0.25 "Metres between the looks for a wall round the scorch.")
(defparameter *scorch-probe-height* 0.6 "Metres over the storm's floor it looks for walls.")

(define-shader-entity storm-scorch (renderable listener)
  ((centre :initarg :centre :reader centre :documentation "The storm's centre, shared.")
   (radius :initarg :radius :initform 2.5 :accessor scorch-radius)
   (strength :initform 0.0 :accessor scorch-strength :documentation "0 (none) to 1 (full).")
   (clock :initform (random 100.0) :accessor scorch-clock)
   (room :initform (make-array 16 :element-type 'single-float :initial-element 2.5) :reader scorch-room)
   (room-uniforms :initform (list (vec4 0 0 0 0) (vec4 0 0 0 0) (vec4 0 0 0 0) (vec4 0 0 0 0))
                  :reader scorch-room-uniforms)))

;; Before the column and the flames, so they stand on it.
(defmethod late-rank ((scorch storm-scorch)) 0.45)

(defmethod stage :after ((scorch storm-scorch) (area staging-area))
  (stage (funnel-vao) area))

(defun fit-scorch (scorch)
  "Find how far SCORCH reaches before a wall in each of its directions, just over the floor."
  (let* ((c (centre scorch))
         ;; Over a lava pit's rim and a step: at 0.3 m, down in a pit, the rim all round was the
         ;; room, and the column's top, kept inside it too, ran into the ceiling unflared.
         (x0 (vx c)) (y (+ (vy c) *scorch-probe-height*)) (z0 (vz c))
         (radius (float (scorch-radius scorch) 0f0))
         (step (float *scorch-probe-step* 0f0))
         (room (scorch-room scorch)))
    (declare (type single-float x0 y z0 radius step))
    (dotimes (i 16)
      (let* ((a (* i (/ (* 2 pi) 16)))
             (dx (float (cos a) 0f0))
             (dz (float (sin a) 0f0))
             (reach radius))
        (declare (type single-float dx dz reach))
        (loop for r of-type single-float from step to (+ radius step) by step
              when (solid-at (+ x0 (* r dx)) y (+ z0 (* r dz)))
                do (setf reach (max 0.0 (- r step))) (return))
        (setf (aref room i) reach)))
    (loop for v in (scorch-room-uniforms scorch)
          for i from 0 by 4
          do (setf (vx v) (aref room i) (vy v) (aref room (+ i 1)) (vz v) (aref room (+ i 2)) (vw v) (aref room (+ i 3))))))

(define-handler (storm-scorch tick) (dt)
  (unless (frozen-p)
    (incf (scorch-clock storm-scorch) dt))
  (when (< 0 (scorch-strength storm-scorch))
    (fit-scorch storm-scorch)))

(defmethod render ((scorch storm-scorch) (program shader-program))
  (when (< 0 (scorch-strength scorch))
    (destructuring-bind (ra rb rc rd) (scorch-room-uniforms scorch)
      (setf (uniform program "room_a") ra (uniform program "room_b") rb
            (uniform program "room_c") rc (uniform program "room_d") rd))
    (destructuring-bind (char patchy singe) *storm-scorch-char*
      (setf (uniform program "char_shade") (float char 0f0)
            (uniform program "patchy") (float patchy 0f0)
            (uniform program "singe") (float singe 0f0)))
    (loop for color in *storm-scorch-colors*
          for name in '("g0" "g1" "g2" "g3")
          do (setf (uniform program name) color))
    (setf (uniform program "view_matrix") (view-matrix)
          (uniform program "projection_matrix") (projection-matrix)
          (uniform program "centre") (centre scorch)
          (uniform program "radius") (float (scorch-radius scorch) 0f0)
          (uniform program "foot") (float *fire-column-foot* 0f0)
          (uniform program "cracks") (float *storm-scorch-cracks* 0f0)
          (uniform program "strength") (float (min 1.0 (scorch-strength scorch)) 0f0)
          (uniform program "texels_per_metre") *texels-per-metre*
          (uniform program "time") (float (scorch-clock scorch) 0f0))
    (gl:disable :cull-face)
    (gl:depth-mask NIL)
    ;; The char darkens the floor; then the cracks' light is added over it.
    (setf (uniform program "glow") 0.0)
    (gl:blend-func :zero :src-color)
    (render-array (funnel-vao))
    (setf (uniform program "glow") 1.0)
    (gl:blend-func :one :one)
    (render-array (funnel-vao))
    (gl:blend-func :src-alpha :one-minus-src-alpha)
    (gl:depth-mask T)
    (gl:enable :cull-face)))

(define-class-shader (storm-scorch :vertex-shader)
  "layout (location = 0) in vec2 in_ah;
uniform mat4 view_matrix;
uniform mat4 projection_matrix;
uniform vec3 centre;
uniform float radius;
uniform vec4 room_a;
uniform vec4 room_b;
uniform vec4 room_c;
uniform vec4 room_d;
out vec2 v_xz;
out float v_room;

float room_at(int i){
  vec4 v = i < 4 ? room_a : i < 8 ? room_b : i < 12 ? room_c : room_d;
  int k = i - (i / 4) * 4;
  return k == 0 ? v.x : k == 1 ? v.y : k == 2 ? v.z : v.w;
}

void main(){
  float a = in_ah.x * 6.2831853;
  float k = in_ah.x * 16.0;
  int i = int(floor(k));
  float f = k - float(i);
  i = i - (i / 16) * 16;
  float room = min(radius, mix(room_at(i), room_at(i == 15 ? 0 : i + 1), f));
  // Out to the room's edge: one ring more than the mesh has, so the rim is reached.
  float r = min(in_ah.y * 16.0 / 15.0, 1.0) * room;
  vec3 p = centre + vec3(cos(a) * r, 0.015, sin(a) * r);
  v_xz = p.xz - centre.xz;
  v_room = room;
  gl_Position = projection_matrix * (view_matrix * vec4(p, 1.0));
}")

(define-class-shader (storm-scorch :fragment-shader)
  "in vec2 v_xz;
in float v_room;
uniform vec3 centre;
uniform float radius;
uniform float foot;
uniform float cracks;
uniform float strength;
uniform float texels_per_metre;
uniform float time;
uniform float glow;
// Not char: NVIDIA's GLSL compiler takes it for a reserved word and refuses the shader.
uniform float char_shade;
uniform float patchy;
uniform float singe;
uniform vec3 g0;
uniform vec3 g1;
uniform vec3 g2;
uniform vec3 g3;
out vec4 color;

float hash2(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void main(){
  // Whole texels of the floor's own grid: the world's, not the disc's.
  vec2 world = centre.xz + v_xz;
  vec2 cell = floor(world * texels_per_metre);
  vec2 at = (cell + 0.5) / texels_per_metre - centre.xz;
  float r = length(at);
  float a = atan(at.y, at.x);
  float texel = 1.0 / texels_per_metre;
  float noise = hash2(cell);
  // A ragged edge, a texel or two in from the rim.
  float edge = radius - texel * floor(2.0 * hash2(floor(cell / 3.0)));
  if (r > edge) discard;
  if (glow < 0.5){
    // Char: darkest in the middle, patchy, singed at the rim; it comes and goes with the storm.
    float k = mix(char_shade, patchy, step(hash2(floor(cell / 4.0)), 0.3));
    if (r > radius - 6.0 * texel) k = singe;
    if (noise < 0.12) k = mix(k, 1.0, 0.4);
    k = mix(1.0, k, strength);
    color = vec4(vec3(k), 1.0);
    return;
  }
  // The rim: a ring of texels burning where the storm ends.
  float heat = 0.0;
  if (radius - r < 1.5 * texel) heat = 2.0 + step(0.6, noise);
  // The cracks: CRACKS lines out from the foot, each wandering, a texel or two wide, thinning
  // toward the rim, their glow running outward in waves.
  for (float j = 0.0; j < 16.0; j += 1.0){
    if (j >= cracks) break;
    float base = (j + 0.5 * fract(sin(j * 12.9898) * 43758.5)) * 6.2831853 / cracks;
    float wander = 0.35 * sin(r * 2.1 + j * 1.7) + 0.15 * sin(r * 5.3 + j * 3.1);
    float da = mod(a - base - wander + 3.14159265, 6.2831853) - 3.14159265;
    float across = abs(da) * r;
    float width = texel * mix(2.6, 1.0, r / radius);
    if (r > foot && across < width){
      float wave = 0.5 + 0.5 * sin(r * 3.0 - time * 5.0 + j * 2.3);
      heat = max(heat, 1.6 + 2.4 * floor(wave * 2.0 + 0.5) / 2.0 - 1.2 * r / radius + 0.6 * step(across, 0.5 * width));
    }
  }
  // Embers in a ring round the column's foot.
  if (r > foot * 0.8 && r < foot + 0.35 && noise < 0.35)
    heat = max(heat, 1.0 + 2.0 * step(0.5, fract(noise * 7.0 + time * 1.3)));
  heat *= strength;
  if (heat < 0.5) discard;
  int i = int(clamp(floor(heat), 0.0, 3.0));
  vec3 c = i == 0 ? g0 : i == 1 ? g1 : i == 2 ? g2 : g3;
  color = vec4(c, 1.0);
}")

;;; The debris: stones the storm's wind has caught up (no timber: a dungeon has none), going round the
;;; column on a rising helix, each a quarter turn a frame, and thrown out at its top to fall and
;;; burst into grit. Drawn fire-lit (FX-SPRITE: fullbright, facing the camera). Only a look; a
;;; save leaves them out, as the flames.

(define-shader-entity storm-debris (fx-sprite)
  ((centre :initarg :centre :reader centre :documentation "The storm's centre, shared.")
   (column :initarg :column :initform NIL :reader debris-column)
   (angle :initarg :angle :initform 0.0 :accessor debris-angle)
   (gap :initarg :gap :initform 0.5 :reader debris-gap :documentation "Metres outside the column it keeps.")
   (rise :initarg :rise :initform 0.6 :reader debris-rise)
   (lift :initarg :lift :initform 0.3 :accessor debris-lift :documentation "Metres over the storm's floor.")
   (top :initarg :top :initform 3.0 :reader debris-top :documentation "Metres up where it is thrown out.")
   (flight :initform NIL :accessor debris-flight :documentation "Its velocity once thrown out, or NIL.")
   (stone :initarg :stone :initform NIL :reader debris-stone-p :documentation "A stone, else a fireball.")
   (floor-y :initform 0.0 :accessor debris-floor)))

(defun storm-debris-frame (debris)
  "Which frame DEBRIS shows: its own piece (a strip holds pieces of 4 quarter turns each), turning."
  (let* ((atlas (animation-atlas (sprite-animation debris)))
         (pieces (max 1 (floor (getf atlas :frames) 4)))
         (piece (mod (sxhash debris) pieces)))
    (+ (* 4 piece) (mod (floor (* (age debris) 8.0)) 4))))

(defun debris-burst (debris x y z)
  "DEBRIS ends at X Y Z: a fireball bursts there, a stone breaks into grit."
  (if (not (debris-stone-p debris))
      (let ((at (vec x y z)))
        (spawn-fx 'bolt-burst at (container debris))
        (spray-sparks at NIL 4 :ramp :lava))
      (kick-grit x y z 5))
  (despawn debris))

(define-handler (storm-debris tick :after) (dt)
  ;; A fireball plays its own loop; a stone tumbles a quarter turn a frame.
  (when (debris-stone-p storm-debris)
    (let ((atlas (animation-atlas (sprite-animation storm-debris))))
      (strip-uv (frame-uv storm-debris) atlas (storm-debris-frame storm-debris) (getf atlas :frames))))
  (unless (frozen-p)
    (let ((loc (location storm-debris))
          (flight (debris-flight storm-debris)))
      (cond (flight
             (decf (vy flight) (* *storm-debris-gravity* dt))
             (incf (vx loc) (* (vx flight) dt))
             (incf (vy loc) (* (vy flight) dt))
             (incf (vz loc) (* (vz flight) dt))
             (when (or (<= (vy loc) (+ (debris-floor storm-debris) 0.1)) (solid-at (vx loc) (vy loc) (vz loc)))
               (debris-burst storm-debris (vx loc) (max (vy loc) (+ (debris-floor storm-debris) 0.2)) (vz loc))))
            (T
             (let* ((c (centre storm-debris))
                    (column (debris-column storm-debris))
                    (lift (incf (debris-lift storm-debris) (* (debris-rise storm-debris) dt)))
                    (r (+ (if column (column-radius column lift) *fire-column-mouth*) (debris-gap storm-debris)))
                    (spin (float (* 2 pi *fire-column-spin* *storm-debris-spin*) 0f0))
                    (a (incf (debris-angle storm-debris) (* spin dt))))
               (setf (vx loc) (+ (vx c) (* r (cos a)))
                     (vy loc) (+ (vy c) lift)
                     (vz loc) (+ (vz c) (* r (sin a))))
               (cond ((solid-at (vx loc) (vy loc) (vz loc))
                      (debris-burst storm-debris (vx loc) (vy loc) (vz loc)))
                     ((or (< (debris-top storm-debris) lift)
                          (and column (< (- (column-height column) 0.3) lift))
                          ;; Its wind dies with the column: whatever it holds falls.
                          (and column (or (null (container column)) (< (column-strength column) 0.6))))
                      ;; Thrown out along its way round, and out from the middle.
                      (let ((speed (min (* spin r) *storm-debris-fling-most*)))
                        (setf (debris-floor storm-debris) (vy c)
                              (debris-flight storm-debris)
                              (vec (- (* (cos a) *storm-debris-fling*) (* speed (sin a)))
                                   0.5
                                   (+ (* (sin a) *storm-debris-fling*) (* speed (cos a))))))))))))))

(defun debris-count (container)
  "Pieces of debris in CONTAINER now. Asked a few times a second, while a storm burns."
  (let ((n 0))
    (for:for ((entity over container))
      (when (typep entity 'storm-debris) (incf n)))
    n))

(defun throw-up-debris (column container)
  "Catch a piece of debris up into the wind round COLUMN, from the floor by its foot."
  (let* ((stone (< (random 1.0) *storm-debris-stones*))
         (animation (if stone
                        (gethash 'storm-debris *fx-animations*)
                        (find-fx-animation 'cinder-flight))))
    (when (and animation (< (debris-count container) *storm-debris-most*))
      (let* ((c (centre column))
             (a (random (float (* 2 pi) 0f0)))
             (gap (range-random *storm-debris-gap*))
             (r (+ *fire-column-foot* gap))
             (x (+ (vx c) (* r (cos a))))
             (z (+ (vz c) (* r (sin a)))))
        (unless (solid-at x (+ (vy c) 0.3) z)
          (enter (make-instance 'storm-debris :animation animation :centre c :column column :stone stone
                                              :angle a :gap gap :rise (range-random *storm-debris-rise*)
                                              :lift 0.2
                                              :top (* (column-height column) (+ 0.5 (random 0.45)))
                                              :location (vec x (+ (vy c) 0.2) z))
                 container))))))
