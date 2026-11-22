(in-package #:hexmaw)

;;; What a monster is, as weapons.lisp has what a weapon is. A MONSTER-TEMPLATE is a kind of
;;; creature (the imp, the knight, the town's guard): its name, which is its class and, in lower
;;; case, what a spawn calls it, its sprite and strips, its numbers, its abilities, its sounds,
;;; what it resists and teaches and the gold it drops. What a kind does is its class's methods (the
;;; imp's pounce, the knight's charge), and that class holds only the state they need.
;;;
;;; DEFINE-MONSTER registers one by name and, redefined, changes that same object, so whatever
;;; holds it has the new one. A creature holds its template (CREATURE-TEMPLATE) and is made from
;;; it: each of the template's stats goes into the slot of that name as the creature is made,
;;; before initargs, and a slot it doesn't name keeps its class's initform. So what can change on
;;; one creature (an elite's health, a boss's reach) is its own, and a tick looks nothing up.
;;; Reloading a monster's file rebuilds the scene (DEFINES-ASSETS-P, dev.lisp), which makes its
;;; creatures afresh from the new definition.

(defun register-named (place name value)
  "PLACE, a plist, with NAME's value VALUE: in place if it has one, else at the end."
  (let ((cell (member name place)))
    (if cell
        (progn (setf (second cell) value) place)
        (append place (list name value)))))

(defclass monster-template ()
  ((name :initarg :name :reader monster-name :documentation "Its key, also its creatures' class.")
   (kind :initarg :kind :reader monster-kind :documentation "What a spawn calls it: \"gale-wraith\".")
   (title :initarg :title :reader monster-title :documentation "What the player is told it is: \"Gale Wraith\".")
   (strips :initarg :strips :reader monster-strips
           :documentation "Its strips' DEFINE-FX-ANIMATION names, all staged with each of its creatures.")
   (stats :initarg :stats :reader monster-stats
          :documentation "A plist of a creature's slot and a function of no arguments giving its value.")
   (sounds :initarg :sounds :reader monster-sounds :documentation "Its clips by event (CREATURE-SOUND).")
   (resists :initarg :resists :reader monster-resists
            :documentation "A plist of an element and the fraction less of its damage it takes; a
negative fraction, more (RESISTED, magic.lisp).")
   (teaches :initarg :teaches :reader monster-teaches :documentation "The effect it teaches (TAUGHT-EFFECT), or NIL.")
   (gold :initarg :gold :reader monster-gold
         :documentation "Coin one drops killed by the player, at the first depth (KILL-GOLD, pickups.lisp)."))
  (:documentation "A kind of creature (DEFINE-MONSTER)."))

(defvar *monster-templates* ()
  "Every monster template (DEFINE-MONSTER), a plist by name in the order they were defined.")

(defun find-monster (name &optional (errorp T))
  "The monster template named NAME, or NIL (with ERRORP NIL, else an error) if there is none."
  (or (and name (getf *monster-templates* name))
      (and errorp (error "No monster ~s." name))))

(defun monster-templates ()
  "Every monster template, in the order they were defined."
  (loop for (nil template) on *monster-templates* by #'cddr collect template))

(defun register-monster (name &rest initargs)
  "Make the template NAME from INITARGS, which are all of its slots', or change the one there is
to them."
  (let ((known (find-monster name NIL)))
    (if known
        (apply #'reinitialize-instance known initargs)
        (setf *monster-templates*
              (register-named *monster-templates* name (apply #'make-instance 'monster-template :name name initargs))))
    name))

;;; From template to creature.

(defgeneric kind-template (creature)
  (:documentation "The template of CREATURE's kind, or NIL: DEFINE-MONSTER gives its class a method,
which the kind's elite and boss inherit.")
  (:method ((creature creature)) NIL))

;; Only for a creature being made: a class redefined live or a REINITIALIZE-INSTANCE passes the
;; slots it fills, and leaves what the creature has come to.
(defmethod shared-initialize :before ((creature creature) slots &key)
  (when (eq slots T)
    (let ((template (kind-template creature)))
      (setf (slot-value creature 'template) template)
      (when template
        (loop for (slot value) on (monster-stats template) by #'cddr
              do (setf (slot-value creature slot) (funcall value)))))))

(defmethod creature-sound ((creature creature) event)
  (let ((template (creature-template creature)))
    (and template (getf (monster-sounds template) event))))

(defmethod taught-effect ((creature creature))
  (let ((template (creature-template creature)))
    (and template (monster-teaches template))))

;; Only the texture it shows gets loaded with the scene; what else it may show has to be too, and
;; so does the standing picture: a creature restored from a save mid-walk is staged showing its
;; walk, and its turnaround, left out of the scene's area, was unloaded (render errors once it
;; stood still). Besides its kind's strips, a townsperson's are its sprite set's, in its slots.
(defmethod stage :after ((creature creature) (area staging-area))
  (stage (body-texture creature) area)
  (flet ((stage-strip (name)
           (when name
             (stage (animation-texture (find-fx-animation name)) area))))
    (mapc #'stage-strip (list (death-animation creature) (walk-animation creature) (attack-animation creature)
                              (hurt-animation creature) (block-animation creature)))
    (let ((template (creature-template creature)))
      (when template
        (mapc #'stage-strip (monster-strips template))))))

;;; Abilities: a creature's attack slots, one set per ability, as a weapon's blows are its moves. An
;;; ABILITY-USER's attack readers (ATTACK-FRAME-TIMES and the rest) answer for the ability it is
;;; using, so ATTACK runs any of them.

(defclass ability ()
  ((name :initarg :name :reader ability-name)
   (frame-times :initarg :frame-times :reader ability-frame-times
                :documentation "Seconds each frame of its animation shows, as ATTACK-FRAME-TIMES.")
   (hit-frame :initarg :hit-frame :initform 2 :reader ability-hit-frame
              :documentation "The frame it takes effect at, as ATTACK-HIT-FRAME.")
   (animation :initarg :animation :initform NIL :reader ability-animation
              :documentation "Frame animation it plays, one sequence per view, or NIL.")
   (spell :initarg :spell :initform NIL :reader ability-spell)
   (sound :initarg :sound :initform NIL :reader ability-sound
          :documentation "The clip of its wind-up, or NIL for its kind's :WINDUP.")
   (pause :initarg :pause :initform 0.8 :reader ability-pause
          :documentation "Seconds it stands after, as ATTACK-PAUSE.")
   (cooldown :initarg :cooldown :initform 0.0 :reader ability-cooldown
             :documentation "Seconds before it can be used again, from when it takes effect.")))

(defclass ability-user ()
  ((abilities :initform () :reader abilities)
   (ability :initform NIL :accessor current-ability
            :documentation "The ability it is using, or last used.")
   (cooldowns :initform () :accessor cooldowns
              :documentation "Seconds before each ability can be used again, by name."))
  (:documentation "A creature with several attacks. List it before CREATURE or a subclass in
the superclasses, so that its methods here come before the slot readers there."))

(defmethod initialize-instance :after ((user ability-user) &key)
  (setf (current-ability user) (first (abilities user))))

(defun find-ability (user name)
  (find name (abilities user) :key #'ability-name))

(defmethod attack-frame-times ((user ability-user)) (ability-frame-times (current-ability user)))
(defmethod attack-hit-frame ((user ability-user)) (ability-hit-frame (current-ability user)))
(defmethod attack-animation ((user ability-user)) (ability-animation (current-ability user)))
(defmethod attack-pause ((user ability-user)) (ability-pause (current-ability user)))
;; An ability with no spell (the necromancer's raise): the first's stands for it then, so
;; it still counts as an attacker (ATTACKER-P) and goes on hunting.
(defmethod attack-spell ((user ability-user))
  (or (ability-spell (current-ability user)) (ability-spell (first (abilities user)))))
(defmethod ranged-p ((user ability-user)) T)

(defun ready-p (user name)
  (<= (getf (cooldowns user) name) 0))

(defun start-ability (user name)
  (setf (current-ability user) (find-ability user name))
  (start-attack user))

(defun run-cooldowns (user dt)
  (loop for (name left) on (cooldowns user) by #'cddr
        do (setf (getf (cooldowns user) name) (max 0.0 (- left dt)))))

(defmethod creature-sound ((user ability-user) (event (eql :windup)))
  (or (ability-sound (current-ability user)) (call-next-method)))

;;; DEFINE-MONSTER.

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun expand-sprites (sprites)
    "What :SPRITES, (PREFIX &key HEIGHT PX VIEWS STRIPS), comes to: the forms that define the
turnaround and the strips, the stats they give, as a plist of slot and form, and the strips' names."
    (destructuring-bind (prefix &key height px views strips) sprites
      (flet ((named (part) (intern (format NIL "~:@(~a-~a~)" prefix part) '#:hexmaw))
             (file (part) (format NIL "sprites/~a/~a" prefix part)))
        (let ((turnaround (named "turnaround"))
              (atlas `(read-atlas ,(format NIL "~a.lisp" (file "turnaround"))))
              (forms ())
              (stats ())
              (names ()))
          (loop for (slot part . options) in strips
                do (destructuring-bind (&key (fps 12) loop cell size) options
                     (let ((name (named part)))
                       (push `(define-fx-animation ,name ,(file part)
                                :fps ,fps :loop ,loop
                                :size ,(cond (size size)
                                             (cell `(* ,height ,(/ cell px)))
                                             (T height)))
                             forms)
                       (push name names)
                       (when slot
                         (setf stats (append stats (list slot `',name)))))))
          (values `((define-asset (hexmaw ,turnaround) image ,(pathname (format NIL "~a.png" (file "turnaround")))
                      :min-filter :nearest :mag-filter :nearest)
                    ,@(reverse forms))
                  (list* 'texture `(// 'hexmaw ',turnaround)
                         'atlas (if views `(append ,atlas (list :views ',views)) atlas)
                         'sprite-height height
                         stats)
                  (reverse names))))))

  (defun expand-abilities (abilities)
    "What :ABILITIES comes to as stats, a plist of slot and form: the abilities, in their order,
and the cooldowns of those with a :FIRST."
    (loop for (name . options) in abilities
          collect `(make-instance 'ability :name ,name ,@(loop for (key form) on options by #'cddr
                                                               unless (eq key :first) append (list key form)))
            into made
          when (getf options :first)
            append (list name (getf options :first)) into first-cooldowns
          finally (return (append (when made (list 'abilities `(list ,@made)))
                                  (when first-cooldowns (list 'cooldowns `(list ,@first-cooldowns))))))))

(defmacro define-monster (name &key title sprites stats abilities sounds resists teaches gold)
  "Define the monster template NAME, the symbol of its creatures' class, which comes before it.

:SPRITES (PREFIX :HEIGHT h :PX n :VIEWS v :STRIPS ((SLOT FILE :FPS :LOOP :CELL :SIZE) ...)) is its
turnaround (data/sprites/PREFIX/turnaround, asset PREFIX-turnaround, H metres tall and N px;
VIEWS for an atlas of fewer views than five) and its strips, each a DEFINE-FX-ANIMATION
PREFIX-FILE that fills SLOT (NIL for one only code names), H tall, or H by its :CELL px over N,
or :SIZE.
:STATS is a plist of a creature's slot and a form for it, evaluated for each creature made, as an
initform is. So are the values in :ABILITIES, ((ABILITY-NAME . ABILITY's initargs) ...), an
ABILITY-USER's in their order, the first the one it starts on; a :FIRST there is the seconds
before it may first be used, and one with a cooldown to ask (READY-P) needs it.
:SOUNDS (a plist of event and clip, CREATURE-SOUND), :RESISTS (element and fraction),
:TEACHES, :GOLD and :TITLE (from NAME by default) are not evaluated.
Redefining one changes it in place."
  (multiple-value-bind (definitions sprite-stats strips) (if sprites (expand-sprites sprites) (values () () ()))
    (let ((kind (string-downcase name)))
      `(progn
         ,@definitions
         (register-monster ',name
                           :kind ,kind
                           :title ,(or title (string-capitalize (substitute #\Space #\- kind)))
                           :strips ',strips
                           :stats (list ,@(loop for (slot form) on (append sprite-stats (expand-abilities abilities) stats) by #'cddr
                                                append `(',slot (lambda () ,form))))
                           :sounds ',sounds
                           :resists ',resists
                           :teaches ',teaches
                           :gold ,gold)
         (defmethod kind-template ((creature ,name)) (find-monster ',name))
         ',name))))
