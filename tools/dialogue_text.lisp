;;;; Checks that every text the settlement's talk can show fits where it is drawn (src/dialogue.lisp),
;;;; in the running game, on the settlement's level as it is now: every townsperson, alive and dead,
;;;; on every page, at every standing step, with the watch calm, asking a fine and hostile, with and
;;;; without a long note, and for the quest-giver every quest in every state. Each state is checked
;;;; with MENU-TEXT-PROBLEMS and MENU-LAYOUT-PROBLEMS (menu.lisp). Needs tools/forge_text.lisp
;;;; (REFIT-MENU); tools/dialogue_text.sh loads both and builds each faction's town in each condition.

(in-package #:hexmaw)

(defvar *talk-text-results* () "(LABEL FAULTS) for each state that had any, newest first.")
(defvar *talk-text-states* 0)

(defun sweep-notes (who page)
  "Notes a talk with WHO on PAGE can show under its greeting: none, and the longest its actions
leave there."
  (cons NIL
        (cond ((eq page :work)
               (list "As agreed: 9999 gold. (the Ashen Temple +15, the Deepwardens -8, the Free Company -8)"
                     "You opened it. Don't expect thanks. 9999 gold and a mana potion"))
              ((dead who) (list "You've no room for it."))
              ((typep who 'shopkeeper)
               (list "You learn the glyph of lightning. Forge it at an altar."
                     "Bought Draining Seeker of Lightning. You didn't get it from me."
                     "You can't afford that: 9999 gold."))
              ((typep who 'priest)
               (list "Blessed: every blow does 25% less to you for 10 minutes of play, down the stairs too."
                     "Your wounds close and your mind clears. The Temple asks nothing for it."))
              ((typep who 'trainer) (list "That's all I can teach you of that." "You can't afford that: 9999 gold."))
              ((typep who 'quest-giver)
               (list "As promised: 9999 gold. (the Ashen Temple +15, the Deepwardens -8, the Free Company -8)"))
              ((typep who 'guard) (list "Paid. Mind yourself." "You can't afford that: 9999 gold."))
              (T ()))))

(defparameter *sweep-standings* '(0 -60 -20 20 60) "Standings to try: neutral, hated, distrusted, trusted, honoured.")

(defun talk-text-reset ()
  (setf *talk-text-results* () *talk-text-states* 0))

(defun talk-text-setup ()
  "Gold, goods to sell, and no glyph known, so every row a talk can show is there. Run it in
(GAME ...)."
  (setf (known-effects *player*) (copy-list *starting-effects*))
  (when (< (gold *player*) 5000) (give-item *player* :gold 9000))
  (dolist (kind *shop-goods*) (when (zerop (kind-total *player* kind)) (give-item *player* kind)))
  T)

(defun check-talk (label)
  (incf *talk-text-states*)
  (trial-alloy:hide-panel 'menu-panel)
  (trial:show (make-instance (state-menu)))
  (refit-menu)
  (let ((faults (append (menu-text-problems) (menu-layout-problems))))
    (when faults (push (list label faults) *talk-text-results*))
    faults))

(defun sweep-quests ()
  "Every quest the quest-giver can hold, in every state."
  (loop for kind in '(:relic :bounty :hold-gate)
        nconc (loop for state in '(:offered :active :claimed :kept :given)
                    collect (list :kind kind :state state :reward 9999 :count 3 :target 'riftwalker
                                  :baseline 0 :given-to :free-company))))

(defun talk-text-sweep ()
  "Check every talk on this settlement. Run it in (GAME ...); the faults found so far."
  (let ((s *settlement*)
        (reputation (copy-list (reputation *player*)))
        (quest (settlement-quest *settlement*)))
    (unwind-protect
         (dolist (who (remove-if-not (lambda (c) (typep c 'townsfolk)) (coerce *creatures* 'list)))
           (dolist (page '(:main :glyphs :sell :work))
             (dolist (standing *sweep-standings*)
               (dolist (note (sweep-notes who page))
                 (dolist (watch '(:calm :fine :hostile))
                   (setf (reputation *player*) (list (townsfolk-faction who) standing)
                         (settlement-fine s) (when (eq watch :fine) 9999)
                         (settlement-hostile s) (eq watch :hostile)
                         *talk-target* who *talk-page* page *talk-note* note *game-state* :talk)
                   (let ((label (format NIL "~a ~(~a ~a~) ~d ~a ~:[~;note~]" (townsfolk-title who) page watch
                                        standing (settlement-condition s) note)))
                     (if (typep who 'quest-giver)
                         (dolist (quest (sweep-quests))
                           (setf (settlement-quest s) quest)
                           (check-talk (format NIL "~a ~s" label quest)))
                         (check-talk label))))))))
      (setf (reputation *player*) reputation
            (settlement-quest s) quest
            (settlement-fine s) NIL
            (settlement-hostile s) NIL
            *talk-note* NIL *talk-target* NIL *game-state* :playing)))
  (length *talk-text-results*))

(defun talk-text-faults (&optional (limit 10))
  (let ((results (reverse *talk-text-results*)))
    (subseq results 0 (min limit (length results)))))
