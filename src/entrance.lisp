(in-package #:hexmaw)

;;; A boss's entrance and end (the boss plan's slice 4).
;;;
;;; Asleep, it waits in the dark: its arena's torches are out (DOUSE-ARENA, from the gate's making
;;; and UNSEAL-ARENA), its glow and cast dimmed. As the gate drops behind the player it wakes
;;; (BEGIN-WAKE, from SEAL-ARENA): the torches kindle one after another from the door toward it,
;;; each flaring as it catches, it rises out of its sleep roaring (its roar strip, as at its turn,
;;; turn.lisp: ROAR-PROGRESS) as its cast and glow come up, and its name crosses the view; through
;;; all of it nothing hurts either side (it is still DORMANT, and HURT-PLAYER asks
;;; BOSS-SCENE-P). Its theme comes in with the gate (music.lisp). A load seals the arena at once,
;;; lit, the boss awake (WAKE-BOSS).
;;;
;;; Its death has a beat (BEGIN-DEATH-BEAT, from its tick): the world runs slow for a moment
;;; (*SLOW-MOTION*, creature.lisp), its glow bursts outward as sparks, embers and a curtain of its
;;; colour, the view kicks, and the arena's torches flare and settle, lit again if its turn guttered
;;; them; the music falls silent, and the victory screen follows as before. Nothing hurts the player
;;; meanwhile. None of it is saved: what it shows comes from the arena's state.

(defparameter *wake-time* 3.4 "Seconds from the gate dropping to the boss awake.")
(defparameter *kindle-span* 1.3 "Seconds from the first of its arena's torches kindling to the last, door to far end.")
(defparameter *kindle-flare* 0.55 "Seconds a torch takes to flare up as it catches and settle.")
(defparameter *kindle-peak* 1.9 "How bright a torch flares as it catches, of a torch's light.")
(defparameter *rise-at* 1.0 "Seconds into its wake the boss starts to rise and roar.")
(defparameter *rise-settle* 0.7 "Share of its rise after which its roar settles.")
(defparameter *sleep-shade* 0.32 "What a sleeping boss's cast is multiplied by: dim in the dark.")
(defparameter *sleep-glow* 0.25 "Its rim and lamp asleep, of their full strength.")
(defparameter *boss-banner-at* 1.2 "Seconds into its wake its name crosses the view.")
(defparameter *boss-banner-time* 2.0 "Seconds its name stays.")
(defparameter *wake-rumble* 0.35 "The camera's shake held through its rise, at its roar's height.")

(defparameter *death-slow-time* 1.1 "Seconds of real time its death's slow motion lasts.")
(defparameter *death-slow-rate* 0.3 "How fast the world runs through it.")
(defparameter *beat-time* 2.2 "Seconds its death's beat lasts, from the killing blow.")
(defparameter *beat-sparks* 90 "Sparks its glow bursts into.")
(defparameter *beat-embers* 40 "Embers that drift up after them.")
(defparameter *beat-ring-reach* 9.0 "Metres from it the curtain of its colour bursts out to.")
(defparameter *beat-ring-time* 0.9 "Seconds the curtain takes.")
(defparameter *beat-ring-height* 2.4 "Metres it rises at the start.")
(defparameter *beat-flare* 2.2 "How bright its arena's torches flare as it dies, of a torch's light.")
(defparameter *beat-settle* 1.6 "Seconds they take to settle.")
(defparameter *beat-camera-shake* 1.0 "The camera's kick as it dies, full within 2 m.")
(defparameter *beat-shake-reach* 40.0 "Metres off the kick dies away to nothing.")

(defvar *shade-scratch* (vec3) "Scratch: a sleeping boss's cast (SLEEP-SHADE).")

;;; Asleep, in the dark.

(defun arena-torches (arena)
  "The torches in ARENA's block."
  (declare (ignore arena))
  (loop for torch across *torches*
        when (and (torch-lamp torch) (arena-contains-p (location torch) -0.6))
          collect torch))

(defun douse-arena (arena)
  "Put ARENA's torches out while its boss sleeps; with no boss, or a dead one, it stays lit."
  (let ((boss (arena-boss arena)))
    (when (and boss (not (dead boss)))
      (dolist (torch (arena-torches arena))
        (set-torch-lit torch NIL)))))

