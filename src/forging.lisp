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
      ;; Flat on the stone: the quad faces +Z, so turn it to face up, then about +Y with the viewer.
      (let ((flat (qfrom-angle +vx+ (float (- (/ pi 2)) 0f0))))
        (setf (orientation sigil) (nq* (qfrom-angle +vy+ (float (- yaw) 0f0)) flat)))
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

;;; The rune rising out of it: its pickup's picture, turned to the camera.

(define-shader-entity forge-rune (fx-sprite) ())

;; Placed by the ceremony; it only turns to the camera and plays its loop.
(define-handler (forge-rune tick) (dt)
  (incf (age forge-rune) dt)
  (let* ((animation (sprite-animation forge-rune))
         (atlas (animation-atlas animation))
         (count (getf atlas :frames)))
    (strip-uv (frame-uv forge-rune) atlas (mod (floor (* (age forge-rune) (animation-fps animation))) count) count))
  (let ((camera (camera (scene +main+))))
    (when (typep camera 'fps-camera)
      (face-camera forge-rune camera))))

;;; A weapon being enchanted: its pickup's picture (the shield, which has none, its icon), its outline
;;; glowing in the spell's colour as the loot's does (RIM-GLOW, monster.lisp).

(define-shader-entity forge-weapon (rim-glow fx-sprite)
  ((spell :initarg :spell :reader enchanting-spell)
   (frame :initarg :frame :initform NIL :reader still-frame :documentation "A frame it shows still, or NIL to play its strip.")
   (strength :initform 0.0 :accessor rim-strength :documentation "How strongly it glows: 0 to about 2.4.")
   (shade :initform (vec 1 1 1) :reader weapon-shade :documentation "Its whole picture, brightened toward the spell's colour.")))

(defmethod rim-width ((weapon forge-weapon)) 2)
(defmethod rim-shade ((weapon forge-weapon)) (weapon-shade weapon))

(defparameter *enchant-shade* 0.45 "How far a weapon being enchanted brightens toward its spell's colour at full glow.")

;; Placed by the ceremony: lying on the lip, then turned to the camera as it lifts.
(define-handler (forge-weapon tick) (dt)
  (incf (age forge-weapon) dt)
  (let* ((animation (sprite-animation forge-weapon))
         (atlas (animation-atlas animation))
         (count (getf atlas :frames)))
    (strip-uv (frame-uv forge-weapon) atlas
              (or (still-frame forge-weapon) (mod (floor (* (age forge-weapon) (animation-fps animation))) count))
              count))
  (let ((glow (glow forge-weapon))
        (shade (weapon-shade forge-weapon))
        (k (* *enchant-shade* (min 1.0 (rim-strength forge-weapon)))))
    (spell-tint (enchanting-spell forge-weapon) glow 1.0)
    (setf (vw glow) (float (min 1.0 (rim-strength forge-weapon)) 0f0)
          (vx shade) (float (+ 1.0 (* k (vx glow))) 0f0)
          (vy shade) (float (+ 1.0 (* k (vy glow))) 0f0)
          (vz shade) (float (+ 1.0 (* k (vz glow))) 0f0))))

(defmethod faces-camera-p ((weapon forge-weapon)) NIL)

(defparameter *forging-icon-size* (/ 20 48.0) "Metres across the shield's icon laid on the lip: as the sigil's.")

(defun make-forge-weapon (sink spell at)
  "The picture of SINK's weapon being enchanted with SPELL, at AT."
  (let ((weapon (if (guard-sink-p sink)
                    (make-instance 'forge-weapon :animation (find-fx-animation 'weapon-icons) :spell spell
                                                 :frame (getf *spell-icons* :ward) :location (vcopy at))
                    (make-instance 'forge-weapon :animation (find-fx-animation (weapon-loot-strip (find-weapon (sink-weapon sink))))
                                                 :spell spell :location (vcopy at)))))
    (when (guard-sink-p sink)
      (setf (scaling weapon) (vec *forging-icon-size* *forging-icon-size* 1.0)))
    weapon))

