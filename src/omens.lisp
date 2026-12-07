(in-package #:hexmaw)

;;; A boss fight's grammar: every announced move warns the same way, comes in a readable order,
;;; and leaves a window after it.
;;;
;;; An announced move is a boss power, or one of its kind's own moves that the kind's template
;;; names in :TELLS (monster.lisp): the Crone's frost nova, the Black Knight's charge. Each has an
;;; omen saying what the player should do as it winds up: :MOVE (leave where it lands), :GUARD
;;; (shield, sidestep or Absorb what comes through the air) or :STRIKE (it can be interrupted while
;;; it works: a bash, a sweep, an earthshake, a full maul blow or overcharge). Through its wind-up the
;;; rim and lamp take the omen's colour and brighten, a cue sounds at the boss, the bar names it and
;;; fills (hud.lisp), and a mark lies where a ground strike will land.
;;;
;;; - A move is latched as it begins (NOTE-MOVE-START, from START-ATTACK and the votary's recoil)
;;;   and as it is released (NOTE-MOVE-RELEASE: a blow or cast landing, a leap's take-off, a dive's
;;;   or charge's start, a recoil's burst); its end is seen in the boss's tick (FOLLOW-MOVE),
;;;   whatever ends it.
;;; - Pace: until the release a move's wind-up runs at a fixed pace, *BOSS-MIN-WINDUP* at least,
;;;   *FIRST-USE-SLOWDOWN* times as long the first time, whatever Haste and enrage do to the rest.
;;; - Window: after a released move it stands spent (SPENT) for its MOVE-WINDOW, at least
;;;   *BOSS-MIN-WINDOW*, turning slowly, its rim dim. After a power's window comes *BOSS-POWER-GAP*
;;;   before the next power; after any first use, *FIRST-USE-GAP* at least. The kind's own moves wait
;;;   only for the window, or the powers, asked first, would leave them no turn.
;;; - Rotation: its active powers in the order they were drawn, the next waiting until the player
;;;   stands in its band, skipped after *BOSS-ROTATION-PATIENCE* of being ready but not usable.
;;; - Budget: one area strike pending at a time (AREA-LEFT), one standing field (STANDING-FIELD-P);
;;;   its minions hold their specials while it winds up (HOLDS-MINIONS-P).

(defparameter *boss-min-windup* 0.8 "Seconds every announced move winds up at least, at any speed.")
(defparameter *first-use-slowdown* 1.5 "How much longer a move's first wind-up is: its lesson.")
(defparameter *boss-min-window* 0.9 "Seconds at least it stands spent after a move.")
(defparameter *boss-window-scale* 0.75
  "Its window after a move against the move's wind-up or a power's pause: a quarter shorter, so a player
it has frozen or thrown still has something coming.")
(defparameter *first-use-gap* 3.0 "Seconds at least after a move's first use before a power starts.")
(defparameter *boss-rotation-patience* 3.0
  "Seconds the next power waits, ready, for the player to stand in its band before it is skipped.")
(defparameter *boss-spent-turn* 0.8 "Radians a second it turns while spent.")

(defparameter *omen-colors*
  (list :move (vec 1.0 0.16 0.32) :guard (vec 0.28 0.52 1.0) :strike (vec 0.4 1.0 0.3))
  "Each omen's colour, on the rim, the lamp, the mark and the bar: far from the boss's orange and the
elites' cyan, violet and bone-white.")
(defparameter *omen-labels* '(:move "Move" :guard "Guard" :strike "Strike"))
(defparameter *omen-rim* '(0.6 1.0) "Rim strength at the start of a wind-up and at its release.")
(defparameter *omen-lamp-boost* 1.5 "How much brighter than its rim its lamp grows by the release.")
(defparameter *omen-rim-width* 2 "Texels its rim is wide while it winds up (1 otherwise).")
(defparameter *spent-glow* 0.2 "Its rim's strength while spent.")
(defparameter *omen-cues* '(:move :boss-gather-move :guard :boss-gather-guard :strike :boss-gather-strike)
  "The cue each omen's wind-up sounds at the boss.")

(defparameter *mark-height* 0.6 "Metres a mark's curtain rises.")
(defparameter *mark-strength* '(0.35 1.0) "A mark's strength at the start of the wind-up and at the release.")
(defparameter *volley-mark-radius* 2.5 "Metres out from the boss that a volley's arc stands.")
(defparameter *volley-mark-arc* 0.45 "Radians either side of the aim that a volley's arc spreads.")

(defun mark-colors (color)
  "An aurora's five colours for a mark in COLOR (as *GRAVE-AURORA-COLORS*)."
  (flet ((shade (k w)
           (vec (min 1.0 (+ (* k (vx color)) w)) (min 1.0 (+ (* k (vy color)) w)) (min 1.0 (+ (* k (vz color)) w)))))
    (list (shade 1.0 0.0) (shade 1.0 0.25) (shade 0.8 0.0) (shade 0.5 0.0) (shade 0.9 0.5))))

(defun omen-mark-colors (omen)
  "An aurora's five colours for OMEN's mark."
  (mark-colors (getf *omen-colors* omen *boss-glow-color*)))

;;; Tells.

(defgeneric tell-label (creature name label)
  (:documentation "What CREATURE's own move NAME is called now, LABEL being its tell's: a kind whose
move changes with its phase names it anew (knight.lisp).")
  (:method (creature name label) (declare (ignore creature name)) label))

(defun move-tell (creature name)
  "What CREATURE's move NAME is announced as: true if it is, then its label, omen, the seconds its
strike stays pending (NIL for no area strike) and whether it raises a standing field. Its kind's
tell, or the boss power of that name."
  (let* ((template (creature-template creature))
         (entry (and name template (assoc name (monster-tells template)))))
    (cond (entry
           (destructuring-bind (label omen &key area field) (rest entry)
             (values T (tell-label creature name label) omen area field)))
          ((and name (typep creature 'boss) (gethash name *boss-powers*))
           (let ((power (gethash name *boss-powers*)))
             (values T (boss-power-label creature name) (power-omen power) (power-area power) (power-field-p power))))
          (T NIL))))

(defun move-label (creature name)
  (nth-value 1 (move-tell creature name)))

(defun move-omen (creature name)
  (nth-value 2 (move-tell creature name)))

(defun move-power-p (boss name)
  "True if NAME is one of BOSS's powers."
  (and name (member name (boss-powers boss)) T))

;;; Pace.

(defun move-seconds (boss nominal &optional (first (move-first boss)))
  "Real seconds a wind-up NOMINAL seconds long at speed 1 takes BOSS: never under *BOSS-MIN-WINDUP*,
longer the first time."
  (* (max *boss-min-windup* nominal) (if first *first-use-slowdown* 1.0)))

(defun winding-p (boss)
  "True while BOSS's announced move has yet to be released."
  (and (move boss) (not (move-released boss))))

(defun windup-rate (boss)
  (let ((nominal (max 1f-3 (move-windup boss (move boss)))))
    (/ nominal (move-seconds boss nominal))))

(defun boss-step-rate (boss)
  "How fast BOSS's attack runs against real time: its announced wind-up at its fixed pace, the rest at
its ATTACK-SPEED (Haste, enrage)."
  (if (winding-p boss) (windup-rate boss) (attack-speed boss)))

(defmethod cast-pace ((boss boss)) (boss-step-rate boss))

;; Only a Strike may be broken by pain: Move says get off where it lands, Guard what comes through
;; the air, and a flinch in their wind-up let the spear's thrust stunlock a boss (a Harpy Queen rising
;; to a ledge sank back at every thrust).
(defmethod holds-through-pain-p ((boss boss))
  (and (winding-p boss)
       (not (eq (move-omen boss (move boss)) :strike))))

;;; The move's course.

;; A power running is the move; else its kind's (a leap, a dive, an ability).
(defmethod starting-move ((boss boss))
  (or (boss-power boss) (call-next-method)))

(defmethod note-move-start ((boss boss) &optional name)
  (let ((name (or name (starting-move boss))))
    (when (cue boss)
      (setf (cue boss) (cut-sound (cue boss))))
    (multiple-value-bind (known label omen) (move-tell boss name)
      (cond (known
             (let ((first (not (member name (seen-powers boss))))
                   (power (and (move-power-p boss name) (find-power name))))
               (when first
                 (push name (seen-powers boss)))
               (setf (move boss) name
                     (move-released boss) NIL
                     (move-first boss) first
                     (move-window boss) (float (max *boss-min-window*
                                                    (* *boss-window-scale*
                                                       (max (move-seconds boss (move-windup boss name) NIL)
                                                            (if power (power-pause power) 0.0))))
                                               0f0))
               (let ((clip (getf *omen-cues* omen)))
                 (when clip
                   (setf (cue boss) (play-sound clip (location boss)))))
               (note-fight-move boss label)))
            (T
             (setf (move boss) NIL
                   (move-released boss) NIL
                   (move-first boss) NIL))))))

(defmethod note-move-release ((boss boss))
  (when (winding-p boss)
    (setf (move-released boss) T
          ;; The cue has done its work; a broken cast cuts it, a released one plays out.
          (cue boss) NIL)
    (let ((area (nth-value 3 (move-tell boss (move boss)))))
      (when (and area (< 0 area))
        (setf (area-left boss) (float area 0f0))))))

(defun end-move (boss)
  "BOSS's move is over: a window if it was released, the gap before its next power."
  (let ((name (move boss))
        (released (move-released boss))
        (first (move-first boss)))
    (when (cue boss)
      (setf (cue boss) (cut-sound (cue boss))))
    (setf (move boss) NIL
          (move-released boss) NIL
          (move-first boss) NIL)
    (unless (dead boss)
      (let* ((chain (and released (not first) (chain-next-p boss name)))
             (window (if (and released (not chain)) (move-window boss) 0.0)))
        ;; Enraged, a shown power may go straight into the next shown one (turn.lisp): no window and
        ;; no gap after the first, the window after the second.
        (when released
          (setf (chained boss) chain))
        (when (< 0 window)
          (setf (spent boss) window)
          (stop-walking boss window))
        (when (and (move-power-p boss name) (not chain))
          (setf (power-gap boss) (max (power-gap boss) (+ window *boss-power-gap*))))
        (when first
          (setf (power-gap boss) (max (power-gap boss) (+ window *first-use-gap*))))))))

(defun follow-move (boss dt)
  "Run BOSS's grammar DT seconds: its window and pending area count down, a move that has ended
ends, and the next power's patience counts while it is ready."
  (setf (spent boss) (max 0.0 (- (spent boss) dt))
        (area-left boss) (max 0.0 (- (area-left boss) dt)))
  (when (and (move boss) (or (dead boss) (not (move-in-progress-p boss))))
    (end-move boss))
  (unless (dead boss)
    (let ((name (next-power boss)))
      (when (and name (power-ready-p boss name))
        (incf (rotation-wait boss) dt)))))

(defun reset-boss-grammar (boss)
  (drop-mark boss)
  (when (cue boss)
    (setf (cue boss) (cut-sound (cue boss))))
  (setf (rotation-index boss) 0
        (rotation-wait boss) 0.0
        (seen-powers boss) ()
        (move boss) NIL
        (move-released boss) NIL
        (move-first boss) NIL
        (move-window boss) 0.0
        (spent boss) 0.0
        (area-left boss) 0.0))

;;; The window.

(defmethod holds-back-p ((boss boss))
  (or (< 0 (spent boss)) (call-next-method)))

(defmethod turn-speed :around ((boss boss))
  (let ((speed (call-next-method)))
    (if (< 0 (spent boss))
        (if speed (min speed *boss-spent-turn*) *boss-spent-turn*)
        speed)))

;;; The budget and the gate.

(defmethod holds-minions-p ((boss boss)) (winding-p boss))

(defmethod standing-field-p ((boss boss))
  (or (and (own-vortex boss) T) (call-next-method)))

(defmethod budget-allows-p ((boss boss) name)
  (multiple-value-bind (known label omen area field) (move-tell boss name)
    (declare (ignore label omen))
    (or (not known)
        (and (or (null area) (<= (area-left boss) 0))
             (or (not field) (not (standing-field-p boss)))))))

(defmethod special-ready-p ((boss boss) name)
  (and (call-next-method)
       (<= (spent boss) 0)
       (budget-allows-p boss name)))

;;; The rotation: its active powers that are attacks its body can make, in the order they were drawn.

(defun rotation-power-p (boss name)
  (let ((power (find-power name)))
    (and (not (power-passive-p power)) (funcall (power-fits power) boss))))

(defun rotation-count (boss)
  (loop for name in (boss-powers boss)
        repeat (active-power-count boss)
        count (rotation-power-p boss name)))

(defun rotation-nth (boss k)
  "The Kth power of BOSS's rotation, counting round from its first."
  (let ((n (rotation-count boss)))
    (when (< 0 n)
      (let ((k (mod k n)))
        (loop for name in (boss-powers boss)
              repeat (active-power-count boss)
              when (rotation-power-p boss name)
                do (if (= k 0) (return name) (decf k)))))))

(defun next-power (boss)
  "The power BOSS's rotation starts next, or NIL if it has none."
  (rotation-nth boss (rotation-index boss)))

(defun power-cooled-p (boss name)
  (and (<= (getf (power-cooldowns boss) name 0.0) 0)
       ;; The Leap runs on the leaper's own cooldown.
       (or (not (eq name :leap)) (not (typep boss 'leaper)) (<= (leap-cooldown boss) 0))))

(defun power-ready-p (boss name)
  "True if nothing but where the player stands (its band, its other conditions) keeps BOSS from
starting power NAME now."
  (and (null (move boss))
       (not (holds-powers-p boss))
       (<= (power-gap boss) 0)
       (<= (spent boss) 0)
       (power-cooled-p boss name)
       (budget-allows-p boss name)))

(defun power-band-of (boss name)
  "Power NAME's band for BOSS, (WORD LOW HIGH), or NIL."
  (let ((band (power-band (find-power name))))
    (and band (funcall band boss))))

(defun in-band-p (boss name)
  (let ((band (power-band-of boss name)))
    (or (null band)
        (destructuring-bind (word low high) band
          (declare (ignore word))
          (<= low (target-distance boss) high)))))

(defun start-next-power (boss)
  "Start the next power of BOSS's rotation if it is ready, the player is in its band and it may:
true if it did. One that has waited out *BOSS-ROTATION-PATIENCE* is skipped."
  (let ((name (next-power boss)))
    (when (and name (power-ready-p boss name))
      (cond ((and (in-band-p boss name)
                  (funcall (power-usable (find-power name)) boss)
                  (start-power boss name))
             (incf (rotation-index boss))
             (setf (rotation-wait boss) 0.0)
             T)
            ((< *boss-rotation-patience* (rotation-wait boss))
             (incf (rotation-index boss))
             (setf (rotation-wait boss) 0.0)
             NIL)))))

;;; The glow: the omen's colour on the rim and lamp through a wind-up, dim while spent.

(defun light-omen (boss)
  "Light BOSS's rim for its wind-up or its window: true if it did, NIL to leave it to its usual glow."
  (cond ((winding-p boss)
         (let* ((name (move boss))
                (color (getf *omen-colors* (move-omen boss name) *boss-glow-color*))
                (p (move-progress boss name)))
           (destructuring-bind (low high) *omen-rim*
             (light-rim boss color (+ low (* p (- high low))) *boss-light-radius* (+ 1.0 (* *omen-lamp-boost* p))))
           T))
        ((< 0 (spent boss))
         (light-rim boss (boss-glow-color boss) *spent-glow* *boss-light-radius*)
         T)))

(defmethod rim-width ((boss boss))
  (if (winding-p boss) *omen-rim-width* 1))

;;; Marks: where a ground strike will land, made from the boss's state each tick (as the ward's arc
;;; is), so nothing of them is saved.

(define-shader-entity blink-sign (fx-sprite)
  ((caster :initarg :caster :initform NIL :reader caster)
   (centre :initarg :centre :reader centre))
  (:documentation "Where a boss's Blink will bring it: the rift sign (riftwalker.lisp), flat on the
floor, drawn in through the wind-up."))

(defmethod initialize-instance :after ((sign blink-sign) &key)
  (!qfrom-angle (orientation sign) +vx+ #.(float (- (/ pi 2)) 0f0))
  (incf (vy (location sign)) 0.01))

;; Its own tick, not FX-SPRITE's: the frame follows the wind-up.
(define-handler (blink-sign tick) ()
  (let* ((atlas (animation-atlas (sprite-animation blink-sign)))
         (count (getf atlas :frames))
         (boss (caster blink-sign))
         (p (if (and boss (move boss)) (move-progress boss (move boss)) 1.0)))
    (strip-uv (frame-uv blink-sign) atlas (min (1- count) (floor (* p count))) count)))

(defun mark-wanted (boss)
  "What should mark the ground BOSS's move will strike: :SELF (a ring round it), :LANDING (a ring
where its leap comes down), :VOLLEY (an arc over its fan), :BLINK (a sign where it arrives), its own
power's POWER-MARK, or NIL."
  (let ((name (move boss)))
    (case (if (roaring-p boss) :turn name)
      ;; Its turn's curtain (turn.lisp).
      (:turn :turn)
      (:shockwave (and (winding-p boss) :self))
      (:leap (and (typep boss 'leaper) :landing))
      (:fire-volley (and (winding-p boss) :volley))
      (:blink (and (winding-p boss) :blink))
      ((NIL) NIL)
      ;; Its own power's, while it winds up and while what it set off still runs.
      (T (and (or (winding-p boss) (<= 0 (power-run boss))) (first (power-mark boss name)))))))

(defun drop-mark (boss)
  (let ((mark (mark boss)))
    (if (listp mark)
        (mapc #'despawn mark)
        (despawn mark)))
  (setf (mark boss) NIL
        (mark-kind boss) NIL))

(defun floor-height-at (point)
  (float (or (and *nav-grid* (nav-floor-at (vx point) (+ (vy point) 0.3) (vz point))) (vy point)) 0f0))

(defun line-mark-count (boss radius step)
  "How many rings mark BOSS's line, RADIUS each, STEP apart, from its POWER-FROM to its POWER-POINT."
  (declare (ignore radius))
  (let ((from (power-from boss)) (to (power-point boss)))
    (1+ (floor (sqrt (+ (expt (- (vx to) (vx from)) 2) (expt (- (vz to) (vz from)) 2))) step))))

(defun line-mark-point (boss i step)
  "The Ith point, STEP apart, along BOSS's line from its POWER-FROM toward its POWER-POINT."
  (let* ((from (power-from boss)) (to (power-point boss))
         (dx (- (vx to) (vx from))) (dz (- (vz to) (vz from)))
         (d (max 1f-3 (sqrt (+ (* dx dx) (* dz dz)))))
         (k (min 1.0 (/ (* i step) d))))
    (values (+ (vx from) (* k dx)) (+ (vz from) (* k dz)))))

(defun make-mark (boss kind)
  (if (eq kind :turn)
      (make-mark-entity boss kind (make-turn-ring boss))
      (make-power-mark boss kind)))

(defun make-mark-entity (boss kind mark)
  (setf (mark boss) mark
        (mark-kind boss) kind)
  (dolist (m (if (listp mark) mark (list mark)))
    (enter m (container boss))))

(defun make-power-mark (boss kind)
  (let* ((colors (omen-mark-colors (move-omen boss (move boss))))
         (spec (power-mark boss (move boss)))
         (mark (ecase kind
                 (:self (make-instance 'aurora :centre (vcopy (location boss)) :radius *boss-quake-radius*
                                               :colors colors :spin 0.3 :twist 0.1))
                 (:landing (make-instance 'aurora :centre (vcopy (leap-to boss)) :radius (leap-quake-radius boss)
                                                  :colors colors :spin 0.3 :twist 0.1))
                 (:volley (make-instance 'aurora :centre (vcopy (location boss)) :radius *volley-mark-radius*
                                                 :colors colors :spin 0.0 :twist 0.05 :arc *volley-mark-arc*))
                 (:blink (make-instance 'blink-sign :caster boss :centre (vcopy (power-point boss))
                                                    :location (vcopy (power-point boss))
                                                    :animation (find-fx-animation 'rift-sign)))
                 ;; (:POINT RADIUS &KEY HEIGHT BOOST): a power may give its ring a height of its own and
                 ;; make it brighter (the Crone's icicles: taller and brighter, to show over her rime).
                 (:point (make-instance 'aurora :centre (vcopy (power-point boss)) :radius (second spec)
                                                :colors colors :spin 0.3 :twist 0.1))
                 ;; (:POINTS RADIUS &KEY HEIGHT): a ring at each of its MARK-POINTS (the Archnecromancer's graves).
                 (:points (loop for p in (mark-points boss)
                                collect (make-instance 'aurora :centre (vcopy p) :radius (second spec)
                                                               :colors colors :spin 0.3 :twist 0.1)))
                 (:line (destructuring-bind (radius step) (rest spec)
                          (loop repeat (line-mark-count boss radius step)
                                collect (make-instance 'aurora :centre (vcopy (power-point boss)) :radius radius
                                                               :colors colors :spin 0.4 :twist 0.1))))
                 ;; The Rift Lord's: a rift sign at each end of its move (riftwalker.lisp).
                 (:rifts (loop repeat (rift-end-count boss)
                               collect (make-instance 'blink-sign :caster boss :centre (vcopy (location boss))
                                                                  :location (vcopy (location boss))
                                                                  :animation (find-fx-animation 'rift-sign)))))))
    (make-mark-entity boss kind mark)))

(defun mark-strength (boss)
  (let ((p (if (winding-p boss) (move-progress boss (move boss)) 1.0)))
    (destructuring-bind (low high) *mark-strength*
      (float (+ low (* p (- high low))) 0f0))))

(defun place-mark (boss)
  (let ((mark (mark boss))
        (kind (mark-kind boss)))
    (cond ((eq kind :turn)
           (place-turn-ring boss mark))
          ((eq kind :rifts)
           (loop for sign in mark
                 for i from 0
                 do (multiple-value-bind (x y z) (rift-end boss i)
                      (when x
                        (let ((l (location sign)))
                          (setf (vx l) x (vz l) z
                                (vy l) (+ 0.01 (floor-height-at (vec x (+ y 0.1) z)))))))))
          ((eq kind :points)
           (let ((height (getf (cddr (power-mark boss (move boss))) :height *mark-height*))
                 (strength (mark-strength boss)))
             (loop for ring in mark
                   for p in (mark-points boss)
                   do (let ((centre (centre ring)))
                        (setf (vx centre) (vx p) (vz centre) (vz p) (vy centre) (floor-height-at p)
                              (aurora-height ring) height
                              (aurora-strength ring) strength)))))
          ((listp mark)
           ;; A line of rings (:LINE).
           (let ((step (third (power-mark boss (move boss))))
                 (strength (mark-strength boss)))
             (loop for ring in mark
                   for i from 0
                   do (multiple-value-bind (x z) (line-mark-point boss i (or step 1.0))
                        (let ((centre (centre ring)))
                          (setf (vx centre) x (vz centre) z
                                (vy centre) (floor-height-at (vec x (vy (power-point boss)) z))
                                (aurora-height ring) *mark-height*
                                (aurora-strength ring) strength))))))
          ((typep mark 'aurora)
           (let ((centre (centre mark))
                 (at (case kind (:landing (leap-to boss)) (:point (power-point boss)) (T (location boss)))))
             (let ((spec (and (eq kind :point) (cddr (power-mark boss (move boss))))))
               (setf (vx centre) (vx at) (vy centre) (floor-height-at at) (vz centre) (vz at)
                     (aurora-height mark) (or (getf spec :height) *mark-height*)
                     (aurora-strength mark) (* (mark-strength boss) (getf spec :boost 1.0))))
             (when (eq kind :volley)
               (let ((target (hunt-target boss)))
                 (when target
                   (let ((feet (body-feet target)))
                     ;; Round the ring from +X toward +Z, about the aim.
                     (setf (aurora-arc-middle mark)
                           (float (atan (- (vz feet) (vz at)) (- (vx feet) (vx at))) 0f0)))))))))))

(defun update-boss-mark (boss)
  (let ((kind (and (not (dead boss)) (container boss) (mark-wanted boss))))
    (unless (eq kind (mark-kind boss))
      (drop-mark boss)
      (when kind
        (make-mark boss kind)))
    (when (mark boss)
      (place-mark boss))))

(defmethod leave :after ((boss boss) container)
  (declare (ignore container))
  (drop-mark boss))

(defun preload-boss-marks (scene)
  "Stage what a boss's marks draw, since they appear mid-fight."
  (preload (make-instance 'aurora :centre (vec 0 0 0) :radius 1.0) scene)
  (preload (make-instance 'blink-sign :centre (vec 0 0 0) :animation (find-fx-animation 'rift-sign)) scene))
