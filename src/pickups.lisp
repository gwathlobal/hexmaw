(in-package #:hexmaw)

;;; Pickups: things hovering in the level that the player takes by touching them. Herbs give
;;; health back at once and a shard mana; at full, one stays where it is. A potion goes into the
;;; inventory (inventory.lisp) instead, to be drunk later, unless there's no room for it.
;;; The blocks say where one may go (`pickup` in a blueprint, *PICKUP-SPOTS*), and each
;;; generated level puts as many in those spots as its monsters call for (PLACE-PICKUPS).
;;; A taken pickup stays in the scene, undrawn, so a reset only has to clear the flag.

;; The strips' cell heights, at the monsters' 64 px per metre.
(define-fx-animation pickup-herbs "sprites/pickups/herbs" :fps 5 :loop T :size (/ 32 64.0))
(define-fx-animation pickup-health-potion "sprites/pickups/flask" :fps 5 :loop T :size (/ 38 64.0))
(define-fx-animation pickup-shard "sprites/pickups/shard" :fps 5 :loop T :size (/ 28 64.0))
;; A glittering heap of arcane dust (art/pickups/dust-2.png, art/prompts/pickup-dust.txt).
(define-fx-animation pickup-dust "sprites/pickups/dust" :fps 5 :loop T :size (/ 14 64.0))
(define-fx-animation pickup-mana-potion "sprites/pickups/mana-potion" :fps 5 :loop T :size (/ 38 64.0))
(define-fx-animation pickup-gold "sprites/pickups/gold" :fps 4 :loop T :size (/ 14 64.0))
;; The Scroll of Tornado (tools/draw_loot.py) and the wildfire flask (art/wildfire/, flask.lisp).
(define-fx-animation pickup-scroll "sprites/pickups/loot-scroll" :fps 4 :loop T :size (/ 16 64.0))
(define-fx-animation pickup-wildfire-flask "sprites/pickups/wildfire-flask" :fps 8 :loop T :size (/ 38 64.0))
;; Glyphs (tools/draw_glyphs.py): each teaches an effect for the spellforge (forge.lisp).
(define-fx-animation glyph-frost "sprites/pickups/glyph-frost" :fps 4 :loop T :size (/ 30 64.0))
(define-fx-animation glyph-shock "sprites/pickups/glyph-shock" :fps 4 :loop T :size (/ 30 64.0))
(define-fx-animation glyph-slow "sprites/pickups/glyph-slow" :fps 4 :loop T :size (/ 30 64.0))
(define-fx-animation glyph-drain "sprites/pickups/glyph-drain" :fps 4 :loop T :size (/ 30 64.0))
(define-fx-animation glyph-ward "sprites/pickups/glyph-ward" :fps 4 :loop T :size (/ 30 64.0))
(define-fx-animation glyph-area "sprites/pickups/glyph-area" :fps 4 :loop T :size (/ 30 64.0))

(defparameter *pickup-kinds*
  '((:herbs :animation pickup-herbs :resource :health :amount 15 :sound :pickup-herbs)
    (:health-potion :animation pickup-health-potion :item :health-potion :resource :health :amount 40
     :sound :pickup-potion)
    (:shard :animation pickup-shard :resource :mana :amount 28 :sound :pickup-shard)
    (:mana-potion :animation pickup-mana-potion :item :mana-potion :resource :mana :amount 50
     :sound :pickup-potion)
    (:gold :animation pickup-gold :item :gold :count T :resource :gold :amount 12 :sound :pickup-shard)
    (:glyph-frost :animation glyph-frost :teaches :frost :name "Frost" :about "frost damage, which chills"
     :sound :pickup-shard)
    (:glyph-shock :animation glyph-shock :teaches :shock :name "Shock" :about "shock damage, which staggers"
     :sound :pickup-shard)
    (:glyph-slow :animation glyph-slow :teaches :slow :name "Slow" :about "slowing what it strikes"
     :sound :pickup-shard)
    (:glyph-drain :animation glyph-drain :teaches :drain :name "Drain" :about "taking health for your own"
     :sound :pickup-shard)
    (:glyph-ward :animation glyph-ward :teaches :ward :name "Ward" :about "a ward that takes blows for you"
     :sound :pickup-shard)
    (:glyph-area :animation glyph-area :teaches :area :name "Area" :about "bursting over an area"
     :sound :pickup-shard)
    (:dust :animation pickup-dust :item :dust :count T :resource :dust :sound :pickup-shard)
    (:relic :animation pickup-relic :item :relic :sound :pickup-shard)
    (:offering :animation pickup-offering :item :offering :sound :pickup-shard)
    (:ledger :animation pickup-ledger :item :ledger :sound :pickup-shard)
    (:contraband :animation pickup-contraband :item :contraband :sound :pickup-shard)
    (:letter :animation pickup-letter :item :letter :sound :pickup-shard)
    ;; A faction's waystone cache (FACTION-CACHE): its sprite is its faction's.
    (:cache :sound :pickup-potion)
    ;; Consumables for the quickslot (flask.lisp): a found scroll pickup holds two.
    (:tornado-scroll :animation pickup-scroll :item :tornado-scroll :count T :amount 2 :resource :scrolls
     :sound :pickup-shard)
    (:wildfire-flask :animation pickup-wildfire-flask :item :wildfire-flask :count T :amount 1 :resource :flasks
     :sound :pickup-potion)
    ;; A found weapon or rune (loot.lisp): its sprite is its stack's (LOOT-ANIMATION).
    (:loot-weapon :sound :pickup-shard)
    (:loot-rune :sound :pickup-shard))
  "What each kind of pickup restores, and how much, at once or as the :ITEM it gives (keep :AMOUNT
the item's, *ITEM-KINDS*: a level's budget counts it), or, a glyph, the effect it :TEACHES; and
the :SOUND of taking it. A kind with :COUNT gives what its pile holds (PICKUP-COUNT) instead:
:AMOUNT, if it has one, is a pile's size when nothing says otherwise.")

(defparameter *glyphs-per-level* 2 "Glyphs on each level of a run: three levels teach all six.")

