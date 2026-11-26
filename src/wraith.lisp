(in-package #:hexmaw)

;;; The gale wraith: a hooded figure of rags that floats just off the floor, keeps its
;;; distance and fights with the wind. It has two abilities. The tornado (vortex.lisp) takes
;;; a long cast: a sign (GALE-SIGN) draws itself on the floor under the player as they stood
;;; when it began, and the tornado forms on it at the release, so there is time to leave.
;;; Hurting it into a flinch breaks the cast, and sign and tornado are gone. Between tornadoes
;;; it throws gusts, weak but lifting the player toward its tornado if it has one. It has
;;; no walk: its rags hide its legs, and it glides in the standing pose. Its own tornado
;;; takes it as readily as anything else.

(defparameter *wraith-height* 1.8 "Gale wraith height in metres.")
(defparameter *wraith-hover* 0.6 "Metres over the floor it floats, low enough for the sword.")
(defparameter *tempest-cast-time* 1.5 "Seconds from the start of its tornado's cast to its release.")
(defparameter *tempest-retry* 3.0 "Seconds before it tries again after a broken cast.")
(defparameter *tempest-cooldown* 14.0 "Seconds from one tornado's release to the next cast.")
(defparameter *gust-shove* 7.0 "Speed in m/s a gust throws the player.")
(defparameter *gust-lift* 3.5 "Speed in m/s it throws them up: a shove on the floor dies at once.")
(defparameter *gust-vortex-reach* 12.0 "Metres within which its tornado draws the gust's shove toward it.")

(defparameter *sign-light-color* (vec 1.2 0.8 2.2) "Its lamp's colour just before the tornado forms.")
(defparameter *sign-light-radius* 6.0)
(defparameter *sign-dust* 0.4 "How strongly the column of dust rising from the sign shows.")
(defparameter *sign-dust-height* '(0.5 2.4) "Metres the column rises from and to.")
(defparameter *sign-aurora-colors*
  (list (vec 0.55 0.3 1.0) (vec 0.8 0.55 1.0) (vec 0.35 0.45 1.0) (vec 0.25 0.12 0.6) (vec 0.85 0.75 1.0))
  "The colours of the aurora round its rim, as *GRAVE-AURORA-COLORS*: storm violets.")
(defparameter *sign-aurora-spin* 0.45 "Turns a second its aurora's streaks run round the rim. Read when a sign is lit.")
(defparameter *sign-aurora-twist* 0.2 "Whole turns they lean, foot to top. Read when a sign is lit.")

(define-fx-animation gale-sign "sprites/gale/sign" :loop T :size (/ 264 64.0))
;; Grit on the wind, on the ogre's dust.
(define-fx-animation gust-flight "sprites/ogre/dust" :fps 14 :loop T :size 0.7)

(define-spell gust (:delivery :projectile :projectile-speed 8.0 :lifetime 3.0
                    :projectile-animation 'gust-flight :impact-animation 'ogre-dust
                    :light-color (vec 0.4 0.3 0.7) :light-radius 3.0)
  (:damage :magnitude '(1 3))
  (:gust :magnitude '(7 7)))

;;; The downburst, the Storm Wraith's answer to a player who keeps under it, poking at it: crowded for
;;; *DOWNBURST-CROWD* seconds, it gathers the wind (a Move) and blasts it down and out round itself.
(defparameter *downburst-reach* 3.5 "Metres from its middle to its target's within which the target crowds it.")
(defparameter *downburst-crowd* 1.2
  "Seconds a target must crowd it before it bursts. Out of reach, the count falls as fast.")
(defparameter *downburst-cooldown* 7.0 "Seconds from one downburst to the next.")
(defparameter *downburst-first* 2.0 "Seconds of cooldown it starts with.")

(define-spell downburst (:delivery :nova :nova-radius 4.5 :title "Downburst")
  (:damage :magnitude '(8 12))
  (:gust :magnitude '(12 12)))

(define-shader-entity gale-wraith (ability-user flyer)
  ((tempest-point :initform (vec 0 0 0) :reader tempest-point
                  :documentation "Where on the floor the tornado it is casting will form.")
   (crowded :initform 0.0 :accessor crowded
            :documentation "Seconds its target has crowded it (the Storm Wraith's downburst).")))

(define-monster gale-wraith
  ;; Sliced at 115 px tall, so its art pixels are the imp's size (96 px for 1.5 m).
  :sprites ("wraith" :height *wraith-height* :px 115
            :strips (;; Gather, both arms raised with lightning on the hands (what the tornado's cast
                     ;; holds), release, recover. Its cells are 143 px tall to fit the raised arms,
                     ;; the floating wraith 115.
                     (NIL "cast" :cell 143)
                     ;; The flinch: jolt, then stagger, two frames per view over *STAGGER-TIME*.
                     ;; Its boss's roar as it turns at half health (turn.lisp): front view only.
                     (NIL "roar" :cell 108)
                     (hurt-animation "hurt" :cell 116)
                     ;; The wind dies and the rags settle into an empty heap, the corpse. Front view
                     ;; only; its cells are 114 px tall, the jolted wraith in frame 1 at the
                     ;; turnaround's scale.
                     (death-animation "death" :fps 9 :cell 114)))
  :stats (max-health 40
          pain-chance 30
          hover-height *wraith-hover*
          attack-range 12.0
          keep-away 6.0
          cast-offset 0.25
          walk-speed 1.2
          chase-speed 2.0
          wander-radius 2.5
          gibs '((:flesh 0 1 2 4 5 6 7)))
  :abilities ((:gust :spell 'gust :animation 'wraith-cast
                     :frame-times '(0.25 0.15 0.25 0.3) :hit-frame 2 :pause 1.2)
              (:tempest :spell 'tempest :animation 'wraith-cast
                        :frame-times (list 0.3 (- *tempest-cast-time* 0.3) 0.25 0.35)
                        :hit-frame 2 :pause 1.0 :cooldown *tempest-cooldown* :first 0.0)
              ;; The Storm Wraith's only: the wind gathered in its raised hands, then blasted down.
              (:downburst :spell 'downburst :animation 'wraith-cast :sound :gust-cast
                          :frame-times '(0.3 0.5 0.25 0.35) :hit-frame 2 :pause 0.8
                          :cooldown *downburst-cooldown* :first *downburst-first*))
  ;; Its casts sound from the sign and the gust (spells.lisp's *SPELL-SOUNDS*).
  :sounds (:alert :wraith-alert :pain :wraith-pain :death :wraith-death)
  :resists (:shock 0.5)
  :gold 12
  :elite elite-wraith
  ;; Its announced moves, as a boss (omens.lisp): their labels and omens.
  :tells ((:tempest "Tempest" :move :area 0 :field T) (:downburst "Downburst" :move))
  :boss (wraith-boss :title "Storm Wraith" :scale 1.7 :traits (:flyer :caster) :strip wraith-cast
                     :kit (:roar (wraith-roar :front) :second (:fire-volley :grave-circle) :phase-two :twin-tempest :room :gutter :turn 2.5)
                     :names (("Whis" "Gale" "Sough" "Hol" "Ny" "Zeph") ("per" "wind" "rue" "low" "ra" "ith"))))

;; The Storm Wraith's phase two (boss.lisp): its tempest raises two tornadoes, one under the player and
;; one *TWIN-OFFSET* to their side, two signs marking them through the cast. Its tempest is its only
;; standing field, so the budget counts tornadoes, not fields.
(defparameter *twin-offset* 5.0 "Metres to the player's side the Storm Wraith's second tornado rises.")
(defparameter *twin-near-offset* 3.5 "Metres off it rises where nothing at *TWIN-OFFSET* will do (a corner).")

(define-boss-power :twin-tempest
  :label "Twin tempest" :passive T :deny '(:rooted))

;; The twin: the tempest under another name, which makes its vortex flank the player beside the first
;; instead of running into it (*FLANKING-SPELLS*, FLANK-POINT in vortex.lisp).
(define-spell twin-tempest (:delivery :vortex)
  (:whirl :magnitude '(4 4) :area 1.0 :duration 9))

(defmethod max-tornadoes ((boss wraith-boss))
  (if (has-power-p boss :twin-tempest) 2 1))

(defmethod aim-twin ((boss wraith-boss))
  ;; POWER-FROM holds it (the boss's slot for a power's second point); its Y far down for none.
  (let ((twin (power-from boss)))
    (setf (vy twin) -1f6)
    (when (has-power-p boss :twin-tempest)
      (let* ((at (tempest-point boss))
             (loc (location boss))
             (dx (- (vx at) (vx loc))) (dz (- (vz at) (vz loc)))
             (d (max 1f-3 (sqrt (+ (* dx dx) (* dz dz)))))
             (ux (/ dx d)) (uz (/ dz d))
             (side (if (< (random 1.0) 0.5) 1.0 -1.0)))
        ;; Square to the player's side, a random side first; in a corner or against a wall, aslant
        ;; or behind them, then nearer: only a sealed nook leaves it one tornado.
        (loop named aim
              for reach in (list *twin-offset* *twin-near-offset*)
              do (loop for turn in (list (* side 90) (* side 45) (* side 135) (* side -90) (* side -45)
                                         (* side -135) 180)
                       for a = (* turn (/ pi 180))
                       for x = (+ (vx at) (* reach (- (* ux (cos a)) (* uz (sin a)))))
                       for z = (+ (vz at) (* reach (+ (* ux (sin a)) (* uz (cos a)))))
                       for p = (vec x (vy at) z)
                       for floor = (and *nav-grid* (nav-floor-at x (+ (vy at) 0.5) z))
                       when (and floor (< (abs (- floor (vy at))) 0.6) (same-arena-side-p at p 1.0)
                                 (clear-path-p at (vec x floor z) 1.0))
                         do (setf (vx twin) (float x 0f0) (vy twin) (float floor 0f0) (vz twin) (float z 0f0))
                            (return-from aim)))))))

(defparameter *storm-vortex-speed* 2.6
  "Metres per second the Storm Wraith's tornadoes move: a walk no longer leaves them behind.")
(defparameter *storm-vortex-climb* 2.3
  "Tallest ledge its tornadoes pass over: its lair's 1.8 m gallery is no refuge.")

(defmethod caster-vortex-speed ((boss wraith-boss)) *storm-vortex-speed*)
(defmethod caster-vortex-climb ((boss wraith-boss)) *storm-vortex-climb*)

(defmethod twin-point ((boss wraith-boss))
  (let ((twin (power-from boss)))
    (and (< -1f5 (vy twin)) twin)))

(defmethod standing-field-p ((boss wraith-boss))
  (not (tornado-room-p boss)))

;; A cast, not a flyer's dive; it hangs where it is meanwhile.
(defmethod attack-step ((wraith gale-wraith) dt)
  (attack wraith dt))

(defun own-vortex (wraith)
  (find wraith *vortices* :key #'caster))

(defgeneric max-tornadoes (wraith)
  (:documentation "How many of WRAITH's own tornadoes may be up at once: one, two for a Storm Wraith in its
phase two (below).")
  (:method ((wraith gale-wraith)) 1))

(defun tornado-room-p (wraith)
  "True if WRAITH may raise another tornado of its own."
  (< (count wraith *vortices* :key #'caster) (max-tornadoes wraith)))

;; Its tornado up is a standing field (omens.lisp).
(defmethod standing-field-p ((wraith gale-wraith))
  (or (and (own-vortex wraith) T) (call-next-method)))

(defgeneric twin-point (wraith)
  (:documentation "Where WRAITH's cast raises a second tornado beside the first, or NIL: a Storm Wraith's
in its phase two (below), chosen as the cast begins (AIM-TWIN).")
  (:method ((wraith gale-wraith)) NIL))

(defgeneric aim-twin (wraith)
  (:documentation "Choose where WRAITH's cast will raise its second tornado, if it raises one.")
  (:method ((wraith gale-wraith)) NIL))

(defun begin-tempest (wraith)
  "Start casting the tornado at the floor under what WRAITH hunts, marked there by a sign (and a
second sign where a second will rise, TWIN-POINT)."
  (v<- (tempest-point wraith) (floor-under (body-feet (hunt-target wraith))))
  (setf (getf (cooldowns wraith) :tempest) *tempest-retry*)
  (aim-twin wraith)
  (start-ability wraith :tempest)
  (dolist (at (list (tempest-point wraith) (twin-point wraith)))
    (when at
      (enter (make-instance 'gale-sign :caster wraith :centre (vcopy at) :location (vcopy at)
                                       :animation (find-fx-animation 'gale-sign))
             (container wraith)))))

(defmethod hunt-from-range ((wraith gale-wraith))
  "Back off from a target too close; with one in range and sight, cast a tornado at it if
none is up and it is on a floor to lay the sign on, else throw a gust; or close in."
  (let* ((distance (target-distance wraith))
         (target (hunt-target wraith))
         (seen (and (< distance (attack-range wraith))
                    (clear-path-p (location wraith) (body-feet target) (cast-height wraith)))))
    (cond ((downburst-ready-p wraith)
           (setf (crowded wraith) 0.0)
           (start-ability wraith :downburst))
          ((and (backs-off-p wraith distance) (retreat wraith)))
          ;; Not while one of its own is up, so a Storm Wraith's pairs never come three at a time.
          ((and seen (ready-p wraith :tempest) (not (own-vortex wraith))
                (not (target-swimming-p target)) (not (whirl target)))
           (begin-tempest wraith))
          (seen (start-ability wraith :gust))
          (T (chase wraith)))))

(defmethod release-attack ((wraith gale-wraith))
  (let ((ability (current-ability wraith)))
    (ecase (ability-name ability)
      (:gust (release-attack-spell wraith))
      (:downburst
       (burst-downburst wraith)
       (setf (getf (cooldowns wraith) :downburst) (* (ability-cooldown ability) (depth-scale :cooldown))))
      (:tempest
       (cast-spell (find-spell 'tempest) (tempest-point wraith) (vec 0 0 -1) (container wraith) :caster wraith)
       (let ((twin (twin-point wraith)))
         (when (and twin (tornado-room-p wraith))
           (cast-spell (find-spell 'twin-tempest) twin (vec 0 0 -1) (container wraith) :caster wraith)))
       (setf (getf (cooldowns wraith) :tempest) (* (ability-cooldown ability) (depth-scale :cooldown)))))))

(define-handler (gale-wraith tick :after) (dt)
  (unless (frozen-p)
    (run-cooldowns gale-wraith dt)
    (when (typep gale-wraith 'boss)
      (count-wraith-crowding gale-wraith dt))))

(defun count-wraith-crowding (wraith dt)
  "Count the seconds the Storm Wraith's target stands within *DOWNBURST-REACH* of it, falling as
fast while it doesn't."
  (let ((target (and (not (dead wraith)) (hunting-p wraith) (hunt-target wraith))))
    (setf (crowded wraith)
          ;; Not while its tornado holds them: that is the tornado's doing, not theirs.
          (if (and target (target-live-p target) (not (whirl target))
                   (< (target-distance wraith target) *downburst-reach*))
              (min (+ (crowded wraith) dt) (* 2 *downburst-crowd*))
              (max 0.0 (- (crowded wraith) dt))))))

(defun downburst-ready-p (wraith)
  "True if WRAITH, the Storm Wraith, bursts its downburst now: crowded long enough."
  (and (typep wraith 'boss)
       (<= *downburst-crowd* (crowded wraith))
       (ready-p wraith :downburst)))

(defun burst-downburst (wraith)
  (let* ((loc (location wraith))
         (chest (vec (vx loc) (+ (vy loc) (* 0.5 (sprite-height wraith))) (vz loc))))
    (play-sound :gust-hit chest)
    (kick-dust (floor-under loc) 2.5 10 (container wraith))
    (cast-spell (find-spell 'downburst) chest (vec 0 0 -1) (container wraith) :caster wraith)))

(defgeneric casting-tempest-p (caster)
  (:documentation "True while CASTER's tornado has yet to be released, which is how long its
sign stays (a boss casts one too, boss.lisp). A flinch, its death or a vortex catching it all
end that by stopping the attack.")
  (:method ((caster T)) NIL))

(defmethod casting-tempest-p ((wraith gale-wraith))
  (and (not (dead wraith))
       (eq :tempest (ability-name (current-ability wraith)))
       (winding-up-p wraith)))

;;; The sign.

(define-shader-entity gale-sign (fx-sprite)
  ((caster :initarg :caster :initform NIL :reader caster)
   (centre :initarg :centre :reader centre)
   (lamp :initform NIL :accessor sign-lamp)
   (funnel :initform NIL :accessor sign-funnel)
   (aurora :initform NIL :accessor sign-aurora)
   (sound :initform NIL :accessor sign-sound :documentation "Its loop, from the first tick.")))

(defmethod initialize-instance :after ((sign gale-sign) &key)
  ;; Flat on the floor, facing up, just off it.
  (!qfrom-angle (orientation sign) +vx+ #.(float (- (/ pi 2)) 0f0))
  (incf (vy (location sign)) 0.01))

(defun light-sign (sign)
  (let ((c (centre sign)))
    (setf (sign-funnel sign) (make-instance 'funnel :centre c)
          (sign-aurora sign) (make-instance 'aurora :centre c
                                                    :radius (getf (animation-atlas (sprite-animation sign)) :radius)
                                                    :colors *sign-aurora-colors*
                                                    :spin *sign-aurora-spin* :twist *sign-aurora-twist*)
          (sign-lamp sign) (add-lamp (vec (vx c) (+ (vy c) 0.8) (vz c)) *sign-light-color* *sign-light-radius*
                                     :flicker 0.15))
    (enter (sign-funnel sign) (container sign))
    (enter (sign-aurora sign) (container sign))
    (setf (sign-sound sign) (start-loop :tempest-sign c))))

(defmethod leave :after ((sign gale-sign) container)
  (setf (sign-sound sign) (stop-loop (sign-sound sign)))
  (when (sign-funnel sign)
    (despawn (sign-funnel sign))
    (setf (sign-funnel sign) NIL))
  (when (sign-aurora sign)
    (despawn (sign-aurora sign))
    (setf (sign-aurora sign) NIL))
  (when (sign-lamp sign)
    (remove-lamp (sign-lamp sign))
    (setf (sign-lamp sign) NIL)))

;; Its own tick, not FX-SPRITE's: the frame follows the cast, and it lies flat.
(define-handler (gale-sign tick) (dt)
  (when (and (null (sign-lamp gale-sign)) (container gale-sign))
    (light-sign gale-sign))
  (unless (frozen-p)
    ;; At its caster's pace, so it is drawn in as the cast's release comes (omens.lisp).
    (incf (age gale-sign) (* dt (cast-pace (caster gale-sign))))
    (unless (casting-tempest-p (caster gale-sign))
      (despawn gale-sign)))
  (let* ((atlas (animation-atlas (sprite-animation gale-sign)))
         (count (getf atlas :frames))
         (k (min 1.0 (/ (age gale-sign) *tempest-cast-time*)))
         (lamp (sign-lamp gale-sign))
         (funnel (sign-funnel gale-sign))
         (aurora (sign-aurora gale-sign)))
    (strip-uv (frame-uv gale-sign) atlas (sign-frame (age gale-sign) *tempest-cast-time* count) count)
    (when aurora
      (raise-aurora aurora (age gale-sign) *tempest-cast-time* k))
    (when lamp
      (let ((color (color lamp)))
        (setf (vx color) (* k (vx *sign-light-color*))
              (vy color) (* k (vy *sign-light-color*))
              (vz color) (* k (vz *sign-light-color*)))))
    (when funnel
      (setf (funnel-strength funnel) (* k *sign-dust*)
            (funnel-height funnel) (ramp *sign-dust-height* k)))))

;;; The gust.

(defmethod apply-effect ((kind (eql :gust)) effect (target creature) source)
  (play-sound :gust-hit (location target))
  (push-creature target (effect-direction source target) (float (roll (effect-magnitude effect)) 0f0)))

(defmethod apply-effect ((kind (eql :gust)) effect (target player) (source strike))
  ;; A burst's gust (the Storm Wraith's downburst): out from where it burst, and up.
  (play-sound :gust-hit (feet target))
  (let* ((feet (feet target))
         (from (strike-origin source))
         (dx (- (vx feet) (vx from))) (dz (- (vz feet) (vz from)))
         (len (sqrt (+ (* dx dx) (* dz dz))))
         (k (if (shield-blocks-p target from) *block-shove-scale* 1.0))
         (speed (* k (float (roll (effect-magnitude effect)) 0f0)))
         (vel (velocity target)))
    (if (< 1f-4 len)
        (setf (vx vel) (float (* speed (/ dx len)) 0f0)
              (vz vel) (float (* speed (/ dz len)) 0f0))
        (setf (vx vel) speed))
    (setf (vy vel) (max (vy vel) (float (* k *gust-lift*) 0f0)))))

(defmethod apply-effect ((kind (eql :gust)) effect (target player) (source spell-projectile))
  (play-sound :gust-hit (feet target))
  (let* ((feet (feet target))
         (flight (projectile-velocity source))
         (vortex (and (caster source) (not (eq (caster source) target)) (own-vortex (caster source))))
         (c (and vortex (centre vortex)))
         (toward (and c (< (+ (expt (- (vx c) (vx feet)) 2) (expt (- (vz c) (vz feet)) 2))
                           (expt *gust-vortex-reach* 2))))
         (dx (if toward (- (vx c) (vx feet)) (vx flight)))
         (dz (if toward (- (vz c) (vz feet)) (vz flight)))
         (len (sqrt (+ (* dx dx) (* dz dz))))
         (k (if (shield-blocks-p target (v- (location source) flight)) *block-shove-scale* 1.0))
         (speed (* k (float (roll (effect-magnitude effect)) 0f0)))
         (vel (velocity target)))
    (when (< 1f-4 len)
      (incf (vx vel) (float (* speed (/ dx len)) 0f0))
      (incf (vz vel) (float (* speed (/ dz len)) 0f0)))
    (setf (vy vel) (max (vy vel) (float (* k *gust-lift*) 0f0)))))
