(in-package #:hexmaw)

;;; What a monster is, as weapons.lisp has what a weapon is. A MONSTER-TEMPLATE is a kind of
;;; creature (the imp, the knight, the town's guard): its name, which is its class and, in lower
;;; case, what a spawn calls it, its sprite and strips, its numbers, its abilities, its sounds,
;;; what it resists and teaches, the gold it drops, and the elite and the boss it can be. What a
;;; kind does is its class's methods (the imp's pounce, the knight's charge), and that class holds
;;; only the state they need.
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
         :documentation "Coin one drops killed by the player, at the first depth (KILL-GOLD, pickups.lisp).")
   (elite :initarg :elite :reader monster-elite :documentation "Its elite's class (elite.lisp), or NIL if it has none.")
   (elite-denies :initarg :elite-denies :reader monster-elite-denies :documentation "The traits its elite never gets.")
   (boss :initarg :boss :reader monster-boss :documentation "Its boss's class (boss.lisp), or NIL if it can't be one.")
   (boss-title :initarg :boss-title :reader monster-boss-title :documentation "What the boss bar calls its boss: \"Storm Wraith\".")
   (boss-scale :initarg :boss-scale :reader monster-boss-scale :documentation "How much bigger its boss is drawn.")
   (boss-traits :initarg :boss-traits :reader monster-boss-traits
                :documentation "What denies its boss powers (POWER-ALLOWED-P): :FLYER, :CASTER, :ROOTED.")
   (boss-strip :initarg :boss-strip :reader monster-boss-strip
               :documentation "The strip its boss's powers show (POWER-ANIMATION), or NIL for its attack's.")
   (boss-gold :initarg :boss-gold :reader monster-boss-gold :documentation "Coin its boss drops, or NIL for as much as it does.")
   (boss-kit :initarg :boss-kit :initform () :reader monster-boss-kit
             :documentation "Its boss's kit (boss.lisp), a plist: :SIGNATURE, the power it always has (NIL when its
own abilities are its signature); :SECOND, the powers one of which it is given; :PHASE-TWO, the power it takes
on at half health; :TURN, radians a second it turns; :REAR, what a blow from behind does to it.")
   (boss-names :initarg :boss-names :initform () :reader monster-boss-names
               :documentation "Its boss's name's parts: lists, one part drawn from each, joined.")
   (tells :initarg :tells :initform () :reader monster-tells
          :documentation "Its announced moves (omens.lisp), each (MOVE LABEL OMEN &key AREA FIELD): the name
STARTING-MOVE gives it, what the boss bar calls it, its omen (:MOVE, :GUARD, :STRIKE or NIL), the seconds
its strike stays pending on the floor after the release, and whether it is a standing field."))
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

(defun monster-of-kind (kind)
  "The monster template a spawn calls KIND, a string in any case, or NIL."
  (loop for (nil template) on *monster-templates* by #'cddr
        when (string-equal kind (monster-kind template)) return template))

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
  "True if USER's ability NAME is off its cooldown and nothing holds it back (SPECIAL-READY-P: a boss
in its window, a minion while its boss winds up)."
  (and (<= (getf (cooldowns user) name) 0)
       (special-ready-p user name)))

(defun start-ability (user name)
  (setf (current-ability user) (find-ability user name))
  (start-attack user))

(defun run-cooldowns (user dt)
  (loop for (name left) on (cooldowns user) by #'cddr
        do (setf (getf (cooldowns user) name) (max 0.0 (- left dt)))))

(defmethod starting-move ((user ability-user))
  (ability-name (current-ability user)))

(defmethod creature-sound ((user ability-user) (event (eql :windup)))
  (or (ability-sound (current-ability user)) (call-next-method)))

;;; What a kind's elite (elite.lisp) and boss (boss.lisp) mix into its class: only the classes, so
;;; DEFINE-MONSTER can make each kind's of them; what they do is in those files.

;;; A glowing rim, one art pixel wide, round a sprite's silhouette, and a warm or plain cast over
;;; its whole body. On the program of a class with it only.

(define-shader-entity rim-glow ()
  ((glow :initform (vec4 0 0 0 0) :reader glow :documentation "The rim's colour and strength this frame.")
   (texel :initform (vec2 0 0) :reader texel)
   (glow-lamp :initform NIL :accessor glow-lamp))
  (:documentation "A sprite with a glowing rim. List it before the creature's class."))

(defparameter *plain-shade* (vec 1 1 1) "A cast that leaves the colours as they are.")

