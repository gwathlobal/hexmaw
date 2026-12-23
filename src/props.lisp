(in-package #:hexmaw)

;;; Props: urns, crates, bones, braziers and the like, standing on a level's floors (a
;;; blueprint's `prop NAME`, hexmaw.blueprint:*PROP-KINDS*). They never move, so the pool writes
;;; them into one vertex buffer once, as the level is entered, and draws them all in one call:
;;; each a quad the vertex shader turns to the camera's plane as a billboard is, lit as the
;;; monsters are (at the middle of its body, the angle ignored). One that blocks the way has a
;;; box round it, solid and never drawn (SOLID-HIDDEN-P). A brazier burns: its flame is frames of
;;; the strip played on the pool's own clock, with a lamp and embers as a torch has. A prop may be
;;; left out of a generated level by chance, rolled from where it stands so a seed keeps it.

(define-asset (hexmaw props) image #p"sprites/props/props.png"
  :min-filter :nearest :mag-filter :nearest)

(defparameter *glow-radius* 6.5 "How far a glowing prop's lamp reaches (*PROP-KINDS*' :GLOW).")
(defparameter *prop-wall-margin* 0.12
  "Metres between a floor prop's picture, turned to face along a wall, and the wall: past a plinth (0.1 m).")
(defparameter *prop-wall-clearance* 0.95
  "The most a floor prop is moved off a wall to: its half-width (PROP-HALF-WIDTH) and *PROP-WALL-MARGIN*.")
(defparameter *prop-lamp-softness* 0.8
  "How much strong lamp light on a prop is softened (its light over 1 + this times itself): 0 for none.")
(defparameter *glow-clearance* 0.7 "Metres round a glowing clump no floor prop stands in.")
(defparameter *glow-strength* 1.2 "A glowing prop's lamp, times its :GLOW colour.")
(defparameter *cave-glow-chance* 70
  "Percent of a cave block's torches (a block tagged cave) that are glowing growths instead
(ADD-CAVE-GLOW), rolled from where each stands.")
(defparameter *drip-reach* 12.0 "Metres from the eye within which a stalactite drips.")
(defparameter *drip-every* '(2.5 7.0) "Least and most seconds between one stalactite's drops.")
(defparameter *spore-every* '(0.6 1.6) "Least and most seconds between motes rising off a glowing clump.")
(defparameter *spore-ramps* '(("glowcaps" :glass-teal) ("crystals" :glass-violet)
                               ;; Ice crystals: glitter drifting down out of the dark over them.
                               ("ice-crystals" :snow :rise -0.3 :above 2.2 :spread 0.9)
                               ("sun-crystals" :snow :rise -0.3 :above 2.2 :spread 0.9)
                               ("frost-crystals" :snow :rise -0.3 :above 2.0 :spread 0.7))
  "The motes each glowing prop sends off: (NAME RAMP &key RISE ABOVE SPREAD), their spark ramp, the m/s
they drift up (down if below 0, 0.35), where they start over the prop's top (0.7 of its height up)
and the half-width they spread over (0.2).")

(defvar *drip-sources* (make-array 0 :adjustable T :fill-pointer T)
  "Per dripping prop: a vector of single floats, its tip's x y z, the floor under it, the seconds to
its next drop and to that drop's landing (or below 0). CLEAR-LEVEL empties it.")

(defparameter *prop-fps* 10.0 "Frames a second of a prop with several (the brazier's flame).")
(defparameter *brazier-color* (vec 1.05 0.62 0.28) "The light of a brazier's coals.")
(defparameter *brazier-radius* 7.0 "How far a brazier's lamp reaches.")
(defparameter *brazier-flicker* 0.18 "How much a brazier's lamp flickers.")
(defparameter *candle-flicker* 0.22 "How much the lamp of a prop with :LIGHT (candles) flickers.")
(defparameter *candle-merge* 2.5
  "Metres within which props with :LIGHT share one lamp, moved between them: the two candles on an
altar's ends lit a narrow room twice over.")

;;; Breakable props (an urn, the amphora, a crate, a barrel: a kind with :DEBRIS) break as a
;;; window does, from the same blows: a melee blow (WALL-STRIKE), a projectile or a beam reaching
;;; its box, a burst or nova reaching it, a quake under it, a body flung into it (STRIKE-PANES and
;;; STRIKE-PANES-BY-BODY ask STRIKE-PROPS too). Its box goes, its picture goes, and it flies apart
;;; as gibs do (gore.lisp), only gentler: its kind's debris set in the blood strip, no blood, a
;;; clink or clack as each piece bounces. A save keeps which are broken.

(defparameter *debris-speed* '(0.6 2.0) "Slowest and fastest a broken prop's piece flies out, in m/s.")
(defparameter *debris-rise* '(1.0 2.8) "Least and most upward m/s a piece leaves at.")
(defparameter *debris-push* 1.2 "Extra m/s every piece flies along the blow.")
(defparameter *debris-dust* 3 "Puffs of dust a prop breaking throws up.")
(defparameter *debris-sounds* '(:clay :pot-smash :wood :crate-smash) "The crash of each debris kind breaking.")

(defclass prop ()
  ((name :initarg :name :reader prop-name)
   (point :initarg :point :reader prop-point :documentation "On the floor it stands on.")
   (solid :initarg :solid :initform NIL :reader prop-solid :documentation "Its box, if it blocks the way.")
   (broken :initform NIL :accessor broken)
   (lamp :initform NIL :accessor prop-lamp :documentation "Its own lamp, if its kind has a :LIGHT.")
   (put-out :initform NIL :accessor put-out :documentation "True once put out (SET-PROP-LIT)."))
  (:documentation "A prop on the level (*PROP-SPOTS*). A class, so a reload keeps the live ones."))

(defvar *prop-spots* (make-array 0 :adjustable T :fill-pointer T)
  "The props of the level built, in placement order (a save names the broken ones by index).
CLEAR-LEVEL empties it, and ADD-PROP-POOL draws them.")

(defvar *prop-pool* NIL "The level's PROP-POOL, if it has props.")

(defvar *prop-atlas* NIL "The props' strip's index (tools/assemble_props.py), read once.")

(defun prop-atlas ()
  (or *prop-atlas*
      (setf *prop-atlas*
            (with-open-file (in (data-path "sprites/props/props.lisp"))
              (let ((*read-eval* NIL)) (read in))))))

(defun prop-frames (name)
  "NAME's first frame in the props' strip and how many it has."
  (let ((entry (assoc name (getf (prop-atlas) :props) :test #'string-equal)))
    (unless entry (error "No prop ~s in the props' strip." name))
    (values (second entry) (third entry))))

(defun prop-half-width (name)
  "How far NAME's picture reaches either side of its middle, in metres (the strip's index), or 0.3."
  (or (fourth (assoc name (getf (prop-atlas) :props) :test #'string-equal)) 0.3))

(defun prop-kind (name)
  (rest (assoc name hexmaw.blueprint:*prop-kinds* :test #'string-equal)))

(defun prop-skipped-p (point skip)
  "True if a prop at POINT is left out, SKIP percent of the time on a generated level: rolled from
the point, so the same level always has the same props, and the level's random states untouched."
  (and (eq *level* :generated) (plusp skip) (< (point-roll point 0) skip)))

(defparameter *prop-search* 1.5
  "Metres round its spot a prop looks for room when pushing it away from what is near can't clear it
(CLEAR-OF-WALLS): a barrel between a wall and a crate stood in the plinth, with room a cell over.")

(defun clear-of-walls (point clearance)
  "POINT moved, a little at a time, until no solid is within CLEARANCE of it in any of eight
directions at 0.2 m over its floor: 45° walls too, which WALL-NEAR skips (an urn by one stood in its
plinth). CLEARANCE is more than a plinth's depth past its half-width, so it clears a plinth too.
Where pushing can't clear it (squeezed between two things), the nearest spot within *PROP-SEARCH* on
the same floor that is clear. A fresh vec."
  (let* ((p (vcopy point)) (y (float (+ (vy point) 0.2) 0f0))
         (reach (+ (* 2 clearance) 0.1 *prop-search*))
         ;; The solids it could meet, found once: the level isn't indexed yet while it's built, and
         ;; SOLID-AT walks every solid (a sweep took four times as long).
         (near (loop for s across *solids*
                     when (and (< (aref s 1) y (aref s 4))
                               (< (- (aref s 0) reach) (vx p) (+ (aref s 3) reach))
                               (< (- (aref s 2) reach) (vz p) (+ (aref s 5) reach)))
                       collect s)))
    (flet ((solid-p (x z)
             (dolist (s near)
               (when (and (< (aref s 0) x (aref s 3)) (< (aref s 2) z (aref s 5))
                          (< 0f0 (%wedge-depth s x z x z)))
                 (return T)))))
      (when near
        (loop repeat 4
              do (let ((best NIL) (bx 0.0) (bz 0.0))
                   (dotimes (k 8)
                     (let* ((a (* k (/ pi 4))) (dx (float (cos a) 0f0)) (dz (float (sin a) 0f0)))
                       (loop for d from 0.05 to (+ clearance 0.05) by 0.05
                             when (solid-p (float (+ (vx p) (* dx d)) 0f0) (float (+ (vz p) (* dz d)) 0f0))
                               do ;; Down to the centimetre: a 5 cm step left an urn in the plinth.
                                  (let ((lo (- d 0.05)) (hi d))
                                    (dotimes (i 3)
                                      (let ((mid (/ (+ lo hi) 2)))
                                        (if (solid-p (float (+ (vx p) (* dx mid)) 0f0) (float (+ (vz p) (* dz mid)) 0f0))
                                            (setf hi mid)
                                            (setf lo mid))))
                                    (when (and (< hi clearance) (or (null best) (< hi best)))
                                      (setf best hi bx dx bz dz)))
                                  (return))))
                   (unless best (return))
                   (let ((out (- clearance best)))
                     (decf (vx p) (* bx out))
                     (decf (vz p) (* bz out)))))
        ;; Squeezed between two things, pushing leaves it in the middle of both: look round for room.
        (flet ((clear-p (x z)
                 (dotimes (k 8 T)
                   (let* ((a (* k (/ pi 4))) (dx (float (cos a) 0f0)) (dz (float (sin a) 0f0)))
                     (loop for d from 0.0 to clearance by 0.05
                           when (solid-p (float (+ x (* dx d)) 0f0) (float (+ z (* dz d)) 0f0))
                             do (return-from clear-p NIL)))))
               (floor-p (x z)
                 (solid-at (float x 0f0) (float (- (vy point) 0.05) 0f0) (float z 0f0)))
               ;; Nothing between: never through a wall into the next room.
               (reached-p (x z)
                 (loop for i from 1 to 20
                       for f = (/ i 20.0)
                       never (solid-p (float (+ (vx p) (* f (- x (vx p)))) 0f0) (float (+ (vz p) (* f (- z (vz p)))) 0f0)))))
          (unless (clear-p (vx p) (vz p))
            (loop for r from 0.1 to (+ *prop-search* 1e-3) by 0.1
                  for found = (loop for k below 16
                                    for a = (* k (/ pi 8))
                                    for x = (+ (vx p) (* r (cos a))) for z = (+ (vz p) (* r (sin a)))
                                    when (and (clear-p x z) (floor-p x z) (reached-p x z))
                                      return (list x z))
                  when found
                    do (setf (vx p) (float (first found) 0f0) (vz p) (float (second found) 0f0))
                       (return))))))
    p))

(defun keep-on-top (point half)
  "POINT moved in so a picture HALF wide (most of it) stays over the top it stands on: a prop in a
box's edge cell (candles on the end of a dais or an altar) hung over the drop. Only an edge with
nothing as high beyond it counts, so the seams between a floor's slabs don't move it. A fresh vec."
  (let* ((p (vcopy point)) (y (vy point)) (h (* 0.8 half)) (top NIL))
    (flet ((wedge-p (s) (and (< 6 (length s)) (/= 0f0 (aref s 6))))
           (beyond-p (x z)
             ;; Something under the prop's height just past an edge: the top goes on.
             (loop for s across *solids*
                   thereis (and (<= (aref s 0) x (aref s 3)) (<= (aref s 2) z (aref s 5))
                                (<= (aref s 1) (- y 0.05) (aref s 4))))))
      (loop for s across *solids*
            when (and (not (wedge-p s)) (< (abs (- (aref s 4) y)) 0.01)
                      (<= (aref s 0) (vx p) (aref s 3)) (<= (aref s 2) (vz p) (aref s 5)))
              do (setf top s) (return))
      (when top
        (let ((x0 (aref top 0)) (x1 (aref top 3)) (z0 (aref top 2)) (z1 (aref top 5)))
          (when (and (< (- (vx p) x0) h) (< (* 2 h) (- x1 x0)) (not (beyond-p (- x0 0.05) (vz p))))
            (setf (vx p) (+ x0 h)))
          (when (and (< (- x1 (vx p)) h) (< (* 2 h) (- x1 x0)) (not (beyond-p (+ x1 0.05) (vz p))))
            (setf (vx p) (- x1 h)))
          (when (and (< (- (vz p) z0) h) (< (* 2 h) (- z1 z0)) (not (beyond-p (vx p) (- z0 0.05))))
            (setf (vz p) (+ z0 h)))
          (when (and (< (- z1 (vz p)) h) (< (* 2 h) (- z1 z0)) (not (beyond-p (vx p) (+ z1 0.05))))
            (setf (vz p) (- z1 h))))))
    p))

(defun add-prop (name point &optional (skip 0) (drips T))
  "A prop NAME standing at POINT (PLACE-BLOCK, from a block's prop_ empty), unless left out by
chance (PROP-SKIPPED-P), or one on the floor within *GLOW-CLEARANCE* of a glowing clump (a cave's
torch turned into one, placed before its scatter). One that blocks the way gets its box; a brazier burns.
A stalactite drips only with DRIPS: never in a block with lava, whose heat would dry it."
  (when (prop-skipped-p point skip)
    (return-from add-prop))
  ;; A choice, `stones|bones` (a cresset's fires): one of them, rolled from where it stands (BANNER-CHOICE).
  (when (find #\| name)
    (setf name (let ((*room-hangings* NIL)) (banner-choice name point))))
  ;; What whoever holds the camp has brought.
  (let ((by-holder (getf (prop-kind name) :by-holder)))
    (when by-holder
      (setf name (cdr (assoc (camp-holder) by-holder)))))
  ;; A ring (a campfire's stones): each of its things a prop of its own, round the thing itself.
  (let ((ring (getf (prop-kind name) :ring)))
    (when ring
      (loop with n = (length ring)
            for thing in ring for i from 0
            for angle = (* i (/ #.(* 2 (float pi 0f0)) n))
            for r = (* (getf (prop-kind name) :radius) (+ 0.94 (* 0.12 (mod (* i 0.37) 1.0))))
            do (add-prop thing (v+ point (vec (* r (cos angle)) 0 (* r (sin angle)))) 0 drips))))
  ;; What hangs on the end of it (a chain's bucket), a prop of its own.
  (let ((ends (getf (prop-kind name) :ends)))
    (when ends
      (add-prop ends (v- point (vec 0 (getf (prop-kind name) :height) 0)) 0 drips)))
  ;; A row (boots by a wall): each of its things a prop of its own, side by side along the nearest wall, from
  ;; the left as one facing it sees them. As one picture the row swung round as the player walked by.
  (let ((row (getf (prop-kind name) :row)))
    (when row
      (multiple-value-bind (d nx nz) (wall-near (vx point) (+ (vy point) 0.2) (vz point) 2.0)
        (unless d (setf nx 0.0 nz 1.0))
        (loop with gap = (getf (prop-kind name) :gap)
              for thing in row for i from 0
              for along = (* gap (- i (/ (1- (length row)) 2.0)))
              ;; Facing the wall is -N; its right is (NZ, -NX).
              do (add-prop thing (v+ point (vec (* along nz) 0 (- (* along nx)))) 0 drips)))
      (return-from add-prop)))
  ;; Clear of the walls: in a wall's half-metre cell an urn stood in the plinth and, seen aslant, in
  ;; the wall.
  (unless (or (getf (prop-kind name) :hangs) (getf (prop-kind name) :placed))
    (setf point (keep-on-top (clear-of-walls point (min *prop-wall-clearance*
                                                       (+ *prop-wall-margin* (prop-half-width name))))
                             (prop-half-width name))))
  (unless (or (getf (prop-kind name) :glow) (getf (prop-kind name) :hangs))
    (when (find-if (lambda (p)
                     (and (getf (prop-kind (prop-name p)) :glow)
                          (< (abs (- (vy (prop-point p)) (vy point))) 0.5)
                          (< (+ (expt (- (vx (prop-point p)) (vx point)) 2) (expt (- (vz (prop-point p)) (vz point)) 2))
                             (expt *glow-clearance* 2))))
                   *prop-spots*)
      (return-from add-prop)))
  (let* ((kind (prop-kind name)) (r (getf kind :solid))
         (solid (when r
                  (make-solid (- (vx point) r) (vy point) (- (vz point) r)
                              (+ (vx point) r) (+ (vy point) (getf kind :height)) (+ (vz point) r)
                              0 0 (surface-strike (getf kind :material)) T))))
    (when solid (vector-push-extend solid *solids*))
    (vector-push-extend (make-instance 'prop :name name :point (vcopy point) :solid solid) *prop-spots*))
  (let ((kind (prop-kind name)))
    ;; A stalactite drips onto the floor under its tip, if there is one (STEP-DRIPS).
    (when (and drips (getf kind :drips))
      (let* ((tip (- (vy point) (getf kind :height)))
             (floor (let ((floor (floor-below (vx point) tip (vz point))))
                      ;; Or onto water that lies over it.
                      (loop for l across *liquids* for b = (liquid-bounds l)
                            when (and floor (<= (aref b 0) (vx point) (aref b 3)) (<= (aref b 2) (vz point) (aref b 5))
                                      (< floor (aref b 4) tip))
                              do (setf floor (aref b 4)))
                      floor)))
        (when (and floor (< floor tip))
          (vector-push-extend (make-array 6 :element-type 'single-float
                                            :initial-contents (list (vx point) tip (vz point) floor
                                                                    (random (float (second *drip-every*) 0f0)) -1f0))
                              *drip-sources*))))
    ;; Something set out under a leak: drops fall into it from the ceiling.
    (when (getf kind :leak)
      (let ((from (loop for s across *solids*
                        when (and (<= (aref s 0) (vx point) (aref s 3)) (<= (aref s 2) (vz point) (aref s 5))
                                  (< (+ (vy point) 1.0) (aref s 1)))
                          minimize (aref s 1)))
            (into (+ (vy point) (* 0.8 (getf kind :height)))))
        (when from
          (vector-push-extend (make-array 6 :element-type 'single-float
                                            :initial-contents (list (vx point) (- from 0.02) (vz point) into
                                                                    (random (float (second *drip-every*) 0f0)) -1f0))
                              *drip-sources*))))
    ;; A glowing clump sends up motes of its colour, as a torch sends up embers.
    (let ((spores (rest (assoc name *spore-ramps* :test #'string-equal))))
      (when spores
        (destructuring-bind (ramp &key (rise 0.35) above (spread 0.2)) spores
          (destructuring-bind (lo hi) *spore-every*
            (add-ember-source (vx point) (+ (vy point) (or above (* 0.7 (getf kind :height)))) (vz point)
                              spread 0.1 spread lo hi ramp rise))))))
  (let ((glow (getf (prop-kind name) :glow)))
    (when glow
      (destructuring-bind (r g b &optional (radius *glow-radius*) (lift 0.0)) glow
        (add-lamp (v+ point (vec 0 (+ lift (* 0.8 (getf (prop-kind name) :height))) 0))
                  (vec (* r *glow-strength*) (* g *glow-strength*) (* b *glow-strength*)) radius))))
  ;; Candles light a little round them, low down: in a shrine or crypt they stand in for torches.
  ;; A light that hangs shines from near its foot.
  (let ((light (getf (prop-kind name) :light)))
    (when (and light (not (getf (prop-kind name) :fire)))
      (destructuring-bind (r g b radius) light
        (let* ((h (getf (prop-kind name) :height))
               (at (v+ point (vec 0 (if (getf (prop-kind name) :hangs) (* -0.88 h) (* 0.9 h)) 0)))
               (near (find-if (lambda (l)
                                (and (= (flicker l) *candle-flicker*) (null (source l))
                                     (< (vdistance (location l) at) *candle-merge*)))
                              *lamps*)))
          (if near
              ;; Share the nearer candles' lamp: it moves to between them, as bright as before.
              (setf (location near) (v* (v+ (location near) at) 0.5))
              (setf (prop-lamp (aref *prop-spots* (1- (length *prop-spots*))))
                    (add-lamp at (vec r g b) radius :flicker *candle-flicker*)))))))
  ;; One that burns (a brazier, a hanging fire basket): embers, a flickering lamp (in its :LIGHT if it
  ;; has one) and a crackle, from its coals, FIRE of its height up from its foot.
  (let ((fire (getf (prop-kind name) :fire)))
    (when fire
      (let* ((h (getf (prop-kind name) :height))
             (x (vx point)) (z (vz point))
             (y (if (getf (prop-kind name) :hangs) (- (vy point) (* h (- 1 fire))) (+ (vy point) (* h fire)))))
        (add-torch-embers x y z 0.5 (or (getf (prop-kind name) :embers) :fire))
        (vector-push-extend (location (add-lamp (vec x (+ y 0.3) z)
                                                (let ((l (getf (prop-kind name) :light)))
                                                  (if l (vec (first l) (second l) (third l)) *brazier-color*))
                                                (or (fourth (getf (prop-kind name) :light)) *brazier-radius*)
                                                :flicker *brazier-flicker*))
                            *torch-points*)))))

(defun floor-below (x y z)
  "The top of the highest solid under X Y Z, or NIL: the floor a point over it stands above."
  (let ((best NIL))
    (loop for s across *solids*
          do (when (and (<= (aref s 0) x (aref s 3)) (<= (aref s 2) z (aref s 5)) (<= (aref s 4) (+ y 0.01))
                        (or (null best) (< best (aref s 4))))
               (setf best (aref s 4))))
    best))

(defun cave-glow-p (point)
  "True if a cave's torch at POINT is a glowing growth instead (*CAVE-GLOW-CHANCE*)."
  (< (point-roll point 3) *cave-glow-chance*))

(defun add-cave-glow (point &optional (glows '("glowcaps" "crystals")))
  "In place of a cave's torch whose flame stands at POINT: a clump of one of GLOWS (its scatter
set's glowing props, *SCATTER-SETS*) on the floor under it, against its wall, giving light of its
own colour."
  (let ((floor (floor-below (vx point) (vy point) (vz point))))
    (when floor
      (multiple-value-bind (distance nx nz) (wall-near (vx point) (- (vy point) 1.0) (vz point) *torch-wall-reach*)
        (let ((off (if distance (- 0.4 distance) 0.0)))
          (add-prop (nth (mod (point-roll point 5) (length glows)) glows)
                    (vec (+ (vx point) (* (or nx 0.0) off)) floor (+ (vz point) (* (or nz 0.0) off)))))))))

(defun breakable-p (prop)
  (and (not (broken prop)) (prop-solid prop) (getf (prop-kind (prop-name prop)) :debris)))

(defun prop-of-solid (s)
  "The breakable prop whose box is solid S, if any."
  (when (and s (solid-hidden-p s))
    (find-if (lambda (prop) (and (eq s (prop-solid prop)) (breakable-p prop))) *prop-spots*)))

(defun throw-debris (prop from)
  "Throw PROP's pieces out every way and along the blow from point FROM, as gibs, gently."
  (let* ((kind (prop-kind (prop-name prop)))
         (debris (getf kind :debris))
         (p (prop-point prop))
         (r (getf kind :solid))
         (height (getf kind :height))
         (dx (if from (- (vx p) (vx from)) 0.0))
         (dz (if from (- (vz p) (vz from)) 0.0))
         (len (sqrt (+ (* dx dx) (* dz dz)))))
    (when (< 1f-4 len)
      (setf dx (/ dx len) dz (/ dz len)))
    (multiple-value-bind (first count) (gib-set debris)
      (dotimes (piece count)
        (let ((a (random (float (* 2 pi) 0f0)))
              (s (range-random *debris-speed*)))
          (spawn-gib (+ first (* 4 piece))
                     (+ (vx p) (* r (- (random 1.6) 0.8))) (+ (vy p) (* height (+ 0.15 (random 0.6))))
                     (+ (vz p) (* r (- (random 1.6) 0.8)))
                     (+ (* s (cos a)) (* *debris-push* dx))
                     (range-random *debris-rise*)
                     (+ (* s (sin a)) (* *debris-push* dz))
                     :dry T :sound debris))))
    (kick-dust (vec (vx p) (vy p) (vz p)) (* 0.8 r) *debris-dust* (scene +main+))
    (kick-grit (vx p) (vy p) (vz p))))

(defun break-prop (prop &key from quiet)
  "Break PROP, struck from point FROM (or NIL): its box and picture gone, its pieces thrown and its
crash heard, unless QUIET. True if it broke."
  (when (breakable-p prop)
    (setf (broken prop) T)
    (remove-solid (prop-solid prop))
    (when *prop-pool* (show-props *prop-pool*))
    (unless quiet
      (throw-debris prop from)
      (let ((p (prop-point prop)))
        (play-sound (getf *debris-sounds* (getf (prop-kind (prop-name prop)) :debris))
                    (vec (vx p) (+ (vy p) 0.4) (vz p)))))
    T))

(defun prop-reached-p (prop point radius)
  "True if PROP's box is within RADIUS of POINT and a clear line runs from POINT to just off it."
  (let* ((s (prop-solid prop))
         (q (vec (max (aref s 0) (min (vx point) (aref s 3)))
                 (max (aref s 1) (min (vy point) (aref s 4)))
                 (max (aref s 2) (min (vz point) (aref s 5)))))
         (d (vdistance q point)))
    (and (<= d radius)
         (or (< d 0.05)
             ;; Just off the box toward POINT, so its own box doesn't stand in the way.
             (clear-line-p point (nv+ (v* (v- point q) (/ 0.06 d)) q))))))

(defun strike-props (point radius &key (from point) quake)
  "Break every breakable prop within RADIUS of POINT that it reaches in a clear line (a burst, a
nova), or for a QUAKE, every one standing on that floor."
  (let ((struck ()))
    (loop for prop across *prop-spots*
          do (when (and (breakable-p prop)
                        (if quake
                            (and (< (abs (- (vy (prop-point prop)) (vy point))) 1.0)
                                 (<= (vdistance (prop-point prop) point) (+ radius 0.5)))
                            (prop-reached-p prop point radius)))
               (push prop struck)))
    (dolist (prop struck) (break-prop prop :from from))
    struck))

(defun strike-props-by-body (feet radius height x z)
  "A body with FEET, RADIUS and HEIGHT was stopped going along X Z fast enough to be hurt: break
the props it was flung into."
  (let ((len (sqrt (+ (* x x) (* z z)))))
    (when (< 1e-4 len)
      (let ((point (vec (+ (vx feet) (* (+ radius 0.3) (/ x len)))
                        (+ (vy feet) (* 0.4 height))
                        (+ (vz feet) (* (+ radius 0.3) (/ z len))))))
        (loop for prop across *prop-spots*
              do (when (and (breakable-p prop) (prop-reached-p prop point 0.4))
                   (break-prop prop :from feet)))))))

(defun broken-prop-indices ()
  (loop for prop across *prop-spots* for i from 0 when (broken prop) collect i))

(defun break-props-at (indices)
  (dolist (i indices)
    (when (< -1 i (length *prop-spots*))
      (break-prop (aref *prop-spots* i) :quiet T))))

(defun restore-props ()
  "Every broken prop whole again, for a new run."
  (let ((any NIL))
    (loop for prop across *prop-spots*
          do (when (broken prop)
               (setf (broken prop) NIL any T)
               (vector-push-extend (prop-solid prop) *solids*)))
    (when any
      (index-solids)
      (when *prop-pool* (show-props *prop-pool*)))))

(defparameter *prop-vertex-floats* 8 "Position (3), corner across and up (2), first frame, frames, flags (1 glows, 2 hangs).")

(define-shader-entity prop-pool (lit-entity renderable listener)
  ((count :initform 0 :reader pool-count :documentation "Vertices.")
   (clock :initform 0.0 :accessor prop-clock)
   (data :reader pool-data)
   (vbo :reader pool-vbo)
   (vao :reader pool-vao)))

(defun write-prop-vertices (data)
  "Write every prop's quad into DATA: a broken one's corners all in one point, so it draws nothing.
Returns the vertex count."
  (let ((corners '((-0.5 0.0) (0.5 0.0) (0.5 1.0) (-0.5 0.0) (0.5 1.0) (-0.5 1.0)))
        (k 0))
    (loop for prop across *prop-spots*
          for p = (prop-point prop)
          for gone = (broken prop)
          for glows = (+ (if (and (not (put-out prop)) (or (getf (prop-kind (prop-name prop)) :glow) (getf (prop-kind (prop-name prop)) :light)
                                 (getf (prop-kind (prop-name prop)) :fire)))
                             1f0 0f0)
                         (if (getf (prop-kind (prop-name prop)) :hangs) 2f0 0f0))
          do (multiple-value-bind (first frames) (prop-frames (if (put-out prop) (format NIL "~a-out" (prop-name prop)) (prop-name prop)))
               (loop for (u v) in corners
                     for o = (* k *prop-vertex-floats*)
                     do (setf (aref data o) (vx p) (aref data (+ o 1)) (vy p) (aref data (+ o 2)) (vz p)
                              (aref data (+ o 3)) (if gone 0f0 (float u 0f0)) (aref data (+ o 4)) (if gone 0f0 (float v 0f0))
                              (aref data (+ o 5)) (float first 0f0) (aref data (+ o 6)) (float frames 0f0)
                              (aref data (+ o 7)) glows)
                        (incf k))))
    k))

(defun show-props (pool)
  "Write POOL's props again, once one has broken or been mended."
  (let ((count (write-prop-vertices (pool-data pool))))
    (when (gl-name (pool-vbo pool))
      (update-buffer-data (pool-vbo pool) (pool-data pool) :count (* count *prop-vertex-floats* 4)))))

(defun set-prop-lit (name lit &key (test (constantly T)))
  "Light every prop NAME on the level whose point passes TEST, or put it out: its lamp, and its picture
for the strip's NAME-out (tools/put_out.py)."
  (let ((changed NIL))
    (loop for prop across *prop-spots*
          do (when (and (string-equal name (prop-name prop)) (eq (not lit) (not (put-out prop)))
                          (funcall test (prop-point prop)))
               (setf (put-out prop) (not lit) changed T)
               (let ((lamp (prop-lamp prop)))
                 (when lamp
                   (if lit (vector-push-extend lamp *lamps*) (remove-lamp lamp))
                   (unless lit
                     (spray-sparks (location lamp) NIL 26 :ramp :frost :speed '(0.4 1.8)))))))
    (when (and changed *prop-pool*) (show-props *prop-pool*))))

(defmethod initialize-instance :after ((pool prop-pool) &key)
  (let* ((n (max 1 (length *prop-spots*)))
         (data (make-array (* n 6 *prop-vertex-floats*) :element-type 'single-float :initial-element 0f0))
         (stride (* 4 *prop-vertex-floats*))
         (k (write-prop-vertices data)))
    (let ((vbo (make-instance 'vertex-buffer :buffer-data data :data-usage :dynamic-draw)))
      (setf (slot-value pool 'count) k
            (slot-value pool 'data) data
            (slot-value pool 'vbo) vbo
            (slot-value pool 'vao) (make-instance 'vertex-array
                                                  :vertex-form :triangles
                                                  :bindings `((,vbo :size 3 :offset 0 :stride ,stride :index 0)
                                                              (,vbo :size 2 :offset 12 :stride ,stride :index 1)
                                                              (,vbo :size 3 :offset 20 :stride ,stride :index 2)))))))

(defmethod stage :after ((pool prop-pool) (area staging-area))
  (stage (pool-vao pool) area)
  (stage (// 'hexmaw 'props) area))

(defmethod bind-textures :after ((pool prop-pool))
  (bind (// 'hexmaw 'props) :texture0))

(defun add-prop-pool (scene)
  "Enter the level's props, *PROP-SPOTS*, into SCENE as one pool (SETUP-SCENE), if it has any. The
strip's index is read again, so a strip made again since (its cells' size changed) draws right."
  (setf *prop-pool* NIL *prop-atlas* NIL)
  (when (< 0 (length *prop-spots*))
    (enter (setf *prop-pool* (make-instance 'prop-pool)) scene)))

(defvar *drip-point* (vec 0 0 0) "Where a drop lands or leaves, reused.")

(defun step-drips (dt)
  "Let fall a drop of water from each stalactite near the eye when its time comes, a spark of the
:water ramp, and play the plink as it reaches the floor."
  (declare (type single-float dt))
  (when *player*
    (let ((eye (location *player*)) (reach2 (expt (float *drip-reach* 0f0) 2)))
      (loop for d across *drip-sources*
            do (let ((d d))
                 (declare (type (simple-array single-float (6)) d))
                 (when (< (+ (expt (- (aref d 0) (vx eye)) 2) (expt (- (aref d 2) (vz eye)) 2)) reach2)
                   (when (<= 0f0 (aref d 5))
                     (decf (aref d 5) dt)
                     (when (< (aref d 5) 0f0)
                       (setf (vx *drip-point*) (aref d 0) (vy *drip-point*) (aref d 3) (vz *drip-point*) (aref d 2))
                       (play-sound :cave-drip *drip-point*)))
                   (decf (aref d 4) dt)
                   (when (< (aref d 4) 0f0)
                     (destructuring-bind (lo hi) *drip-every*
                       (setf (aref d 4) (+ lo (random (float (- hi lo) 0f0)))))
                     (setf (vx *drip-point*) (aref d 0) (vy *drip-point*) (aref d 1) (vz *drip-point*) (aref d 2))
                     (spray-sparks *drip-point* (vec 0 -1 0) 1 :ramp :water :speed '(0.0 0.2) :spread 0.0)
                     ;; It lands when it has fallen the height under the tip.
                     (setf (aref d 5) (sqrt (/ (* 2 (- (aref d 1) (aref d 3))) (float *spark-gravity* 0f0)))))))))))

(define-handler (prop-pool tick) (dt)
  ;; Wrapped long after any strip's loop, so the clock stays a small float.
  (unless (frozen-p)
    (setf (prop-clock prop-pool) (mod (+ (prop-clock prop-pool) (float dt 0f0)) 3600.0))
    (step-drips (float dt 0f0))))

(defmethod render ((pool prop-pool) (program shader-program))
  (when (< 0 (pool-count pool))
    (let* ((atlas (prop-atlas))
           (camera (camera (scene +main+)))
           (yaw (vy (rotation camera))))
      (setf (uniform program "view_matrix") (view-matrix))
      (setf (uniform program "projection_matrix") (projection-matrix))
      (set-fog-uniforms program)
      (setf (uniform program "light_snap") (float *sprite-light-snap* 0f0))
      (setf (uniform program "light_bands") (float *sprite-light-bands* 0f0))
      (setf (uniform program "props") 0
            (uniform program "cell") (vec2 (getf atlas :cell-width) (getf atlas :cell-height))
            ;; The strip is laid out in rows of cells (tools/append_strip.py): one row was wider than a card takes.
            (uniform program "columns") (float (getf atlas :columns (getf atlas :frames)) 0f0)
            (uniform program "lamp_softness") (float *prop-lamp-softness* 0f0)
            (uniform program "rows") (float (getf atlas :rows 1) 0f0)
            (uniform program "texels_per_metre") (float *texels-per-metre* 0f0)
            (uniform program "right") (vec3 (cos yaw) 0 (sin yaw))
            (uniform program "frame_clock") (* (prop-clock pool) (float *prop-fps* 0f0)))
      (render-array (pool-vao pool) :vertex-count (pool-count pool)))))

(define-class-shader (prop-pool :vertex-shader)
  "layout (location = 0) in vec3 position;
layout (location = 1) in vec2 in_corner;
layout (location = 2) in vec3 in_frames;
uniform mat4 view_matrix;
uniform mat4 projection_matrix;
uniform vec2 cell;
uniform float texels_per_metre;
uniform vec3 right;
uniform float frame_clock;
out vec2 v_texel;
flat out float v_frame;
flat out float v_glows;
out vec3 v_world_position;
out vec3 v_view_position;
flat out vec3 v_probe;

void main(){
  v_glows = mod(in_frames.z, 2.0);
  // One that hangs runs down from its point on the ceiling, its picture stored upside down.
  float down = 1.0 - 2.0 * floor(in_frames.z / 2.0);
  vec2 size = cell / texels_per_metre;
  // Hanging, it runs across the other way too, so its triangles keep their winding (culled otherwise).
  float across = down * in_corner.x;
  vec3 world = position + right * (across * size.x) + vec3(0.0, down * in_corner.y * size.y, 0.0);
  vec4 view_position = view_matrix * vec4(world, 1.0);
  gl_Position = projection_matrix * view_position;
  // The image's first row is its bottom, as Trial loads it.
  v_texel = vec2((across + 0.5) * cell.x, in_corner.y * cell.y);
  // Each prop its own phase from where it stands, so braziers don't flicker in step.
  float phase = floor(fract(sin(dot(position.xz, vec2(12.9898, 78.233))) * 43758.5453) * 16.0);
  // Clamped: MOD by a count that isn't a power of two can round up to the count itself.
  v_frame = in_frames.x + min(mod(floor(frame_clock) + phase, in_frames.y), in_frames.y - 1.0);
  v_world_position = world;
  v_view_position = view_position.xyz;
  // Rooms decide the light at the middle of its body, so the whole prop is lit alike.
  v_probe = position + vec3(0.0, down * 0.5 * size.y, 0.0);
}")

(define-class-shader (prop-pool :fragment-shader)
  "in vec2 v_texel;
flat in float v_frame;
flat in float v_glows;
in vec3 v_world_position;
in vec3 v_view_position;
flat in vec3 v_probe;
uniform sampler2D props;
uniform vec2 cell;
uniform float columns;
uniform float rows;
uniform float lamp_softness;
out vec4 color;

void main(){
  // The rows run down the picture, whose first row of texels is its bottom, as Trial loads it.
  int f = int(v_frame), n = int(columns);
  ivec2 at = ivec2(f - (f / n) * n, int(rows) - 1 - f / n);
  ivec2 t = ivec2(clamp(floor(v_texel), vec2(0.0), cell - 1.0)) + at * ivec2(cell);
  vec4 c = texelFetch(props, t, 0);
  if(c.a < 0.5) discard;
  vec3 light = band_light(light_at(snap_position(v_world_position), vec3(0), 0.0, v_probe));
  vec3 lamp = lamp_part(light);
  vec3 ambient = light - lamp;
  // Lit whatever the angle, a prop under a torch shone where the wall behind it, grazed, didn't:
  // strong lamp light is softened, the more the stronger.
  lamp /= 1.0 + lamp_softness * max(lamp.r, max(lamp.g, lamp.b));
  // A glowing prop's brightest texels (a crystal's, a candle's flame) give light rather than take
  // it, fogged as lamp light is.
  float lit = v_glows * step(0.62, max(c.r, max(c.g, c.b)));
  vec3 glow = mix(c.rgb * lamp, c.rgb, lit);
  color = vec4(fog_lit(c.rgb * ambient * (1.0 - lit), glow, length(v_view_position)), 1.0);
  color.rgb = nova_sweep(color.rgb, v_world_position, false);
}")