(defparameter *pickup-hover* 0.15 "Metres from the floor to the bottom of a pickup.")
(defparameter *pickup-bob* 0.04 "Metres a pickup bobs up and down from its height.")
(defparameter *pickup-bob-rate* 2.5 "Radians per second of the bob.")
(defparameter *pickup-reach* 0.9 "Metres across from the player's centre at which a pickup is touched.")
(defparameter *pickup-below* 0.4
  "How far under the floor a pickup stands on the player's feet may be and still touch it: a
step's height, so one on a 0.8 m sarcophagus takes a jump.")
(defparameter *pickup-above* 0.8
  "How far over that floor the player's feet may be: the top of the pickup, about.")

(defparameter *health-per-monster-health* 0.09
  "Health a generated level's pickups restore, per point of its monsters' health (MONSTER-HEALTH):
by their health, not their number, so an imp pack is paid for as imps, not ogres.")
(defparameter *mana-per-monster-health* 0.18
  "Mana a generated level's pickups restore, per point of its monsters' health. More than health:
it is all the spells have.")
(defparameter *pickup-potion-every* 3 "Every so many pickups of a resource, one is a potion, on a reward spot if one is free.")
(defparameter *pile-spots* 3
  "Spots the health and mana pickups leave free for gold and arcane dust, which come after them:
one pile of gold and two of dust, each growing to hold its whole budget. Without them half of a
run's first levels had neither.")
(defparameter *sacked-town-loot* '(:health-potion :gold :mana-potion :gold)
  "What a sacked town leaves on its own spots (PLACE-SETTLEMENT-PICKUPS), in turn while they last.")
(defparameter *pickup-room-weight* 2 "How much likelier a spot in a room is than one in a corridor.")
(defparameter *gold-per-monster* 6
  "Gold a generated level's gold pickups hold, per monster in it, at the first depth (GOLD-SCALE).
Placed after the health and mana, on the spots they leave.")
(defparameter *kill-gold-default* 5
  "Coin a kill drops straight into the bag, at the first depth (GOLD-SCALE), whose template gives
none (DEFINE-MONSTER's :GOLD, or its :BOSS's, monster.lisp).")
(defparameter *gold-depth-step* 0.3 "How much more gold each depth past the first is worth.")

(defun gold-scale (&optional (depth *run-depth*))
  "How much a coin count at the first depth is worth at DEPTH."
  (+ 1.0 (* *gold-depth-step* (1- depth))))

(defun gold-coins (count &optional (depth *run-depth*))
  "COUNT coins at the first depth, as many as they are worth at DEPTH."
  (max 1 (round (* count (gold-scale depth)))))

(defun monster-p (creature)
  "True if CREATURE counts as one of the level's monsters: built with it, not raised in play,
and not one of the settlement's townsfolk."
  (and (not (summoned creature)) (not (townsfolk-p creature))))

(defun monster-health ()
  "The health of the level's monsters (MONSTER-P) as built, all together: elites' and the boss's
as raised. What its health and mana pickups answer."
  (loop for creature across *creatures*
        when (monster-p creature) sum (max-health creature)))

(defvar *built-monster-health* NIL
  "The monster health the level's pickups were budgeted by, which a save keeps so that a monster's
health can change without moving them.")

(defparameter *jump-reach* 1.0 "Metres above a floor the player can jump to get onto: a reward spot's limit.")

(defun pickup-property (kind key)
  (getf (rest (or (assoc kind *pickup-kinds*) (error "No pickup kind ~s." kind))) key))

(defvar *pickups* (make-array 0 :adjustable T :fill-pointer T)
  "Every pickup in the level, taken or not, in the order they were placed: a save names the
taken ones by their place here. BUILD-LEVEL empties it. Past *BUILT-PICKUPS* are those
dropped in play (DROP-LOOT).")

(defvar *built-pickups* 0
  "How many of *PICKUPS* the level was built with; the rest were dropped in play, by thieving
imps (imp.lisp), and a save keeps them apart.")

(define-shader-entity pickup (upright-fx)
  ((kind :initarg :kind :reader pickup-kind)
   (count :initarg :count :initform 1 :reader pickup-count
          :documentation "How many of its :ITEM it gives, for a kind with :COUNT (dust's pile).")
   (ground :initarg :ground :reader pickup-ground :documentation "Height of the floor it stands on.")
   (taken :initform NIL :accessor taken)))

(defun add-pickup (container kind x y z &key (phase 0.0) (count (or (pickup-property kind :amount) 1)))
  "A pickup of KIND standing on the floor at X Y Z. PHASE is seconds into its glint and bob,
COUNT how many of its item (or, gold, coins) it gives."
  (let* ((animation (find-fx-animation (pickup-property kind :animation)))
         (pickup (make-instance 'pickup :animation animation :kind kind :ground (float y 0f0) :count count
                                        :location (vec x (+ y *pickup-hover* (* 0.5 (animation-size animation))) z))))
    (setf (age pickup) phase)
    (vector-push-extend pickup *pickups*)
    (enter pickup container)
    pickup))

(defgeneric collect-pickup (pickup player)
  (:documentation "Give PICKUP to PLAYER. True if it was used up, NIL if it stays where it is."))

(defun flash-resource (player resource)
  "Flash the view in RESOURCE's colour (RESTORE-FLASH, hud.lisp)."
  (setf (restore-flash player) *restore-flash-time*
        (restored player) resource))

(defun give-gold (player amount)
  "Put AMOUNT coin in PLAYER's bag, flash the view and say so. How many went in (GIVE-ITEM)."
  (let ((given (give-item player :gold amount)))
    (when (< 0 given)
      (flash-resource player :gold)
      (note-pickup :gold given))
    given))

(defun restore-resource (player resource amount)
  "Give PLAYER AMOUNT of RESOURCE, :HEALTH or :MANA, and flash the view. NIL if it was full."
  (when (ecase resource
          (:health (when (< (health player) (max-health player))
                     (setf (health player) (min (max-health player) (+ (health player) amount)))))
          (:mana (when (< (mana player) (max-mana player))
                   (setf (mana player) (min (max-mana player) (+ (mana player) amount))))))
    (flash-resource player resource)
    T))

(defmethod collect-pickup ((pickup pickup) player)
  (let* ((kind (pickup-kind pickup))
         (resource (pickup-property kind :resource))
         (item (pickup-property kind :item))
         (teaches (pickup-property kind :teaches)))
    (cond (teaches (learn-glyph player kind))
          (item
           (let* ((count (if (pickup-property kind :count) (pickup-count pickup) 1))
                  (given (give-item player item count)))
             (when (< 0 given)
               (when (pickup-property kind :count)
                 (note-pickup item given)
                 ;; What the bag had no room for stays: a new pile of the rest, where this one lay.
                 (when (< given count)
                   (let ((at (location pickup)))
                     (drop-loot (container pickup) kind (vx at) (pickup-ground pickup) (vz at) (- count given)))))
               (flash-resource player resource)
               T)))
          (T (restore-resource player resource (if (pickup-property kind :count)
                                                   (pickup-count pickup)
                                                   (pickup-property kind :amount)))))))

(defun learn-glyph (player kind)
  "Teach PLAYER the effect glyph KIND teaches. NIL, and it stays where it is, if they know it."
  (let ((effect (pickup-property kind :teaches)))
    (unless (member effect (known-effects player))
      (setf (known-effects player) (append (known-effects player) (list effect)))
      (flash-resource player :glyph)
      (show-message (format NIL "Glyph of ~a: ~a. Forge it at an altar."
                            (pickup-property kind :name) (pickup-property kind :about)))
      T)))

(defgeneric taken-by-touch-p (pickup)
  (:documentation "True if PICKUP is taken by walking into it; a faction's cache is taken with E.")
  (:method (pickup) (declare (ignore pickup)) T))

(defun touching-pickup-p (pickup player)
  (let* ((feet (feet player))
         (at (location pickup))
         (dx (- (vx at) (vx feet)))
         (dz (- (vz at) (vz feet)))
         (dy (- (vy feet) (pickup-ground pickup))))
    (and (< (+ (* dx dx) (* dz dz)) (* *pickup-reach* *pickup-reach*))
         (< (- *pickup-below*) dy *pickup-above*))))

(define-handler (pickup tick :after) ()
  (unless (or (taken pickup) (frozen-p))
    (setf (vy (location pickup))
          (+ (pickup-ground pickup) *pickup-hover* (* 0.5 (animation-size (sprite-animation pickup)))
             (* *pickup-bob* (sin (* *pickup-bob-rate* (age pickup))))))
    (when (and *player* (< 0 (health *player*)) (taken-by-touch-p pickup) (touching-pickup-p pickup *player*)
               (collect-pickup pickup *player*))
      (play-sound (pickup-property (pickup-kind pickup) :sound))
      (setf (taken pickup) T))))

(defmethod render :around ((pickup pickup) (program shader-program))
  (unless (taken pickup)
    (call-next-method)))

(defun restore-pickups ()
  "Every pickup back in its place, for a new run, and those dropped in play gone."
  (loop for i from *built-pickups* below (length *pickups*)
        do (despawn (aref *pickups* i)))
  (setf (fill-pointer *pickups*) (min *built-pickups* (length *pickups*)))
  (loop for pickup across *pickups* do (setf (taken pickup) NIL)))

(defun taken-pickup-indices ()
  (loop for pickup across *pickups*
        for i from 0 below *built-pickups*
        when (taken pickup) collect i))

(defun dropped-pickups ()
  "The pickups dropped in play and not taken again, as a save keeps them: kind and place."
  (loop for i from *built-pickups* below (length *pickups*)
        for pickup = (aref *pickups* i)
        unless (taken pickup)
          collect (let ((at (location pickup)))
                    (list (pickup-kind pickup) (vx at) (pickup-ground pickup) (vz at) (pickup-count pickup)))))

(defun restore-dropped-pickups (container drops)
  ;; An older save's drops have no count.
  (loop for (kind x y z count) in drops
        do (drop-loot container kind x y z count)))

;;; Loot: what a thieving imp (imp.lisp) carries off, held over its head, and drops where it
;;; dies. The pickup it took stays taken; what it drops is a new one.

(defparameter *stealable-kinds* '(:herbs :health-potion :shard :mana-potion :wildfire-flask :tornado-scroll)
  "The pickups an imp takes off the floor, and the kinds it can carry: what heals or restores
mana, and the consumables (flask.lisp). Gold and dust come in piles, weapons and runes with what
they hold. Taken off the floor, a scroll pickup's pair goes with it; stolen from the bag, one.")

(defun item-pickup-kind (item)
  "The kind of pickup that gives ITEM, an item kind (*ITEM-KINDS*)."
  (or (first (find item *pickup-kinds* :key (lambda (entry) (getf (rest entry) :item))))
      item))

(defun loose-pickup-near (point range)
  "The nearest pickup not taken within RANGE metres of POINT, on its storey, or NIL."
  (let ((best NIL) (best-d (* range range)))
    (loop for pickup across *pickups*
          for at = (location pickup)
          for d = (+ (expt (- (vx at) (vx point)) 2) (expt (- (vz at) (vz point)) 2))
          when (and (not (taken pickup)) (< d best-d)
                    (member (pickup-kind pickup) *stealable-kinds*)
                    (< (abs (- (pickup-ground pickup) (vy point))) 1.5))
            do (setf best pickup best-d d))
    best))

(defun drop-loot (container kind x y z &optional count)
  "Drop a pickup of KIND on the floor at X Y Z, past those the level was built with: COUNT of
its item for a pile (gold, dust), else as many as it gives."
  (if count
      (add-pickup container kind x y z :count count)
      (add-pickup container kind x y z)))

(defparameter *loot-lift* 0.05 "Metres over its carrier's head that loot is held.")
(defparameter *loot-scale* 0.6 "Size loot is drawn at, against the pickup's: held up, it looks nearer.")

(define-shader-entity carried-loot (upright-fx)
  ((carrier :initarg :carrier :reader carrier)))

(defmethod initialize-instance :after ((loot carried-loot) &key)
  (let ((scale (scaling loot)))
    (setf (vx scale) (* (vx scale) *loot-scale*)
          (vy scale) (* (vy scale) *loot-scale*))))

(defun add-carried-loot (carrier kind)
  "Show a pickup of KIND held over CARRIER's head until it no longer carries it."
  (let ((loot (make-instance 'carried-loot :animation (find-fx-animation (pickup-property kind :animation))
                                           :carrier carrier :location (vcopy (location carrier)))))
    (enter loot (container carrier))
    loot))

(define-handler (carried-loot tick :after) ()
  (let ((carrier (carrier carried-loot)))
    (if (or (dead carrier) (null (stolen carrier)) (null (container carrier)))
        (despawn carried-loot)
        (let ((loc (location carrier))
              (at (location carried-loot)))
          (setf (vx at) (vx loc)
                (vy at) (+ (vy loc) (sprite-height carrier) *loot-lift* (* 0.5 (vy (scaling carried-loot))))
                (vz at) (vz loc))))))

(defun dropped-kinds ()
  "Every kind of pickup that can appear in play (DROP-LOOT), not only as a level is built: what imps
carry off and drop, the glyph an elemental foe teaches (DROP-TAUGHT-GLYPH), and kill gold the bag
has no room for."
  (remove-duplicates (append *stealable-kinds* (glyph-kinds) (list :gold)) :from-end T))

(defun preload-pickups (scene)
  "Load the sprite of every kind DROPPED-KINDS gives up front: a level that placed none of one has
it nowhere else, and a pickup drawn with a texture never loaded fails every frame and freezes the
picture. Imps carry the stealable ones, so those are loaded carried too."
  (dolist (kind (dropped-kinds))
    (let ((animation (find-fx-animation (pickup-property kind :animation))))
      (preload (make-instance 'pickup :animation animation :kind kind :ground 0.0) scene)
      (when (member kind *stealable-kinds*)
        (preload (make-instance 'carried-loot :animation animation :carrier NIL) scene)))))

(defun take-pickups-at (indices)
  (dolist (i indices)
    (when (< i (length *pickups*))
      (setf (taken (aref *pickups* i)) T))))

;;; Altars: where the spellforge (forge.lisp) is used. A blueprint's `altar` marks the top of
;;; the stone it stands on (*LEVEL-ALTARS*, blocks.lisp); a sigil hangs over it, turning, with a
;;; lamp, so it shows across a room. Here, beside the pickups, since RESET-RUN (menu.lisp) keeps
;;; it as it keeps them.

(define-fx-animation altar-sigil "sprites/pickups/altar-sigil" :fps 6 :loop T :size 0.75)

(defparameter *altar-sigil-lift* 0.8 "Metres over the altar's top the middle of its sigil hangs.")
(defparameter *altar-light-color* (vec 1.1 0.6 1.6))
(defparameter *altar-light-radius* 5.0)

(define-shader-entity altar-sigil (upright-fx) ())

(defmethod render :around ((sigil altar-sigil) (program shader-program))
  ;; Hidden while the spellforge is used: it hung in the middle of the view behind the panel, and
  ;; the forging burns its rune onto the altar's top beneath it.
  (unless (member *game-state* '(:forge :forging))
    (call-next-method)))

(defun add-altar (container top)
  "An altar whose top is point TOP: noted in *LEVEL-ALTARS*, with its sigil and lamp."
  (vector-push-extend (vcopy top) *level-altars*)
  (let ((sigil (make-instance 'altar-sigil :animation (find-fx-animation 'altar-sigil)
                                           :location (vec (vx top) (+ (vy top) *altar-sigil-lift*) (vz top)))))
    (enter sigil container)
    (add-lamp (location sigil) *altar-light-color* *altar-light-radius* :flicker 0.15 :altar T)
    sigil))

;;; Where they go.

(defun spot-reached-p (spot seen)
  "True if the player, who can walk to the cells SEEN (NAV-REACHED), can get to SPOT. A floor
spot's own cell must be one of them. A reward spot's may instead be up to *JUMP-REACH* above
one of them, within 2 m across: a jump onto what it stands on."
  (let* ((p (getf spot :position))
         (r *player-radius*) (h *player-height*)
         (y (+ (vy p) 0.1)))
    (or (multiple-value-bind (i j k) (nav-nearest-fitting (vec (vx p) y (vz p)) r h :search 1 :reach 0.5)
          (and i (= 1 (sbit seen (nav-index i j k)))))
        (and (eq :reward (getf spot :tier))
             (multiple-value-bind (ci cj) (nav-cell (vx p) (vz p))
               (and ci
                    (loop for i from (- ci 4) to (+ ci 4)
                          thereis (loop for j from (- cj 4) to (+ cj 4)
                                        thereis (loop for k from 0 below (nav-layers *nav-grid*)
                                                      thereis (and (nav-fits-p i j k r h)
                                                                   (<= (- (vy p) *jump-reach*) (nav-floor i j k) (vy p))
                                                                   (= 1 (sbit seen (nav-index i j k)))))))))))))

(defun pick-spot (spots tiers used random &key fresh)
  "One of SPOTS at random, of the first of TIERS with any in a block not in USED, a room's
*PICKUP-ROOM-WEIGHT* times as likely as a corridor's; failing those, unless FRESH, of the first
with any at all. NIL if there are none."
  (flet ((pick (candidates)
           (flet ((weight (spot)
                    (if (member :room (block-tags (map-block-name (getf spot :block))))
                        *pickup-room-weight*
                        1)))
             (let ((roll (random (reduce #'+ candidates :key #'weight) random)))
               (dolist (spot candidates)
                 (decf roll (weight spot))
                 (when (< roll 0) (return spot)))))))
    (flet ((try (keep)
             (dolist (tier tiers)
               (let ((candidates (remove-if-not (lambda (spot) (and (eq tier (getf spot :tier)) (funcall keep spot)))
                                                spots)))
                 (when candidates (return (pick candidates)))))))
      (or (try (lambda (spot) (not (member (getf spot :block) used))))
          (and (not fresh) (try (constantly T)))))))

(defun scatter-pickups (container &key (reserve 0) budget-health)
  "Fill a generated level's spots until its pickups restore what its monsters call for (or
BUDGET-HEALTH of them, a loaded level's as it was built), but
leave RESERVE of them free, for what can't be had anywhere else (the glyphs, the relic). Drawn
from a random state of their own, so the level and its monsters don't change."
  (let* ((random (sb-ext:seed-random-state *last-level-seed*))
         (*nav-hazards* :swim)
         (seen (multiple-value-bind (i j k) (nav-nearest-fitting *spawn-point* *player-radius* *player-height*)
                 (and i (nav-reached i j k *player-radius* *player-height* *step-height*))))
         ;; The player starts full, so nothing goes in the first room.
         (start (map-block-at (vx *spawn-point*) (+ (vy *spawn-point*) 0.1) (vz *spawn-point*)))
         (spots (when seen
                  (loop for spot across *pickup-spots*
                        when (and (not (eq start (getf spot :block))) (spot-reached-p spot seen))
                          collect spot)))
         (monsters (count-if #'monster-p *creatures*))
         (strength (setf *built-monster-health* (or budget-health (monster-health))))
         (health-owed (* strength *health-per-monster-health*))
         (mana-owed (* strength *mana-per-monster-health*))
         (health-count 0) (mana-count 0)
         (used ()))
    (flet ((place (health-p)
             ;; True if there was somewhere to put it.
             (let* ((potion (= (1- *pickup-potion-every*)
                               (mod (if health-p health-count mana-count) *pickup-potion-every*)))
                    ;; A reward spot, but never at the cost of a block with two while another has none.
                    (spot (and (< reserve (length spots))
                               (or (and potion (pick-spot spots '(:reward) used random :fresh T))
                                   (pick-spot spots '(:floor :reward) used random)))))
               (when spot
                 (let ((kind (if health-p
                                 (if potion :health-potion :herbs)
                                 (if potion :mana-potion :shard)))
                       (p (getf spot :position)))
                   (add-pickup container kind (vx p) (vy p) (vz p) :phase (random 10.0 random))
                   (setf spots (remove spot spots))
                   (push (getf spot :block) used)
                   (if health-p
                       (progn (incf health-count) (decf health-owed (pickup-property kind :amount)))
                       (progn (incf mana-count) (decf mana-owed (pickup-property kind :amount)))))
                 T))))
      ;; Whichever resource still owes the larger part of its budget goes next.
      (loop while (or (< 0 health-owed) (< 0 mana-owed))
            while (place (< (/ mana-owed (max 1e-6 *mana-per-monster-health*))
                            (/ health-owed (max 1e-6 *health-per-monster-health*))))))
    (v:info :hexmaw "~d pickups for ~d monsters of ~d health: ~d health, ~d mana~@[, ~d health and ~d mana short~]."
            (length *pickups*) monsters strength health-count mana-count
            (when (or (< 0 health-owed) (< 0 mana-owed)) (max 0 (round health-owed)))
            (max 0 (round mana-owed)))))

(defun fill-pickup-spots (container)
  "A pickup on every spot, alternating health and mana, and a cache on every cache room's pedestal,
to look them over in the gallery."
  (loop for spot across *pickup-spots*
        for p = (getf spot :position)
        for health-p = T then (not health-p)
        do (add-pickup container
                       (if (eq :reward (getf spot :tier))
                           (if health-p :health-potion :mana-potion)
                           (if health-p :herbs :shard))
                       (vx p) (vy p) (vz p)))
  ;; And its faction's cache on each cache room's pedestal (encounters.lisp).
  (loop for spot across *cache-spots*
        for faction = (cache-spot-faction spot)
        when faction
          do (add-faction-cache container faction (shiftf (first spot) NIL))))

(defun glyph-kinds ()
  (loop for (kind . properties) in *pickup-kinds*
        when (getf properties :teaches) collect kind))

(defun run-glyphs (depth)
  "The glyphs level DEPTH of the run has: the run's glyphs, shuffled by its seed alone (never by
what the player knows, so a load builds the same level), *GLYPHS-PER-LEVEL* to a level."
  (let* ((random (sb-ext:seed-random-state (logxor (or *run-seed* 0) #x61F)))
         (kinds (coerce (glyph-kinds) 'vector)))
    ;; Fisher-Yates.
    (loop for i from (1- (length kinds)) downto 1
          do (rotatef (aref kinds i) (aref kinds (random (1+ i) random))))
    (let ((start (* *glyphs-per-level* (1- depth))))
      (coerce (subseq kinds (min start (length kinds)) (min (+ start *glyphs-per-level*) (length kinds)))
              'list))))

(defun free-pickup-spots ()
  "The pickup spots the player can reach, outside the start block, that no pickup took yet, and
the blocks that have one."
  (let* ((*nav-hazards* :swim)
         (seen (multiple-value-bind (i j k) (nav-nearest-fitting *spawn-point* *player-radius* *player-height*)
                 (and i (nav-reached i j k *player-radius* *player-height* *step-height*))))
         (start (map-block-at (vx *spawn-point*) (+ (vy *spawn-point*) 0.1) (vz *spawn-point*)))
         (taken-at (loop for pickup across *pickups* collect (location pickup)))
         (spots (when seen
                  (loop for spot across *pickup-spots*
                        for p = (getf spot :position)
                        when (and (not (eq start (getf spot :block)))
                                  (notany (lambda (at) (and (< (abs (- (vx at) (vx p))) 0.01)
                                                            (< (abs (- (vz at) (vz p))) 0.01)))
                                          taken-at)
                                  (spot-reached-p spot seen))
                          collect spot)))
         (used (loop for spot across *pickup-spots*
                     for p = (getf spot :position)
                     when (some (lambda (at) (and (< (abs (- (vx at) (vx p))) 0.01)
                                                  (< (abs (- (vz at) (vz p))) 0.01)))
                                taken-at)
                       collect (getf spot :block))))
    (values spots used)))

(defparameter *gold-spot-share* 0.5 "The most of the free spots gold may take, leaving the rest to dust.")
(defparameter *gold-pile* '(10 30) "Least and most coins in one pile, at the first depth, while spots are plenty.")

(defun place-gold (container)
  "Scatter the level's gold (*GOLD-PER-MONSTER* a monster) in piles of *GOLD-PILE* on spots no
pickup or glyph took, a floor spot first, but no more than *GOLD-SPOT-SHARE* of them: arcane dust
(PLACE-DUST) comes after, its piles growing to fill what is left. Gold's grow too, where its share
of the spots is too few for the whole budget. From a random state of its own, so nothing placed
before it moves."
  (multiple-value-bind (spots used) (free-pickup-spots)
    (let ((random (sb-ext:seed-random-state (logxor *last-level-seed* #x601D)))
          (left (* *gold-per-monster* (count-if #'monster-p *creatures*)))
          ;; One at least, while dust still gets one: a level whose other pickups left two
          ;; spots had no gold at all.
          (room (if (< 1 (length spots)) (max 1 (floor (* *gold-spot-share* (length spots)))) 0)))
      (loop while (and (< 0 left) (< 0 room))
            do (let ((spot (pick-spot spots '(:floor :reward) used random)))
                 (unless spot (return))
                 ;; The budget is coins at the first depth; the pile holds them at this one.
                 (let ((p (getf spot :position))
                       (count (destructuring-bind (low high) *gold-pile*
                                (min left (max (+ low (random (1+ (- high low)) random))
                                               (ceiling left room))))))
                   (add-pickup container :gold (vx p) (vy p) (vz p) :phase (random 10.0 random)
                                                         :count (gold-coins count))
                   (decf left count)
                   (decf room)
                   (setf spots (remove spot spots))
                   (push (getf spot :block) used))))
      (when (< 0 left)
        (v:warn :hexmaw "No spot for ~d of the level's gold." left)))))

(defun place-glyphs (container)
  "Put the level's glyphs on spots no pickup took, a reward spot first, in blocks with no
pickup if there are any. After SCATTER-PICKUPS and from a random state of their own, so the
other pickups and their places in *PICKUPS* (a save's taken ones) don't change."
  (multiple-value-bind (spots used) (free-pickup-spots)
   (let ((random (sb-ext:seed-random-state (logxor *last-level-seed* #x5EED))))
    (dolist (kind (run-glyphs *run-depth*))
      (let ((spot (pick-spot spots '(:reward :floor) used random)))
        (if spot
            (let ((p (getf spot :position)))
              (add-pickup container kind (vx p) (vy p) (vz p) :phase (random 10.0 random))
              (setf spots (remove spot spots))
              (push (getf spot :block) used))
            (v:warn :hexmaw "No spot for the glyph ~(~a~)." kind)))))))

(defparameter *dust-per-monster* 2 "Arcane dust a level holds for each of its monsters.")
(defparameter *dust-pile* (quote (8 20)) "Least and most dust in one pile, while spots are plenty.")

(defun place-dust (container)
  "Scatter the level's arcane dust (*DUST-PER-MONSTER*) in piles of *DUST-PILE* on spots no
pickup or glyph took, a floor spot first. Last, from a random state of its own, so nothing
placed before it moves: a save's taken pickups name their places."
  (multiple-value-bind (spots used) (free-pickup-spots)
    (let ((random (sb-ext:seed-random-state (logxor *last-level-seed* #xD057)))
          (left (* *dust-per-monster* (count-if #'monster-p *creatures*))))
      (destructuring-bind (low high) *dust-pile*
        (loop while (< 0 left)
              do (let ((spot (pick-spot spots '(:floor :reward) used random)))
                   (unless spot (return))
                   ;; Where few spots are left, a pile takes its share of what's owed: spots run
                   ;; out after the other pickups and the glyphs, and a level got 16 of its 70.
                   (let ((p (getf spot :position))
                         (count (min left (max (+ low (random (1+ (- high low)) random))
                                               (ceiling left (length spots))))))
                     (add-pickup container :dust (vx p) (vy p) (vz p) :phase (random 10.0 random) :count count)
                     (decf left count)
                     (setf spots (remove spot spots))
                     (push (getf spot :block) used)))))
      (when (< 0 left)
        (v:warn :hexmaw "No spot for ~d of the level's arcane dust." left)))))

(defun place-pickups (container &key guards budget-health)
  "Put the level's pickups in. Last in BUILD-LEVEL: it asks the nav grid who can reach what.
GUARDS are the stranded ogres, each of which gets a hoard (PLACE-HOARDS, loot.lisp).
BUDGET-HEALTH is the monster health to budget by, if not the level's own (SCATTER-PICKUPS)."
  (case *level*
    ;; The settlement's relic before the glyphs, which would take its wing's last spots.
    ;; Leaving spots for the glyphs, which no other level has, the loot, the settlement's relic
    ;; and a sacked town's loot (the settlement's small wing ran out of spots and lost a glyph
    ;; for the run), and for gold and dust.
    (:generated (scatter-pickups container :budget-health budget-health
                                           :reserve (+ (length (run-glyphs *run-depth*)) (loot-count)
                                                       ;; The relic and the Company's contraband.
                                                       (if *settlement* 2 0)
                                                       (if (and *settlement* (eq (built-condition *settlement*) :sacked))
                                                           (length *sacked-town-loot*)
                                                           0)
                                                       *pile-spots*))
     (when *settlement* (place-settlement-pickups container))
     (place-glyphs container)
     ;; Weapons and runes (loot.lisp) on the reward spots the glyphs left, then scrolls and flasks.
     (place-loot container)
     (place-consumables container)
     ;; Gold before dust: dust's piles grow to fill fewer spots, gold's can't.
     (place-gold container)
     (place-dust container)
     ;; Last, so every other pickup keeps its place in *PICKUPS*.
     (place-hoards container guards))
    (:gallery (fill-pickup-spots container))))

;;; Coin from kills: straight into the bag, nothing to pick up, unless the bag is full.

(defun kill-gold (creature)
  "Coin CREATURE drops, killed by the player, at this depth."
  (let* ((template (creature-template creature))
         (coins (and template (or (and (typep creature 'boss) (monster-boss-gold template))
                                  (monster-gold template)))))
    (round (* (or coins *kill-gold-default*) (gold-scale)))))

(defun glyph-kind-teaching (effect)
  "The pickup kind of the glyph that teaches EFFECT, or NIL."
  (first (find effect *pickup-kinds* :key (lambda (entry) (getf (rest entry) :teaches)))))

(defun drop-taught-glyph (creature)
  "An elemental foe teaches its element (TAUGHT-EFFECT, creature.lisp): killed by a player who
doesn't know it, it drops that glyph where it fell, once a level per glyph. The run's placed
glyphs are left as they are, so layouts and saves stay put."
  (let* ((effect (taught-effect creature))
         (kind (and effect (glyph-kind-teaching effect))))
    (when (and kind (not (member effect (known-effects *player*)))
               (not (loop for i from *built-pickups* below (length *pickups*)
                          thereis (eq kind (pickup-kind (aref *pickups* i))))))
      (let* ((loc (location creature))
             (floor (or (and *nav-grid* (nav-floor-at (vx loc) (+ (vy loc) 0.1) (vz loc))) (vy loc))))
        (drop-loot (container creature) kind (vx loc) floor (vz loc))))))

(defmethod creature-died :after ((creature creature) by)
  (when (and (eq by *player*) *player* (container creature) (member *level* '(:generated :test)))
    (drop-taught-glyph creature))
  (when (and (eq by *player*) (monster-p creature) (eq *level* :generated))
    (let* ((coins (kill-gold creature))
           (rest (- coins (give-gold *player* coins))))
      ;; What the bag has no room for falls where it died, to come back for.
      (when (< 0 rest)
        (let* ((loc (location creature))
               (floor (or (and *nav-grid* (nav-floor-at (vx loc) (+ (vy loc) 0.1) (vz loc))) (vy loc))))
          (drop-loot (container creature) :gold (vx loc) floor (vz loc) rest))
        (hud-say "No room in the bag: ~d gold left on the floor." rest)))))

;;; The quest-giver's relic (dialogue.lisp): a pickup in the settlement's wing, hidden and out of
;;; reach until the quest for it is taken. Taken, it goes into the bag as an item, :RELIC, which
;;; the quest-giver takes back when the quest is claimed.

(define-fx-animation pickup-relic "sprites/pickups/relic" :fps 4 :loop T :size (/ 32 64.0))

(define-shader-entity quest-pickup (pickup) ())

(defun relic-sought-p ()
  (let ((quest (and *settlement* (settlement-quest *settlement*))))
    (and quest (eq :relic (getf quest :kind)) (eq :active (getf quest :state)))))

(defmethod collect-pickup ((pickup quest-pickup) player)
  ;; With the bag full it stays, as any item does.
  (when (and (relic-sought-p) (< 0 (give-item player :relic)))
    (flash-resource player :gold)
    (hud-say "The reliquary. Take it back to the quest-giver.")
    T))

(defmethod render :around ((pickup quest-pickup) (program shader-program))
  (when (relic-sought-p)
    (call-next-method)))

;;; A quarter's job's item (dialogue.lisp): hidden and out of reach until the job is taken.

(define-fx-animation pickup-offering "sprites/pickups/job-offering" :fps 4 :loop T :size (/ 20 64.0))
(define-fx-animation pickup-ledger "sprites/pickups/job-ledger" :fps 4 :loop T :size (/ 20 64.0))
(define-fx-animation pickup-contraband "sprites/pickups/job-contraband" :fps 4 :loop T :size (/ 20 64.0))

(define-shader-entity job-pickup (pickup)
  ((job :initarg :job :reader job-faction :documentation "The faction whose job wants it.")))

(defmethod collect-pickup ((pickup job-pickup) player)
  (let ((faction (job-faction pickup)))
    (when (and (job-active-p faction) (< 0 (give-item player (pickup-kind pickup))))
      (flash-resource player :gold)
      (let* ((job (job faction))
             (target (getf job :target))
             (quarter (faction-quarter target)))
        (noting-standing
         (lambda ()
           (hud-say "You take the ~(~a~). Bring it to ~a." (item-property (pickup-kind pickup) :name) (faction-name faction))
           (when (eq (getf job :when) :take)
             ;; Lifted from its owner: theirs at once, and theft if anyone sees.
             (job-harm faction)
             (when (witnesses (settlement-guards)) (report-crime :theft))
             (when (and quarter (witnesses (quarter-people quarter))) (provoke-quarter quarter))))))
      T)))

(defmethod render :around ((pickup job-pickup) (program shader-program))
  (when (job-active-p (job-faction pickup))
    (call-next-method)))

(defun zone-at (point)
  "The name of the level's zone POINT is in (*LEVEL-ZONES*), or NIL."
  (loop for (name low high) across *level-zones*
        when (and (<= (vx low) (vx point) (vx high)) (<= (vy low) (+ (vy point) 0.1) (vy high))
                  (<= (vz low) (vz point) (vz high)))
          return name))

(defun place-job-pickups (container wing)
  "The quarters' jobs' items: the offering and the ledger on the town's reward spots in their
quarters, the contraband on the free wing spot (of WING, furthest first) furthest from the town.
Not in a town built sacked, whose keepers want no work done."
  (unless (eq (built-condition *settlement*) :sacked)
    (loop for (faction . job) in *jobs*
          for spot = (if (eq (getf job :spot) :wing)
                         (find-if #'spot-free-p wing)
                         (find-if (lambda (spot)
                                    (and (eq :reward (getf spot :tier)) (spot-free-p spot)
                                         (in-settlement-p (getf spot :position))
                                         (eq (zone-at (getf spot :position)) (getf job :spot))))
                                  *pickup-spots*))
          when spot
            do (let* ((p (getf spot :position))
                      (kind (getf job :item))
                      (animation (find-fx-animation (pickup-property kind :animation)))
                      (pickup (make-instance 'job-pickup :animation animation :kind kind :job faction
                                                         :ground (float (vy p) 0f0)
                                                         :location (vec (vx p) (+ (vy p) *pickup-hover* (* 0.5 (animation-size animation))) (vz p)))))
                 (vector-push-extend pickup *pickups*)
                 (enter pickup container)))))

(defun spot-free-p (spot)
  "True if no pickup stands on SPOT."
  (let ((p (getf spot :position)))
    (loop for pickup across *pickups*
          for at = (location pickup)
          never (< (+ (expt (- (vx at) (vx p)) 2) (expt (- (vz at) (vz p)) 2)) 0.01))))

(defun place-settlement-pickups (container)
  "The settlement's own: the relic on the free reward spot (or failing one, floor spot) in the
wing furthest from the town; and in a sacked town, its loot on the town's spots. After
SCATTER-PICKUPS, so its pickups keep their places in *PICKUPS*."
  (let* ((*nav-hazards* :swim)
         (seen (multiple-value-bind (i j k) (nav-nearest-fitting *spawn-point* *player-radius* *player-height*)
                 (and i (nav-reached i j k *player-radius* *player-height* *step-height*))))
         (wing (when seen
                 (loop for spot across *pickup-spots*
                       when (and (not (in-settlement-p (getf spot :position))) (spot-free-p spot)
                                 (spot-reached-p spot seen))
                         collect spot)))
         (far (first (sort (copy-list wing) #'>
                           :key (lambda (spot) (+ (if (eq :reward (getf spot :tier)) 1000 0)
                                                  (vdistance (getf spot :position) *spawn-point*)))))))
    (when far
      (let ((p (getf far :position))
            (animation (find-fx-animation 'pickup-relic)))
        (let ((relic (make-instance 'quest-pickup :animation animation :kind :relic :ground (float (vy p) 0f0)
                                                  :location (vec (vx p) (+ (vy p) *pickup-hover* (* 0.5 (animation-size animation))) (vz p)))))
          (vector-push-extend relic *pickups*)
          (enter relic container))))
    (place-job-pickups container (sort (copy-list wing) #'>
                                       :key (lambda (spot) (vdistance (getf spot :position) *spawn-point*))))
    (when (eq (built-condition *settlement*) :sacked)
      (let ((loot (copy-list *sacked-town-loot*)))
        (loop for spot across *pickup-spots*
              when (and (in-settlement-p (getf spot :position)) (spot-free-p spot))
                do (let ((p (getf spot :position)))
                     (let ((kind (pop loot)))
                       (if (eq kind :gold)
                           (add-pickup container kind (vx p) (vy p) (vz p)
                                       :count (gold-coins (pickup-property :gold :amount)))
                           (add-pickup container kind (vx p) (vy p) (vz p))))
                     (unless loot (return))))))))

;;; A faction's waystone cache (PLACE-FACTION-PRESENCE, townsfolk.lisp): supplies it leaves on a
;;; level below the town for a player it trusts, as it trusted them on arriving. Taken by a player
;;; it no longer trusts, it is theft (:ROBBED-CACHE). What it holds is its faction's own trade.

(define-fx-animation cache-ashen-temple "sprites/pickups/cache-ashen-temple" :fps 4 :loop T :size (/ 20 64.0))
(define-fx-animation cache-deepwardens "sprites/pickups/cache-deepwardens" :fps 4 :loop T :size (/ 20 64.0))
(define-fx-animation cache-free-company "sprites/pickups/cache-free-company" :fps 4 :loop T :size (/ 20 64.0))

(defparameter *cache-goods*
  '((:ashen-temple (:health-potion 1) (:mana-potion 1))
    (:deepwardens (:health-potion 1) (:tornado-scroll 1))
    (:free-company (:gold 60) (:wildfire-flask 1)))
  "What each faction's cache holds: items and counts, gold at the first depth.")

(define-shader-entity faction-cache (pickup)
  ((faction :initarg :faction :reader cache-faction)))

(defun goods-text (goods)
  "GOODS, a list of (KIND COUNT), as a phrase: \"a health potion and 2 wildfire flasks\", \"60 gold\"."
  (format NIL "~{~a~^ and ~}"
          (loop for (kind n) in goods
                for name = (string-downcase (item-property kind :name))
                collect (cond ((eq kind :gold) (format NIL "~d gold" n))
                              ((= n 1) (format NIL "a ~a" name))
                              (T (format NIL "~d ~as" n name))))))

(defun cache-goods (faction)
  (loop for (kind n) in (rest (assoc faction *cache-goods*))
        collect (list kind (if (eq kind :gold) (gold-coins n) n))))

(defun add-faction-cache (container faction at)
  "FACTION's cache standing on the floor at AT."
  (let* ((animation (find-fx-animation (intern (format NIL "CACHE-~:@(~a~)" faction) '#:hexmaw)))
         (cache (make-instance 'faction-cache :animation animation :kind :cache :faction faction
                                              :ground (float (vy at) 0f0)
                                              :location (vec (vx at) (+ (vy at) *pickup-hover* (* 0.5 (animation-size animation))) (vz at)))))
    (vector-push-extend cache *pickups*)
    (enter cache container)
    cache))

(defmethod taken-by-touch-p ((cache faction-cache)) NIL)

(defun open-cache (cache player)
  "PLAYER takes what CACHE holds, all of it or none: T, or NIL with the bag too full. Below
trusted with its faction it is theft (:ROBBED-CACHE), once a faction."
  (let ((goods (cache-goods (cache-faction cache)))
        (faction (cache-faction cache)))
    (when (every (lambda (good) (<= (second good) (item-room player (first good)))) goods)
      (loop for (kind n) in goods do (give-item player kind n))
      (flash-resource player :gold)
      (noting-standing
       (lambda ()
         (hud-say "The cache of ~a holds ~a." (faction-name faction) (goods-text goods))
         (unless (at-least-trusted-p faction player)
           (do-deed player :robbed-cache :faction faction :key faction :quiet T))))
      T)))

(defun cache-theft-p (cache player)
  "True if taking CACHE now would cost PLAYER standing (OPEN-CACHE)."
  (let ((faction (cache-faction cache)))
    (not (or (at-least-trusted-p faction player)
             (deed-done-p player :robbed-cache faction)))))

(defparameter *cache-reach* 2.5 "Metres across from the player's feet to a cache E reaches.")

(defun looked-at-cache (player)
  "The faction's cache not yet taken that PLAYER looks at within *CACHE-REACH* and
*INTERACT-ARC* (townsfolk.lisp), not behind a wall, or NIL: E opens it."
  (let ((feet (feet player))
        (yaw (vy (rotation player)))
        (best NIL) (best-distance 0.0))
    (loop for pickup across *pickups*
          when (and (typep pickup 'faction-cache) (not (taken pickup)))
            do (let* ((at (location pickup))
                      (dx (- (vx at) (vx feet)))
                      (dz (- (vz at) (vz feet)))
                      (distance (sqrt (+ (* dx dx) (* dz dz)))))
                 (when (and (< distance *cache-reach*)
                            (< (- (vy feet) 0.5) (vy at) (+ (vy feet) *player-height* 0.5))
                            (or (< distance 0.4)
                                (< (acos (max -1.0 (min 1.0 (/ (- (* dx (sin yaw)) (* dz (cos yaw))) distance))))
                                   (+ *interact-arc* (atan 0.4 distance))))
                            (clear-path-p feet at 1.0)
                            (or (null best) (< distance best-distance)))
                   (setf best pickup best-distance distance))))
    best))

(defun possessive (name)
  "NAME owning something: \"the Ashen Temple's\", \"the Deepwardens'\"."
  (if (char-equal #\s (char name (1- (length name))))
      (format NIL "~a'" name)
      (format NIL "~a's" name)))

;; E on a cache (INTERACT-TARGET, townsfolk.lisp): "Take the Deepwardens' cache (theft)".
(defmethod interactable-p ((cache faction-cache)) (not (taken cache)))
(defmethod interact-label ((cache faction-cache))
  (format NIL "Take ~a cache~:[~; (theft)~]" (possessive (faction-name (cache-faction cache)))
          (cache-theft-p cache *player*)))
(defmethod interact ((cache faction-cache) player)
  (cond ((taken cache))
        ((open-cache cache player)
         (play-sound (pickup-property (pickup-kind cache) :sound))
         (setf (taken cache) T))
        (T (hud-say "Your bag has no room for the cache."))))
