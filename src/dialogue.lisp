(in-package #:hexmaw)

;;; Talking to the townsfolk (townsfolk.lisp): E opens a DIALOGUE-PANEL, a menu over the frozen
;;; world (*GAME-STATE* :TALK), with the townsperson's name, what they say, and a button for
;;; each thing they offer. What that is comes from their role and the settlement (settlement.lisp):
;;; the shopkeeper sells and buys potions and sells the glyphs the player doesn't know, the priest
;;; heals, restores mana and blesses, the trainer raises the player's maxima, the quest-giver offers
;;; a quest into the wing, and a guard takes fines and, for the Free Company, bribes. A click acts
;;; and re-shows the panel (*MENU-REFRESH*), since an Alloy panel lays itself out once.

(defvar *talk-page* :main
  "Which page of the talk is up: :MAIN, or :GLYPHS for the shopkeeper's glyphs.")
(defvar *talk-note* NIL "A line under the greeting after something was tried: \"You can't afford that.\"")

(defparameter *training-steps* '(:health 10 :mana 10 :stamina 15) "What one step of training adds to each maximum.")
(defparameter *training-limit* 3 "Steps of each the trainer gives.")
(defparameter *training-step-cost* 0.6 "How much dearer each step is than the one before, as a share of the first.")

(defun start-talk (townsfolk &optional (page :main))
  "Open the talk with TOWNSFOLK, who turns to the player."
  (when (and (eq *game-state* :playing) *player*)
    (unless (dead townsfolk)
      (face-target townsfolk 0.0 *player*))
    (setf *talk-target* townsfolk
          *talk-page* page
          *talk-note* NIL
          *game-state* :talk
          ;; Another townsperson's panel may still be up.
          *menu-refresh* T)
    (give-captive-gift townsfolk)
    (note-encounter-talk townsfolk)
    (release-mouse *player*)))

(defun end-talk ()
  (when (eq *game-state* :talk)
    (setf *game-state* :playing
          *talk-target* NIL)
    (when *player* (capture-mouse *player*))))

(defun talk-note (format-control &rest args)
  "Say FORMAT-CONTROL with ARGS under the greeting, and show the panel again."
  (setf *talk-note* (apply #'format NIL format-control args)
        *menu-refresh* T))

(defun spend (amount)
  "Take AMOUNT gold from the player's bag, or say they can't afford it. True if it was paid."
  (cond ((<= amount 0) T)
        ((take-item *player* :gold amount)
         (setf *menu-refresh* T)
         T)
        (T (talk-note "You can't afford that: ~d gold." amount)
           NIL)))

;;; Services.

(defun seller-faction (&optional (settlement *settlement*))
  "The faction of the townsperson talked to, whose standing sets prices (PRICE): its quarter's, or
the watch's."
  (if (typep *talk-target* 'townsfolk)
      (townsfolk-faction *talk-target*)
      (settlement-faction settlement)))

(defun refusing-p (&optional (who *talk-target*))
  "True if WHO, one of the townsfolk, offers the player nothing: the watch hunts them, they sacked
the town, or WHO's faction hates them, when only the shop will still deal (at *HATED-MARKUP*)."
  (and *settlement*
       (or (settlement-hostile *settlement*) (eq (sacked-by *settlement*) :player)
           (and who (eq (faction-standing (townsfolk-faction who)) :hated) (not (typep who 'shopkeeper))))))

;;; Boons: what standing buys beyond prices, each used once a run (deeds of no standing, so the
;;; ledger keeps them). Trusted, each faction's own: the Temple blesses free once, the Company's
;;; back room sells one found item, and the Deepwardens mark the way down on the next level's map
;;; as the player leaves (SETTLE-DEPARTURE). Honoured, the faction's best service free once: the
;;; Temple's full restore, the Wardens' training step, the Company's goods.

(defun boon-ready-p (id faction)
  "True if boon ID of FACTION is the player's to use: trusted with it (honoured for :HONOURED-GIFT),
and not used yet. Every town has all three factions' quarters, so any of them may give one."
  (and *settlement* *player*
       (if (eq id :honoured-gift)
           (eq (faction-standing faction) :honoured)
           (at-least-trusted-p faction))
       (not (deed-done-p *player* id (and (eq id :honoured-gift) faction)))))

(defun temple-blessing-p () (boon-ready-p :temple-blessing :ashen-temple))
(defun back-room-p () (and (boon-ready-p :company-back-room :free-company) (back-room-item)))
(defun honoured-gift-p (faction) (boon-ready-p :honoured-gift faction))

(defun use-boon (id faction)
  (do-deed *player* id :faction faction :key (and (eq id :honoured-gift) faction) :quiet T))

(defparameter *back-room-price* 160 "Gold the Company's back-room item costs at the first depth.")

(defun back-room-item ()
  "The item in the Company's back room: a found one, never plain (MAKE-HOARD-LOOT), from the
settlement's seed, so a load offers the same."
  (let ((s *settlement*))
    (or (back-room-cache s)
        (setf (back-room-cache s)
              (make-hoard-loot (sb-ext:seed-random-state (logxor (settlement-seed s) #xBAC4)))))))

(defun buy-back-room ()
  (let ((stack (copy-stack (back-room-item))))
    (cond ((null (position NIL (inventory *player*))) (talk-note "You've no room for it."))
          ((spend (price :back-room :base *back-room-price*))
           (give-stack *player* stack)
           (use-boon :company-back-room :free-company)
           (talk-note "Bought ~a. You didn't get it from me." (loot-title stack))))))

(defun goods-price (kind)
  "What KIND costs at the shop: nothing while the Company's honoured gift is the player's."
  (if (honoured-gift-p :free-company) 0 (price kind)))

(defun buy-item (kind)
  (let ((stock (settlement-stock *settlement*))
        (gift (honoured-gift-p :free-company)))
    (cond ((<= (getf stock kind 0) 0) (talk-note "Sold out."))
          ((zerop (give-item *player* kind)) (talk-note "You've no room for it."))
          ((not (spend (goods-price kind))) (take-item *player* kind 1))
          (T (decf (getf (settlement-stock *settlement*) kind))
             (when gift (use-boon :honoured-gift :free-company))
             (talk-note "~:[Bought~;On the house:~] a ~(~a~)." gift (item-property kind :name))))))

(defun sell-item (kind)
  ;; Taken first, since its cell may be the room the coins need.
  (when (take-item *player* kind 1)
    (let ((paid (max 1 (round (* *sell-share* (price kind))))))
      (cond ((< (item-room *player* :gold) paid)
             (give-item *player* kind)
             (talk-note "You've no room for the coins."))
            (T (give-item *player* :gold paid)
               (incf (getf (settlement-stock *settlement*) kind 0))
               (talk-note "Sold a ~(~a~) for ~d gold." (item-property kind :name) paid))))))

(defun shop-glyphs (player)
  "The glyphs the shop has for PLAYER: every one teaching an effect they don't know yet."
  (remove-if (lambda (kind) (member (pickup-property kind :teaches) (known-effects player)))
             (glyph-kinds)))

(defun glyph-price () (price :glyph))

(defun buy-glyph (kind)
  "Teach the player glyph KIND for its price: knowledge, so it takes no room in the bag."
  (when (spend (glyph-price))
    (learn-glyph *player* kind)
    (talk-note "You learn the glyph of ~a. Forge it at an altar." (pickup-property kind :name))))

(defun show-talk-page (page)
  (setf *talk-page* page
        *talk-note* NIL
        *menu-refresh* T))

(defun loot-item (kind)
  "Take one from a dead shopkeeper's stall."
  (let ((stock (settlement-stock *settlement*)))
    (cond ((<= (getf stock kind 0) 0) (talk-note "There's none left."))
          ((zerop (give-item *player* kind)) (talk-note "You've no room for it."))
          (T (decf (getf (settlement-stock *settlement*) kind))
             (talk-note "Took a ~(~a~)." (item-property kind :name))))))

(defun heal-price () (price :heal :base (* (getf *base-prices* :heal) (- (max-health *player*) (health *player*)))))
(defun mana-price () (price :mana :base (* (getf *base-prices* :mana) (- (max-mana *player*) (mana *player*)))))

(defun priest-heal ()
  (when (spend (heal-price))
    (setf (health *player*) (max-health *player*))
    (flash-resource *player* :health)
    (talk-note "Your wounds close.")))

(defun priest-restore-mana ()
  (when (spend (mana-price))
    (setf (mana *player*) (max-mana *player*))
    (flash-resource *player* :mana)
    (talk-note "Your mind clears.")))

(defun bless-price () (if (temple-blessing-p) 0 (price :bless)))

(defun blessing-refused-p ()
  "True if the priest won't bless the player: distrusted or worse."
  (member (faction-standing :ashen-temple) '(:distrusted :hated)))

(defun priest-restore-all ()
  "The Temple's honoured gift: body and mind restored, free."
  (use-boon :honoured-gift :ashen-temple)
  (setf (health *player*) (max-health *player*)
        (mana *player*) (max-mana *player*))
  (flash-resource *player* :health)
  (talk-note "Your wounds close and your mind clears. The Temple asks nothing for it."))

(defun priest-bless ()
  (when (and (not (blessing-refused-p)) (spend (bless-price)))
    (when (temple-blessing-p) (use-boon :temple-blessing :ashen-temple))
    (setf (blessed *player*) *bless-time*)
    (talk-note "Blessed: every blow does ~d% less to you for ~d minutes of play, down the stairs too."
               (round (* 100 (- 1 *bless-scale*))) (round *bless-time* 60))))

(defun blessing-scale (player)
  "What a blow does to PLAYER, as a share of its damage: less while blessed."
  (if (< 0 (blessed player)) *bless-scale* 1.0))

(defun training-price (stat)
  "What the next step of STAT costs: nothing while the Wardens' honoured gift is the player's."
  (if (honoured-gift-p :deepwardens)
      0
      (let ((steps (getf (settlement-trained *settlement*) stat 0)))
        (price :training :base (* (getf *base-prices* :training) (+ 1 (* *training-step-cost* steps)))))))

(defun train (stat)
  (let ((steps (getf (settlement-trained *settlement*) stat 0))
        (amount (getf *training-steps* stat)))
    (cond ((<= *training-limit* steps) (talk-note "That's all I can teach you of that."))
          ((spend (training-price stat))
           (when (honoured-gift-p :deepwardens) (use-boon :honoured-gift :deepwardens))
           (incf (getf (settlement-trained *settlement*) stat 0))
           (ecase stat
             (:health (incf (max-health *player*) amount) (incf (health *player*) amount))
             (:mana (incf (max-mana *player*) amount) (incf (mana *player*) amount))
             (:stamina (incf (max-stamina *player*) amount) (incf (stamina *player*) amount)))
           (talk-note "Your ~(~a~) rises by ~d." stat amount)))))

(defun pay-fine ()
  (when (spend (settlement-fine *settlement*))
    (calm-watch)
    (talk-note "Paid. Mind yourself.")))

(defun refuse-fine ()
  (end-talk)
  (watch-turns-hostile "Then you'll pay in blood!"))

(defun asking-fine-p (&optional (who *talk-target*))
  "True while WHO, the one talked to, is a guard of the watch asking the fine: there, leaving is refusing."
  (and who (typep who 'guard) (watch-p who) (not (dead who)) *settlement* (settlement-fine *settlement*)))

(defun escape-talk ()
  "Esc while talking: walk off, which refuses a fine being asked."
  (if (asking-fine-p) (refuse-fine) (end-talk)))

(defun bribe-price ()
  (max 1 (round (* *bribe-share* (or (settlement-fine *settlement*) (fine-amount))))))

(defun pay-bribe ()
  (when (spend (bribe-price))
    (calm-watch)
    (talk-note "Never saw a thing.")))

;;; The panel.

(defclass dialogue-panel (menu-panel) ())

(defparameter *dialogue-widths* '(760 1100)
  "Least and most UI units the dialogue's column is wide: wide enough for its title and every
button's label (as measured in the menu font, MENU-TEXT-WIDTH), within these.")

(defmethod panel-width ((panel dialogue-panel))
  ;; "Corwin the Lamp, the quest giver" ran past 640 at the title's size (MENU-TITLE, 32), and
  ;; a button's label has its margins (1 a side) and some air.
  (destructuring-bind (least most) *dialogue-widths*
    (ceiling (min most (max least
                            (+ 24 (menu-text-width (panel-title panel) 32))
                            (loop for (label) in (panel-buttons panel)
                                  when (stringp label) maximize (+ 30 (menu-text-width label 20))))))))

;; A shopkeeper the player stands well with offers nine buttons under four or more rows of text:
;; at a menu's 48 a row, that ran off the bottom of a 720-row screen.
(defmethod panel-row-height ((panel dialogue-panel)) 40)

(defmethod panel-title ((panel dialogue-panel))
  (let ((who *talk-target*))
    (cond ((null who) "")
          ((dead who) "An abandoned stall")
          (T (let ((title (copy-seq (townsfolk-title who))))
               (when (plusp (length title)) (setf (char title 0) (char-upcase (char title 0))))
               title)))))

(defun talk-greeting (who)
  (cond ((dead who) "The stall's goods lie where they were left.")
        ((and (typep who 'guard) (settlement-fine *settlement*))
         (format NIL "That's ~d gold for your trouble." (settlement-fine *settlement*)))
        ((and (typep who 'guard) (settlement-hostile *settlement*)) "You've a nerve.")
        ((eq (sacked-by *settlement*) :player) "Murderer. Get away from me.")
        ((settlement-hostile *settlement*) "Not while the watch wants you.")
        ((eq (faction-standing (townsfolk-faction who)) :hated)
         (if (typep who 'shopkeeper) "I'll take your coin. It'll cost you extra." "Get away from me."))
        ((and (typep who 'priest) (blessing-refused-p) (eq *talk-page* :main))
         "I'll heal you if you pay. I don't bless troublemakers.")
        ((eq (settlement-condition *settlement*) :sacked)
         (if (typep who 'commoner) "They came up out of the undercroft. Few of us got away." "Few of us left. I'll sell what's left, if you've coin."))
        ((and (eq (settlement-condition *settlement*) :besieged) (typep who '(or guard commoner)))
         "The undercroft keeps coming at the gates. Watch yourself.")
        ((typep who 'guard) (format NIL (greeting who) (faction-name (townsfolk-faction who))))
        ((eq *talk-page* :work) (work-greeting who))
        ((and (typep who 'shopkeeper) (eq *talk-page* :sell))
         (if (some (lambda (kind) (< 0 (kind-total *player* kind))) *shop-goods*)
             "I'll take what you've no use for, at a fair price. Fair to me."
             "You've nothing I want."))
        ((and (typep who 'shopkeeper) (eq *talk-page* :glyphs))
         (if (shop-glyphs *player*)
             "Glyphs, carved by the deep folk. Learn one, and the spellforge works its effect for you."
             "You know every glyph I've ever had."))
        (T (greeting who))))

(defvar *prose-width* 640 "UI units a row of the dialogue's text has: its panel's width, as PANEL-LINES runs.")

(defun prose-lines (text &optional label)
  "TEXT, after LABEL and a colon, as stat rows of text alone, left-aligned and wrapped to
*PROSE-WIDTH* in the menu font at a stat's size (WRAP-TO-WIDTH, menu.lisp); no rows for no text."
  (let ((text (if label (format NIL "~a: ~a" label text) text)))
    (unless (string= text "")
      (loop for row in (wrap-to-width text *prose-width* 20)
            collect (list row "")))))

(defmethod panel-lines :around ((panel dialogue-panel))
  ;; The column is the backdrop's middle cell, less its margins (5 a side).
  (let ((*prose-width* (- (panel-width panel) 10)))
    (call-next-method)))

(defmethod panel-lines ((panel dialogue-panel))
  (let ((who *talk-target*))
    (when who
      (append (prose-lines (talk-greeting who))
              (when (and (typep who 'guard) (not (dead who)) (watch-p who))
                (prose-lines (faction-property :rule-text) "The rule"))
              (when (and (typep who 'quest-giver) (settlement-quest *settlement*))
                (prose-lines (quest-summary (settlement-quest *settlement*)) "Quest"))
              (when *talk-note* (prose-lines *talk-note*))
              (list (list "Your gold" (princ-to-string (gold *player*)))
                    (let ((faction (townsfolk-faction who)))
                      (list (format NIL "Standing with ~a" (faction-name faction))
                            (standing-word (faction-reputation *player* faction)))))))))


(defun row (label action &rest args)
  "A button: LABEL, formatted with ARGS, that calls ACTION, a function name or closure."
  (list (apply #'format NIL label args) action))

(defmethod panel-buttons ((panel dialogue-panel))
  (let ((who *talk-target*) (s *settlement*))
    (append
     (cond
       ((null who) ())
       ((dead who)
        (loop for kind in *shop-goods*
              collect (let ((kind kind))
                        (row "Take a ~(~a~) (~d left)" (lambda () (loot-item kind)) (item-property kind :name)
                             (getf (settlement-stock s) kind 0)))))
       ((and (typep who 'guard) (not (watch-p who))) ())
       ((typep who 'guard)
        (cond ((settlement-fine s)
               (append (list (row "Pay the fine (~d gold)" 'pay-fine (settlement-fine s)))
                       (when (faction-property :bribable)
                         (list (row "Slip them something instead (~d gold)" 'pay-bribe (bribe-price))))
                       (list (row "Refuse" 'refuse-fine))))
              ((bribable-p who) (list (row "Buy them off (~d gold)" 'pay-bribe (bribe-price))))))
       ((refusing-p who) ())
       ((eq *talk-page* :work) (work-buttons who))
       ((and (typep who 'shopkeeper) (eq *talk-page* :glyphs))
        (append (loop for kind in (shop-glyphs *player*)
                      collect (let ((kind kind))
                                (row "Glyph of ~a, ~a: ~d gold" (lambda () (buy-glyph kind))
                                     (pickup-property kind :name) (pickup-property kind :about) (glyph-price))))
                (list (row "Back" (lambda () (show-talk-page :main))))))
       ;; Selling has a page of its own, as the glyphs do: with four goods, a row to buy and a row to
       ;; sell each ran the panel off the bottom of a 720-row screen.
       ((and (typep who 'shopkeeper) (eq *talk-page* :sell))
        (append (loop for kind in *shop-goods*
                      when (< 0 (kind-total *player* kind))
                        collect (let ((kind kind))
                                  (row "Sell a ~(~a~): ~d gold" (lambda () (sell-item kind)) (item-property kind :name)
                                       (max 1 (round (* *sell-share* (price kind)))))))
                (list (row "Back" (lambda () (show-talk-page :main))))))
       ((typep who 'shopkeeper)
        (append (let ((glyphs (shop-glyphs *player*)))
                  (when glyphs
                    (list (row "Glyphs for the spellforge (~d you don't know)" (lambda () (show-talk-page :glyphs))
                               (length glyphs)))))
                (loop for kind in *shop-goods*
                      collect (let ((kind kind))
                                (if (honoured-gift-p :free-company)
                                    (row "Take a ~(~a~) as a gift (~d left)" (lambda () (buy-item kind))
                                         (item-property kind :name) (getf (settlement-stock s) kind 0))
                                    (row "Buy a ~(~a~): ~d gold (~d left)" (lambda () (buy-item kind))
                                         (item-property kind :name) (price kind) (getf (settlement-stock s) kind 0)))))
                (when (back-room-p)
                  (list (row "From the back room: ~a, ~d gold" 'buy-back-room
                             (loot-title (back-room-item)) (price :back-room :base *back-room-price*))))
                (when (some (lambda (kind) (< 0 (kind-total *player* kind))) *shop-goods*)
                  (list (row "Sell to them" (lambda () (show-talk-page :sell)))))
                (work-row who)))
       ((typep who 'priest)
        (append (when (and (honoured-gift-p :ashen-temple)
                           (or (< (health *player*) (max-health *player*)) (< (mana *player*) (max-mana *player*))))
                  (list (row "Heal me and restore my mana (free)" 'priest-restore-all)))
                (when (< (health *player*) (max-health *player*))
                  (list (row "Heal my wounds: ~d gold" 'priest-heal (heal-price))))
                (when (< (mana *player*) (max-mana *player*))
                  (list (row "Restore my mana: ~d gold" 'priest-restore-mana (mana-price))))
                (unless (blessing-refused-p)
                  (list (row "~:[Bless me~;Renew my blessing~] (~d% less harm, ~d min): ~:[~d gold~;free~]"
                             'priest-bless (plusp (blessed *player*)) (round (* 100 (- 1 *bless-scale*)))
                             (round *bless-time* 60) (temple-blessing-p) (price :bless))))
                (work-row who)))
       ((typep who 'trainer)
        (append (loop for (stat amount) on *training-steps* by #'cddr
                      collect (let ((stat stat))
                                (if (<= *training-limit* (getf (settlement-trained s) stat 0))
                                    (row "~:(~a~): fully trained" (lambda () (train stat)) stat)
                                    (row "Train ~(~a~) (+~d): ~:[~d gold~;~*free~]" (lambda () (train stat))
                                         stat amount (honoured-gift-p :deepwardens) (training-price stat)))))
                (work-row who)))
       ((typep who 'quest-giver) (quest-buttons s)))
     ;; A guard asking a fine has Refuse instead, and Esc refuses (ESCAPE-TALK).
     (unless (asking-fine-p who)
       (list (row "Leave" 'end-talk))))))

;;; Quests: the quest-giver's one quest, into the settlement's own wing, claimed back in town.
;;; It is drawn the first time they are asked (ENSURE-QUEST), from the settlement's seed and the
;;; level as built, and kept on the settlement as a plist: :KIND, :STATE (:OFFERED, :ACTIVE,
;;; :CLAIMED), :REWARD and what its kind needs. A relic waits, hidden, on a spot deep in the wing
;;; (QUEST-PICKUP, pickups.lisp) until the quest is taken; a bounty counts the dead of one kind; holding
;;; the gate counts raids beaten off (townsfolk.lisp), and is done once the siege is broken: the wing
;;; has no raiders left, however they died.

(defparameter *quest-rewards* '(:relic 110 :bounty 30 :hold-gate 140)
  "Gold a quest pays at the first depth: the relic and holding the gate all told, a bounty per head.")
(defparameter *quest-reputation* 15 "Standing a quest done earns with the settlement's faction.")
(defparameter *bounty-most* 3 "Most heads a bounty asks for.")
(defparameter *gate-raids* 2 "Raids the gate must be held through.")

(defun quest-relic ()
  "The relic waiting in the wing, or NIL if there was no spot for one."
  (find-if (lambda (p) (typep p 'quest-pickup)) *pickups*))

(defun bounty-target ()
  "The kind of monster the wing has most of alive, and how many: a bounty's quarry."
  (let ((counts ()))
    (loop for c across *creatures*
          when (and (monster-p c) (not (dead c)) (not (in-settlement-p (location c))))
            do (incf (getf counts (type-of c) 0)))
    (loop with best = NIL and most = 0
          for (kind n) on counts by #'cddr
          when (< most n) do (setf best kind most n)
          finally (return (values best most)))))

(defun dead-count (kind)
  (count-if (lambda (c) (and (typep c kind) (monster-p c) (dead c))) *creatures*))

(defun ensure-quest (settlement)
  "The settlement's quest, drawn now if it has none yet."
  (or (settlement-quest settlement)
      (setf (settlement-quest settlement)
            (let* ((random (sb-ext:seed-random-state (logxor (settlement-seed settlement) #x9E57)))
                   (scale (gold-scale (settlement-depth-of settlement)))
                   (kinds (append (when (quest-relic) '(:relic))
                                  (when (bounty-target) '(:bounty))
                                  (when (and (eq (built-condition settlement) :besieged)
                                             (not (siege-broken-p settlement)))
                                    '(:hold-gate)))))
              (when kinds
                (let ((kind (nth (random (length kinds) random) kinds)))
                  (ecase kind
                    (:relic (list :kind :relic :state :offered :reward (round (* scale (getf *quest-rewards* :relic)))))
                    (:bounty (multiple-value-bind (target n) (bounty-target)
                               (let ((n (min n *bounty-most*)))
                                 (list :kind :bounty :state :offered :target target :count n
                                       :reward (round (* scale n (getf *quest-rewards* :bounty)))))))
                    (:hold-gate (list :kind :hold-gate :state :offered :count *gate-raids*
                                      :reward (round (* scale (getf *quest-rewards* :hold-gate))))))))))))

(defun quest-progress (quest)
  "How far QUEST has got, and how far it must."
  (ecase (getf quest :kind)
    (:relic (values (min 1 (kind-total *player* :relic)) 1))
    (:bounty (values (min (getf quest :count) (- (dead-count (getf quest :target)) (getf quest :baseline 0)))
                     (getf quest :count)))
    (:hold-gate (values (if (siege-broken-p *settlement*)
                            (getf quest :count)
                            (min (getf quest :count) (- (raids-held *settlement*) (getf quest :baseline 0))))
                        (getf quest :count)))))

(defun quest-done-p (quest)
  (multiple-value-bind (now goal) (quest-progress quest) (<= goal now)))

(defun quest-summary (quest)
  (case (getf quest :state)
    (:kept (return-from quest-summary "You kept the reliquary, and the council knows it."))
    (:given (return-from quest-summary
              (format NIL "You sold the reliquary to ~a." (faction-name (getf quest :given-to))))))
  (let ((what (ecase (getf quest :kind)
                (:relic "Bring back the reliquary lost in the undercroft")
                (:bounty (format NIL "Kill ~d ~(~a~)~p in the undercroft" (getf quest :count)
                                 (substitute #\Space #\- (string (getf quest :target))) (getf quest :count)))
                (:hold-gate (format NIL "Hold the gates through ~d raids" (getf quest :count))))))
    (case (getf quest :state)
      (:offered (format NIL "~a. ~d gold." what (getf quest :reward)))
      (:active (multiple-value-bind (now goal) (quest-progress quest)
                 (format NIL "~a: ~d of ~d." what now goal)))
      (T (format NIL "~a: done." what)))))

(defun accept-quest ()
  (let ((quest (settlement-quest *settlement*)))
    (setf (getf quest :state) :active)
    (case (getf quest :kind)
      (:bounty (setf (getf quest :baseline) (dead-count (getf quest :target))))
      (:hold-gate (setf (getf quest :baseline) (raids-held *settlement*))))
    (setf (settlement-quest *settlement*) quest)
    (talk-note "Good. Come back when it's done.")))

(defun claim-quest ()
  (let* ((quest (settlement-quest *settlement*))
         (relic (eq :relic (getf quest :kind)))
         (reward (getf quest :reward)))
    ;; The relic first, since its cell may be the room the reward needs.
    (when relic
      (take-item *player* :relic 1))
    (cond ((< (item-room *player* :gold) reward)
           (when relic (give-item *player* :relic))
           (talk-note "Make room in your bag for ~d gold first." reward))
          (T (setf (getf quest :state) :claimed
                   (settlement-quest *settlement*) quest)
             (give-item *player* :gold reward)
             (talk-note "As promised: ~d gold.~@[ ~a~]" reward
                        (do-deed *player* :quest-claimed :amount *quest-reputation* :quiet T))))))

(defun quest-buttons (settlement)
  (let ((quest (ensure-quest settlement)))
    (case (and quest (getf quest :state))
      ((NIL) (setf *talk-note* (or *talk-note* "Nothing for you today.")) ())
      (:offered (list (row "Take the job" 'accept-quest)))
      (:active (if (quest-done-p quest)
                   (list (row "It's done (~d gold)" 'claim-quest (getf quest :reward)))
                   ()))
      (T ()))))

;;; Leaving the settlement: what the player leaves behind is a deed too, settled as they take the
;;; stairs (DESCEND), before what they carry is taken down, and told on arriving below
;;; (*ARRIVAL-NOTE*, ANNOUNCE-SETTLEMENT). Then the Deepwardens' boon: a player they trust finds the
;;; way down marked on the next level's map (MARK-WAY-DOWN, on arrival).

(defun settle-departure (player)
  "PLAYER takes the settlement's stairs: the deeds of what they leave, and the Wardens' map."
  (let ((s *settlement*) (lines ()))
    (when s
      (flet ((deed (id &optional (faction (settlement-faction s)) key)
               (when (do-deed player id :faction faction :key key :quiet T)
                 (push (format NIL "You ~a (~a ~@d)." (deed-property id :text) (faction-name faction)
                               (deed-property id :standing))
                       lines))))
        (let ((quest (settlement-quest s))
              (watch (and (settlement-guards) (not (eq (settlement-condition s) :sacked)))))
          ;; The rule kept: a watch with a rule, which counted no crime of theirs.
          (when (and watch (faction-property :rule s) (zerop (settlement-crimes s)))
            (deed :kept-rule))
          (when (and quest (eq (getf quest :state) :active))
            (cond ((and (eq (getf quest :kind) :relic) (plusp (kind-total player :relic)))
                   ;; Carried off down the stairs: kept.
                   (deed :kept-relic))
                  ((quest-done-p quest))
                  (T (deed (if (and (eq (getf quest :kind) :hold-gate) watch) :abandoned-siege :job-undone)))))
          ;; A quarter's job taken and not brought back.
          (loop for (faction state) on (settlement-jobs s) by #'cddr
                when (eq state :active) do (deed :job-undone faction faction))
          (when (at-least-trusted-p :deepwardens player)
            (do-deed player :wardens-map :faction :deepwardens :key (1+ *run-depth*) :quiet T)
            (push "The Deepwardens have marked the way down on your map." lines)))))
    (setf *arrival-note* (nreverse lines))))

(defun mark-way-down (player)
  "Reveal the way down (the exit's block, or the arena's) on the automap, if the Deepwardens
promised PLAYER this level's (SETTLE-DEPARTURE)."
  (when (deed-done-p player :wardens-map *run-depth*)
    (cond ((plusp (length *level-exits*)) (setf (revealed (cdr (aref *level-exits* 0))) T))
          (*arena* (setf (revealed (arena-block *arena*)) T)))))

;;; The quarters' jobs: each keeper has one, and each harms its faction's rival, so taking it is
;;; siding (*JOBS*). Its item waits hidden until the job is taken (JOB-PICKUP, pickups.lisp): the
;;; Temple's offering on its dais, the Company's ledger on its counter, the Company's contraband in
;;; the wing. Lifting the offering or the ledger costs its owner at once, and is theft if the watch
;;; sees it (a crime under the Temple's and the Wardens' rule) or its own guards do (they take it
;;; up, PROVOKE-QUARTER); handing over the contraband exposes the Company. Done, the job is a deed
;;; with the keeper's faction, whose rivals lose by it as by any gain.

(defparameter *job-reward* 90 "Gold a quarter's job pays at the first depth.")
(defparameter *relic-gift-share* 0.5 "Of the council's reward, what a quarter pays for its reliquary.")

(defun job-state (faction) (getf (settlement-jobs *settlement*) faction))
(defun job-reward () (round (* *job-reward* (gold-scale (settlement-depth-of *settlement*)))))

(defun job-pickup-of (faction)
  (find-if (lambda (p) (and (typep p 'job-pickup) (eq (job-faction p) faction))) *pickups*))

(defun job-offered-p (faction)
  "True if FACTION's keeper has its job to give: its item was placed (not in a sacked town)."
  (and *settlement* (job faction) (job-pickup-of faction) T))

(defun job-active-p (faction)
  (and *settlement* (eq (job-state faction) :active)))

(defun job-item-p (kind)
  (find kind *jobs* :key (lambda (entry) (getf (rest entry) :item))))

(defun relic-giftable-p (who)
  "True if WHO, a quarter's keeper not of the watch's faction, would take the council's reliquary."
  (let ((quest (settlement-quest *settlement*)))
    (and (keeper-p who) (not (watch-p who))
         quest (eq (getf quest :kind) :relic) (eq (getf quest :state) :active)
         (plusp (kind-total *player* :relic)))))

(defun work-row (who)
  "The keeper's main page's row to its work page, if there is work or a reliquary to talk of."
  (let ((faction (townsfolk-faction who)))
    (when (and (keeper-p who) (or (job-offered-p faction) (relic-giftable-p who) (letter-business-p who)))
      (list (row "Ask about work" (lambda () (show-talk-page :work)))))))

(defun work-greeting (who)
  (let* ((faction (townsfolk-faction who)) (job (job faction)))
    (format NIL "~{~a~^ ~}"
            (remove NIL
             (list
            (case (job-state faction)
              ((NIL) (and (job-offered-p faction) (getf job :ask)))
              (:active (if (plusp (kind-total *player* (getf job :item)))
                           "You have it? Hand it over."
                           "Come back when it's done."))
              (:claimed "Good work. I won't forget it."))
            (and (relic-giftable-p who)
                 "Is that the council's reliquary? We'd pay for it. The council doesn't have to know.")
            (letter-greeting who))))))

(defun work-buttons (who)
  (let* ((faction (townsfolk-faction who)) (job (job faction)))
    (append (case (job-state faction)
              ((NIL) (when (job-offered-p faction)
                       (list (row "Take the job (~d gold)" (lambda () (accept-job faction)) (job-reward)))))
              (:active (when (plusp (kind-total *player* (getf job :item)))
                         (list (row "Hand over the ~(~a~) (~d gold)" (lambda () (claim-job faction))
                                    (item-property (getf job :item) :name) (job-reward))))))
            (when (relic-giftable-p who)
              (list (row "Sell them the reliquary (~d gold)" (lambda () (give-relic who)) (relic-gift-price))))
            (letter-buttons who)
            (list (row "Back" (lambda () (show-talk-page :main)))))))

(defun accept-job (faction)
  (setf (getf (settlement-jobs *settlement*) faction) :active)
  (talk-note "Good. Don't get caught."))

(defun witnesses (people)
  "Those of PEOPLE alive who see the player now (SEES-TARGET-P)."
  (remove-if-not (lambda (c) (and (not (dead c)) (sees-target-p c *player*))) people))

(defun job-harm (faction)
  "FACTION's job hurts its target: the harm's deed, told."
  (let ((job (job faction)))
    (do-deed *player* (getf job :harm) :faction (getf job :target) :quiet T)))

(defun claim-job (faction)
  (let* ((job (job faction)) (item (getf job :item)) (reward (job-reward)))
    (take-item *player* item 1)
    (cond ((< (item-room *player* :gold) reward)
           (give-item *player* item)
           (talk-note "Make room in your bag for ~d gold first." reward))
          (T (setf (getf (settlement-jobs *settlement*) faction) :claimed)
             (give-item *player* :gold reward)
             (let ((before (copy-list (reputation *player*))))
               (when (eq (getf job :when) :deliver) (job-harm faction))
               (do-deed *player* :job-done :faction faction :key faction :quiet T)
               (talk-note "As agreed: ~d gold. ~a" reward
                          (standing-changes-text *player* (standing-changes *player* before))))))))

(defun relic-gift-price ()
  (round (* *relic-gift-share* (getf (settlement-quest *settlement*) :reward))))

(defun give-relic (who)
  "Hand the council's reliquary to WHO's faction instead: its standing and some gold, and if the
watch sees it, the council's loss."
  (let ((quest (settlement-quest *settlement*))
        (faction (townsfolk-faction who))
        (paid (relic-gift-price)))
    (take-item *player* :relic 1)
    (if (< (item-room *player* :gold) paid)
        (progn (give-item *player* :relic) (talk-note "Make room in your bag for ~d gold first." paid))
        (let ((before (copy-list (reputation *player*)))
              (seen (witnesses (settlement-guards))))
          (setf (getf quest :state) :given
                (getf quest :given-to) faction
                (settlement-quest *settlement*) quest)
          (give-item *player* :gold paid)
          (do-deed *player* :relic-given :faction faction :quiet T)
          (when seen (do-deed *player* :relic-taken :quiet T))
          (talk-note "~:[~;The watch saw you. ~]~a" seen
                     (standing-changes-text *player* (standing-changes *player* before)))))))

;; The reliquary kept: used, it restores body and mind (its :USE, *ITEM-KINDS*), and the council
;; knows it was kept.
(defmethod use-item ((use (eql :restore)) player kind)
  (declare (ignore kind))
  (setf (health player) (max-health player)
        (mana player) (max-mana player))
  (flash-resource player :health)
  (play-sound :potion-drink)
  (let ((quest (and *settlement* (settlement-quest *settlement*))))
    (when (and quest (eq (getf quest :kind) :relic) (eq (getf quest :state) :active))
      (setf (getf quest :state) :kept
            (settlement-quest *settlement*) quest)
      (noting-standing (lambda () (do-deed player :kept-relic :quiet T)))))
  T)

(defmethod consumable-lines ((use (eql :restore)))
  (list "Open it to restore all your health and mana. It works once."
        "The council wants it back. Keeping it will cost you their trust."))
