(in-package #:hexmaw)

;;; Low health: below a quarter of the player's most health, a heartbeat and a dark red pulse
;;; round the screen's edges, both quickening and deepening as health falls toward nothing, so
;;; "you are about to die" is felt without reading the bar. Settings' Low health warning turns it
;;; off.
;;;
;;; The beat is a one-shot (HEARTBEAT, a lub-dub, first-person) the code times, not a loop: a
;;; loop's tempo is its file's, and the tempo here follows health. The pulse is a HEART-VEIL, drawn
;;; as the status veils are (hud.lisp): a whole-screen quad whose fragment shader lays a tile of
;;; tools/draw_heart_veil.py's strip in whole HUD art pixels, here in an oval round the view,
;;; least at the middle of each side and most in the corners, darkening them, and swelling on each beat. A HUD-wide effect of one
;;; side of the screen (an attacker's direction) or a light one (a ward, a blessing) reads apart
;;; from it. The music dips a little meanwhile (MUSIC-TARGET, music.lisp).
;;;
;;; It runs only in play: on any other screen it is neither drawn nor beats (the pause, the map,
;;; the inventory, death and victory). Nothing of it is saved: health says whether it is on.

(defvar *low-health-warning* T "True to warn of low health with a heartbeat and a pulse (Settings).")

(defparameter *low-health-on* 0.25 "Share of the player's most health at or under which it comes on.")
(defparameter *low-health-off* 0.30
  "Share over which it goes off again: a few points healed at the line don't flicker it.")
(defparameter *heartbeat-slow* 0.85 "Seconds between beats at *LOW-HEALTH-ON* (about 70 a minute).")
(defparameter *heartbeat-fast* 0.42 "Seconds between beats at 1 health (about 140 a minute).")
(defparameter *heartbeat-volume* 0.45 "The beat's volume at *LOW-HEALTH-ON*.")
(defparameter *heartbeat-loud* 0.75 "The beat's volume at 1 health.")
(defparameter *low-health-music* 0.7 "Share of the music's volume while it is on.")

(defparameter *heart-inner* 0.98
  "Where the pulse's oval starts at *LOW-HEALTH-ON*, between beats: the screen's centre is 0, the
middle of each side 1 and its corners 1.41, so it barely reaches the sides' middles and reaches
furthest in at the corners.")
(defparameter *heart-inner-deep* 0.9 "The same at 1 health.")
(defparameter *heart-inner-beat* 0.07 "How much further in it reaches at a beat's peak.")
(defparameter *heart-soft* 0.3 "How far past its start, on the same measure, it reaches full strength.")
(defparameter *heart-rest-alpha* 0.45 "The pulse's opacity at the edge between beats, at *LOW-HEALTH-ON*.")
(defparameter *heart-deep-alpha* 0.6 "The same at 1 health.")
(defparameter *heart-beat-alpha* 0.85 "Its opacity at the edge at a beat's peak.")
(defparameter *heart-dub* 0.1 "Seconds from the beat's first thump to its second, as the clip has them.")
(defparameter *heart-dub-share* 0.7 "How strong the second thump's swell is beside the first's.")
(defparameter *heart-decay* 0.12 "Seconds over which a thump's swell falls to a third.")
(defparameter *heart-fade-out* 0.6 "Seconds the pulse takes to fade once health is back over *LOW-HEALTH-OFF*.")

(defvar *low-health* NIL "The severity, 0 to 1, while the warning is on; NIL while off.")

(defun low-health-p ()
  "True while the player is warned of low health in play."
  (and *low-health* *low-health-warning* (eq *game-state* :playing)))

(define-asset (hexmaw heart-tiles) image #p"sprites/veils/heart.png"
  :min-filter :nearest :mag-filter :nearest)

(define-shader-entity heart-veil (hud-element vertex-entity transformed-entity listener)
  ((vertex-array :initform (// 'hexmaw 'hud-quad))
   (strength :initform 0.0 :accessor strength
             :documentation "0 to 1: how much of it shows, falling off once health is back.")
   (severity :initform 0.0 :accessor severity :documentation "0 at the line, 1 at 1 health.")
   (since-beat :initform 100.0 :accessor since-beat :documentation "Seconds since the last beat.")
   (next-beat :initform 0.0 :accessor next-beat :documentation "Seconds to the next beat.")
   (screen :initform (vec2 1 1) :reader veil-screen :documentation "Scratch for the uniform.")))

(defmethod stage :after ((veil heart-veil) (area staging-area))
  (stage (// 'hexmaw 'heart-tiles) area))

(defmethod bind-textures :after ((veil heart-veil))
  (bind (// 'hexmaw 'heart-tiles) :texture0))

;; Before every other HUD element (the world's picture is -1), so the veils, flashes and bars
;; blend over it.
(defmethod late-rank ((veil heart-veil)) -0.5)

(defmethod hud-shown-p ((veil heart-veil))
  (and (call-next-method) (< 0.0 (strength veil)) *low-health-warning* (eq *game-state* :playing)))

(defun heart-swell (since)
  "0 to 1: how swollen the pulse is SINCE seconds after a beat, the first thump's peak and the
second's after it."
  (flet ((thump (dt) (if (< dt 0.0) 0.0 (exp (/ (- dt) (* 0.91 *heart-decay*))))))
    (max (thump since) (* *heart-dub-share* (thump (- since *heart-dub*))))))

(defmethod render :around ((veil heart-veil) (program shader-program))
  (with-depth-mask NIL
    (call-next-method)))

(defmethod render :before ((veil heart-veil) (program shader-program))
  (let* ((k (severity veil))
         ;; In quarters, as the art steps.
         (swell (/ (ceiling (* 4 (heart-swell (since-beat veil)))) 4.0))
         (inner (- (lerp *heart-inner* *heart-inner-deep* k) (* swell *heart-inner-beat*)))
         (rest (lerp *heart-rest-alpha* *heart-deep-alpha* k))
         (screen (veil-screen veil)))
    (vsetf screen (width *context*) (height *context*))
    (setf (uniform program "tiles") 0
          (uniform program "beat") (if (< 0.5 swell) 1 0)
          (uniform program "inner") (float inner 0f0)
          (uniform program "soft") (float *heart-soft* 0f0)
          (uniform program "scale") (float (hud-pixel-scale) 0f0)
          (uniform program "screen") screen
          (uniform program "alpha") (float (* (strength veil) (lerp rest *heart-beat-alpha* swell)) 0f0))))

(define-class-shader (heart-veil :fragment-shader)
  "uniform sampler2D tiles;
uniform int beat;
uniform float inner;
uniform float soft;
uniform float scale;
uniform vec2 screen;
uniform float alpha;
out vec4 color;

void main(){
  // Whole HUD art pixels, counted from the bottom left.
  vec2 size = floor(screen / scale);
  vec2 a = floor(gl_FragCoord.xy / scale);
  // An oval: R is 0 at the screen's centre, 1 at the middle of each side and 1.41 at the
  // corners, so past INNER it reaches the sides' middles least and the corners most.
  float r = length((a + 0.5 - size * 0.5) / (size * 0.5));
  if(r <= inner) discard;
  float fade = ceil(4.0 * min((r - inner) / soft, 1.0)) / 4.0;
  ivec2 texel = ivec2(int(mod(a.x, 64.0)), int(mod(a.y, 64.0)));
  texel.x += beat * (64 + 2);
  vec4 c = texelFetch(tiles, texel, 0);
  color = vec4(c.rgb, alpha * fade);
}")

(defun beat-interval (severity)
  (lerp *heartbeat-slow* *heartbeat-fast* severity))

(define-handler (heart-veil tick) (dt)
  ;; The whole screen, behind every HUD element, in front of the world (as LAYOUT-HUD's covers).
  (place heart-veil 0 0 -0.5)
  (setf (vx (scaling heart-veil)) (float (width *context*) 0f0)
        (vy (scaling heart-veil)) (float (height *context*) 0f0))
  (let ((player *player*))
    (when (and player (eq *game-state* :playing))
      (let* ((share (/ (float (max 0 (health player))) (max 1 (max-health player))))
             (on (and *low-health-warning* (< 0.0 share)
                      (if *low-health* (<= share *low-health-off*) (<= share *low-health-on*))))
             (k (max 0.0 (min 1.0 (/ (- *low-health-on* share) *low-health-on*)))))
        (incf (since-beat heart-veil) dt)
        (cond (on
               (unless *low-health*
                 ;; The first beat at once.
                 (setf (next-beat heart-veil) 0.0))
               (setf *low-health* k
                     (severity heart-veil) k
                     (strength heart-veil) 1.0)
               (decf (next-beat heart-veil) dt)
               (when (<= (next-beat heart-veil) 0.0)
                 (setf (next-beat heart-veil) (beat-interval k)
                       (since-beat heart-veil) 0.0)
                 (play-sound :heartbeat NIL (lerp *heartbeat-volume* *heartbeat-loud* k))))
              (T
               (setf *low-health* NIL
                     (strength heart-veil) (max 0.0 (- (strength heart-veil) (/ dt *heart-fade-out*))))))))))

(defun add-heart-veil (container)
  (setf *low-health* NIL)
  (enter (make-instance 'heart-veil) container))
