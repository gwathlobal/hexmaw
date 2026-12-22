(in-package #:hexmaw)

;;; Banners: a faction's cloth on a wall of the town, so its quarters and the watch show whose they
;;; are. A blueprint's `banner WHO Y` hangs one from Y on the wall nearest its cells (BLOCKS.LISP:
;;; ADD-BANNER from PLACE-BLOCK), WHO a quarter's name (*QUARTERS*: its faction's) or "watch" (the
;;; faction drawn to hold the town). A banner is a sprite lit like the monsters and turned for good
;;; to face out from its wall, as the arena's gate is (boss.lisp). The level makes them again as it
;;; is built, so nothing is saved.
;;;
;;; Tapestries hang the same way: WHO the name of one of *TAPESTRIES*, old woven pictures rotting on
;;; the dungeon's walls (`banner maw 3.3`), each about 2.5 m wide and 1.5 m tall, and the high quarter's
;;; tall ones (`banner tall-giant 8.2`), 3.4 m wide and 6.5 m tall, and a relief carved in stone
;;; (`banner relief-colossus 8.4`). A banner hangs on a 45° wall too.

(defparameter *banner-factions* '(:ashen-temple :deepwardens :free-company))
(defparameter *banner-stand-off* 0.05 "Metres off its wall a banner hangs.")
(defparameter *banner-wall-reach* 1.0 "Metres within which a banner looks for its wall.")
(defparameter *banner-slide* 0.5
  "Metres along its wall a banner or tapestry may move to hang wholly on it (DECAL-FITS-P), clear of a
wall or pillar beside it: hung in a cell beside a corner, its rod ran into the other wall.")

(define-asset (hexmaw banner-ashen-temple) image #p"sprites/banner/ashen-temple.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw banner-deepwardens) image #p"sprites/banner/deepwardens.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw banner-free-company) image #p"sprites/banner/free-company.png"
  :min-filter :nearest :mag-filter :nearest)

(defparameter *tapestries* '("maw" "hunt" "war" "descent" "tall-maw" "tall-giant" "tall-tower" "tall-offering" "tall-schism" "tall-shadow" "tall-tarry"
                             "tall-rift"
                             "relief-colossus" "relief-king" "relief-wyrm" "relief-black-sun" "relief-black-sun-ice" "relief-black-sun-split" "statue-cinder-sun" "statue-chained-king"
                             "statue-elements" "god-flame" "god-bolt" "god-triad"
                             "statue-coin" "statue-black-sun" "statue-wyrm" "statue-crown")
  "The tapestries a blueprint's banner may name: the Maw's cult feeding it, a noble house's hunt,
knights holding a gate against imps, and a map of the way down; and for the high quarter's tall walls,
three long hangings about 3.4 m wide and 6.5 m tall: the descent into the Maw, a giant with a maul, and
the high halls being built, and tall-rift, an assassin
stepping out of a rift behind a king; and reliefs carved in stone, about 4 × 5.5 m: a hooded colossus over the
Maw, a horned king on a throne of skulls, a winged wyrm coiled up a column; and the old cult's emblem,
relief-black-sun, the crown of fangs in a black sun 5.4 m across, over the far wall of the bosses' halls (-ice, the same under the ice
of the Winter Crone's cave, tools/ice_over.py; -split, broken by the Mother Root's); and the gods' colossal
statues (pantheon.lisp), about 6.5 m tall, which stand on a plinth against the back of their apse; and
the gods' own banners (god-flame, god-bolt, god-triad: the tame three's shrine).
Each is sprites/banner/tapestry-NAME, a relief, a statue or a god's banner sprites/banner/NAME.")

