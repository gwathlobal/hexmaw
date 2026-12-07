(in-package #:hexmaw)

;;; The stagger meter: the opening the player earns against a boss. A boss's pain chance is 1%,
;;; so it yields by this instead: the right answers fill a thin bar under its health (ADD-STAGGER,
;;; from HURT's :STAGGER and a few hooks), and full, it breaks: it reels for *BOSS-BREAK-TIME*,
;;; doing nothing, showing its flinch's stagger frame, its ward and shield down (REEL, as the
;;; maul's guard break), taking *BOSS-BREAK-DAMAGE-SCALE* times the damage, its rim guttering.
;;;
;;; What fills it, and how much (each doubled while it stands spent after a move, omens.lisp):
;;; - a weapon's blows, by their template (weapons.lisp): the sword's and spear's a little, the
;;;   bash and the sweep much when they land in a wind-up (the timed answer), the spear's counter
;;;   and its point set against the Black Knight's charge, the maul by its charge, the earthshake;
;;; - a full overcharge's damage (*OVERCHARGE-STAGGER*, spells.lisp);
;;; - Absorb swallowing one of its projectiles (*ABSORB-STAGGER*);
;;; - a crash into a wall or a body hard enough to hurt (*CRASH-STAGGER*, creature.lisp), and the
;;;   Black Knight's own charge into a wall (*CHARGE-CRASH-STAGGER*, knight.lisp);
;;; - the Mother Root's roots burnt or torn (*ROOT-STAGGER*, bloodroot.lisp), since a rooted boss has
;;;   no wind-up to bash and can't be thrown.
;;; Plain spells and the Fire Bolt don't: they are damage, not an answer.
;;;
;;; It drains after *STAGGER-HOLD* without any. Each break raises what the next takes by
;;; *BREAK-THRESHOLD-GROWTH*, and for *BREAK-GUARD-TIME* after one nothing fills it and nothing
;;; freezes the boss (HOLDS-OFF-FREEZE-P, skins.lisp's FREEZE), so it can't be held down. A frozen
;;; boss breaks once it thaws, a leaping or diving one once it is down: the two holds never stack.
;;; The reels that were there already (the maul's guard break, the charge's crash and brace) stay
;;; as they are: the moment of a right answer, which also adds stagger.

(defparameter *boss-break-threshold* 100.0 "The stagger that breaks a boss the first time.")
(defparameter *break-threshold-growth* 1.3 "What each break multiplies the next one's threshold by.")
(defparameter *boss-break-time* 2.5 "Seconds a break lasts.")
(defparameter *break-guard-time* 2.0
  "Seconds after a break in which nothing fills the meter and nothing freezes the boss.")
(defparameter *boss-break-damage-scale* 1.5 "What a broken boss's damage taken is multiplied by.")
(defparameter *spent-stagger-scale* 2.0 "What stagger is multiplied by while the boss stands spent after a move.")
(defparameter *stagger-hold* 3.0 "Seconds stagger stays after the last before it starts to drain.")
(defparameter *stagger-drain* 15.0 "Stagger a second it then drains by.")
(defparameter *absorb-stagger* 8.0 "Toward breaking a boss, Absorb swallowing one of its projectiles.")
(defparameter *break-hit-stop* 0.15)
(defparameter *break-camera-shake* 0.5)
(defparameter *break-shake-reach* 14.0)

(defun reset-boss-stagger (boss)
  (setf (break-meter boss) 0.0
        (break-threshold boss) (float *boss-break-threshold* 0f0)
        (broken boss) 0.0
        (stagger-guard boss) 0.0
        (stagger-idle boss) 0.0))

(defun stagger-open-p (boss)
  "True if BOSS's meter takes stagger now: awake, alive, not broken or just after."
  (and (not (dead boss)) (not (dormant boss)) (<= (broken boss) 0.0) (<= (stagger-guard boss) 0.0)))

(defmethod add-stagger ((boss boss) amount)
  (when (and amount (< 0 amount) (stagger-open-p boss))
    (incf (break-meter boss) (float (* amount (if (< 0 (spent boss)) *spent-stagger-scale* 1.0)) 0f0))
    (setf (stagger-idle boss) 0.0)))

(defmethod damage-scale ((boss boss))
  (if (< 0 (broken boss)) *boss-break-damage-scale* 1.0))

(defmethod holds-off-freeze-p ((boss boss))
  (or (< 0 (broken boss)) (< 0 (stagger-guard boss))))

(defmethod note-absorbed :after ((boss boss) projectile)
  (declare (ignore projectile))
  (add-stagger boss *absorb-stagger*))

(defun boss-aloft-p (boss)
  "True while BOSS is coming down from a leap or a dive, which a break waits out."
  (or (and (typep boss 'leaper) (or (airborne boss) (falling boss)))
      (and (typep boss 'flyer) (dive-left boss))))

(defun break-boss (boss)
  "BOSS's meter is full: it breaks."
  (let ((time (float *boss-break-time* 0f0)))
    (setf (broken boss) time
          (break-meter boss) 0.0
          (break-threshold boss) (float (* (break-threshold boss) *break-threshold-growth*) 0f0)
          (reel boss) (max (reel boss) time)
          (brace boss) 0.0)
    ;; Whatever it was doing is broken off: a move in its wind-up ends with no window (omens.lisp).
    (stop-walking boss time)
    (play-sound :boss-break (location boss))
    (kick-dust (location boss) (* 0.4 *boss-quake-radius*) 6 (container boss))
    (kick-camera-from (location boss) *break-camera-shake* *break-shake-reach*)
    (hit-stop *break-hit-stop* boss)
    (note-fight-break boss)))

(defun update-stagger (boss dt)
  "Run BOSS's meter DT seconds, from its tick while it is awake and alive."
  (cond ((< 0 (broken boss))
         (setf (broken boss) (max 0.0 (- (broken boss) dt)))
         (when (<= (broken boss) 0.0)
           (setf (stagger-guard boss) (float *break-guard-time* 0f0))))
        (T
         (setf (stagger-guard boss) (max 0.0 (- (stagger-guard boss) dt)))
         (incf (stagger-idle boss) dt)
         (when (and (< *stagger-hold* (stagger-idle boss)) (< 0 (break-meter boss)))
           (setf (break-meter boss) (max 0.0 (- (break-meter boss) (* dt *stagger-drain*)))))
         (when (and (<= (break-threshold boss) (break-meter boss))
                    (not (status-of boss :freeze))
                    (not (boss-aloft-p boss)))
           (break-boss boss)))))

(defun stagger-fraction (boss)
  "How full BOSS's bar under its health is: the meter, or while broken what is left of the break."
  (if (< 0 (broken boss))
      (/ (broken boss) *boss-break-time*)
      (min 1.0 (/ (break-meter boss) (max 1.0 (break-threshold boss))))))
