(in-package #:hexmaw)

;;; The pantheon's rooms: an altar to each of the dungeon's gods, in a room of its own (the design
;;; is the "Hexmaw: pantheon" document). For now they only stand there: no oath, no gifts, nothing
;;; to press. Each is a set piece (generate.lisp's *SET-PIECE-TAGS*, tag pantheon). The first level of
;;; a run has all seven, so the player meets every god before choosing among them; each level after
;;; (but the settlement's) has one at the roll of *PANTHEON-CHANCE*.

(defparameter *pantheon-blocks*
  '(("the Cinder Sun" "pantheon-cinder-sun")
    ("the Chained King" "pantheon-chained-king")
    ("the Brazier, the Star and the Bolt" "pantheon-elements")
    ("the Halved Coin" "pantheon-coin")
    ("the Black Sun" "pantheon-black-sun")
    ("the Wyrm" "pantheon-wyrm")
    ("the Crown of Fangs" "pantheon-crown"))
  "Each god's name and its rooms (blocks tagged pantheon), tried in turn.")

(defparameter *pantheon-depth* 1 "The level of a run that has every god's room.")

(defparameter *pantheon-chance* 0.4
  "The chance a level of a run after *PANTHEON-DEPTH* (not the settlement's) has a god's room.")

(defparameter *pantheon-from* '(0.1 0.8)
  "The share of the level's rooms from which the first god's room is due and the last's: the seven
spread between, so growth places them through the level rather than in a heap.")

(defparameter *pantheon-everywhere* NIL
  "True to give every generated level every god's room, for testing.")

(defparameter *pantheon-override* NIL
  "A god's name (as *PANTHEON-BLOCKS* has it) to place alone on every level that has the gods, for testing.")

(defun run-pantheon (&optional (run-seed (current-run-seed)))
  "The gods' rooms of the run RUN-SEED, an alist of depth and the gods (entries of *PANTHEON-BLOCKS*)
there: all of them at *PANTHEON-DEPTH*, shuffled; and each level after it but the settlement's rolls
*PANTHEON-CHANCE*, each that comes up taking the next of the gods shuffled again, so none stands twice
after the first level. All from the run's seed on a random state of its own."
  (let* ((random (sb-ext:seed-random-state (logxor run-seed #xA17A2)))
         (all (shuffled *pantheon-blocks* random))
         (gods (shuffled *pantheon-blocks* random)))
    (loop for entry in (run-levels)
          for depth from 1
          for roll = (random 1.0 random)
          if (= depth *pantheon-depth*)
            collect (cons depth all)
          else if (and gods (< *pantheon-depth* depth) (not (getf entry :core)) (< roll *pantheon-chance*))
                 collect (list depth (pop gods)))))

(defun pantheon-pieces (entry seed)
  "The gods' rooms for the level of ENTRY built from SEED as set pieces (GENERATE-LEVEL), if
RUN-PANTHEON gives its depth any: each due from its share of *PANTHEON-FROM* of the level's rooms on,
and 4 blocks in. Off a run (the debug level) none."
  (declare (ignore seed))
  (unless (getf entry :core)
    (let ((gods (when (eq *level* :generated)
                  (if *pantheon-everywhere*
                      *pantheon-blocks*
                      (cdr (assoc *run-depth* (run-pantheon)))))))
      (when (and gods *pantheon-override*)
        (setf gods (list (or (assoc *pantheon-override* *pantheon-blocks* :test #'string-equal) (first gods)))))
      (destructuring-bind (lo hi) *pantheon-from*
        (loop for god in gods
              for i from 0
              collect (list (format NIL "the altar of ~a" (first god)) (rest god)
                            (+ lo (* (- hi lo) (/ i (max 1 (1- (length gods)))))) 4))))))

(defun pantheon-missing ()
  "The gods whose rooms the level built should have and hasn't (RUN-PANTHEON), by name."
  (when (and (eq *level* :generated) (not (getf (current-level-entry) :core)))
    (loop for god in (if *pantheon-everywhere* *pantheon-blocks* (cdr (assoc *run-depth* (run-pantheon))))
          unless (loop for block across *map-blocks*
                       thereis (member (map-block-name block) (rest god) :test #'string=))
            collect (first god))))

(defparameter *town-shrines*
  '((:temple "pantheon-cinder-sun") (:yard "pantheon-chained-king") (:market "pantheon-coin"))
  "The town's tame gods, each quarter's (settlement.lisp's *QUARTERS*): the room put at the shrine
doorway its quarter opens on (town.txt's `door shrine`, generate.lisp's ATTACH-SHRINES).")

(defun town-shrine (zone)
  "The god's room the town puts at a shrine doorway of quarter ZONE (*TOWN-SHRINES*), or NIL."
  (second (assoc zone *town-shrines*)))
