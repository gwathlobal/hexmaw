(in-package #:hexmaw)

;;; Checks a boss fight's grammar (src/omens.lisp) in the running game, faster than real time:
;;; tools/boss_grammar.sh loads this and runs trials. Each trial rebuilds the debug level with
;;; *BOSS-OVERRIDE* set, puts the player in the sealed arena (unkillable, standing still, moved
;;; every few seconds between near, middle and far), and runs the game's update 100 ticks at a time
;;; inside one (GAME ...), muted. It records every announced move: its wind-up in seconds of play,
;;; what it should have been, its window, and any move that started inside another's window.
;;;
;;; (grammar-trial "ogre" '(:fire-volley :shockwave)) runs one; (grammar-sweep) every allowed power
;;; of every kind alone and in pairs; results go to *GRAMMAR-RESULTS*, one plist a trial.

(defvar *grammar-results* ())
(defparameter *grammar-seconds* 45.0 "Seconds of play a trial runs.")
(defparameter *grammar-distances* '(3.0 7.0 11.0) "Metres from the boss the player stands, in turn.")
(defparameter *grammar-move-every* 5.0 "Seconds the player stands at each distance.")
(defparameter *grammar-tolerance* 0.03
  "Seconds a wind-up may differ from what it should be: three ticks, since it is measured from the tick
after its start and the boss's clock adds its steps up in floats (the longest, a first tornado's 2.25 s,
comes out 0.02 short); and beyond that its ambiguous ticks: a hit-stop begun
partway through a tick (a minion's blow at another) freezes whatever ticks after it in that tick, the
boss perhaps, so such a tick is counted apart and the wind-up may have run that much less.")

(defvar *trial* NIL "The trial running: a plist kept by GRAMMAR-TICK.")

(defun trial-boss () (and *arena* (arena-boss *arena*)))

(defun place-player-from-boss (distance)
  "Stand the player DISTANCE metres from the boss, toward the arena's doorway."
  (let* ((boss (trial-boss))
         (loc (location boss))
         (door (connector-location (arena-door *arena*)))
         (dx (- (vx door) (vx loc)))
         (dz (- (vz door) (vz loc)))
         (len (max 1f-3 (sqrt (+ (* dx dx) (* dz dz)))))
         (d (min distance (- len 2.5)))
         (feet (feet *player*)))
    (setf (vx feet) (float (+ (vx loc) (* d (/ dx len))) 0f0)
          (vz feet) (float (+ (vz loc) (* d (/ dz len))) 0f0)
          (vy feet) (float (vy door) 0f0))
    (let ((v (velocity *player*))) (setf (vx v) 0.0 (vy v) 0.0 (vz v) 0.0))
    (setf (vy (rotation *player*)) (float (atan (- (vx loc) (vx feet)) (- (vz feet) (vz loc))) 0f0))
    (place-camera *player*)))

(defun begin-trial (kind powers &key enraged)
  (let ((boss (trial-boss)))
    (setf (max-health *player*) 100000 (health *player*) 100000)
    (place-player-from-boss (first *grammar-distances*))
    (seal-arena :instant T)
    (when enraged
      (setf (health boss) (floor (max-health boss) 3)))
    (setf *game-state* :playing *hit-stop* 0.0
          *trial* (list :kind kind :powers powers :enraged enraged :time 0.0 :last NIL :started NIL
                        :released NIL :first NIL :spent-from NIL :moves () :faults () :ticks 0))))

(defun trial-fault (format &rest args)
  (push (apply #'format NIL format args) (getf *trial* :faults)))

(defun expected-windup (boss name first)
  (move-seconds boss (move-windup boss name) first))

(defun grammar-tick ()
  "Record what the boss's grammar did in the tick just run."
  (let* ((boss (trial-boss))
         (time (getf *trial* :time))
         (move (and boss (move boss)))
         (last (getf *trial* :last)))
    (when boss
      ;; A move ends (or another takes its place).
      (when (and last (not (eq move last)))
        (let ((start (getf *trial* :started))
              (released (getf *trial* :released)))
          (push (list :name last :first (getf *trial* :first) :at start
                      :windup (and released (- released start))
                      :expected (getf *trial* :expected)
                      :broken (not released))
                (getf *trial* :moves))
          (when released
            (let* ((measured (- released start))
                   (least (- measured (getf *trial* :ambiguous 0.0)))
                   (expected (getf *trial* :expected)))
              (unless (<= (- least *grammar-tolerance*) expected (+ measured *grammar-tolerance*))
                (trial-fault "~(~a~) wound up ~,2f s (~,2f of it ambiguous), should be ~,2f~:[~; (first)~]"
                             last measured (- measured least) expected (getf *trial* :first)))))))
      ;; A move begins.
      (when (and move (not (eq move last)))
        (when (< 0.02 (spent boss))
          (trial-fault "~(~a~) started inside a window (~,2f s left)" move (spent boss)))
        (setf (getf *trial* :started) time
              (getf *trial* :ambiguous) 0.0
              (getf *trial* :released) NIL
              (getf *trial* :first) (move-first boss)
              (getf *trial* :expected) (expected-windup boss move (move-first boss))))
      (when (and move (move-released boss) (null (getf *trial* :released)))
        (setf (getf *trial* :released) time))
      ;; Windows: from when it is set to when it runs out.
      (cond ((and (< 0 (spent boss)) (null (getf *trial* :spent-from)))
             (setf (getf *trial* :spent-from) time
                   (getf *trial* :spent-length) (spent boss))
             (when (< (spent boss) (- *boss-min-window* 0.011))
               (trial-fault "window of ~,2f s" (spent boss))))
            ((and (<= (spent boss) 0) (getf *trial* :spent-from))
             (setf (getf *trial* :spent-from) NIL)))
      ;; Its plain attacks (a claw, a slam, a cinder), which no tell announces.
      (let ((attacking (eq (brain boss) :attacking)))
        (when (and attacking (not (getf *trial* :was-attacking)) (null move))
          (incf (getf *trial* :plain 0)))
        (setf (getf *trial* :was-attacking) attacking))
      (setf (getf *trial* :last) move))))

(defun run-trial-ticks (n)
  "Run N ticks of the game, 10 ms each, recording the grammar after each unfrozen one."
  (dotimes (i n)
    ;; A creature's tick asks FROZEN-P as it starts, so a tick counts if the world ran at its start:
    ;; the one in which a hit-stop runs out doesn't, though it is unfrozen after.
    (let ((ran (not (frozen-p))))
      (let ((*frame-ticks* 0))
        (update +main+ (coerce (getf *trial* :time) (quote double-float)) 0.01 0))
      (when (and *player* (< (health *player*) 50000))
        (setf (health *player*) 100000))
      (when ran
      (incf (getf *trial* :time) 0.01)
      ;; A hit-stop begun in this tick: the boss may not have run it.
      (when (and (< 0 *hit-stop*) (trial-boss) (winding-p (trial-boss)))
        (incf (getf *trial* :ambiguous 0.0) 0.01))
      (grammar-tick)
      (let ((k (floor (getf *trial* :time) *grammar-move-every*)))
        (unless (eql k (getf *trial* :leg))
          (setf (getf *trial* :leg) k)
          (place-player-from-boss (nth (mod k (length *grammar-distances*)) *grammar-distances*))))))))

(defun summarise-trial ()
  (let ((counts ()))
    (dolist (m (getf *trial* :moves))
      (incf (getf counts (getf m :name) 0)))
    (setf (getf counts :plain) (getf *trial* :plain 0))
    (list :kind (getf *trial* :kind) :powers (getf *trial* :powers) :enraged (getf *trial* :enraged)
          :seconds (getf *trial* :time) :counts counts :faults (reverse (getf *trial* :faults))
          :timeline (loop for m in (reverse (getf *trial* :moves))
                          collect (format NIL "~,1f ~(~a~)~:[~; broken~]" (getf m :at) (getf m :name) (getf m :broken)))
          :errors (length *runtime-errors*))))

(defun grammar-trial (kind powers &key enraged (seconds *grammar-seconds*))
  "One trial: KIND's boss with POWERS (up to three, the third coming in enraged) for SECONDS of play."
  (setf *boss-override* (list* kind powers))
  (unless (eq *level* :test) (game (start-debug-level)))
  (reload-scene)
  (game (mute :effects) (begin-trial kind powers :enraged enraged))
  (unwind-protect
       (loop repeat (ceiling seconds 1.0)
             do (game (run-trial-ticks 100)))
    (game (unmute)))
  (let ((summary (game (summarise-trial))))
    (push summary *grammar-results*)
    summary))

(defun allowed-powers (kind)
  (remove-if-not (lambda (name) (power-allowed-p name kind)) *boss-power-names*))

(defun grammar-sweep (&key (pairs T) (kinds *boss-kinds*))
  "Every power KINDS may have, alone, then (PAIRS) every pair but two passives, and each kind with
three powers enraged."
  (dolist (kind kinds)
    (let ((powers (allowed-powers kind)))
      (dolist (p powers)
        (grammar-trial kind (list p)))
      (when pairs
        (loop for (a . rest) on powers
              do (dolist (b rest)
                   (unless (and (power-passive-p (find-power a)) (power-passive-p (find-power b)))
                     (grammar-trial kind (list a b))))))
      (let ((attacks (remove-if (lambda (p) (power-passive-p (find-power p))) powers)))
        (when (<= 3 (length attacks))
          (grammar-trial kind (subseq attacks 0 3) :enraged T)
          (grammar-trial kind (list (first attacks) :haste (second attacks)) :enraged T))))))

(defun write-grammar-results (path)
  (with-open-file (out path :direction :output :if-exists :supersede)
    (dolist (r (reverse *grammar-results*))
      (format out "~a ~(~{~a~^ ~}~)~:[~; enraged~] ~,0fs: ~(~{~a ~d~^, ~}~)~@[ ERRORS ~d~]~{~%    FAULT ~a~}~%"
              (getf r :kind) (getf r :powers) (getf r :enraged) (getf r :seconds) (getf r :counts)
              (let ((e (getf r :errors))) (and (< 0 e) e)) (getf r :faults))))
  path)
