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
;;; FACING; `bare` leaves out its dais and floor ring (the town's, in the temple's vault, bound).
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
(defparameter *ward-volume* 0.5
  "How loud a bound forge's ward hums (`forge-ward') at its strongest, a release's flare: at rest about a
quarter of it, risen as the forge notices the player about half.")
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

(defparameter *obelisk* '(0.36 3)
  "An obelisk binding the forge (BIND-FORGE): its side, and how many of its pillars' height it stands,
one on another, its pillars' panels on its faces.")

(defun forge-boxes (bare &optional obelisks)
  "The forge's boxes in its own frame: each (X0 Y0 Z0 X1 Y1 Z1 FACES), FACES a plist of :FRONT
:BACK :LEFT :RIGHT :TOP to the atlas region drawn there (a face not named isn't drawn). OBELISKS
are the feet of those binding it, in its frame."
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
                                 '(:front :pillar :back :pillar :left :pillar :right :pillar :top :cap)))
             (destructuring-bind (os sections) *obelisk*
               (loop with h = (/ os 2)
                     for (ox oy oz) in obelisks
                     append (loop for k below sections
                                  collect (list (- ox h) (+ oy (* k ph)) (- oz h) (+ ox h) (+ oy (* (1+ k) ph)) (+ oz h)
                                                (append '(:front :pillar :back :pillar :left :pillar :right :pillar)
                                                        (when (= k (1- sections)) '(:top :cap)))))))))))))

(defun forge-frame-point (base yaw p)
  "World point P in the frame of the forge at BASE facing YAW (FORGE-FRAME's inverse), as a list."
  (let* ((fx (float (round (sin yaw)) 0f0)) (fz (float (- (round (cos yaw))) 0f0))
         (rx fz) (rz (- fx))
         (dx (- (vx p) (vx base))) (dz (- (vz p) (vz base))))
    (list (+ (* dx rx) (* dz rz)) (- (vy p) (vy base)) (+ (* dx fx) (* dz fz)))))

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

(defun forge-vertices (base yaw bare ring &optional obelisks)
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
        (dolist (box (forge-boxes bare obelisks))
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
   (ward-sound :initform NIL :accessor forge-ward-sound :documentation "Its ward's hum, while it is bound.")
   (cavity :initform NIL :accessor forge-cavity
           :documentation "Its maw's cavity: its corner, its across and in-to-out axes (units), and its size (width height depth).")
   (motes :initform (make-array (* 16 8) :element-type 'single-float :initial-element 0f0) :reader forge-motes
          :documentation "Each mote's place in the cavity's frame, its velocity, its age and its life.")
   (mote-points :initform (coerce (loop repeat 16 collect (vec4 0 0 0 0)) 'simple-vector) :reader forge-mote-points
                :documentation "Each mote in the world and how far it shows, for the shader.")
   (chains :initform () :accessor forge-chains :documentation "The chains binding it, if it is bound (FORGE-CHAIN).")
   (ward :initform NIL :accessor forge-ward :documentation "The ward round it while it is bound: an aurora.")
   (awake :initform NIL :accessor forge-awake
          :documentation "True once its chains are broken (a sacked town's): it has noticed everyone for good.")
   (clock :initform 0.0 :accessor forge-clock
          :documentation "Seconds it has run, wrapped at 20 pi, for its glow's pulse and its motes' flicker:
its own, since *LIGHT-CLOCK* runs on under a menu.")
   (jerk-timer :initform 0.5 :accessor forge-jerk-timer
               :documentation "Seconds until it jerks one of its chains again (*CHAIN-PULL*).")
   (burst :initform NIL :accessor forge-burst
          :documentation "True once a forging here has released, and its chains were all yanked at once.")
   (flare :initform 0.0 :accessor forge-ward-flare :documentation "0 to 1: its ward's flare at a release, dying away."))
  (:documentation "The spellforge's altar, its boxes drawn as one mesh (FORGE-VERTICES)."))

(defmethod initialize-instance :after ((forge forge-altar) &key base yaw bare ring obelisks)
  (let* ((data (forge-vertices base yaw bare ring obelisks))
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
                                           (+ *forge-glow* (* *forge-glow-pulse* (sin (* 1.7 (forge-clock forge))))))
                                        0f0)
        (uniform program "fill") (v* *forge-light-color* (* *forge-fill* (- 1.0 *world-light*)))
        (uniform program "wake_centre") (forge-base forge)
        (uniform program "wake_turn") (float (forge-wake forge) 0f0)
        (uniform program "eye") (location (camera (scene +main+)))
        (uniform program "mote_core") (first *maw-mote-colors*)
        (uniform program "mote_arm") (second *maw-mote-colors*)
        (uniform program "mote_edge") (third *maw-mote-colors*)
        (uniform program "clock") (float (forge-clock forge) 0f0)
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
  (setf (forge-maw-sound forge) (stop-loop (forge-maw-sound forge))
        (forge-ward-sound forge) (stop-loop (forge-ward-sound forge))))

;; It runs in play, at the forge and through a forging, when the rest of the world is frozen; a
;; menu over the game (the pause menu, the inventory, the map, a talk) holds it where it is, its
;; notice too, or it forgot the player and flared again on resuming.
(defun forge-running-p ()
  (member *game-state* '(:playing :forge :forging)))

(define-handler (forge-altar tick) (dt)
  (let ((forge forge-altar))
    (when (forge-running-p)
      (setf (forge-clock forge) (mod (+ (forge-clock forge) (float dt 0f0)) #.(float (* 20 pi) 0f0)))
      (destructuring-bind (up down) *forge-notice-rate*
        (setf (forge-notice forge)
              (float (if (player-near-forge-p forge)
                         (min 1.0 (+ (forge-notice forge) (* up dt)))
                         (max 0.0 (- (forge-notice forge) (* down dt))))
                     0f0)))
      (step-forge forge dt))
    ;; Its maw breathes, as loud as it has noticed the player.
    (when (forge-mouth forge)
      (setf (forge-maw-sound forge)
            (hold-loop (forge-maw-sound forge) (and (< 0.02 (forge-notice forge)) :forge-maw)
                       (forge-mouth forge) (* *forge-volume* *maw-volume* (forge-notice forge)))))
    ;; Its ward hums, as loud as it stands strong: louder as it rises, loudest at a release's flare.
    (let ((ward (forge-ward forge)))
      (when ward
        (setf (forge-ward-sound forge)
              (hold-loop (forge-ward-sound forge) :forge-ward (centre ward)
                         (* *forge-volume* *ward-volume*
                            (min 1.0 (/ (aurora-strength ward) (second *fight-ward*))))))))))

(defun step-forge (forge dt)
  "What FORGE does each tick it runs: its chains, its braziers' flare, its lamp and its motes."
  ;; Its chains broken, it has noticed everyone for good.
  (when (forge-awake forge) (setf (forge-notice forge) 1.0))
  (when (forge-chains forge) (strain-chains forge dt))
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
  (step-maw-motes forge dt))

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
    (when (forge-running-p)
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
                   (glyph-gone forge-glyph) (if (< (age forge-glyph) 0.0) 1.0 (rest-gone forge-glyph))))))))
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

(defun add-altar (container base &key (yaw 0.0) bare obelisks)
  "A spellforge altar standing on the floor at BASE, its maw toward YAW (the player's convention):
its solids, its mesh, its braziers, its glyphs and its lamp. BARE leaves out its dais and floor
ring. OBELISKS, feet on the floor, stand round it and chain it under a ward (BIND-FORGE). Notes its rune bed's
middle in *LEVEL-ALTARS* and returns it."
  (let* ((dh (if bare 0.0 (third *forge-dais*)))
         (top (vec (vx base) (+ (vy base) dh (third *forge-body*)) (vz base)))
         (ring (and (not bare) (forge-ring-fits-p base)))
         (feet (mapcar (lambda (p) (forge-frame-point base yaw p)) obelisks)))
    (vector-push-extend (vcopy top) *level-altars*)
    (multiple-value-bind (point) (forge-frame base yaw)
      ;; The dais, textured as the levels' are, and the rest's solids.
      (unless bare
        (destructuring-bind (w d h) *forge-dais*
          (let ((a (funcall point (- (/ w 2)) 0 (- (/ d 2)))) (b (funcall point (/ w 2) h (/ d 2))))
            (let ((lo (vmin a b)) (hi (vmax a b)))
              (add-box container (vx lo) (vy lo) (vz lo) (vx hi) (vy hi) (vz hi) :surface :dais)))))
      (dolist (box (forge-boxes bare feet))
        (destructuring-bind (x0 y0 z0 x1 y1 z1 &rest _) box
          (declare (ignore _))
          (forge-solid container (funcall point x0 y0 z0) (funcall point x1 y1 z1))))
      (let ((forge (make-instance 'forge-altar :base base :foot (vcopy base) :yaw yaw :bare bare :ring ring :top top :obelisks feet)))
        (vector-push-extend forge *forges*)
        (enter forge container)
        ;; A free forge in the dungeon is the cult's: its offerings round it (the town's is bound).
        (unless (or bare obelisks)
          (dress-forge container base yaw))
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
      (when obelisks
        (bind-forge container (aref *forges* (1- (fill-pointer *forges*))) obelisks point dh))
      top)))


;;; Bound: in the town the forge is the enemy's device, kept by the Ashen Temple in a vault,
;;; chained to four obelisks under a ward (a blueprint's ANCHOR, the town's). The chains are texel
;;; cubes, as a forged weapon is, links of iron with ember runes; they hang slack, and as the forge
;;; notices the player they draw taut and it strains against them: a chain jerks, shakes and spits
;;; sparks at its obelisk, light running up it. In a sacked town they are broken, hanging from the
;;; obelisks and the forge's pillars, the ward is gone and the forge is awake.

(defparameter *chain-link* '(14 9 3)
  "A link's length and width outside and its wire's thickness, in texels; links interlock, each
the next's length less two wires along.")
(defparameter *chain-sag* 0.22 "Metres a chain hangs below its straight line, slack.")
(defparameter *chain-taut* 0.85 "How much of its sag a chain loses as the forge has noticed the player.")
(defparameter *chain-pull* '(1.0 2.2)
  "Seconds between two jerks while the forge strains against its chains, least and most: one chain at
a time, each with its rattle (`forge-chain'), which lasts about 1.1 s.")
(defparameter *chain-pull-decay* 3.0 "How fast a jerk dies away, a second.")
(defparameter *chain-shake* '(0.0 0.03)
  "Metres a straining chain trembles: as the forge has noticed the player, and in a jerk's rattle.
Held still between jerks: up close a constant tremble popped its links by texels without a break.")
(defparameter *chain-tremble* 4.0
  "Times a second a straining chain's tremble runs along it: one wave the chain's length, so its
links move together and stay hooked (each jolting on its own, they came apart and flickered).")
(defparameter *chain-run-time* 0.45
  "Seconds the light of a jerk takes to run up a chain to its obelisk, riding the whip of its yank.")
(defparameter *chain-whip* '(0.18 0.09)
  "Metres the hump a jerk sends up a chain from the forge's end stands up off it: the yank's, and a
loud beat of its rattle's at its loudest. Runs at the speed of *CHAIN-RUN-TIME*.")
(defparameter *chain-whip-width* 0.22 "How long a whip's hump is, as a share of the chain's length.")
(defparameter *chain-whip-fade* 1.5 "How fast a whip dies away, a second, as it runs.")
(defparameter *chain-bounce* '(0.9 2.2 4.0)
  "A yanked chain's bounce: how much of its sag it loses at the yank, how many times a second it
bounces back, and how fast that dies away; it overshoots slack on the way.")
(defparameter *chain-swing* '(0.16 1.4 2.5)
  "A yanked chain's sideways swing at its middle: metres, swings a second, how fast it dies away.")
(defparameter *chain-glow* '(0.12 0.5 0.9)
  "Its runes' glow at rest, more as the forge has noticed the player, and more in a jerk.")
(defparameter *chain-iron* (vec 0.36 0.34 0.36) "Its links' iron.")
(defparameter *chain-pillar-hold* 0.85 "How far up its pillars, of their height, the chains take hold of the forge.")
(defparameter *forge-ward-colors*
  (list (vec 0.45 0.3 1.0) (vec 0.65 0.4 1.0) (vec 0.3 0.45 1.0) (vec 0.25 0.12 0.65) (vec 0.75 0.7 1.0))
  "The ward round the bound forge: an aurora in the blues and violets of Warded's (boss.lisp's
*WARD-COLORS*), a little bluer.")
(defparameter *forge-ward-radius* 1.9 "Metres from the forge's middle to its ward.")
(defparameter *forge-ward-height* '(0.7 1.4) "Its ward's height, the forge at rest and straining.")
(defparameter *forge-ward-strength* '(0.3 0.75) "Its ward's strength, the forge at rest and straining.")

(define-shader-entity forge-ward (aurora) ()
  (:documentation "The ward round the bound forge: an aurora drawn after the level, whose faces behind
it, drawn later, covered its light (it writes no depth)."))

(defmethod late-rank ((ward forge-ward)) 0.45)

(defvar *chain-meshes* NIL "Each chain's mesh, by its number of links: (vertex-array count length).")

(defun grid-quads (nu nv in-p x0 y0 z0 z1 quad &key (rune-p (constantly NIL)) (shades '(1.0 1.0 0.8 0.8 0.9 0.7)))
  "The faces of the cells (U V), U below NU and V below NV, that IN-P says are solid, each a texel
cube at X0 + U, Y0 + V, from Z0 to Z1, merged into runs: one face for each straight run of cells
along U (its faces across Z, and those up and down) or along V (those along X), so a link is tens of
faces, not hundreds. QUAD gets each face's corners, normal, shade (SHADES: +Z -Z -X +X +Y -Y) and rune
(RUNE-P of a cell, which breaks a run across Z)."
  (destructuring-bind (sz+ sz- sx- sx+ sy+ sy-) shades
    (flet ((runs (count along test fn)
             ;; FN of each run's first and last index along ALONG where TEST holds, breaking where
             ;; its key changes.
             (dotimes (across count)
               (let ((start NIL) (key NIL))
                 (dotimes (i (1+ along))
                   (let ((k (and (< i along) (funcall test i across))))
                     (when (and start (not (equal k key)))
                       (funcall fn start (1- i) across key)
                       (setf start NIL))
                     (when (and k (null start))
                       (setf start i key k))))))))
      ;; Across Z, and up and down: runs along U in each row V.
      (runs nv nu (lambda (u v) (and (funcall in-p u v) (list (if (funcall rune-p u v) 1.0 0.0))))
            (lambda (a b v key)
              (let ((xa (+ x0 a)) (xb (+ x0 b 1)) (ya (+ y0 v)) (yb (+ y0 v 1)) (rune (first key)))
                (funcall quad (list (list xa ya z1) (list xb ya z1) (list xb yb z1) (list xa yb z1)) '(0 0 1) sz+ rune)
                (funcall quad (list (list xb ya z0) (list xa ya z0) (list xa yb z0) (list xb yb z0)) '(0 0 -1) sz- rune))))
      (runs nv nu (lambda (u v) (and (funcall in-p u v) (not (funcall in-p u (1+ v))) '(T)))
            (lambda (a b v key) (declare (ignore key))
              (let ((xa (+ x0 a)) (xb (+ x0 b 1)) (y (+ y0 v 1)))
                (funcall quad (list (list xa y z1) (list xb y z1) (list xb y z0) (list xa y z0)) '(0 1 0) sy+ 0.0))))
      (runs nv nu (lambda (u v) (and (funcall in-p u v) (not (funcall in-p u (1- v))) '(T)))
            (lambda (a b v key) (declare (ignore key))
              (let ((xa (+ x0 a)) (xb (+ x0 b 1)) (y (+ y0 v)))
                (funcall quad (list (list xa y z0) (list xb y z0) (list xb y z1) (list xa y z1)) '(0 -1 0) sy- 0.0))))
      ;; Along X: runs along V in each column U.
      (runs nu nv (lambda (v u) (and (funcall in-p u v) (not (funcall in-p (1- u) v)) '(T)))
            (lambda (a b u key) (declare (ignore key))
              (let ((x (+ x0 u)) (ya (+ y0 a)) (yb (+ y0 b 1)))
                (funcall quad (list (list x ya z0) (list x ya z1) (list x yb z1) (list x yb z0)) '(-1 0 0) sx- 0.0))))
      (runs nu nv (lambda (v u) (and (funcall in-p u v) (not (funcall in-p (1+ u) v)) '(T)))
            (lambda (a b u key) (declare (ignore key))
              (let ((x (+ x0 u 1)) (ya (+ y0 a)) (yb (+ y0 b 1)))
                (funcall quad (list (list x ya z1) (list x ya z0) (list x yb z0) (list x yb z1)) '(1 0 0) sx+ 0.0)))))))

(defun chain-vertices (links)
  "LINKS interlocking links, alternately on edge and flat, the first on edge, along +X from 0, in texels: 9 floats a
corner (position about its link's middle, normal, the link's middle's share of the chain's length,
shade, rune). Returns them and the chain's length in texels."
  (destructuring-bind (len wid wire) *chain-link*
    (let* ((pitch (- len (* 2 wire)))
           (total (+ len (* pitch (1- links))))
           ;; A texel thinner than its wire is wide: its faces on whole texels, the holes' on half
           ;; ones, so no jolt lays two in one plane (they flickered).
           (z1 (/ (1- wire) 2.0))
           (out (make-array 0 :element-type 'single-float :adjustable T :fill-pointer T)))
      (flet ((in-ring (u v)
               (and (< -1 u len) (< -1 v wid)
                    ;; Its corners cut, for a rounder link; its hole.
                    (not (and (member u (list 0 (1- len))) (member v (list 0 (1- wid)))))
                    (not (and (<= wire u (- len wire 1)) (<= wire v (- wid wire 1))))))
             ;; The runes: the middle of each long side, on its faces.
             (rune-p (u v) (and (member v (list 0 (1- wid))) (<= 4 u (- len 5)))))
        (dotimes (i links)
          (let ((edge (evenp i)) (tc (/ (+ (/ len 2.0) (* i pitch)) total)))
            (grid-quads len wid #'in-ring (- (/ len 2.0)) (- (/ wid 2.0)) (- z1) z1
                        (lambda (corners normal shade rune)
                          ;; On edge, its width is across (Z) and its thickness up (Y): turned a
                          ;; quarter about its length. Swapping Y and Z mirrored it, which turned its
                          ;; faces inside out, and with back faces culled half of every other link
                          ;; went missing.
                          (flet ((turn (p) (if edge (list (first p) (- (third p)) (second p)) p)))
                            (dolist (k '(0 1 2 0 2 3))
                              (dolist (v (append (turn (nth k corners)) (turn normal) (list tc shade rune)))
                                (vector-push-extend (float v 0f0) out)))))
                        :rune-p #'rune-p)))
        (values (coerce out '(simple-array single-float (*))) total)))))

(defparameter *chain-eye* '(8 1 13 12 2)
  "An eye a chain is made fast to (CHAIN-EYE), in texels: the side and thickness of the rosette on
the stone, and the length out of it, height and wire of the eyelet standing out of the rosette, a
closed loop upright and square to the face, which the chain's first link, on edge, threads.")

(defun eye-vertices (part)
  "PART of an eye in texels, as CHAIN-VERTICES lays a link, X out of the stone from its face, Y up, Z
across: :ROSETTE, flat on the face, or :EYELET, a loop standing out of it in the X-Y plane, its cells as
a link's, turned the way its chain goes. Returns them and 64, the length its frame is drawn over (a
texel at 64 a metre)."
  (destructuring-bind (rosette thick len high wire) *chain-eye*
    (let ((out (make-array 0 :element-type 'single-float :adjustable T :fill-pointer T))
          (h (/ rosette 2.0)))
      (labels ((quad (corners normal shade)
                 (dolist (k '(0 1 2 0 2 3))
                   (dolist (v (append (nth k corners) normal (list 0.0 shade 0.0)))
                     (vector-push-extend (float v 0f0) out))))
               (box (x0 x1 y0 y1 z0 z1 &optional (skip ()))
                 (unless (member :z1 skip) (quad (list (list x0 y0 z1) (list x1 y0 z1) (list x1 y1 z1) (list x0 y1 z1)) '(0 0 1) 0.85))
                 (unless (member :z0 skip) (quad (list (list x1 y0 z0) (list x0 y0 z0) (list x0 y1 z0) (list x1 y1 z0)) '(0 0 -1) 0.85))
                 (unless (member :x0 skip) (quad (list (list x0 y0 z0) (list x0 y0 z1) (list x0 y1 z1) (list x0 y1 z0)) '(-1 0 0) 0.8))
                 (unless (member :x1 skip) (quad (list (list x1 y0 z1) (list x1 y0 z0) (list x1 y1 z0) (list x1 y1 z1)) '(1 0 0) 1.0))
                 (unless (member :y1 skip) (quad (list (list x0 y1 z1) (list x1 y1 z1) (list x1 y1 z0) (list x0 y1 z0)) '(0 1 0) 0.9))
                 (unless (member :y0 skip) (quad (list (list x0 y0 z0) (list x1 y0 z0) (list x1 y0 z1) (list x0 y0 z1)) '(0 -1 0) 0.7))))
        ;; The rosette, its back on the stone, its corners cut.
        (when (eq part :rosette)
          (box 0 thick (- h) h (+ 1 (- h)) (- h 1) '(:x0))
          (box 0 thick (+ 1 (- h)) (- h 1) (- h) h '(:x0)))
        ;; The eyelet: a closed loop of cells, U out of the stone, V up, a wire thick across.
        ;; Rounded outside and in: two texels off each outer corner, one into each of the hole's.
        (when (eq part :eyelet)
          (grid-quads len high
                      (lambda (u v)
                        (and (< -1 u len) (< -1 v high)
                             (<= 2 (+ (min u (- len 1 u)) (min v (- high 1 v))))
                             (let ((du (min (- u wire) (- len wire 1 u))) (dv (min (- v wire) (- high wire 1 v))))
                               (or (< du 0) (< dv 0) (= 0 (+ du dv))))))
                      thick (/ high -2.0) (/ wire -2.0) (/ wire 2.0)
                      (lambda (corners normal shade rune) (declare (ignore rune)) (quad corners normal shade))
                      :shades '(0.85 0.85 0.8 1.0 0.9 0.7))))
      (values (coerce out '(simple-array single-float (*))) 64))))

(defun eye-hole (face way)
  "The middle of the hole of the eyelet out of the stone at FACE, turned WAY (a unit, level)."
  (destructuring-bind (rosette thick len high wire) *chain-eye*
    (declare (ignore rosette high wire))
    (v+ face (v* way (/ (+ thick (/ len 2.0)) *texels-per-metre*)))))

(defun eye-end (hole other)
  "Where a chain from the eyelet whose hole's middle is HOLE toward OTHER ends: its end link's wire
(CHAIN-VERTICES: a link's first WIRE texels) through the middle of the hole, so the two interlock."
  (let ((wire (third *chain-link*)))
    (v- hole (v* (vunit (v- other hole)) (/ wire 2.0 *texels-per-metre*)))))

(defun chain-mesh (links)
  "The mesh of a chain of LINKS links, made once: its vertex array, its corners and its length in
texels; LINKS :ROSETTE or :EYELET is that part of an eye's (EYE-VERTICES)."
  (or (getf *chain-meshes* links)
      (multiple-value-bind (data total) (if (keywordp links) (eye-vertices links) (chain-vertices links))
        (let* ((vbo (make-instance 'vertex-buffer :buffer-data data :data-usage :static-draw))
               (stride (* 4 9))
               (vao (make-instance 'vertex-array :vertex-form :triangles
                                                 :bindings `((,vbo :size 3 :offset 0 :stride ,stride :index 0)
                                                             (,vbo :size 3 :offset 12 :stride ,stride :index 1)
                                                             (,vbo :size 1 :offset 24 :stride ,stride :index 2)
                                                             (,vbo :size 1 :offset 28 :stride ,stride :index 3)
                                                             (,vbo :size 1 :offset 32 :stride ,stride :index 4)))))
          (setf (getf *chain-meshes* links) (list vao (floor (length data) 9) total))))))

(define-shader-entity forge-chain (lit-entity renderable listener)
  ((from :initarg :from :reader chain-from :documentation "Where it is made fast: its obelisk's, or its own end's.")
   (to :initarg :to :reader chain-to :documentation "Its other end: the forge's pillar, or the floor.")
   (links :initarg :links :reader chain-links)
   (slack :initarg :slack :initform *chain-sag* :reader chain-slack :documentation "Metres it sags at rest.")
   (sag :initform 0.0 :accessor chain-sag)
   (shake :initform 0.0 :accessor chain-shake)
   (glow :initform (first *chain-glow*) :accessor chain-glow)
   (pull :initform 0.0 :accessor chain-pull :documentation "0 to 1: how hard the forge has just jerked it.")
   (rattle :initform NIL :accessor chain-rattle :documentation "Seconds into its rattle, while it rattles.")
   (envelope :initform NIL :accessor chain-envelope
             :documentation "The envelope of the rattle it plays (RATTLE-ENVELOPE).")
   (run :initform NIL :accessor chain-run :documentation "Seconds since a jerk's light set off up it, while it runs.")
   (clock :initform (random 100.0) :accessor chain-clock)
   (yank :initform NIL :accessor chain-yank :documentation "Seconds since it was last jerked, while it bounces and swings.")
   (swing-side :initform 1.0 :accessor chain-swing-side :documentation "Which way its swing first goes, 1 or -1.")
   (swing :initform 0.0 :accessor chain-swing :documentation "Metres its middle swings sideways now.")
   (wave-ages :initform (vec -1 -1 -1) :reader chain-wave-ages
              :documentation "Seconds each of its whips has run, -1 for none: up to three at once.")
   (wave-amps :initform (vec 0 0 0) :reader chain-wave-amps :documentation "Metres each whip stands up."))
  (:documentation "A chain binding the spellforge, its links texel cubes bent along a sag by its vertex shader."))

(defmethod initialize-instance :after ((chain forge-chain) &key)
  (setf (chain-sag chain) (chain-slack chain)))

(defun chain-links-between (a b)
  "How many links a chain from A to B takes, its sag allowed for."
  (destructuring-bind (len wid wire) *chain-link*
    (declare (ignore wid))
    (let ((texels (* (vdistance a b) 1.03 *texels-per-metre*)))
      ;; Odd, so its first and last links are on edge, threading the eyes at its ends.
      (let ((n (max 3 (1+ (round (- texels len) (- len (* 2 wire)))))))
        (if (evenp n) (1+ n) n)))))

(defun make-forge-chain (from to &key (slack *chain-sag*))
  (make-instance 'forge-chain :from (vcopy from) :to (vcopy to) :links (chain-links-between from to) :slack slack))

(define-shader-entity chain-eye (forge-chain) ()
  (:documentation "An iron eye on an obelisk or a forge's pillar that a chain hangs from: drawn as a
chain is (its links :EYE), straight out of the stone over a texel at 64 a metre, never strained."))

(defun make-chain-eye (container face out way)
  "Enter an eye on the stone at FACE, OUT the way out of the face: its rosette flat on it, its eyelet
standing out WAY (a unit, level), the way its chain goes, so the chain's end link threads it square.
Returns the middle of the eyelet's hole."
  (enter (make-instance 'chain-eye :from (vcopy face) :to (v+ face out) :links :rosette :slack 0.0) container)
  (enter (make-instance 'chain-eye :from (vcopy face) :to (v+ face way) :links :eyelet :slack 0.0) container)
  (eye-hole face way))

(defun level-way (from to)
  "The level unit from FROM toward TO."
  (let ((d (v- to from)))
    (setf (vy d) 0.0)
    (vunit d)))

(defun face-toward (centre half toward)
  "The middle of the face of a square upright, CENTRE its middle at a height and HALF its half-side,
that looks most toward TOWARD, and the way out of it: two values."
  (let* ((dx (- (vx toward) (vx centre))) (dz (- (vz toward) (vz centre)))
         (out (if (< (abs dz) (abs dx)) (vec (float-sign dx) 0 0) (vec 0 0 (float-sign dz)))))
    (values (v+ centre (v* out half)) out)))

(defmethod stage :after ((chain forge-chain) (area staging-area))
  (stage (first (chain-mesh (chain-links chain))) area))

(defparameter *obelisk-hold* 0.88 "How far up an obelisk, of its height, its chain is made fast.")

(defun ring-floor (centre radius)
  "The lowest floor under a ring RADIUS round CENTRE, within a metre under CENTRE's height (its top,
probed in 8 directions): a ward round a forge on a pedestal stands on the step its ring is over,
not in the air off the top."
  (let ((low (vy centre)))
    (loop for a from 0 below 8
          for x = (float (+ (vx centre) (* radius (cos (* a (/ pi 4))))) 0f0)
          for z = (float (+ (vz centre) (* radius (sin (* a (/ pi 4))))) 0f0)
          do (loop for y from (- (vy centre) 0.01) downto (- (vy centre) 1.0) by 0.05
                   for solid = (solid-at x (float y 0f0) z)
                   when solid
                     do (setf low (min low (aref solid 4)))
                        (return)))
    low))

(defun bind-forge (container forge obelisks point dh)
  "Chain FORGE to the obelisks with feet at OBELISKS, each to the pillar nearest it, POINT and DH
its frame (ADD-ALTAR), under its ward; in a sacked town, its chains broken and it awake."
  (destructuring-bind (ps ph px pz) *forge-pillars*
    ;; The middles of the obelisks and the pillars at the height their chains are made fast.
    (let* ((os (first *obelisk*))
           (anchors (destructuring-bind (os sections) *obelisk*
                      (declare (ignore os))
                      (loop for foot in obelisks
                            collect (v+ foot (vec 0 (* *obelisk-hold* sections ph) 0)))))
           (holds (loop for (sx sz) in '((-1 -1) (1 -1) (-1 1) (1 1))
                        collect (funcall point (* sx px) (+ dh (* ph *chain-pillar-hold*)) (* sz pz))))
           (sacked (equal (settlement-condition-name) "sacked"))
           (floor (vy (forge-base forge))))
      (dolist (centre anchors)
        (let* ((pillar (reduce (lambda (a b) (if (< (vdistance centre a) (vdistance centre b)) a b)) holds))
               ;; An eye on each face that looks most toward the other, its eyelet turned toward the
               ;; other's; the chain's end links through the middles of their holes.
               (faces (multiple-value-list (face-toward centre (/ os 2) pillar)))
               (pfaces (multiple-value-list (face-toward pillar (/ ps 2) centre)))
               (a-hole (make-chain-eye container (first faces) (second faces) (level-way (first faces) (first pfaces))))
               (p-hole (make-chain-eye container (first pfaces) (second pfaces) (level-way (first pfaces) (first faces))))
               (anchor (eye-end a-hole p-hole))
               (hold (eye-end p-hole a-hole)))
          (setf holds (remove pillar holds))
          (flet ((add (chain) (push chain (forge-chains forge)) (enter chain container))
                 ;; A broken end, hanging from the eyelet whose hole is AT a little toward TOWARD,
                 ;; down to the floor.
                 (stub (at toward)
                   (let* ((out (v- toward at)))
                     (setf (vy out) 0.0)
                     (let ((end (v+ at (v* (vunit out) 0.35))))
                       (setf (vy end) (+ floor 0.03))
                       (make-forge-chain (eye-end at end) end :slack 0.06)))))
            (if sacked
                (progn (add (stub a-hole p-hole)) (add (stub p-hole a-hole)))
                (add (make-forge-chain anchor hold))))))
      (if sacked
          (setf (forge-awake forge) T)
          (let ((ward (make-instance 'forge-ward :centre (let ((c (vcopy (forge-base forge))))
                                                           (setf (vy c) (ring-floor c *forge-ward-radius*))
                                                           c)
                                                 :radius *forge-ward-radius*
                                             :colors *forge-ward-colors* :spin 0.15)))
            (setf (aurora-height ward) (first *forge-ward-height*) (aurora-strength ward) (first *forge-ward-strength*)
                  (forge-ward forge) ward)
            (enter ward container))))))

(defparameter *forge-watch-reach* 8.0
  "Metres across from a bound forge within which a guard, idle at its post, turns to watch it.")

(defmethod post-facing ((guard guard))
  (let ((loc (location guard)) (best NIL) (best-d *forge-watch-reach*))
    (loop for forge across *forges*
          for at = (forge-base forge)
          for d = (sqrt (+ (expt (- (vx at) (vx loc)) 2) (expt (- (vz at) (vz loc)) 2)))
          when (and (forge-chains forge) (< d best-d))
            do (setf best at best-d d))
    (if best
        (atan (- (vx best) (vx loc)) (- (vz loc) (vz best)))
        (call-next-method))))

(defparameter *chain-rattle-volume* 0.7
  "A chain's rattle, as a share of `*forge-volume*'.")
(defparameter *chain-rattle-fallback*
  (coerce '(0.3 0.4 1.0 0.6 0.7 0.6 0.5 0.3 0.7 0.4 0.9 0.7 0.3 0.15 0.15 0.15 0.15 0.1 0.25 0.05 0.0)
          '(simple-array single-float (*)))
  "A rattle's loudness every 20th of a second, for a chain jerked with no sound to follow (no sound
server, or the clip not made): a jerked chain shakes and glows to the envelope of the variant of
`forge-chain' it plays (`sfx-envelopes', written by tools/make_sfx.py), so it rattles as it is heard.")
(defparameter *chain-rattle-peak* 0.7 "How loud, of its loudest, a rattle's beat must be to throw sparks.")

(defun rattle-envelope ()
  "The envelope of the variant of `forge-chain' the next PLAY-SOUND plays (its SFX-TURN), or
*CHAIN-RATTLE-FALLBACK*."
  (let* ((sfx (find-sound :forge-chain))
         (envelopes (and sfx (sfx-envelopes sfx))))
    (if envelopes
        (nth (mod (sfx-turn sfx) (length (sfx-files sfx))) envelopes)
        *chain-rattle-fallback*)))

(defun whip-chain (chain amp)
  "Send a whip AMP metres high up CHAIN from the forge's end, in its oldest slot."
  (let ((ages (chain-wave-ages chain)) (amps (chain-wave-amps chain)) (slot 0) (oldest -2.0))
    (dotimes (i 3)
      (let ((age (vref ages i)))
        (when (or (< age 0.0) (< oldest age))
          (setf slot i oldest (if (< age 0.0) 1000.0 age)))))
    (setf (vref ages slot) 0.0 (vref amps slot) (float amp 0f0))))

(defun step-yank (chain dt)
  "CHAIN's whips, bounce and swing DT seconds on; its sag's factor for the bounce, 1 at rest."
  ;; A whip is over once it has run past the obelisk's end.
  (let ((ages (chain-wave-ages chain)) (life (* 1.3 *chain-run-time*)))
    (dotimes (i 3)
      (let ((age (vref ages i)))
        (when (<= 0.0 age)
          (setf (vref ages i) (if (< (+ age dt) life) (+ age dt) -1.0))))))
  (let ((yank (chain-yank chain)))
    (cond ((null yank) (setf (chain-swing chain) 0.0) 1.0)
          (T
           (let ((a (+ yank dt)))
             (setf (chain-yank chain) (if (< a 3.0) a NIL))
             (destructuring-bind (amp rate damp) *chain-swing*
               (setf (chain-swing chain) (* (chain-swing-side chain) amp (exp (- (* damp a)))
                                            (sin (* 2.0 (float pi 0f0) rate a)))))
             (destructuring-bind (loss rate damp) *chain-bounce*
               (- 1.0 (* loss (exp (- (* damp a))) (cos (* 2.0 (float pi 0f0) rate a))))))))))

(defun jerk-chain (chain &key quiet)
  "The forge jerks CHAIN: it snaps taut and bounces, swings, a whip runs up it with a light on it,
sparks fly at its obelisk, and it rattles (QUIET: it shakes to its rattle unheard)."
  (let ((at (chain-from chain)))
    (whip-chain chain (first *chain-whip*))
    (setf (chain-yank chain) 0.0 (chain-swing-side chain) (if (< (random 1.0) 0.5) 1.0 -1.0))
    (setf (chain-pull chain) 1.0 (chain-run chain) 0.0
          (chain-rattle chain) 0.0 (chain-envelope chain) (rattle-envelope))
    (spray-sparks at (v- (chain-to chain) at) 7 :ramp :fire :speed '(1.0 2.6) :spread 0.7)
    (unless quiet
      (play-sound :forge-chain at (* *forge-volume* *chain-rattle-volume*)))))

(defun step-rattle (chain dt)
  "CHAIN's rattle DT seconds on: how loud it is now, 0 to 1 (0 once it is over), sparks flying at its
obelisk on each loud beat passed."
  (let ((env (chain-envelope chain)) (then (chain-rattle chain)))
    (if (not (and env then))
        0.0
        (let* ((now (+ then dt)) (n (length env))
               (x (* now *sfx-envelope-rate*)) (i (floor x)))
          (loop for k from (1+ (floor (* then *sfx-envelope-rate*))) to (min i (- n 2))
                when (and (<= *chain-rattle-peak* (aref env k)) (<= (aref env (1- k)) (aref env k))
                          (<= (aref env (1+ k)) (aref env k)))
                  do (let ((at (chain-from chain)))
                       (whip-chain chain (* (second *chain-whip*) (aref env k)))
                       (spray-sparks at (v- (chain-to chain) at) 4 :ramp :fire :speed '(0.8 2.0) :spread 0.8)))
          (cond ((< i (1- n))
                 (setf (chain-rattle chain) now)
                 (let ((f (- x i)))
                   (+ (* (- 1.0 f) (aref env i)) (* f (aref env (1+ i))))))
                (T (setf (chain-rattle chain) NIL) 0.0))))))

(defparameter *fight-pull* '(0.9 0.25)
  "Seconds between jerks as a forging at a bound forge begins, and at its release's approach: it
fights its chains harder and harder while its power is used.")
(defparameter *fight-shake* 0.025 "Metres its chains tremble as it heaves at them, by the release.")
(defparameter *fight-whip* 0.26 "Metres the whip each chain takes at the release stands up.")
(defparameter *fight-ward* '(2.4 1.3)
  "Its ward's height and strength at the release's flare; it rises toward them as the forge heaves.")

(defparameter *guard-startle-reach* 7.0 "Metres across from a bound forge within which its guards react to its struggle.")
(defparameter *guard-flinch-chance* 0.3 "The chance a guard near it flinches at each of its jerks.")
(defparameter *guard-startle-shove* 4.5
  "Metres a second a guard near it is knocked back from it after a forging's release, as the world runs again.")

(defun startle-guards (forge chance &optional shove)
  "The guards within *GUARD-STARTLE-REACH* of FORGE, not fighting, flinch, each with CHANCE; with
SHOVE they reel back from it too."
  (let ((base (forge-base forge)))
    (loop for creature across *creatures*
          when (and (typep creature 'guard) (not (dead creature)) (not (hunting-p creature))
                    (< (sqrt (+ (expt (- (vx (location creature)) (vx base)) 2)
                                (expt (- (vz (location creature)) (vz base)) 2)))
                       *guard-startle-reach*)
                    (< (random 1.0) chance))
            do (setf (stagger creature) *stagger-time*)
               (stop-walking creature (+ 0.5 (random 0.5)))
               (when shove
                 (push-creature creature (v- (location creature) base) *guard-startle-shove*)))))

(defun forging-here-p (forge)
  "True while a forging, or an undoing, runs at FORGE."
  (let ((ceremony *forging*))
    (and ceremony (eq (ceremony-forge ceremony) forge) *glyph-ring-time*)))

(defun strain-chains (forge dt)
  "Its chains and ward as it strains against them: slack at rest, taut and jerking as it has noticed
the player, and fighting them through a forging here, harder and harder to the release, when it
yanks them all at once. A broken one hangs still."
  (let* ((live (not (forge-awake forge)))
         (here (and live (forging-here-p forge)))
         (forging (and *forging* (not here)))
         (time (and here *glyph-ring-time*))
         (burst *glyph-ring-burst*)
         (heave (if (and here (not (forge-burst forge)))
                    (max 0.0 (min 1.0 (/ (- time 0.3) (max 0.1 (- burst 0.3)))))
                    0.0))
         (notice (if here 1.0 (forge-notice forge))))
    (setf (forge-ward-flare forge) (max 0.0 (- (forge-ward-flare forge) dt)))
    (unless here
      ;; The forging over, the world runs again: the guards near it reel back from the release.
      (when (forge-burst forge) (startle-guards forge 1.0 T))
      (setf (forge-burst forge) NIL))
    (cond ((and here (not (forge-burst forge)) (<= burst time))
           ;; The release: it yanks every chain at once.
           (setf (forge-burst forge) T (forge-ward-flare forge) 1.0)
           (loop for chain in (forge-chains forge)
                 for first = T then NIL
                 do (jerk-chain chain :quiet (not first))
                    (whip-chain chain *fight-whip*)
                    (let ((at (chain-from chain)))
                      (spray-sparks at NIL 16 :ramp :fire :speed '(1.5 3.5) :spread 0.9))))
          ;; It jerks one chain at a time while it strains, faster as it fights through a forging.
          ((and live (< 0.5 notice) (not forging) (not (forge-burst forge)) (forge-chains forge)
                (<= (decf (forge-jerk-timer forge) dt) 0.0))
           (setf (forge-jerk-timer forge)
                 (if here
                     (destructuring-bind (slow fast) *fight-pull*
                       (* (+ slow (* (- fast slow) heave)) (+ 0.7 (random 0.6))))
                     (destructuring-bind (lo hi) *chain-pull*
                       (+ lo (random (- hi lo))))))
           (let ((chains (forge-chains forge)))
             (jerk-chain (nth (random (length chains)) chains)))
           (unless here (startle-guards forge *guard-flinch-chance*))))
    (dolist (chain (forge-chains forge))
      (incf (chain-clock chain) dt)
      (when live
        (destructuring-bind (rest noticed jerk) *chain-glow*
          (destructuring-bind (shake-noticed shake-jerk) *chain-shake*
            (setf (chain-pull chain) (max 0.0 (- (chain-pull chain) (* *chain-pull-decay* dt))))
            (when (chain-run chain)
              (let ((run (+ (chain-run chain) dt)))
                (setf (chain-run chain) (if (< run *chain-run-time*) run NIL))))
            ;; It snaps taut as it is jerked, and shakes and glows as loud as its rattle is heard.
            (let ((pull (chain-pull chain)) (rattle (step-rattle chain dt)) (bounce (step-yank chain dt)))
              (setf (chain-sag chain) (* (chain-slack chain) (- 1.0 (* *chain-taut* notice)) bounce)
                    (chain-shake chain) (if forging
                                            0.0
                                            (+ (* shake-noticed notice) (* shake-jerk rattle) (* *fight-shake* heave)))
                    (chain-glow chain) (+ rest (* noticed notice) (* jerk (max pull rattle (* 0.6 heave))))))))))
    ;; Its ward rises as it strains, higher as it fights a forging here and flaring at the release;
    ;; it gives way to a forging's own light at another forge.
    (let ((ward (forge-ward forge)))
      (when ward
        (let ((pull (reduce #'max (forge-chains forge) :key #'chain-pull :initial-value 0.0))
              (up (max (* 0.45 heave) (forge-ward-flare forge))))
          (destructuring-bind (h0 h1) *forge-ward-height*
            (destructuring-bind (s0 s1) *forge-ward-strength*
              (destructuring-bind (fh fs) *fight-ward*
                (setf (aurora-height ward) (+ h0 (* (- h1 h0) (min 1.0 (+ notice (* 0.3 pull)))) (* (- fh h1) up))
                      (aurora-strength ward) (if forging
                                                 (max 0.0 (- (aurora-strength ward) (* 2.0 dt)))
                                                 (+ (min s1 (+ s0 (* (- s1 s0) notice) (* 0.15 pull)))
                                                    (* (- fs s1) up))))))))))))

(defmethod render ((chain forge-chain) (program shader-program))
  (destructuring-bind (vao count total) (chain-mesh (chain-links chain))
    (setf (uniform program "view_matrix") (view-matrix)
          (uniform program "projection_matrix") (projection-matrix))
    (set-fog-uniforms program)
    (setf (uniform program "light_snap") 0.0 (uniform program "light_bands") 0.0
          (uniform program "from_point") (chain-from chain)
          (uniform program "to_point") (chain-to chain)
          (uniform program "sag") (float (chain-sag chain) 0f0)
          (uniform program "texel") (float (/ (vdistance (chain-from chain) (chain-to chain)) total) 0f0)
          (uniform program "shake") (float (chain-shake chain) 0f0)
          (uniform program "swing") (float (chain-swing chain) 0f0)
          (uniform program "tremble") (float *chain-tremble* 0f0)
          (uniform program "wave_age") (chain-wave-ages chain)
          (uniform program "wave_amp") (chain-wave-amps chain)
          (uniform program "wave_speed") (float (/ 1.0 *chain-run-time*) 0f0)
          (uniform program "wave_width") (float *chain-whip-width* 0f0)
          (uniform program "wave_fade") (float *chain-whip-fade* 0f0)
          (uniform program "clock") (float (chain-clock chain) 0f0)
          (uniform program "iron") *chain-iron*
          (uniform program "rune_color") *forge-light-color*
          (uniform program "rune_glow") (float (chain-glow chain) 0f0)
          (uniform program "run_at") (float (if (chain-run chain) (- 1.0 (/ (chain-run chain) *chain-run-time*)) -1.0) 0f0))
    (render-array vao :vertex-count count)))

(define-class-shader (forge-chain :vertex-shader)
  "layout (location = 0) in vec3 position;
layout (location = 1) in vec3 in_normal;
layout (location = 2) in float in_t;
layout (location = 3) in float in_shade;
layout (location = 4) in float in_rune;
uniform mat4 view_matrix;
uniform mat4 projection_matrix;
uniform vec3 from_point;
uniform vec3 to_point;
uniform float sag;
uniform float texel;
uniform float shake;
uniform float clock;
uniform float tremble;
uniform float swing;
uniform vec3 wave_age;
uniform vec3 wave_amp;
uniform float wave_speed;
uniform float wave_width;
uniform float wave_fade;
out vec3 v_world_position;
out vec3 v_view_position;
out vec3 v_normal;
out float v_shade;
out float v_rune;
out float v_t;
out vec3 v_light_position;

// Where the chain hangs at T along it, on its sag.
vec3 hang_at(float t){
  return from_point + (to_point - from_point) * t - vec3(0.0, sag * 4.0 * t * (1.0 - t), 0.0);
}

// How far, in metres, it is bent off its sag at T, up and to the side: the forge's straining, a
// tremble running along it, its swing and the whips running up it; held at both ends. Smooth along
// it, so neighbouring links move together and stay hooked through each other.
vec2 bend_at(float t){
  float held = smoothstep(0.0, 0.12, t) * smoothstep(0.0, 0.12, 1.0 - t);
  float lift = shake * held * sin(6.2832 * (clock * tremble + t));
  float sway = shake * held * sin(6.2832 * (clock * tremble * 1.37 + t * 1.3) + 1.7)
             + swing * 4.0 * t * (1.0 - t);
  for (int i = 0; i < 3; i++){
    float a = wave_age[i];
    float x = (t - (1.0 - a * wave_speed)) / wave_width;
    float g = step(0.0, a) * wave_amp[i] * exp(-x * x) * exp(-a * wave_fade) * held;
    lift += g;
    sway += 0.35 * g * (1.0 - 2.0 * mod(float(i), 2.0));
  }
  return vec2(lift, sway);
}

void main(){
  vec3 d = to_point - from_point;
  float t = in_t;
  vec3 p = hang_at(t);
  // The sag's frame, which the bend is measured in.
  vec3 along0 = normalize(d - vec3(0.0, sag * 4.0 * (1.0 - 2.0 * t), 0.0));
  vec3 side0 = normalize(cross(along0, vec3(0.0, 1.0, 0.0)));
  vec3 up0 = cross(side0, along0);
  // Each link turned along the bent chain where it is, not slid off it, so they stay hooked.
  float e = 0.01;
  vec2 b0 = bend_at(t - e);
  vec2 b1 = bend_at(t + e);
  vec3 along = normalize(hang_at(t + e) + up0 * b1.x + side0 * b1.y - hang_at(t - e) - up0 * b0.x - side0 * b0.y);
  vec3 side = normalize(cross(along, vec3(0.0, 1.0, 0.0)));
  vec3 up = cross(side, along);
  // Bent by whole texels.
  vec2 b = bend_at(t);
  vec3 bend = (up0 * floor(b.x / texel + 0.5) + side0 * floor(b.y / texel + 0.5)) * texel;
  vec3 shape = (along * position.x + up * position.y + side * position.z) * texel;
  vec3 world = p + bend + shape;
  // Lit where it hangs unbent: a texel's move beside a brazier or the forge's lamp stepped its light.
  v_light_position = p + shape;
  vec4 view_position = view_matrix * vec4(world, 1.0);
  gl_Position = projection_matrix * view_position;
  v_world_position = world;
  v_view_position = view_position.xyz;
  v_normal = along * in_normal.x + up * in_normal.y + side * in_normal.z;
  v_shade = in_shade;
  v_rune = in_rune;
  v_t = t;
}")

(define-class-shader (forge-chain :fragment-shader)
  "in vec3 v_world_position;
in vec3 v_view_position;
in vec3 v_normal;
in float v_shade;
in float v_rune;
in float v_t;
in vec3 v_light_position;
uniform vec3 iron;
uniform vec3 rune_color;
uniform float rune_glow;
uniform float run_at;
out vec4 color;

void main(){
  vec3 n = normalize(v_normal);
  vec3 p = v_light_position;
  vec3 light = band_light(light_at(snap_position(p), n, 1.0, p + n * 0.05));
  vec3 lamp = lamp_part(light);
  vec3 surface = iron * v_shade;
  // Its runes glow, a jerk's light running up it link by link to its obelisk.
  float run = max(0.0, 1.0 - abs(v_t - run_at) * 7.0);
  float glow = v_rune * (rune_glow + 1.5 * run) + 0.35 * run;
  color = vec4(fog_lit(surface * (light - lamp), surface * lamp + rune_color * glow, length(v_view_position)), 1.0);
}")


;;; The cult's forges: a forge free in the dungeon has the cult's offerings round it, candles on its
;;; dais, skulls, a bowl of blood and bones, and blood in its floor ring (LAY-FORGE-BLOOD). One
;;; generated sheet, art/forge/cult-props-1.png (art/prompts/forge-cult-props.txt), sliced at 64 a
;;; metre; its slumped cultist is left out.

(define-asset (hexmaw cult-candles) image #p"sprites/cult/candles.png" :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw cult-skulls) image #p"sprites/cult/skulls.png" :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw cult-bowl) image #p"sprites/cult/bowl.png" :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw cult-bones) image #p"sprites/cult/bones.png" :min-filter :nearest :mag-filter :nearest)

(defparameter *cult-props*
  '((candles 1.45 T 1.12) (candles -1.45 T 1.12) (candles 1.45 T -1.12) (candles -1.45 T -1.12)
    (bowl 0.7 T 1.05) (skulls -1.15 NIL 1.85) (bones 1.55 NIL 1.85)
    (bones -0.35 NIL -1.95))
  "The cult's offerings round a free forge, in its frame (X its right as one faces its maw, Z toward
its maw): each a prop, X, T on its dais or NIL on the floor, and Z. The candles on the dais's corners,
the bowl before its maw, the rest round it.")
(defparameter *cult-candle-fps* 8.0 "Frames a second of the candles' flicker.")
(defparameter *cult-blood* '((0.0 2.15) (-1.7 1.6) (2.05 0.35) (-1.95 -1.15) (1.0 -1.95))
  "Where blood was spilt in a free forge's floor ring, in its frame (X, Z).")
(defparameter *cult-blood-drops* 30 "Drops in each of those.")

(define-shader-entity cult-prop (billboard)
  ((frames :initarg :frames :initform 1 :reader prop-frames)
   (age :initform (random 10.0) :accessor prop-age))
  (:documentation "One of the cult's offerings at a forge: a sprite lit as the monsters are, turned to
face the camera; candles flicker while the world runs."))

(define-handler (cult-prop tick) (dt)
  (unless (frozen-p) (incf (prop-age cult-prop) dt))
  (let ((camera (camera (scene +main+))))
    (when (typep camera 'fps-camera)
      (!qfrom-angle (orientation cult-prop) +vy+ (- (vy (rotation camera))))))
  (let ((atlas (atlas cult-prop)) (frames (prop-frames cult-prop)))
    (strip-uv (frame-uv cult-prop) atlas (mod (floor (* (prop-age cult-prop) *cult-candle-fps*)) frames) frames)))

(defun dress-forge (container base yaw)
  "The cult's offerings round the free forge standing at BASE, its maw toward YAW."
  (let ((point (forge-frame base yaw)) (dh (third *forge-dais*)))
    (loop for (prop x on-dais z) in *cult-props*
          do (let* ((atlas (read-atlas (format NIL "sprites/cult/~(~a~).lisp" prop)))
                    (height (/ (getf atlas :cell-height) 64.0)))
               (enter (make-instance 'cult-prop
                                     :texture (// 'hexmaw (intern (format NIL "CULT-~:@(~a~)" prop) '#:hexmaw))
                                     :atlas atlas :frames (getf atlas :frames) :sprite-height height
                                     :location (funcall point x (if on-dais dh 0.0) z))
                      container)))))

(defun lay-forge-blood ()
  "Blood spilt in every free forge's floor ring, as a level is built (SETUP-SCENE; not a load, whose
blood is the save's)."
  (when *blood-pool*
    (loop for forge across *forges*
          unless (or (forge-bare forge) (forge-chains forge) (forge-awake forge))
            do (let ((point (forge-frame (forge-base forge) (forge-yaw forge))))
                 (loop for (x z) in *cult-blood*
                       do (spray-blood (v+ (funcall point x 0.0 z) (vec 0 0.3 0)) 0 0 *cult-blood-drops*
                                       :speed '(0.4 1.2)))))))
