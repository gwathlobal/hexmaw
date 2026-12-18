(in-package #:hexmaw)

;;; The spellforge's altar (forge.lisp): a forge-altar shaped like a maw. A stone body on a low
;;; dais, its front a carved maw, its fangs round a dark cavity, its top the rune bed where a rune's
;;; sigil burns and a weapon is laid to be enchanted (forging.lisp), a squat pillar at each corner with a horned
;;; brazier on it, runes burning in and out of the air over it, and a ring of runes cut in the floor round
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
their runes come thicker, faster and further out.")
(defparameter *forge-fill* 0.55
  "How much of its braziers' light (*FORGE-LIGHT-COLOR*) lights every face of the forge while the room
is dark (*WORLD-LIGHT*), so it shows as the light: its lamp over the rune bed lights only its tops.")
(defparameter *flare-glow* 0.9 "How much brighter the runes glow at the flare's height.")
(defvar *forge-flare-color* (vec 1 0.6 0.3) "The light of the rune being forged, which the flare turns the glow to.")
(defparameter *forge-notice-reach* 3.5 "Metres across from its foot within which it notices the player.")
(defparameter *forge-notice-rate* '(1.6 0.6) "How fast its notice rises and falls, a second.")
(defparameter *notice-glow* 0.7 "How much brighter its grooves glow when it has noticed the player.")
(defparameter *notice-light* 0.5 "How much brighter its lamp burns when it has noticed the player.")
(defparameter *forge-notice-sound* :forge-wake
  "The clip its notice flare plays, NIL for none: the rumble of its waking, softer than at a forging
(the flare's own clip, :FORGE-NOTICE, sounded like torches catching and is kept unused).")
(defparameter *forge-notice-volume* 0.5 "How loud it plays as the forge notices the player.")
(defparameter *kindle-gap* 0.12 "Seconds between its braziers flaring as it notices the player.")
(defparameter *kindle-flash* 0.8 "How much brighter its lamp flashes as its braziers flare, fading over a second.")
(defparameter *maw-motes* 16 "Red motes drifting in its maw's dark once it has noticed the player.")
(defparameter *forge-volume* 2.0
  "How loud every sound of the forge and its forgings plays, over the clip's own level: they are
heard over nothing else, and levelled like every clip they were barely heard.")

(defparameter *maw-volume* 0.8 "How loud its maw breathes once it has fully noticed the player.")
(defparameter *maw-mote-life* '(1.6 3.4) "Seconds a mote lasts, least and most, fading in and out.")
(defparameter *maw-mote-speed* 0.08 "Metres a second a mote drifts at most; a forging feeding the maw stirs them to three times it.")
(defparameter *maw-mote-colors* (list (vec 0.996 0.565 0.122) (vec 0.984 0.392 0.012) (vec 0.675 0.059 0.027))
  "A mote's colours, as the runes' (art/forge/runes-*.png): its core, its arms and its edge. Unlit:
it lights nothing.")
(defvar *maw-mote-names* (coerce (loop for i below 16 collect (format NIL "maw_motes[~d]" i)) 'simple-vector)
  "The shader's uniform names, made once (at most 16 motes).")
(defparameter *brazier-size* 0.84 "Metres from a brazier's foot to the top of its strip's cells (54 texels).")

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
        (destructuring-bind (ps ph px pz) *forge-pillars*
          (let ((y (if bare 0.0 dh))
                (hw (/ bw 2)) (hd (/ bd 2)) (s (/ ps 2)))
            (append
             (list (list (- hw) y (- hd) hw (+ y bh) hd
                         '(:front :front :back :back :left :side :right :side :top :top)))
             (loop for (sx sz) in '((-1 -1) (1 -1) (-1 1) (1 1))
                   for cx = (* sx px) for cz = (* sz pz)
                   collect (list (- cx s) y (- cz s) (+ cx s) (+ y ph) (+ cz s)
                                 '(:front :pillar :back :pillar :left :pillar :right :pillar :top :cap)))))))))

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
   (notice :initform 0.0 :accessor forge-notice :documentation "0 to 1: how far it has noticed the player near it.")
   (kindle :initform NIL :accessor forge-kindle
           :documentation "Seconds since its braziers began to flare at the player, while they do.")
   (kindled :initform NIL :accessor forge-kindled :documentation "Whether they have, since the player came near.")
   (feed :initform 0.0 :accessor forge-feed :documentation "0 to 1: how far its maw is being fed a forging's dust.")
   (mouth :initform NIL :accessor forge-mouth :documentation "The middle of its maw's cavity.")
   (maw-sound :initform NIL :accessor forge-maw-sound :documentation "Its maw's breathing loop while it has noticed the player.")
   (cavity :initform NIL :accessor forge-cavity
           :documentation "Its maw's cavity: its corner, its across and in-to-out axes (units), and its size (width height depth).")
   (motes :initform (make-array (* 16 8) :element-type 'single-float :initial-element 0f0) :reader forge-motes
          :documentation "Each mote's place in the cavity's frame, its velocity, its age and its life.")
   (mote-points :initform (coerce (loop repeat 16 collect (vec4 0 0 0 0)) 'simple-vector) :reader forge-mote-points
                :documentation "Each mote in the world and how far it shows, for the shader."))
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
        (uniform program "glow") (float (* (forge-glow forge) (+ 1.0 (* *flare-glow* *forge-flare*)
                                                                 (* *notice-glow* (forge-notice forge)))
                                           (+ *forge-glow* (* *forge-glow-pulse* (sin (* 1.7 *light-clock*)))))
                                        0f0)
        (uniform program "fill") (v* *forge-light-color* (* *forge-fill* (- 1.0 *world-light*)))
        (uniform program "wake_centre") (forge-base forge)
        (uniform program "wake_turn") (float (forge-wake forge) 0f0)
        (uniform program "eye") (location (camera (scene +main+)))
        (uniform program "mote_core") (first *maw-mote-colors*)
        (uniform program "mote_arm") (second *maw-mote-colors*)
        (uniform program "mote_edge") (third *maw-mote-colors*)
        (uniform program "clock") (float *light-clock* 0f0)
        (uniform program "mote_count") (min 16 *maw-motes*)
        (uniform program "cavity_uv") (destructuring-bind (x y w h) (forge-region :cavity)
                                        (destructuring-bind (sw sh) (forge-atlas-size)
                                          (vec4 (/ x sw) (/ y sh) (/ (+ x w) sw) (/ (+ y h) sh)))))
  (let ((points (forge-mote-points forge)))
    (dotimes (i (min 16 *maw-motes*))
      (setf (uniform program (svref *maw-mote-names* i)) (svref points i))))
  (render-array (forge-vao forge) :vertex-count (forge-count forge)))

;;; Its notice: near it, the player wakes it a little. Its braziers flare one after another, its
;;; grooves burn brighter, more runes burn in the air (FORGE-GLYPH) and its maw breathes an ember
;;; glow, lit by a lamp in it; at a forging its maw glows the more as it is fed (forging.lisp).

;;; Its maw stays dark: what shows of its notice there is red motes drifting in the dark, drawn by
;;; the forge's shader where the eye looks through the mouth into the cavity (MOTE_COUNT, MAW_MOTES),
;;; flat and unlit, lighting nothing.

(defun step-maw-motes (forge dt)
  "Drift FORGE's motes DT seconds in its cavity, born again at random as each life ends, and set
where each is in the world and how far it shows."
  (let ((cavity (forge-cavity forge)))
    (when cavity
      (destructuring-bind (corner across out size) cavity
        (let ((m (forge-motes forge))
              (points (forge-mote-points forge))
              (w (vx size)) (h (vy size)) (d (vz size))
              (speed (* *maw-mote-speed* (+ 1.0 (* 2.0 (forge-feed forge)))))
              (dt (float dt 0f0)))
          (declare (type (simple-array single-float (*)) m))
          (destructuring-bind (l0 l1) *maw-mote-life*
            (dotimes (i (min 16 *maw-motes*))
              (let ((o (* i 8)))
                (when (<= (aref m (+ o 7)) (aref m (+ o 6)))
                  ;; Born again somewhere in the cavity, a little in from its sides.
                  (setf (aref m o) (float (+ (* 0.05 w) (random (* 0.9 w))) 0f0)
                        (aref m (+ o 1)) (float (+ (* 0.1 h) (random (* 0.8 h))) 0f0)
                        (aref m (+ o 2)) (float (+ (* 0.1 d) (random (* 0.7 d))) 0f0)
                        (aref m (+ o 3)) 0f0 (aref m (+ o 4)) 0f0 (aref m (+ o 5)) 0f0
                        (aref m (+ o 6)) 0f0
                        (aref m (+ o 7)) (float (+ l0 (random (- l1 l0))) 0f0)))
                ;; A slow random walk, a little upward, kept inside.
                (loop for k from 3 below 6
                      do (setf (aref m (+ o k))
                               (max (- speed) (min speed (+ (aref m (+ o k)) (* (- (random 2.0) 1.0) 0.25 dt)
                                                             (if (= k 4) (* 0.02 dt) 0.0))))))
                (loop for k below 3
                      for top = (case k (0 w) (1 h) (T d))
                      do (let ((p (+ (aref m (+ o k)) (* (aref m (+ o k 3)) dt))))
                           (when (or (< p (* 0.03 top)) (< (* 0.97 top) p))
                             (setf (aref m (+ o k 3)) (- (aref m (+ o k 3)))))
                           (setf (aref m (+ o k)) (float (max (* 0.03 top) (min (* 0.97 top) p)) 0f0))))
                (incf (aref m (+ o 6)) dt)
                (let ((point (svref points i))
                      (x (aref m o)) (y (aref m (+ o 1))) (z (aref m (+ o 2)))
                      (k (/ (aref m (+ o 6)) (max 0.01 (aref m (+ o 7))))))
                  (setf (vx point) (+ (vx corner) (* x (vx across)) (* z (vx out)))
                        (vy point) (+ (vy corner) y)
                        (vz point) (+ (vz corner) (* x (vz across)) (* z (vz out)))
                        ;; Fading in and out over its life, as far as the forge has noticed the player.
                        (vw point) (float (* (max (forge-notice forge) (forge-feed forge)) (sin (* pi (min 1.0 k)))) 0f0)))))))))))

(defun player-near-forge-p (forge)
  (let ((player *player*))
    (and player
         (let ((feet (feet player)) (base (forge-base forge)))
           (and (< (+ (expt (- (vx feet) (vx base)) 2) (expt (- (vz feet) (vz base)) 2)) (expt *forge-notice-reach* 2))
                (< (abs (- (vy feet) (vy base))) 2.5))))))

(defmethod leave :after ((forge forge-altar) container)
  (declare (ignore container))
  (setf (forge-maw-sound forge) (stop-loop (forge-maw-sound forge))))

;; It runs whatever the world does.
(define-handler (forge-altar tick) (dt)
  (let ((forge forge-altar))
    ;; Only while the player is about it: a menu over the game (the pause menu, the inventory, the
    ;; map) holds its notice where it is, or it forgot them and flared again on resuming.
    (when (member *game-state* '(:playing :forge :forging))
      (destructuring-bind (up down) *forge-notice-rate*
        (setf (forge-notice forge)
              (float (if (player-near-forge-p forge)
                         (min 1.0 (+ (forge-notice forge) (* up dt)))
                         (max 0.0 (- (forge-notice forge) (* down dt))))
                     0f0))))
    ;; Its braziers flare once as it notices the player, and again only after they have gone off.
    (cond ((and (< 0.5 (forge-notice forge)) (not (forge-kindled forge)) (null *forging*))
           (setf (forge-kindled forge) T (forge-kindle forge) 0.0))
          ((< (forge-notice forge) 0.1)
           (setf (forge-kindled forge) NIL)))
    (let ((kindle (forge-kindle forge)))
      (when kindle
        (let ((now (+ kindle dt)))
          (loop for brazier in (forge-braziers forge)
                for at from 0.0 by *kindle-gap*
                when (<= kindle at now)
                  do (spray-sparks (location brazier) NIL 10 :ramp :fire :speed '(1.2 3.0) :spread 0.5)
                     (spray-sparks (location brazier) NIL 4 :kind :ember :ramp :fire :speed '(0.5 1.2)))
          (when (and *forge-notice-sound* (<= kindle 0.0 now)) (play-sound *forge-notice-sound* (forge-top forge) (* *forge-volume* *forge-notice-volume*)))
          (setf (forge-kindle forge) (if (< now 1.5) now NIL)))))
    ;; The lamp over its rune bed, brighter for its notice (the forging sets it while one runs).
    (unless *forging*
      (let ((lamp (forge-lamp forge)))
        (when lamp
          (v<- (color lamp) (v* *forge-light-color*
                                (+ 1.0 (* *notice-light* (forge-notice forge))
                                   (if (forge-kindle forge) (* *kindle-flash* (max 0.0 (- 1.0 (forge-kindle forge)))) 0.0)))))))
    (step-maw-motes forge dt)
    ;; Its maw breathes, as loud as it has noticed the player.
    (when (forge-mouth forge)
      (setf (forge-maw-sound forge)
            (hold-loop (forge-maw-sound forge) (and (< 0.02 (forge-notice forge)) :forge-maw)
                       (forge-mouth forge) (* *forge-volume* *maw-volume* (forge-notice forge)))))))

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
uniform vec4 cavity_uv;
uniform vec3 eye;
uniform vec4 maw_motes[16];
uniform int mote_count;
uniform vec3 mote_core;
uniform vec3 mote_arm;
uniform vec3 mote_edge;
uniform float clock;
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
  // Through its mouth, motes drift in the dark of its cavity, drawn as the runes are: whole texels of
  // the 64-a-metre grid, square to the line of sight, a hot core, its arms and their edges in the
  // runes' ember colours; flickering, and burning in and out a texel at a time. Flat and unlit.
  bool mote = false;
  vec3 mote_color = vec3(0.0);
  bool cavity = all(greaterThanEqual(v_uv, cavity_uv.xy)) && all(lessThanEqual(v_uv, cavity_uv.zw));
  if(cavity){
    vec3 ray = p - eye;
    float len = length(ray);
    vec3 dir = ray / len;
    vec3 across = normalize(cross(dir, vec3(0.0, 1.0, 0.0)));
    vec3 up = cross(across, dir);
    for(int i = 0; i < mote_count; i++){
      vec4 m = maw_motes[i];
      if(m.w < 0.05) continue;
      float t = clamp(dot(m.xyz - eye, dir), 0.0, len);
      vec3 off = (eye + dir * t) - m.xyz;
      // Its texel, -2 to 2 each way from its core.
      vec2 cell = floor(vec2(dot(off, across), dot(off, up)) * 64.0 + 0.5);
      float r = abs(cell.x) + abs(cell.y);
      if(2.0 < r || max(abs(cell.x), abs(cell.y)) > 1.5 && r > 1.5) continue;
      // Burning in and out: the core first, then its arms and edges by a hash.
      float h = fract(sin(dot(cell + float(i) * 7.13, vec2(12.9898, 78.233))) * 43758.5453);
      float need = r < 0.5 ? 0.1 : (r < 1.5 ? 0.3 + 0.4 * h : 0.6 + 0.35 * h);
      if(m.w < need) continue;
      float flicker = 0.8 + 0.2 * sin(clock * 17.0 + float(i) * 2.3);
      mote = true;
      mote_color = (r < 0.5 ? mote_core : (r < 1.5 ? mote_arm : mote_edge)) * flicker;
    }
  }
  color = vec4(fog_lit(tex.rgb * (light - lamp), tex.rgb * (lamp + fill) + own, length(v_view_position)), 1.0);
  // Inside, pitch black: it takes no light, only the fog far off.
  if(cavity) color.rgb = fog_lit(vec3(0.0), vec3(0.0), length(v_view_position));
  if(mote) color.rgb = mote_color;
  color.rgb = nova_sweep(color.rgb, p, true);
}")

;;; The braziers: a horned iron bowl with its fire, one sprite turned to face the camera as a
;;; torch is (lights.lisp), but in no torch's lists: no arena puts it out.

(define-fx-animation forge-brazier "sprites/forge/brazier" :fps 10 :loop T :size *brazier-size*)

(define-shader-entity forge-brazier (torch) ()
  (:documentation "A brazier on one of the forge's pillars."))

;;; The runes: the forge's script burnt into the air over the rune bed, a few at a time, each
;;; appearing a texel at a time somewhere over it, drifting up, flickering, and dissolving away
;;; (tools/slice_frames.py of a generated sheet, art/forge/runes-*.png). When a rune is forged they
;;; fly in to a ring round what hangs over the rune bed, turn round it faster and faster in its light,
;;; and burst outward at the release, dissolving; when the forging ends they burn in again as at rest.

(defparameter *forge-rune-size* (/ 26 64.0) "Metres a rune's cell is tall: its texels at the house's 64 a metre.")
(define-fx-animation forge-runes "sprites/forge/runes" :fps 1 :loop T :size *forge-rune-size*)
(defparameter *forge-rune-count* 6 "How many runes a forge keeps in the air, each on its own cycle.")
(defparameter *forge-rune-extra* 4
  "How many more burn in the air as it notices the player, and join the ring of a strong forging.")
(defparameter *forge-rune-life* '(1.8 3.2) "Seconds a rune lasts, least and most, at rest.")
(defparameter *forge-rune-reach* '(0.15 0.6) "Metres from the rune bed's middle a rune appears at rest, least and most.")
(defparameter *forge-rune-height* '(0.35 0.75) "Metres over the rune bed a rune appears, least and most.")
(defparameter *forge-rune-rise* 0.35 "Metres a rune drifts up over its life.")
(defparameter *forge-rune-fade* '(0.3 0.4) "Shares of its life it takes to burn in and to dissolve.")
(defparameter *glyph-ring-radius* 0.65 "Metres from what hangs over the rune bed the runes' ring runs.")
(defparameter *glyph-ring-gather* 0.7 "Seconds a rune takes to fly in to its place on the ring.")
(defparameter *glyph-ring-spin* '(1.2 9.0)
  "Radians a second the ring turns as it forms and at the release, rising as the square of the time.")
(defparameter *glyph-ring-wave* 0.06 "Metres each rune rises and falls on the ring, out of step with the others.")
(defparameter *glyph-burst-reach* 1.8 "Metres the runes are flung out at the release, slowing as they go.")
(defparameter *glyph-burst-time* 0.6 "Seconds they take to dissolve as they are flung.")
(defparameter *glyph-burst-sparks* 70 "Sparks a second each rune sheds behind it as it is flung, fewer as it slows.")
(defvar *glyph-ring-time* NIL
  "Seconds into the forging at the forge *GLYPH-RING-CENTRE* is over, NIL while none is forged: set by
the forging (forging.lisp), with *GLYPH-RING-BURST*, the release.")
(defvar *glyph-ring-burst* 2.7)
(defvar *glyph-ring-centre* (vec 0 0 0) "Its rune bed's middle; the ring runs round *GLYPH-RING-HEIGHT* over it.")
(defvar *glyph-ring-height* 0.6)
(defvar *glyph-ring-ramp* :fire "The spark ramp (*SPARK-RAMPS*) of the rune being forged.")
(defvar *glyph-ring-scale* 1.0
  "0 to 1: how strong the forging is (forging.lisp), which rings with more runes, faster, flung further.")

(define-shader-entity forge-glyph (fx-sprite)
  ((centre :initarg :centre :reader glyph-centre :documentation "The rune bed's middle.")
   (start :initform (vec 0 0 0) :reader glyph-start)
   (frame :initform 0 :accessor glyph-frame)
   (life :initform 1.0 :accessor glyph-life)
   (seed :initform 0.0 :accessor glyph-seed :documentation "Which texels go first as it dissolves.")
   (tint :initform (vec 1 1 1) :reader glyph-tint :documentation "The light of the rune being forged, which it turns to as the forge flares.")
   (slot :initarg :slot :initform 0 :reader glyph-slot :documentation "Its place on the ring: past *FORGE-RUNE-COUNT*, one of the extra.")
   (forge :initarg :forge :initform NIL :reader glyph-forge)
   (hidden :initform NIL :accessor glyph-hidden :documentation "An extra rune not burning in the air this cycle.")
   (from :initform (vec 0 0 0) :reader glyph-from :documentation "Where it was when the forging began.")
   (gone-from :initform 0.0 :accessor glyph-gone-from :documentation "How far dissolved it was then.")
   (ringed :initform NIL :accessor glyph-ringed :documentation "Whether it is on the ring (or flung from it).")
   (gone :initform 0.0 :accessor glyph-gone :documentation "How far dissolved it is drawn."))
  (:documentation "One of the runes burnt into the air over the forge, on its own cycle."))

(defmethod faces-camera-p ((glyph forge-glyph)) NIL)

(defun rebirth-glyph (glyph)
  "Burn GLYPH in somewhere new over its rune bed, as another rune."
  (destructuring-bind (r0 r1) *forge-rune-reach*
    (destructuring-bind (h0 h1) *forge-rune-height*
      (destructuring-bind (l0 l1) *forge-rune-life*
        (let* ((a (random (* 2 pi)))
               (r (+ r0 (random (- r1 r0))))
               (c (glyph-centre glyph))
               (atlas (animation-atlas (sprite-animation glyph))))
          (vsetf (glyph-start glyph) (+ (vx c) (* r (cos a))) (+ (vy c) h0 (random (- h1 h0))) (+ (vz c) (* r (sin a))))
          (setf (glyph-frame glyph) (random (getf atlas :frames))
                (glyph-life glyph) (+ l0 (random (- l1 l0)))
                (glyph-seed glyph) (random 100.0)
                ;; An extra burns only as far as its forge has noticed the player.
                (glyph-hidden glyph) (and (<= *forge-rune-count* (glyph-slot glyph))
                                          (<= (if (glyph-forge glyph) (forge-notice (glyph-forge glyph)) 0.0) (random 1.0)))
                (age glyph) 0.0))))))

;; It runs whatever the world does: through the forging, frozen, most of all.
(defun rest-gone (glyph)
  "How far GLYPH is dissolved on its cycle at rest: gone at its birth and death, whole between."
  (destructuring-bind (fin fout) *forge-rune-fade*
    (let ((k (if (glyph-hidden glyph) 0.0 (/ (age glyph) (glyph-life glyph)))))
      (float (min 1.0 (max (- 1.0 (/ k fin)) (/ (- k (- 1.0 fout)) fout) 0.0)) 0f0))))

(defun glyph-ring-step (glyph time dt)
  "Place GLYPH on the forging's ring TIME seconds in: flying in to its place, turning with the ring,
then flung out from it, dissolving, a trail of sparks behind it, from the release."
  (let* ((loc (location glyph))
         (c *glyph-ring-centre*)
         ;; A strong forging rings with the extra runes too.
         (n (+ *forge-rune-count* (round (* *forge-rune-extra* *glyph-ring-scale*))))
         (shown (< (glyph-slot glyph) n))
         (release *glyph-ring-burst*)
         (at (min time release))
         ;; The ring's turn: its speed rises from the first to the last as the square of the time.
         (phase (destructuring-bind (s0 s1) *glyph-ring-spin*
                  (let ((s1 (* s1 (+ 0.6 (* 0.6 *glyph-ring-scale*)))))
                    (+ (* s0 at) (/ (* (- s1 s0) at at at) (* 3.0 release release))))))
         (a (+ (/ (* 2 pi (glyph-slot glyph)) n) phase))
         (in (ease (/ time *glyph-ring-gather*)))
         (after (- time release))
         (out (if (< after 0.0) 0.0 (* *glyph-burst-reach* (+ 0.6 (* 0.7 *glyph-ring-scale*))
                                       (- 1.0 (exp (- (/ after 0.25)))))))
         (r (+ *glyph-ring-radius* out))
         (y (+ (vy c) *glyph-ring-height* (* *glyph-ring-wave* (sin (+ (* 3.0 at) (* 2.1 (glyph-slot glyph)))))
               (* 0.4 out)))
         (x (+ (vx c) (* r (cos a))))
         (z (+ (vz c) (* r (sin a))))
         (from (glyph-from glyph)))
    (setf (vx loc) (float (+ (vx from) (* in (- x (vx from)))) 0f0)
          (vy loc) (float (+ (vy from) (* in (- y (vy from)))) 0f0)
          (vz loc) (float (+ (vz from) (* in (- z (vz from)))) 0f0)
          ;; Burning in whole as it flies in; dissolving as it is flung.
          (glyph-gone glyph) (float (cond ((not shown) 1.0)
                                          ((< after 0.0) (* (glyph-gone-from glyph) (- 1.0 in)))
                                          (T (min 1.0 (/ after *glyph-burst-time*))))
                                    0f0))
    ;; Sparks shed behind it as it flies out, fewer as it slows; they fall and cool where they are.
    (when (and shown (< 0.0 after *glyph-burst-time*))
      (loop repeat (floor (+ (* *glyph-burst-sparks* (+ 0.4 *glyph-ring-scale*) dt (exp (- (/ after 0.3)))) (random 1.0)))
            do (spray-sparks loc NIL 1 :ramp *glyph-ring-ramp* :speed '(0.05 0.4))))))

(define-handler (forge-glyph tick) (dt)
  (let ((time *glyph-ring-time*))
    (cond ((and time (< (vdistance (glyph-centre forge-glyph) *glyph-ring-centre*) 0.05))
           ;; The forging has begun at this forge: off to the ring from wherever it is.
           (unless (glyph-ringed forge-glyph)
             (setf (glyph-ringed forge-glyph) T
                   (glyph-gone-from forge-glyph) (rest-gone forge-glyph))
             (v<- (glyph-from forge-glyph) (location forge-glyph)))
           (glyph-ring-step forge-glyph time dt))
          (T
           (when (glyph-ringed forge-glyph)
             ;; The forging is over: burn in again as at rest, staggered.
             (setf (glyph-ringed forge-glyph) NIL)
             (rebirth-glyph forge-glyph)
             (setf (age forge-glyph) (- (random (* 0.5 (glyph-life forge-glyph))))))
           (when (< (glyph-life forge-glyph) (incf (age forge-glyph) dt))
             (rebirth-glyph forge-glyph))
           (let ((k (max 0.0 (/ (age forge-glyph) (glyph-life forge-glyph))))
                 (loc (location forge-glyph))
                 (start (glyph-start forge-glyph)))
             (setf (vx loc) (vx start) (vy loc) (+ (vy start) (* k *forge-rune-rise*)) (vz loc) (vz start)
                   (glyph-gone forge-glyph) (if (< (age forge-glyph) 0.0) 1.0 (rest-gone forge-glyph)))))))
  (let ((atlas (animation-atlas (sprite-animation forge-glyph))))
    (strip-uv (frame-uv forge-glyph) atlas (glyph-frame forge-glyph) (getf atlas :frames)))
  (v<- (glyph-tint forge-glyph) *forge-flare-color*)
  ;; Upright, turned only about +Y to the camera, as a torch is.
  (let ((camera (camera (scene +main+))))
    (when (typep camera 'fps-camera)
      (!qfrom-angle (orientation forge-glyph) +vy+ (- (vy (rotation camera)))))))

(defmethod render :before ((glyph forge-glyph) (program shader-program))
  (let ((atlas (animation-atlas (sprite-animation glyph))))
      ;; The texels under how far it is gone are left out.
      (setf (uniform program "dissolve") (glyph-gone glyph)
            (uniform program "seed") (float (glyph-seed glyph) 0f0)
            (uniform program "cell") (vec2 (getf atlas :cell-width) (getf atlas :cell-height))
            (uniform program "tint") (glyph-tint glyph)
            ;; Its colour turns to the light of the rune being forged as the forge flares.
            (uniform program "tint_share") (float (* 0.85 *forge-flare*) 0f0)
            (uniform program "flicker") (float (+ 0.8 (* 0.2 (sin (+ (* 23.0 (age glyph)) (glyph-seed glyph))))) 0f0))))

;; The whole fragment, as the sigil's: a texel at a time it burns in and dissolves.
(define-class-shader (forge-glyph :fragment-shader)
  "uniform sampler2D texture_image;
uniform vec4 frame_uv;
uniform float dissolve;
uniform float seed;
uniform vec2 cell;
uniform vec3 tint;
uniform float tint_share;
uniform float flicker;
in vec2 uv;
out vec4 color;

void main(){
  color = texture(texture_image, uv);
  if(color.a < 0.5) discard;
  vec2 texel = floor(vec2((uv.x - frame_uv.x) / frame_uv.z, (uv.y - frame_uv.y) / frame_uv.w) * cell);
  float h = fract(sin(dot(texel + seed, vec2(12.9898, 78.233))) * 43758.5453);
  if(h < dissolve) discard;
  // Toward the spell's light by its brightness: multiplied, ember red under blue went black.
  float bright = max(color.r, max(color.g, color.b));
  color.rgb = mix(color.rgb, min(vec3(1.0), tint * bright * 1.4), tint_share) * flicker;
  color.a = 1.0;
}")

(defun add-forge-glyphs (container top forge)
  "The runes burnt into the air over FORGE's rune bed at TOP, each on its own cycle, staggered."
  (dotimes (i (+ *forge-rune-count* *forge-rune-extra*))
    (let ((glyph (make-instance 'forge-glyph :animation (find-fx-animation 'forge-runes) :slot i :forge forge
                                             :centre (vcopy top) :location (vcopy top))))
      (rebirth-glyph glyph)
      (setf (age glyph) (random (glyph-life glyph)))
      (enter glyph container))))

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
its solids, its mesh, its braziers, its glyphs and its lamp. BARE leaves out its dais and floor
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
        (enter forge container)
        ;; The middle of its maw's cavity, and the cavity's frame for its motes.
        (forge-region :front)
        (destructuring-bind (mx0 my0 mx1 my1) (getf *forge-regions* :mouth)
          (let ((zf (/ (second *forge-body*) 2)))
            (multiple-value-bind (point direction) (forge-frame base yaw)
              (setf (forge-mouth forge)
                    (funcall point (/ (+ mx0 mx1) 2) (+ dh (/ (+ my0 my1) 2)) (- zf (* 0.5 *forge-mouth-depth*)))
                    (forge-cavity forge)
                    (list (funcall point mx0 (+ dh my0) (- zf *forge-mouth-depth*))
                          (funcall direction 1 0 0) (funcall direction 0 0 1)
                          (vec (- mx1 mx0) (- my1 my0) *forge-mouth-depth*)))))))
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
      (add-forge-glyphs container top (aref *forges* (1- (fill-pointer *forges*))))
      (setf (forge-lamp (aref *forges* (1- (fill-pointer *forges*))))
            (add-lamp (v+ top (vec 0 0.6 0)) *forge-light-color* *forge-light-radius* :flicker 0.15 :altar T))
      top)))
