(in-package #:hexmaw)

;;; Banners: a faction's cloth on a wall of the town, so its quarters and the watch show whose they
;;; are. A blueprint's `banner WHO Y` hangs one from Y on the wall nearest its cells (BLOCKS.LISP:
;;; ADD-BANNER from PLACE-BLOCK), WHO a quarter's name (*QUARTERS*: its faction's) or "watch" (the
;;; faction drawn to hold the town). A banner is a sprite lit like the monsters and turned for good
;;; to face out from its wall, as the arena's gate is (boss.lisp). The level makes them again as it
;;; is built, so nothing is saved.

(defparameter *banner-factions* '(:ashen-temple :deepwardens :free-company))
(defparameter *banner-stand-off* 0.05 "Metres off its wall a banner hangs.")
(defparameter *banner-wall-reach* 1.0 "Metres within which a banner looks for its wall.")

(define-asset (hexmaw banner-ashen-temple) image #p"sprites/banner/ashen-temple.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw banner-deepwardens) image #p"sprites/banner/deepwardens.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw banner-free-company) image #p"sprites/banner/free-company.png"
  :min-filter :nearest :mag-filter :nearest)

(define-shader-entity banner (billboard)
  ((faction :initarg :faction :reader banner-faction))
  (:documentation "A faction's banner on a wall: a sprite that never turns."))

(define-handler (banner tick) ()
  (let ((atlas (atlas banner)))
    (strip-uv (frame-uv banner) atlas 0 (getf atlas :frames))))

(defun banner-who-faction (who)
  "The faction a banner of WHO hangs for: a quarter's, or the watch's (with no settlement, the
gallery's, the first)."
  (let ((quarter (find who *quarters* :key #'fifth :test #'string-equal)))
    (cond (quarter (second quarter))
          ((and *settlement* (string-equal who "watch")) (settlement-faction *settlement*))
          (T (first *banner-factions*)))))

(defun add-banner (container who at)
  "WHO's banner hung from AT, against the nearest wall within *BANNER-WALL-REACH*, facing out
from it; none without a wall."
  (multiple-value-bind (distance nx nz) (wall-near (vx at) (- (vy at) 1.0) (vz at) *banner-wall-reach*)
    (when distance
      (let* ((faction (banner-who-faction who))
             (atlas (read-atlas (format NIL "sprites/banner/~(~a~).lisp" faction)))
             ;; Sliced at the monsters' 64 px a metre, rod to points.
             (height (/ (getf atlas :cell-height) 64.0))
             (banner (make-instance 'banner
                                    :faction faction
                                    :texture (// 'hexmaw (intern (format NIL "BANNER-~:@(~a~)" faction) '#:hexmaw))
                                    :atlas atlas
                                    :sprite-height height
                                    :location (vec (+ (vx at) (* nx (- *banner-stand-off* distance)))
                                                   (- (vy at) height)
                                                   (+ (vz at) (* nz (- *banner-stand-off* distance)))))))
        ;; The quad faces +Z; turn it to face out from the wall.
        (!qfrom-angle (orientation banner) +vy+ (float (atan nx nz) 0f0))
        (enter banner container)
        banner))))

;;; The barracks' windows show the watch: a pane of the `watch-window` slot is given the design of
;;; the faction holding the town as the block is placed (PLACE-BLOCK, as the augury's slots are).

(defparameter *watch-window-designs*
  '((:ashen-temple . "watch-ash") (:deepwardens . "watch-warden") (:free-company . "company"))
  "The window the watch's barracks shows for each faction holding the town.")

(defun watch-designs (designs)
  "DESIGNS, a block's panes' in order, with each watch-window slot given the watch's design."
  (if (notany (lambda (d) (string= d "watch-window")) designs)
      designs
      (let ((design (cdr (assoc (banner-who-faction "watch") *watch-window-designs*))))
        (mapcar (lambda (d) (if (string= d "watch-window") design d)) designs))))
