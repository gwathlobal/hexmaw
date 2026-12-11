(in-package #:hexmaw)

;;; The settlement: once a run, a level grown from the town block (data/blueprints/town.txt)
;;; instead of a start block, with a small wing of crypts and cells off its gates
;;; (*SETTLEMENT-LEVEL*, run.lisp). Its way down is in the town. Its faction, condition and
;;; name are drawn from the level's seed when it is built (MAKE-SETTLEMENT); the faction
;;; decides the watch's rule and prices, the condition who is there (a blueprint's npc and
;;; spawn conditions) and what happens in play. Townsfolk are in townsfolk.lisp, what they
;;; offer in dialogue.lisp.

;; The priest's blessing (dialogue.lisp), here since the HUD's status row shows it (status-icons.lisp).
(defparameter *bless-time* 300.0 "Seconds of play a blessing lasts.")
(defparameter *bless-scale* 0.75 "What blows do to a blessed player, as a share of their damage.")

(defparameter *factions*
  '((:ashen-temple :name "the Ashen Temple" :rule :no-casting
     :rule-text "No spell is cast within these walls."
     :crimes (:rule :theft :assault :murder)
     :prices (:heal 0.6 :mana 0.6 :bless 0.8 :goods 1.1 :training 1.2) :bribable NIL
     :rivals (:free-company))
    (:deepwardens :name "the Deepwardens" :rule :no-drawn-weapon :zones (:market :temple)
     :rule-text "No weapon is drawn in the market or the temple."
     :crimes (:rule :theft :assault :murder)
     :prices (:heal 1.0 :mana 1.0 :bless 1.0 :goods 1.0 :training 0.7) :bribable NIL
     :rivals (:free-company))
    (:free-company :name "the Free Company" :rule NIL
     :rule-text "Keep your blade out of honest folk, and we'll get along."
     :crimes (:murder)
     :prices (:heal 1.1 :mana 1.1 :bless 1.2 :goods 0.8 :training 1.1) :bribable T :random-stock T
     :rivals (:ashen-temple :deepwardens)))
  "The factions of the settlement. Every town has all three (the contested town): each keeps a
quarter, its keeper's (*QUARTERS*), and the one drawn holds the watch: its rule (what
RULE-BROKEN-P looks for), which crimes it punishes (REPORT-CRIME), the town's price multipliers by
service, and whether its watch takes bribes. :RIVALS lose *RIVAL-SHARE* of every standing the
player gains with it (DO-DEED): the Free Company against the Temple and the Deepwardens.")

(defparameter *quarters*
  '((:temple :ashen-temple "priest" "temple-guard" "temple" "healing and mana")
    (:yard :deepwardens "trainer" "yard-guard" "yard" "training")
    (:market :free-company "shopkeeper" "market-guard" "market" "goods and glyphs"))
  "Whose each quarter is: the quarter, its faction, its keeper's role and its own guard's (a
blueprint's npc), what the watch calls it, and what its keeper offers (said as the player walks in). The rest of the town (the quest-giver, the watch's
guards, the commoners) is the watch's.")