(defun light-arena (arena)
  "Every torch of ARENA burning at its own light."
  (dolist (torch (arena-torches arena))
    (set-torch-lit torch T)))

(defun sleep-lift (boss)
  "How far BOSS has come up out of its sleep, 0 to 1: 0 asleep, rising through its wake, 1 awake."
  (let ((arena *arena*))
    (cond ((not (dormant boss)) 1.0)
          ((and arena (eq (arena-boss arena) boss) (arena-wake arena))
           (let ((u (max 0.0 (min 1.0 (/ (- (arena-wake arena) *rise-at*) (- *wake-time* *rise-at*))))))
             (* u u (- 3.0 (* 2.0 u)))))
          (T 0.0))))

(defun sleep-shade (boss shade)
  "SHADE, BOSS's cast, dimmed as far as it sleeps. Into scratch: what it gives is read at once."
  (let ((k (+ *sleep-shade* (* (- 1.0 *sleep-shade*) (sleep-lift boss)))))
    (if (<= 1.0 k)
        shade
        (vsetf *shade-scratch* (* k (vx shade)) (* k (vy shade)) (* k (vz shade))))))

(defun rise-progress (boss)
  "How far through its rise out of its sleep BOSS is, 0 to 1, where its roar settles and the clock
its roaring frames take turns by (as ROAR-PROGRESS, turn.lisp); NIL while it isn't rising."
  (let ((arena *arena*))
    (when (and arena (eq (arena-boss arena) boss) (arena-wake arena) (dormant boss) (not (dead boss))
               (<= *rise-at* (arena-wake arena)))
      (values (min 1.0 (/ (- (arena-wake arena) *rise-at*) (- *wake-time* *rise-at*)))
              *rise-settle*
              (arena-wake arena)))))

;;; The wake.

(defun begin-wake (arena boss)
  "The gate has dropped behind the player: BOSS starts to wake, its torches kindling from the door
toward it."
  (let* ((door (connector-location (arena-door arena)))
         (torches (sort (arena-torches arena) #'<
                        :key (lambda (torch) (vdistance (location torch) door))))
         (n (length torches)))
    (play-sound :boss-sting)
    (setf (arena-wake arena) 0.0
          (kindling arena) (loop for torch in torches
                                 for i from 0
                                 collect (list torch (if (< n 2) 0.0 (* *kindle-span* (/ i (1- n))))))
          ;; Asleep until its wake ends: it neither thinks nor takes harm.
          (dormant boss) T)))

(defun kindle-light (since)
  "A torch's light SINCE seconds after it caught: flaring up, then settling to its own."
  (let ((u (/ since *kindle-flare*)))
    (cond ((< u 0.25) (* *kindle-peak* (/ u 0.25)))
          ((< u 1.0) (+ *kindle-peak* (* (- 1.0 *kindle-peak*) (/ (- u 0.25) 0.75))))
          (T 1.0))))

(defun update-wake (arena boss dt)
  "Run BOSS's wake DT seconds: its torches kindle, it rises and roars, its name crosses the view."
  (let* ((before (arena-wake arena))
         (now (+ before dt)))
    (setf (arena-wake arena) now)
    (loop for (torch at) in (kindling arena)
          do (when (<= at now)
               (cond ((< before at)
                      (set-torch-lit torch T 0.0)
                      (play-sound :torch-kindle (location (torch-lamp torch))))
                     ((<= (- before at) *kindle-flare*)
                      (light-torch torch (kindle-light (- now at)))))))
    (when (and (< before *rise-at*) (<= *rise-at* now))
      (play-sound :boss-wake (location boss)))
    (when (and (< before *boss-banner-at*) (<= *boss-banner-at* now))
      (setf *boss-banner* (boss-title boss)
            *boss-banner-left* *boss-banner-time*))
    (when (< *rise-at* now)
      (kick-camera-from (location boss) (* *wake-rumble* (roar-k boss)) *turn-shake-reach*))
    (when (<= *wake-time* now)
      (when (container boss)
        (kick-dust (location boss) (* 0.6 *boss-quake-radius*) *ogre-dust-puffs* (container boss)))
      (wake-boss arena boss))))

