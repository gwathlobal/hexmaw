(in-package #:hexmaw)

;;; What the effects the spellforge offers do (*EFFECT-KINDS*, spells.lisp), and the
;;; statuses they leave. A status is what an effect with a duration leaves on an actor
;;; (the AFFLICTED mixin, creature.lisp): damage or healing a second, a slow, a ward. An
;;; actor has at most one of each kind; a second keeps the stronger magnitude and the
;;; longer time. Statuses tick in the actor's own tick (UPDATE-STATUSES), changing their
;;; slots in place, since that runs every frame.
;;;
;;; Elements: fire is plain damage; frost also chills (a short slow); shock also staggers
;;; more (its pain bonus). A creature may resist an element (*ELEMENT-RESISTANCES*).

(defparameter *status-tick* 0.5 "Seconds between the blows of damage or healing over time.")
(defparameter *frost-chill* 20 "Percent a frost hit slows what it strikes, for *FROST-CHILL-TIME*.")
(defparameter *frost-chill-time* 2.0)
(defparameter *shock-pain-bonus* 20 "Percent a shock hit adds to the pain roll.")
(defparameter *drain-share* 0.5 "Fraction of the health a drain takes that its caster gets.")
(defparameter *slowest* 0.4 "The least fraction of its speed a slow leaves anything.")
(defparameter *element-tints*
  '(:fire (1.0 0.45 0.1) :frost (0.45 0.75 1.0) :shock (0.85 0.7 1.0) :arcane (0.8 0.4 1.0))
  "Colour a creature takes on while a status of that element is on it.")
(defparameter *status-tint* 0.3 "How strongly a status tints a creature, at most.")

(defclass status ()
  ((kind :initarg :kind :reader status-kind :documentation ":DAMAGE, :HEAL, :SLOW or :WARD.")
   (element :initarg :element :initform NIL :accessor status-element)
   (magnitude :initarg :magnitude :accessor status-magnitude
              :documentation "Damage or health a second, percent slower, or ward points left.")
   (left :initarg :left :accessor status-left :documentation "Seconds left.")
   (duration :initarg :duration :initform NIL :accessor status-duration
             :documentation "Seconds it lasts from when it was last put on or renewed, for the
HUD's time bar (status-icons.lisp); NIL until set, when LEFT stands in.")
   (timer :initarg :timer :initform 0.0 :accessor status-timer
          :documentation "Seconds to its next blow, for damage or healing over time.")
   (owed :initarg :owed :initform 0.0 :accessor status-owed
         :documentation "The part of a point of damage or healing not yet dealt.")
   (caster :initarg :caster :initform NIL :accessor status-caster
           :documentation "Who put it on: the death screen's killer, a drain's beneficiary.")
   (origin :initarg :origin :initform NIL :accessor status-origin
           :documentation "What put it on, as a boss fight's log calls it (fight-log.lisp), or NIL.")))

(defun status-of (actor kind)
  (find kind (statuses actor) :key #'status-kind))

(defun afflict (actor kind magnitude duration &key element caster)
  "Put a status of KIND on ACTOR for DURATION seconds, or strengthen the one it has."
  (let ((status (status-of actor kind))
        (duration (float duration 0f0)))
    (cond (status
           ;; Renewed for longer than it has left: its time bar fills again.
           (when (< (status-left status) duration)
             (setf (status-left status) duration
                   (status-duration status) duration))
           (setf (status-magnitude status) (max (status-magnitude status) magnitude))
           (when element
             (setf (status-element status) element))
           (when caster
             (setf (status-caster status) caster
                   (status-origin status) (source-label *damage-source*))))
          (T
           (push (make-instance 'status :kind kind :magnitude magnitude :left duration :duration duration
                                        :element element :caster caster
                                        :origin (source-label *damage-source*))
                 (statuses actor))))))

(defgeneric status-blow (actor kind amount status)
  (:documentation "Deal AMOUNT, a whole number, of STATUS's damage or healing to ACTOR."))

(defun update-statuses (actor dt)
  "Run ACTOR's statuses for DT seconds: deal what is due, and drop the spent ones."
  (let ((spent NIL))
    (dolist (status (statuses actor))
      (decf (status-left status) dt)
      (when (member (status-kind status) '(:damage :heal))
        (decf (status-timer status) dt)
        (when (<= (status-timer status) 0)
          (incf (status-timer status) *status-tick*)
          (let* ((amount (+ (status-owed status) (* (status-magnitude status) *status-tick*)))
                 (whole (floor amount)))
            (setf (status-owed status) (- amount whole))
            (when (< 0 whole)
              (status-blow actor (status-kind status) whole status)))))
      (when (<= (status-left status) 0)
        (setf spent T)))
    (when spent
      (setf (statuses actor) (delete-if (lambda (status) (<= (status-left status) 0)) (statuses actor))))))

(defun slow-factor (actor)
  "Fraction of its speed ACTOR's slow and the winds it is in (WIND-SLOW) leave it, 1 with none."
  (let ((slow (status-of actor :slow))
        (wind (wind-slow-factor actor)))
    (if (or slow (< wind 1.0))
        (max *slowest* (* wind (if slow (- 1.0 (/ (status-magnitude slow) 100.0)) 1.0)))
        1.0)))

(defun absorb-ward (actor amount)
  "The part of AMOUNT damage that gets past ACTOR's ward, which loses the rest."
  (let ((ward (status-of actor :ward)))
    (if (and ward (< 0 amount))
        (let ((taken (min amount (status-magnitude ward))))
          (when (typep actor 'player)
            (flare-veil :ward))
          (decf (status-magnitude ward) taken)
          (when (<= (status-magnitude ward) 0)
            (setf (status-left ward) 0.0))
          (- amount taken))
        amount)))

(defun status-tint (creature tint)
  "Tint CREATURE toward the element of a slow on it (a frost chill), if its hit flash is weaker.
Damage over time shows as its aura (STATUS-AURA) instead: a tint drowned a burning creature's flames."
  (let ((status (status-of creature :slow)))
    (when status
      (let ((rgb (getf *element-tints* (or (status-element status) :arcane)))
            (k (* *status-tint* (+ 0.75 (* 0.25 (sin (* 6.0 (status-left status))))))))
        (when (and rgb (< (vw tint) k))
          (setf (vx tint) (first rgb) (vy tint) (second rgb) (vz tint) (third rgb)
                (vw tint) k))))))

(defgeneric element-resistance (target element)
  (:documentation "The share of ELEMENT's damage TARGET resists (negative: it takes more), or NIL:
its template's :RESISTS, or a kind's own that the forge doesn't list (the Winter Crone's icicles).")
  (:method (target element)
    (let ((template (and (typep target 'creature) (creature-template target))))
      (and template (getf (monster-resists template) element)))))

(defun resisted (target element amount)
  "AMOUNT of ELEMENT's damage, less what TARGET resists of it."
  (let ((fraction (element-resistance target element)))
    (if fraction (max 1 (round (* amount (- 1 fraction)))) amount)))

(defmethod status-blow ((creature creature) (kind (eql :damage)) amount status)
  (let ((*damage-source* (status-origin status)))
    (burn creature (resisted creature (status-element status) amount) :by (status-caster status))))

(defmethod status-blow ((creature creature) (kind (eql :heal)) amount status)
  (setf (health creature) (min (max-health creature) (+ (health creature) amount))))

(defmethod status-blow ((player player) (kind (eql :damage)) amount status)
  (let ((*damage-source* (status-origin status)))
    (hurt-player player amount (feet player) :shove NIL :by (status-caster status))))

(defmethod status-blow ((player player) (kind (eql :heal)) amount status)
  (flare-veil :heal)
  (setf (health player) (min (max-health player) (+ (health player) amount))))

;;; Bursts (BURST-SPELL, spells.lisp).

(defun burst-reaches-p (point radius body)
  "True if the ball RADIUS metres round POINT reaches BODY's upright cylinder (BODY-FEET,
BODY-RADIUS, BODY-HEIGHT) with nothing solid on the line to the nearest point of its middle."
  (let* ((feet (body-feet body))
         (top (+ (vy feet) (body-height body)))
         (across (sqrt (+ (expt (- (vx feet) (vx point)) 2) (expt (- (vz feet) (vz point)) 2))))
         (out (max 0.0 (- across (body-radius body))))
         (up (max 0.0 (- (vy feet) (vy point)) (- (vy point) top))))
    (and (< (+ (* out out) (* up up)) (* radius radius))
         ;; Its middle at the burst's height, or as near as it comes, off the floor under it.
         (clear-line-p point (vec (vx feet)
                                  (max (+ (vy feet) 0.1) (min (- top 0.1) (vy point)))
                                  (vz feet))))))

(defun burst-victims (point radius caster)
  "The live bodies the ball RADIUS metres round POINT reaches with nothing solid between, but
CASTER and those CASTER spares."
  (let ((victims ()))
    (loop for c across *creatures*
          when (and (not (dead c)) (not (eq c caster))
                    (not (and caster (spares-p caster c)))
                    (burst-reaches-p point radius c))
            do (push c victims))
    (when (and *player* (not (eq caster *player*)) (burst-reaches-p point radius *player*))
      (push *player* victims))
    victims))

;;; Effects.

(defun element-rider (target element)
  "What ELEMENT does besides its damage to TARGET."
  (when (eq element :frost)
    (afflict target :slow *frost-chill* *frost-chill-time* :element :frost)))

(defmethod apply-effect ((kind (eql :damage)) effect (target creature) source)
  (let ((element (effect-element effect))
        (amount (roll (effect-magnitude effect))))
    (if (< 0 (effect-duration effect))
        (afflict target :damage amount (effect-duration effect) :element element :caster (caster source))
        ;; Blood sprays away from where it struck from.
        (let ((full (full-overcharge-p (spell source)))
              (boss (typep target 'boss)))
          (hurt target (resisted target element amount)
                :from (effect-origin source)
                :pain-bonus (+ (spell-pain-bonus (spell source)) (if (eq element :shock) *shock-pain-bonus* 0)
                               (if (and full boss) *overcharge-pain-bonus* 0))
                :force-pain (and full (not boss))
                :stagger (and full *overcharge-stagger*)
                :by (caster source))))
    (element-rider target element)))

;; A creature's spell, hitting the player: the shove goes the way its source pushes.
(defmethod apply-effect ((kind (eql :damage)) effect (target player) source)
  (let ((element (effect-element effect))
        (amount (roll (effect-magnitude effect))))
    (if (< 0 (effect-duration effect))
        (afflict target :damage amount (effect-duration effect) :element element :caster (caster source))
        (hurt-player target amount (effect-origin source)
                     :shove (effect-shove source) :blockable T :block-cost (effect-block-cost source)
                     :unblockable (effect-unblockable-p source) :by (caster source)))
    (element-rider target element)))

(defmethod apply-effect ((kind (eql :heal)) effect (target player) source)
  (let ((amount (roll (effect-magnitude effect))))
    (cond ((< 0 (effect-duration effect))
           (afflict target :heal amount (effect-duration effect) :caster target)
           (flash-resource target :health))
          (T
           (restore-resource target :health amount)))))

(defmethod apply-effect ((kind (eql :heal)) effect (target creature) source)
  (setf (health target) (min (max-health target) (+ (health target) (roll (effect-magnitude effect))))))

(defmethod apply-effect ((kind (eql :slow)) effect (target afflicted) source)
  (unless (and (typep target 'creature) (dead target))
    (afflict target :slow (roll (effect-magnitude effect)) (max 1 (effect-duration effect))
             :caster (caster source))))

(defmethod apply-effect ((kind (eql :absorb)) effect target source)
  ;; Nothing lands: holding the spell is what swallows projectiles (ABSORBS-P).
  NIL)

(defmethod apply-effect ((kind (eql :ward)) effect (target player) source)
  (afflict target :ward (roll (effect-magnitude effect)) (max 1 (effect-duration effect)))
  (flash-resource target :ward))

(defgeneric drain-share (caster)
  (:documentation "Fraction of the health a drain CASTER casts takes that it gets back.")
  (:method (caster) *drain-share*))

(defgeneric heal-caster (caster amount)
  (:documentation "CASTER gets AMOUNT health back from a drain (a bloodroot's roots, its Bloom).")
  (:method (caster amount) NIL))

(defmethod heal-caster ((caster creature) amount)
  (when (and (not (dead caster)) (< 0 amount))
    (setf (health caster) (min (max-health caster) (+ (health caster) amount)))))

(defun drained-gain (caster lost)
  "The health CASTER gets back from a drain that took LOST."
  (round (* (drain-share caster) (max 0 lost))))

;; What the caster gets is a share of what the target lost: a dormant boss struck, or a blow
;; at a corpse, gives nothing.
(defmethod apply-effect ((kind (eql :drain)) effect (target creature) source)
  (unless (dead target)
    (let* ((before (max 0 (health target)))
           (amount (resisted target :drain (roll (effect-magnitude effect))))
           (caster (caster source)))
      (hurt target amount :from (effect-origin source) :pain-bonus (spell-pain-bonus (spell source))
                          :by caster)
      (let ((gain (drained-gain caster (- before (max 0 (health target))))))
        (cond ((and (typep caster 'player) (< 0 gain))
               (restore-resource caster :health gain))
              (caster (heal-caster caster gain)))))))

;; A creature's drain (a bloodroot's Bloom) on the player: what the shield, a ward or a
;; blessing takes off isn't drained.
(defmethod apply-effect ((kind (eql :drain)) effect (target player) source)
  (let ((before (health target))
        (caster (caster source)))
    (hurt-player target (roll (effect-magnitude effect)) (effect-origin source)
                 :shove NIL :unblockable (effect-unblockable-p source) :by caster)
    (heal-caster caster (drained-gain caster (- before (max 0 (health target)))))))

;;; Absorb: held on themself (HOLD-CHANNEL, player.lisp), it swallows the hostile projectiles that
;;; carry damage and reach the player from within *BLOCK-ARC* of their view, as a raised shield
;;; would take them, for its magnitude's percent of their power in mana: the creatures' cinders and
;;; skulls, a boss's volley, and the player's own spells a shield sent back, which give back that
;;; share of the mana they cost, so a free spell returned gives none. A rift or a gust, which carry
;;; no damage, still strike.

(defun absorb-share (spell)
  "The share of a projectile's power the Absorb SPELL turns to mana: its top magnitude's percent."
  (let ((effect (find :absorb (spell-effects spell) :key #'effect-kind)))
    (if effect (/ (second (effect-magnitude effect)) 100.0) 0.0)))

(defmethod absorbs-p ((player player) (projectile spell-projectile))
  (let ((absorb (channel player))
        (spell (spell projectile)))
    (and absorb (absorb-spell-p absorb)
         (find :damage (spell-effects spell) :key #'effect-kind)
         (facing-point-p player (v- (location projectile) (projectile-velocity projectile)) *block-arc*)
         ;; With too little stamina to pay for the mana, it strikes.
         (<= (absorb-stamina player projectile) (stamina player)))))

(defun absorb-stamina (player projectile)
  "The stamina taking PROJECTILE costs PLAYER's Absorb: *ABSORB-TAKE-STAMINA* a point of its mana."
  (* *absorb-take-stamina* (absorb-mana player projectile)))

(defun absorb-mana (player projectile)
  "The mana PLAYER's Absorb turns PROJECTILE into."
  (let ((spell (spell projectile)))
    (* (absorb-share (channel player))
       (if (eq (launcher projectile) player) (spell-cost spell) (spell-power spell)))))

(defgeneric note-absorbed (launcher projectile)
  (:documentation "LAUNCHER's PROJECTILE was swallowed by the player's Absorb: the acolyte counts
them toward its firestorm (acolyte.lisp).")
  (:method (launcher projectile) NIL))

(defmethod absorb-projectile ((player player) (projectile spell-projectile))
  (let ((mana (absorb-mana player projectile)))
    (note-absorbed (launcher projectile) projectile)
    (pay player :stamina (absorb-stamina player projectile))
    (when (< 0 mana)
      (setf (mana player) (min (max-mana player) (+ (mana player) mana))))
    (flash-resource player :absorb)
    (play-sound :absorb-take)
    (despawn projectile)))

;;; Auras: damage over time shows on a creature as its element on it (a STATUS-AURA, one per
;;; creature, in its STATUS-AURA slot): wisps of flame, snowflakes or crackling arcs, looping over
;;; and round its body while the status lasts, with a lamp for fire and shock; healing over time
;;; as green pluses rising off it (no creature heals itself so yet), in a slot of its own
;;; (HEAL-AURA), so a creature under both shows both.
;;; It is an effect sprite, fullbright and camera-facing, standing at the middle of the body and
;;; pulled toward the camera so it draws in front of the billboard. The creature's tick spawns
;;; and ends it (UPDATE-STATUS-AURA); a save leaves it out, and it comes back from the status.
;;; Strips: data/sprites/status, generated sheets (CLAUDE.md, "Monster sprites").

(define-fx-animation burn-aura "sprites/status/burn" :fps 10 :loop T)
(define-fx-animation frost-aura "sprites/status/frost" :fps 8 :loop T)
(define-fx-animation shock-aura "sprites/status/shock" :fps 14 :loop T)
(define-fx-animation regen-aura "sprites/status/regen" :fps 8 :loop T)

(defparameter *status-auras*
  '((:fire burn-aura 1.25 (1.6 0.75 0.3) 3.5 0.3)
    (:frost frost-aura 1.15 NIL 0 0)
    (:shock shock-aura 0.85 (0.9 0.9 1.4) 2.5 0.6)
    (:heal regen-aura 1.15 (0.2 0.55 0.18) 2.0 0.0))
  "(KEY ANIMATION SIZE LAMP-COLOR LAMP-RADIUS FLICKER) for each aura, keyed by a damage status's
element or :HEAL for healing over time (AURA-KEY): SIZE the height it covers against its creature's
SPRITE-HEIGHT (more than about 1, so flames and flakes dance round its outline: a red imp swallowed
flames on it), in copies of the strip at *AURA-TEXELS-PER-METRE* (AURA-COPIES), and its lamp, NIL
for none.")
(defparameter *aura-rise* 0.45 "Where the aura's middle stands, up its creature's height.")
(defparameter *aura-pull* 0.35 "Metres the aura stands toward the camera from its creature's middle.")
(defparameter *heal-aura-pull* 0.3
  "The same for healing over time's: a little behind damage's, so the two never flicker where
they overlap.")

(defparameter *aura-texels-per-metre* 64.0
  "Art pixels per metre an aura's pieces are drawn at, the monsters' density. A body the aura's
SIZE makes taller than one strip at that density gets more copies of it, up the body, rather than
one stretched copy, whose pixels would stand out against the creature's.")
(defparameter *aura-stretch-limit* 1.25
  "How far one copy may be scaled up or down from that density to fit the body.")
(defparameter *aura-sway* 0.12 "Copies sit this share of their width to either side, in turn.")

(define-shader-entity status-aura (fx-sprite)
  ((host :initarg :host :reader aura-host :documentation "The creature it burns on.")
   (element :initarg :element :reader aura-element)
   (size :initarg :size :initform 1.0 :reader aura-size)
   (part :initarg :part :initform 0 :reader aura-part :documentation "Which copy, from the bottom.")
   (parts :initarg :parts :initform 1 :reader aura-parts)
   (lead :initarg :lead :initform NIL :reader aura-lead
         :documentation "The first copy, which has the lamp; NIL on the first copy itself.")))

(defun aura-entry (element)
  (or (assoc element *status-auras*) (assoc :fire *status-auras*)))

(defun aura-strip-height (animation)
  "Metres one copy of ANIMATION stands at *AURA-TEXELS-PER-METRE*."
  (/ (getf (animation-atlas animation) :cell-height) *aura-texels-per-metre*))

(defun aura-copies (animation height)
  "How many copies of ANIMATION make an aura HEIGHT metres tall."
  (max 1 (round height (aura-strip-height animation))))

(defun spawn-status-aura (creature element)
  "Enter CREATURE's aura for ELEMENT, its copies up the body, and return the first copy."
  (destructuring-bind (name size color radius flicker) (rest (aura-entry element))
    (let* ((animation (find-fx-animation name))
           (parts (aura-copies animation (* size (sprite-height creature))))
           (lead NIL))
      (dotimes (part parts lead)
        (let ((aura (make-instance 'status-aura :animation animation :host creature
                                                :element element :size size :part part :parts parts
                                                :lead lead :location (vcopy (location creature)))))
          ;; The copies play out of step, so they don't flicker as one.
          (setf (age aura) (* part 0.37))
          (enter aura (container creature))
          (unless lead
            (setf lead aura)
            (when color
              (add-lamp (location aura) (apply #'vec color) radius :flicker flicker :source aura))))))))

(defun aura-key (creature kind)
  "The aura CREATURE's status of KIND calls for: a damage over time's element, or :HEAL for
healing over time; NIL with no such status, or dead."
  (unless (dead creature)
    (let ((status (status-of creature kind)))
      (when (and status (< 0.0 (status-left status)))
        (if (eq kind :damage) (or (status-element status) :fire) :heal)))))

(defun sync-aura (creature aura wanted)
  "AURA, CREATURE's aura in one slot, made to show WANTED (an aura key, or NIL for none): ended
when it shows another or a reset took it from the scene, and spawned when there is none. The
aura the slot should hold now."
  (when (and aura (or (null (container aura)) (not (eq wanted (aura-element aura)))))
    (despawn aura)
    (setf aura NIL))
  (if (and wanted (null aura) (container creature))
      (spawn-status-aura creature wanted)
      aura))

(defun update-status-aura (creature)
  "Give CREATURE the auras its statuses call for while it lives, damage over time's and
healing over time's each in its own slot, and end each once its status or the creature is gone."
  (setf (status-aura creature) (sync-aura creature (status-aura creature) (aura-key creature :damage))
        (heal-aura creature) (sync-aura creature (heal-aura creature) (aura-key creature :heal))))

;; After FX-SPRITE's tick: stand on the host and face the camera, the copies spread up its body.
(define-handler (status-aura tick :after) ()
  (let ((host (aura-host status-aura))
        (lead (aura-lead status-aura))
        (camera (camera (scene +main+))))
    (if (or (dead host) (null (container host)) (and lead (null (container lead))))
        (despawn status-aura)
        (let* ((at (location host))
               (loc (location status-aura))
               (height (float (sprite-height host) 0f0))
               (span (* (aura-size status-aura) height))
               (parts (aura-parts status-aura))
               (part (aura-part status-aura))
               (strip (float (aura-strip-height (sprite-animation status-aura)) 0f0))
               (h (max (/ strip *aura-stretch-limit*) (min (* strip *aura-stretch-limit*) (/ span parts))))
               (atlas (animation-atlas (sprite-animation status-aura)))
               (w (* h (/ (getf atlas :cell-width) (float (getf atlas :cell-height) 0f0))))
               (scale (scaling status-aura)))
          (setf (vx loc) (vx at)
                (vy loc) (+ (vy at) (* *aura-rise* height) (* span (- (/ (+ part 0.5) parts) 0.5)))
                (vz loc) (vz at)
                (vx scale) w
                (vy scale) h)
          (when camera
            (let* ((eye (location camera))
                   (dx (- (vx eye) (vx loc)))
                   (dy (- (vy eye) (vy loc)))
                   (dz (- (vz eye) (vz loc)))
                   (d (sqrt (+ (* dx dx) (* dy dy) (* dz dz))))
                   (flat (sqrt (+ (* dx dx) (* dz dz)))))
              (when (and (< 1 parts) (< 0.01 flat))
                ;; Copies after the first sit to one side and the other, across the view.
                (let ((side (* (if (evenp part) -1 1) (if (= part 0) 0 1) *aura-sway* w (/ flat))))
                  (incf (vx loc) (* side dz))
                  (decf (vz loc) (* side dx))))
              (when (< 0.01 d)
                (let ((k (/ (min (if (eq :heal (aura-element status-aura)) *heal-aura-pull* *aura-pull*)
                                 (* 0.5 d))
                            d)))
                  (incf (vx loc) (* k dx))
                  (incf (vy loc) (* k dy))
                  (incf (vz loc) (* k dz))))))))))

(defun preload-status-auras (scene)
  "Load every aura's strip: they are spawned mid-game."
  (loop for (nil name) in *status-auras*
        do (preload (make-instance 'status-aura :animation (find-fx-animation name)) scene)))
