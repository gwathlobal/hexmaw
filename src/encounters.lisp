(in-package #:hexmaw)

;;; Faction encounters: on a generated level before the town, at most one meeting with a
;;; faction's people, which the player settles as they like while on the level, and which is
;;; settled for them when they take the stairs (SETTLE-ENCOUNTERS). The faction is any of the
;;; three, so what is done here pays off in the town, where each has its quarter. Drawn from the
;;; level's seed and placed last (PLACE-FACTION-ENCOUNTERS, from BUILD-LEVEL), so a load builds the
;;; same, and the level's own creatures and pickups keep their places.
;;;
;;; - :CAPTIVE, one of a faction's people held by the monsters of a room: freed (E), +15 with their
;;;   faction and a gift from its keeper in town (GIVE-CAPTIVE-GIFT); killed (a blow, bound), their
;;;   purse and kit, and their faction knows (SLAIN-OFF-SETTLEMENT).
;;; - :CAMP, the same captive held by three guards of a rival faction, asleep (as no monster hunts
;;;   them) until the player meets the camp: ransomed (talk to a guard),
;;;   or freed once the guards are dead. Left in chains after the player has met the camp, the
;;;   stairs settle it: +5 with the captors, -5 with the captive's faction.
;;; - :LETTER, a courier's body and a sealed letter to a faction (*LETTER* on the player):
;;;   delivered sealed in town +10 and gold; read on the way (Q or the bag), it points to a cache of
;;;   the addressee's on a later level, and the addressee pays nothing and takes it -10; sold to
;;;   the addressee's rival, gold, +10 with the rival, -10 with the addressee.
;;; - :CACHE, a faction's waystone cache (pickups.lisp): free to one it trusts, theft below that.
;;; - :SKIRMISH, two patrols of rival factions, asleep until the player comes near, then fighting:
;;;   a kill on one side is +3 with the other, and the survivors of a side the player helped thank
;;;   them with a potion and their standing (:FOUGHT-BESIDE).
;;;
;;; Factions know their dead: killing any of a faction's people outside the town is -6 with it
;;; (-15 for a bound captive), every blow at them -2. None of them respawns, so it is all bounded.

(defparameter *encounter-chance* 0.7 "Chance of an encounter on a level before the town.")
(defparameter *encounter-weights* '((:captive 2) (:camp 2) (:letter 2) (:cache 1) (:skirmish 2))
  "How likely each kind of encounter is.")
(defparameter *ransom* 50 "Gold a camp asks for its prisoner, at the first depth.")
(defparameter *captive-purse* 40 "Gold a captive carries, at the first depth.")
(defparameter *letter-reward* 40 "Gold the addressee pays for its letter delivered sealed, at the first depth.")
(defparameter *letter-sale* 70 "Gold the addressee's rival pays for the letter, at the first depth.")
(defparameter *patrol-size* 3 "Guards in a patrol, and in a camp.")
(defparameter *meet-reach* 14.0 "Metres within which, in a clear line, the player has met a camp.")
(defparameter *skirmish-wake* 22.0 "Metres from the player within which a skirmish's patrols wake.")
(defparameter *slain-bound-standing* -15 "Standing a captive killed in chains costs with its faction.")

(defparameter *captive-gifts*
  '((:ashen-temple (:health-potion 1) (:mana-potion 1))
    (:deepwardens (:wildfire-flask 2))
    (:free-company (:gold 80)))
  "What a faction's keeper gives for one of its people freed or ransomed, gold at the first depth.")