(defun role-quarter (role)
  "The quarter whose keeper or guard ROLE is, or NIL."
  (first (find-if (lambda (q) (member role (subseq q 2 4) :test #'string-equal)) *quarters*)))

(defun quarter-faction (quarter) (second (assoc quarter *quarters*)))
(defun quarter-name (quarter) (fifth (assoc quarter *quarters*)))
(defun faction-quarter (faction) (first (find faction *quarters* :key #'second)))

;; The quarters' jobs (dialogue.lisp); here since the pickups (pickups.lisp) place their items.
(defparameter *jobs*
  '((:free-company :item :offering :spot :temple :target :ashen-temple :harm :stole-offering :when :take
     :title "Lift the Temple's offering"
     :ask "The Temple leaves its offering out on the dais. Bring it to me, and don't let the watch see you.")
    (:ashen-temple :item :contraband :spot :wing :target :free-company :harm :exposed-smuggling :when :deliver
     :title "Find the Company's contraband"
     :ask "The Company smuggles goods through the undercroft. Find their stash and bring it to me.")
    (:deepwardens :item :ledger :spot :market :target :free-company :harm :stole-ledger :when :take
     :title "Take the Company's ledger"
     :ask "The Company keeps its ledger on the shop counter. Bring it to me and we'll see what they've been up to."))
  "Each quarter's job, by its keeper's faction: the item it wants, where that waits (a quarter, or
the wing), whose faction it harms (:TARGET, with deed :HARM, done as the item is taken or as it is
delivered), what the work page calls it and what the keeper says.")

(defun job (faction) (rest (assoc faction *jobs*)))

(defparameter *rival-share* 0.5 "Of the standing the player gains with a faction, the share each of its rivals loses.")

(defparameter *conditions* '((:thriving 3) (:besieged 2) (:sacked 1))
  "The conditions a settlement may be in, each with its weight: thriving, everything open;
besieged, the wing's monsters raid the gates; sacked, a few survivors, no watch, monsters in
the streets. A blueprint's npc and spawn conditions (CONDITION-EXCLUDED-P) say who is there.")

(defparameter *settlement-names*
  '("Emberwick" "Lowgate" "Saltmere" "Cinderhold" "Greywell" "Duskhollow" "Ashfall" "Brackenmoor"
    "Stonereach" "Mirewatch")
  "The names a settlement may have.")

(defparameter *shop-goods* '(:health-potion :mana-potion :wildfire-flask :tornado-scroll)
  "The items the shop sells (*ITEM-KINDS*).")
(defparameter *shop-stock-limits* '(:tornado-scroll 1)
  "The most of a good the shop stocks, whatever its depth and faction.")

(defparameter *base-prices*
  '(:health-potion 30 :mana-potion 36 :wildfire-flask 40 :tornado-scroll 90 :heal 0.8 :mana 1.0 :bless 45 :training 60 :glyph 90)
  "Gold at the first depth: an item; healing a point of health or restoring one of mana; a
blessing; the trainer's first step (each step after costs more, TRAINING-PRICE); a glyph the
shopkeeper teaches (dialogue.lisp).")
(defparameter *price-groups* '(:health-potion :goods :mana-potion :goods :wildfire-flask :goods
                               :tornado-scroll :goods :heal :heal :mana :mana :bless :bless
                               :training :training :glyph :goods)
  "Which of a faction's :PRICES multipliers each price takes.")
(defparameter *price-depth-step* 0.25 "How much dearer everything is per depth past the first.")
(defparameter *sell-share* 0.4 "What the shop pays for an item, as a share of its price.")
(defparameter *patient-reputation* 25 "Standing from which the watch lets one more broken rule go with a warning.")
(defparameter *hated-markup* 1.5 "How much dearer the shop is to a player the faction hates, the only one who still deals with them.")

(defclass settlement ()
  ((name :initarg :name :reader settlement-name)
   (faction :initarg :faction :reader settlement-faction :documentation "A key of *FACTIONS*.")
   (built-condition :initarg :condition :reader built-condition
                    :documentation "The condition the level was built in, which decides who is there.")
   (condition :initarg :condition :accessor settlement-condition
              :documentation "The condition now: a thriving or besieged town the player sacks is :SACKED.")
   (depth :initarg :depth :reader settlement-depth-of :documentation "The run's depth it stands at.")
   (seed :initarg :seed :reader settlement-seed)
   (block :initform NIL :accessor settlement-block :documentation "The town's MAP-BLOCK, once placed.")
   (strikes :initform 0 :accessor settlement-strikes
            :documentation "The player's crimes since the watch was last calmed, weighed (REPORT-CRIME).")
   (fine :initform NIL :accessor settlement-fine :documentation "Gold the watch wants paid, or NIL.")
   (fine-left :initform 0.0 :accessor settlement-fine-left :documentation "Seconds left to pay it.")
   (hostile :initform NIL :accessor settlement-hostile :documentation "True while the watch hunts the player.")
   (sacked-by :initform NIL :accessor sacked-by
              :documentation "Who killed the last guard in play: :PLAYER or :MONSTERS, or NIL.")
   (stock :initform () :accessor settlement-stock :documentation "What the shop has left: a plist of item kind and count.")
   (trained :initform () :accessor settlement-trained
            :documentation "Steps the trainer has given: a plist of :HEALTH, :MANA or :STAMINA and count.")
   (quest :initform NIL :accessor settlement-quest
          :documentation "The quest-giver's quest (QUEST-KINDS), a plist, or NIL before it is offered.")
   (raid-timer :initform 0.0 :accessor raid-timer :documentation "Seconds of play until the next raid, while besieged.")
   (raids-held :initform 0 :accessor raids-held :documentation "Raids beaten off: every raider dead.")
   (raid-on :initform NIL :accessor raid-on-p :documentation "True while a raid's monsters are coming.")
   (siege-broken :initform NIL :accessor siege-broken-p
                 :documentation "True once the wing has no raiders left: no more raids, and holding the gate is done.")
   (rule-grace :initform NIL :accessor rule-grace
               :documentation "Seconds left before a rule the player has been warned of counts as broken, or NIL.")
   (crimes :initform 0 :accessor settlement-crimes
           :documentation "Crimes the watch has counted this visit, never reset: the rule kept (SETTLE-DEPARTURE).")
   (raid-party :initform () :accessor raid-party :documentation "The raid's monsters, while one is on (START-RAID).")
   (raid-quarter :initform NIL :accessor raid-quarter :documentation "The quarter the raid on goes at, or NIL.")
   (raids-started :initform 0 :accessor raids-started :documentation "Raids sent, which picks each one's quarter in turn.")
   (quarters-fought :initform () :accessor quarters-fought
                    :documentation "The quarters whose raids the player fought: held when the siege breaks.")
   (jobs :initform () :accessor settlement-jobs
         :documentation "The quarters' jobs (dialogue.lisp): a plist of faction and state, :ACTIVE or :CLAIMED.")
   (back-room :initform NIL :accessor back-room-cache
              :documentation "The Company's back-room item, made once from the seed (BACK-ROOM-ITEM, dialogue.lisp)."))
  (:documentation "The settlement of the level in play: what it is, drawn when the level is built,
and what has happened to it since."))

(defmethod print-object ((settlement settlement) stream)
  (print-unreadable-object (settlement stream :type T)
    (format stream "~a, ~(~a~), ~(~a~)" (settlement-name settlement) (settlement-faction settlement)
            (settlement-condition settlement))))

(defun weighted-pick (choices random)
  "One of CHOICES, a list of (thing weight), by weight, from RANDOM."
  (let ((pick (random (reduce #'+ choices :key #'second) random)))
    (loop for (thing weight) in choices
          do (decf pick weight)
          when (< pick 0) return thing
          finally (return (first (car (last choices)))))))

(defun make-settlement (seed depth &key faction condition)
  "The settlement of the level built from SEED at DEPTH: its faction, condition and name
drawn from SEED, unless FACTION and CONDITION (a save's) or *SETTLEMENT-OVERRIDE* fix them."
  (let* ((random (sb-ext:seed-random-state (logxor seed #x70E1)))
         (drawn-faction (nth (random (length *factions*) random) (mapcar #'first *factions*)))
         (drawn-condition (weighted-pick *conditions* random))
         (name (nth (random (length *settlement-names*) random) *settlement-names*)))
    (make-instance 'settlement
                   :name name :seed seed :depth depth
                   :faction (or faction (getf *settlement-override* :faction) drawn-faction)
                   :condition (or condition (getf *settlement-override* :condition) drawn-condition))))

(defmethod initialize-instance :after ((settlement settlement) &key)
  ;; The stock, from its own seed: 2 of each per depth, the Free Company's a random few more.
  (let ((random (sb-ext:seed-random-state (logxor (settlement-seed settlement) #x570C)))
        (depth (settlement-depth-of settlement)))
    (setf (settlement-stock settlement)
          (loop for kind in *shop-goods*
                collect kind
                collect (let ((stock (+ 1 depth (if (faction-property :random-stock settlement) (random 3 random) 0))))
                          (min stock (getf *shop-stock-limits* kind stock)))))))

(defun note-town (map-block)
  "PLACE-BLOCK has placed a block tagged town: the settlement's."
  (when *settlement*
    (setf (settlement-block *settlement*) map-block)))

(defun faction-reputation (player faction)
  (getf (reputation player) faction 0))

(defun adjust-reputation (player faction amount)
  (setf (getf (reputation player) faction)
        (max -100 (min 100 (+ (faction-reputation player faction) amount)))))

;;; Standing, in steps: what the panel calls it, and what each step changes (dialogue.lisp, the
;;; watch's patience in townsfolk.lisp).

(defparameter *standing-steps* '((50 :honoured) (15 :trusted) (-14 :stranger) (-49 :distrusted))
  "The least standing of each step, highest first; under the last, :HATED.")

(defun standing-step (reputation)
  (or (loop for (least step) in *standing-steps* when (<= least reputation) return step) :hated))

(defun standing-word (reputation)
  (let ((step (standing-step reputation)))
    (if (eq step :stranger) "a stranger" (string-downcase step))))

(defun faction-standing (faction &optional (player *player*))
  "PLAYER's standing step with FACTION: :STRANGER with no player or faction."
  (if (and player faction) (standing-step (faction-reputation player faction)) :stranger))

(defun at-least-trusted-p (faction &optional (player *player*))
  (member (faction-standing faction player) '(:trusted :honoured)))

(defun faction-rivals (faction)
  (getf (rest (assoc faction *factions*)) :rivals))

(defun faction-name (faction)
  "FACTION's name as *FACTIONS* has it: \"the Deepwardens\"."
  (getf (rest (assoc faction *factions*)) :name))

(defun faction-title (faction)
  "FACTION's name to start a line with: \"The Deepwardens\"."
  (let ((name (copy-seq (faction-name faction))))
    (setf (char name 0) (char-upcase (char name 0)))
    name))

;;; Deeds: the one way standing moves. Each is a row of *DEEDS*: how much it moves the faction it
;;; is done for, and whether it can be done once a run (:ONCE), once for each key (a raid's number,
;;; a victim: :KEYED), or every time (:REPEAT, only for losses: a crime). The player's DEEDS is the
;;; ledger of what was done, carried down the stairs and saved, which the end screens tell. Kills,
;;; raids, purchases, sales, fines and gold give nothing by themselves: a deed is a choice made.
;;; Rows with no standing are boons used (a free blessing, the Wardens' map): kept in the same
;;; ledger so they are used once.

(defparameter *deeds*
  '((:quest-claimed :standing 15 :once T :text "did the council's work")
    (:raid-held :standing 3 :keyed T :text "fought off a raid")
    (:siege-broken :standing 15 :once T :text "broke the siege")
    (:kept-rule :standing 5 :once T :text "obeyed the town's law")
    (:abandoned-siege :standing -15 :once T :text "abandoned the town to the siege")
    (:job-undone :standing -5 :keyed T :text "left a job undone")
    (:crime :standing NIL :repeat T :text "broke the peace")
    (:murder :standing -10 :keyed T :text "murdered one of theirs")
    (:sacked :standing -100 :once T :text "sacked their town")
    (:plundered :standing -100 :keyed T :text "plundered their quarter")
    (:plunder-favour :standing 10 :keyed T :text "plundered a rival's quarter")
    (:quarter-held :standing 10 :keyed T :text "held their quarter through the siege")
    (:kept-relic :standing -10 :once T :text "kept the council's reliquary")
    (:relic-given :standing 15 :once T :text "sold them the council's reliquary")
    (:relic-taken :standing -10 :once T :text "sold the council's reliquary to another faction")
    (:job-done :standing 15 :keyed T :text "did their work")
    (:stole-offering :standing -10 :once T :text "stole their offering")
    (:stole-ledger :standing -10 :once T :text "stole their ledger")
    (:exposed-smuggling :standing -10 :once T :text "exposed their smuggling")
    (:fought-beside :standing 5 :keyed T :text "fought beside their people")
    (:robbed-cache :standing -10 :keyed T :text "robbed their cache")
    ;; Encounters in the dungeon before the town (encounters.lisp).
    (:captive-freed :standing 15 :keyed T :text "freed one of their people")
    (:captive-ransomed :standing 10 :keyed T :text "paid a ransom for one of their people")
    (:left-to-camp :standing 5 :keyed T :text "let them keep their prisoner")
    (:abandoned-captive :standing -5 :keyed T :text "left one of their people in chains")
    (:slain-member :standing -6 :keyed T :text "killed their people")
    (:struck-member :standing -2 :repeat T :text "attacked their people")
    (:skirmish-aid :standing 3 :keyed T :text "fought their rivals")
    (:letter-delivered :standing 10 :once T :text "delivered their letter")
    (:letter-opened :standing -10 :once T :text "read their letter")
    (:letter-sold :standing 10 :once T :text "sold them a rival's letter")
    (:letter-betrayed :standing -10 :once T :text "sold their letter to a rival")
    (:letter-cache :keyed T)
    (:captive-gift :keyed T)
    ;; Boons used.
    (:temple-blessing :once T)
    (:company-back-room :once T)
    (:honoured-gift :keyed T)
    (:wardens-map :keyed T))
  "Every deed: :STANDING (NIL when the caller says how much), :ONCE, :KEYED or :REPEAT, and :TEXT,
what the end screen says the player did.")

(defvar *arrival-note* NIL
  "What the message line says on arriving below the settlement (SETTLE-DEPARTURE, dialogue.lisp):
a list of lines, shown one after another.")

(defun deed-property (id key)
  (getf (rest (or (assoc id *deeds*) (error "No deed ~s." id))) key))

(defun deed-done-p (player id &optional key)
  "True if PLAYER's ledger has deed ID (with KEY, for a keyed one)."
  (find-if (lambda (entry) (and (eq (first entry) id) (or (null key) (equal (third entry) key))))
           (deeds player)))

(defun standing-changes (player before)
  "How PLAYER's standing moved since BEFORE, a copy of their REPUTATION: a list of (FACTION DELTA
WAS), in *FACTIONS*' order."
  (loop for (faction) in *factions*
        for was = (getf before faction 0)
        for delta = (- (faction-reputation player faction) was)
        unless (zerop delta) collect (list faction delta was)))

(defun standing-changes-text (player changes)
  "CHANGES (STANDING-CHANGES) as a line: \"The Deepwardens +15 (now trusted). The Free Company
-8.\", a step named only when one was crossed."
  (format NIL "~{~a~^ ~}"
          (loop for (faction delta was) in changes
                for now = (standing-step (faction-reputation player faction))
                collect (format NIL "~a ~@d~:[~; (now ~(~a~))~]." (faction-title faction) delta
                                (not (eq now (standing-step was))) now))))

(defun standing-changes-brief (changes)
  "CHANGES as a bracket to follow a message: \"(the Deepwardens -8, the Ashen Temple -8)\"."
  (format NIL "(~{~a~^, ~})" (loop for (faction delta) in changes
                                   collect (format NIL "~a ~@d" (faction-name faction) delta))))

(defun do-deed (player id &key (faction (and *settlement* (settlement-faction *settlement*))) key amount quiet)
  "PLAYER does deed ID for FACTION (by default the one holding the settlement's watch): unless it
was done already (once, or for KEY), note it in the ledger and move their standing by its
:STANDING (or AMOUNT). A gain costs each of the faction's rivals *RIVAL-SHARE* of it. Says what
changed on the message line unless QUIET. Returns the line, or NIL if nothing changed."
  (when (and player faction
             (not (and (deed-property id :once) (deed-done-p player id)))
             (not (and (deed-property id :keyed) (deed-done-p player id key))))
    (unless (deed-property id :repeat)
      (push (list id faction key) (deeds player)))
    (let ((delta (or amount (deed-property id :standing)))
          (before (copy-list (reputation player))))
      (when (and delta (/= 0 delta))
        (adjust-reputation player faction delta)
        (when (< 0 delta)
          (dolist (rival (faction-rivals faction))
            (adjust-reputation player rival (- (round (* *rival-share* delta))))))
        (let ((line (standing-changes-text player (standing-changes player before))))
          (unless quiet (hud-say "~a" line))
          line)))))

(defun deed-summary (player faction)
  "What PLAYER did for or against FACTION, for the end screens: \"broke the siege, kept the rule\"."
  (let ((texts (loop for (id done-for) in (reverse (deeds player))
                     for text = (deed-property id :text)
                     when (and text (eq done-for faction)) collect text)))
    (format NIL "~{~a~^, ~}" (remove-duplicates texts :test #'string= :from-end T))))

(defun price (key &key (base (getf *base-prices* key)) (settlement *settlement*)
                       (seller (seller-faction settlement)))
  "What KEY (an item, or a service of *BASE-PRICES*) costs here: dearer with depth, by the
multiplier of the faction holding the watch (it sets the town's tariffs), and cheaper or dearer
by the player's standing with SELLER, the faction of the one selling (the keeper talked to)."
  (let ((faction (rest (assoc (settlement-faction settlement) *factions*)))
        (standing (if *player* (faction-reputation *player* seller) 0)))
    (max 1 (round (* base
                     (+ 1 (* *price-depth-step* (1- (settlement-depth-of settlement))))
                     (getf (getf faction :prices) (getf *price-groups* key) 1.0)
                     (- 1 (/ standing 400))
                     (if (eq (standing-step standing) :hated) *hated-markup* 1))))))

(defun faction-property (key &optional (settlement *settlement*))
  (getf (rest (assoc (settlement-faction settlement) *factions*)) key))

(defun settlement-condition-name ()
  "The condition the level is being built in, as a blueprint names it, or NIL with no settlement."
  (and *settlement* (string-downcase (built-condition *settlement*))))

(defun in-settlement-p (point)
  "True if POINT is inside the town block."
  (and *settlement* (settlement-block *settlement*)
       (let ((block (settlement-block *settlement*)))
         (and (<= (vx (map-block-low block)) (vx point) (vx (map-block-high block)))
              (<= (vy (map-block-low block)) (vy point) (vy (map-block-high block)))
              (<= (vz (map-block-low block)) (vz point) (vz (map-block-high block)))))))

(defun settlement-status ()
  "The settlement, for STATUS, or NIL without one."
  (let ((s *settlement*))
    (when s
      (format NIL "settlement ~a of ~a, ~(~a~)~:[ (built ~(~a~))~;~*~], wing of ~d room~:p"
              (settlement-name s) (faction-property :name s) (settlement-condition s)
              (eq (settlement-condition s) (built-condition s)) (built-condition s) *last-wing-rooms*))))

;;; The factions follow the player down (townsfolk.lisp, PLACE-FACTION-PRESENCE): on every level
;;; below the town, each faction's people, as the player's standing with it was on arriving. It is
;;; worked out once, as the level is first built (BUILD-GENERATED-LEVEL), and kept in the level's
;;; entry (:PRESENCE), which a save keeps, so a load builds the same people.

(defun wanted-by-p (faction reputation deeds)
  "True if FACTION hunts the player: it hates them, or they murdered one of its people or
plundered its quarter (DEEDS, a ledger)."
  (or (<= (getf reputation faction 0) *hostile-reputation*)
      (find-if (lambda (entry) (and (member (first entry) '(:murder :plundered)) (eq (second entry) faction)))
               deeds)))

(defun faction-presence (reputation deeds boss-level)
  "What each faction sends to a level below the town, from the player's REPUTATION and DEEDS as
they arrive: a list of (FACTION WHAT). A faction that hunts them (WANTED-BY-P) sends :HUNTERS, or on
the BOSS-LEVEL :BOSS-GUARDS to stand with the boss; one that trusts them leaves a :CACHE, one that
honours them :ALLIES too (not on the boss level); and on the boss level the faction that stands
highest with them, if it trusts them, sends its :CHAMPION."
  (let ((presence ())
        (champion NIL))
    (loop for (faction) in *factions*
          for rep = (getf reputation faction 0)
          for step = (standing-step rep)
          do (cond ((wanted-by-p faction reputation deeds)
                    (push (list faction (if boss-level :boss-guards :hunters)) presence))
                   ((member step '(:trusted :honoured))
                    (push (list faction :cache) presence)
                    (when (and (eq step :honoured) (not boss-level))
                      (push (list faction :allies) presence))
                    (when (and boss-level (or (null champion) (< (getf reputation champion 0) rep)))
                      (setf champion faction)))))
    (when champion (push (list champion :champion) presence))
    (nreverse presence)))