(defun wake-boss (arena boss)
  "BOSS is awake: its torches burn, and it hunts for good."
  (dolist (torch (arena-torches arena))
    (set-torch-lit torch T))
  (setf (arena-wake arena) NIL
        (kindling arena) ()
        (dormant boss) NIL
        (alert boss) *alert-time*)
  ;; The factions' people waiting in it (townsfolk.lisp).
  (wake-arena-guests))

;;; Its end.

(defun begin-death-beat (arena boss)
  "BOSS has just died: the world slows, its glow bursts outward, the view kicks, the torches flare."
  (setf (death-beat arena) 0.0
        *slow-motion* *death-slow-time*
        *slow-motion-rate* *death-slow-rate*)
  (play-sound :boss-fall (location boss))
  (kick-camera-from (location boss) *beat-camera-shake* *beat-shake-reach*)
  (let* ((loc (location boss))
         (chest (vec (vx loc) (+ (vy loc) (* 0.55 (sprite-height boss))) (vz loc)))
         (ramp (if (enraged boss) :lava :fire)))
    (spray-sparks chest (vec 0 1 0) *beat-sparks* :ramp ramp :speed '(4.0 11.0) :spread pi)
    (spray-sparks chest NIL *beat-embers* :kind :ember :ramp ramp)
    (when (container boss)
      (kick-dust loc (* 0.8 *boss-quake-radius*) *ogre-dust-puffs* (container boss))
      (let ((ring (make-instance 'aurora :centre (vcopy loc) :radius 1.0
                                         :colors (mark-colors (boss-glow-color boss)) :spin 0.8 :twist 0.15)))
        (setf (beat-ring arena) ring)
        (enter ring (container boss)))))
  ;; Its torches, to flare (KINDLING is free once it is awake).
  (setf (kindling arena) (arena-torches arena))
  ;; Guttered at its turn, the torches burn again.
  (when (guttered arena)
    (dolist (lamp (guttered arena))
      (setf (flicker lamp) *torch-flicker*))
    (setf (guttered arena) ())))

(defun update-death-beat (arena boss dt)
  "Run BOSS's death beat DT seconds: started at its killing blow, its curtain bursting out, its
arena's torches flaring and settling."
  (unless (death-beat arena)
    (begin-death-beat arena boss))
  (let ((now (incf (death-beat arena) dt)))
    (when (< now *beat-time*)
      (let ((ring (beat-ring arena)))
        (when ring
          (let* ((u (min 1.0 (/ now *beat-ring-time*)))
                 (out (- 1.0 (expt (- 1.0 u) 2)))
                 (inner (+ 0.4 (float (body-radius boss) 0f0)))
                 (centre (centre ring)))
            (setf (vy centre) (floor-height-at (location boss))
                  (aurora-radius ring) (+ inner (* out (- *beat-ring-reach* inner)))
                  (aurora-height ring) (max 0.05 (* (- 1.0 u) *beat-ring-height*))
                  (aurora-strength ring) (- 1.0 u))
            (when (<= 1.0 u)
              (despawn ring)
              (setf (beat-ring arena) NIL)))))
      ;; The torches flare and settle; the dark of a guttered arena lifts.
      (let ((k (+ 1.0 (* (- *beat-flare* 1.0) (max 0.0 (- 1.0 (/ now *beat-settle*)))))))
        (dolist (torch (kindling arena))
          (when (torch-lit torch)
            (light-torch torch k))))
      (setf *ambient-scale* (float (min 1.0 (+ *ambient-scale* (* dt 0.8))) 0f0)))))

(defun end-death-beat (arena)
  "Put an end to ARENA's death beat: its curtain gone, nothing slowed."
  (when (beat-ring arena)
    (despawn (beat-ring arena))
    (setf (beat-ring arena) NIL))
  (setf (death-beat arena) NIL
        (arena-wake arena) NIL
        (kindling arena) ()
        *slow-motion* 0.0))

(defun boss-scene-p ()
  "True while the boss wakes or its death has its beat: nothing hurts the player."
  (let ((arena *arena*))
    (and arena
         (or (arena-wake arena)
             (and (death-beat arena) (< (death-beat arena) *beat-time*)))
         T)))
