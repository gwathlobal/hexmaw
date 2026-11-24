(in-package #:hexmaw)

;;; The rime hag: a stooped crone of the ice caves, the first monster whose element is frost and
;;; the first caster that punishes a player who closes in. She throws rime shards (frost, a chill)
;;; low, at the shins: one that misses bursts on the floor where its target stood, and from level 2
;;; of a run each lays a rime patch where it bursts (skins.lisp: ice underfoot, and on the walls round
;;; it), round its target's feet if it strikes, under them if Absorb swallows it; and when
;;; her target comes within *HAG-NOVA-TRIGGER* she gathers the cold for a second, hunched, rime
;;; crawling up her, a cold lamp swelling and frost drawn in, then bursts a frost nova round her
;;; that leaves a patch round her feet. A run, a bash or the earthshake in the gather beats it. She
;;; walks her own ice without slipping (SLIPS-ON-RIME-P), takes a quarter of frost and half again of
;;; fire (*ELEMENT-RESISTANCES*), and killed by a player who doesn't know frost drops its glyph
;;; (TAUGHT-EFFECT). Fire melts her rime.

(defparameter *hag-height* 1.7 "Rime hag height in metres, hood to feet, stooped.")
(defparameter *hag-nova-trigger* 3.0 "Metres from her that her target sets off the frost nova.")
(defparameter *hag-nova-cooldown* 9.0)
(defparameter *rime-patch-radius* 3.5 "Metres round her feet that her nova's rime ices the floor and walls.")
(defparameter *rime-patch-time* 10.0 "Seconds her nova's rime lasts; it shrinks away over its last second.")
(defparameter *rime-freeze* 1.0 "Seconds her rime freezes her foes as it forms.")
(defparameter *shard-aim-height* 0.25
  "Metres over its target's feet that a rime shard is aimed at: the shins, so one that misses a
target that moved bursts on the floor near where it stood.")
(defparameter *shard-rime-radius* 2.5 "Metres round where a rime hag's shard bursts that it ices over.")
(defparameter *shard-rime-time* 6.0 "Seconds a shard's rime lasts.")
(defparameter *crone-rime-radius* 3.5 "The Winter Crone's shards': metres they ice over.")
(defparameter *crone-rime-time* 8.0 "The Winter Crone's shards': seconds their rime lasts.")
(defparameter *hag-wary-time* 10.0
  "Seconds after the player's Absorb swallows one of her shards, or she sees it held at her, that she
throws none and comes in for the nova instead.")
(defparameter *hag-wary-reach* 2.5 "Metres from a target she shuns that she comes in to and waits at.")
(defparameter *blizzard-radius* 6.0 "Metres round her the blizzard reaches across; a boss's *BLIZZARD-BOSS-SCALE* times it.")
(defparameter *blizzard-boss-scale* 1.25)
(defparameter *blizzard-height* 3.5 "Metres over her feet it reaches.")
(defparameter *blizzard-time* 10.0 "Seconds it blows, once raised.")
(defparameter *blizzard-cooldown* 18.0 "Seconds from raising one to the next: it is down for the rest.")
(defparameter *blizzard-first* 1.0 "Seconds of cooldown it starts with.")
(defparameter *blizzard-form* 0.6 "Seconds it takes to rise to full strength.")
(defparameter *blizzard-fade* 0.8 "Seconds it takes to die down at its end or her death.")
(defparameter *blizzard-turn* 1.2
  "Radians a second its wind turns a projectile flying through it (WIND-TURN), times its GUST: the
Fire Bolt from 3 m always strikes her, from 4 m a third of the time, and from 5 m or its rim (6 m) it
goes 0.5 to 1.4 m wide. Not her own.")
(defparameter *blizzard-slow* 0.6 "Fraction of their speed it leaves her foes inside it.")
(defparameter *blizzard-push* 1.5
  "M/s² its wind pushes everyone inside it but rime hags the way it turns (WIND-PUSH): a floor's grip
takes it, but on ice it carries them round her, toward 1.5 m/s standing.")
(defparameter *blizzard-boss-push* 2.5
  "The Winter Crone's: toward 2.6 m/s on ice, a walk against it (4 m/s² in her storm) still winning.")
(defparameter *blizzard-flakes* 1200.0 "Flakes a second it throws up round her, at full strength.")
(defparameter *blizzard-flake-life* '(0.5 1.3) "Least and most seconds a flake lasts.")
(defparameter *blizzard-flake-speed* 12.0 "M/s the wind carries a flake round her, times the flake's own speed.")
(defparameter *blizzard-flake-speeds* '(0.6 1.4) "Least and most of that a flake goes at.")
(defparameter *blizzard-flake-spread* 0.7
  "How the flakes thin out toward its edge: a flake starts RADIUS × u^SPREAD out, u even in 0..1,
so under 1 crowds them to the middle; some start past the edge (*BLIZZARD-FLAKE-REACH*).")
(defparameter *blizzard-flake-reach* 1.2 "Times its radius that its wind still carries flakes, and that they start within.")
(defparameter *blizzard-flake-chips* 0.0
  "Share of flakes that are 2 × 2 specks rather than streaks: the pool shades a chip as grit, so they read as dust.")
(defparameter *blizzard-volume* 1.0 "How loud its roar (the `blizzard' loop) is at full strength.")
(defparameter *hag-gather-pain-bonus* 20 "Percent added to her pain chance while she gathers the nova.")
(defparameter *hag-gather-light* (vec 0.6 1.3 2.2) "Her lamp's colour at the gather's height.")
(defparameter *hag-gather-light-radius* 6.0)
(defparameter *hag-gather-motes* 40.0 "Frost motes a second drawn in toward her through the gather.")
(defparameter *hag-gather-ring* '(1.2 2.2) "Least and most metres from her they start.")

;;; Her spells. The shard flies on the player's frost look and lays its rime where it bursts
;;; (SPELL-IMPACT); the nova reaches 5 m, a boss's 7.

(define-spell rime-shard (:delivery :projectile :projectile-speed 10.0 :title "Rime Shard"
                          :projectile-animation 'frost-flight :impact-animation 'frost-burst
                          :light-color (vec 0.45 1.0 1.8) :light-radius 3.0)
  (:damage :magnitude '(4 6) :element :frost))

;; The rime field, a ball she once threw apart from her shards, is the shard now: a save with one
;; in flight finds this.
(setf (gethash 'rime-field *spells*) (find-spell 'rime-shard))

(define-spell hag-nova (:delivery :nova :nova-radius 5.0 :title "Frost Nova")
  (:damage :magnitude '(8 12) :element :frost)
  (:slow :magnitude '(35 35) :duration 3)
  (:knockback :magnitude '(4 4)))

(define-spell hag-nova-boss (:delivery :nova :nova-radius 7.0 :title "Frost Nova")
  (:damage :magnitude '(8 12) :element :frost)
  (:slow :magnitude '(35 35) :duration 3)
  (:knockback :magnitude '(6 6)))

;; The Winter Crone's shard knocks its target back: on her rime it slides them a few metres, on
;; stone it barely moves them, and a raised shield takes most of it (*BLOCK-SHOVE-SCALE*).
(define-spell crone-shard (:delivery :projectile :projectile-speed 10.0 :title "Rime Shard"
                           :projectile-animation 'frost-flight :impact-animation 'frost-burst
                           :light-color (vec 0.45 1.0 1.8) :light-radius 3.0)
  (:damage :magnitude '(4 6) :element :frost)
  (:knockback :magnitude '(5 5)))

(defun lay-shard-rime (at container caster)
  "Lay the rime of CASTER's shard round AT, from level 2 of a run (LEVEL-ABILITY-P :RIME-FIELD):
the Winter Crone's wider and longer."
  (when (level-ability-p :rime-field)
    (let ((boss (typep caster 'boss)))
      (lay-frost-patch at container :radius (if boss *crone-rime-radius* *shard-rime-radius*)
                                    :time (if boss *crone-rime-time* *shard-rime-time*)
                                    :freeze *rime-freeze* :caster caster))))

(defmethod spell-impact ((name (eql 'rime-shard)) spell at caster container victim)
  (declare (ignore spell))
  ;; On a body, round its feet; on a floor or wall, where it burst.
  (lay-shard-rime (if victim (body-feet victim) at) container caster))

(defmethod spell-impact ((name (eql 'crone-shard)) spell at caster container victim)
  (declare (ignore spell))
  (lay-shard-rime (if victim (body-feet victim) at) container caster))

(define-shader-entity rime-hag (ability-user creature)
  ((gather-lamp :initform NIL :accessor gather-lamp :documentation "Her lamp, lit through the nova's gather.")
   (mote-timer :initform 0.0 :accessor mote-timer)
   (wary :initform 0.0 :accessor wary
         :documentation "Seconds left that she feeds the player's Absorb no shards (*HAG-WARY-TIME*).")
   (blizzard :initform 0.0 :accessor blizzard
             :documentation "Seconds left of her blizzard, 0 with none (*BLIZZARD-TIME*).")
   (blizzard-centre :initform (vec 0 0 0) :reader blizzard-centre :documentation "Her feet, while it blows.")
   (blizzard-sense :initform 1.0 :accessor blizzard-sense
                   :documentation "The way her blizzard turns: 1 from +X toward +Z, -1 the other way; drawn at each cast.")
   (blizzard-sound :initform NIL :accessor blizzard-sound)
   (flake-debt :initform 0.0 :accessor flake-debt :documentation "Flakes owed to the pool, a fraction carried over.")))

(define-monster rime-hag
  ;; Sliced at 109 px tall, so her art pixels are the monsters' 64 a metre.
  :sprites ("hag" :height *hag-height* :px 109
            :strips (;; A stooped hobble on the staff, four frames per view.
                     (walk-animation "walk" :loop T :cell 112)
                     ;; The staff swung forward, a shard forming at its lantern: wind-up, raised,
                     ;; release, recover. The shards and the rime field; and in the slot for a boss's
                     ;; powers (POWER-ANIMATION, boss.lisp): the abilities answer otherwise.
                     (attack-animation "cast" :cell 124)
                     ;; The nova: the gather (hunched, rime crawling up her: what the tell holds),
                     ;; deeper, the burst, recover.
                     (NIL "nova" :cell 114)
                     ;; The flinch: jolt, then stagger, two frames per view over *STAGGER-TIME*.
                     ;; Its boss's roar as it turns at half health (turn.lisp): front view only.
                     (NIL "roar" :cell 109)
                     (hurt-animation "hurt" :cell 110)
                     ;; Her icicle mantle cracks and she sinks into a heap of frosted fur: the corpse.
                     ;; Front only.
                     (death-animation "death" :fps 9 :cell 109)))
  :stats (max-health 30
          pain-chance 30
          attack-range 12.0
          keep-away 3.5
          cast-offset 0.3
          walk-speed 1.0
          chase-speed 1.7
          wander-radius 2.0
          gibs '((:flesh 0 0 1 2 4 5 6 7)))
  :abilities ((:shard :spell 'rime-shard :animation 'hag-cast :sound :hag-cast
                      :frame-times '(0.3 0.2 0.25 0.3) :hit-frame 2 :pause 1.0)
              ;; From level 3: the staff raised, and the storm rises round her.
              (:blizzard :animation 'hag-cast :sound :hag-cast
                         :frame-times '(0.3 0.45 0.25 0.3) :hit-frame 2 :pause 0.4
                         :cooldown *blizzard-cooldown* :first *blizzard-first*)
              ;; The gather is the tell: 1.0 s to the burst.
              (:frost-nova :spell 'hag-nova :animation 'hag-nova :sound :hag-gather
                           :frame-times '(0.3 0.7 0.25 0.4) :hit-frame 2 :pause 1.2
                           :cooldown *hag-nova-cooldown* :first 0.0))
  :sounds (:alert :hag-alert :pain :hag-pain :death :hag-death :step :step-light)
  :resists (:frost 0.75 :fire -0.5)
  :teaches :frost
  :gold 9
  :elite elite-hag
  ;; Its announced moves, as a boss (omens.lisp): their labels and omens.
  :tells ((:frost-nova "Frost nova" :move :area 0) (:blizzard "Blizzard" NIL :field T))
  :boss (hag-boss :title "Winter Crone" :scale 1.7 :traits (:caster)
                  :kit (:arena "arena-ice" :roar (hag-roar :front) :signature :icicles :second (:fire-volley :blink) :phase-two :hoarfrost :room :rime :turn 1.8 :rear 1.25)
                  :names (("Grim" "Hes" "Mor" "Bryn" "Isk" "Old Ka") ("alda" "ket" "wen" "gild" "ra" "thra"))))

(defmethod boss-volley ((boss hag-boss)) (values 'crone-shard "Shard volley"))
(defmethod volley-aim-height ((boss hag-boss) target)
  (declare (ignore target))
  *shard-aim-height*)

;; The Winter Crone's phase two (boss.lisp): the floor freezes. At half health rime spreads over the
;; whole arena, patches on a grid of *HOARFROST-GRID* by as many, and every *HOARFROST-STEP* she lays
;; the next of them again, renewing it, or laying it afresh where fire melted it.
(defparameter *hoarfrost-grid* 3 "Patches across the arena each way.")
(defparameter *hoarfrost-radius* 3.7 "Metres each patch reaches: enough to meet its neighbours'.")
(defparameter *hoarfrost-time* 20.0 "Seconds a patch lasts unless laid again.")
(defparameter *hoarfrost-step* 0.6 "Seconds between patches laid again.")

(define-boss-power :hoarfrost
  :label "Hoarfrost" :passive T :deny '(:flyer :rooted))

(defun hoarfrost-point (boss i)
  "The floor point of the Ith patch of BOSS's hoarfrost, or NIL with no arena."
  (when *arena*
    (let* ((low (map-block-low (arena-block *arena*)))
           (high (map-block-high (arena-block *arena*)))
           (n *hoarfrost-grid*)
           (a (mod i n)) (b (mod (floor i n) n))
           (x (+ (vx low) (* (- (vx high) (vx low)) (/ (+ 0.5 a) n))))
           (z (+ (vz low) (* (- (vz high) (vz low)) (/ (+ 0.5 b) n)))))
      (vec x (floor-height-at (vec x (+ (vy (location boss)) 0.5) z)) z))))

(defun lay-hoarfrost (boss i)
  (let ((at (hoarfrost-point boss i)))
    (when at
      (lay-frost-patch at (container boss) :radius *hoarfrost-radius* :time *hoarfrost-time* :caster boss
                                           :walls NIL))))

(defparameter *chill-gains* '(crone-shard (12 8) hag-nova-boss (35 25))
  "Chill (ADD-CHILL, player.lisp) a hit of each of the Winter Crone's spells builds once she has
Hoarfrost: struck, and through a raised shield.")
(defparameter *absorbed-chill* 8 "Chill a shard of hers swallowed by Absorb builds all the same.")
(defparameter *icicle-chill* 30 "Chill her icicles' eruption builds.")
(defparameter *icicle-touch-chill* 8 "Chill touching her icicles builds.")
(defparameter *blizzard-chill* 4.0 "Chill a second her blizzard builds on the player in it.")

(defun hoarfrost-p (creature)
  "True if CREATURE is a Winter Crone in her phase two, whose cold freezes (ADD-CHILL)."
  (and (typep creature 'hag-boss) (has-power-p creature :hoarfrost)))

;; Her spells chill the player who takes them, a raised shield only lessening it.
(defmethod apply-effect :after ((kind (eql :damage)) effect (target player) source)
  (let ((caster (caster source)))
    (when (hoarfrost-p caster)
      (let ((gain (getf *chill-gains* (spell-name (spell source)))))
        (when gain
          (add-chill target (if (and (not (effect-unblockable-p source))
                                     (shield-blocks-p target (effect-origin source)))
                                (second gain)
                                (first gain))))))))

(defmethod boss-enraged ((boss hag-boss))
  (when (has-power-p boss :hoarfrost)
    (play-sound :freeze (location boss))
    (dotimes (i (* *hoarfrost-grid* *hoarfrost-grid*))
      (lay-hoarfrost boss i))
    (setf (power-run boss) 0.0)))

(defmethod power-tick ((boss hag-boss) dt)
  (when (and (has-power-p boss :hoarfrost) (<= 0 (power-run boss)))
    (when (< *hoarfrost-step* (incf (power-run boss) dt))
      (setf (power-run boss) 0.0)
      (lay-hoarfrost boss (incf (power-step boss)))
      (setf (power-step boss) (mod (power-step boss) (* *hoarfrost-grid* *hoarfrost-grid*))))))

(defmethod slips-on-rime-p ((hag rime-hag)) NIL)

;; Absorb turns her shards into the player's mana, as it did the acolyte's cinders: once it has
;; swallowed one, or she sees it held at her, she throws no more for a while and comes for them.
;; The shard's rime spills under the one who swallowed it all the same.
(defmethod note-absorbed ((hag rime-hag) projectile)
  (setf (wary hag) *hag-wary-time*)
  (when (and (container projectile) *player*)
    (lay-shard-rime (floor-under (feet *player*)) (container projectile) hag)
    (when (hoarfrost-p hag)
      (add-chill *player* *absorbed-chill*))))

(defun shuns-target-p (hag target)
  "True if HAG feeds TARGET no shards now: it holds Absorb at her, or swallowed one lately."
  ;; The Winter Crone grows wary of shards swallowed, never of Absorb held up (a boss answers
  ;; no press).
  (when (and (not (typep hag 'boss)) (absorbing-at-p hag target))
    (setf (wary hag) (max (wary hag) *hag-wary-time*)))
  (< 0.0 (wary hag)))

(defun gathering-nova-p (hag)
  "True while HAG gathers the cold for her nova: its tell, before the burst."
  (and (not (dead hag)) (ability-p hag :frost-nova) (winding-up-p hag)))

;; Gathering, she is easier to break.
(defmethod pain-chance :around ((hag rime-hag))
  (if (gathering-nova-p hag)
      (+ (call-next-method) *hag-gather-pain-bonus*)
      (call-next-method)))

(defun on-a-floor-p (target)
  "True if TARGET stands on a floor of the nav grid, neither swimming nor whirled."
  (and *nav-grid*
       (not (target-swimming-p target))
       (not (whirl target))
       (let ((feet (body-feet target)))
         (nav-floor-at (vx feet) (vy feet) (vz feet)))))

(defun hag-nova-ready-p (hag target distance)
  (and (< distance *hag-nova-trigger*)
       (ready-p hag :frost-nova)
       (on-a-floor-p target)))

(defun blizzard-ready-p (hag distance)
  (and (level-ability-p :blizzard)
       (<= (blizzard hag) 0.0)
       (<= *hag-nova-trigger* distance)
       (ready-p hag :blizzard)))

(defmethod hunt-from-range ((hag rime-hag))
  "Burst a frost nova at a target come too close, if it is ready. Raise a blizzard at one further
off, if she may and it is ready; and while it blows, with the nova ready, walk in on a target it
holds back instead of backing off. If it holds Absorb at her or
swallowed a shard lately (SHUNS-TARGET-P), throw it no shard: close in to *HAG-WARY-REACH* for the
nova. Else back off from one too close, and with one in range and sight throw a shard; or close in."
  (let* ((distance (target-distance hag))
         (target (hunt-target hag))
         (seen (and (< distance (attack-range hag))
                    (clear-path-p (location hag) (body-feet target) (cast-height hag)))))
    (cond ((and seen (hag-nova-ready-p hag target distance))
           (start-ability hag :frost-nova))
          ((and seen (blizzard-ready-p hag distance))
           (start-ability hag :blizzard))
          ;; Her wind holds it back: come in for the nova.
          ((and (< 0.0 (blizzard hag)) (ready-p hag :frost-nova) (on-a-floor-p target)
                (< (wind-slow hag target) 1.0))
           (chase hag))
          ((shuns-target-p hag target)
           ;; Come in for the nova, and wait close for it.
           (cond ((< *hag-wary-reach* distance) (chase hag))
                 (T (face-target hag) (stop-walking hag 0.3))))
          ((and (backs-off-p hag distance) (retreat hag)))
          (seen (start-ability hag :shard))
          (T (chase hag)))))

;; The nova is cast round her, so she turns after nothing in its gather; the throws turn after
;; the target as a caster's do.

(defun cast-origin (creature)
  "Where CREATURE's casting hand is: in front of it and to its CAST-OFFSET side, at CAST-HEIGHT."
  (let* ((loc (location creature))
         (out (+ (body-radius creature) 0.15))
         (side (cast-offset creature))
         (yaw (facing creature)))
    (vec (+ (vx loc) (* out (sin yaw)) (* side (cos yaw)))
         (+ (vy loc) (cast-height creature))
         (+ (vz loc) (- (* out (cos yaw))) (* side (sin yaw))))))

(defgeneric shard-spell (hag)
  (:documentation "The spell HAG's shards are.")
  (:method ((hag rime-hag)) 'rime-shard)
  (:method ((hag hag-boss)) 'crone-shard))

(defun throw-shard (hag)
  "Throw HAG's shard at its target's shins (*SHARD-AIM-HEIGHT*), where it stands now."
  (let* ((origin (cast-origin hag))
         (feet (body-feet (hunt-target hag)))
         (aim (v- (vec (vx feet) (+ (vy feet) *shard-aim-height*) (vz feet)) origin)))
    (when (< 1f-4 (vlength aim))
      (let ((spell (find-spell (shard-spell hag))))
        (play-sound (spell-sound spell :cast) origin)
        (cast-spell spell origin (nvunit aim) (container hag) :caster hag)))))

(defun burst-hag-nova (hag)
  (let* ((loc (location hag))
         (spell (find-spell (if (typep hag 'boss) 'hag-nova-boss 'hag-nova)))
         (chest (vec (vx loc) (+ (vy loc) (* 0.55 (sprite-height hag))) (vz loc))))
    (cast-spell spell chest (vec 0 0 -1) (container hag) :caster hag)
    ;; It leaves her rime round her feet.
    (lay-frost-patch (vcopy loc) (container hag) :radius *rime-patch-radius* :time *rime-patch-time*
                                                 :caster hag)))

(defmethod release-attack ((hag rime-hag))
  (let ((ability (current-ability hag)))
    (case (ability-name ability)
      ;; Absorb raised at her in her wind-up: she keeps the shard.
      (:shard (unless (shuns-target-p hag (hunt-target hag)) (throw-shard hag)))
      (:frost-nova (burst-hag-nova hag))
      (:blizzard (raise-blizzard hag)))
    (when (< 0 (ability-cooldown ability))
      (setf (getf (cooldowns hag) (ability-name ability))
            (* (ability-cooldown ability) (depth-scale :cooldown))))))

;;; The gather's tell: a cold lamp swelling, frost motes drawn in toward her chest.

(defun update-gather (hag dt)
  (let* ((gathering (gathering-nova-p hag))
         (k (if gathering (min 1.0 (/ (attack-time hag) (attack-hit-time hag))) 0.0))
         (lamp (gather-lamp hag)))
    (when (and gathering (null lamp))
      (setf lamp (setf (gather-lamp hag) (attach-glow hag (vec 0 0 0) *hag-gather-light-radius*))))
    (when lamp
      (let ((color (color lamp)))
        (setf (vx color) (* k (vx *hag-gather-light*))
              (vy color) (* k (vy *hag-gather-light*))
              (vz color) (* k (vz *hag-gather-light*)))))
    (when gathering
      (decf (mote-timer hag) dt)
      (loop while (<= (mote-timer hag) 0.0)
            do (incf (mote-timer hag) (/ 1.0 *hag-gather-motes*))
               (let* ((loc (location hag))
                      (a (random (* 2 pi)))
                      (r (+ (first *hag-gather-ring*)
                            (random (- (second *hag-gather-ring*) (first *hag-gather-ring*)))))
                      (from (vec (+ (vx loc) (* r (cos a))) (+ (vy loc) 0.2 (random 1.4)) (+ (vz loc) (* r (sin a)))))
                      (chest (vec (vx loc) (+ (vy loc) (* 0.6 (sprite-height hag))) (vz loc))))
                 (spray-sparks from (v- chest from) 1 :ramp :frost :speed '(3.0 4.0) :spread 0.05))))))

;; Her blizzard blowing is a standing field (omens.lisp).
(defmethod standing-field-p ((hag rime-hag))
  (or (< 0.0 (blizzard hag)) (call-next-method)))

(define-handler (rime-hag tick :after) (dt)
  (unless (frozen-p)
    (run-cooldowns rime-hag dt)
    (setf (wary rime-hag) (max 0.0 (- (wary rime-hag) dt)))
    (update-gather rime-hag dt)
    ;; Her storm, in her phase two, chills the player in it.
    (when (and *player* (hoarfrost-p rime-hag) (< 0.5 (blizzard-strength rime-hag))
               (in-blizzard-p rime-hag (feet *player*)))
      (add-chill *player* (* *blizzard-chill* dt))))
  (update-blizzard rime-hag dt))

(defmethod leave :after ((hag rime-hag) container)
  (declare (ignore container))
  (douse-blizzard hag)
  (when (gather-lamp hag)
    (remove-lamp (gather-lamp hag))
    (setf (gather-lamp hag) NIL)))

;;; The blizzard (from level 3 of a run, `:blizzard' in its abilities): a storm of snow round her,
;;; *BLIZZARD-RADIUS* across, for *BLIZZARD-TIME*. Its wind bends every projectile but hers flying
;;; through it (WIND-TURN, spells.lisp), so one from across it goes wide and one from close in
;;; strikes, and it holds back her foes inside it (WIND-SLOW): close in to hit her and she walks in
;;; on you with the nova. It goes with her, and dies down with her. All that shows of it is snow:
;;; hundreds of flakes in the spark pool (sparks.lisp) carried round her by its wind (WIND-CARRY),
;;; streaks as long as their speed and a few specks, thinning out toward its edge so it has none.

(defun blizzard-radius (hag)
  (if (typep hag 'boss) (* *blizzard-radius* *blizzard-boss-scale*) *blizzard-radius*))

(defun blizzard-strength (hag)
  "0 (none) to 1 (full): rising over *BLIZZARD-FORM*, dying down over its last *BLIZZARD-FADE*."
  (let ((left (blizzard hag)))
    (if (<= left 0.0)
        0.0
        (max 0.0 (min 1.0
                      (/ (- *blizzard-time* left) *blizzard-form*)
                      (/ left *blizzard-fade*))))))

(defun in-blizzard-p (hag point)
  "True if POINT is inside HAG's blizzard."
  (let* ((c (blizzard-centre hag))
         (h (- (vy point) (vy c))))
    (and (< -0.5 h *blizzard-height*)
         (let ((dx (- (vx point) (vx c)))
               (dz (- (vz point) (vz c)))
               (r (blizzard-radius hag)))
           (< (+ (* dx dx) (* dz dz)) (* r r))))))

(defmethod wind-turn ((hag rime-hag) projectile)
  (let ((k (blizzard-strength hag)))
    (if (and (< 0.0 k)
             (not (eq hag (caster projectile)))
             (in-blizzard-p hag (location projectile)))
        (* k (blizzard-sense hag) *blizzard-turn*)
        0.0)))

(defmethod wind-slow ((hag rime-hag) actor)
  (if (and (< 0.5 (blizzard-strength hag))
           (not (eq hag actor))
           (hostile-p hag actor)
           (in-blizzard-p hag (body-feet actor)))
      *blizzard-slow*
      1.0))

;; It pushes round her the way it turns, as WIND-CARRY carries the snow: (-z, x) of the way out from
;; her. No grip on a floor gives to it; on ice it builds up and slides them round.
(defmethod wind-push ((hag rime-hag) actor)
  (let ((k (blizzard-strength hag)))
    (if (and (< 0.0 k) (not (typep actor 'rime-hag)))
        (let* ((feet (body-feet actor))
               (c (blizzard-centre hag))
               (rx (- (vx feet) (vx c)))
               (rz (- (vz feet) (vz c)))
               (r (sqrt (+ (* rx rx) (* rz rz)))))
          (if (and (< 0.3 r) (in-blizzard-p hag feet))
              (let ((a (/ (* k (blizzard-sense hag) (if (typep hag 'boss) *blizzard-boss-push* *blizzard-push*)) r)))
                (values (* a (- rz)) (* a rx)))
              (values 0.0 0.0)))
        (values 0.0 0.0))))

(defmethod wind-carry ((hag rime-hag) x y z speed dt)
  (let ((k (blizzard-strength hag)))
    (when (< 0.0 k)
      (let* ((c (blizzard-centre hag))
             (rx (- x (vx c)))
             (rz (- z (vz c)))
             (h (- y (vy c)))
             (r2 (+ (* rx rx) (* rz rz)))
             (reach (* *blizzard-flake-reach* (blizzard-radius hag))))
        (when (and (< -0.5 h (+ 0.5 *blizzard-height*)) (< r2 (* reach reach)))
          ;; Round her the way it turns projectiles, at the flake's speed: an exact turn about her
          ;; feet, so the flakes keep their circles.
          (let* ((r (max 0.4 (sqrt r2)))
                 (a (/ (* k (blizzard-sense hag) *blizzard-flake-speed* speed dt) r))
                 (ca (cos a)) (sa (sin a)))
            (values (- (- (* ca rx) (* sa rz)) rx)
                    (- (+ (* sa rx) (* ca rz)) rz)
                    T)))))))

(defun raise-blizzard (hag)
  (setf (blizzard hag) *blizzard-time*
        (blizzard-sense hag) (if (< (random 1.0) 0.5) 1.0 -1.0))
  (play-sound :gust-cast (location hag)))

(defun blizzard-up-p (hag)
  "True while HAG's blizzard's wind blows and its roar sounds."
  (and (find hag *winds*) T))

(defun light-blizzard (hag)
  "Set HAG's blizzard's wind blowing and its roar sounding (again after a load)."
  (setf (blizzard-sound hag) (start-loop :blizzard (blizzard-centre hag) 0.0))
  (add-wind hag))

(defun douse-blizzard (hag)
  "Still HAG's blizzard's wind and roar; its flakes fall out of it."
  (remove-wind hag)
  (setf (blizzard-sound hag) (stop-loop (blizzard-sound hag))))

(defun blow-snow (hag dt)
  "Throw up the flakes HAG's blizzard owes the pool for DT seconds, as many as it is strong, round
her, thinning out toward its edge."
  (when *spark-pool*
    (let* ((c (blizzard-centre hag))
           (radius (* *blizzard-flake-reach* (blizzard-radius hag)))
           (ramp (spark-ramp-index :snow))
           (rises (pool-rises *spark-pool*)))
      (incf (flake-debt hag) (* dt *blizzard-flakes* (blizzard-strength hag)))
      (loop while (<= 1.0 (flake-debt hag))
            do (decf (flake-debt hag))
               (let* ((r (* radius (expt (random 1.0) *blizzard-flake-spread*)))
                      (a (random (float (* 2 pi) 0f0)))
                      (x (+ (vx c) (* r (cos a))))
                      (y (+ (vy c) 0.1 (random *blizzard-height*)))
                      (z (+ (vz c) (* r (sin a)))))
                 (unless (solid-at x y z)
                   (let ((i (spawn-spark 7 ramp x y z 0.0 0.0 0.0 (range-random *blizzard-flake-life*)
                                         :chip (if (< (random 1.0) *blizzard-flake-chips*) 2 1)
                                         :ambient T)))
                     (when i
                       (setf (aref rises i) (range-random *blizzard-flake-speeds*))))))))))

(defun update-blizzard (hag dt)
  "Run DT seconds of HAG's blizzard: count it down (down to its fade at her death), keep it on her
feet, its curtains as tall and bright as it is strong, and its snow blowing."
  (let ((frozen (frozen-p)))
    (when (and (dead hag) (< *blizzard-fade* (blizzard hag)))
      (setf (blizzard hag) *blizzard-fade*))
    (unless frozen
      (setf (blizzard hag) (max 0.0 (- (blizzard hag) dt))))
    (cond ((and (< 0.0 (blizzard hag)) (container hag))
           (let ((feet (body-feet hag))
                 (c (blizzard-centre hag)))
             (setf (vx c) (vx feet) (vy c) (vy feet) (vz c) (vz feet))
             (unless (blizzard-up-p hag)
               (light-blizzard hag))
             (move-loop (blizzard-sound hag) c (* (blizzard-strength hag) *blizzard-volume*))
             (unless frozen
               (blow-snow hag dt))))
          ((blizzard-up-p hag)
           (douse-blizzard hag)))))

;;; The Winter Crone's icicles are a mesh: a field of faceted crystals, a tall core and smaller
;;; clusters round it out to its body's edge, each crystal a six-sided prism narrowing to an
;;; off-centre point. A handful of shapes are made once (ICICLE-MESHES) and staged with the scene by
;;; PRELOAD-HAG, since a mesh made mid-game is never loaded; each eruption takes one, turned at random.
;;; They wear the ice caves' ice, laid in world space a texel of the 64-a-metre grid at a time, lit by
;;; the lamps like a wall, with a faint cold glow and lighter edges where a face turns away.

(defparameter *icicle-mesh-count* 3 "How many shapes of icicle cluster there are.")
(defparameter *icicle-tint* (vec 1.3 1.45 1.7) "Its ice, times this.")
(defparameter *icicle-cracked-tint* (vec 1.15 1.27 1.45) "Below half its health: a little paler.")
(defparameter *icicle-crack-cell* 0.4
  "Metres across the pieces its cracks cut it into at half health; finer as it nears breaking.")
(defparameter *icicle-glow* 0.12 "Share of its texture it shows unlit, cold.")
(defparameter *icicle-rim* 0.45 "Light on the faces turning away from the eye, in four steps.")
(defparameter *icicle-glow-color* (vec 0.45 0.75 1.0))
(defparameter *icicle-shatter-time* 1.5
  "Seconds its crystals fly apart, tumbling and falling, before the last of them is gone.")
(defparameter *icicle-shatter-light* (vec 1.6 2.6 4.0) "The burst of light as it shatters, fading over that.")

(defvar *icicle-meshes* NIL
  "The icicles' meshes, shared: (SETF *ICICLE-MESHES* NIL) and a reset to see a change to their shapes.")

(defun tilt-point (p tilt lean yaw)
  "P (a list x y z) turned about X by TILT, about Z by LEAN, then about Y by YAW."
  (destructuring-bind (x y z) p
    (let* ((y1 (- (* y (cos tilt)) (* z (sin tilt)))) (z1 (+ (* y (sin tilt)) (* z (cos tilt))))
           (x2 (- (* x (cos lean)) (* y1 (sin lean)))) (y2 (+ (* x (sin lean)) (* y1 (cos lean)))))
      (list (+ (* x2 (cos yaw)) (* z1 (sin yaw))) y2 (- (* z1 (cos yaw)) (* x2 (sin yaw)))))))

(defun crystal-triangles (base radius len tip &key (sides 6) (tilt 0.0) (lean 0.0) (yaw 0.0) (taper 0.85))
  "The triangles (each three points, wound outward) of one crystal standing at BASE (x y z), a
SIDES-sided prism LEN long from 0.3 under the floor, narrowing by TAPER to its shoulders, then a point
TIP long a little off its middle; tilted by TILT and LEAN, then turned by YAW. Draws from *RANDOM-STATE*."
  (let* ((rs (loop repeat sides collect (* radius (+ 0.8 (random 0.4)))))
         (angles (loop for i below sides collect (+ (* i (/ (* 2 pi) sides)) (random 0.3))))
         (ring (lambda (y k) (loop for a in angles for r in rs collect (list (* k r (cos a)) y (* k r (sin a))))))
         (bottom (funcall ring -0.3 1.0))
         (shoulder (funcall ring len taper))
         (apex (list (* radius (- (random 0.6) 0.3)) (+ len tip) (* radius (- (random 0.6) 0.3))))
         (triangles ()))
    (flet ((place (p) (mapcar #'+ (tilt-point p tilt lean yaw) base)))
      (loop for i below sides
            for j = (mod (1+ i) sides)
            do (push (list (nth i bottom) (nth j shoulder) (nth j bottom)) triangles)
               (push (list (nth i bottom) (nth i shoulder) (nth j shoulder)) triangles)
               (push (list (nth i shoulder) apex (nth j shoulder)) triangles))
      (mapcar (lambda (tri) (mapcar #'place tri)) triangles))))

(defun crystal-cluster (cx cz scale)
  "The crystals (each a list of triangles) of a cluster at CX CZ: a tall core, six shorter ones
leaning out of it."
  (let ((s scale))
    (cons (crystal-triangles (list cx 0 cz) (* s 0.28) (* s 1.35) (* s 0.55) :tilt 0.06 :lean 0.05)
            (loop for i below 6
                  for a = (+ (* i (/ pi 3)) (random 0.5))
                  for r = (* s (+ 0.25 (random 0.2)))
                  collect (crystal-triangles (list (+ cx (* r (cos a))) 0 (+ cz (* r (sin a))))
                                            (* s (+ 0.15 (random 0.1))) (* s (+ 0.45 (random 0.55)))
                                            (* s (+ 0.25 (random 0.2)))
                                            :yaw (- (/ pi 2) a) :tilt (+ 0.25 (random 0.35)))))))

(defun icicle-field (seed)
  "The crystals of one shape of the icicles: a core cluster, six round it out to about 1.2 m and six
smaller ones between, so it reads as one mound with no gaps. SEED picks the shape."
  (let ((*random-state* (sb-ext:seed-random-state seed)))
    (let ((turn (random (* 2 pi))))
      (append (crystal-cluster 0.0 0.0 (+ 1.35 (random 0.1)))
              (loop for i below 12
                    for outer = (evenp i)
                    for a = (+ turn (* i (/ pi 6)) (random 0.25))
                    for r = (if outer (+ 1.0 (random 0.2)) (+ 0.72 (random 0.1)))
                    for s = (if outer (+ 0.55 (random 0.2)) (+ 0.45 (random 0.07)))
                    append (crystal-cluster (* r (cos a)) (* r (sin a)) s))))))

(defun crystals-vertex-array (crystals)
  "A vertex array of CRYSTALS (each a list of triangles): each corner its position and, in the
normal's place, its crystal's middle, which the shatter throws (the faces are lit flat from
screen-space derivatives, so no normal is needed)."
  (let* ((n (* 3 (loop for crystal in crystals sum (length crystal))))
         (data (make-array (* n 6) :element-type 'single-float))
         (faces (make-array n :element-type '(unsigned-byte 32)))
         (k 0) (f 0))
    (dolist (crystal crystals)
      (let* ((points (reduce #'append crystal))
             (middle (mapcar (lambda (x) (/ x (length points))) (reduce (lambda (a b) (mapcar #'+ a b)) points))))
        (dolist (p points)
          (dolist (x (append p middle))
            (setf (aref data k) (float x 0f0))
            (incf k))
          (setf (aref faces f) f)
          (incf f))))
    (make-vertex-array (make-instance 'mesh-data :vertex-data data :faces faces :vertex-form :triangles
                                                 :vertex-attributes '(location normal))
                       NIL)))

(defun icicle-meshes ()
  (or *icicle-meshes*
      (setf *icicle-meshes* (loop for seed from 1 to *icicle-mesh-count*
                                  collect (crystals-vertex-array (icicle-field (* 7 seed)))))))

(define-shader-entity icicle-mesh (lit-entity vertex-entity transformed-entity listener)
  ((owner :initarg :owner :initform NIL :reader mesh-owner :documentation "The ICICLES it draws.")
   (texture :initform (second (surface-textures :ice)) :reader mesh-texture)
   (shatter :initform NIL :accessor mesh-shatter :documentation "Seconds since it shattered, or NIL.")
   (flash-lamp :initform NIL :accessor shatter-lamp :documentation "The burst of light as it shatters."))
  (:documentation "The icicles' look: a field of ice crystals, following its ICICLES."))

(defmethod initialize-instance :after ((mesh icicle-mesh) &key vertex-array)
  (unless vertex-array
    (let ((meshes (icicle-meshes)))
      (setf (vertex-array mesh) (nth (random (length meshes)) meshes))))
  (!qfrom-angle (orientation mesh) +vy+ (random (float (* 2 pi) 0f0))))

(defmethod stage :after ((mesh icicle-mesh) (area staging-area))
  (stage (mesh-texture mesh) area))

(defmethod bind-textures :after ((mesh icicle-mesh))
  (bind (mesh-texture mesh) :texture0))

;; It bursts up out of the floor, the crystals growing from their feet.
(defun shatter-icicle-mesh (mesh)
  "Set MESH's crystals flying apart; it leaves once they are gone."
  (unless (mesh-shatter mesh)
    (setf (mesh-shatter mesh) 0.0
          (shatter-lamp mesh) (add-lamp (v+ (location mesh) (vec 0 1.2 0)) (vcopy *icicle-shatter-light*) 8.0))))

(defmethod leave :after ((mesh icicle-mesh) container)
  (declare (ignore container))
  (when (shatter-lamp mesh)
    (remove-lamp (shatter-lamp mesh))
    (setf (shatter-lamp mesh) NIL)))

(define-handler (icicle-mesh tick) (dt)
  (let ((owner (mesh-owner icicle-mesh))
        (shatter (mesh-shatter icicle-mesh)))
    (cond
      (shatter
       (unless (frozen-p)
         (incf (mesh-shatter icicle-mesh) dt))
       (let ((k (max 0.0 (- 1.0 (/ (mesh-shatter icicle-mesh) (* 0.6 *icicle-shatter-time*)))))
             (lamp (shatter-lamp icicle-mesh)))
         (when lamp
           (let ((c (color lamp)) (l *icicle-shatter-light*))
             (setf (vx c) (* k k (vx l)) (vy c) (* k k (vy l)) (vz c) (* k k (vz l))))))
       (when (and (< *icicle-shatter-time* (mesh-shatter icicle-mesh)) (container icicle-mesh))
         (leave icicle-mesh (container icicle-mesh))))
      (owner
      (let* ((k (min 1.0 (/ (icicle-age owner) *icicle-erupt-time*)))
             (up (- 1.0 (expt (- 1.0 k) 3)))
             (scale (scaling icicle-mesh)))
        (v<- (location icicle-mesh) (location owner))
        (setf (vx scale) (+ 0.6 (* 0.4 up)) (vy scale) (max 0.01 up) (vz scale) (+ 0.6 (* 0.4 up))))))))

(defmethod render :before ((mesh icicle-mesh) (program shader-program))
  (when (first-this-frame-p program)
    (set-fog-uniforms program)
    (setf (uniform program "light_snap") (float *wall-light-snap* 0f0)
          (uniform program "light_bands") (float *wall-light-bands* 0f0)
          (uniform program "ice_texture") 0
          (uniform program "texels_per_metre") (float *texels-per-metre* 0f0)
          (uniform program "glow_color") *icicle-glow-color*
          (uniform program "rim_strength") (float *icicle-rim* 0f0)))
  (let* ((owner (mesh-owner mesh))
         (shatter (mesh-shatter mesh))
         (cracked (and owner (< (health owner) (* 0.5 (max-health owner))))))
    (setf (uniform program "shatter") (float (or shatter -1.0) 0f0)
          (uniform program "shatter_time") (float *icicle-shatter-time* 0f0))
    (setf (uniform program "ice_tint") (if cracked *icicle-cracked-tint* *icicle-tint*)
          ;; 0 down to half its health, then up to 1 as it nears breaking.
          (uniform program "crack") (float (if cracked
                                               (max 0.0 (min 1.0 (- 1.0 (/ (health owner) (* 0.5 (max-health owner))))))
                                               -1.0)
                                           0f0)
          (uniform program "crack_cell") (float *icicle-crack-cell* 0f0)
          (uniform program "glow") (float (if cracked (* 0.4 *icicle-glow*) *icicle-glow*) 0f0)
          (uniform program "flash") (cond (shatter
                                           ;; A white flash as it bursts, fading.
                                           (vec4 0.85 0.95 1.0 (max 0.0 (- 0.8 (* 3.0 shatter)))))
                                          (owner (tint owner))
                                          (T (vec4 0 0 0 0))))))

;; Shattering, every crystal flies out from the middle and up, tumbling, falls to the floor and
;; shrinks away; its middle rides in the normal's place.
(define-class-shader (icicle-mesh :vertex-shader)
  "layout (location = TRIAL_V_LOCATION) in vec3 position;
layout (location = TRIAL_V_NORMAL) in vec3 crystal_middle;
uniform mat4 model_matrix;
uniform mat4 view_matrix;
uniform mat4 projection_matrix;
uniform float shatter;
uniform float shatter_time;
out vec3 v_world_position;
out vec3 v_view_position;

void main(){
  maybe_call_next_method();
  if(0.0 <= shatter){
    vec3 c = crystal_middle;
    vec3 h = fract(sin(vec3(dot(c, vec3(12.9898, 78.233, 37.719)), dot(c, vec3(39.346, 11.135, 83.155)),
                            dot(c, vec3(73.156, 52.235, 19.31)))) * 43758.5453);
    vec2 out_dir = length(c.xz) > 0.05 ? normalize(c.xz) : normalize(h.xy - 0.5);
    float t = shatter;
    // The outer crystals fly furthest; the core, big and in the middle, mostly topples.
    float out_k = clamp(length(c.xz) / 1.1, 0.25, 1.0);
    vec3 move = vec3(out_dir * (1.5 + 4.0 * h.x) * out_k, (1.5 + 3.5 * h.y) * out_k) * t;
    move.y -= 7.0 * t * t;
    move.y = max(move.y, 0.12 - c.y);
    vec3 axis = normalize(h - 0.5 + vec3(0.0, 0.001, 0.0));
    float angle = (2.0 + 7.0 * h.z) * t * mix(0.5, 1.0, out_k);
    vec3 d = position - c;
    d = d * cos(angle) + cross(axis, d) * sin(angle) + axis * dot(axis, d) * (1.0 - cos(angle));
    float k = 1.0 - smoothstep(0.55, 1.0, t / shatter_time);
    vec4 world_position = model_matrix * vec4(c + move + d * k, 1.0);
    vec4 view_position = view_matrix * world_position;
    gl_Position = projection_matrix * view_position;
    v_world_position = world_position.xyz;
    v_view_position = view_position.xyz;
  }
}")

(define-class-shader (icicle-mesh :fragment-shader)
  "in vec3 v_world_position;
in vec3 v_view_position;
uniform sampler2D ice_texture;
uniform float texels_per_metre;
uniform vec3 ice_tint;
uniform vec3 glow_color;
uniform float glow;
uniform float rim_strength;
uniform vec4 flash;
uniform float crack;
uniform float crack_cell;
uniform float shatter;
out vec4 color;

vec2 crack_hash(vec2 c){
  return fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5453);
}

// How near ST (metres on a face) lies to a crack: the distance to the nearest edge between the
// pieces of a Voronoi cut CELL metres across, and a hash of the edge's two pieces, to show some only.
vec2 crack_edge(vec2 st, float cell){
  vec2 g = st / cell;
  vec2 i0 = floor(g);
  vec2 m1 = vec2(0.0), m2 = vec2(0.0), c1 = vec2(0.0), c2 = vec2(0.0);
  float f1 = 1000.0, f2 = 1000.0;
  for(int x = -1; x <= 1; ++x) for(int y = -1; y <= 1; ++y){
    vec2 c = i0 + vec2(x, y);
    vec2 m = c + crack_hash(c);
    float e = dot(m - g, m - g);
    if(e < f1){ f2 = f1; m2 = m1; c2 = c1; f1 = e; m1 = m; c1 = c; }
    else if(e < f2){ f2 = e; m2 = m; c2 = c; }
  }
  // Distance to the bisector between the two nearest pieces' middles.
  vec2 dir = normalize(m2 - m1);
  float edge = abs(dot(g - 0.5 * (m1 + m2), dir)) * cell;
  return vec2(edge, crack_hash(c1 + c2 * 1.37).x);
}

void main(){
  // Flat faces, turned toward the eye.
  vec3 face = normalize(cross(dFdx(v_world_position), dFdy(v_world_position)));
  vec3 to_eye = camera_position - v_world_position;
  if(dot(face, to_eye) < 0.0) face = -face;
  vec3 n = abs(face);
  // The ice laid on whichever plane the face lies nearest, a texel of the grid at a time.
  vec2 st = (n.y > max(n.x, n.z)) ? v_world_position.xz : (n.x > n.z ? v_world_position.zy : v_world_position.xy);
  vec2 size = vec2(textureSize(ice_texture, 0));
  vec3 tex = texture(ice_texture, (floor(st * texels_per_metre) + 0.5) / size).rgb;
  float shade = n.y * n.y + n.x * n.x * 0.75 + n.z * n.z * 0.6;
  vec3 surface = tex * ice_tint * shade;
  vec3 light = band_light(light_at(snap_position(v_world_position), face, 1.0, v_world_position + face * 0.05));
  vec3 lamp = lamp_part(light);
  // A faint cold glow of its own, and lighter edges where a face turns away, in four steps.
  float rim = pow(1.0 - clamp(dot(face, normalize(to_eye)), 0.0, 1.0), 2.0);
  rim = floor(rim * 4.0) / 4.0;
  vec3 own = glow_color * tex * (glow + rim_strength * rim);
  // Below half its health, cracks: lines a texel wide on the grid, white where the light catches
  // them, a dark texel either side; more of them, and finer ones, as it nears breaking.
  if(0.0 <= crack){
    vec2 q = (floor(st * texels_per_metre) + 0.5) / texels_per_metre;
    float texel = 1.0 / texels_per_metre;
    vec2 a = crack_edge(q, crack_cell);
    vec2 b = crack_edge(q + 17.3, crack_cell * 0.5);
    float shown_a = step(a.y, 0.45 + 0.45 * crack);
    float shown_b = step(b.y, 0.6 * crack) * step(0.4, crack);
    float line = max(shown_a * step(a.x, 0.75 * texel), shown_b * step(b.x, 0.55 * texel));
    float near = max(shown_a * step(a.x, 1.75 * texel), shown_b * step(b.x, 1.4 * texel));
    float rim = near - line;
    // Only a shade off the ice round it: a lighter one along the crack, a darker one beside it.
    surface *= 1.0 - 0.35 * rim;
    own *= 1.0 - 0.35 * rim;
    surface = mix(surface, mix(surface * 2.6, vec3(0.65, 0.8, 1.0) * shade, 0.5), line);
    own = own * (1.0 + 1.4 * line) + glow_color * 0.12 * line;
  }
  color = vec4(fog_lit(surface * (light - lamp), surface * lamp + own, length(v_view_position)), 1.0);
  color.rgb = mix(color.rgb, flash.rgb, flash.a);
  color.rgb = nova_sweep(color.rgb, v_world_position, true);
}")

(defun preload-hag (scene)
  "Load what a rime hag throws mid-game: the frost look's flight and burst."
  (preload (make-instance 'fx-sprite :animation (find-fx-animation 'frost-flight)) scene)
  (preload (make-instance 'fx-sprite :animation (find-fx-animation 'frost-burst)) scene)
  ;; The Winter Crone's icicles, raised mid-fight: every shape of their mesh, its program and texture.
  (dolist (mesh (icicle-meshes))
    (preload (make-instance 'icicle-mesh :vertex-array mesh) scene)))

;;; The Winter Crone's signature (boss.lisp): icicles erupt from the floor where her target stood.
;;; Through a long wind-up her rime creeps over the spot and the Move omen's ring stands round it,
;;; so a player on ice can still get out; then a crown of ice spires bursts up, hurting and throwing
;;; out whoever is in it, no shield helping, and stands there a while: a wall between her and them,
;;; hurting whoever is thrown or slides against it. It can be broken: a maul's full blow, two or three
;;; of a sword's or spear's, two Fire Bolts (fire does it double). Her own shards and nova pass it by.

(defparameter *icicle-radius* 2.0 "Metres round the spot the icicles erupt over: their ring, and what they strike.")
(defparameter *icicle-body-radius* 1.5 "Metres the standing cluster's body reaches: what blocks and what touches.")
(defparameter *icicle-height* 2.4 "Metres the cluster stands, for hit tests: its core's tip is about 2.6.")
(defparameter *icicle-health* 32 "A maul's full blow, two or three of a sword's or spear's, two Fire Bolts.")
(defparameter *icicle-damage* '(14 20) "Their eruption's harm; no shield takes it.")
(defparameter *icicle-shove* '(9.0 3.0) "M/s the eruption throws out one at its middle, and one at its rim.")
(defparameter *icicle-lift* 2.0 "M/s up it throws them too.")
(defparameter *icicle-time* 12.0 "Seconds the cluster stands, then shatters.")
(defparameter *icicle-touch-damage* 6 "Harm of touching the cluster, thrown or slid against it.")
(defparameter *icicle-touch-shove* 3.0 "M/s a touch throws one off it.")
(defparameter *icicle-touch-gap* 0.75 "Seconds after a touch before the next can hurt.")
(defparameter *icicle-erupt-time* 0.3 "Seconds the cluster takes to burst up out of the floor.")
(defparameter *icicle-light* (vec 0.4 0.9 1.8) "Its cold lamp, a metre up in its middle.")
(defparameter *icicle-light-radius* 5.0)

(define-shader-entity icicles (creature)
  ((crone :initarg :crone :initform NIL :accessor crone :documentation "The Winter Crone that raised it.")
   (icicle-age :initform 0.0 :accessor icicle-age :documentation "Seconds since it erupted.")
   (touch-gap :initform 0.0 :accessor touch-gap)
   (icicle-lamp :initform NIL :accessor icicle-lamp)
   (icicle-mesh :initform NIL :accessor icicle-mesh :documentation "What draws it.")))

(define-monster icicles
  ;; Drawn as a mesh (ICICLE-MESH, below), never as its sprite: the turnaround is only its atlas.
  :sprites ("icicles" :height *icicle-height* :views (:front))
  :stats (max-health *icicle-health*
          pain-chance 0
          body-radius *icicle-body-radius*
          walk-speed 0.0
          wander-radius 0.0
          bleeds NIL
          death-blood 0)
  :sounds (:pain :shard-impact :death :glass-shatter))

(defmethod rooted-p ((icicles icicles)) T)
(defmethod wander ((icicles icicles)) (setf (idle-timer icicles) (wander-pause)))
(defmethod element-resistance ((icicles icicles) element)
  (case element (:fire -1.0) (:frost 1.0)))
(defmethod spares-p ((boss hag-boss) (target icicles)) T)
(defmethod saved-slots append ((icicles icicles))
  '(crone icicle-age touch-gap))

(defun crone-icicles (boss)
  "BOSS's standing icicles, or NIL."
  (find-if (lambda (c) (and (typep c 'icicles) (eq (crone c) boss) (not (dead c)))) *creatures*))

;; Its mesh draws it, not its sprite.
(defmethod render :around ((icicles icicles) (program shader-program)))

(define-handler (icicles tick :before) ()
  (let ((m (momentum icicles)))
    (setf (vx m) 0f0 (vy m) 0f0 (vz m) 0f0)))

(defun drop-icicle-look (icicles &key shatter)
  "Take ICICLES' mesh and lamp away; SHATTER sets the mesh flying apart instead, to go by itself."
  (let ((mesh (icicle-mesh icicles)))
    (when (and mesh (container mesh))
      (if shatter
          (shatter-icicle-mesh mesh)
          (unless (mesh-shatter mesh)
            (leave mesh (container mesh))))))
  (setf (icicle-mesh icicles) NIL)
  (when (icicle-lamp icicles)
    (remove-lamp (icicle-lamp icicles))
    (setf (icicle-lamp icicles) NIL)))

(define-handler (icicles tick :after) (dt)
  ;; Its mesh and lamp come with it, a load's too, even while the world is frozen.
  (when (and (not (dead icicles)) (container icicles))
    (unless (icicle-mesh icicles)
      (let ((mesh (make-instance 'icicle-mesh :owner icicles)))
        (enter mesh (container icicles))
        (setf (icicle-mesh icicles) mesh)))
    (unless (icicle-lamp icicles)
      (setf (icicle-lamp icicles) (add-lamp (v+ (location icicles) (vec 0 1.0 0)) (vcopy *icicle-light*)
                                            *icicle-light-radius*))))
  (unless (or (frozen-p) (dead icicles))
    (incf (icicle-age icicles) dt)
    (setf (touch-gap icicles) (max 0.0 (- (touch-gap icicles) dt)))
    (let ((crone (crone icicles)))
      (if (or (< *icicle-time* (icicle-age icicles)) (null crone) (dead crone) (null (container crone)))
          (burn icicles (health icicles))
          (touch-icicles icicles crone)))))

(defun touch-icicles (icicles crone)
  "Hurt the player touching ICICLES, at most once each *ICICLE-TOUCH-GAP*."
  (let ((player *player*))
    (when (and player (< 0 (health player)) (<= (touch-gap icicles) 0.0)
               (<= *icicle-erupt-time* (icicle-age icicles)))
      (let* ((at (location icicles))
             (feet (feet player))
             (reach (+ (body-radius icicles) *player-radius* 0.15)))
        (when (and (< (+ (expt (- (vx feet) (vx at)) 2) (expt (- (vz feet) (vz at)) 2)) (* reach reach))
                   (< -0.5 (- (vy feet) (vy at)) 1.5))
          (setf (touch-gap icicles) *icicle-touch-gap*)
          (hurt-player player *icicle-touch-damage* (vcopy at) :shove *icicle-touch-shove*
                                                                 :unblockable T :by crone)
          (when (hoarfrost-p crone)
            (add-chill player *icicle-touch-chill*)))))))

(defmethod creature-died :after ((icicles icicles) by)
  (declare (ignore by))
  ;; Shattered: its crystals blast apart (the mesh), with a burst of light, frost bursts, chips and
  ;; glints all through where it stood, and a crash.
  (let ((at (location icicles)))
    (dolist (rise '(0.4 1.2 2.0))
      (let ((p (v+ at (vec 0 rise 0))))
        (spray-sparks p NIL 40 :kind :grit :ramp :snow-chips :speed '(3.0 9.0))
        (spray-sparks p NIL 25 :kind :spark :ramp :glass-blue :speed '(5.0 12.0))))
    (loop for (dx dy dz) in '((0 1.2 0) (0.8 0.6 0.3) (-0.6 0.7 0.6) (0.2 0.8 -0.8) (-0.5 1.8 -0.3))
          do (spawn-fx 'frost-burst (v+ at (vec dx dy dz)) (container icicles)))
    (play-sound :freeze at)
    (kick-camera-from at 0.45 12.0))
  (drop-icicle-look icicles :shatter T))

(defmethod leave :after ((icicles icicles) container)
  (declare (ignore container))
  (drop-icicle-look icicles))

(defun erupt-icicles (boss)
  "The icicles burst up at BOSS's POWER-POINT: everyone in their ring but her is hurt and thrown out
from the middle, harder the nearer it; the cluster stands there after."
  (let* ((at (vcopy (power-point boss)))
         (container (container boss))
         (reach *icicle-radius*)
         (icicles (make-instance 'icicles :location (vcopy at) :summoned T :crone boss)))
    (spawn-creature icicles container)
    (flet ((shove-at (distance radius)
             (let ((k (max 0.0 (min 1.0 (- 1.0 (/ distance radius))))))
               (+ (second *icicle-shove*) (* k (- (first *icicle-shove*) (second *icicle-shove*)))))))
      (let ((player *player*))
        (when (and player (< 0 (health player)))
          (let* ((feet (feet player))
                 (d (sqrt (+ (expt (- (vx feet) (vx at)) 2) (expt (- (vz feet) (vz at)) 2))))
                 (radius (+ reach *player-radius*)))
            (when (and (< d radius) (< -0.6 (- (vy feet) (vy at)) 2.0))
              (hurt-player player (roll *icicle-damage*) (vec (vx at) (vy feet) (vz at))
                           :shove (shove-at d radius) :lift *icicle-lift* :unblockable T :by boss)
              (when (hoarfrost-p boss)
                (add-chill player *icicle-chill*))))))
      (loop for c across *creatures*
            do (unless (or (eq c boss) (eq c icicles) (dead c) (typep c 'icicles))
                 (let* ((feet (body-feet c))
                        (d (sqrt (+ (expt (- (vx feet) (vx at)) 2) (expt (- (vz feet) (vz at)) 2))))
                        (radius (+ reach (body-radius c))))
                   (when (and (< d radius) (< -0.6 (- (vy feet) (vy at)) 2.0))
                     (hurt c (roll *icicle-damage*) :from at :by boss)
                     (push-creature c (v- feet at) (shove-at d radius)))))))
    (let ((up (v+ at (vec 0 0.3 0))))
      (spray-sparks up NIL 50 :kind :grit :ramp :snow-chips :speed '(3.0 8.0))
      (spray-sparks up NIL 30 :kind :spark :ramp :glass-blue :speed '(4.0 10.0)))
    (play-sound :freeze at)
    (play-sound :glass-shatter at)
    (kick-camera-from at 0.6 14.0)))

(define-boss-power :icicles
  :label "Icicles" :cooldown 11.0 :frame-times '(0.3 1.5 0.25 0.4) :pause 0.8 :omen :move
  :deny '(:flyer :rooted)
  :usable (lambda (boss)
            (and (boss-sees-target-p boss 14.0) (on-a-floor-p (hunt-target boss)) (not (crone-icicles boss))))
  :start (lambda (boss)
           (v<- (power-point boss) (floor-under (body-feet (hunt-target boss))))
           ;; Her rime creeps over the spot through the wind-up: it is ice by the time they erupt.
           (lay-frost-patch (vcopy (power-point boss)) (container boss) :radius *icicle-radius*
                                                                       :time (+ 3.0 *icicle-time*) :caster boss)
           (start-power-attack boss :icicles)
           T)
  :release #'erupt-icicles)

(defparameter *icicle-mark-colors*
  (list (vec 0.45 0.8 1.0) (vec 0.7 0.92 1.0) (vec 0.3 0.6 1.0) (vec 0.15 0.3 0.7) (vec 0.85 0.95 1.0))
  "The colours of the ring round where the icicles will erupt, as *GRAVE-AURORA-COLORS*: ice blues.")
(defparameter *icicle-mark-height* 1.6 "Metres the ring's curtain rises, so it shows over the rime.")

(defmethod power-mark ((boss hag-boss) (name (eql :icicles)))
  (list :point *icicle-radius* :colors *icicle-mark-colors* :height *icicle-mark-height*))