(define-asset (hexmaw tapestry-maw) image #p"sprites/banner/tapestry-maw.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw tapestry-hunt) image #p"sprites/banner/tapestry-hunt.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw tapestry-war) image #p"sprites/banner/tapestry-war.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw tapestry-descent) image #p"sprites/banner/tapestry-descent.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw tapestry-tall-maw) image #p"sprites/banner/tapestry-tall-maw.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw tapestry-tall-giant) image #p"sprites/banner/tapestry-tall-giant.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw tapestry-tall-tower) image #p"sprites/banner/tapestry-tall-tower.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw tapestry-tall-offering) image #p"sprites/banner/tapestry-tall-offering.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw tapestry-tall-schism) image #p"sprites/banner/tapestry-tall-schism.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw tapestry-tall-shadow) image #p"sprites/banner/tapestry-tall-shadow.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw tapestry-tall-tarry) image #p"sprites/banner/tapestry-tall-tarry.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw tapestry-tall-rift) image #p"sprites/banner/tapestry-tall-rift.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw relief-colossus) image #p"sprites/banner/relief-colossus.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw relief-king) image #p"sprites/banner/relief-king.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw relief-wyrm) image #p"sprites/banner/relief-wyrm.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw relief-black-sun) image #p"sprites/banner/relief-black-sun.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw relief-black-sun-ice) image #p"sprites/banner/relief-black-sun-ice.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw relief-black-sun-split) image #p"sprites/banner/relief-black-sun-split.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw statue-cinder-sun) image #p"sprites/banner/statue-cinder-sun.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw statue-chained-king) image #p"sprites/banner/statue-chained-king.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw statue-elements) image #p"sprites/banner/statue-elements.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw statue-coin) image #p"sprites/banner/statue-coin.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw god-flame) image #p"sprites/banner/god-flame.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw god-bolt) image #p"sprites/banner/god-bolt.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw god-triad) image #p"sprites/banner/god-triad.png"
  :min-filter :nearest :mag-filter :nearest)

(define-asset (hexmaw statue-black-sun) image #p"sprites/banner/statue-black-sun.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw statue-wyrm) image #p"sprites/banner/statue-wyrm.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw statue-crown) image #p"sprites/banner/statue-crown.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw god-flame) image #p"sprites/banner/god-flame.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw god-bolt) image #p"sprites/banner/god-bolt.png"
  :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw god-triad) image #p"sprites/banner/god-triad.png"
  :min-filter :nearest :mag-filter :nearest)

