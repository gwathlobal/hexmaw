(in-package #:hexmaw)

;;; Phase two turns the room. At half health the boss stops between moves for *TURN-TIME*: it
;;; roars and can't be hurt, its rim and lamp take phase two's colour, and the arena turns as its
;;; kit says (:ROOM): the ogre's, imp's, acolyte's and knight's dry grooves fill with lava
;;; (:CHANNELS), the necromancer's, wraith's, riftwalker's and harpy's torches gutter (:GUTTER),
;;; the Winter Crone's rime spreads (:RIME, her hoarfrost, hag.lisp). The Mother Root's roots
;;; already are its room and only quicken; the Hierophant's turn is its phase-two power. Then its
;;; phase-two power comes first in its rotation, slow as any first use, as its lesson; and from then
;;; on two powers it has already shown may come one straight after the other, with one window
;;; after the second.
;;;
;;; The arena keeps what it turned into (TURNED, saved as :ARENA :TURNED), so a load turns it again
;;; at once (TURN-ROOM :INSTANT), and UNSEAL-ARENA turns it back.

(defparameter *turn-time* 2.5 "Seconds its turn lasts: it roars, can't be hurt, and the room turns.")
(defparameter *turn-room-at* 1.4 "Seconds left of its turn when the room turns.")
(defparameter *phase-glow-color* (vec 1.0 0.1 0.12) "Its rim and lamp from its turn on: phase two's crimson.")
(defparameter *gutter-time* 1.2 "Seconds its arena's torches take to gutter.")
(defparameter *gutter-floor* 0.2 "What a guttered torch keeps of its light.")
(defparameter *gutter-flicker* 0.45 "How far a guttered torch's light wavers, as a fraction.")
(defparameter *groove-sparks* 10 "Lava sparks a metre of groove throws as it fills.")
(defparameter *chain-chance* 50
  "Percent chance that an enraged boss's power it has shown before goes straight into the next one
it has shown before, with no window between.")

(defun boss-room (boss)
  "What BOSS's arena turns into at its turn: :CHANNELS, :GUTTER, :RIME or NIL (its kit's :ROOM)."
  (getf (monster-boss-kit (creature-template boss)) :room))

(defun boss-glow-color (boss)
  (if (enraged boss) *phase-glow-color* *boss-glow-color*))

;;; The turn.

(defun phase-two-first (boss)
  "Put BOSS's phase-two power next in its rotation, if it is one the rotation has."
  (let ((name (car (last (boss-powers boss))))
        (n (rotation-count boss)))
    (loop for k below n
          when (eq (rotation-nth boss k) name)
            do (setf (rotation-index boss) k
                     (rotation-wait boss) 0.0)
               (return))))

(defun begin-turn (boss)
  "BOSS enrages: the turn begins (ENRAGE, between moves)."
  (setf (turning boss) *turn-time*
        (roar boss) *turn-time*)
  (stop-walking boss *turn-time*)
  (phase-two-first boss))

(defun update-turn (boss dt)
  "Run BOSS's turn DT seconds: the room turns *TURN-ROOM-AT* before its end."
  (when (< 0 (turning boss))
    (let ((before (turning boss)))
      (setf (turning boss) (max 0.0 (- before dt)))
      (when (and (< *turn-room-at* before) (<= (turning boss) *turn-room-at*))
        (let ((arena *arena*))
          (when (and arena (eq (arena-boss arena) boss) (not (turned arena)))
            (turn-room arena (boss-room boss))))))))

;;; The room.

(defun arena-grooves (arena)
  (declare (ignore arena))
  (loop for groove across *grooves*
        when (arena-contains-p (vec (* 0.5 (+ (aref groove 0) (aref groove 3))) 0
                                    (* 0.5 (+ (aref groove 2) (aref groove 5))))
                               0.0)
          collect groove))

(defun refresh-nav-hazards (x0 z0 x1 z1)
  "Mark again which nav cells between X0 Z0 and X1 Z1 lie under lava: a liquid come or gone."
  (let ((grid *nav-grid*))
    (when grid
      (let ((hazard (nav-hazard grid))
            (floors (nav-floors grid))
            (cell (nav-cell-size grid)))
        (loop for i from (max 0 (floor (- x0 (nav-x0 grid)) cell))
                to (min (1- (nav-width grid)) (floor (- x1 (nav-x0 grid)) cell))
              do (loop for j from (max 0 (floor (- z0 (nav-z0 grid)) cell))
                         to (min (1- (nav-depth grid)) (floor (- z1 (nav-z0 grid)) cell))
                       do (dotimes (k (nav-layers grid))
                            (let ((y (aref floors i j k)))
                              (when (< most-negative-single-float y)
                                (let ((x (+ (nav-x0 grid) (* cell (+ i 0.5))))
                                      (z (+ (nav-z0 grid) (* cell (+ j 0.5)))))
                                  (setf (aref hazard i j k) (if (< 0 (hazard-at x (+ y 0.05) z)) 1 0))))))))))))

(defun fill-grooves (arena container &key instant)
  "Fill ARENA's grooves with lava: their surfaces, glow and embers, and the nav grid keeps out of them."
  (setf (turn-embers arena) (fill-pointer *ember-sources*))
  (let ((*map-block* (arena-block arena)))
    (dolist (g (arena-grooves arena))
      (push (add-liquid container :lava (aref g 0) (aref g 1) (aref g 2) (aref g 3) (aref g 4) (aref g 5))
            (turn-liquids arena))
      (refresh-nav-hazards (aref g 0) (aref g 2) (aref g 3) (aref g 5))
      (unless instant
        (let* ((w (- (aref g 3) (aref g 0))) (d (- (aref g 5) (aref g 2)))
               (count (max 4 (round (* *groove-sparks* (max w d))))))
          (dotimes (i (ceiling count 6))
            (spray-sparks (vec (+ (aref g 0) (random w)) (aref g 4) (+ (aref g 2) (random d)))
                          NIL 6 :ramp :lava :speed '(2.0 5.0))))))))

(defun drain-grooves (arena)
  "Take the lava out of ARENA's grooves again."
  (dolist (liquid (turn-liquids arena))
    (let ((s (liquid-bounds liquid)))
      (remove-liquid liquid)
      (refresh-nav-hazards (aref s 0) (aref s 2) (aref s 3) (aref s 5))))
  (setf (turn-liquids arena) ())
  (when (turn-embers arena)
    (setf (fill-pointer *ember-sources*) (min (fill-pointer *ember-sources*) (turn-embers arena))
          (turn-embers arena) NIL)))

(defun arena-torch-lamps (arena)
  "The lamps of the torches in ARENA's block."
  (declare (ignore arena))
  (loop for lamp across *lamps*
        when (and (null (source lamp))
                  (find (location lamp) *torch-points* :test #'eq)
                  (arena-contains-p (location lamp) -0.6))
          collect lamp))

(defun light-torches (arena k)
  "Set ARENA's torches to K of their light, wavering the more the lower it is."
  (dolist (lamp (guttered arena))
    (let ((color (color lamp)))
      (setf (vx color) (* k (vx *torch-color*))
            (vy color) (* k (vy *torch-color*))
            (vz color) (* k (vz *torch-color*))
            (flicker lamp) (float (+ *torch-flicker* (* (- *gutter-flicker* *torch-flicker*)
                                                       (/ (- 1.0 k) (- 1.0 *gutter-floor*))))
                                  0f0)))))

(defun gutter-torches (arena &key instant)
  (setf (guttered arena) (arena-torch-lamps arena)
        (gutter arena) (if instant 1.0 0.0))
  (when instant
    (light-torches arena *gutter-floor*)))

(defun update-gutter (arena dt)
  (when (and (guttered arena) (< (gutter arena) 1.0))
    (setf (gutter arena) (min 1.0 (+ (gutter arena) (/ dt *gutter-time*))))
    (let ((u (gutter arena)))
      (light-torches arena (+ 1.0 (* (- *gutter-floor* 1.0) (- 1.0 (expt (- 1.0 u) 2))))))))

(defun turn-room (arena room &key instant)
  "Turn ARENA into its boss's phase two, as ROOM says (BOSS-ROOM). INSTANT does it at once, with no
show: a load."
  (let ((container (and (arena-boss arena) (container (arena-boss arena)))))
    (setf (turned arena) (or room :none))
    (when container
      (case room
        (:channels (fill-grooves arena container :instant instant))
        (:gutter (gutter-torches arena :instant instant))))
    (unless instant
      (play-sound :arena-turn (location (arena-boss arena))))))

(defun unturn-room (arena)
  "Put ARENA back as it was built."
  (drain-grooves arena)
  (when (guttered arena)
    (light-torches arena 1.0)
    (dolist (lamp (guttered arena))
      (setf (flicker lamp) *torch-flicker*)))
  (setf (guttered arena) ()
        (gutter arena) 0.0
        (turned arena) NIL))

;;; The chain: enraged, a power it has shown before may go straight into the next it has shown
;;; before. END-MOVE asks.

(defun chain-next-p (boss name)
  "True if BOSS, ending its move NAME, goes straight into its next power with no window."
  (let ((next (next-power boss)))
    (and (enraged boss)
         (not (chained boss))
         (move-power-p boss name)
         next
         (member next (seen-powers boss))
         (not (holds-powers-p boss))
         (power-cooled-p boss next)
         (budget-allows-p boss next)
         (in-band-p boss next)
         (funcall (power-usable (find-power next)) boss)
         (< (random 100 *roll-random*) *chain-chance*))))

(defun preload-turn (scene)
  "Stage what an arena's turn makes mid-fight: lava's surface."
  (when (< 0 (length *grooves*))
    (preload (make-instance 'liquid-surface :surface-texture (// 'hexmaw 'lava-flow)) scene)))
