(in-package #:hexmaw)

;;; The pantheon's rooms: an altar to each of the dungeon's gods, in a room of its own (the design
;;; is the "Hexmaw: pantheon" document). For now they only stand there: no oath, no gifts, nothing
;;; to press. Each is a set piece (generate.lisp's *SET-PIECE-TAGS*, tag pantheon), placed on some
;;; levels of a run, a god at most once a run.

(defparameter *pantheon-blocks*
  '(("the Cinder Sun" "pantheon-cinder-sun")
    ("the Chained King" "pantheon-chained-king")
    ("the Brazier, the Star and the Bolt" "pantheon-elements")
    ("the Halved Coin" "pantheon-coin")
    ("the Black Sun" "pantheon-black-sun")
    ("the Wyrm" "pantheon-wyrm")
    ("the Crown of Fangs" "pantheon-crown"))
  "Each god's name and its rooms (blocks tagged pantheon), tried in turn.")

(defparameter *pantheon-chance* 0.4
  "The chance a level of a run (not the settlement's) has a god's room.")

(defparameter *pantheon-everywhere* NIL
  "True to give every generated level a god's room, for testing.")

(defparameter *pantheon-override* NIL
  "A god's name (as *PANTHEON-BLOCKS* has it) to place on every level that has a room, for testing.")

(defun run-pantheon (&optional (run-seed (current-run-seed)))
  "The gods' rooms of the run RUN-SEED, an alist of depth and god (an entry of *PANTHEON-BLOCKS*):
every level of RUN-LEVELS but the settlement's rolls *PANTHEON-CHANCE* from the run's seed, on a
random state of its own, and each that comes up takes the next of the gods shuffled by it, so no
god stands twice in a run."
  (let* ((random (sb-ext:seed-random-state (logxor run-seed #xA17A2)))
         (gods (shuffled *pantheon-blocks* random)))
    (loop for entry in (run-levels)
          for depth from 1
          for roll = (random 1.0 random)
          when (and gods (not (getf entry :core)) (or *pantheon-everywhere* (< roll *pantheon-chance*)))
            collect (cons depth (pop gods)))))

(defun pantheon-pieces (entry seed)
  "The god's room for the level of ENTRY built from SEED as a set piece (GENERATE-LEVEL), if
RUN-PANTHEON gives its depth one: from 30% of the level's rooms on and 4 blocks in. Off a run
(the debug level) none."
  (declare (ignore seed))
  (unless (getf entry :core)
    (let ((god (if (eq *level* :generated)
                   (cdr (assoc *run-depth* (run-pantheon)))
                   NIL)))
      (when (and god *pantheon-override*)
        (setf god (or (assoc *pantheon-override* *pantheon-blocks* :test #'string-equal) god)))
      (when god
        (list (list (format NIL "the altar of ~a" (first god)) (rest god) 0.3 4))))))
