;;;; Checks that every text the spellforge can show fits where it is drawn (src/forge.lisp), in
;;;; the running game: every delivery with every list of up to three effects (two for a weapon)
;;;; that can land where it does, each with its dials at their ends and each effect explained,
;;;; then made, shown, armed for Unweave or Disenchant and unweaved or disenchanted, on both tabs.
;;;; Each state is checked with MENU-TEXT-PROBLEMS and MENU-LAYOUT-PROBLEMS (menu.lisp). Load it
;;;; and run (FORGE-TEXT-SWEEP) in pieces from tools/forge_text.sh.

(in-package #:hexmaw)

(defvar *forge-text-results* () "(LABEL FAULTS) for each state that had any, newest first.")
(defvar *forge-text-states* 0 "States checked since the last FORGE-TEXT-RESET.")

(defparameter *sweep-specs*
  '((:damage :fire) (:damage :frost) (:damage :shock) (:heal) (:knockback) (:slow) (:drain) (:ward) (:absorb))
  "Each effect a draft may hold: its kind and, for damage, its element.")

(defparameter *sweep-dials* '(:max :min :mid :magnitude :time :area)
  "Where the dials go: all at the top, all at the bottom, halfway, or only one of them at its top.")

(defun forge-text-reset ()
  (setf *forge-text-results* () *forge-text-states* 0))

(defun forge-text-setup ()
  "Ready the player for a sweep: every effect known, dust and bag room to make with, mana enough
that no draft is refused for it, and the forge open. Run it in (GAME ...)."
  (setf (known-effects *player*)
        (remove-duplicates (append (known-effects *player*) (mapcar #'first *effect-kinds*) *forge-elements* (list :area))))
  (loop while (< (player-dust *player*) 5000)
        while (< 0 (give-item *player* :dust 999)))
  ;; A full three-digit pool, the longest the cost line's "you have" gets.
  (setf (max-mana *player*) 999
        (mana *player*) 999.0
        *forge-anywhere* T)
  (unless (eq *game-state* :forge) (open-forge))
  T)

(defun refit-menu ()
  "Lay out the menu pass's layouts now, as its next frame would, parents first."
  (labels ((walk (layout)
             (when (alloy:layout-needed-p layout) (alloy:refit layout))
             (alloy:do-elements (child layout)
               (when (typep child 'alloy:layout) (walk child)))))
    (walk (alloy:root (alloy:layout-tree (trial-alloy:ui))))))

(defun remake-forge ()
  "Put up a fresh forge panel now, as the menu controller would on its next tick, laid out."
  (trial-alloy:hide-panel 'menu-panel)
  (trial:show (make-instance 'forge-panel))
  (refit-menu)
  (trial-alloy:find-panel 'menu-panel))

(defun check-forge (label &optional (layout T))
  (incf *forge-text-states*)
  (let ((faults (append (menu-text-problems) (when layout (menu-layout-problems))
                        ;; Every hint the panel's controls can show must fit the hint row.
                        (let ((panel (trial-alloy:find-panel 'menu-panel)))
                          (when (typep panel 'forge-panel)
                            (mapcar (lambda (text) (list :hint-too-long text)) (forge-hint-problems panel)))))))
    (when faults
      (push (list label faults) *forge-text-results*))
    faults))

(defun sweep-effect (spec)
  (let ((effect (new-effect (first spec))))
    (when (second spec) (setf (draft-element effect) (second spec)))
    (clamp-effect effect *player*)))

(defun set-dials (effect state)
  (let* ((kind (draft-kind effect))
         (top-magnitude (kind-property kind :magnitude))
         (timing (kind-property kind :timing))
         (least-time (if (eq timing :status) 1 0))
         (top-time (if (eq timing :instant) 0 (kind-property kind :duration)))
         (top-area (if (self-kind-p kind) 0 (kind-property kind :area))))
    (flet ((dials (magnitude time area)
             (setf (draft-magnitude effect) (max 1 (round magnitude))
                   (draft-duration effect) (round time)
                   (draft-area effect) (/ (round (* 2 area)) 2))))
      (ecase state
        (:max (dials top-magnitude top-time top-area))
        (:min (dials 1 least-time 0))
        (:mid (dials (/ top-magnitude 2) (/ (+ least-time top-time) 2) (/ top-area 2)))
        (:magnitude (dials top-magnitude least-time 0))
        (:time (dials 1 top-time 0))
        (:area (dials 1 least-time top-area))))
    ;; Never past what the forge lets the player set (an area unknown, a status's least time).
    (clamp-effect effect *player*)))

(defun sweep-specs (draft count)
  "Every list of COUNT effect specs DRAFT may hold."
  (let ((specs (remove-if-not (lambda (spec) (member (first spec) (draft-kinds draft *player*))) *sweep-specs*)))
    (if (= count 1)
        (mapcar #'list specs)
        (loop for spec in specs
              nconc (mapcar (lambda (rest) (cons spec rest)) (sweep-specs draft (1- count)))))))

(defun put-draft (sink delivery specs)
  (setf *forge-tab* (if (eq sink :new) :spells :enchant))
  (let ((draft (make-instance 'forge-draft :sink sink :delivery delivery)))
    (setf (draft-effects draft) (mapcar #'sweep-effect specs)
          *forge-sink* sink *forge-draft* draft *forge-armed* NIL *forge-note* NIL *forge-about-index* 0
          (getf *forge-drafts* sink) draft)
    (incf *forge-revision*)
    draft))

(defun sweep-draft (sink delivery specs &key make)
  "Check the forge on a draft of SPECS: built, each dial state with each effect explained, and
with MAKE, made, shown, armed and destroyed."
  (let* ((draft (put-draft sink delivery specs))
         (label (format NIL "~(~a ~a ~s~)" (if (eq sink :new) :new (sink-title sink)) delivery specs))
         (panel (remake-forge)))
    (check-forge label)
    (dolist (state *sweep-dials*)
      (dolist (effect (draft-effects draft)) (set-dials effect state))
      (loop for index below (length (draft-effects draft))
            do (setf *forge-about-index* -1)
               (explain-effect panel index)
               (check-forge (format NIL "~a dials ~(~a~) explaining ~d" label state index) NIL)))
    ;; Built again on its top dials: a remake must hold what a dial can bring.
    (dolist (effect (draft-effects draft)) (set-dials effect :max))
    (incf *forge-revision*)
    (remake-forge)
    (check-forge (format NIL "~a remade at the top" label))
    (when (and make (null (draft-problem draft)))
      (forge-make)
      (remake-forge)
      (check-forge (format NIL "~a made" label))
      (forge-destroy)
      (remake-forge)
      (check-forge (format NIL "~a armed" label))
      (forge-destroy)
      (remake-forge)
      (check-forge (format NIL "~a destroyed" label)))))

(defun forge-text-sweep (&key (deliveries *forge-deliveries*) (counts '(1 2 3)) (make-every 1) weapons)
  "Sweep the Spells tab's DELIVERIES with drafts of COUNTS effects, making every MAKE-EVERYth, or
with WEAPONS, the Enchant tab's weapons. Run it in (GAME ...); it returns the faults found so far."
  (let ((n 0))
    (if weapons
        (dolist (weapon (carried-weapons *player*))
          (dolist (count '(1 2))
            (dolist (specs (sweep-specs (make-instance 'forge-draft :sink weapon) count))
              (sweep-draft weapon :projectile specs :make (zerop (mod (incf n) make-every))))))
        (dolist (delivery deliveries)
          (dolist (count counts)
            (dolist (specs (sweep-specs (make-instance 'forge-draft :sink :new :delivery delivery
                                                                    :effects (list (new-effect (if (eq delivery :self) :heal :damage))))
                                        count))
              (sweep-draft :new delivery specs :make (zerop (mod (incf n) make-every))))))))
  (length *forge-text-results*))

(defun forge-note-sweep ()
  "The notes a command leaves: an element or effect cycled with nothing else known, and a draft
too dear for the dust held."
  (let ((known (known-effects *player*)))
    (unwind-protect
         (progn
           (setf (known-effects *player*) (list :damage :fire :heal))
           (put-draft :new :projectile '((:damage :fire)))
           (forge-cycle-kind 0)
           (remake-forge)
           (check-forge "only damage known, effect cycled")
           (forge-cycle-element 0)
           (remake-forge)
           (check-forge "only fire known, element cycled")
           (put-draft :new :self '((:heal)))
           (forge-cycle-kind 0)
           (remake-forge)
           (check-forge "only heal known, self effect cycled"))
      (setf (known-effects *player*) known)))
  (length *forge-text-results*))

(defun forge-text-faults (&optional (limit 20))
  "The first LIMIT states with faults, oldest first."
  (let ((results (reverse *forge-text-results*)))
    (subseq results 0 (min limit (length results)))))