(defvar *banners* (make-array 0 :adjustable T :fill-pointer T)
  "The level's banners and tapestries hung (ADD-BANNER), for a window opened under one to take it
down (windows.lisp). CLEAR-LEVEL empties it.")
(defvar *tapestries-hung* 0 "Tapestries the level built hangs (CLEAR-LEVEL resets it), for its report.")

(define-shader-entity banner (billboard)
  ((faction :initarg :faction :initform NIL :reader banner-faction :documentation "NIL for a tapestry.")
   (wall-light :initarg :wall-light :initform (vec4 0 0 0 0) :reader wall-light
               :documentation "Its wall's outward normal and 1, for one lit as its wall is, else 0."))
  (:documentation "A faction's banner or a tapestry on a wall: a sprite that never turns."))

(defparameter *wall-lit-hangings* '("relief-black-sun" "relief-black-sun-ice" "relief-black-sun-split")
  "The hangings lit as the wall behind them is, by the angle its light comes at, as decals are. The rest
are lit as the monsters are, whatever the angle, so beside a torch on their own wall, which only grazes
it, they show brighter than it: right for cloth hanging off it, but a carving looked stuck on.")

(defmethod render :before ((banner banner) (program shader-program))
  (setf (uniform program "wall_light") (wall-light banner)))

(define-handler (banner tick) ()
  (let ((atlas (atlas banner)))
    (strip-uv (frame-uv banner) atlas 0 (getf atlas :frames))))

(defun banner-who-faction (who)
  "The faction a banner of WHO hangs for: a quarter's, or the watch's (with no settlement, the
gallery's, the first)."
  (let ((quarter (find who *quarters* :key #'fifth :test #'string-equal)))
    (cond (quarter (second quarter))
          ;; Who holds the camp the block is (encounters.lisp).
          ((string-equal who "holder") (camp-holder))
          ((and *settlement* (string-equal who "watch")) (settlement-faction *settlement*))
          (T (first *banner-factions*)))))

(defun diagonal-wall-near (x y z reach)
  "The 45° wall (a wedge's diagonal) nearest X Y Z along a diagonal within REACH metres: its
distance and the X and Z of its outward normal, or NIL. WALL-NEAR's for a wall at 45°."
  (let ((s (float (/ (sqrt 2.0) 2) 0f0)) best nx nz)
    (dolist (d '((1 1) (1 -1) (-1 1) (-1 -1)))
      (loop for r from 0.05 to reach by 0.05
            for hit = (solid-at (float (+ x (* (first d) s r)) 0f0) (float y 0f0) (float (+ z (* (second d) s r)) 0f0))
            when hit
              do (when (and (/= 0 (solid-cut hit)) (or (null best) (< r best)))
                   (setf best r nx (- (* (first d) s)) nz (- (* (second d) s))))
                 (return)))
    (when best (values best nx nz))))

(defun banner-choice (who at)
  "WHO, or if it is a choice (`tall-maw|tall-giant|relief-colossus`) one of its names, each as
likely, rolled from where it hangs: so walls differ, and a seed's level keeps its look. A name
already hung in the same block (*ROOM-HANGINGS*) is passed over for the next, while any is left."
  (let ((names (loop with start = 0
                     for bar = (position #\| who :start start)
                     collect (subseq who start bar)
                     while bar do (setf start (1+ bar)))))
    ;; Not POINT-ROLL nor CELL-HASH: with both, two vaults' walls rolled the same pair. A full mix
    ;; of where it hangs (lowbias32's), so neighbouring walls are unrelated.
    (flet ((mix (h)
             (setf h (logand #xffffffff (* (logxor h (ash h -16)) #x7feb352d))
                   h (logand #xffffffff (* (logxor h (ash h -15)) #x846ca68b)))
             (logxor h (ash h -16))))
      (let ((h (mix (logand #xffffffff (+ (mix (logand #xffffffff (round (* 4 (vx at)))))
                                          (* 31 (mix (logand #xffffffff (round (* 4 (vz at))))))
                                          (round (* 4 (vy at))))))))
        (let ((free (or (remove-if (lambda (n) (member n *room-hangings* :test #'string-equal)) names) names)))
          (nth (mod h (length free)) free))))))

(defun add-banner (container who at &optional (skip 0))
  "WHO's banner, or the tapestry WHO names, hung from AT, against the nearest wall within
*BANNER-WALL-REACH*, a square one or else one at 45°, facing out from it; none without a wall, or
when left out by chance (SKIP percent of the time on a generated level, PROP-SKIPPED-P). WHO may be
a choice of names, `a|b|c` (BANNER-CHOICE)."
  (setf who (banner-choice who at))
  (multiple-value-bind (distance nx nz square)
      (multiple-value-bind (d x z) (wall-near (vx at) (- (vy at) 1.0) (vz at) *banner-wall-reach*)
        (if d (values d x z T) (diagonal-wall-near (vx at) (- (vy at) 1.0) (vz at) *banner-wall-reach*)))
    (when (and distance (not (prop-skipped-p at skip)))
      (let* ((tapestry (find who *tapestries* :test #'string-equal))
             (faction (unless tapestry (banner-who-faction who)))
             (sprite (cond ((and tapestry (some (lambda (prefix) (eql 0 (search prefix tapestry))) '("relief-" "statue-" "god-")))
                            (string-downcase tapestry))
                           (tapestry (format NIL "tapestry-~(~a~)" tapestry))
                           (T (format NIL "~(~a~)" faction))))
             (atlas (read-atlas (format NIL "sprites/banner/~a.lisp" sprite)))
             ;; Sliced at the monsters' 64 px a metre, rod to points.
             (height (/ (getf atlas :cell-height) 64.0))
             ;; A banner or tapestry on a square wall moves along it to hang wholly on it; a statue, a
             ;; relief or a god's hanging stands where its room puts it, and one that fits nowhere stays.
             (slide (or (and square (or (null tapestry)
                                        (notany (lambda (prefix) (eql 0 (search prefix tapestry))) '("relief-" "statue-" "god-")))
                             (let ((fx (- (vx at) (* nx distance))) (fz (- (vz at) (* nz distance)))
                                   (w (/ (getf atlas :cell-width) 64.0)) (y (- (vy at) height)))
                               (loop for k from 0 to (round *banner-slide* 0.05)
                                     thereis (loop for d in (if (= k 0) '(0.0) (list (* 0.05 k) (* -0.05 k)))
                                                   when (decal-fits-p (+ fx (* nz d)) y (- fz (* nx d)) nx nz w height)
                                                     return d))))
                        0.0))
             (banner (make-instance 'banner
                                    :faction faction
                                    :texture (// 'hexmaw (intern (string-upcase (if tapestry sprite (format NIL "banner-~a" sprite)))
                                                                 '#:hexmaw))
                                    :atlas atlas
                                    :sprite-height height
                                    :wall-light (if (find who *wall-lit-hangings* :test #'string-equal)
                                                    (vec4 nx 0 nz 1)
                                                    (vec4 0 0 0 0))
                                    :location (vec (+ (vx at) (* nx (- *banner-stand-off* distance)) (* nz slide))
                                                   (- (vy at) height)
                                                   (+ (vz at) (* nz (- *banner-stand-off* distance)) (- (* nx slide)))))))
        ;; The quad faces +Z; turn it to face out from the wall.
        (!qfrom-angle (orientation banner) +vy+ (float (atan nx nz) 0f0))
        (when tapestry (incf *tapestries-hung*) (push tapestry *room-hangings*))
        (enter banner container)
        (vector-push-extend banner *banners*)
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
