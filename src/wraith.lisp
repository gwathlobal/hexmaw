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

;;; The Storm Wraith's defences against a player who keeps off (below): its slip aside from a long shot
;;; and, in its phase two, its shell that catches and returns. (Its tornadoes' wide field is every
;;; tornado's, vortex.lisp.)
(defparameter *slip-range* 7.0 "Metres off the player must be for it to slip aside from their projectile.")
(defparameter *slip-chance* 33 "Percent chance it slips aside from one.")
(defparameter *slip-distance* 2.5 "Metres it slips aside.")
(defparameter *slip-time* 0.15 "Seconds the slip takes.")
(defparameter *slip-cooldown* 1.2 "Seconds after a slip before the next.")
(defparameter *catch-cooldown* 18.0 "Seconds from its shell's release to the next.")
(defparameter *catch-min-range* 5.0 "Metres off the player must be for it to raise its shell.")
(defparameter *catch-orbit* 1.2 "Metres out past its body that what its shell catches circles.")
(defparameter *catch-spin* 4.0 "Radians a second they circle.")
(defparameter *catch-release-gap* 0.07 "Seconds between one thrown back and the next.")
(defparameter *catch-return-speed* 1.15 "How much faster than they came they are thrown back.")
(defparameter *shell-dust* 220.0 "Dust a second circling in its shell.")
(defparameter *catch-room* 0.4 "Metres of room past the orbit its shell wants clear of rock.")
(defparameter *catch-search* 6.0 "Metres round it it looks for room for its shell where it has none.")
(defparameter *catch-glide-speed* 5.0 "M/s it glides there at.")
(defparameter *catch-retry* 3.0 "Seconds before it tries again when it finds no room.")
(defparameter *shell-volume* 0.6 "How loud its shell's roar (the tornado's loop) is.")

;;; The Storm Wraith's gale front (below): its numbers, and the state it keeps for it.
(defparameter *gale-cooldown* 16.0 "Seconds from one gale's release to the next cast.")
(defparameter *gale-first* 6.0 "Seconds of cooldown it starts with.")
(defparameter *gale-time* 1.4 "Seconds the gust blows after the cast.")
(defparameter *gale-speed* 13.0 "M/s the gust carries an exposed player at, along the wind: a wall hurts.")
(defparameter *gale-accel* 45.0 "M/s² it gets them there at.")
(defparameter *gale-lift* 4.0 "M/s it throws them up off their feet as it catches them.")
(defparameter *gale-skim* 1.5 "M/s it lifts them off the floor again while it carries them.")
(defparameter *gale-hold* 12.0 "M/s² it holds them up against gravity while it carries them.")
(defparameter *gale-damage* 5 "What being caught by it costs, before what they are thrown into.")
(defparameter *gale-lee* 3.5 "Metres downwind of a block its shelter reaches.")
(defparameter *gale-approach* 1.6 "Metres upwind of a block the dust starts to turn round and over it.")
(defparameter *gale-converge* 1.5 "Metres past the shelter's end over which the dust closes in again.")
(defparameter *gale-arc* '(2.2 3.0)
  "Least and most metres over a block's floor the dust going over it arcs up to, well over a head in its lee.")
(defparameter *gale-arc-reach* 1.2 "Metres past a block's downwind face the arc tops out.")
(defparameter *gale-arc-boost* 1.5 "How much faster the dust flies over a block than round it, easing back over the lee.")
(defparameter *gale-edge-spray* 45.0 "Dust a second, at full strength, curling up off each block's upwind top edge.")
(defparameter *gale-cover-height* '(1.0 1.7) "Least and most height of a block that gives shelter.")
(defparameter *gale-cover-size* '(0.8 2.6) "Least and most width and depth of one: free-standing, not a ledge or a stair.")
(defparameter *gale-shelter-rise* 0.6 "Metres over its floor a sheltered player's feet may be: a jump leaves the lee.")
(defparameter *gale-dust-rate* '(300.0 1300.0) "Dust a second on its wind, at the cast's start and at its end.")
(defparameter *gale-gust-rate* 2000.0 "Dust a second while the gust blows.")
(defparameter *gale-dust-speed* '(2.5 6.0) "M/s the dust flows at through the cast, at its start and its end.")
(defparameter *gale-gust-speed* 16.0 "M/s it flows at in the gust.")
(defparameter *gale-dust-life* '(1.6 2.6) "Least and most seconds a mote of dust lasts through the cast.")
(defparameter *gale-gust-life* '(0.6 1.1) "And in the gust.")
(defparameter *gale-dust-speeds* '(0.75 1.25) "Least and most of the wind's speed each mote has.")
(defparameter *gale-dust-height* 3.2
  "Metres over the arena's floor the dust flows up to, thicker toward the floor, where the lees show.")
(defparameter *gale-chips* 24.0 "Grit a second the gust strikes off each block's upwind face.")
(defparameter *gale-rise* 2.5 "Metres higher the wraith hovers as the gust comes, out of its way.")
(defparameter *gale-rise-from* 0.6 "Share of the cast after which it starts to rise.")
(defparameter *gale-rise-speed* 4.0 "M/s it rises at.")
(defparameter *gale-volume* '(0.12 1.0) "The rising wind's volume, at the cast's start and its end.")
(defparameter *gale-shelter-volume* 0.4 "How loud the gust is to a player in shelter.")
(defparameter *gale-drift* 28.0
  "M/s² its wind pushes projectiles along its way at the end of the cast, from nothing at its start (in
proportion to how far it has come: half of it halfway, so a shot across it bends there already).")
(defparameter *gale-gust-drift* 45.0 "M/s² the gust pushes them at.")
(defparameter *gale-roar-fade* 0.9 "Seconds the gust's roar takes to die away after it.")

(define-shader-entity gale-mixin ()
  ((gale-axis :initform 1 :accessor gale-axis :documentation "The axis the gale blows along: 0 X, 1 Z.")
   (gale-sense :initform 1 :accessor gale-sense :documentation "Its way along it, 1 or -1.")
   (gale-left :initform 0.0 :accessor gale-left :documentation "Seconds left of its gust, 0 with none.")
   (gale-caught :initform NIL :accessor gale-caught :documentation "True once this gust has caught the player.")
   (gale-wind :initform NIL :accessor gale-wind :documentation "Its GALE-WIND, made again after a load.")
   (gale-sound :initform NIL :accessor gale-sound :documentation "The rising wind's loop, through the cast.")
   (gale-roar :initform NIL :accessor gale-roar :documentation "The gust's roar, a loop held while it blows.")
   (gale-roar-fade :initform 0.0 :accessor gale-roar-fade :documentation "Seconds left of the roar dying away.")
   (gale-debt :initform 0.0 :accessor gale-debt :documentation "Dust owed to the spark pool.")
   (gale-hover :initform NIL :accessor gale-hover :documentation "Its hover with no gale, taken on its first tick.")
   (slip-left :initform 0.0 :accessor slip-left :documentation "Seconds left of its slip aside.")
   (slip-velocity :initform (vec 0 0 0) :reader slip-velocity)
   (slip-cooldown :initform 0.0 :accessor slip-cooldown)
   (caught :initform () :accessor caught-projectiles
           :documentation "What its shell holds: (PROJECTILE SPEED ANGLE DELAY) each, DELAY NIL until it lets them go.")
   (shell-wind :initform NIL :accessor shell-wind)
   (shell-sound :initform NIL :accessor shell-sound)
   (shell-debt :initform 0.0 :accessor shell-debt :documentation "Dust owed to its shell.")
   (catch-pending :initform NIL :accessor catch-pending
                  :documentation "True while it glides to room for its shell, which it raises on arriving."))
  (:documentation "The Storm Wraith's state for its gale front."))

(define-shader-entity gale-wraith (ability-user flyer)
  ((tempest-point :initform (vec 0 0 0) :reader tempest-point
                  :documentation "Where on the floor the tornado it is casting will form.")))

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
              ;; The Storm Wraith's only, in its phase two: arms raised while its shell of wind catches
              ;; the player's projectiles, then they are thrown back (CATCH-READY-P).
              (:catch :animation 'wraith-cast
                      :frame-times '(0.3 2.7 0.25 0.35) :hit-frame 2 :pause 0.6
                      :cooldown *catch-cooldown* :first 0.0)
              ;; The Storm Wraith's only: arms raised while its gale rises, then the gust.
              (:gale :animation 'wraith-cast
                     :frame-times '(0.3 2.2 0.25 0.35) :hit-frame 2 :pause 0.6
                     :cooldown *gale-cooldown* :first *gale-first*))
  ;; Its casts sound from the sign and the gust (spells.lisp's *SPELL-SOUNDS*).
  :sounds (:alert :wraith-alert :pain :wraith-pain :death :wraith-death)
  :resists (:shock 0.5)
  :gold 12
  :elite elite-wraith
  ;; Its announced moves, as a boss (omens.lisp): their labels and omens.
  :tells ((:tempest "Tempest" :move :area 0 :field T) (:gale "Gale front" :move :area 2.0)
          (:catch "Catch and return" :guard))
  :boss (wraith-boss :title "Storm Wraith" :scale 1.7 :traits (:flyer :caster) :strip wraith-cast :supers (gale-mixin)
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

;;; Its ground circle, the Thunder Ring (BOSS-CIRCLE): no sign on the floor, only lightning crawling
;;; round the rim and over the floor under a yellow curtain, thicker as it winds up; then one bolt
;;; down onto the middle, bolts racing out to the rim, and a thunderclap throwing up and out.

(defparameter *thunder-aurora-colors*
  (list (vec 1.0 0.85 0.2) (vec 0.95 1.0 0.4) (vec 1.0 0.7 0.15) (vec 0.45 0.35 0.06) (vec 1.0 1.0 0.7))
  "The Thunder Ring's curtain, as *GRAVE-AURORA-COLORS*: the lightning's yellows.")
(defparameter *thunder-light-color* (vec 2.0 1.8 0.6) "Its lamp's colour just before it strikes.")
(defparameter *thunder-crawl-time* 0.07 "Seconds between redrawings of the lightning crawling over it.")
(defparameter *thunder-crawl-bolts* '(3 10) "Bolts a redrawing, from the start of its wind-up to the end.")
(defparameter *thunder-bolt-height* 7.0 "Metres above it the strike's bolt comes down from, or the ceiling.")
(defparameter *thunder-spokes* 9 "Bolts racing out from the middle to the rim as it strikes.")
(defparameter *thunder-shove* 4.0 "m/s the thunderclap throws the player out from the middle.")
(defparameter *thunder-lift* 6.5 "m/s it throws them up.")

(define-spell thunder-ring (:delivery :circle :windup 2.5 :title "Thunder Ring"
                            :aurora-colors *thunder-aurora-colors* :circle-light *thunder-light-color*)
  (:damage :magnitude '(14 22) :area 2.5 :element :shock)
  (:knockback :magnitude '(3 3) :area 2.5))

(defmethod boss-circle ((boss wraith-boss)) (values 'thunder-ring "Thunder ring"))

(defmethod circle-charge ((name (eql 'thunder-ring)) circle dt)
  (when (< (random 1.0) (/ dt *thunder-crawl-time*))
    (let* ((c (centre circle))
           (cx (vx c)) (cy (+ (vy c) 0.03)) (cz (vz c))
           (r (circle-radius (spell circle)))
           (k (min 1.0 (/ (age circle) (spell-windup (spell circle)))))
           (life (* 1.3 *thunder-crawl-time*)))
      (destructuring-bind (least most) *thunder-crawl-bolts*
        (dotimes (i (round (+ least (* k (- most least)))))
          (let ((a (random #.(float (* 2 pi) 0f0))))
            (if (< (random 1.0) 0.6)
                ;; Round the rim, a stretch of it.
                (let ((b (+ a 0.25 (random 0.5))))
                  (bolt-line (+ cx (* r (cos a))) cy (+ cz (* r (sin a))) (+ cx (* r (cos b))) cy (+ cz (* r (sin b)))
                             3 :roughness 0.25 :width 1.5 :white 0.3 :branch 0.2 :life life))
                ;; Over the floor inside it, now and then rising off it.
                (let* ((d (* r (sqrt (random 1.0))))
                       (x (+ cx (* d (cos a)))) (z (+ cz (* d (sin a))))
                       (b (random #.(float (* 2 pi) 0f0)))
                       (len (+ 0.4 (random 0.7))))
                  (unless (solid-at x (+ cy 0.2) z)
                    (bolt-line x cy z (+ x (* len (cos b))) (+ cy (if (< (random 1.0) 0.3) (random 0.6) 0.0))
                               (+ z (* len (sin b))) 3 :roughness 0.3 :width 1.2 :white 0.2 :branch 0.2
                               :life life)))))))
      (when (< (random 1.0) (* 0.5 k))
        (let ((a (random #.(float (* 2 pi) 0f0))))
          (spray-sparks (vec (+ cx (* r (cos a))) (+ cy 0.05) (+ cz (* r (sin a)))) NIL 2
                        :ramp :shock :speed '(0.6 1.8)))))))

(defmethod circle-struck ((name (eql 'thunder-ring)) circle)
  (let* ((c (centre circle))
         (cx (vx c)) (cy (vy c)) (cz (vz c))
         (r (circle-radius (spell circle)))
         (top (min (+ cy *thunder-bolt-height*) (or (ceiling-above cx (+ cy 0.5) cz) most-positive-single-float))))
    ;; The bolt down, broad, with forks, drawn a few times so it holds a moment.
    (dotimes (i 3)
      (bolt-line cx top cz cx (+ cy 0.05) cz 5 :roughness 0.12 :width 4.0 :white 0.6 :branch 0.35 :life 0.25))
    (dotimes (i *thunder-spokes*)
      (let ((a (+ (* i (/ (* 2 pi) *thunder-spokes*)) (random 0.4))))
        (bolt-line cx (+ cy 0.04) cz (+ cx (* r (cos a))) (+ cy 0.04) (+ cz (* r (sin a))) 4
                   :roughness 0.22 :width 2.0 :white 0.4 :branch 0.3 :life 0.3)))
    (spray-sparks (vec cx (+ cy 0.1) cz) NIL 30 :ramp :shock :speed '(2.0 6.0))
    (kick-camera-from c 0.7 12.0)))

;; Lightning wrenches no blood out; it throws the player up as well as out.
(defmethod circle-victim ((name (eql 'thunder-ring)) circle target)
  (if (typep target 'creature)
      (spray-sparks (vec (vx (location target)) (+ (vy (location target)) 0.5) (vz (location target))) NIL 8
                    :ramp :shock :speed '(1.0 3.0))
      (shove-player target (centre circle) *thunder-shove* *thunder-lift*)))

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
    (cond ((and (backs-off-p wraith distance) (retreat wraith)))
          ((gale-ready-p wraith target)
           (begin-gale wraith))
          ((and seen (catch-ready-p wraith distance) (begin-catch wraith)))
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
      (:catch
       (release-catch wraith)
       (setf (getf (cooldowns wraith) :catch) (* (ability-cooldown ability) (depth-scale :cooldown))))
      (:gale
       (release-gale wraith)
       (setf (getf (cooldowns wraith) :gale) (* (ability-cooldown ability) (depth-scale :cooldown))))
      (:tempest
       (cast-spell (find-spell 'tempest) (tempest-point wraith) (vec 0 0 -1) (container wraith) :caster wraith)
       (let ((twin (twin-point wraith)))
         (when (and twin (tornado-room-p wraith))
           (cast-spell (find-spell 'twin-tempest) twin (vec 0 0 -1) (container wraith) :caster wraith)))
       (setf (getf (cooldowns wraith) :tempest) (* (ability-cooldown ability) (depth-scale :cooldown)))))))

(define-handler (gale-wraith tick :after) (dt)
  (unless (frozen-p)
    (run-cooldowns gale-wraith dt)))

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

;;; The gale front, the Storm Wraith's (and in its phase two, from any side): through a long cast a
;;; wind rises across its arena, dust flowing on it faster and thicker as the cast goes on, round the
;;; arena's blocks and over them, so the lee behind each block shows empty. Then the gust: the player
;;; anywhere but in a lee, the galleries included, is caught, lifted and carried downwind at
;;; *GALE-SPEED* until they hit something (the Impacts of creature.lisp: a wall, a block, the far
;;; gallery's face). It blows from the wraith's end toward the doorway; enraged, along either axis,
;;; either way. The wraith rises out of the gust's way. No gale while one of its tornadoes is up.
;;;
;;; The wind blows along an axis, so everything is worked out across (S, along the wind; T, across
;;; it): a block's shelter is the rectangle of its width and *GALE-LEE* long behind it, which the dust
;;; keeps out of and the player is safe in, up to *GALE-SHELTER-RISE* over its floor.

(defclass gale-wind ()
  ((boss :initarg :boss :reader gale-boss)
   (axis :initarg :axis :reader wind-axis)
   (sense :initarg :sense :reader wind-sense)
   (speed :initform 0.0 :accessor wind-speed :documentation "M/s the dust flows at now.")
   (drift :initform 0.0 :accessor wind-drift-strength :documentation "M/s² it pushes projectiles along its way now.")
   (covers :initarg :covers :reader wind-covers
           :documentation "Six floats a block: S0 S1 (upwind and downwind faces), T0 T1, its floor, its top.")
   (bounds :initarg :bounds :reader wind-bounds :documentation "The arena inside its walls: S0 S1 T0 T1, floor.")))

(defun gale-st (wind x z)
  "X Z as (values S T) for WIND."
  (if (= 0 (wind-axis wind))
      (values (* (wind-sense wind) x) z)
      (values (* (wind-sense wind) z) x)))

(defun gale-xz (wind s tl)
  "S T for WIND as (values X Z)."
  (if (= 0 (wind-axis wind))
      (values (* (wind-sense wind) s) tl)
      (values tl (* (wind-sense wind) s))))

(defun gale-covers (axis sense floor low high)
  "The blocks standing free on FLOOR inside LOW .. HIGH, as GALE-WIND's covers for that wind."
  (let ((covers ()))
    (loop for solid across *solids*
          for (x0 y0 z0 x1 y1 z1) = (coerce (subseq solid 0 6) 'list)
          do (when (and (= 0 (solid-cut solid))
                        (< (vx low) x0) (< x1 (vx high)) (< (vz low) z0) (< z1 (vz high))
                        (< (abs (- y0 floor)) 0.15)
                        (<= (first *gale-cover-height*) (- y1 y0) (second *gale-cover-height*))
                        (<= (first *gale-cover-size*) (- x1 x0) (second *gale-cover-size*))
                        (<= (first *gale-cover-size*) (- z1 z0) (second *gale-cover-size*))
                        ;; Free-standing: open floor round every face, not a ledge's end or a stair.
                        (let ((y (+ y0 0.5)) (mx (* 0.5 (+ x0 x1))) (mz (* 0.5 (+ z0 z1))))
                          (notany (lambda (p) (solid-at (float (first p) 0f0) y (float (second p) 0f0)))
                                  (list (list (- x0 0.3) mz) (list (+ x1 0.3) mz)
                                        (list mx (- z0 0.3)) (list mx (+ z1 0.3))))))
               (multiple-value-bind (a b) (if (= 0 axis) (values x0 x1) (values z0 z1))
                 (multiple-value-bind (c d) (if (= 0 axis) (values z0 z1) (values x0 x1))
                   (push (list (min (* sense a) (* sense b)) (max (* sense a) (* sense b)) c d y0 y1) covers)))))
    (coerce (loop for c in covers append c) '(simple-array single-float (*)))))

(defun make-gale-wind (boss)
  "BOSS's wind for its gale's axis and way, over its arena."
  (let* ((axis (gale-axis boss))
         (sense (gale-sense boss))
         (block (arena-block *arena*))
         (low (map-block-low block))
         (high (map-block-high block))
         (floor (vy (connector-location (arena-door *arena*)))))
    (multiple-value-bind (a b) (if (= 0 axis) (values (vx low) (vx high)) (values (vz low) (vz high)))
      (multiple-value-bind (c d) (if (= 0 axis) (values (vz low) (vz high)) (values (vx low) (vx high)))
        (make-instance 'gale-wind
                       :boss boss :axis axis :sense sense
                       :covers (gale-covers axis sense floor low high)
                       :bounds (coerce (list (+ 0.5 (min (* sense a) (* sense b))) (- (max (* sense a) (* sense b)) 0.5)
                                             (+ c 0.5) (- d 0.5) floor)
                                       '(simple-array single-float (*))))))))

(defun gale-sheltered-p (wind point)
  "True if POINT (a body's feet) is in the lee of one of WIND's blocks."
  (when wind
    (multiple-value-bind (s tl) (gale-st wind (vx point) (vz point))
      (let ((covers (wind-covers wind)) (y (vy point)))
        (loop for o from 0 below (length covers) by 6
              thereis (and (< (aref covers (+ o 1)) s (+ (aref covers (+ o 1)) *gale-lee* 0.2))
                           (< (- (aref covers (+ o 2)) 0.1) tl (+ (aref covers (+ o 3)) 0.1))
                           (< (- (aref covers (+ o 4)) 0.3) y (+ (aref covers (+ o 4)) *gale-shelter-rise*))))))))

(defun in-lee-p (wind s tl y)
  "True if S T, Y high, is where WIND's dust keeps out of: behind a block, under its top."
  (let ((covers (wind-covers wind)))
    (loop for o from 0 below (length covers) by 6
          thereis (and (< (aref covers (+ o 1)) s (+ (aref covers (+ o 1)) *gale-lee*))
                       (< (- (aref covers (+ o 2)) 0.1) tl (+ (aref covers (+ o 3)) 0.1))
                       (< y (+ (aref covers (+ o 5)) 0.2))))))

;; The dust's flow: along the wind, turned round a block's sides or up over it as it comes to one (by
;; where across it is, and how high), level past it the length of its shelter, then closing in again.
(defun gale-flow (covers bounds axis sense v x y z speed dt approach lee converge top
                  arc-low arc-spread arc-top arc-reach arc-boost)
  (declare (type (simple-array single-float (*)) covers bounds)
           (type fixnum axis sense)
           (type single-float v x y z speed dt approach lee converge top arc-low arc-spread arc-top arc-reach arc-boost)
           (optimize speed (safety 0)))
  (let ((s (if (= 0 axis) (* sense x) (* sense z)))
        (tl (if (= 0 axis) z x)))
    (declare (type single-float s tl))
    (when (and (< (aref bounds 0) s (aref bounds 1)) (< (aref bounds 2) tl (aref bounds 3))
               (< (- (aref bounds 4) 0.3) y (+ (aref bounds 4) top)))
      (let ((ds (* v speed dt))
            (dl 0f0)
            (dy 0f0)
            (boost 1f0)
            (lifted NIL))
        (declare (type single-float ds dl dy boost))
        (loop for o of-type fixnum from 0 below (length covers) by 6
              for s0 = (aref covers o) for s1 = (aref covers (+ o 1))
              for t0 = (aref covers (+ o 2)) for t1 = (aref covers (+ o 3))
              for yb = (aref covers (+ o 4)) for yt = (aref covers (+ o 5))
              do (when (and (< (- t0 0.6) tl (+ t1 0.6)) (< (- yb 0.3) y (+ yb arc-top 0.4)))
                   (cond ((< (- s0 approach) s s0)
                          (let ((f (min 1f0 (/ ds (max 0.05 (- s0 s)))))
                                (over (+ yt 0.25)))
                            (cond ((< t0 tl t1)
                                   (if (or (< 0.5 (/ (- y yb) (- yt yb))) (< 0.6 (min (- tl t0) (- t1 tl))))
                                       (when (< y over) (setf dy (* f (- over y)) lifted T))
                                       (setf dl (* f (- (if (< (- tl t0) (- t1 tl)) (- t0 0.3) (+ t1 0.3)) tl)))))
                                  ;; Beside it: squeezed out past its edge.
                                  ((< (- t0 0.3) tl t0) (setf dl (* f (- (- t0 0.3) tl))))
                                  ((< t1 tl (+ t1 0.3)) (setf dl (* f (- (+ t1 0.3) tl))))))
                          (return))
                         ;; Over it, and on over its lee: up in an arc to a height of its own, well over
                         ;; a head in the lee, faster than the wind round it.
                         ((and (<= s0 s (+ s1 lee)) (< (- t0 0.1) tl (+ t1 0.1)))
                          (let ((peak (+ yb arc-low (* arc-spread (max 0f0 (min 1f0 (* 2f0 (- speed 0.75))))))))
                            (cond ((< yt y)
                                   (setf boost (if (<= s s1) arc-boost (+ 1f0 (* (- arc-boost 1f0) (- 1f0 (/ (- s s1) lee)))))
                                         dy (* (min 1f0 (/ (* ds boost) (max 0.05 (- (+ s1 arc-reach) s)))) (- peak y))
                                         lifted T))
                                  ((<= s s1) (setf dy (max 0f0 (- (+ yt 0.25) y)) lifted T))
                                  (T (setf dy 0f0 lifted T))))
                          (return))
                         ((< (+ s1 lee) s (+ s1 lee converge))
                          (let ((f (min 1f0 (/ ds (max 0.05 (- (+ s1 lee converge) s))))))
                            (setf dl (* 0.5 f (- (* 0.5 (+ t0 t1)) tl)))
                            (when (< t0 tl t1)
                              (setf dy (* 0.5 f (- (+ yb 0.4) y)) lifted T)))
                          (return)))))
        (let ((along (* sense ds boost)))
          (if (= 0 axis)
              (values along dl T (and lifted dy))
              (values dl along T (and lifted dy))))))))

(defmethod wind-carry ((wind gale-wind) x y z speed dt)
  (let ((v (wind-speed wind)))
    (when (< 0.0 v)
      (gale-flow (wind-covers wind) (wind-bounds wind) (wind-axis wind) (wind-sense wind) v
                 x y z speed dt (float *gale-approach* 0f0) (float *gale-lee* 0f0) (float *gale-converge* 0f0)
                 (float (+ *gale-dust-height* 1.5) 0f0)
                 (float (first *gale-arc*) 0f0) (float (- (second *gale-arc*) (first *gale-arc*)) 0f0)
                 (float (second *gale-arc*) 0f0) (float *gale-arc-reach* 0f0) (float *gale-arc-boost* 0f0)))))

(defgeneric gale-ready-p (wraith target)
  (:documentation "True if WRAITH raises a gale front at TARGET now: the Storm Wraith's only.")
  (:method (wraith target) (declare (ignore wraith target)) NIL))

(defmethod gale-ready-p ((boss gale-mixin) target)
  (and *arena* (sealed *arena*) (eq boss (arena-boss *arena*))
       (typep target 'player)
       (<= (gale-left boss) 0.0)
       (ready-p boss :gale)
       (not (own-vortex boss))
       (not (whirl target))
       (not (target-swimming-p target))
       (arena-contains-p (feet target) 0.3)))

(defun begin-gale (boss)
  "Choose the way BOSS's gale will blow and start its cast: toward the arena's doorway, enraged any way."
  (if (enraged boss)
      (setf (gale-axis boss) (random 2)
            (gale-sense boss) (if (< (random 1.0) 0.5) 1 -1))
      (multiple-value-bind (dx dz) (direction-step (connector-direction (arena-door *arena*)))
        (setf (gale-axis boss) (if (/= 0 dx) 0 1)
              (gale-sense boss) (if (/= 0 dx) dx dz))))
  ;; A wind still blowing from a gale before (its roar dying away) gives way to this one.
  (when (gale-wind boss) (remove-wind (gale-wind boss)))
  (setf (gale-wind boss) (make-gale-wind boss))
  (start-ability boss :gale))

(defun gale-cast-k (boss)
  "How far BOSS's gale's cast has come, 0 to 1, or NIL while it isn't casting one."
  (when (and (eq :gale (ability-name (current-ability boss))) (winding-up-p boss))
    (min 1.0 (/ (attack-time boss) (max 1f-3 (attack-hit-time boss))))))

(defun release-gale (boss)
  (setf (gale-left boss) *gale-time*
        (gale-caught boss) NIL)
  (let ((sheltered (and *player* (gale-sheltered-p (gale-wind boss) (feet *player*)))))
    (kick-camera (if sheltered 0.25 0.5))))

(defun blow-gale-dust (boss k gust dt)
  "Throw up the dust BOSS's gale owes the pool for DT seconds: anywhere in the arena but a lee, along
its upwind side, and in front of each block, so the dust is seen turning round it."
  (when *spark-pool*
    (let* ((wind (gale-wind boss))
           (b (wind-bounds wind))
           (covers (wind-covers wind))
           (n (floor (length covers) 6))
           (ramp (spark-ramp-index :gale))
           (rises (pool-rises *spark-pool*))
           (floor (aref b 4)))
      (incf (gale-debt boss) (* dt (if gust *gale-gust-rate* (ramp *gale-dust-rate* k))))
      (loop while (<= 1.0 (gale-debt boss))
            do (decf (gale-debt boss))
               (let ((r (random 1.0)) s tl y)
                 (cond ((or (< r 0.45) (= 0 n))
                        (setf s (+ (aref b 0) (random (- (aref b 1) (aref b 0))))
                              tl (+ (aref b 2) (random (- (aref b 3) (aref b 2))))
                              y (+ floor 0.1 (* *gale-dust-height* (expt (random 1.0) 2)))))
                       ((< r 0.7)
                        (setf s (+ (aref b 0) (random 0.5))
                              tl (+ (aref b 2) (random (- (aref b 3) (aref b 2))))
                              y (+ floor 0.1 (* *gale-dust-height* (expt (random 1.0) 2)))))
                       (T
                        (let ((o (* 6 (random n))))
                          (setf s (- (aref covers o) 0.3 (random (+ *gale-approach* 0.8)))
                                tl (+ (aref covers (+ o 2)) -0.6 (random (+ 1.2 (- (aref covers (+ o 3)) (aref covers (+ o 2))))))
                                y (+ (aref covers (+ o 4)) 0.1 (random (+ 0.3 (- (aref covers (+ o 5)) (aref covers (+ o 4))))))))))
                 (multiple-value-bind (x z) (gale-xz wind s tl)
                   (let ((x (float x 0f0)) (y (float y 0f0)) (z (float z 0f0)))
                     (unless (or (in-lee-p wind s tl y) (solid-at x y z))
                       (let ((i (spawn-spark 7 ramp x y z 0.0 0.0 0.0
                                             (range-random (if gust *gale-gust-life* *gale-dust-life*))
                                             :ambient T)))
                         (when i
                           (setf (aref rises i) (range-random *gale-dust-speeds*)))))))))
      ;; Dust curls up off each block's upwind top edge, as snow off a ridge: the arc starts there.
      (loop for o from 0 below (length covers) by 6
            do (when (< (random 1.0) (* dt *gale-edge-spray* (if gust 1.5 (max 0.2 k))))
                 (let ((tl (+ (aref covers (+ o 2)) (random (- (aref covers (+ o 3)) (aref covers (+ o 2))))))
                       (s (+ (aref covers o) (random 0.25))))
                   (multiple-value-bind (x z) (gale-xz wind s tl)
                     (let ((i (spawn-spark 7 ramp (float x 0f0) (+ (aref covers (+ o 5)) 0.03 (random 0.1))
                                           (float z 0f0) 0.0 0.0 0.0
                                           (range-random (if gust *gale-gust-life* *gale-dust-life*)) :ambient T)))
                       (when i (setf (aref rises i) (range-random *gale-dust-speeds*))))))))
      ;; The gust strikes grit off the blocks' upwind faces.
      (when gust
        (loop for o from 0 below (length covers) by 6
              do (when (< (random 1.0) (* dt *gale-chips*))
                   (let ((tl (+ (aref covers (+ o 2)) (random (- (aref covers (+ o 3)) (aref covers (+ o 2))))))
                         (y (+ (aref covers (+ o 4)) 0.2 (random (- (aref covers (+ o 5)) (aref covers (+ o 4)) 0.2)))))
                     (multiple-value-bind (x z) (gale-xz wind (- (aref covers o) 0.05) tl)
                       (multiple-value-bind (ux uz) (gale-xz wind -1.0 0.0)
                         (spray-sparks (vec x y z) (vec ux 0.6 uz) (+ 1 (random 2)) :kind :grit :ramp :dust))))))))))

(defun carry-player (boss dt)
  "Catch the player in BOSS's gust if they aren't in a lee: lift them and carry them downwind."
  (let ((player *player*)
        (wind (gale-wind boss)))
    (when (and player (< 0 (health player)) (not (whirl player)) (not (swimming player))
               (arena-contains-p (feet player) 0.0)
               (not (gale-sheltered-p wind (feet player))))
      (let ((vel (velocity player))
            (sense (gale-sense boss)))
        (unless (gale-caught boss)
          (setf (gale-caught boss) T
                (grounded player) NIL
                (vy vel) (max (vy vel) (float *gale-lift* 0f0)))
          (hurt-player player *gale-damage* (location boss) :shove NIL :unblockable T :by boss))
        (when (grounded player)
          (setf (grounded player) NIL
                (vy vel) (max (vy vel) (float *gale-skim* 0f0))))
        (setf (flung player) T)
        (incf (vy vel) (float (* *gale-hold* dt) 0f0))
        (let* ((along (* sense (if (= 0 (gale-axis boss)) (vx vel) (vz vel))))
               (dv (float (* sense (max 0.0 (min (* *gale-accel* dt) (- *gale-speed* along)))) 0f0)))
          (if (= 0 (gale-axis boss))
              (incf (vx vel) dv)
              (incf (vz vel) dv)))))))

(defun douse-gale (boss)
  (let ((wind (gale-wind boss)))
    (when wind (remove-wind wind)))
  (setf (gale-sound boss) (stop-loop (gale-sound boss))
        (gale-roar boss) (stop-loop (gale-roar boss))
        (gale-roar-fade boss) 0.0))

(defun update-gale (boss dt)
  "Run DT seconds of BOSS's gale: its wind, dust and rising sound through the cast, then the gust; and
its hover, risen out of the gust's way."
  (let* ((frozen (frozen-p))
         (k (and (not (dead boss)) (gale-cast-k boss))))
    (when (or (dead boss) (not (and *arena* (sealed *arena*))))
      (setf (gale-left boss) 0.0))
    (unless frozen
      (setf (gale-left boss) (max 0.0 (- (gale-left boss) dt))))
    (let ((gust (< 0.0 (gale-left boss))))
      (cond ((and (or k gust) (container boss) *arena*)
             (let ((wind (or (gale-wind boss) (setf (gale-wind boss) (make-gale-wind boss)))))
               (add-wind wind)
               (setf (wind-speed wind) (float (if gust *gale-gust-speed* (ramp *gale-dust-speed* k)) 0f0)
                     (wind-drift-strength wind) (float (if gust *gale-gust-drift* (* *gale-drift* k)) 0f0))
               (unless frozen
                 (blow-gale-dust boss (or k 1.0) gust dt)
                 (when gust (carry-player boss dt)))
               (setf (gale-sound boss) (hold-loop (gale-sound boss) (and k :gale-rise) (location boss)
                                                  (ramp *gale-volume* (* (or k 0.0) (or k 0.0)))))))
            ;; The wind dies; the wind itself is kept until the roar has died away, for the shelter.
            ((gale-wind boss)
             (remove-wind (gale-wind boss))
             (setf (gale-sound boss) (stop-loop (gale-sound boss)))
             (when (<= (gale-roar-fade boss) 0.0)
               (setf (gale-wind boss) NIL))))
      ;; The gust's roar: full while it blows (quieter in a lee), dying away after it.
      (when gust (setf (gale-roar-fade boss) *gale-roar-fade*))
      (unless (or gust frozen)
        (setf (gale-roar-fade boss) (max 0.0 (- (gale-roar-fade boss) dt))))
      (let* ((fade (gale-roar-fade boss))
             (sheltered (and *player* (gale-wind boss) (gale-sheltered-p (gale-wind boss) (feet *player*))))
             (volume (* (if sheltered *gale-shelter-volume* 1.0) (/ fade *gale-roar-fade*))))
        (setf (gale-roar boss) (hold-loop (gale-roar boss) (and (< 0.0 fade) (not (dead boss)) :gale-gust)
                                          (location boss) volume)))
      (let ((base (or (gale-hover boss) (setf (gale-hover boss) (hover-height boss)))))
        (setf (hover-height boss)
              (float (+ base (* *gale-rise* (cond (gust 1.0)
                                                  (k (max 0.0 (/ (- k *gale-rise-from*) (- 1.0 *gale-rise-from*))))
                                                  (T 0.0))))
                     0f0))
        ;; A flyer keeps no height while it attacks (KEEP-HEIGHT), and the cast is an attack: it rises
        ;; itself, as far as its hover now asks.
        (when (and (or k gust) (not frozen) (not (dead boss)) (eq (brain boss) :attacking))
          (let ((y (hover-y boss)))
            (when y
              (lift-flyer boss (max (- (* *gale-rise-speed* dt))
                                    (min (* *gale-rise-speed* dt) (- y (vy (location boss)))))))))))))

(define-handler (wraith-boss tick :after) (dt)
  (update-gale wraith-boss dt)
  (unless (frozen-p)
    (update-slip wraith-boss dt))
  (update-catch wraith-boss dt))

(defmethod leave :after ((boss gale-mixin) container)
  (declare (ignore container))
  (douse-gale boss)
  (douse-shell boss))

;; Out of the gust's way: nothing thrown is dashed against it.
(defmethod body-solid-p ((boss wraith-boss))
  (and (call-next-method) (<= (gale-left boss) 0.0)))

(defmethod saved-slots append ((boss gale-mixin))
  '(gale-axis gale-sense gale-left gale-caught))

;;; The slip aside: a projectile the player fired from over *SLIP-RANGE* off, about to reach it, it
;;; slips *SLIP-DISTANCE* aside from, *SLIP-CHANCE* percent of the time, in a puff of dust. Not one from
;;; nearer: it answers where the player stands, not their press.

(defun slip-aside (boss projectile)
  (let* ((loc (location boss))
         (v (projectile-velocity projectile))
         (len (sqrt (+ (* (vx v) (vx v)) (* (vz v) (vz v))))))
    (when (< 0.1 len)
      (let ((px (/ (- (vz v)) len)) (pz (/ (vx v) len))
            (first (if (< (random 1.0) 0.5) 1.0 -1.0)))
        (dolist (side (list first (- first)))
          (let ((to (vec (+ (vx loc) (* side px *slip-distance*)) (vy loc) (+ (vz loc) (* side pz *slip-distance*)))))
            (when (and (same-arena-side-p loc to 1.0)
                       (fits-at-p (vx to) (vy to) (vz to) (body-radius boss) (sprite-height boss))
                       (clear-path-p loc to 0.5))
              (let ((sv (slip-velocity boss)))
                (setf (vx sv) (float (/ (* side px *slip-distance*) *slip-time*) 0f0)
                      (vy sv) 0f0
                      (vz sv) (float (/ (* side pz *slip-distance*) *slip-time*) 0f0)))
              (setf (slip-left boss) *slip-time*
                    (slip-cooldown boss) *slip-cooldown*)
              (kick-dust (location boss) 0.6 3 (container boss))
              (play-sound :gust-cast loc)
              (return T))))))))

(defun update-slip (boss dt)
  (setf (slip-cooldown boss) (max 0.0 (- (slip-cooldown boss) dt)))
  (when (< 0.0 (slip-left boss))
    (let ((step (min dt (slip-left boss)))
          (v (slip-velocity boss)))
      (decf (slip-left boss) step)
      (move-creature boss (* step (vx v)) (* step (vz v)) 0.3)
      (when (<= (slip-left boss) 0.0)
        (kick-dust (location boss) 0.6 2 (container boss))
        ;; Arrived where its shell has room: raise it, if it still may.
        (when (catch-pending boss)
          (setf (catch-pending boss) NIL)
          (when (and (not (dead boss)) (<= (reel boss) 0.0) (not (eq (brain boss) :attacking))
                     (catch-room-p boss (location boss)) (ready-p boss :catch))
            (start-ability boss :catch)))))))

(defmethod evade-projectile ((boss wraith-boss) projectile)
  (cond ((dead boss))
        ((catch-shell-p boss) (catch-projectile boss projectile))
        ((and (<= (slip-cooldown boss) 0.0) (<= (slip-left boss) 0.0) (<= (reel boss) 0.0) *player*
              (< (expt *slip-range* 2) (vsqrdistance (feet *player*) (location boss)))
              (< (random 100 *roll-random*) *slip-chance*))
         (slip-aside boss projectile))))

;;; Catch and return, in its phase two: with the player over *CATCH-MIN-RANGE* off, a Guard move whose
;;; wind-up is a shell of wind round it. Every projectile of the player's about to reach it is caught and
;;; circles it, *CATCH-ORBIT* out from its body; at the release they are thrown back at the player one
;;; after another, the wraith's now, *CATCH-RETURN-SPEED* times as fast. A broken cast lets them fly off.
;;; Melee blows aren't caught.

(defclass catch-wind ()
  ((boss :initarg :boss :reader gale-boss))
  (:documentation "The dust round the Storm Wraith's shell, in *WINDS*."))

(defun catch-ready-p (boss distance)
  (and (typep boss 'wraith-boss) (enraged boss)
       (< *catch-min-range* distance)
       (ready-p boss :catch)))

(defun catch-shell-p (boss)
  "True while BOSS's shell is up: the wind-up of its catch."
  (and (not (dead boss))
       (eq :catch (ability-name (current-ability boss)))
       (winding-up-p boss)))

(defun catch-room-p (boss at)
  "True if BOSS's shell, round its chest standing at AT, has room: no rock where what it catches circles."
  (let* ((r (+ (body-radius boss) *catch-orbit*))
         (cy (+ (vy at) (* 0.55 (sprite-height boss)))))
    (loop for i below 16
          for a = (* i (/ (* 2 pi) 16))
          always (loop for dr in (list (- r 0.3) r (+ r *catch-room*))
                       always (loop for dy in '(-0.5 0.0 0.5)
                                    never (solid-at (float (+ (vx at) (* dr (cos a))) 0f0) (float (+ cy dy) 0f0)
                                                    (float (+ (vz at) (* dr (sin a))) 0f0)))))))

(defun catch-spot (boss)
  "The nearest point within *CATCH-SEARCH* of BOSS, at its height, where its shell has room, on its side of
the arena's walls and in a clear line from it; or NIL."
  (let ((loc (location boss)))
    (loop for d from 1.0 to *catch-search* by 1.0
          do (loop for i below 12
                   for a = (* i (/ (* 2 pi) 12))
                   for to = (vec (+ (vx loc) (* d (cos a))) (vy loc) (+ (vz loc) (* d (sin a))))
                   do (when (and (same-arena-side-p loc to 1.0)
                                 (fits-at-p (vx to) (vy to) (vz to) (body-radius boss) (sprite-height boss))
                                 (clear-path-p loc to 0.5)
                                 (catch-room-p boss to))
                        (return-from catch-spot to))))))

(defun begin-catch (boss)
  "Raise BOSS's shell where it is if it has room, else glide to where it has and raise it there. True if
it did either."
  (cond ((catch-room-p boss (location boss))
         (start-ability boss :catch)
         T)
        ((let ((to (catch-spot boss)))
           (when to
             (let* ((loc (location boss))
                    (dx (- (vx to) (vx loc))) (dz (- (vz to) (vz loc)))
                    (d (sqrt (+ (* dx dx) (* dz dz))))
                    (time (/ d *catch-glide-speed*))
                    (sv (slip-velocity boss)))
               (setf (vx sv) (float (/ dx time) 0f0) (vy sv) 0f0 (vz sv) (float (/ dz time) 0f0)
                     (slip-left boss) time
                     (catch-pending boss) T)
               (stop-walking boss time)
               T))))
        (T (setf (getf (cooldowns boss) :catch) *catch-retry*)
           NIL)))

(defun catch-centre (boss)
  "Where the shell's middle is: its chest."
  (let ((loc (location boss)))
    (values (vx loc) (+ (vy loc) (* 0.55 (sprite-height boss))) (vz loc))))

(defun catch-projectile (boss projectile)
  (unless (find projectile (caught-projectiles boss) :key #'first)
    (multiple-value-bind (cx cy cz) (catch-centre boss)
      (declare (ignore cy))
      (let ((loc (location projectile)))
        (setf (homing projectile) NIL)
        (push (list projectile (vlength (projectile-velocity projectile))
                    (atan (- (vz loc) cz) (- (vx loc) cx)) NIL)
              (caught-projectiles boss))
        (play-sound :gust-hit loc)))))

(defun release-catch (boss)
  "Let what BOSS's shell holds go, one after another."
  (loop for entry in (reverse (caught-projectiles boss))
        for i from 0
        do (setf (fourth entry) (* i *catch-release-gap*)))
  (play-sound :gust-cast (location boss)))

(defun throw-back (boss entry)
  (let* ((projectile (first entry))
         (loc (location projectile))
         (feet (and *player* (feet *player*)))
         (aim (if feet
                  (vec (- (vx feet) (vx loc)) (- (+ (vy feet) 1.2) (vy loc)) (- (vz feet) (vz loc)))
                  (vec 0 0 0)))
         (v (projectile-velocity projectile)))
    (when (< 1f-3 (vlength aim))
      (nvunit aim)
      (setf (caster projectile) boss
            (age projectile) 0.0)
      (v<- v (nv* aim (float (* (second entry) *catch-return-speed*) 0f0))))))

(defun orbit-caught (boss entry dt)
  (multiple-value-bind (cx cy cz) (catch-centre boss)
    (let* ((projectile (first entry))
           (loc (location projectile))
           (a (incf (third entry) (* *catch-spin* dt)))
           (r (+ (body-radius boss) *catch-orbit*))
           (y (+ cy (* 0.4 (sin (* 2.3 a)))))
           (v (projectile-velocity projectile))
           (life (projectile-lifetime projectile)))
      (setf (vx v) (float (/ (- (+ cx (* r (cos a))) (vx loc)) dt) 0f0)
            (vy v) (float (/ (- y (vy loc)) dt) 0f0)
            (vz v) (float (/ (- (+ cz (* r (sin a))) (vz loc)) dt) 0f0)
            (age projectile) (min (age projectile) (* 0.5 life))))))

(defun update-catch (boss dt)
  "Run DT seconds of BOSS's shell and what it holds: circling it, thrown back once let go, or flying off
if the cast broke."
  (let ((shell (catch-shell-p boss))
        (frozen (frozen-p)))
    (setf (caught-projectiles boss)
          (delete-if-not (lambda (entry) (container (first entry))) (caught-projectiles boss)))
    (unless (or frozen (<= dt 0.0))
      (dolist (entry (copy-list (caught-projectiles boss)))
        (cond ((and (fourth entry) (<= (decf (fourth entry) dt) 0.0))
               (throw-back boss entry)
               (setf (caught-projectiles boss) (delete entry (caught-projectiles boss))))
              ((or shell (fourth entry))
               (orbit-caught boss entry dt))
              ;; Broken off: they fly on as they were going.
              (T (setf (caught-projectiles boss) (delete entry (caught-projectiles boss)))))))
    (cond ((and shell (container boss))
           (let ((wind (or (shell-wind boss) (setf (shell-wind boss) (make-instance 'catch-wind :boss boss)))))
             (add-wind wind)
             (unless frozen (blow-shell-dust boss dt))
             (setf (shell-sound boss) (hold-loop (shell-sound boss) :tornado (location boss) *shell-volume*))))
          (T (douse-shell boss)))))

(defun douse-shell (boss)
  (when (shell-wind boss) (remove-wind (shell-wind boss)))
  (setf (shell-sound boss) (stop-loop (shell-sound boss))))

(defmethod wind-carry ((wind catch-wind) x y z speed dt)
  (let ((boss (gale-boss wind)))
    (when (catch-shell-p boss)
      (multiple-value-bind (cx cy cz) (catch-centre boss)
        (let* ((rx (- x cx)) (rz (- z cz))
               (r (sqrt (+ (* rx rx) (* rz rz))))
               (shell (+ (body-radius boss) *catch-orbit*)))
          (when (and (< r (+ shell 1.2)) (< (abs (- y cy)) (* 0.7 (sprite-height boss))))
            (let* ((a (/ (* *catch-spin* speed dt shell) (max shell r)))
                   (ca (cos a)) (sa (sin a)))
              (values (- (- (* ca rx) (* sa rz)) rx)
                      (- (+ (* sa rx) (* ca rz)) rz)
                      T))))))))

(defun blow-shell-dust (boss dt)
  (when *spark-pool*
    (multiple-value-bind (cx cy cz) (catch-centre boss)
      (let ((ramp (spark-ramp-index :gale))
            (rises (pool-rises *spark-pool*))
            (shell (+ (body-radius boss) *catch-orbit*))
            (h (* 0.6 (sprite-height boss))))
        (incf (shell-debt boss) (* dt *shell-dust*))
        (loop while (<= 1.0 (shell-debt boss))
              do (decf (shell-debt boss))
                 (let* ((r (+ shell -0.4 (random 0.8)))
                        (a (random (float (* 2 pi) 0f0)))
                        (x (+ cx (* r (cos a))))
                        (y (+ cy (- (random (* 2 h)) h)))
                        (z (+ cz (* r (sin a)))))
                   (unless (solid-at x y z)
                     (let ((i (spawn-spark 7 ramp x y z 0.0 0.0 0.0 (range-random '(0.5 1.0)) :ambient T)))
                       (when i (setf (aref rises i) (range-random *gale-dust-speeds*)))))))))))

;; Its wind pushes what flies in it along its way, every projectile, its own too: not in a block's lee.
(defmethod wind-drift ((wind gale-wind) projectile)
  (let ((a (wind-drift-strength wind))
        (b (wind-bounds wind))
        (loc (location projectile)))
    (if (< 0.0 a)
        (multiple-value-bind (s tl) (gale-st wind (vx loc) (vz loc))
          (if (and (< (aref b 0) s (aref b 1)) (< (aref b 2) tl (aref b 3))
                   (< (- (aref b 4) 0.3) (vy loc) (+ (aref b 4) *gale-dust-height* 1.5))
                   (not (in-lee-p wind s tl (vy loc))))
              (gale-xz wind a 0.0)
              (values 0.0 0.0)))
        (values 0.0 0.0))))
