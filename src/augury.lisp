(in-package #:hexmaw)

;;; Augury shrines: an evil cult's shrines whose stained glass foretells the run's boss, true and
;;; false. Each shows five windows: two bosses, the true one and a false one, in lancets, and three
;;; second powers (the power of its kit's :SECOND a run draws), the true boss's, the false boss's and
;;; a decoy, in small windows, in an order that says nothing about which is which.
;;;
;;; The run decides it all from its seed (RUN-AUGURY), as it decides its boss (BOSS-FOR-RUN), so every
;;; shrine in a run shows the same five, each in its own order: two shrines showing different lies
;;; would give the truth away. The draw is symmetric: the false boss is a whole boss drawn as a run
;;; would draw one, and a decoy is a second power both bosses could have, so swapping which of the
;;; two is true leaves the same five windows as likely. A player who knows the kits narrows the boss
;;; to two, each with its second power.
;;;
;;; A shrine's blueprint draws its windows with two slot designs, `augury-kind` and `augury-power`
;;; (HEXMAW.BLUEPRINT:*GLASS-DESIGNS*), and PLACE-BLOCK gives each slot its design (AUGURY-DESIGNS).
;;; The generator places a shrine itself on the levels RUN-AUGURY-DEPTHS picks (*RUN-LEVELS*'
;;; :AUGURY-CHANCE), last, like the altar room; the level's entry carries :AUGURY T, so a save
;;; builds it again.

(defparameter *augury-blocks* '("augury-nave" "augury-sanctum" "augury-gallery")
  "The augury shrines, tagged only `augury`: the generator tries them in a shuffled order.")
(defparameter *augury-kind-slot* "augury-kind" "The glass design a shrine's boss windows are drawn with.")
(defparameter *augury-power-slot* "augury-power" "The glass design a shrine's power windows are drawn with.")
(defparameter *augury-power-windows* 3 "Power windows a shrine has: the true second, the false one and decoys.")
(defparameter *augury-everywhere* NIL
  "For testing: a shrine on every level of a run that may have one (*RUN-LEVELS*' :AUGURY-CHANCE).")

(defvar *augury* NIL
  "The level's augury, once asked (RUN-AUGURY), so every shrine of a level built off a run shows
the same. CLEAR-LEVEL forgets it.")
(defvar *augury-shrines* (make-array 0 :adjustable T :fill-pointer T)
  "Each augury shrine of the level, as (MAP-BLOCK DESIGNS), in the order placed: DESIGNS its panes'.
CLEAR-LEVEL empties it.")

(defun augury-powers ()
  "Every power a kit may draw as its second, in *BOSS-KINDS*' order: what a power window may show."
  (remove-duplicates (loop for kind in *boss-kinds* append (copy-list (getf (boss-kit kind) :second)))
                     :from-end T))

(defun kit-second (kind powers)
  "Which of POWERS is KIND's second power: the one its kit draws, else the first a kit may draw."
  (or (find-if (lambda (p) (member p (getf (boss-kit kind) :second))) powers)
      (find-if (lambda (p) (member p (augury-powers))) powers)))

(defun pick-from (list random)
  (nth (random (length list) random) list))

(defun draw-augury (kind second random)
  "The augury for a boss of KIND with SECOND, its lies drawn from RANDOM: a plist of :KIND, :SECOND,
:FALSE-KIND, :FALSE-SECOND and :DECOYS."
  (let* ((false (pick-from (remove kind *boss-kinds* :test #'string-equal) random))
         (false-second (pick-from (getf (boss-kit false) :second) random))
         (shown (remove NIL (remove-duplicates (list second false-second))))
         (pool (remove-if-not (lambda (p) (and (not (member p shown))
                                               (power-allowed-p p kind) (power-allowed-p p false)))
                              (augury-powers)))
         (decoys ()))
    (loop while (and pool (< (+ (length shown) (length decoys)) *augury-power-windows*))
          do (let ((p (pick-from pool random)))
               (push p decoys)
               (setf pool (remove p pool))))
    (list :kind kind :second second :false-kind false :false-second false-second :decoys (nreverse decoys))))

(defun run-augury ()
  "What the level's augury shrines show (DRAW-AUGURY): the boss MAKE-BOSS makes (PLANNED-BOSS), and lies
drawn from the run's seed alone on a generated level, from *BLOCK-RANDOM* elsewhere."
  (or *augury*
      (setf *augury*
            (multiple-value-bind (kind powers) (planned-boss)
              (draw-augury kind (kit-second kind powers)
                           (if (and (eq *level* :generated) *run-seed*)
                               (sb-ext:seed-random-state (logxor *run-seed* #xA06))
                               *block-random*))))))

(defun augury-shown-powers (augury)
  "The powers AUGURY's windows show, true, false and decoys."
  (remove NIL (remove-duplicates (list* (getf augury :second) (getf augury :false-second) (getf augury :decoys)))))

(defun augury-design (thing)
  "The glass design that shows THING, a boss kind (a string) or a power (a keyword)."
  (format NIL "augury-~(~a~)" thing))

(defun augury-designs-expected (augury)
  "The designs a shrine of AUGURY holds, sorted: its two bosses and its powers."
  (sort (mapcar #'augury-design (append (list (getf augury :kind) (getf augury :false-kind))
                                        (augury-shown-powers augury)))
        #'string<))

(defun run-augury-depths (&optional (run-seed (current-run-seed)))
  "The depths of the run RUN-SEED that have an augury shrine: each level whose entry has
:AUGURY-CHANCE rolls it from the run's seed, and if none comes up one of them has one anyway."
  (let* ((random (sb-ext:seed-random-state (logxor run-seed #xA06D)))
         (candidates (loop for entry in (run-levels)
                           for depth from 1
                           when (getf entry :augury-chance) collect (cons depth (getf entry :augury-chance))))
         (chosen (loop for (depth . chance) in candidates
                       for roll = (random 1.0 random)
                       when (or *augury-everywhere* (< roll chance)) collect depth)))
    (or chosen (and candidates (list (car (pick-from candidates random)))))))

(defun augury-order-random (index)
  "The random state the INDEXth shrine of the level orders its windows by."
  (if (and (eq *level* :generated) *run-seed*)
      (sb-ext:seed-random-state (logxor *run-seed* (* #x0DE1 (+ (* 16 *run-depth*) index 1))))
      *block-random*))

(defun shuffled (list random)
  (let ((v (coerce list 'vector)))
    (loop for i from (1- (length v)) downto 1
          do (rotatef (aref v i) (aref v (random (1+ i) random))))
    (coerce v 'list)))

(defun augury-slot-p (design)
  (or (string= design *augury-kind-slot*) (string= design *augury-power-slot*)))

(defun augury-designs (designs map-block)
  "DESIGNS, a block's panes' in order, with each augury slot given its design: the bosses and powers
of the level's augury, in an order of the shrine's own. PLACE-BLOCK calls it; a block with slots is
noted as a shrine (*AUGURY-SHRINES*)."
  (if (notany #'augury-slot-p designs)
      designs
      (let* ((augury (run-augury))
             (random (augury-order-random (length *augury-shrines*)))
             (kinds (shuffled (list (getf augury :kind) (getf augury :false-kind)) random))
             (powers (shuffled (augury-shown-powers augury) random))
             (out (loop for design in designs
                        collect (cond ((string= design *augury-kind-slot*)
                                       (if kinds (augury-design (pop kinds))
                                           (progn (v:warn :hexmaw "An augury shrine has more boss windows than bosses.")
                                                  "lancet-flame")))
                                      ((string= design *augury-power-slot*)
                                       (if powers (augury-design (pop powers))
                                           (progn (v:warn :hexmaw "An augury shrine has more power windows than powers.")
                                                  "quarry")))
                                      (T design)))))
        (when (or kinds powers)
          (v:warn :hexmaw "An augury shrine has too few windows: ~{~(~a~)~^, ~} not shown." (append kinds powers)))
        (vector-push-extend (list map-block out) *augury-shrines*)
        out)))

(defun augury-reached-p (&key (from *spawn-point*))
  "True if the player can walk from FROM to the floor spots of every augury shrine of the level
(wading and swimming where they must), or there is none."
  (or (zerop (length *augury-shrines*))
      (let ((r *player-radius*) (h *player-height*) (*nav-hazards* :swim))
        (multiple-value-bind (si sj sk) (and *nav-grid* (nav-nearest-fitting from r h))
          (when si
            (let ((seen (nav-reached si sj sk r h *step-height*)))
              (every (lambda (shrine)
                       (loop for spot across *pickup-spots*
                             thereis (and (eq (getf spot :block) (first shrine))
                                          (eq :floor (getf spot :tier))
                                          (spot-reached-p spot seen))))
                     *augury-shrines*)))))))

(defun augury-summary (&optional (augury *augury*))
  "One line of what AUGURY foretells, for status."
  (when augury
    (format NIL "~a (~(~a~)), false ~a (~(~a~)), decoys ~{~(~a~)~^ ~}"
            (getf augury :kind) (getf augury :second) (getf augury :false-kind) (getf augury :false-second)
            (getf augury :decoys))))

;;; The lurker: a cultist in the niche behind one window, a caster (a shrine has lava, so no rime
;;; hag), sometimes (its blueprint's spawn skip, scaled by the level's :skip-scale). Sealed in and
;;; seeing nothing through the glass, it would stand there for good, so the shrine's watcher
;;; (AUGURY-WATCH) has it smash its window out once the player is near on the room side, in a clear
;;; line from the window, and fight from the sill. It never leaves the niche (the sill is a metre up),
;;; so the level's checks leave it out of the stranded (STRANDED-CREATURES, kit.lisp).

(defparameter *lurker-reach* 9.0 "Metres from its window the player must come for a lurker to break out.")
(defparameter *lurker-lift* 0.8 "A shrine's creature whose feet are this far over its floor is a lurker: the niches are 1 m up.")
(defparameter *lurker-step* 0.1 "Seconds between the watcher's looks.")

(defvar *augury-lurkers* :unknown
  "The level's lurkers, as (CREATURE . PANE), once AUGURY-LURKERS has found them. CLEAR-LEVEL forgets them.")

(defun augury-lurkers ()
  "The creatures standing in an augury shrine's niches, each with the window in front of it."
  (if (listp *augury-lurkers*)
      *augury-lurkers*
      (setf *augury-lurkers*
            (loop for (block) across *augury-shrines*
                  for low = (map-block-low block) for high = (map-block-high block)
                  append (loop for c across *creatures*
                               for home = (home c)
                               when (and (< (vx low) (vx home) (vx high)) (< (vz low) (vz home) (vz high))
                                         (< (+ (vy low) 0.5 *lurker-lift*) (vy home) (vy high)))
                                 collect (cons c (loop with best = NIL and near = most-positive-single-float
                                                       for pane across *panes*
                                                       for d = (vdistance (pane-centre pane) home)
                                                       when (< d near) do (setf best pane near d)
                                                       finally (return best))))))))

(defun lurker-p (creature)
  (and (assoc creature (augury-lurkers)) T))

(defun lurker-wakes-p (creature pane)
  "True if CREATURE, a lurker, should break PANE out now: alive, its window whole, and the player
within *LURKER-REACH* of it on the other side, in a clear line from the glass."
  (and *player* (not (dead creature)) (not (broken pane))
       (let* ((centre (pane-centre pane))
              (n (pane-normal pane))
              (eye (location *player*))
              (side (v. n (v- eye centre))))
         (and (< (vdistance eye centre) *lurker-reach*)
              ;; The player on the far side of the glass from it.
              (< (* side (v. n (v- (location creature) centre))) 0)
              (clear-line-p (nv+ (v* n (* 0.3 (signum side))) centre) eye)))))

(defclass augury-watch (entity listener)
  ((name :initform :augury-watch)
   (clock :initform 0.0 :accessor watch-clock))
  (:documentation "Has the level's lurkers break out of their niches (LURKER-WAKES-P)."))

(defun add-augury-watch (container)
  "The watcher, on a level with lurkers (SETUP-SCENE)."
  (when (augury-lurkers)
    (enter (make-instance 'augury-watch) container)))

(define-handler (augury-watch tick) (dt)
  (when (and (<= (decf (watch-clock augury-watch) dt) 0) (not (frozen-p)))
    (setf (watch-clock augury-watch) *lurker-step*)
    (loop for (creature . pane) in (augury-lurkers)
          do (when (and pane (lurker-wakes-p creature pane))
               (break-pane pane :from (location creature))
               (setf (alert creature) *alert-time*)))))