(defun lay-flat (weapon right)
  "Lay WEAPON's picture flat, face up, its length (the picture's up) along RIGHT."
  (let ((across (qfrom-angle +vz+ (float (- (/ pi 2)) 0f0)))
        (flat (qfrom-angle +vx+ (float (- (/ pi 2)) 0f0)))
        (turn (qfrom-angle +vy+ (float (atan (- (vz right)) (vx right)) 0f0))))
    ;; Q* turns by its first quaternion first: across, then flat, then about +Y.
    (setf (orientation weapon) (q* across (q* flat turn)))))

(defun rune-animation (spell)
  (find-fx-animation (getf *loot-rune-animations* (spell-look spell) 'loot-rune-arcane)))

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
   (weapon-lamp :initform NIL :accessor weapon-lamp :documentation "The spell's light on it, while it lies on the lip.")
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
   (flashed :initform NIL :accessor flashed-p)))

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

(defun start-forging (spell sink &optional (player *player*))
  "Show SPELL, just made at the forge for SINK (a rune's stack or a weapon), being forged."
  (when (and player (eq *game-state* :forge) (null *forging*))
    (let* ((altar (forging-altar player))
           (key (and (consp sink) (stack-key player sink)))
           (look (if (spell-effects spell) (effect-mark-key (first (spell-effects spell))) :fire))
           (light (fourth (assoc (spell-look spell) *spell-looks*))))
      (place-camera player)
      ;; Stepping back and looking a little over the rune bed, so the rings and braziers are in view.
      (multiple-value-bind (pitch yaw) (view-angles (v+ (location player) (forging-pull-offset player altar))
                                                    (v+ altar (vec 0 0.1 0)))
        (let ((ceremony (make-instance 'forge-ceremony
                                       :spell spell :slot key :altar altar
                                       :forge (nearest-forge altar) :touch (forging-touch spell)
                                       :pull (forging-pull-offset player altar)
                                       :sink (and (weapon-sink-p sink) sink)
                                       :pitch (vx (rotation player)) :yaw (vy (rotation player))
                                       :fov (fov (camera (scene +main+)))
                                       :look-pitch pitch :look-yaw yaw
                                       :light (if light (apply #'vec light) (vec 1 0.8 0.4))
                                       :ramp (getf *forging-ramps* look :fire))))
          ;; The hands cast it in the gather (FORGING-TICK runs their clock).
          (setf *forging* ceremony
                *game-state* :forging)
          (enter ceremony (scene +main+))
          (play-sound :forge-wake altar)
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
               (spray-sparks (location brazier) NIL 5 :kind :ember :ramp :fire :speed '(0.5 1.2))
               (play-sound :torch-kindle (location brazier))))
    (when (< 0.1 k 0.98)
      (loop repeat (floor (+ (* 30 dt) (random 1.0)))
            do (draw-mote (ring-point ceremony (random (* 2 pi))) (ceremony-altar ceremony) 0.6 (ceremony-ramp ceremony))))))

(defun enchant-point (ceremony)
  "Where a weapon being enchanted lies: on the forge's lip, or with no forge just under the sigil."
  (let ((forge (ceremony-forge ceremony)))
    (if forge (forge-lip forge) (v- (ceremony-altar ceremony) (vec 0 0.3 0)))))

(defun forging-gather (ceremony time dt)
  "The spell's light pouring from the hands into the forge, or into the weapon on its lip, the view
shaking harder as it does."
  (let ((k (span-k time *forging-gather*))
        (top (if (ceremony-sink ceremony) (enchant-point ceremony) (ceremony-altar ceremony))))
    (when (< 0.0 k 1.0)
      (loop repeat (floor (+ (* 70 dt) (random 1.0)))
            do (draw-mote (hand-point (if (< (random 1.0) 0.5) -1 1)) top (+ 0.25 (random 0.15)) (ceremony-ramp ceremony)))
      (when (< 0.12 (- time (ceremony-shaken ceremony)))
        (setf (ceremony-shaken ceremony) time)
        (kick-camera (* 0.12 (+ 0.5 k)))))))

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
        (enter (ceremony-pillar ceremony) scene)))
    (dolist (aurora (list (ceremony-curtain ceremony) (ceremony-pillar ceremony)))
      (when aurora
        (incf (aurora-clock aurora) 0.016)
        (setf (aurora-strength aurora) strength)))
    (when (ceremony-curtain ceremony)
      (setf (aurora-height (ceremony-curtain ceremony)) (float (+ 0.3 (* 2.2 (ease rise))) 0f0)
            (aurora-height (ceremony-pillar ceremony)) (float (+ 0.5 (* 2.8 (ease rise))) 0f0)))))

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
    (kick-camera 0.7)
    (play-sound :forge-release top)
    (spray-sparks top NIL 40 :ramp ramp :speed '(2.0 5.0))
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
              *nova-sweep-radius* (if (< k 1.0) (float (* *forging-sweep-reach* (- 1.0 (expt (- 1.0 k) 2))) 0f0) *forging-sweep-reach*)
              *nova-sweep-width* (if (< k 1.0) *nova-band-width* 0.0)
              *nova-sweep-trail* (if (member code '(1 2))
                                     (float (max 0.0 (min 1.0 (- 1.0 (/ (- time *forging-release* *forging-sweep-time*)
                                                                          *forging-trail-time*))))
                                            0f0)
                                     0.0))))))

