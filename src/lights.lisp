(in-package #:hexmaw)

;;; Point lights for the lit shaders (LIT-ENTITY in greybox.lisp): the level and
;;; billboards. Effects and the HUD stay unlit; fire is its own light. A light is a
;;; LAMP in *LAMPS*, which the level rebuilds. Each frame GATHER-LIGHTS drops the lamps
;;; the fog hides (lamp light carries to *LAMP-FOG-END*, further than ambient light),
;;; sorts the rest nearest first, and writes up to *MAX-LIGHTS* of them into the
;;; LAMP-BLOCK uniform buffer that every lit shader reads.

(defparameter *ambient-color* (vec 0.65 0.63 0.67)
  "Light on every surface, from no direction. It multiplies the face shading, so 0.65 keeps
the hall about as bright as with Trial's renderer at 0.5.")
(defvar *ambient-scale* 1.0
  "What share of *AMBIENT-COLOR* is sent: less while a boss's arena is guttered (turn.lisp).
Set back to 1 as a level is cleared.")
(defvar *world-light* 1.0
  "What share of the ambient light and of every lamp but an altar's is sent: less while a rune is
forged (forging.lisp), so the forge is the room's light.")
(defparameter *light-falloff* 2.0 "Metres from a light at which it is down to half.")
;; Retro looks, per kind of surface: the world grid, in metres, light is worked out on
;; (blocky pools), and brightness steps per unit of light (rings). 0 turns either off.
(defparameter *wall-light-snap* 0.0)
(defparameter *wall-light-bands* 0.0)
(defparameter *sprite-light-snap* 0.0)
(defparameter *sprite-light-bands* 0.0)
(defparameter *torch-color* (vec 1.3 0.8 0.4))
(defparameter *torch-radius* 7.0)
(defparameter *torch-flicker* 0.12 "How far a torch's brightness wavers, as a fraction.")
(defparameter *torch-size* 0.96
  "Height of the torch sprite, flame tip to handle end, in metres. 0.96 makes the unlit
torch 0.69 m, at about 135 art pixels per metre.")
(defparameter *torch-stand-off* 0.1
  "Metres from the wall to the torch's centre line: more than half the sprite's width, so
the sprite, which turns to face the camera, doesn't sink into the wall seen from the side.")
(defparameter *torch-wall-reach* 1.0
  "How far from where a torch is placed ADD-TORCH looks for a wall to hang it on.")
(defparameter *bolt-light-color* (vec 1.5 0.8 0.3))
(defparameter *bolt-light-radius* 4.0)

;; The size of LAMP-BLOCK's light array (greybox.lisp); change both together and restart.
(defparameter *max-lights* 128)

(defclass lamp ()
  ((location :initarg :location :accessor location)
   (color :initarg :color :accessor color)
   (radius :initarg :radius :accessor radius)
   (flicker :initarg :flicker :initform 0.0 :accessor flicker
            :documentation "How far the brightness wavers, as a fraction; 0 for steady.")
   (flicker-phase :initform (random 100.0) :reader flicker-phase)
   (altar :initarg :altar :initform NIL :reader lamp-altar
          :documentation "An altar's lamp, out while the spellforge is used (LAMP-BRIGHTNESS).")
   (source :initarg :source :initform NIL :reader source
           :documentation "Entity the lamp follows; it goes out when the entity leaves the scene.")
   (camera-distance :initform 0.0 :accessor camera-distance
                    :documentation "Metres from the camera, as of the last GATHER-LIGHTS.")
   (room-a :initform NIL :accessor room-a
           :documentation "The room it stands in, or the first room of the portal it is in.")
   (room-b :initform NIL :accessor room-b
           :documentation "The second room of the portal it is in.")
   (located :initform NIL :accessor located
            :documentation "True once ROOM-A and ROOM-B are found; a lamp with a source is found again every frame.")))

(defvar *torch-points* (make-array 0 :adjustable T :fill-pointer T)
  "Where each torch's flame burns, for its crackle (UPDATE-AMBIENCE). CLEAR-LEVEL empties it.")

(defvar *lamps* (make-array 0 :adjustable T :fill-pointer T)
  "Every light in the level. BUILD-LEVEL empties it.")

(defun add-lamp (location color radius &key (flicker 0.0) source altar)
  (let ((lamp (make-instance 'lamp :location (vcopy location) :color (vcopy color)
                                   :radius (float radius 0f0) :flicker (float flicker 0f0)
                                   :source source :altar altar)))
    (vector-push-extend lamp *lamps*)
    lamp))

(defun remove-lamp (lamp)
  "Put LAMP out: take it out of *LAMPS*, if it is still there."
  (let ((at (position lamp *lamps*)))
    (when at
      (replace *lamps* *lamps* :start1 at :start2 (1+ at))
      (decf (fill-pointer *lamps*)))))

;;; Torches: a burning torch in an iron collar, one camera-facing sprite standing off the
;;; wall, and a flickering lamp in the flame. Like the effects, it is fullbright.

(define-fx-animation torch "sprites/torch/torch" :fps 10 :loop T :size *torch-size*)
;; The torch with no flame, its cells as the burning one's (tools/overlay_strip.py --base-only): an
;; arena's torches until its boss wakes (entrance.lisp).
(define-fx-animation torch-unlit "sprites/torch/unlit" :fps 1 :loop T :size *torch-size*)

;; The wyrm theme's torch: a bronze serpent sconce burning venom green, as the Wyrm's braziers do (its
;; cells as the torch's, tools/overlay_strip.py over the torch's flame turned green).
(define-fx-animation serpent-sconce "sprites/torch/serpent" :fps 10 :loop T :size *torch-size*)

;; The maw theme's: an iron sconce under a crown of fangs, the torch's own flame in the crown.
(define-fx-animation crown-sconce "sprites/torch/crown" :fps 10 :loop T :size *torch-size*)

(defparameter *torch-looks*
  '((:torch torch *torch-color* :fire)
    (:serpent serpent-sconce *serpent-color* :wildfire)
    (:crown crown-sconce *torch-color* :fire))
  "Each look a torch may have (ADD-TORCH's LOOK): its animation, the variable holding its lamp's colour,
and its embers' spark ramp.")
(defparameter *serpent-color* (vec 0.55 1.45 0.45) "A serpent sconce's lamp: the Wyrm's venom green.")

(define-shader-entity torch (fx-sprite)
  ((lamp :initform NIL :accessor torch-lamp :documentation "The lamp in its flame.")
   (embers :initform NIL :accessor torch-embers :documentation "Its ember source (*EMBER-SOURCES*).")
   (lit :initform T :accessor torch-lit :documentation "Burning; NIL put out (SET-TORCH-LIT).")
   (hue :initform *torch-color* :initarg :hue :accessor torch-hue :documentation "Its lamp's colour, lit full."))
  (:documentation "A wall torch. Unlike other effects, it stays through RESET-RUN."))

(defvar *torches* (make-array 0 :adjustable T :fill-pointer T)
  "Every torch in the level. CLEAR-LEVEL empties it.")

(defvar *unlit-torch-points* ()
  "The *TORCH-POINTS* of the torches put out, which crackle no more (UPDATE-AMBIENCE).")

(defun set-torch-lit (torch lit &optional (light (if lit 1.0 0.0)))
  "Light TORCH or put it out: its flame, embers and crackle; its lamp at LIGHT of a torch's colour."
  (let ((point (location (torch-lamp torch)))
        (embers (torch-embers torch)))
    (unless (eq (not lit) (not (torch-lit torch)))
      (setf (torch-lit torch) lit)
      (swap-animation torch (find-fx-animation (if lit 'torch 'torch-unlit)))
      (if lit
          (setf *unlit-torch-points* (delete point *unlit-torch-points*))
          (pushnew point *unlit-torch-points*))
      ;; Its next ember is a moment off once lit, never while out.
      (when embers
        (setf (aref embers 6) (if lit (random (max 0.01 (aref embers 8))) most-positive-single-float))))
    (light-torch torch light)))

(defun light-torch (torch k)
  "TORCH's lamp at K of a torch's light."
  (let ((color (color (torch-lamp torch))))
    (setf (vx color) (* k (vx (torch-hue torch)))
          (vy color) (* k (vy (torch-hue torch)))
          (vz color) (* k (vz (torch-hue torch))))))

;; Turned only about +Y, as a billboard is, so it stands upright when the view tilts.
(define-handler (torch tick :after) ()
  (let ((camera (camera (scene +main+))))
    (when (typep camera 'fps-camera)
      (!qfrom-angle (orientation torch) +vy+ (- (vy (rotation camera)))))))

(defun wall-near (x y z reach)
  "The wall face nearest X Y Z along +-X or +-Z within REACH metres: its distance and the
X and Z of its outward normal, or NIL. Wedges don't count: a torch hangs on a square wall."
  (let ((best reach) nx nz)
    (loop for s across *solids*
          do (when (and (= 0 (solid-cut s)) (not (solid-hidden-p s)) (< (aref s 1) y (aref s 4)))
               (when (< (aref s 2) z (aref s 5))
                 (let ((west (- x (aref s 3))) (east (- (aref s 0) x)))
                   (when (< 0 west best) (setf best west nx 1.0 nz 0.0))
                   (when (< 0 east best) (setf best east nx -1.0 nz 0.0))))
               (when (< (aref s 0) x (aref s 3))
                 (let ((north (- z (aref s 5))) (south (- (aref s 2) z)))
                   (when (< 0 north best) (setf best north nx 0.0 nz 1.0))
                   (when (< 0 south best) (setf best south nx 0.0 nz -1.0))))))
    (when nx (values best nx nz))))

(defun add-torch (container x y z &key (look :torch))
  "A torch whose flame stands on X Y Z, moved to *TORCH-STAND-OFF* from the nearest wall
within *TORCH-WALL-REACH*, if there is one, in LOOK (*TORCH-LOOKS*)."
  (multiple-value-bind (distance nx nz) (wall-near x y z *torch-wall-reach*)
    (when distance
      (setf x (+ x (* nx (- *torch-stand-off* distance)))
            z (+ z (* nz (- *torch-stand-off* distance)))))
    ;; The sprite is centred on its location; the flame's base is :OVERLAY-BOTTOM rows
    ;; down from its top (tools/overlay_strip.py), and the lamp halfway up the flame.
    (destructuring-bind (name hue ramp) (rest (assoc look *torch-looks*))
     (let* ((animation (find-fx-animation name))
           (hue (symbol-value hue))
           (atlas (animation-atlas animation))
           (base (/ (getf atlas :overlay-bottom) (getf atlas :cell-height)))
           (torch (make-instance 'torch :animation animation :hue hue
                                        :location (vec x (+ y (* (- base 0.5) *torch-size*)) z))))
      (add-torch-embers x y z (* base *torch-size*) ramp)
      (setf (torch-embers torch) (aref *ember-sources* (1- (fill-pointer *ember-sources*)))
            (torch-lamp torch) (add-lamp (vec x (+ y (* 0.5 base *torch-size*)) z) hue *torch-radius*
                                         :flicker *torch-flicker*))
      (vector-push-extend (location (torch-lamp torch)) *torch-points*)
      (vector-push-extend torch *torches*)
      (enter torch container)
      torch))))

(defun attach-glow (source color radius)
  "Light SOURCE, an entity, with a lamp that follows it until it leaves the scene."
  (add-lamp (location source) color radius :source source))

;;; Flicker runs on its own clock, *LIGHT-CLOCK* (greybox.lisp, which the level's embers read).

(defun advance-light-clock (dt)
  (incf *light-clock* (float dt 0f0))
  (when (< #.(float (* 2 pi) 0f0) *light-clock*)
    (decf *light-clock* #.(float (* 2 pi) 0f0))))

(defun lamp-brightness (lamp)
  "How bright LAMP is now, from its flicker: steady while the world is frozen."
  (let ((p (flicker-phase lamp))
        (time *light-clock*))
    (cond ((and (lamp-altar lamp) (eq *game-state* :forge))
           ;; Out behind the forge's panel: its glow lit the wall behind it.
           0.0)
          ((lamp-altar lamp)
           ;; The forge's own, and the forging's: the room's light while a rune is forged.
           (if (frozen-p) 1.0 (+ 1.0 (* (flicker lamp) (sin (+ (* time 9.0) p))))))
          ((frozen-p)
           (float *world-light* 0f0))
          (T
           (+ 1.0 (* (flicker lamp) (+ (* 0.6 (sin (+ (* time 9.0) p)))
                                       (* 0.4 (sin (+ (* time 23.0) (* 2 p)))))))))))

;;; Each frame: follow sources, drop lamps whose source has gone or that the fog hides,
;;; sort the rest by distance and send the nearest. Nothing here allocates once
;;; *LIT-LAMPS* has grown to the level's lamp count.

(defvar *lit-lamps* (make-array 0 :adjustable T :fill-pointer T)
  "The lamps that can light something visible this frame, nearest first.")
(defvar *light-color* (vec3) "Scratch: colour of the light being sent.")

(defun locate-lamp (lamp)
  "Find the rooms LAMP shines in directly (rooms.lisp)."
  (let ((at (location lamp)))
    (multiple-value-bind (a b) (rooms-at (vx at) (vy at) (vz at))
      (setf (room-a lamp) a (room-b lamp) b (located lamp) T))))

(defun update-lamps ()
  "Move lamps with a source onto it, remove those whose source left the scene, and find
the rooms of those that moved or are new."
  (let ((j 0))
    (loop for lamp across *lamps*
          for source = (source lamp)
          do (cond ((null source)
                    (unless (located lamp) (locate-lamp lamp))
                    (setf (aref *lamps* j) lamp) (incf j))
                   ((container source)
                    (v<- (location lamp) (location source))
                    (locate-lamp lamp)
                    (setf (aref *lamps* j) lamp) (incf j))))
    (shrink-vector *lamps* j)))

(declaim (inline sphere-in-view-p))
(defun sphere-in-view-p (dx dy dz r cos-yaw sin-yaw cos-pitch sin-pitch tan-x tan-y)
  "True if the sphere of radius R at DX DY DZ from an FPS camera, turned by the cosines
and sines of its yaw and pitch, reaches into its view frustum, whose sides are TAN-X and
TAN-Y out per metre ahead. The near and far planes don't count."
  (declare (type single-float dx dy dz r cos-yaw sin-yaw cos-pitch sin-pitch tan-x tan-y))
  ;; Into view space as the camera does it (Trial's PROJECT-VIEW for an FPS-CAMERA): turn
  ;; about Y by the yaw, then about X by the pitch. AHEAD is the distance along the view.
  (let* ((x (+ (* cos-yaw dx) (* sin-yaw dz)))
         (z (- (* cos-yaw dz) (* sin-yaw dx)))
         (y (- (* cos-pitch dy) (* sin-pitch z)))
         (ahead (- (+ (* sin-pitch dy) (* cos-pitch z)))))
    (and (< (- r) ahead)
         (< (- (abs x) (* ahead tan-x)) (* r (sqrt (+ 1 (* tan-x tan-x)))))
         (< (- (abs y) (* ahead tan-y)) (* r (sqrt (+ 1 (* tan-y tan-y))))))))

(defparameter *portal-culling* T
  "True to send only lamps that light a room the camera could see through doorways (SEE-ROOMS). Lamps
on another storey, behind floors and walls, were sent whenever their light pointed into the view:
25 of the 31 sent in one view, 6 ms of GPU a frame.")
(defvar *view-stamp* 0 "Counts SEE-ROOMS's walks: a room whose SEEN is this one could be seen now.")
(defvar *view-queue* (make-array 64 :adjustable T :fill-pointer 0) "SEE-ROOMS's rooms to walk from.")

(defun see-rooms (eye reach cos-yaw sin-yaw cos-pitch sin-pitch tan-x tan-y)
  "Mark (SEEN) every room the camera at EYE could see: its own, and those beyond each doorway that
reaches into the view within REACH, walked on from there. Conservative: a doorway in view behind a wall
still counts. NIL if the camera is in no room, so nothing is culled."
  (declare (type single-float reach cos-yaw sin-yaw cos-pitch sin-pitch tan-x tan-y))
  (multiple-value-bind (a b) (rooms-at (vx eye) (vy eye) (vz eye))
    (unless (or a b) (return-from see-rooms NIL))
    (let ((stamp (incf *view-stamp*)) (queue *view-queue*))
      (shrink-vector queue)
      (when a (setf (seen a) stamp) (vector-push-extend a queue))
      (when b (setf (seen b) stamp) (vector-push-extend b queue))
      (loop with i = 0
            while (< i (fill-pointer queue))
            do (let ((room (aref queue i)))
                 (incf i)
                 (dolist (portal (portals room))
                   (let* ((box (box portal))
                          (cx (* 0.5 (+ (aref box 0) (aref box 3))))
                          (cy (* 0.5 (+ (aref box 1) (aref box 4))))
                          (cz (* 0.5 (+ (aref box 2) (aref box 5))))
                          (r (* 0.5 (sqrt (+ (expt (- (aref box 3) (aref box 0)) 2)
                                             (expt (- (aref box 4) (aref box 1)) 2)
                                             (expt (- (aref box 5) (aref box 2)) 2))))))
                     (declare (type single-float cx cy cz r))
                     (when (and (loop for other in (rooms portal) thereis (/= stamp (seen other)))
                                (< (box-distance box eye) reach)
                                (sphere-in-view-p (- cx (vx eye)) (- cy (vy eye)) (- cz (vz eye)) r
                                                  cos-yaw sin-yaw cos-pitch sin-pitch tan-x tan-y))
                       (dolist (other (rooms portal))
                         (unless (= stamp (seen other))
                           (setf (seen other) stamp)
                           (vector-push-extend other queue))))))))
      T)))

(defun lamp-seen-p (lamp)
  "True if LAMP can light a room SEE-ROOMS marked: one it stands in, or one beyond a doorway out of
those within its radius (as PUT-LAMP-ROOMS sends them). One in no room lights everything."
  (let ((a (room-a lamp)) (b (room-b lamp)) (stamp *view-stamp*))
    (or (not (or a b))
        (and a (= stamp (seen a)))
        (and b (= stamp (seen b)))
        (flet ((beyond (room)
                 (and room
                      (dolist (portal (portals room))
                        (when (and (< (box-distance (box portal) (location lamp)) (radius lamp))
                                   (loop for other in (rooms portal) thereis (= stamp (seen other))))
                          (return T))))))
          (or (beyond a) (beyond b))))))

(defun sort-lit-lamps (camera)
  "Fill *LIT-LAMPS* with the lamps that can light something CAMERA sees closer than the
fog's far end for lamp light, nearest first. A lamp further than that plus its radius
only lights fogged-out surfaces, and one whose light lies wholly outside the view
lights nothing on screen. Insertion sort: the order barely changes from frame to frame."
  (let* ((lit *lit-lamps*)
         (eye (location camera))
         (reach (float (max *fog-end* *lamp-fog-end*) 0f0))
         (frustum (typep camera 'fps-camera))
         (pitch (if frustum (vx (rotation camera)) 0f0))
         (yaw (if frustum (vy (rotation camera)) 0f0))
         (context (context +main+))
         ;; In single floats: PI is a double, and the double TAN returned was boxed, 32 bytes a frame.
         (tan-y (tan (* (float (/ pi 360) 0f0) (float (if frustum (fov camera) 180) 0f0))))
         (tan-x (* tan-y (/ (float (max 1 (width context)) 0f0) (max 1 (height context))))))
    (declare (type single-float reach pitch yaw tan-y tan-x))
    (shrink-vector lit)
    (loop with cos-yaw = (cos yaw) and sin-yaw = (sin yaw)
          and cos-pitch = (cos pitch) and sin-pitch = (sin pitch)
          with culling = (and frustum *portal-culling*
                              (see-rooms eye reach cos-yaw sin-yaw cos-pitch sin-pitch tan-x tan-y))
          for lamp across *lamps*
          for at = (location lamp)
          for dx = (- (vx at) (vx eye))
          for dy = (- (vy at) (vy eye))
          for dz = (- (vz at) (vz eye))
          for d = (sqrt (+ (* dx dx) (* dy dy) (* dz dz)))
          do (setf (camera-distance lamp) d)
             (when (and (< d (+ reach (radius lamp)))
                        (or (not frustum)
                            (sphere-in-view-p dx dy dz (float (radius lamp) 0f0) cos-yaw sin-yaw cos-pitch sin-pitch tan-x tan-y)))
               (when (or (not culling) (lamp-seen-p lamp))
                 (vector-push-extend lamp lit)
                 (loop for j downfrom (1- (fill-pointer lit)) above 0
                       while (< (camera-distance (aref lit j)) (camera-distance (aref lit (1- j))))
                       do (rotatef (aref lit j) (aref lit (1- j)))))))
    lit))

(defun slot-offset (struct slot)
  "Byte offset of SLOT in the buffer memory of gl-struct STRUCT."
  (org.shirakumo.fraf.trial::slot-offset struct slot))

;; Inline, so the raw memory pointer isn't boxed (allocated) to pass it in.
(declaim (inline put-floats))
(defun put-floats (memory offset vector)
  "Write the X, Y and Z of VECTOR as floats at OFFSET bytes into MEMORY."
  (setf (cffi:mem-ref memory :float offset) (vx vector)
        (cffi:mem-ref memory :float (+ offset 4)) (vy vector)
        (cffi:mem-ref memory :float (+ offset 8)) (vz vector)))

;; These two take the block rather than its memory pointer, and get the pointer
;; themselves: passing a raw pointer to a function that isn't inline boxes (allocates) it.
(defun put-lamp-rooms (block light lamp)
  "Write LAMP's room mask and the portals it shines through into LIGHT, its entry in
LAMP-BLOCK, BLOCK, sending those rooms and portals too. NIL, and nothing worth keeping
written, if LAMP stands in a room but the rooms sent this frame are full: a mask of 0
would light everything, through every wall."
  (let ((memory (memory-region-pointer (storage block)))
        (mask 0)
        (offset (slot-offset light 'portal-ids))
        (n 0))
    (declare (type (unsigned-byte 32) mask) (type fixnum n))
    (flet ((add (room)
             (when room
               (let ((index (send-room room)))
                 (when (<= 0 index) (setf mask (logior mask (ash 1 index))))))))
      (add (room-a lamp))
      (add (room-b lamp)))
    (when (and (= mask 0) (or (room-a lamp) (room-b lamp)))
      (return-from put-lamp-rooms NIL))
    ;; The portals out of its rooms that it reaches, up to the four LAMP-LIGHT holds.
    (flet ((try (room)
             (when room
               (dolist (portal (portals room))
                 (when (and (< n 4)
                            (not (and (member (room-a lamp) (rooms portal))
                                      (member (room-b lamp) (rooms portal))))
                            (< (box-distance (box portal) (location lamp)) (radius lamp)))
                   (let ((index (send-portal portal)))
                     (when (<= 0 index)
                       (setf (cffi:mem-ref memory :int (+ offset (* 4 n))) index)
                       (incf n))))))))
      (try (room-a lamp))
      (try (room-b lamp)))
    (loop for k from n below 4
          do (setf (cffi:mem-ref memory :int (+ offset (* 4 k))) -1))
    (setf (cffi:mem-ref memory :uint (slot-offset light 'room-mask)) mask)
    T))

(defun put-rooms (block)
  "Write the rooms and portals sent this frame into LAMP-BLOCK, BLOCK."
  ;; Every array element, a vec4 or a uint, takes 16 bytes. SLOT-OFFSET on the block
  ;; only handles single values, so array offsets come from its class.
  (flet ((array-offset (slot)
           (+ (org.shirakumo.fraf.trial::base-offset block) (slot-offset (class-of block) slot))))
    (let ((memory (memory-region-pointer (storage block)))
          (room-lows (array-offset 'room-lows))
          (room-highs (array-offset 'room-highs))
          (portal-lows (array-offset 'portal-lows))
          (portal-highs (array-offset 'portal-highs))
          (portal-masks (array-offset 'portal-masks)))
      (loop for room across *sent-rooms*
            for at = (* 16 (buffer-index room))
            do (put-box memory (+ room-lows at) (+ room-highs at) (box room)))
      (loop for portal across *sent-portals*
            for at = (* 16 (buffer-index portal))
            do (put-box memory (+ portal-lows at) (+ portal-highs at) (box portal))
               (setf (cffi:mem-ref memory :float (+ portal-lows at 12)) (float (axis portal) 0f0)
                     (cffi:mem-ref memory :uint (+ portal-masks at))
                     (let ((mask 0))
                       (declare (type (unsigned-byte 32) mask))
                       (dolist (room (rooms portal) mask)
                         (when (<= 0 (buffer-index room))
                           (setf mask (logior mask (ash 1 (buffer-index room)))))))))
      (setf (cffi:mem-ref memory :int (slot-offset block 'room-count)) (length *sent-rooms*)
            (cffi:mem-ref memory :int (slot-offset block 'portal-count)) (length *sent-portals*)))))

(defun gather-lights ()
  "Send the nearest lamps the fog doesn't hide to the LAMP-BLOCK uniform buffer, with
the rooms and portals they light. A lamp whose room no longer fits is left out."
  (update-lamps)
  (clear-sent-rooms)
  (let ((buffer (// 'hexmaw 'lamp-block))
        (camera (camera (scene +main+))))
    (when (allocated-p buffer)
      (let ((lit (sort-lit-lamps camera))
            (count 0))
        (declare (type fixnum count))
        (with-buffer-tx (block buffer)
          ;; Fields are written straight into the buffer's memory: setting them through
          ;; SLOT-VALUE allocates, which a per-frame function mustn't.
          (let ((memory (memory-region-pointer (storage block)))
                (lights (slot-value block 'lights))
                (color *light-color*))
            (let ((offset (slot-offset block 'ambient-light))
                  (k (float (* *ambient-scale* *world-light*) 0f0)))
              (setf (cffi:mem-ref memory :float offset) (* k (vx *ambient-color*))
                    (cffi:mem-ref memory :float (+ offset 4)) (* k (vy *ambient-color*))
                    (cffi:mem-ref memory :float (+ offset 8)) (* k (vz *ambient-color*))))
            (put-floats memory (slot-offset block 'camera-position) (location camera))
            (setf (cffi:mem-ref memory :float (slot-offset block 'light-falloff)) (float *light-falloff* 0f0))
            (loop for lamp across lit
                  while (< count *max-lights*)
                  do (let ((light (aref lights count)))
                       (when (put-lamp-rooms block light lamp)
                         (let ((offset (slot-offset light 'sphere)))
                           (put-floats memory offset (location lamp))
                           (setf (cffi:mem-ref memory :float (+ offset 12)) (radius lamp)))
                         (v<- color (color lamp))
                         (nv* color (lamp-brightness lamp))
                         (put-floats memory (slot-offset light 'color) color)
                         (incf count))))
            (setf (cffi:mem-ref memory :int (slot-offset block 'light-count)) count)
            (put-rooms block)))))))