;;; The captive: a townsperson in chains, one picture per faction (the guard's design kneeling,
;;; its tabard recoloured as the guard's is).

(define-asset (hexmaw townsfolk-captive-ashen-temple) image #p"sprites/townsfolk/captive-ashen-temple.png" :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw townsfolk-captive-deepwardens) image #p"sprites/townsfolk/captive-deepwardens.png" :min-filter :nearest :mag-filter :nearest)
(define-asset (hexmaw townsfolk-captive-free-company) image #p"sprites/townsfolk/captive-free-company.png" :min-filter :nearest :mag-filter :nearest)

(define-shader-entity captive (townsfolk)
  ((bound :initform T :accessor bound :documentation "True while in chains.")
   (freed :initform NIL :accessor freed :documentation "True once freed or ransomed: gone from the level.")
   (met :initform NIL :accessor met :documentation "True once the player has met its camp (SETTLE-ENCOUNTERS).")))

(define-monster captive
  :stats (max-health 1 wander-radius 0.0 pain-chance 0))

(defmethod bound-p ((captive captive)) (and (bound captive) (not (dead captive))))
(defmethod dormant-p ((captive captive)) (or (freed captive) (call-next-method)))
(defmethod body-solid-p ((captive captive)) (and (not (freed captive)) (call-next-method)))

(defmethod render :around ((captive captive) (program shader-program))
  (unless (freed captive)
    (call-next-method)))

(defmethod rival-sides-p (x y)
  (and (null *settlement*) (keywordp x) (keywordp y) (member y (faction-rivals x)) T))

;;; Who is in an encounter: GROUP ties a camp's guards to their captive, and each patrol's guards.

(defvar *encounter-group* (make-hash-table :test 'eq)
  "Each encounter's people by the creature, to its group: a list (KIND GROUP-ID). BUILD-LEVEL's
placement fills it; it isn't saved, since a load places the same people.")

(defun encounter-of (creature) (first (gethash creature *encounter-group*)))
(defun group-of (creature) (second (gethash creature *encounter-group*)))

(defun group-members (group)
  (loop for c across *creatures*
        when (eql (group-of c) group) collect c))

(defun camp-captive (group)
  (find-if (lambda (c) (typep c 'captive)) (group-members group)))

(defun camp-guards (group &key (live T))
  (remove-if-not (lambda (c) (and (typep c 'guard) (or (not live) (not (dead c))))) (group-members group)))

(defun encounter-key (creature)
  "What keys a deed done to CREATURE: its level's depth and its place in *CREATURES*."
  (list *run-depth* (position creature *creatures*)))

;;; Placement.

(defun encounter-depth-p ()
  "True if the level being built has an encounter's place: a generated level before the town."
  (and (eq *level* :generated) (not *settlement*)
       (< *run-depth* (settlement-depth (current-run-seed)))))

(defun block-has-monsters-p (point)
  "True if the block POINT is in holds a live monster of its own."
  (let ((block (map-block-at (vx point) (+ (vy point) 0.1) (vz point))))
    (and block
         (loop for c across *creatures*
               thereis (and (monster-p c) (not (dead c))
                            (eq block (map-block-at (vx (home c)) (+ (vy (home c)) 0.1) (vz (home c)))))))))

(defun encounter-random (seed)
  (sb-ext:seed-random-state (logxor (or seed 0) #xE7C0)))

(defun draw-encounter (random)
  "The kind and faction of the encounter RANDOM, a level's ENCOUNTER-RANDOM, gives it, or NIL:
its first draws, so the generator knows it before the level is built (LEVEL-CACHES)."
  (when (< (random 1.0 random) *encounter-chance*)
    (let ((kind (weighted-pick *encounter-weights* random))
          (factions (mapcar #'first *factions*)))
      (values kind (nth (random (length factions) random) factions)))))

(defvar *camp-holder-override* NIL "A faction to hold every camp built off a run's levels (the gallery's), for a look at it.")

(defun camp-holder ()
  "The faction whose camp the level being built has, known as its room is placed so its banner and belongings can stand
in it: the captors PLACE-FACTION-ENCOUNTERS draws, by the same draws. Off a level with one, the first."
  (or (and (encounter-depth-p)
           (let ((random (encounter-random *last-level-seed*)))
             (multiple-value-bind (kind faction) (draw-encounter random)
               (when (eq kind :camp)
                 (let ((rivals (faction-rivals faction)))
                   (nth (random (length rivals) random) rivals))))))
      *camp-holder-override*
      (first *banner-factions*)))

(defun place-faction-encounters (container)
  "The level's encounter, if any (see above), drawn from its seed."
  (clrhash *encounter-group*)
  (when (and (encounter-depth-p) *nav-grid*)
    (let* ((random (encounter-random *last-level-seed*))
           (*block-random* random)
           (*nav-hazards* :avoid))
      (multiple-value-bind (kind faction) (draw-encounter random)
       (when kind
        (let* ((r 0.35) (h *townsfolk-height*)
               (points (block-points r h))
               (inner (subseq points (floor (* 0.3 (length points))) (ceiling (* 0.7 (length points)))))
               (with-monsters (remove-if-not #'block-has-monsters-p inner)))
          ;; A captive is held in its prison or camp, built for it (LEVEL-SET-PIECES); with none,
          ;; as before: held by monsters in a block that has some, else by a camp.
          (let ((room (and (member kind '(:captive :camp))
                           (take-captive-spot (if (eq kind :captive) :prison :camp)))))
           (when (and (eq kind :captive) (null room) (null with-monsters))
             (setf kind :camp room (take-captive-spot :camp)))
          ;; Only the captive wants monsters about: a camp or patrol placed among them fought them
          ;; before the player came.
          (let* ((quiet (or (remove-if #'block-has-monsters-p inner) inner))
                 (at (cond (room (first room))
                           ((eq kind :captive)
                            (nth (random (length with-monsters) random) with-monsters))
                           (T (and quiet (nth (random (length quiet) random) quiet))))))
            (when at
              (v:info :hexmaw "Encounter on level ~d: ~(~a~) of ~(~a~) at ~a." *run-depth* kind faction at)
              (ecase kind
                (:captive (place-captive container faction at 0))
                (:camp (let* ((rivals (faction-rivals faction))
                              (captors (nth (random (length rivals) random) rivals)))
                         (place-captive container faction at 0)
                         ;; Asleep until the player meets the camp: what sleeps no monster hunts.
                         (dolist (p (or (and room (second room)) (points-around at *patrol-size* r h 1.6)))
                           (let ((guard (faction-guard captors p (random (* 2 pi) random) container)))
                             (setf (waiting guard) T
                                   (gethash guard *encounter-group*) (list :camp 0))))))
                (:letter (place-letter container faction at random))
                (:cache (add-faction-cache container faction (or (take-cache-spot faction) at)))
                (:skirmish (let* ((rivals (faction-rivals faction))
                                  (other (nth (random (length rivals) random) rivals))
                                  (spots (points-around at (* 2 *patrol-size*) r h 2.5)))
                             (loop for p in spots
                                   for i from 0
                                   do (let ((guard (faction-guard (if (evenp i) faction other) p
                                                                  (random (* 2 pi) random) container)))
                                        (setf (waiting guard) T
                                              (gethash guard *encounter-group*) (list :skirmish (if (evenp i) 1 2)))))))))))))))))

;;; A faction's cache stands on the pedestal of a room of its own: the generator places one for
;;; each cache the level will hold (LEVEL-CACHES), after everything else, so a level with no
;;; cache is as it was. Two rooms a faction, its own glass in them (data/blueprints/cache-*).

(defun cache-blocks (faction)
  "FACTION's cache rooms, tagged cache-room and cache-<faction>: the generator tries them in turn."
  (list (format NIL "cache-~(~a~)-1" faction) (format NIL "cache-~(~a~)-2" faction)))

(defparameter *prison-blocks* '("prison-pit" "prison-cells")
  "The rooms a captive held by monsters is chained in (tagged prison), their guards spawned with them.")
(defparameter *camp-blocks* '("camp-stockade" "camp-post")
  "The rooms a rival faction's camp holds its captive in (tagged camp), its guards placed by the encounter.")

(defun level-set-pieces (entry seed)
  "The set pieces (GENERATE-LEVEL) the level of ENTRY built from SEED needs for its factions: a room
for each cache its presence brings (FACTION-PRESENCE, LETTER-CACHES), and its encounter's
(DRAW-ENCOUNTER): a cache's room, or the room a captive is held in."
  (append (loop for (faction what) in (getf entry :presence)
                when (member what '(:cache :hidden-cache))
                  collect (list (format NIL "a cache room of ~(~a~)" faction) (cache-blocks faction) 0.3))
          (when (encounter-depth-p)
            (multiple-value-bind (kind faction) (draw-encounter (encounter-random seed))
              (case kind
                (:cache (list (list (format NIL "a cache room of ~(~a~)" faction) (cache-blocks faction) 0.3)))
                (:captive (list (list "a prison" *prison-blocks* 0.3)))
                (:camp (list (list "a camp" *camp-blocks* 0.3))))))))

(defun take-captive-spot (tag)
  "The captive's place and its captors' places, (POINT CAPTORS), in a room tagged TAG (:PRISON or
:CAMP) of *CAPTIVE-SPOTS* (blocks.lisp) not yet given a captive, which now has one; or NIL."
  (loop for spot across *captive-spots*
        when (and (first spot) (member tag (fourth spot)))
          do (return (list (shiftf (first spot) NIL) (second spot)))))

(defun cache-spot-faction (spot)
  "The faction whose cache room SPOT, an entry of *CACHE-SPOTS* (blocks.lisp), is in: its block's
cache-<faction> tag."
  (loop for (faction) in *factions*
        when (member (intern (format NIL "CACHE-~:@(~a~)" faction) :keyword) (third spot))
          return faction))

(defun take-cache-spot (faction)
  "The top of the pedestal of one of FACTION's cache rooms with no cache yet, which now has one,
or NIL."
  (loop for spot across *cache-spots*
        when (and (first spot) (eq faction (cache-spot-faction spot)))
          do (return (shiftf (first spot) NIL))))

(defun place-captive (container faction at group)
  (let ((captive (make-npc "captive" at 0.0 :faction faction)))
    (when captive
      (spawn-creature captive container)
      (setf (gethash captive *encounter-group*) (list :camp group))
      captive)))

(defun place-letter (container faction at random)
  "A courier's body at AT, and beside it a sealed letter to FACTION."
  (let ((courier (make-npc "commoner" at (random (* 2 pi) random) :faction faction)))
    (when courier
      (spawn-creature courier container)
      ;; Long dead: its corpse frame, no blood.
      (setf (health courier) 0
            (dead courier) 100.0
            (gethash courier *encounter-group*) (list :letter 0))))
  (let ((p (first (points-around at 1 0.2 0.5 0.8))))
    (when p
      (setf (pickup-letter-faction (add-pickup container :letter (vx p) (vy p) (vz p))) faction))))

;;; The letter: its pickup remembers the addressee, the player carries it (LETTER, player.lisp).

(define-fx-animation pickup-letter "sprites/pickups/job-letter" :fps 4 :loop T :size (/ 20 64.0))

(defvar *letter-factions* (make-hash-table :test 'eq :weakness :key)
  "The addressee of each letter pickup. Weak: a pickup of a level dropped mustn't keep the level alive.")
(defun pickup-letter-faction (pickup) (gethash pickup *letter-factions*))
(defun (setf pickup-letter-faction) (faction pickup) (setf (gethash pickup *letter-factions*) faction))

(defmethod collect-pickup :around ((pickup pickup) player)
  (if (eq (pickup-kind pickup) :letter)
      (when (< 0 (give-item player :letter))
        (setf (letter player) (pickup-letter-faction pickup))
        (flash-resource player :gold)
        (hud-say "A sealed letter for ~a." (faction-name (letter player)))
        T)
      (call-next-method)))

(defun later-depth (depth)
  "The next generated level after DEPTH that isn't the town's, or NIL past the last."
  (loop for d from (1+ depth) to (run-length)
        unless (settlement-level-p d) return d))

(defmethod use-item ((use (eql :read)) player kind)
  (declare (ignore kind))
  (let* ((faction (letter player))
         (depth (later-depth *run-depth*)))
    (take-item player :letter 1)
    (give-item player :opened-letter)
    (cond ((and faction depth)
           (do-deed player :letter-cache :faction faction :key depth :quiet T)
           (hud-say "It tells of a cache of ~a on level ~d." (faction-name faction) depth))
          (T (hud-say "Nothing in it you can use.")))
    NIL))

(defmethod consumable-lines ((use (eql :read)))
  (list "Put it on Q and use it to read it." "Whoever it's for will know it was opened."))

(defun letter-caches (deeds depth)
  "The caches a read letter told of on level DEPTH, as FACTION-PRESENCE entries."
  (loop for (id faction key) in deeds
        when (and (eq id :letter-cache) (eql key depth))
          collect (list faction :hidden-cache)))

;;; Talking: E on a captive frees it, on a camp's guard or a patrol's survivor opens the talk
;;; (ENCOUNTER-PANEL).

(defun encounter-interactable-p (townsfolk)
  (and (not (dead townsfolk)) (not (provoked townsfolk)) (not (hostile-to-player-p townsfolk))
       (case (encounter-of townsfolk)
         (:camp (and (typep townsfolk 'guard) (camp-captive (group-of townsfolk))
                     (bound-p (camp-captive (group-of townsfolk)))))
         (:skirmish (thanks-due-p townsfolk)))))

(defmethod interactable-p ((captive captive))
  (and (bound-p captive) (not (freed captive))))

(defmethod interact-label ((captive captive))
  (format NIL "Free ~a" (npc-name captive)))

(defmethod interact ((captive captive) player)
  (if (camp-guards (group-of captive))
      (hud-say "Not while they're watching.")
      (free-captive captive player :freed)))

(defun captor-faction (captive)
  (let ((guard (first (camp-guards (group-of captive) :live NIL))))
    (and guard (townsfolk-faction guard))))

(defun free-captive (captive player how)
  "CAPTIVE is free, freed (HOW :FREED) or ransomed (:RANSOMED): it heads for the town."
  (setf (bound captive) NIL
        (freed captive) T)
  (noting-standing
   (lambda ()
     (hud-say "~a thanks you and heads for the town." (npc-name captive))
     (do-deed player (if (eq how :freed) :captive-freed :captive-ransomed)
              :faction (townsfolk-faction captive) :key *run-depth* :quiet T))))

(defun give-captive-gift (keeper)
  "In town, the keeper of a faction whose captive the player freed or ransomed gives its thanks."
  (when (and *settlement* (keeper-p keeper) *player*)
    (let ((faction (townsfolk-faction keeper)))
      (when (and (find-if (lambda (e) (and (member (first e) '(:captive-freed :captive-ransomed))
                                           (eq (second e) faction)))
                          (deeds *player*))
                 (not (deed-done-p *player* :captive-gift faction)))
        (let ((goods (loop for (kind n) in (rest (assoc faction *captive-gifts*))
                           collect (list kind (if (eq kind :gold) (gold-coins n) n)))))
          (when (every (lambda (g) (<= (second g) (item-room *player* (first g)))) goods)
            (do-deed *player* :captive-gift :faction faction :key faction :quiet T)
            (loop for (kind n) in goods do (give-item *player* kind n))
            (talk-note "You brought one of ours back. Take ~a for it." (goods-text goods))))))))

;;; Factions know their dead (TOWNSFOLK's HARMED and CREATURE-DIED off the settlement).

(defun struck-off-settlement (townsfolk)
  "The player struck TOWNSFOLK outside the town: -2 with its faction, and its group takes it up."
  (unless (bound-p townsfolk)
    (noting-standing
     (lambda () (do-deed *player* :struck-member :faction (townsfolk-faction townsfolk) :quiet T)))
    (let ((group (group-of townsfolk)))
      (dolist (c (if group
                     (remove-if-not (lambda (c) (eq (townsfolk-faction c) (townsfolk-faction townsfolk)))
                                    (group-members group))
                     (list townsfolk)))
        (when (and (typep c 'guard) (not (dead c)))
          (setf (provoked c) T (waiting c) NIL (alert c) (max (alert c) *watch-alert*)))))))

(defun slain-off-settlement (townsfolk)
  "The player killed TOWNSFOLK outside the town: its faction knows. A bound captive's purse and
kit drop; a skirmish's kill is its rivals' gain."
  (let ((faction (townsfolk-faction townsfolk))
        (bound (and (typep townsfolk 'captive) (bound townsfolk))))
    (when (and (typep townsfolk 'captive) bound)
      (setf (bound townsfolk) NIL)
      (drop-captive-goods townsfolk))
    (noting-standing
     (lambda ()
       (do-deed *player* :slain-member :faction faction :key (encounter-key townsfolk)
                                       :amount (if bound *slain-bound-standing* nil) :quiet T)
       (when (eq (encounter-of townsfolk) :skirmish)
         (dolist (other (group-members (if (eql (group-of townsfolk) 1) 2 1)))
           (unless (dead other)
             (do-deed *player* :skirmish-aid :faction (townsfolk-faction other)
                                             :key (encounter-key townsfolk) :quiet T)
             (return))))))))

(defun drop-captive-goods (captive)
  (let* ((loc (location captive))
         (floor (or (and *nav-grid* (nav-floor-at (vx loc) (+ (vy loc) 0.1) (vz loc))) (vy loc)))
         (kinds '(:health-potion :wildfire-flask :dust))
         (kit (nth (mod (or (position captive *creatures*) 0) (length kinds)) kinds)))
    (drop-loot (container captive) :gold (vx loc) floor (vz loc) (gold-coins *captive-purse*))
    (drop-loot (container captive) kit (+ (vx loc) 0.4) floor (vz loc) (if (eq kit :dust) 15 1))))

;;; The skirmish's survivors thank the player who helped them.

(defun thanks-due-p (townsfolk)
  "True if TOWNSFOLK's patrol, unthanked, survived a skirmish the player helped it win: its rivals'
patrol all dead, one of them at least by the player."
  ;; Over *CREATURES*, not GROUP-MEMBERS' lists: the E prompt asks this every tick.
  (let* ((group (group-of townsfolk))
         (other (and group (if (eql group 1) 2 1))))
    (flet ((in (c g) (eql (group-of c) g)))
      (and group
           (find-if (lambda (c) (in c other)) *creatures*)
           (notany (lambda (c) (and (in c other) (not (dead c)))) *creatures*)
           (some (lambda (c) (and (in c other) (slain-by-player c))) *creatures*)
           (notany (lambda (c) (and (in c group) (thanked-p c))) *creatures*)))))

(defun thanked-p (townsfolk)
  (and *player* (deed-done-p *player* :fought-beside (townsfolk-faction townsfolk))))

;;; The talk with a camp's guards and a patrol's survivors.

(defclass encounter-panel (dialogue-panel) ())

(defun ransom-price () (gold-coins *ransom*))

(defmethod panel-lines ((panel encounter-panel))
  (let ((who *talk-target*))
    (when who
      (append (prose-lines
               (case (encounter-of who)
                 (:camp (format NIL "We caught this one in the dark. ~a can have them back for ~d gold."
                                (faction-title (townsfolk-faction (camp-captive (group-of who)))) (ransom-price)))
                 (:skirmish "You fought well. Take this, with our thanks.")
                 (T "")))
              (when *talk-note* (prose-lines *talk-note*))
              (list (list "Your gold" (princ-to-string (gold *player*)))
                    (let ((faction (townsfolk-faction who)))
                      (list (format NIL "Standing with ~a" (faction-name faction))
                            (standing-word (faction-reputation *player* faction)))))))))

(defmethod panel-buttons ((panel encounter-panel))
  (let ((who *talk-target*))
    (append (case (encounter-of who)
              (:camp (when (bound-p (camp-captive (group-of who)))
                       (list (row "Pay the ransom (~d gold)" 'pay-ransom (ransom-price)))))
              (:skirmish (when (thanks-due-p who)
                           (list (row "Take it" 'take-thanks)))))
            (list (row "Leave" 'end-talk)))))

(defun meet-camp (captive)
  "The player has met CAPTIVE's camp: the stairs will settle it, and its guards wake."
  (setf (met captive) T)
  (dolist (g (camp-guards (group-of captive)))
    (setf (waiting g) NIL)))

(defun note-encounter-talk (townsfolk)
  "Talking to a camp's guard is meeting the camp."
  (when (and (null *settlement*) (eq (encounter-of townsfolk) :camp))
    (let ((captive (camp-captive (group-of townsfolk))))
      (when captive (meet-camp captive)))))

(defun pay-ransom ()
  (let ((captive (and *talk-target* (camp-captive (group-of *talk-target*)))))
    (when (and captive (bound-p captive) (spend (ransom-price)))
      (free-captive captive *player* :ransomed)
      (setf (met captive) T)
      (end-talk))))

(defun take-thanks ()
  (let ((faction (and *talk-target* (townsfolk-faction *talk-target*))))
   (when faction
    (give-item *player* :health-potion)
    (noting-standing (lambda () (do-deed *player* :fought-beside :faction faction :key faction :quiet T)))
    (end-talk))))

;;; In play (the settlement director's tick, every level): a camp met, a skirmish woken.

(defun update-encounters ()
  (when (and *player* (null *settlement*) (plusp (hash-table-count *encounter-group*)))
    (let ((eye (location *player*)))
      (loop for c being the hash-keys of *encounter-group* using (hash-value entry)
            do (case (first entry)
                 (:camp (when (and (typep c 'captive) (not (met c)) (camp-guards (group-of c))
                                   (< (vdistance (location c) eye) *meet-reach*)
                                   (clear-line-p eye (v+ (location c) (vec 0 0.8 0))))
                          (meet-camp c)))
                 (:skirmish (when (and (waiting c) (< (vdistance (location c) eye) *skirmish-wake*))
                              (dolist (m (group-members (group-of c)))
                                (setf (waiting m) NIL))
                              (dolist (m (group-members (if (eql (group-of c) 1) 2 1)))
                                (setf (waiting m) NIL)))))))))

;;; The stairs settle what is left open.

(defun settle-encounters (player)
  "PLAYER leaves the level: a camp they met and left with its prisoner is the captors' gain and
the captive's faction's loss."
  (loop for c being the hash-keys of *encounter-group*
        when (and (typep c 'captive) (bound-p c) (met c) (camp-guards (group-of c)))
          do (let ((captors (captor-faction c))
                   (lines ()))
               (when (do-deed player :left-to-camp :faction captors :key *run-depth* :quiet T)
                 (push (format NIL "You let the captors keep their prisoner (~a +5)." (faction-name captors)) lines))
               (when (do-deed player :abandoned-captive :faction (townsfolk-faction c) :key *run-depth* :quiet T)
                 (push (format NIL "You left a captive in chains (~a -5)." (faction-name (townsfolk-faction c)))
                       lines))
               (setf *arrival-note* (append *arrival-note* (nreverse lines))))))

;;; The letter in town: the addressee's keeper takes it, a rival's keeper buys it (the keepers'
;;; work page, dialogue.lisp).

(defun carried-letter ()
  "The letter the player carries: :SEALED or :OPENED, and the faction it is for; or NIL."
  (let ((faction (and *player* (letter *player*))))
    (when faction
      (cond ((plusp (kind-total *player* :letter)) (values :sealed faction))
            ((plusp (kind-total *player* :opened-letter)) (values :opened faction))))))

(defun letter-business-p (who)
  "True if WHO, a quarter's keeper, would take the player's letter: it is for its faction, or its
faction is a rival of the one it is for."
  (multiple-value-bind (state faction) (carried-letter)
    (and state (keeper-p who)
         (or (eq faction (townsfolk-faction who))
             (member (townsfolk-faction who) (faction-rivals faction)))
         T)))

(defun letter-greeting (who)
  (multiple-value-bind (state faction) (carried-letter)
    (when (letter-business-p who)
      (if (eq faction (townsfolk-faction who))
          (if (eq state :sealed) "That letter is for us. Hand it over." "That letter is for us, and someone's opened it.")
          (format NIL "A letter for ~a? I'd pay to read that." (faction-name faction))))))

(defun letter-buttons (who)
  (multiple-value-bind (state faction) (carried-letter)
    (when (letter-business-p who)
      (if (eq faction (townsfolk-faction who))
          (list (if (eq state :sealed)
                    (row "Hand over the letter (~d gold)" 'deliver-letter (gold-coins *letter-reward*))
                    (row "Hand over the opened letter" 'deliver-letter)))
          (list (row "Sell them the letter (~d gold)" 'sell-letter (gold-coins *letter-sale*)))))))

(defun drop-letter ()
  (take-item *player* :letter 1)
  (take-item *player* :opened-letter 1)
  (setf (letter *player*) NIL))

(defun deliver-letter ()
  (multiple-value-bind (state faction) (carried-letter)
    (let ((paid (if (eq state :sealed) (gold-coins *letter-reward*) 0))
          (before (copy-list (reputation *player*))))
      (drop-letter)
      (when (plusp paid) (give-item *player* :gold paid))
      (do-deed *player* (if (eq state :sealed) :letter-delivered :letter-opened) :faction faction :quiet T)
      (talk-note "~:[You opened it. Don't expect thanks.~;Good. Here's for your trouble.~] ~a" (eq state :sealed)
                 (standing-changes-text *player* (standing-changes *player* before))))))

(defun sell-letter ()
  (multiple-value-bind (state faction) (carried-letter)
    (declare (ignore state))
    (let ((buyer (townsfolk-faction *talk-target*))
          (paid (gold-coins *letter-sale*))
          (before (copy-list (reputation *player*))))
      (drop-letter)
      (give-item *player* :gold paid)
      (do-deed *player* :letter-sold :faction buyer :quiet T)
      (do-deed *player* :letter-betrayed :faction faction :quiet T)
      (talk-note "Pleasure doing business. ~a" (standing-changes-text *player* (standing-changes *player* before))))))
