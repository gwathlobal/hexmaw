(in-package #:hexmaw)

;;; A boss fight's log: from the moment the arena's gate drops (SEAL-ARENA) to the boss's death or
;;; the player's, a tally kept on the arena (ARENA-FIGHT) and saved with the run, then one readable
;;; record appended to *FIGHT-LOG-NAME* in the user directory: the seeds, the boss and its powers,
;;; how long it took, the damage dealt by weapon and spell, the damage taken by what dealt it, the
;;; moves the boss announced, when it enraged and how it ended. It is the game's own record of how
;;; the fights go, for tuning them.
;;;
;;; What dealt the damage is *DAMAGE-SOURCE* (creature.lisp), bound where it is known: a swing or a
;;; second blow (sword.lisp), an enchantment, a spell's effect (spells.lisp), a status's tick
;;; (magic.lisp), a storm's or a vortex's burn. The tally reads it at the two places every blow
;;; passes: HARMED on the boss (HURT and BURN both reach it) and HURT-PLAYER.

(defparameter *fight-log-name* "boss-fights.txt")

(defparameter *blow-labels*
  '(:sword "Sword" :shield "Shield bash" :spear "Spear" :haft "Spear sweep" :maul "Maul" :shake "Earthshake")
  "What the log calls each blow, by its name (weapons.lisp); a blow it doesn't know, by its name.")

(defun fight-log-file ()
  (merge-pathnames *fight-log-name* (user-directory)))

(defun fight-clock ()
  (if *player* (run-time *player*) 0.0))

(defun current-fight ()
  "The tally of the fight going on, or NIL."
  (and *arena* (sealed *arena*) (arena-fight *arena*)))

(defun start-fight-log (arena &key resumed)
  "Start ARENA's tally: its gate has just dropped, or (RESUMED) a save made before tallies were kept
was loaded sealed."
  (let ((boss (arena-boss arena)))
    (setf (arena-fight arena)
          (list :run-seed *run-seed* :level-seed *last-level-seed* :level *level*
                :kind (and boss (boss-kind boss)) :title (and boss (boss-title boss))
                :powers (and boss (mapcar (lambda (name) (boss-power-label boss name)) (boss-powers boss)))
                :start (fight-clock) :enraged NIL :resumed (and resumed T)
                :dealt () :taken () :moves ()))))

(defun tally (key label amount)
  "Add AMOUNT to LABEL's entry under KEY in the fight's tally, if a fight is going on."
  (let ((fight (current-fight)))
    (when (and fight (< 0 amount))
      (let ((entry (assoc label (getf fight key) :test #'equal)))
        (if entry
            (incf (second entry) amount)
            (setf (getf (arena-fight *arena*) key) (append (getf fight key) (list (list label amount)))))))))

(defun spell-label (spell)
  "SPELL's title, or the title of the spell it was made from (a beam's pulse, an overcharge)."
  (let* ((name (spell-name spell))
         (defined (and (symbolp name) (gethash name *spells*))))
    (spell-title (or defined spell))))

(defun source-label (source)
  "What the log calls SOURCE, a *DAMAGE-SOURCE*, or NIL."
  (typecase source
    (null NIL)
    (string source)
    (spell (spell-label source))
    (blow (let ((name (blow-name source)))
            (or (getf *blow-labels* name) (string-capitalize name))))
    (cons (if (eq (first source) :enchant)
              (format NIL "~a (enchantment)" (source-label (second source)))
              (princ-to-string source)))
    (T (princ-to-string source))))

(defun actor-label (actor)
  (typecase actor
    (boss (boss-title actor))
    (creature (let ((template (creature-template actor)))
                (if template (monster-title template) (string-capitalize (type-of actor)))))
    (player "Player")
    (keyword (string-capitalize actor))
    (T "Other")))

(defun note-fight-move (boss label)
  (when (and label (eq boss (and *arena* (arena-boss *arena*))))
    (tally :moves label 1)))

(defun note-fight-break (boss)
  "BOSS broke (stagger.lisp): when, from the fight's start."
  (let ((fight (current-fight)))
    (when (and fight (eq boss (arena-boss *arena*)))
      (setf (getf (arena-fight *arena*) :breaks)
            (append (getf fight :breaks) (list (- (fight-clock) (getf fight :start 0.0))))))))

(defun note-fight-enrage (boss)
  (let ((fight (current-fight)))
    (when (and fight (eq boss (arena-boss *arena*)))
      (setf (getf (arena-fight *arena*) :enraged) (fight-clock)))))

(defmethod harmed :after ((boss boss) amount by)
  (when (and (current-fight) (eq boss (arena-boss *arena*)))
    ;; HARMED comes after the health is taken: what went below nothing was never dealt.
    (let ((dealt (if (< (health boss) 0) (+ amount (health boss)) amount)))
      (tally :dealt (or (source-label *damage-source*) (actor-label by)) dealt))
    (when (dead boss)
      (end-fight-log :won))))

(defun note-fight-taken (amount by)
  "The player is about to lose AMOUNT health to BY (HURT-PLAYER)."
  (when (current-fight)
    (tally :taken
           (or (source-label *damage-source*)
               (if (and (typep by 'boss) (move by))
                   (move-label by (move by))
                   (actor-label by)))
           amount)))

(defun format-tally (stream entries)
  (format stream "~{~{~a ~d~}~^, ~}" (sort (copy-list entries) #'> :key #'second)))

(defun write-fight-record (fight result by)
  (let ((file (fight-log-file))
        (seconds (- (fight-clock) (getf fight :start 0.0))))
    (ensure-directories-exist file)
    (with-open-file (out file :direction :output :if-exists :append :if-does-not-exist :create)
      (multiple-value-bind (s m h day month year) (get-decoded-time)
        (declare (ignore s))
        (format out "~&~d-~2,'0d-~2,'0d ~2,'0d:~2,'0d  ~a (~a): ~a in ~,1f s~%"
                year month day h m (getf fight :title) (getf fight :kind)
                (ecase result (:won "won") (:died "died")) seconds))
      (format out "  run seed ~a, level seed ~a, ~(~a~) level~:[~;, resumed from a save made before fights were logged~]~%"
              (getf fight :run-seed) (getf fight :level-seed) (getf fight :level) (getf fight :resumed))
      (format out "  powers: ~{~a~^, ~}~@[; enraged at ~,1f s~]~%"
              ;; Labels; a tally saved before they were kept has the powers' names.
              (mapcar (lambda (p) (if (stringp p) p (power-label (find-power p)))) (getf fight :powers))
              (let ((at (getf fight :enraged))) (and at (- at (getf fight :start 0.0)))))
      (let ((dealt (getf fight :dealt)) (taken (getf fight :taken)))
        (format out "  dealt ~d: " (reduce #'+ dealt :key #'second))
        (format-tally out dealt)
        (format out "~%  taken ~d: " (reduce #'+ taken :key #'second))
        (format-tally out taken))
      (format out "~%  moves begun (a broken one begun again counts again): ")
      (format-tally out (getf fight :moves))
      (let ((breaks (getf fight :breaks)))
        (format out "~%  broken ~d time~:p~@[ (~,1f s), at ~{~,1f~^, ~} s~]"
                (length breaks) (and breaks (* (length breaks) *boss-break-time*)) breaks))
      (when (eq result :died)
        (format out "~%  killed by: ~a" (actor-label by)))
      (format out "~%~%"))))

(defun end-fight-log (result &optional by)
  "The fight is over, RESULT :WON or :DIED (to BY): append its record, once."
  (let ((fight (current-fight)))
    (when fight
      (setf (arena-fight *arena*) NIL)
      (handler-case (write-fight-record fight result by)
        (error (e) (v:warn :hexmaw "Couldn't write the boss fight's log: ~a" e))))))