(defun forging-rune (ceremony time dt)
  "The rune: motes gathering into it over the rune bed, then hanging there turning, then streaking to
its key, a trail of sparks behind it."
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
      (let ((rune (make-instance 'forge-rune :animation (rune-animation spell) :location (vcopy hang))))
        (enter rune (scene +main+))
        (setf (ceremony-rune ceremony) rune)
        (spray-sparks hang NIL 20 :ramp ramp :speed '(0.8 2.0))
        (play-sound :forge-rune hang)))
    (let ((rune (ceremony-rune ceremony)))
      (when rune
        (let* ((full (float (animation-size (sprite-animation rune)) 0f0))
               (since (- time (second *forging-condense*)))
               (grow (ease (/ since 0.18)))
               (fly (ease (/ (- time *forging-fly-start*) *forging-fly-time*)))
               (loc (location rune))
               (scale (scaling rune)))
          (multiple-value-bind (target across) (slot-world-point (ceremony-slot ceremony) 0.6)
            (let ((over (v+ hang (vec 0 (* 0.05 (sin (* 3.0 since))) 0))))
              (v<- loc (v+ over (v* (v- target over) fly)))
              ;; Turning as it hangs, a coin seen edge-on now and then; flat again as it flies.
              (let* ((s (+ (* *forging-rune-scale* full grow (- 1.0 fly)) (* across 0.8 fly)))
                     (turn (if (< 0.0 fly) 1.0 (max 0.2 (abs (cos (* 2.2 since)))))))
                (setf (vx scale) (float (* s turn) 0f0) (vy scale) (float s 0f0)))))
          (when (< 0.0 fly 1.0)
            (spray-sparks (vcopy loc) NIL 2 :ramp ramp :speed '(0.1 0.4))))
        (when (and (not (flashed-p ceremony)) (<= (+ *forging-fly-start* *forging-fly-time*) time))
          (setf (flashed-p ceremony) T)
          (despawn rune)
          (setf *slot-flash* (ceremony-slot ceremony)
                *slot-flash-left* *slot-flash-time*)
          (play-sound :forge-rise))))))

(defparameter *enchant-lay-time* 0.7 "Seconds the weapon takes from the hands to the lip, from the gather's start.")
(defparameter *enchant-rim* '(0.25 1.6 2.4)
  "Its outline's strength as it is laid, at the burn's end, and at the release.")
(defparameter *enchant-lift* 2.85 "When the weapon lifts off the lip.")
(defparameter *enchant-span* 0.95 "Metres the weapon spans along the lip, at most 1.3 times its size: a spear is shrunk to fit.")

(defun weapon-size (weapon)
  (if (still-frame weapon) *forging-icon-size* (float (animation-size (sprite-animation weapon)) 0f0)))

(defun forging-weapon (ceremony time dt burn)
  "The weapon being enchanted: brought down from the hands and laid on the forge's lip, its outline
glowing in the spell's colour as the sigil's light pours into it from the rune bed, blazing at the
release; then lifted over the forge, hanging there turning, and streaking to its key."
  (let* ((sink (ceremony-sink ceremony))
         (spell (ceremony-spell ceremony))
         (ramp (ceremony-ramp ceremony))
         (top (ceremony-altar ceremony))
         (hang (v+ top (vec 0 *forging-hang* 0)))
         (start (first *forging-gather*)))
    (multiple-value-bind (lip right) (if (ceremony-forge ceremony)
                                         (forge-lip (ceremony-forge ceremony))
                                         (values (enchant-point ceremony) (vec 1 0 0)))
      (when (and (<= start time) (null (ceremony-weapon ceremony)))
        (let ((weapon (make-forge-weapon sink spell (hand-point 1))))
          (lay-flat weapon right)
          (enter weapon (scene +main+))
          (setf (ceremony-weapon ceremony) weapon
                (weapon-lamp ceremony) (add-lamp (v+ lip (vec 0 0.2 0)) (vec 0 0 0) 2.5 :altar T))))
      ;; The hands step out of view once it has left them: low in the view, they hid it on the lip.
      (setf *hands-forging* (< time (+ start *enchant-lay-time*)))
      (let ((weapon (ceremony-weapon ceremony)))
        (when weapon
          (destructuring-bind (laid burnt released) *enchant-rim*
            (let* ((lay (ease (/ (- time start) *enchant-lay-time*)))
                   (lift (ease (span-k time (list *enchant-lift* (second *forging-condense*)))))
                   (fly (ease (/ (- time *forging-fly-start*) *forging-fly-time*)))
                   (loc (location weapon)))
              ;; Its outline: faint as it is laid, filling through the burn, blazing at the release.
              (setf (rim-strength weapon)
                    (cond ((< time *forging-release*) (+ laid (* (- burnt laid) (max 0.0 (min 1.0 burn)))))
                          (T (max burnt (- released (* 2.0 (- time *forging-release*)))))))
              (cond ((< lift 0.001)
                     ;; From the hand down onto the lip, spanning it.
                     (let* ((hand (hand-point 1))
                            (full (weapon-size weapon))
                            (s (* full (min 1.3 (/ *enchant-span* full))))
                            (scale (scaling weapon)))
                       (v<- loc (v+ hand (v* (v- lip hand) lay)))
                       (setf (vx scale) (float s 0f0) (vy scale) (float s 0f0))))
                    (T
                     ;; Lifted, turned to the camera, hanging and turning, then away to its key.
                     (multiple-value-bind (target across) (slot-world-point (ceremony-slot ceremony) 0.6)
                       (let* ((over (v+ lip (v* (v- hang lip) lift)))
                              (since (max 0.0 (- time (second *forging-condense*)))))
                         (v<- loc (v+ over (v* (v- target over) fly)))
                         (let ((camera (camera (scene +main+))))
                           (when (typep camera 'fps-camera) (face-camera weapon camera)))
                         (let* ((full (* *forging-rune-scale* (min 1.0 (/ *enchant-span* (weapon-size weapon))) (weapon-size weapon)))
                                (s (+ (* full (- 1.0 fly)) (* across 0.8 fly)))
                                (turn (if (< 0.0 fly) 1.0 (max 0.2 (abs (cos (* 2.2 since))))))
                                (scale (scaling weapon)))
                           (setf (vx scale) (float (* s turn) 0f0) (vy scale) (float s 0f0)))))))
              ;; Its light on the lip and the maw round it, with its glow; gone as it lifts.
              (let ((lamp (weapon-lamp ceremony)))
                (when lamp
                  (v<- (color lamp) (v* (ceremony-light ceremony) (* 0.7 (min 2.0 (rim-strength weapon)) (- 1.0 lift))))))
              ;; The sigil's light poured into it from the rune bed, along its length.
              (when (and (< 0.0 burn 1.0) (< lift 0.001))
                (loop repeat (floor (+ (* 45 dt) (random 1.0)))
                      do (draw-mote top (v+ lip (v* right (- (random 0.9) 0.45))) 0.35 ramp)))
              (when (and (released-p ceremony) (< (- time *forging-release*) dt))
                (spray-sparks lip NIL 25 :ramp ramp :speed '(1.0 3.0)))
              (when (< 0.0 fly 1.0)
                (spray-sparks (vcopy loc) NIL 2 :ramp ramp :speed '(0.1 0.4)))
              (when (and (not (flashed-p ceremony)) (<= (+ *forging-fly-start* *forging-fly-time*) time))
                (setf (flashed-p ceremony) T)
                (despawn weapon)
                (setf *slot-flash* (ceremony-slot ceremony)
                      *slot-flash-left* *slot-flash-time*)
                (play-sound :forge-rise)))))))))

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
  (let* ((player *player*)
         (time (incf (ceremony-time ceremony) dt))
         (burn (/ (- time *forging-burn-start*) *forging-burn-time*))
         (spell (ceremony-spell ceremony)))
    ;; The forge flares with it (forge-altar.lisp), most at the release.
    (setf *forge-flare* (forging-flare time)
          *forge-flare-color* (ceremony-light ceremony))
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
      (play-sound :forge-gather (ceremony-altar ceremony)))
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
        (play-sound :forge-burn (ceremony-altar ceremony))))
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

(defparameter *forging-rate* 1.0 "How fast the forging plays: below 1 to look at its beats.")

(define-handler (forge-ceremony tick) (dt)
  (when (eq *forging* forge-ceremony)
    (forging-tick forge-ceremony (float (* *forging-rate* (min dt 0.05)) 0f0))))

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
      (setf *forging* NIL *forge-flare* 0.0 *world-light* 1.0 *hands-forging* T
            *nova-sweep-radius* 0.0 *nova-sweep-trail* 0.0)
      (let ((forge (ceremony-forge ceremony)))
        (when forge
          (setf (forge-wake forge) 0.0)
          (when (forge-lamp forge) (v<- (color (forge-lamp forge)) *forge-light-color*))))
      (when *player* (setf (restore-flash *player*) 0.0))
      (when (weapon-lamp ceremony) (remove-lamp (weapon-lamp ceremony)))
      (dolist (thing (list (ceremony-sigil ceremony) (ceremony-rune ceremony) (ceremony-weapon ceremony)))
        (when (and thing (container thing)) (despawn thing)))
      (dolist (thing (list (ceremony-curtain ceremony) (ceremony-pillar ceremony)))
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

(defun preload-forging (scene)
  "Load what the forging moment shows, which only appears mid-game; a new scene has none under way."
  (setf *forging* NIL)
  (preload (make-instance 'forge-sigil) scene)
  (dolist (strip (list* 'weapon-icons (mapcar (lambda (name) (weapon-loot-strip (find-weapon name))) (loot-weapons))))
    (preload (make-instance 'forge-weapon :animation (find-fx-animation strip)) scene))
  (loop for (nil name) on *loot-rune-animations* by #'cddr
        do (preload (make-instance 'forge-rune :animation (find-fx-animation name)) scene)))
