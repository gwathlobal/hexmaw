(in-package #:hexmaw)

;;; Hearing: sound goes round walls, through the rooms and portals that keep light in its room
;;; (rooms.lisp), so what is heard is what could be reached. HEAR-FROM finds the shortest ways
;;; from the listener's ear to every portal within *HEARING-REACH*; HEARD-PLACE then finds a
;;; source's: the way through the best portal of its room, pulled taut. The sound is placed
;;; that far off, toward where the way first leads, so its loudness is the walk's and its side
;;; the doorway's, and the longer the way is than the straight line the more it is muffled
;;; (HEARD-CUTOFF). A room is heard straight across, as it is lit: rock inside a block doesn't
;;; count. With the ear or the source in no room, sound goes straight.
;;;
;;; sound.lisp asks from the game thread, every tick; nothing here allocates once a level's
;;; arrays are made.

(defparameter *hearing* T
  "NIL hears everything straight through the walls, at any distance (for comparing).")
(defparameter *hearing-reach* 50.0 "Metres of way beyond which nothing is heard.")
(defparameter *hearing-fade-start* 36.0
  "Metres of way from which a sound fades out to nothing at *HEARING-REACH*, on top of the space
mixer's rolloff, which gets no quieter past *SOUND-MAX-DISTANCE*.")
(defparameter *hearing-look-ahead* 3.0
  "How far along the way the point lies that a sound is heard from the direction of: far from a
doorway the doorway, in it round the corner, so walking through doesn't swing it.")
(defparameter *hearing-blend* 0.75
  "Metres of extra way over which a second way in still bends the direction a sound is heard
from, so two as long don't make it jump from one side to the other.")
(defparameter *muffle-from* 0.02
  "The share of the way that is detour up to which a sound isn't muffled.")
(defparameter *muffle-full* 0.5 "The share of the way that is detour from which it is muffled fully.")
(defparameter *muffle-cutoff* 600.0 "The low-pass of a sound muffled fully, in Hz.")
(defparameter *muffle-open* 16000.0 "The low-pass where muffling starts, in Hz.")

(deftype floats () '(simple-array single-float (*)))
(deftype links () '(simple-array fixnum (*)))

(defun make-floats (n)
  (make-array n :element-type 'single-float :initial-element 0f0))

(define-symbol-macro +no-portal+ -1)

(defvar *ways-stale* T "T once LINK-ROOMS has made another graph: the ways are to be found again.")
(defvar *way-lengths* (make-floats 0) "By portal index, the way to it from the ear.")
(defvar *way-points* (make-floats 0) "By portal index, where the way reaches it, three floats each.")
(defvar *way-from* (make-array 0 :element-type 'fixnum)
  "By portal index, the portal before it on the way, or +NO-PORTAL+ from the ear.")
(defvar *way-settled* (make-array 0 :element-type 'bit))
(defvar *ear* (make-floats 3) "Where HEAR-FROM was last asked to listen from.")
(defvar *ear-room* NIL "The room the ear is in, or one of its portal's two.")
(defvar *ear-other-room* NIL "The other room of the portal the ear is in.")
(defvar *way-chain* (make-array 32 :element-type 'fixnum :initial-element 0)
  "Scratch: the portals of the way being traced, from the ear.")
(defvar *way-crossings* (make-floats (* 3 34))
  "Scratch: that way's points: the ear, where it crosses each portal, the source.")
(defvar *way-ahead* (make-floats 3) "Scratch: the point TRACE-WAY found *HEARING-LOOK-AHEAD* along.")

(declaim (inline span point-span clamp-to-box))
(defun span (dx dy dz)
  (declare (single-float dx dy dz))
  (sqrt (the (single-float 0.0) (+ (* dx dx) (* dy dy) (* dz dz)))))

(defun point-span (points i x y z)
  (declare (type floats points) (fixnum i) (single-float x y z))
  (span (- (aref points i) x) (- (aref points (+ i 1)) y) (- (aref points (+ i 2)) z)))

(defun clamp-to-box (box a v)
  (declare (type floats box) (type (integer 0 2) a) (single-float v))
  (max (aref box a) (min v (aref box (+ a 3)))))

;;; The ways from the ear

(defun reach-portals (room from x y z way)
  "Offer each portal of ROOM the way that is WAY long to X Y Z (portal FROM's point) and on
from there to the portal's nearest point."
  (declare (fixnum from) (single-float x y z way))
  (let ((lengths *way-lengths*) (points *way-points*) (links *way-from*) (settled *way-settled*))
    (declare (type floats lengths points) (type links links) (type simple-bit-vector settled))
    (dolist (portal (portals room))
      (let ((i (portal-index portal)))
        (declare (fixnum i))
        (when (zerop (sbit settled i))
          (let* ((box (heard-box portal))
                 (px (clamp-to-box box 0 x)) (py (clamp-to-box box 1 y)) (pz (clamp-to-box box 2 z))
                 (length (+ way (span (- px x) (- py y) (- pz z))))
                 (at (* 3 i)))
            (when (< length (aref lengths i))
              (setf (aref lengths i) length
                    (aref links i) from
                    (aref points at) px (aref points (+ at 1)) py (aref points (+ at 2)) pz))))))))

(defun find-ways ()
  "The shortest ways from the ear to the portals within *HEARING-REACH* (Dijkstra's, with a
plain search for the nearest: a level has some sixty portals)."
  (let ((count (length *portals*)))
    (unless (= count (length *way-lengths*))
      (setf *way-lengths* (make-floats count)
            *way-points* (make-floats (* 3 count))
            *way-from* (make-array count :element-type 'fixnum :initial-element +no-portal+)
            *way-settled* (make-array count :element-type 'bit)))
    (let* ((lengths *way-lengths*) (points *way-points*) (settled *way-settled*) (ear *ear*)
           (reach (float *hearing-reach* 0f0))
           (x (aref ear 0)) (y (aref ear 1)) (z (aref ear 2)))
      (declare (type floats lengths points ear) (type simple-bit-vector settled))
      ;; The reach stands for no way.
      (fill lengths reach)
      (fill settled 0)
      (multiple-value-bind (room other) (rooms-at x y z)
        (setf *ear-room* room *ear-other-room* other)
        (when room (reach-portals room +no-portal+ x y z 0.0))
        (when other (reach-portals other +no-portal+ x y z 0.0))
        (loop
          (let ((next +no-portal+) (best reach))
            (declare (fixnum next) (single-float best))
            (dotimes (i count)
              (when (and (zerop (sbit settled i)) (< (aref lengths i) best))
                (setf next i best (aref lengths i))))
            (when (= next +no-portal+) (return))
            (setf (sbit settled next) 1)
            (let ((at (* 3 next)))
              (dolist (beyond (rooms (aref *portals* next)))
                (reach-portals beyond next (aref points at) (aref points (+ at 1)) (aref points (+ at 2))
                               best)))))))))

(defun hear-from (ear)
  "Listen from EAR, a vec: the ways are found again if it has moved over 2 cm or the level is
another one."
  (let ((at *ear*) (x (float (vx ear) 0f0)) (y (float (vy ear) 0f0)) (z (float (vz ear) 0f0)))
    (declare (type floats at))
    (when (or *ways-stale*
              (/= (length *portals*) (length *way-lengths*))
              (< 0.02 (point-span at 0 x y z)))
      (setf (aref at 0) x (aref at 1) y (aref at 2) z)
      (find-ways)
      (setf *ways-stale* NIL))))

;;; A source's way

(defun trace-way (last x y z)
  "The way from the ear through portal LAST to X Y Z pulled taut through its doorways: its
length, with the point *HEARING-LOOK-AHEAD* along it left in *WAY-AHEAD*. Each crossing is
where the line between the points either side of it passes the opening, held within it, so a
source in plain view through doorways is heard straight."
  (declare (fixnum last) (single-float x y z))
  (let ((chain *way-chain*) (links *way-from*) (points *way-points*) (cross *way-crossings*)
        (ear *ear*) (ahead *way-ahead*) (n 0))
    (declare (type links chain links) (type floats points cross ear ahead) (type (integer 0 32) n))
    (loop for i of-type fixnum = last then (aref links i)
          while (and (/= i +no-portal+) (< n 32))
          do (incf n))
    (loop for i of-type fixnum = last then (aref links i)
          for k downfrom (1- n) to 0
          do (setf (aref chain k) i)
             (dotimes (a 3)
               (setf (aref cross (+ (* 3 (1+ k)) a)) (aref points (+ (* 3 i) a)))))
    (replace cross ear)
    (let ((end (* 3 (1+ n))))
      (setf (aref cross end) x (aref cross (+ end 1)) y (aref cross (+ end 2)) z)
      ;; Twice over settles it to centimetres.
      (dotimes (sweep 2)
        (dotimes (k n)
          (let* ((portal (aref *portals* (aref chain k)))
                 (box (heard-box portal))
                 (axis (axis portal))
                 (at (* 3 (1+ k))))
            (declare (type floats box) (type (integer 0 2) axis) (fixnum at))
            (let* ((from (aref cross (+ (- at 3) axis)))
                   (across (- (aref cross (+ at 3 axis)) from))
                   (middle (* 0.5 (+ (aref box axis) (aref box (+ axis 3)))))
                   (u (if (< (abs across) 1e-4) 0.0 (max 0.0 (min 1.0 (/ (- middle from) across))))))
              (dotimes (a 3)
                (let ((p (aref cross (+ (- at 3) a))))
                  (setf (aref cross (+ at a))
                        (clamp-to-box box a (+ p (* u (- (aref cross (+ at 3 a)) p))))))))))))
    (let ((total 0.0) (look (float *hearing-look-ahead* 0f0)) (found NIL))
      (declare (single-float total look))
      (dotimes (k (1+ n))
        (let* ((a (* 3 k)) (b (+ a 3))
               (leg (point-span cross a (aref cross b) (aref cross (+ b 1)) (aref cross (+ b 2)))))
          (unless found
            (when (or (= k n) (<= look (+ total leg)))
              (let ((u (if (< 0.0 leg) (max 0.0 (min 1.0 (/ (- look total) leg))) 0.0)))
                (dotimes (i 3)
                  (setf (aref ahead i) (+ (aref cross (+ a i))
                                          (* u (- (aref cross (+ b i)) (aref cross (+ a i)))))))
                (setf found T))))
          (incf total leg)))
      total)))

(defun heard-place (x y z &optional out)
  "How a sound at X Y Z reaches the ear (HEAR-FROM): the length of its way, *HEARING-REACH*
when there is none that short, and the straight distance. With OUT, a vec, that is set to
where it is heard from: the way's length off, toward where the way leads."
  (let* ((x (float x 0f0)) (y (float y 0f0)) (z (float z 0f0))
         (ear *ear*)
         (ex (aref (the floats ear) 0)) (ey (aref (the floats ear) 1)) (ez (aref (the floats ear) 2))
         (straight (span (- x ex) (- y ey) (- z ez)))
         (near *ear-room*) (also *ear-other-room*))
    (declare (type floats ear))
    (when out (setf (vx out) x (vy out) y (vz out) z))
    (unless (and *hearing* near)
      (return-from heard-place (values straight straight)))
    (multiple-value-bind (room other) (rooms-at x y z)
      (when (or (null room)
                (eq room near) (eq room also)
                (and other (or (eq other near) (eq other also))))
        (return-from heard-place (values straight straight)))
      (let ((reach (float *hearing-reach* 0f0))
            (blend (float *hearing-blend* 0f0))
            (best (float *hearing-reach* 0f0))
            (dx 0.0) (dy 0.0) (dz 0.0))
        (declare (single-float reach blend best dx dy dz))
        (dotimes (side 2)
          (let ((here (if (= 0 side) room other)))
            (when here
              (dolist (portal (portals here))
                (let* ((i (portal-index portal))
                       (way (aref (the floats *way-lengths*) i))
                       (from (if (< way reach) (aref (the links *way-from*) i) +no-portal+)))
                  (declare (fixnum i from) (single-float way))
                  ;; Not a portal whose own way is through this room already.
                  (when (and (< way reach)
                             (or (= from +no-portal+)
                                 (not (member here (rooms (aref *portals* from))))))
                    (let ((length (trace-way i x y z)))
                      (declare (single-float length))
                      (when (< length reach)
                        (setf best (min best length))
                        (when out
                          (let* ((ahead *way-ahead*)
                                 (ax (- (aref (the floats ahead) 0) ex))
                                 (ay (- (aref (the floats ahead) 1) ey))
                                 (az (- (aref (the floats ahead) 2) ez))
                                 (d (span ax ay az))
                                 (weight (if (< 1e-4 d) (/ (exp (- (/ length blend))) d) 0.0)))
                            (incf dx (* weight ax)) (incf dy (* weight ay)) (incf dz (* weight az))))))))))))
        (let ((way (max best straight)))
          (when out
            ;; No way leads anywhere: from straight on, as far as the reach.
            (when (= 0.0 dx dy dz)
              (setf dx (- x ex) dy (- y ey) dz (- z ez)))
            ;; By the largest first: far off the weights are too small to square.
            (let ((most (max (abs dx) (abs dy) (abs dz))))
              (when (< 0.0 most)
                (let* ((ux (/ dx most)) (uy (/ dy most)) (uz (/ dz most))
                       (scale (/ way (span ux uy uz))))
                  (setf (vx out) (+ ex (* scale ux)) (vy out) (+ ey (* scale uy)) (vz out) (+ ez (* scale uz)))))))
          (values way straight))))))

(defun fade-out (value from to)
  "1 up to FROM, down evenly to 0 at TO."
  (cond ((<= value from) 1.0)
        ((<= to value) 0.0)
        (T (float (/ (- to value) (- to from)) 0f0))))

(defun heard-gain (way)
  "What a sound heard along a way WAY metres long keeps of its volume, besides the rolloff."
  (if *hearing* (fade-out way *hearing-fade-start* *hearing-reach*) 1.0))

(defun heard-cutoff (way straight)
  "The low-pass, in Hz, of a sound whose way is WAY long and STRAIGHT as the crow flies; 0 for
none."
  (let ((detour (if (< 0.0 way) (- 1.0 (/ straight way)) 0.0)))
    (if (<= detour *muffle-from*)
        0.0
        (let ((k (min 1.0 (/ (- detour *muffle-from*) (- *muffle-full* *muffle-from*)))))
          (float (* *muffle-open* (expt (/ *muffle-cutoff* *muffle-open*) k)) 0f0)))))