(defgeneric rim-shade (entity)
  (:documentation "What ENTITY's whole body is multiplied by.")
  (:method ((entity rim-glow)) *plain-shade*))

(defgeneric rim-width (entity)
  (:documentation "Texels in from its edge ENTITY's rim reaches: fine-grained art wants more.")
  (:method ((entity rim-glow)) 1))

(defparameter *rim-mix* 0.85
  "How far a rim texel goes toward its glow colour at full strength: below 1, it keeps some of
the texel under it, so the rim reads as a lit edge of the sprite rather than a neon line.")

(defmethod render :before ((entity rim-glow) (program shader-program))
  (let ((texture (texture entity))
        (texel (texel entity)))
    (setf (vx texel) (/ (float (rim-width entity)) (width texture))
          (vy texel) (/ (float (rim-width entity)) (height texture)))
    (setf (uniform program "rim_glow") (glow entity))
    (setf (uniform program "rim_texel") texel)
    (setf (uniform program "rim_shade") (rim-shade entity))
    (setf (uniform program "rim_mix") *rim-mix*)))

(define-class-shader (rim-glow :fragment-shader)
  "in vec2 uv;
out vec4 color;
uniform sampler2D texture_image;
uniform vec4 rim_glow;
uniform vec2 rim_texel;
uniform vec3 rim_shade;
uniform float rim_mix;

void main(){
  maybe_call_next_method();
  // An opaque texel with a see-through one beside it is on the rim.
  float rim = 0.0;
  rim = max(rim, step(texture(texture_image, uv + vec2(rim_texel.x, 0.0)).a, 0.5));
  rim = max(rim, step(texture(texture_image, uv - vec2(rim_texel.x, 0.0)).a, 0.5));
  rim = max(rim, step(texture(texture_image, uv + vec2(0.0, rim_texel.y)).a, 0.5));
  rim = max(rim, step(texture(texture_image, uv - vec2(0.0, rim_texel.y)).a, 0.5));
  vec3 body = color.rgb * rim_shade;
  // Toward the glow colour, kept as bright as the texel would be lit to at least: a lit edge.
  vec3 glow = max(rim_glow.rgb * 0.9, body);
  color.rgb = mix(body, glow, rim * rim_glow.a * rim_mix);
}")

(defclass ward-arc-mixin ()
  ((ward :initform NIL :accessor ward :documentation "The AURORA arc that shows its ward, once it has one.")
   (ward-sound :initform NIL :accessor ward-sound :documentation "The ward's hum while it is up, or NIL."))
  (:documentation "A creature whose front may turn spells back, shown by UPDATE-WARD."))

(define-shader-entity elite (rim-glow ward-arc-mixin)
  ((trait :initarg :trait :initform :tough :reader elite-trait))
  (:documentation "A monster more than its kind, with one trait. List it first in the superclasses."))

(define-shader-entity boss (rim-glow ward-arc-mixin)
  ((kind :initarg :kind :reader boss-kind :documentation "Its kind, as in *BOSS-KINDS*.")
   (powers :initarg :powers :initform () :accessor boss-powers
           :documentation "Its powers' names, its kit's (boss.lisp); the last comes in when it enrages.")
   (given-name :initarg :given-name :initform NIL :accessor given-name
              :documentation "Its own name, drawn with it from the run's seed, or NIL.")
   (dormant :initform T :accessor dormant :documentation "True until its arena is sealed.")
   (enraged :initform NIL :accessor enraged)
   (boss-power :initform NIL :accessor boss-power :documentation "The power its attack is, or NIL for its own.")
   (power-cooldowns :initform () :accessor power-cooldowns :documentation "Seconds left on each power, by name.")
   (power-gap :initform 0.0 :accessor power-gap :documentation "Seconds before it may start another power.")
   (power-point :initform (vec 0 0 0) :reader power-point
                :documentation "Where its power in hand will strike: its tornado form, its Blink arrive.")
   (power-from :initform (vec 0 0 0) :reader power-from :documentation "Where a power's line starts (a quake line).")
   (power-run :initform -1.0 :accessor power-run
              :documentation "Seconds since a power that goes on after its release was released (a quake line's
quakes), or negative for none.")
   (roar :initform 0.0 :accessor roar :documentation "Seconds left of its enraged roar.")
   (look :initform NIL :accessor boss-look
         :documentation "Which of its kind's looks it wears, for a kind with more than one (the Black Knight's
shield, knight.lisp); NIL until set. Not saved: SYNC-BOSS-LOOK sets it from its powers.")
   (power-step :initform 0 :accessor power-step
               :documentation "Which step of a power that goes on in turns it is at (the Winter Crone's hoarfrost).")
   (chain-count :initform 0 :accessor chain-count
                :documentation "Moves of its own since its last power: the Harpy Queen's dives (flyer.lisp).")
   (minion-shards :initform 0 :accessor minion-shards :documentation "Mana shards its minions have dropped this fight.")
   ;; The grammar of its fight (omens.lisp): which power comes next, the move it is making, and the
   ;; window after it.
   (rotation-index :initform 0 :accessor rotation-index :documentation "How many powers it has started or skipped.")
   (rotation-wait :initform 0.0 :accessor rotation-wait
                  :documentation "Seconds the next power has been ready but unusable (out of its band).")
   (seen-powers :initform () :accessor seen-powers :documentation "The moves it has made once, by name.")
   (move :initform NIL :accessor move :documentation "The announced move it is making, by name, or NIL.")
   (move-released :initform NIL :accessor move-released :documentation "True once that move has struck or left.")
   (move-first :initform NIL :accessor move-first :documentation "True if it is that move's first use.")
   (move-window :initform 0.0 :accessor move-window :documentation "Seconds it will stand spent after that move.")
   (spent :initform 0.0 :accessor spent :documentation "Seconds left of its window after a move.")
   (area-left :initform 0.0 :accessor area-left
              :documentation "Seconds its last area strike stays pending on the floor (a grave circle).")
   (mark :initform NIL :accessor mark :documentation "What marks the ground its move will strike, or NIL.")
   (mark-kind :initform NIL :accessor mark-kind)
   (cue :initform NIL :accessor cue :documentation "The voice of its move's gathering cue, until the release.")
   ;; The stagger meter (stagger.lisp): what the right answers fill, and the break it ends in.
   (break-meter :initform 0.0 :accessor break-meter :documentation "Stagger toward its next break.")
   (break-threshold :initform 0.0 :accessor break-threshold
                    :documentation "The stagger that breaks it: *BOSS-BREAK-THRESHOLD*, raised by each break.")
   (broken :initform 0.0 :accessor broken :documentation "Seconds left of its break.")
   (stagger-guard :initform 0.0 :accessor stagger-guard
                :documentation "Seconds after a break in which nothing fills the meter and nothing freezes it.")
   (stagger-idle :initform 0.0 :accessor stagger-idle :documentation "Seconds since stagger last came.")
   ;; Its turn at half health (turn.lisp).
   (turning :initform 0.0 :accessor turning
            :documentation "Seconds left of its turn: it roars, can't be hurt, and the room turns.")
   (chained :initform NIL :accessor chained
            :documentation "True once a power has gone straight into the next with no window (enraged)."))
  (:documentation "The run's boss: an empowered monster. List it first in the superclasses."))

;;; A boss's powers (boss.lisp): here, before the kinds, so a kind's file can define the power that is
;;; its boss's own (DEFINE-BOSS-POWER).

(defclass boss-power ()
  ((name :initarg :name :reader power-name)
   (label :initarg :label :reader power-label :documentation "What the boss bar calls it.")
   (passive :initarg :passive :initform NIL :reader power-passive-p
            :documentation "True for a power that is no attack, only a change while the boss has it.")
   (cooldown :initarg :cooldown :initform 8.0 :reader power-cooldown
             :documentation "Seconds before it can be used again, from when it lands.")
   (frame-times :initarg :frame-times :initform '(0.4 0.4 0.25 0.35) :reader power-frame-times
                :documentation "Seconds each frame of the boss's POWER-ANIMATION shows.")
   (hit-frame :initarg :hit-frame :initform 2 :reader power-hit-frame)
   (pause :initarg :pause :initform 0.8 :reader power-pause)
   (deny :initarg :deny :initform () :reader power-deny
         :documentation "The kinds (strings) and traits (:FLYER, :CASTER) it isn't given to.")
   (usable :initarg :usable :initform (constantly T) :reader power-usable
           :documentation "Function of the boss: true if it may start the power now.")
   (start :initarg :start :initform NIL :reader power-start
          :documentation "Function of the boss that starts it, true if it did; NIL to start it as an attack.")
   (release :initarg :release :initform (constantly NIL) :reader power-release
            :documentation "Function of the boss: what lands on the hit frame.")
   ;; Its tell (omens.lisp), as a kind's :TELLS entry has it.
   (omen :initarg :omen :initform NIL :reader power-omen
         :documentation "What the player should do as it winds up: :MOVE, :GUARD, :STRIKE, or NIL.")
   (area :initarg :area :initform NIL :reader power-area
         :documentation "Seconds its strike stays pending on the floor after the release (a circle), or NIL.")
   (field :initarg :field :initform NIL :reader power-field-p :documentation "True if it raises a standing field.")
   (band :initarg :band :initform NIL :reader power-band
         :documentation "Function of the boss: the distance band (WORD LOW HIGH) the player must stand in for
it to start (WORD :NEAR or :FAR, shown on the bar), or NIL for any distance.")
   (fits :initarg :fits :initform (constantly T) :reader power-fits
         :documentation "Function of the boss: true if its body can ever use it (the Leap, a leaper only).")))

(defvar *boss-powers* (make-hash-table :test 'eq))

(defmacro define-boss-power (name &body initargs)
  `(setf (gethash ,name *boss-powers*) (make-instance 'boss-power :name ,name ,@initargs)))

(defun find-power (name)
  (or (gethash name *boss-powers*) (error "No boss power ~s." name)))

(defgeneric power-mark (boss name)
  (:documentation "How BOSS's own power NAME marks the ground through its wind-up, besides the marks
MARK-WANTED knows: (:POINT RADIUS), a ring round its POWER-POINT; (:LINE RADIUS STEP), rings along the
line from its POWER-FROM to its POWER-POINT (QUAKE-LINE-POINT); (:POINTS RADIUS), a ring at each of its
MARK-POINTS; or NIL.")
  (:method (boss name) (declare (ignore boss name)) NIL))

(defgeneric mark-points (boss)
  (:documentation "Where the rings of BOSS's (:POINTS RADIUS) mark stand, on the floor, one each (the
Archnecromancer's graves, necromancer.lisp).")
  (:method (boss) (declare (ignore boss)) ()))

(defgeneric minion-class (boss)
  (:documentation "The class of what BOSS's Summon calls up (boss.lisp): its own kind, at its normal size;
the Archnecromancer's skeletons (necromancer.lisp).")
  (:method (boss) (monster-name (creature-template boss))))

(defgeneric summon-look (boss)
  (:documentation "How BOSS's Summon looks (boss.lisp): its sigil's fx animation, its lamp's colour at
full strength, the colours of the flame bursting up from it, its loop through the cast and the clip
of the burst, as five values. Embers by default; the Archnecromancer's greens (necromancer.lisp)."))

(defgeneric max-minions (boss)
  (:documentation "Most of BOSS's minions (LIVE-MINIONS) alive at once: Summon calls no more than makes that.
*BOSS-MAX-MINIONS* by default (boss.lisp)."))

(defgeneric boss-enraged (boss)
  (:documentation "What BOSS's kind does as it enrages at half health, besides the roar (boss.lisp).")
  (:method (boss) (declare (ignore boss))))

(defgeneric hasted-p (boss)
  (:documentation "True while BOSS walks and strikes hasted: its Haste, or a phase two that hastes it.")
  (:method (boss) (declare (ignore boss)) NIL))

(defgeneric holds-powers-p (boss)
  (:documentation "True while BOSS's kind keeps its powers back for moves of its own (omens.lisp): the
Harpy Queen until three dives are done.")
  (:method (boss) (declare (ignore boss)) NIL))

(defgeneric boss-warded-p (boss)
  (:documentation "True while BOSS's front turns spells back (its Warded; the Archnecromancer's while its dead
stand, necromancer.lisp).")
  (:method (boss) (declare (ignore boss)) NIL))

(defgeneric dress-arena (boss container)
  (:documentation "Lay what BOSS's kind wants in its arena once the nav grid is built (the corpses the
Archnecromancer raises). From BUILD-LEVEL: nothing here may need the GL context.")
  (:method (boss container) (declare (ignore boss container))))

(defgeneric sync-boss-look (boss)
  (:documentation "Put on BOSS the look its state calls for (the Black Knight's without its shield), each
tick, whatever its state.")
  (:method (boss) (declare (ignore boss))))

(defgeneric power-tick (boss dt)
  (:documentation "Run what BOSS's powers do after their release DT seconds (a quake line's quakes), from
its tick while it is awake.")
  (:method (boss dt) (declare (ignore boss dt))))

(defgeneric boss-volley (boss)
  (:documentation "What BOSS's volley throws, in its kind's element and look: the spell's name, and what
the bar calls the volley. The acolyte's cinders by default (boss.lisp)."))

(defgeneric boss-circle (boss)
  (:documentation "What BOSS's ground circle (the :GRAVE-CIRCLE power) lays under its target, in its
kind's look: the spell's name, and what the bar calls it. The grave circle by default (boss.lisp)."))

(defun boss-power-label (boss name)
  "What BOSS's bar calls its power NAME."
  (case name
    (:fire-volley (nth-value 1 (boss-volley boss)))
    (:grave-circle (nth-value 1 (boss-circle boss)))
    (T (power-label (find-power name)))))

(defun grow-creature (creature k)
  "Draw CREATURE K times as big, its blow's reach and its casting hand with it: an elite's and a
boss's size, over its kind's. Its body is whoever asks's to widen."
  ;; The billboard and the creature have already sized it from its kind's height.
  (setf (sprite-height creature) (* k (sprite-height creature))
        (slot-value creature 'size-scale) (* k (size-scale creature)))
  (nv* (scaling creature) k)
  (nv* (base-scaling creature) k)
  (setf (attack-reach creature) (* k (attack-reach creature))
        (cast-offset creature) (* k (cast-offset creature))))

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

(defmacro define-monster (name &key title sprites stats abilities sounds resists teaches gold
                                    elite elite-denies boss tells)
  "Define the monster template NAME, the symbol of its creatures' class, which comes before it.
Redefining one changes it in place.

Evaluated: a HEIGHT, a strip's SIZE, the values in :STATS and in :ABILITIES. Nothing else is.
:SPRITES (PREFIX :HEIGHT h :PX n :VIEWS v :STRIPS ((SLOT FILE :FPS :LOOP :CELL :SIZE) ...)): the
turnaround data/sprites/PREFIX/turnaround, H metres and N px tall (VIEWS, for an atlas of fewer
views than five), and each strip, a DEFINE-FX-ANIMATION PREFIX-FILE that fills SLOT (NIL for one
only code names): H tall, or H by CELL px over N, or SIZE.
:STATS: a plist of a creature's slot and a form, evaluated for each creature made, as an initform is.
:ABILITIES: ((ABILITY-NAME . ABILITY's initargs) ...), an ABILITY-USER's, the first the one it starts
on, evaluated as the stats are. :FIRST is the seconds before it may first be used: one that READY-P
asks of needs it.
:SOUNDS: clips by event (CREATURE-SOUND). :RESISTS: elements and fractions (RESISTED). :TEACHES: an
effect. :GOLD: a kill's coin. :TITLE: by default NAME's words.
:TELLS: its announced moves, as MONSTER-TELLS has them. :ELITE: the class to make for its elite. :ELITE-DENIES: the traits that elite never gets.
:BOSS (CLASS :TITLE :SCALE :TRAITS :SUPERS :STRIP :GOLD :KIT :NAMES): the class to make for its boss,
SUPERS mixed in ahead of its own class, and that boss's template values (MONSTER-BOSS-KIT and
MONSTER-BOSS-NAMES say what the last two are). A kind that can be one is in
*BOSS-KINDS* (boss.lisp) too, which is the order a seed draws from."
  (destructuring-bind (boss-class &key ((:title boss-title)) scale traits supers strip ((:gold boss-gold)) kit names)
      (or boss '(NIL))
    (multiple-value-bind (definitions sprite-stats strips) (if sprites (expand-sprites sprites) (values () () ()))
      (let ((kind (string-downcase name))
            (stats (loop for (slot form) on (append sprite-stats (expand-abilities abilities) stats) by #'cddr
                         append `(',slot (lambda () ,form)))))
        `(progn
           ,@definitions
           (register-monster ',name
                             :kind ,kind
                             :title ,(or title (string-capitalize (substitute #\Space #\- kind)))
                             :strips ',strips
                             :stats (list ,@stats)
                             :sounds ',sounds
                             :resists ',resists
                             :teaches ',teaches
                             :gold ',gold
                             :elite ',elite
                             :elite-denies ',elite-denies
                             :boss ',boss-class
                             :boss-title ',boss-title
                             :boss-scale ',scale
                             :boss-traits ',traits
                             :boss-strip ',strip
                             :boss-gold ',boss-gold
                             :boss-kit ',kit
                             :boss-names ',names
                             :tells ',tells)
           (defmethod kind-template ((creature ,name)) (find-monster ',name))
           ,@(when elite
               `((define-shader-entity ,elite (elite ,name) ())))
           ,@(when boss-class
               `((define-shader-entity ,boss-class (boss ,@supers ,name) ())))
           ',name)))))
