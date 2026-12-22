(in-package #:hexmaw)

;;; Creatures: billboard monsters that can be hurt. A hit flashes the sprite, slides it
;;; back along the blow (momentum) and freezes the action for a moment (hit-stop). On a
;;; pain roll (its PAIN-CHANCE plus the weapon's bonus, at most *MAX-PAIN-CHANCE*) it also
;;; plays its flinch (stagger; without a hurt animation, a squash) and breaks off what it
;;; was doing, so no monster can be held in its flinch. At zero health it plays its
;;; death animation and stays down as a corpse (or, without one, collapses into the
;;; floor). On the test level it then revives at its spawn point, so there is always
;;; something to shoot at; elsewhere the dead stay dead.

(defparameter *hit-stop-time* 0.06 "Seconds the world freezes when a hit lands.")

(defvar *damage-source* NIL
  "What deals the damage being dealt, for a boss fight's log (fight-log.lisp): the blow, the spell, a
label, or NIL for the actor alone. Bound where it is known (a swing, a spell's effect, a burn).")
(defparameter *flash-time* 0.15)
(defparameter *flash-color* (vec4 1.0 0.9 0.75 0.5)
  "RGB and peak strength of the hit flash. Under 0.5 a sprite keeps its shading through it; at
0.85 a close one turned into a flat cream silhouette.")
(defparameter *stagger-time* 0.35)
(defparameter *stagger-squash* 0.12 "How much a flinch squashes the sprite, as a fraction of its height.")
(defparameter *knockback-friction* 14.0 "Deceleration of knockback, in m/s², on floors other than ice.")
(defparameter *skid-arrive* 0.5 "Metres from a path's point within which a creature skidding on ice has reached it.")
(defparameter *skid-pass* 1.5
  "Metres from a path's point within which a skidding creature whose momentum leads away from
it has gone past it, and makes for the next.")
(defparameter *death-time* 0.5 "Seconds a creature without a death animation takes to collapse.")
(defparameter *revive-time* 3.0 "Seconds a corpse lies still before it comes back; NIL to stay dead.")
(defparameter *wander-pause* '(1.0 3.0) "Least and most seconds a wandering creature stands before moving on.")
(defparameter *hurt-pause* 0.2 "Seconds a creature stands after a painful hit before it plans a new walk.")
(defparameter *max-pain-chance* 75
  "Most percent chance a hit has to make a creature flinch, whatever its PAIN-CHANCE and
the weapon's bonus: some hits always pass it by, so it can't be held in its flinch.")
(defparameter *settle-speed* 3.0 "Metres per second a creature rises or sinks to the floor under it.")
(defparameter *float-sink* 0.6
  "Share of its height a creature afloat in deep water is drawn below the surface it is on.")
(defparameter *flounder-speed* 0.4 "Share of its walking speed a creature afloat makes for the shore at.")
(defparameter *creature-drown-damage* 6.0 "Health per second a creature afloat in deep water loses.")
(defparameter *stuck-time* 0.5 "Seconds a walking creature stays blocked before it gives up its path.")
(defparameter *stuck-pause* 0.3 "Seconds it stands after giving up before it plans another walk.")
(defparameter *walk-free-angle* 0.6
  "Radians a creature on foot may face off the way it walks and still walk at full speed (WALK-SHARE).")
(defparameter *walk-stop-angle* 1.4 "Radians off at which it stands and only turns.")
(defparameter *walk-near* 0.2 "Metres to a path's point within which it steps there however it faces.")
;; A walk strip's poses take turns: both feet down, one leg up. A pose holds while its foot is planted, so
;; a body sliding on evenly through it skates. One whose walk frames come slowly is drawn moving in steps:
;; slowest with both feet down, fastest while the leg is up, never stopping. Its LOCATION moves evenly.
(defparameter *gait-surge* 0.5
  "How far its speed is drawn to fall and rise through a step, as a share of it: 0 evenly, 1 to a stop.")
(defparameter *gait-lift* 0.4 "The share of a step the pose with a leg up is shown for; the rest both feet are down.")
(defparameter *gait-least-rate* 2.0
  "Walk frames a second below which it doesn't walk, taking shorter steps than its art's instead: a big one's stroll
would hold each leg in the air.")
(defparameter *gait-slow* 3.5 "Walk frames a second up to which it surges whole.")
(defparameter *gait-fast* 8.0 "Walk frames a second from which it moves smoothly: quick legs hide the slide.")
(defparameter *gait-ease* 0.15 "Seconds it takes to come into its gait, and out of it.")
(defparameter *shuffle-frames* 1.7 "Walk frames a creature's feet take for each radian it turns on the spot.")
(defparameter *shuffle-rate* 0.3 "Radians a second it must turn for its feet to move.")
(defparameter *shuffle-tail* 0.15 "Seconds its feet go on after the last such turn, so they don't flicker.")
(defparameter *sidestep-time* 0.4
  "Seconds a walking creature that runs into another creature's body steps round it.")
(defparameter *sidestep-across* 0.8
  "How much of a sidestep goes across the way it was walking, from 0 (straight on) to 1
(straight across): the rest goes on.")
(defparameter *sight-range* 10.0 "Metres within which a creature sees the player in front of it.")
(defparameter *hearing-range* 3.0 "Metres within which it notices the player behind it.")
(defparameter *alert-time* 6.0 "Seconds a creature hunts after it last noticed the player or was hit.")

(defun alert-time () (* *alert-time* (depth-scale :alert)))
(defparameter *look-interval* 0.25 "Seconds between a creature's looks for the player.")
(defparameter *chase-replan* 0.5 "Seconds between a hunting creature's fresh paths to the player.")
(defparameter *chase-pause* 0.1 "Seconds a hunting creature stands at the end of a path before the next.")
(defparameter *chase-max-walk* 25.0
  "Longest path, in metres, a creature takes to reach the player. A room above or below
is a long walk round by the stairs.")
(defparameter *sent-max-walk* 60.0 "Metres the walk may be for a creature SENT at its quarry, or to the player for a fine.")
(defparameter *retreat-step* 3.0 "Metres a ranged creature backs off at a time when the player is too close.")
(defparameter *retreat-steps* 2
  "Times running a caster backs off from a target that stays inside its KEEP-AWAY before it stands its
ground (BACKS-OFF-P): a player on foot outwalks its steps back, and it did nothing else.")
(defparameter *hold-ground-time* 4.0
  "Seconds a caster that has backed off *RETREAT-STEPS* times stands its ground and casts at point-blank.")
(defparameter *cast-aim-height* 1.1 "Height above the player's feet a creature's spell is aimed at.")
(defparameter *block-time* 0.3 "Seconds a shielded creature shows its block pose after a spell hits the shield.")
(defparameter *block-hit-stop* 0.04 "Seconds of hit-stop when a spell hits a shield.")
(defparameter *attack-start-reach* 0.5
  "Fraction of its ATTACK-REACH within which a creature starts an attack. The rest
leaves the player room to back out of the blow during the wind-up, unless it lunges.")
(defparameter *lunge-stop* 0.3
  "Fraction of its ATTACK-REACH within which a lunging creature stops stepping in.")
(defparameter *flank-range* 5.0
  "Metres within which a creature that FLANKS walks round a raised shield instead of into it.")
(defparameter *flank-margin* 0.35
  "Radians past *BLOCK-ARC* (player.lisp) that a flanking creature makes for, and that it
still counts as in front of the shield.")
(defparameter *flank-cooldown* 2.5
  "Seconds from one flank to the next: a player who keeps turning to face it gets the blow
on the shield.")
(defparameter *flank-steps* 3 "Points on the arc a flank walks round the player.")
(defparameter *slot-range* 6.0
  "Metres from the player within which melee hunters spread round them (ATTACK-SLOT)
instead of all making for the player.")
(defparameter *slot-spacing* 0.8
  "Least radians, seen from the player, between two melee hunters' attack spots: 0.8 sets
two imps there side by side.")
(defparameter *slot-wait-radius* 2.5
  "Metres from the player that a melee hunter with no free attack spot waits at. One
nearer than a metre inside it backs out to it, so the pack's waiters never loiter at
arm's length.")
(defparameter *slot-ban-time* 2.0
  "Seconds a melee hunter keeps off an attack spot it couldn't get to: no path, a path
through the player, or stuck on the way.")

(defvar *hit-stop* 0.0 "Seconds of hit-stop left. While positive, nothing in the world moves.")
(defvar *roll-random* (make-random-state T)
  "Rolls damage, knockback and pain (ROLL, spells.lisp; PAIN-ROLL-P). RANDOM serves blood,
wandering and the like, which draw a different number of times a frame as the frame rate
varies; kept apart, and saved with a game (save.lisp), the rolls after a load come out as
they did after the save.")
(defvar *creatures* (make-array 0 :adjustable T :fill-pointer T)
  "Creatures in the level, for hit tests. The level rebuilds it.")

(defvar *player* NIL "The player in the current scene.")

(defvar *game-state* :title
  "What the game is doing: :TITLE (main menu), :LOADING (building a level), :PLAYING,
:PAUSED, :MAP (the automap, map-view.lisp), :INVENTORY (the inventory panel, inventory.lisp),
:FORGE (the spellforge at an altar, forge.lisp), :FORGING (a rune being forged, forging.lisp)
or :DEAD (the player fell on a generated level, PLAYER-DIES, then the death screen), :VICTORY,
or :TALK (talking to one of the townsfolk, dialogue.lisp). Menus
(menu.lisp) change it; anything but :PLAYING
freezes the world.")

(defvar *level* :test
  "Which level BUILD-LEVEL (level.lisp) builds: :TEST, the greybox test level where the
creatures in development live; :GALLERY, every level block laid out (kit.lisp); or
:GENERATED (generate.lisp). Only the test level revives its dead.")

(defvar *slow-motion* 0.0
  "Seconds of real time the world still runs slow (a boss's death, entrance.lisp). Not saved.")
(defvar *slow-motion-rate* 0.3 "How fast the world runs while slowed, a share of real time.")
(defvar *slow-phase* 0.0 "How much of the next tick slowed time has gathered.")
(defvar *slow-frozen* NIL "True for a tick the slowed world skips (STEP-SLOW-MOTION).")

(defun step-slow-motion (dt)
  "Before each tick: while *SLOW-MOTION* lasts, the world runs only *SLOW-MOTION-RATE* of its
ticks, freezing the rest as hit-stop does, so everything slows alike and nothing needs to know."
  (setf *slow-frozen* NIL)
  (when (and (< 0.0 *slow-motion*) (eq *game-state* :playing) (<= *hit-stop* 0.0))
    (setf *slow-motion* (max 0.0 (- *slow-motion* dt)))
    (if (< (incf *slow-phase* *slow-motion-rate*) 1.0)
        (setf *slow-frozen* T)
        (decf *slow-phase* 1.0))))

(defun frozen-p ()
  (or (< 0.0 *hit-stop*)
      *slow-frozen*
      (not (eq *game-state* :playing))))

(defun hit-stop (&optional (time *hit-stop-time*) source)
  "Freeze the world for TIME seconds, or keep a longer freeze. SOURCE is what struck or crashed, a
creature or a point: the world freezes only while the player sees it (PLAYER-SEES-P), since a freeze
from something out of sight, an ogre landing behind them, is a hitch. NIL, the player's own blow or
body, always freezes it."
  (when (or (null source) (player-sees-p source))
    (setf *hit-stop* (max *hit-stop* (float time 0f0)))))

;;; Vortices (vortex.lisp) pull, whirl and throw the player and creatures alike, so what
;;; that takes lives on both.

(defvar *vortices* (make-array 4 :adjustable T :fill-pointer 0)
  "The vortices in the scene, which every actor asks each tick. BUILD-LEVEL empties it.")
(defvar *ignore-bodies* NIL "True while MOVE-CREATURE moves something other bodies don't stop.")

(defclass whirlable ()
  ((whirl :initform NIL :accessor whirl :documentation "The vortex holding it, or NIL.")
   (whirl-angle :initform 0.0 :accessor whirl-angle :documentation "Where it is round the vortex, in radians.")
   (whirl-radius :initform 0.0 :accessor whirl-radius :documentation "Metres out from the vortex's centre line.")
   (whirl-lift :initform 0.0 :accessor whirl-lift :documentation "Metres over the floor it is carried up to.")
   (whirl-time :initform 0.0 :accessor whirl-time :documentation "Seconds since it was caught.")
   (whirl-hold :initform 0.0 :accessor whirl-hold :documentation "Seconds until it is thrown out.")
   (whirl-stuck :initform 0.0 :accessor whirl-stuck :documentation "Seconds walls have kept it off its orbit.")
   (flung :initform NIL :accessor flung :documentation "True from being thrown out until it lands.")
   (spat-timer :initform 0.0 :accessor spat-timer :documentation "Seconds until a vortex can pull it again.")
   (pull :initform (vec 0 0 0) :reader pull :documentation "How fast, in m/s, vortices drag it this tick.")
   (pull-look :initform 0.0 :accessor pull-look :documentation "Seconds until it looks for a line to a vortex again.")
   (pull-clear :initform NIL :accessor pull-clear :documentation "True if it had a line to a vortex when it last looked.")))

;;; Statuses (magic.lisp): what a spell leaves on an actor for a while, burning, slowed,
;;; warded. The player and creatures alike carry them.

(defclass afflicted ()
  ((statuses :initform () :accessor statuses
             :documentation "Its STATUSes (magic.lisp), at most one of each kind.")
   (aura :initform NIL :accessor status-aura
         :documentation "The STATUS-AURA (magic.lisp) a creature's damage over time shows, or NIL.
Not saved: it comes back from the status.")
   (heal-aura :initform NIL :accessor heal-aura
              :documentation "The same for its healing over time.")))

(defun clear-whirl (actor)
  "ACTOR is neither held nor thrown by a vortex, and can be pulled at once."
  (setf (whirl actor) NIL
        (flung actor) NIL
        (whirl-stuck actor) 0.0
        (spat-timer actor) 0.0
        (pull-look actor) 0.0)
  (let ((pull (pull actor)))
    (setf (vx pull) 0f0 (vz pull) 0f0)))

;;; Impacts: an actor thrown or knocked into a wall, a ceiling or another body fast enough
;;; is hurt, whatever sent it, and so is the body it hits. Onto a floor that holds for one a
;;; vortex threw; the player's own falls hurt only from higher up. Walking, running and
;;; sliding on ice stay under it.

(defparameter *crash-stagger* 25.0
  "Toward breaking a boss (stagger.lisp), a crash into a wall, a ceiling or a body hard enough to hurt it.")
(defparameter *impact-speed* 8.0
  "Speed in m/s into a wall, ceiling or body below which an actor is unhurt, and onto a floor for one thrown.")
(defparameter *fall-impact-speed* 13.0 "Speed in m/s onto a floor below which the player's own fall is unhurt: a 4 m drop.")
(defparameter *impact-per-speed* 2.5 "Damage per m/s over the speed that hurts.")
(defparameter *impact-max* 20 "The most damage one impact does.")

(defun impact-damage (speed &optional (threshold *impact-speed*))
  (max 1 (min *impact-max* (round (* *impact-per-speed* (- speed threshold))))))

(defgeneric hit-surface (actor speed x y z &key threshold by)
  (:documentation "ACTOR hit something at SPEED m/s going along X Y Z, the way into it: hurt
it if that is over THRESHOLD (*IMPACT-SPEED*). BY is what to blame, for the death screen."))

(defun strike-body (actor speed x z reach &key by)
  "ACTOR, stopped going along X Z at SPEED, may have run into another body: if one is within
REACH metres that way, it takes the impact too, the other way."
  (let ((len (sqrt (+ (* x x) (* z z)))))
    (when (and (< *impact-speed* speed) (< 1f-4 len))
      (let* ((feet (body-feet actor))
             (k (/ (max reach 0.1) len))
             (body (nth-value 1 (body-overlapping (+ (vx feet) (* k x)) (+ (vy feet) 0.05) (+ (vz feet) (* k z))
                                                  (float (body-radius actor) 0f0)
                                                  (- (float (body-height actor) 0f0) 0.05)
                                                  actor))))
        (when body
          (hit-surface body speed (- x) 0.0 (- z) :by (or by actor)))))))

(defun hit-across (actor hit-x hit-z dt &key by)
  "ACTOR moving along the ground or through the air was stopped going at HIT-X HIT-Z m/s
this DT-second tick: a wall or body it hit fast enough hurts it, and the body too."
  (let ((speed (sqrt (+ (* hit-x hit-x) (* hit-z hit-z)))))
    (when (< *impact-speed* speed)
      ;; Thrown into a window, it goes through (glass.lisp).
      (strike-panes-by-body (body-feet actor) (body-radius actor) (body-height actor) hit-x hit-z)
      (hit-surface actor speed hit-x 0.0 hit-z :by by)
      (strike-body actor speed hit-x hit-z (* speed dt) :by by))))

(define-shader-entity creature (billboard whirlable afflicted)
  ((template :initform NIL :reader creature-template
             :documentation "Its kind's MONSTER-TEMPLATE (monster.lisp), which filled its slots as it
was made, or NIL for a base class's.")
   (max-health :initarg :max-health :initform 30 :accessor max-health)
   (health :accessor health)
   (body-radius :initarg :body-radius :initform 0.35 :accessor body-radius
                :documentation "Half-width of the hit and collision box, in metres.")
   (step-height :initarg :step-height :initform 0.45 :accessor step-height
                :documentation "Tallest ledge it walks up or down; the player's is *STEP-HEIGHT*.")
   (walk-speed :initarg :walk-speed :initform 1.4 :accessor walk-speed :documentation "Metres per second.")
   (wander-radius :initarg :wander-radius :initform 4.0 :accessor wander-radius
                  :documentation "How far from home, in metres, it wanders to random spots.")
   (chase-speed :initarg :chase-speed :initform NIL :accessor chase-speed
                :documentation "Metres per second while hunting; NIL for WALK-SPEED.")
   (turn-speed :initarg :turn-speed :initform NIL :accessor turn-speed
               :documentation "Radians per second it turns; NIL to turn at once. A slow turner
can be got behind.")
   (pain-chance :initarg :pain-chance :initform 25 :reader pain-chance
                :documentation "Percent chance a hit makes it flinch and breaks off its walk or
attack; the weapon adds its pain bonus, up to *MAX-PAIN-CHANCE*.")
   (knockback-scale :initarg :knockback-scale :initform 1.0 :accessor knockback-scale
                    :documentation "How far blows knock it back, 1 for the usual distance.")
   (shield-views :initarg :shield-views :initform NIL :accessor shield-views
                 :documentation "The last billboard view (0 front .. 4 back) its shield covers: a
spell coming from where that view or a nearer one is seen is deflected (spells.lisp). NIL
for no shield.")
   (shield-reflects :initarg :shield-reflects :initform T :accessor shield-reflects
                    :documentation "True if its shield sends spells back the way they came; NIL to stop them.")
   (block-animation :initarg :block-animation :initform NIL :accessor block-animation
                    :documentation "Frame animation of the block pose, one sequence per view like
WALK-ANIMATION, spread over *BLOCK-TIME*; NIL to show nothing.")
   (brace :initform 0.0 :accessor brace :documentation "Seconds left of the block pose.")
   (reel :initform 0.0 :accessor reel
         :documentation "Seconds left of a reel: a full blow of the maul knocked its guard aside
(maul.lisp). It holds its flinch's stagger frame, does nothing, and its shield covers nothing.")
   (bash-poise :initform 0.0 :accessor bash-poise
               :documentation "Seconds left in which a shield bash can't stagger it and barely
moves it (sword.lisp): set by every bash that lands.")
   (guard-break :initarg :guard-break :initform NIL :reader guard-break
                :documentation "Seconds a blow of its that the player's shield blocks knocks the
shield down for (BREAK-GUARD, player.lisp); NIL for none.")
   (flanks :initarg :flanks :initform NIL :reader flanks
           :documentation "True if it walks round to the side of a raised shield instead of
attacking into it (FLANK).")
   (flanking :initform NIL :accessor flanking :documentation "True while it walks a flank's path.")
   (flank-timer :initform 0.0 :accessor flank-timer :documentation "Seconds until it may flank again.")
   (slot-yaw :initform NIL :accessor slot-yaw
             :documentation "Direction round the player, as a yaw, of the attack spot it has
claimed (ATTACK-SLOT), or NIL.")
   (slot-bans :initform () :accessor slot-bans
              :documentation "Yaws of attack spots it couldn't get to, kept off for *SLOT-BAN-TIME*.")
   (slot-ban-timer :initform 0.0 :accessor slot-ban-timer
                   :documentation "Seconds until it forgets SLOT-BANS.")
   (brain :initform :idle :accessor brain
          :documentation ":IDLE (standing), :WALKING along PATH or :ATTACKING.")
   (alert :initform 0.0 :accessor alert
          :documentation "Seconds it keeps hunting the player; it wanders at 0.")
   (look-timer :initform 0.0 :accessor look-timer :documentation "Seconds until it next looks for the player.")
   (replan-timer :initform 0.0 :accessor replan-timer :documentation "Seconds until a hunt plans a fresh path.")
   (attack-damage :initarg :attack-damage :initform NIL :accessor attack-damage
                  :documentation "Least and most health a blow takes; NIL for a creature without a melee attack.")
   (attack-spell :initarg :attack-spell :initform NIL :accessor attack-spell
                 :documentation "Spell it casts at the player instead of a blow, or NIL. Its
attack releases the spell on ATTACK-HIT-FRAME.")
   (attack-range :initarg :attack-range :initform 10.0 :accessor attack-range
                 :documentation "Metres within which a caster starts casting at a player it can see.")
   (keep-away :initarg :keep-away :initform 4.0 :accessor keep-away
              :documentation "Metres a caster backs off to keep between itself and the player.")
   (retreat-count :initform 0 :accessor retreat-count
                  :documentation "Steps back it has taken running from a target still too close (BACKS-OFF-P).")
   (hold-ground :initform 0.0 :accessor hold-ground
                :documentation "Seconds left that it stands its ground and casts however close its target is.")
   (cast-offset :initarg :cast-offset :initform 0.0 :accessor cast-offset
                :documentation "Metres to its right of its centre line that its spell leaves
from: where the casting hand is on the release frame.")
   (attack-reach :initarg :attack-reach :initform 0.6 :accessor attack-reach
                 :documentation "Metres from its body's edge to the player's that a blow reaches.")
   (attack-arc :initarg :attack-arc :initform 0.8 :accessor attack-arc
               :documentation "Radians either side of its facing that a blow reaches.")
   (attack-frame-times :initarg :attack-frame-times :initform '(0.4 0.1 0.25 0.3) :accessor attack-frame-times
                       :documentation "Seconds each attack animation frame shows.")
   (attack-hit-frame :initarg :attack-hit-frame :initform 2 :accessor attack-hit-frame
                     :documentation "Frame (from 0) on which the blow lands.")
   (attack-pause :initarg :attack-pause :initform 0.5 :accessor attack-pause
                 :documentation "Seconds it stands after an attack before the next move.")
   (lunge-speed :initarg :lunge-speed :initform NIL :accessor lunge-speed
                :documentation "Metres per second a melee creature steps in along its facing
until its blow lands, so backing off doesn't escape it (a sidestep does); NIL for none.")
   (attack-animation :initarg :attack-animation :initform NIL :accessor attack-animation
                     :documentation "Frame animation of the attack, one sequence per view like
WALK-ANIMATION; NIL to attack in the standing pose.")
   (attack-time :initform NIL :accessor attack-time :documentation "Seconds into the attack, or NIL.")
   (attack-pending :initform NIL :accessor attack-pending :documentation "True until the attack's blow has landed.")
   (idle-timer :initform (wander-pause) :accessor idle-timer :documentation "Seconds left standing.")
   (path :initform () :accessor path :documentation "Points still to walk to, nearest first.")
   (stuck :initform 0.0 :accessor stuck :documentation "Seconds its walk has been blocked.")
   (sidestep :initform 0.0 :accessor sidestep
             :documentation "Seconds left of stepping round a body in its way (WALK-PATH).")
   (sidestep-side :initform 1 :accessor sidestep-side
                  :documentation "Which way it steps round: 1 to its right, -1 to its left.")
   (sidestep-flipped :initform NIL :accessor sidestep-flipped
                     :documentation "True once this sidestep has turned to the other side, its first
side being shut too.")
   (walk-distance :initform 0.0 :accessor walk-distance
                  :documentation "Metres walked so far; picks the walk animation's frame.")
   (shuffling :initform 0.0 :accessor shuffling
              :documentation "Seconds its feet still shuffle, turning on the spot (SHUFFLE-FEET).")
   (step-count :initform 0 :accessor step-count
               :documentation "Footsteps WALK-DISTANCE had come to at the last one (CREATURE-STEPS).")
   (flounder-sound :initform NIL :accessor flounder-sound :documentation "Its splashing loop while afloat, or NIL.")
   (cry-timer :initform 0.0 :accessor cry-timer
              :documentation "Seconds before a vortex's burns may make it cry out in pain again.")
   (walk-animation :initarg :walk-animation :initform NIL :accessor walk-animation
                   :documentation "Frame animation of the walk: one cycle per view, in the
billboard's view order. NIL to glide in the standing pose.")
   (stride :initarg :stride :initform 0.35 :accessor stride
           :documentation "Metres walked per walk animation frame: half the way from toe to toe in the
side view of its strip, feet apart, at 64 art pixels a metre.")
   (gait-x :initform 0.0 :accessor gait-x
           :documentation "The way it walks, X and Z, as long as its gait surges (0 to 1): GAIT-OFFSET.")
   (gait-z :initform 0.0 :accessor gait-z)
   (gait-want-x :initform 0.0 :accessor gait-want-x :documentation "What this tick's walk would have GAIT-X be.")
   (gait-want-z :initform 0.0 :accessor gait-want-z)
   (hurt-animation :initarg :hurt-animation :initform NIL :accessor hurt-animation
                   :documentation "Frame animation of the flinch, one sequence per view like
WALK-ANIMATION, spread over *STAGGER-TIME*; NIL to squash the standing pose instead.")
   (momentum :initform (vec 0 0 0) :reader momentum
             :documentation "Velocity it slides with: a blow's knockback, and on ice its walk too.")
   (flight :initform (vec 0 0 0) :reader flight
           :documentation "Velocity it flies with while FLUNG (vortex.lisp).")
   (footing :initform NIL :accessor footing
            :documentation "The footing (*FOOTINGS*) it stands on this tick, or NIL.")
   (stagger :initform 0.0 :accessor stagger)
   (flash :initform 0.0 :accessor flash)
   (burn-timer :initform 0.0 :accessor burn-timer
               :documentation "Seconds until the next burn can land (liquids.lisp).")
   (dead :initform NIL :accessor dead :documentation "Seconds since death, or NIL while alive.")
   (death-animation :initarg :death-animation :initform NIL :accessor death-animation
                    :documentation "Frame animation played once on death, its last frame the
corpse; NIL to collapse into the floor instead.")
   (death-glow :initarg :death-glow :initform NIL :reader death-glow
               :documentation "Colour of the light a burning death gives off, or NIL for none.")
   (death-glow-radius :initarg :death-glow-radius :initform 3.0 :reader death-glow-radius)
   (death-glow-times :initarg :death-glow-times :initform '(0.1 0.2 0.4 0.8) :reader death-glow-times
                     :documentation "Seconds into the death that the glow starts, is at full
strength, starts to fade and is out, to match the fire in the death animation.")
   (death-lamp :initform NIL :accessor death-lamp :documentation "The lamp lit while its death glows.")
   (bleeds :initarg :bleeds :initform T :reader bleeds :documentation "True if a hit sprays blood (gore.lisp).")
   (undead :initarg :undead :initform NIL :reader undead
           :documentation "True for the risen dead, whom a necromancer's spells spare.")
   (death-blood :initarg :death-blood :initform NIL :reader death-blood
                :documentation "Drops of blood its death bursts out; NIL for *DEATH-BLOOD*. At 0
its corpse doesn't bleed either.")
   (bleeding :initform 0f0 :accessor bleeding :documentation "Seconds it keeps dripping blood.")
   (gibs :initarg :gibs :initform NIL :reader gibs
         :documentation "What a blow that overkills it tears it into (gore.lisp): groups of a
gib set's name in the blood strip, then a piece number for each gib, (:HEAD N) for the
one that flies from the top. NIL never tears apart.")
   (gib-scale :initarg :gib-scale :initform 1.0 :reader gib-scale
              :documentation "Size its gibs are drawn at, so one set serves every size of creature.")
   (gib-overkill :initarg :gib-overkill :initform NIL :reader gib-overkill
                 :documentation "Fraction of its most health a killing blow must overkill it by to
tear it apart; NIL for *GIB-OVERKILL*.")
   (gibbed :initform NIL :accessor gibbed :documentation "True while it lies torn apart.")
   (summoned :initarg :summoned :initform NIL :reader summoned
             :documentation "True if it came into the level mid-game (a raised skeleton): a
reset takes it away instead of reviving it.")
   (thaw :initform 0.0 :accessor thaw
         :documentation "Seconds before a skin's frost can freeze it again (FREEZE, skins.lisp).")
   (rising :initform 0.0 :accessor rising
           :documentation "Seconds left of getting up from where it was raised; it does
nothing else meanwhile, and plays its death backwards.")
   (stirring :initform 0.0 :accessor stirring
             :documentation "Seconds left of a corpse's twitching, as something raises it.")
   (drip-timer :initform 0f0 :accessor drip-timer :documentation "Seconds until its next drip.")
   (size-scale :initarg :size-scale :initform 1.0 :reader size-scale
               :documentation "How much bigger than its strips' own size it is drawn: a boss's
empowered form (boss.lisp). Its SPRITE-HEIGHT is already scaled.")
   (body-texture :reader body-texture :documentation "The standing atlas texture, for when it isn't walking or dying.")
   (home :reader home)
   (base-scaling :reader base-scaling)
   (quarry :initform NIL :accessor quarry
           :documentation "The actor it hunts, the player or a creature (HUNT-TARGET), or NIL: then
the player, if it is hostile to them (HOSTILE-P).")
   (sent :initform NIL :accessor sent
         :documentation "True while something sent it at its QUARRY (a raid, townsfolk.lisp): it keeps
after it unseen, and walks up to *SENT-MAX-WALK* to get there.")
   (summoner :initarg :summoner :initform NIL :accessor summoner
             :documentation "The creature that raised or summoned it, whose side it is on (ALLEGIANCE), or NIL.")
   (grudge :initform NIL :accessor grudge
           :documentation "A creature it would not fight but has turned on, struck by it *GRUDGE-STRIKES*
times (NOTE-GRUDGE): the two are hostile until one dies or it gives up the hunt.")
   (grudge-from :initform NIL :accessor grudge-from :documentation "The creature whose strikes it is counting, or NIL.")
   (grudge-count :initform 0 :accessor grudge-count :documentation "How many times GRUDGE-FROM has struck it.")
   (grudge-time :initform 0.0 :accessor grudge-time
                :documentation "Seconds left before it forgets GRUDGE-FROM's strikes: *GRUDGE-WINDOW* from the last.")
   (slain-by-player :initform NIL :accessor slain-by-player
                    :documentation "True once the player has killed it: what deeds count (townsfolk.lisp).")
))

(defmethod initialize-instance :after ((creature creature) &key)
  (setf (health creature) (max-health creature))
  (setf (slot-value creature 'home) (vcopy (location creature)))
  (setf (slot-value creature 'body-texture) (texture creature))
  (setf (slot-value creature 'base-scaling) (vcopy (scaling creature))))

(defgeneric pause-range (creature)
  (:documentation "Least and most seconds CREATURE stands between two strolls: *WANDER-PAUSE*.")
  (:method ((creature T)) *wander-pause*))

(defun wander-pause (&optional creature)
  "Seconds a wanderer (CREATURE, if given, by its PAUSE-RANGE) stands before moving on."
  (destructuring-bind (lo hi) (pause-range creature)
    (+ lo (random (float (- hi lo) 0f0)))))

(defun death-duration (creature)
  "Seconds from death until the corpse lies still."
  (let ((name (death-animation creature)))
    (if name
        (let ((animation (find-fx-animation name)))
          (/ (getf (animation-atlas animation) :frames) (animation-fps animation)))
        *death-time*)))

(defun spawn-creature (creature container)
  (vector-push-extend creature *creatures*)
  (enter creature container))

(defgeneric spares-p (caster target)
  (:documentation "True if CASTER's spells pass TARGET by (a necromancer's, its undead).")
  (:method (caster target) NIL))

(defun creature-at (point margin &optional ignore)
  "The first live creature other than IGNORE, or one IGNORE spares, whose body contains
POINT, grown by MARGIN metres, or NIL."
  (loop for c across *creatures*
        for loc = (location c)
        for r = (+ (body-radius c) margin)
        when (and (not (dead c))
                  (not (eq c ignore))
                  (not (and ignore (spares-p ignore c)))
                  (< (+ (expt (- (vx point) (vx loc)) 2) (expt (- (vz point) (vz loc)) 2)) (* r r))
                  (< (- (vy loc) margin) (vy point) (+ (vy loc) (sprite-height c) margin)))
          return c))

;;; Bodies: the player and live creatures block each other, as upright boxes like the
;;; solids. Corpses don't. Bodies move, so they aren't in *SOLIDS*, and the nav grid
;;; ignores them.

(defgeneric body-feet (thing) (:documentation "The bottom centre of THING's box."))
(defgeneric body-height (thing))
(defgeneric body-solid-p (thing) (:documentation "True while THING blocks other bodies."))

(defmethod body-feet ((creature creature)) (location creature))
(defmethod body-height ((creature creature)) (sprite-height creature))
(defmethod body-solid-p ((creature creature)) (not (or (dead creature) (whirl creature))))

(defvar *body-box* (make-array 6 :element-type 'single-float)
  "The box BODY-OVERLAPPING returns, reused by every call.")

(defun body-overlapping (x y z half-width height &optional ignore)
  "The first body other than IGNORE overlapped by an upright box standing at X Y Z,
HALF-WIDTH out from its centre line and HEIGHT tall, or NIL. Returns its box, like a
solid's (*BODY-BOX*, good until the next call), and the body."
  (flet ((hit (thing)
           (when (and thing (not (eq thing ignore)) (body-solid-p thing))
             (let ((feet (body-feet thing))
                   (r (float (body-radius thing) 0f0))
                   (box *body-box*))
               (setf (aref box 0) (- (vx feet) r) (aref box 1) (vy feet) (aref box 2) (- (vz feet) r)
                     (aref box 3) (+ (vx feet) r) (aref box 5) (+ (vz feet) r)
                     (aref box 4) (+ (vy feet) (float (body-height thing) 0f0)))
               (box-overlaps-p box x y z half-width height)))))
    (cond ((hit *player*) (values *body-box* *player*))
          (T (loop for c across *creatures*
                   when (hit c) return (values *body-box* c))))))

(defun creature-body-overlapping (creature)
  "The first other body CREATURE overlaps where it stands, as for BODY-OVERLAPPING."
  (let ((loc (location creature)))
    (body-overlapping (vx loc) (+ (vy loc) 0.05) (vz loc)
                      (float (body-radius creature) 0f0) (- (float (sprite-height creature) 0f0) 0.05)
                      creature)))

(defun move-creature (creature dx dz lift)
  "Move CREATURE by DX, DZ, one axis at a time, each step undone if it runs into a solid
(ignoring the LIFT metres above its feet: steps it can climb) or another body. Returns
whether the X move and whether the Z move were blocked."
  (let* ((loc (location creature))
         (r (float (body-radius creature) 0f0))
         (h (float (sprite-height creature) 0f0))
         ;; Already inside a body (revived under the player, say): let it walk out.
         (bodies (not (or *ignore-bodies* (creature-body-overlapping creature)))))
    (labels ((blocked ()
               (or (solid-overlapping (vx loc) (+ (vy loc) lift) (vz loc) r (- h lift))
                   (and bodies (creature-body-overlapping creature))))
             (try (axis delta)
               ;; Move DELTA along AXIS; blocked, undo it, or take the part that runs
               ;; along a wedge's diagonal instead. True if it got nowhere.
               (let ((ox (vx loc)) (oz (vz loc)))
                 (if (= axis 0) (incf (vx loc) delta) (incf (vz loc) delta))
                 (let ((s (blocked)))
                   (when s
                     (let ((diagonal (nth-value 1 (solid-flush s axis delta (vx loc) (vz loc) r))))
                       (setf (vx loc) ox (vz loc) oz)
                       (or (not diagonal)
                           (multiple-value-bind (sx sz) (slide-along s axis delta)
                             (incf (vx loc) sx) (incf (vz loc) sz)
                             (when (blocked) (setf (vx loc) ox (vz loc) oz) T)))))))))
      (values (unless (= 0 dx) (try 0 dx))
              (unless (= 0 dz) (try 2 dz))))))

(defgeneric always-pained-p (creature)
  (:documentation "True if a hit on CREATURE now breaks off what it's doing whatever the
pain roll says (a flyer's dive, flyer.lisp).")
  (:method ((creature creature)) NIL))

(defgeneric holds-through-pain-p (creature)
  (:documentation "True while no hit's pain breaks off what CREATURE is doing, whatever ALWAYS-PAINED-P
or the roll says (a boss winding up a move announced Move or Guard, omens.lisp). A killing blow and
FORCE-PAIN still do.")
  (:method ((creature creature)) NIL))

(defun pain-roll-p (creature bonus)
  "Roll whether a hit with pain bonus BONUS (percent) makes CREATURE flinch."
  (< (random 100 *roll-random*)
     (min *max-pain-chance* (+ (pain-chance creature) bonus))))

(defgeneric stays-dead-p (creature)
  (:documentation "True if CREATURE never comes back on the test level (*REVIVE-TIME*): one
summoned mid-game, a corpse laid for a boss (an Archnecromancer's, necromancer.lisp), or a boss.")
  (:method ((creature creature)) (or (summoned creature) (summoner creature))))

(defgeneric creature-sound (creature event)
  (:documentation "The clip (sound.lisp) CREATURE plays for EVENT: :ALERT on noticing the
player, :PAIN on a flinch, :DEATH, :WINDUP as an attack starts and :RELEASE on its hit frame;
a flyer's :FLAP, :DIVE and :CRASH (flyer.lisp), a leaper's :LEAP (ogre.lisp). NIL for none.
Its template's SOUNDS (monster.lisp), or a method of its class's."))

(defun creature-noise (creature event &optional (volume 1.0))
  "Play CREATURE's clip for EVENT where it stands."
  (let ((clip (creature-sound creature event)))
    (when clip (play-sound clip (location creature) volume))))

(defparameter *creature-step-volume* 0.9)
(defparameter *creature-step-reach* 25.0 "Metres from the player within which a creature's footsteps play.")

(defgeneric stride-scale (creature)
  (:documentation "What CREATURE's steps are lengthened by besides its size: a kind whose boss
walks faster with longer steps rather than only quicker ones (knight.lisp).")
  (:method ((creature creature)) 1.0))

(defun stride-length (creature)
  "Metres CREATURE walks per walk frame: its STRIDE, at the size it is drawn (a boss or an elite
is its kind's art drawn bigger, so its steps are longer), times its STRIDE-SCALE."
  (* (stride creature) (size-scale creature) (stride-scale creature)))

(defun gait-rate (creature)
  "Walk frames a second CREATURE walks at, its steps the length its art draws them."
  (/ (walking-speed creature) (stride-length creature)))

(defun gait-quickening (creature)
  "How much quicker than its art's steps CREATURE's come (*GAIT-LEAST-RATE*): 1, or more at a stroll."
  (let ((rate (gait-rate creature)))
    (if (< 0.0 rate *gait-least-rate*) (/ *gait-least-rate* rate) 1.0)))

(defun note-gait (creature x z share)
  "CREATURE walks along the unit direction X, Z this tick, at SHARE of its speed: how far it surges."
  (let ((k (float (/ (* share (max 0.0 (min 1.0 (/ (- *gait-fast* (gait-rate creature)) (- *gait-fast* *gait-slow*)))))
                     (gait-quickening creature))
                  0f0)))
    (setf (gait-want-x creature) (* k x)
          (gait-want-z creature) (* k z))))

(defun ease-gait (creature dt)
  "Bring CREATURE's gait toward what this tick's walk asked (NOTE-GAIT), or to a stand."
  (let ((k (float (min 1.0 (/ dt *gait-ease*)) 0f0)))
    (unless (and (= 0.0 (gait-want-x creature)) (= 0.0 (gait-want-z creature))
                 (= 0.0 (gait-x creature)) (= 0.0 (gait-z creature)))
      (flet ((ease (now want) (let ((new (+ now (* k (- want now))))) (if (< (abs new) 1f-3) 0.0 new))))
        (setf (gait-x creature) (ease (gait-x creature) (gait-want-x creature))
              (gait-z creature) (ease (gait-z creature) (gait-want-z creature)))))))

(defun gait-step (creature)
  "Steps CREATURE has walked: whole with both feet down, halfway to the next with its leg at the top."
  (* 0.5 (- (/ (walk-distance creature) (stride-length creature)) 0.5)))

(defun walk-frame (creature)
  "The frame of its walk CREATURE shows: even with both feet down, odd with a leg up (*GAIT-LIFT*)."
  (let ((down (- 1.0 *gait-lift*)))
    (multiple-value-bind (step part) (floor (+ (gait-step creature) (* 0.5 down)))
      (+ (* 2 step) (if (< part down) 0 1)))))

(defun gait-offset (creature)
  "Metres along its walk from its LOCATION that CREATURE is drawn (*GAIT-SURGE*): behind as it lifts a
leg, ahead as it sets it down."
  (let* ((step (gait-step creature))
         (part (float (- step (floor step)) 0f0)))
    (float (* -2.0 (stride-length creature) *gait-surge* #.(/ (* 2 (float pi 0f0)))
              (sin (* #.(* 2 (float pi 0f0)) part)))
           0f0)))

(defun creature-steps (creature)
  "A footstep (its :STEP clip) every two walk frames, from the distance walked: two to a cycle."
  (let ((n (floor (walk-distance creature) (* 2 (stride-length creature)))))
    (unless (= n (step-count creature))
      (when (and (< (step-count creature) n) (creature-walking-p creature) (not (afloat-p creature))
                 *player* (< (vdistance (location creature) (location *player*)) *creature-step-reach*))
        (creature-noise creature :step *creature-step-volume*))
      (setf (step-count creature) n))))

(defmethod leave :after ((creature creature) container)
  (setf (flounder-sound creature) (stop-loop (flounder-sound creature))))

(defgeneric dormant-p (creature)
  (:documentation "True while CREATURE sleeps: it neither thinks nor takes harm (a boss
before its arena is sealed, boss.lisp). A hit only flashes it.")
  (:method ((creature creature)) NIL))

(defgeneric townsfolk-p (creature)
  (:documentation "True if CREATURE is one of the settlement's townsfolk (townsfolk.lisp).")
  (:method (creature) (declare (ignore creature)) NIL))

(defgeneric harmed (creature amount by)
  (:documentation "CREATURE has just lost AMOUNT health to BY: the player, a creature, or NIL
for nothing in particular (lava, water). One that can fight turns on a hostile BY, unless what
it hunts already is in its reach; townsfolk also report the player to the watch (townsfolk.lisp).")
  (:method ((creature creature) amount by)
    (declare (ignore amount))
    (when (and by (not (keywordp by)) (attacker-p creature) (hostile-p creature by))
      (let ((now (hunt-target creature)))
        (unless (and now (not (eq now by)) (target-live-p now)
                     (target-within-p creature (* *attack-start-reach* (attack-reach creature)) now))
          (set-target creature by))))))

(defgeneric creature-died (creature by)
  (:documentation "CREATURE has just died, killed by BY, as for HARMED: the bag takes its
coin (pickups.lisp), the watch notes a murder (townsfolk.lisp).")
  (:method ((creature creature) by) (declare (ignore by))))

(defgeneric react-to-hit (creature)
  (:documentation "What CREATURE does after a hit it lived through, once HURT has done the
rest (the riftwalker blinks away, riftwalker.lisp).")
  (:method ((creature creature)) NIL))

(defgeneric add-stagger (creature amount)
  (:documentation "A right answer struck CREATURE, worth AMOUNT toward breaking it: only a boss keeps
the meter (stagger.lisp). Not the flinch's STAGGER, which is a timer.")
  (:method (creature amount) (declare (ignore creature amount)) NIL))

(defgeneric damage-scale (creature)
  (:documentation "What CREATURE's damage taken is multiplied by: more while a boss is broken.")
  (:method (creature) (declare (ignore creature)) 1.0))

(defgeneric soak-damage (creature amount)
  (:documentation "The part of AMOUNT, already scaled, that CREATURE's health loses: a pool kept apart
from it takes the rest (the Winter Crone's while her effigies stand, hag.lisp). The blow's blood, flash
and flinch are the whole blow's.")
  (:method (creature amount) (declare (ignore creature)) amount))

(defgeneric holds-off-freeze-p (creature)
  (:documentation "True while CREATURE can't be frozen: a boss broken, or just after (stagger.lisp).")
  (:method (creature) (declare (ignore creature)) NIL))

(defgeneric rear-scale (creature from)
  (:documentation "What a blow struck from point FROM (NIL: from the player) does to CREATURE against one
from in front: a boss's kit makes one from behind count more (boss.lisp).")
  (:method (creature from) (declare (ignore creature from)) 1.0))

(defun scaled-damage (creature amount &optional (from NIL from-p))
  (let ((scale (* (damage-scale creature) (if from-p (rear-scale creature from) 1.0))))
    (if (= scale 1.0) amount (round (* amount scale)))))

(defun hurt (creature amount &key from (pain-bonus 0) by force-pain gib-overkill stagger)
  "Take AMOUNT health from CREATURE, struck from point FROM (NIL: from the player), which
the blood sprays away from, by BY (as for HARMED). It flinches and breaks off what it's
doing on a pain roll, its PAIN-CHANCE plus PAIN-BONUS percent, or whatever it says with
FORCE-PAIN (a charge countered by the spear). GIB-OVERKILL, if given, tears it apart on a
killing blow that overkills by that fraction of its most, if its own needs more (the maul's).
STAGGER, if given, is what the blow was worth toward breaking a boss (ADD-STAGGER)."
  (when (and (dormant-p creature) (not (dead creature)))
    (setf (flash creature) *flash-time*)
    (return-from hurt))
  (unless (dead creature)
    (setf amount (scaled-damage creature amount from))
    (decf (health creature) (soak-damage creature amount))
    ;; The blow on the body, whatever struck it: a pain cry is the flinch's.
    (play-sound (if (bleeds creature) :flesh-hit :bone-hit) (location creature))
    (when (bleeds creature)
      (bleed creature amount from))
    (setf (flash creature) *flash-time*
          (alert creature) (alert-time))
    (when (or (<= (health creature) 0)
              force-pain
              (and (not (holds-through-pain-p creature))
                   (or (always-pained-p creature)
                       (pain-roll-p creature pain-bonus))))
      ;; Stop (a hit breaks off an attack too), and plan afresh once the flinch is over:
      ;; knockback moves it off its path.
      (setf (stagger creature) *stagger-time*)
      (stop-walking creature *hurt-pause*)
      (when (< 0 (health creature))
        (creature-noise creature :pain)))
    ;; A blow between two creatures doesn't freeze the world: the player isn't in that fight.
    (unless (typep by 'creature)
      (hit-stop *hit-stop-time* creature))
    (when (<= (health creature) 0)
      (creature-noise creature :death)
      (confirm-kill creature by)
      (cond ((gib-p creature amount gib-overkill)
             (tear-apart creature :from from))
            ((bleeds creature)
             (bleed-out creature)))
      (setf (dead creature) 0.0)
      (creature-died creature by))
    (note-grudge creature by)
    (harmed creature amount by)
    (unless (dead creature)
      (when stagger
        (add-stagger creature stagger))
      (react-to-hit creature))))

(defparameter *grudge-strikes* 3
  "Strikes by one creature of another kind that turn a creature on it (NOTE-GRUDGE), so one stray
blow, an ogre's landing or a grave circle, doesn't set the level fighting.")
(defparameter *grudge-window* 12.0 "Seconds within which a striker's strikes count toward a grudge.")

(defun same-kind-p (a b)
  "True if A and B are of a kind: an elite or a boss is of its own kind."
  (or (typep a (type-of b)) (typep b (type-of a))))

(defun note-grudge (creature by)
  "Count a blow at CREATURE by BY, a creature it isn't hostile to; at *GRUDGE-STRIKES* it bears BY a grudge."
  (when (and (typep by 'creature) (not (eq by creature)) (not (dead creature)) (not (dead by))
             (not (same-kind-p creature by)) (not (hostile-p creature by)))
    (unless (eq by (grudge-from creature))
      (setf (grudge-from creature) by
            (grudge-count creature) 0))
    (setf (grudge-time creature) *grudge-window*)
    (when (<= *grudge-strikes* (incf (grudge-count creature)))
      (setf (grudge creature) by
            (grudge-from creature) NIL
            (grudge-count creature) 0))))

(defmethod hit-surface ((creature creature) speed x y z &key (threshold *impact-speed*) by)
  (when (< threshold speed)
    (let ((loc (location creature))
          (*damage-source* (or *damage-source* "Impact")))
      ;; Struck from the side away from what it hit, so the blood sprays onto it. A boss so
      ;; thrown staggers (stagger.lisp).
      (hurt creature (impact-damage speed threshold) :by by :stagger *crash-stagger*
            :from (vec (- (vx loc) x) (- (+ (vy loc) (* 0.5 (sprite-height creature))) y) (- (vz loc) z))))))

(defun burn (creature amount &key by)
  "Take AMOUNT health from CREATURE standing in lava or drowning, or whirled by BY's tornado:
a flash and it notices, but no flinch, blood or hit-stop, which would freeze the game every burn."
  (unless (or (dead creature) (dormant-p creature))
    (setf amount (soak-damage creature (scaled-damage creature amount)))
    (decf (health creature) amount)
    (setf (flash creature) *flash-time*
          (alert creature) (alert-time))
    (when (<= (health creature) 0)
      (stop-walking creature)
      (creature-noise creature :death)
      (setf (dead creature) 0.0)
      (creature-died creature by))
    (harmed creature amount by)))

;;; Hit-stop needs the player to see what caused it (HIT-STOP's SOURCE), and a melee kill holds the
;;; world a little longer than a melee hit.

(defparameter *kill-hit-stop* 0.10
  "Seconds of hit-stop on a killing melee blow by the player (a hit's is *HIT-STOP-TIME*). Not a
spell's kill: hit-stop is the language of a blow landing.")
(defparameter *big-kill-hit-stop* 0.14
  "Seconds of hit-stop on a killing melee blow by the player at a creature of *BIG-KILL-HEALTH* or more.")
(defparameter *big-kill-health* 100
  "MAX-HEALTH from which a kill is a big one: the ogre, the bloodroot, an elite knight, a boss.")
(defparameter *seen-point-radius* 0.6
  "Metres round a point source of hit-stop (a blow with no creature behind it) that counts as seen.")

(defvar *melee-blow* NIL
  "True while the player's melee blow lands (UPDATE-WEAPONS, sword.lisp), so a kill it makes gets
*KILL-HIT-STOP*.")

(defun confirm-kill (creature by)
  "CREATURE has just died to BY: a melee blow of the player's holds the world *KILL-HIT-STOP*, a big
kill's longer."
  (when (and *melee-blow* by (eq by *player*))
    (hit-stop (if (<= *big-kill-health* (max-health creature)) *big-kill-hit-stop* *kill-hit-stop*)
              creature)))

(defun player-sight-clear-p (x y z)
  "True if nothing solid stands between the player's eye and point X Y Z. Conses nothing."
  (let* ((eye (location *player*))
         (ex (vx eye)) (ey (vy eye)) (ez (vz eye))
         (dx (- x ex)) (dy (- y ey)) (dz (- z ez))
         (steps (ceiling (sqrt (+ (* dx dx) (* dy dy) (* dz dz))) 0.1)))
    (loop with step = (/ 1f0 (max 1 steps))
          for i from 1 below steps
          for k single-float = (* i step)
          never (solid-at (+ ex (* k dx)) (+ ey (* k dy)) (+ ez (* k dz))))))

(defun player-sees-p (source)
  "True if the player can see SOURCE, a creature or a point: the middle or, for a creature, the top
of its body (a sphere of its BODY-RADIUS; a point's of *SEEN-POINT-RADIUS*) within the view, with a
clear line from the eye to it. True with no player or window."
  (let ((player *player*)
        (context (and +main+ (context +main+))))
    (if (or (null player) (null context) (not (typep player 'fps-camera)))
        T
        (multiple-value-bind (x y z r top)
            (if (typep source 'creature)
                (let ((feet (body-feet source))
                      (h (float (sprite-height source) 0f0)))
                  (values (vx feet) (+ (vy feet) (* 0.5 h)) (vz feet)
                          (float (body-radius source) 0f0) (+ (vy feet) (* 0.85 h))))
                (values (vx source) (vy source) (vz source)
                        (float *seen-point-radius* 0f0) (+ (vy source) *seen-point-radius*)))
          (let* ((eye (location player))
                 (pitch (vx (rotation player)))
                 (yaw (vy (rotation player)))
                 (cy (cos yaw)) (sy (sin yaw)) (cp (cos pitch)) (sp (sin pitch))
                 (tan-y (tan (* (float (/ pi 360) 0f0) (float (fov player) 0f0))))
                 (tan-x (* tan-y (/ (float (max 1 (width context)) 0f0) (max 1 (height context))))))
            (flet ((seen-at (py)
                     (and (sphere-in-view-p (- x (vx eye)) (- py (vy eye)) (- z (vz eye)) r cy sy cp sp tan-x tan-y)
                          (player-sight-clear-p x py z))))
              (or (seen-at y) (seen-at top))))))))

(defun escape-liquid (creature)
  "Set CREATURE, standing in lava or afloat in deep water, walking to the nearest dry cell.
In the middle of a stream, lava wall to wall, or of a pool that is several metres off, so
look further if need be."
  (when *nav-grid*
    (multiple-value-bind (i j k)
        (let ((*nav-hazards* :avoid)
              (loc (location creature)) (r (body-radius creature)) (h (sprite-height creature)))
          (multiple-value-bind (i j k) (nav-nearest-fitting loc r h :search 4)
            (if i
                (values i j k)
                (nav-nearest-fitting loc r h :search 12))))
      (when i
        (setf (path creature) (list (nav-point i j k))
              (brain creature) :walking
              (stuck creature) 0.0)))))

(defun shielded-p (creature from)
  "True if CREATURE's shield covers it against a blow from point FROM: the view of it
seen from FROM is one its shield covers, and the maul hasn't knocked it aside (REEL)."
  (and (shield-views creature)
       (not (dead creature))
       (<= (reel creature) 0.0)
       (<= (billboard-view creature from) (shield-views creature))))

(defun block-hit (creature)
  "React to a spell striking CREATURE's shield: no damage, a faint flash, the block pose
and a moment's brace, unless it's in the middle of an attack."
  (setf (flash creature) (max (flash creature) (* 0.4 *flash-time*))
        (alert creature) (alert-time))
  (shield-sparks creature)
  (unless (eq (brain creature) :attacking)
    (setf (brace creature) *block-time*)
    (stop-walking creature *block-time*))
  (hit-stop *block-hit-stop* creature))

(defun push-creature (creature direction speed &key heft)
  "Knock CREATURE along DIRECTION (only its horizontal part counts) at SPEED m/s, scaled
by its KNOCKBACK-SCALE, or with HEFT (the maul's) by its square root, so the heavy move too."
  (let ((len (/ (sqrt (+ (expt (vx direction) 2) (expt (vz direction) 2)))
                (let ((scale (float (knockback-scale creature) 0f0)))
                  (if heft (sqrt scale) scale))))
        (kb (momentum creature)))
    (when (< 1f-4 len)
      (setf (vx kb) (* speed (/ (vx direction) len))
            (vz kb) (* speed (/ (vz direction) len))))))

(defparameter *shove-hold-speed* 1.5
  "Metres per second of knockback above which a creature can't walk or lunge: shoved, it is
carried until it slows, rather than walking straight back through the push.")

(defun walk-top-speed (creature footing)
  "The fastest CREATURE's own walk carries it on FOOTING (NIL for a floor that grips)."
  (* (walking-speed creature) (if footing (footing-property footing :top-speed) 1.0)))

(defun shoved-p (creature)
  "True while knockback carries CREATURE too fast for its own feet. On ice, where its momentum
is its walk too, while it goes faster than its walk reaches there: a blow sent it."
  (let* ((kb (momentum creature))
         (footing (footing creature))
         (hold (if footing (walk-top-speed creature footing) *shove-hold-speed*)))
    (< (* hold hold) (+ (expt (vx kb) 2) (expt (vz kb) 2)))))

(defun slide (creature dt)
  "Move by its momentum for DT seconds, stopping at solids and bodies, then slow it by
friction: on ice by the footing's, and while it walks there it climbs steps as it walks."
  (let ((kb (momentum creature))
        (footing (footing creature))
        (walking (eq (brain creature) :walking)))
    (multiple-value-bind (x-blocked z-blocked)
        (move-creature creature (* (vx kb) dt) (* (vz kb) dt)
                       (if (and footing walking) (move-lift creature) 0.05))
      (let ((hit-x (if x-blocked (vx kb) 0.0))
            (hit-z (if z-blocked (vz kb) 0.0)))
        (when x-blocked (setf (vx kb) 0.0))
        (when z-blocked (setf (vz kb) 0.0))
        ;; Knocked into something hard. Its own walk on ice doesn't count, but on ice a blow's
        ;; knockback and the walk share the momentum and it walks on: faster than its walk
        ;; reaches there, the rest came from the blow.
        (when (or (not walking)
                  (< (walk-top-speed creature footing) (sqrt (+ (* hit-x hit-x) (* hit-z hit-z)))))
          (hit-across creature hit-x hit-z dt))))
    ;; A wind's push (a blizzard's), before friction: on a floor the friction takes it, on ice it
    ;; builds up.
    (multiple-value-bind (ax az) (wind-push-on creature)
      (setf (vx kb) (+ (vx kb) (* ax dt))
            (vz kb) (+ (vz kb) (* az dt)))
      ;; Pushed, it doesn't come to a stop on ice: the push is under the stop speed a tick.
      (when (or (/= ax 0.0) (/= az 0.0))
        (setf walking T)))
    (if footing
        (footing-drag kb footing dt (not walking))
        (let* ((speed (sqrt (+ (expt (vx kb) 2) (expt (vz kb) 2))))
               (slower (max 0.0 (- speed (* *knockback-friction* dt)))))
          (if (< speed 1f-4)
              (setf (vx kb) 0.0 (vz kb) 0.0)
              (setf (vx kb) (* (vx kb) (/ slower speed)) (vz kb) (* (vz kb) (/ slower speed))))))))

(defun walking-speed (creature)
  (* (if (hunting-p creature) (or (chase-speed creature) (walk-speed creature)) (walk-speed creature))
     (if (afloat-p creature) *flounder-speed* 1.0)
     (slow-factor creature)))

;;; Deep water (liquids.lisp): its surface is a floor on the nav grid, so a walker shoved
;;; in settles onto it like any floor, and is drawn sunk to the chest. Afloat it can't
;;; fight: it flounders toward the nearest dry floor, slowed and drowning, and walks out
;;; up the step onto the ledge. Its paths otherwise keep out of water.

(defgeneric floats-p (creature)
  (:documentation "True if CREATURE ends up afloat on deep water it gets onto: a walker.
A flyer hovers over it.")
  (:method ((creature creature)) T))

(defun afloat-p (creature)
  "True if CREATURE stands on deep water's surface."
  (and (floats-p creature)
       (let* ((loc (location creature))
              (water (swim-liquid-at (vx loc) (- (vy loc) 0.05) (vz loc))))
         (and water (< (- (aref (liquid-bounds water) 4) (vy loc)) 0.1)))))

(defvar *sink-offset* (vec3) "Scratch: how far an afloat creature is drawn below its location.")

(defvar *gait-offset* (vec3) "Scratch: how far a walking creature is drawn from its location (GAIT-OFFSET).")

(defgeneric draw-sink (creature)
  (:documentation "Metres CREATURE is drawn below its location: afloat, *FLOAT-SINK* of its height; an
Archnecromancer sinking through the floor (necromancer.lisp).")
  (:method ((creature creature))
    (if (afloat-p creature) (* *float-sink* (sprite-height creature)) 0.0)))

;; Afloat, drawn sunk: the water's surface, drawn after it, covers what is below; the floor, what sinks
;; through it. Before the sprite's own transform, so the offset is in world space.
(defmethod apply-transforms :around ((creature creature))
  (let ((sink (draw-sink creature)))
    (when (< 0 sink)
      (setf (vy *sink-offset*) (float (- sink) 0f0))
      (translate *sink-offset*)))
  (unless (or (dead creature) (null (walk-animation creature))
              (and (= 0.0 (gait-x creature)) (= 0.0 (gait-z creature))))
    (let ((d (gait-offset creature)))
      (setf (vx *gait-offset*) (* d (gait-x creature))
            (vz *gait-offset*) (* d (gait-z creature)))
      (translate *gait-offset*)))
  (call-next-method))

(defun flounder (creature dt)
  "Make for the nearest dry floor (ESCAPE-LIQUID) for DT seconds: CREATURE is afloat."
  (unless (and (eq (brain creature) :walking) (path creature))
    (stop-walking creature 0.0)
    (escape-liquid creature))
  (when (eq (brain creature) :walking)
    (walk-path creature dt)))

(defgeneric slips-on-rime-p (creature)
  (:documentation "True if a skin's footing (SKIN-FOOTING, greybox.lisp: a rime patch's ice) is
CREATURE's footing too; NIL for one at home on it (the rime hag on her own ice).")
  (:method ((creature creature)) T))

(defgeneric taught-effect (creature)
  (:documentation "The effect (a glyph's :TEACHES, pickups.lisp) CREATURE drops the glyph of when
the player kills it not knowing it, or NIL: an elemental foe teaches its element. Its template's
TEACHES (monster.lisp)."))

(defun update-footing (creature)
  "Find the footing CREATURE stands on: a skin's, if it slips on one (SLIPS-ON-RIME-P), else its
floor's. Stepping onto ice mid-walk, it carries its walk's speed onto it as momentum, so it
doesn't stall at the edge."
  (let ((footing (and *nav-grid* (let ((loc (location creature)))
                                   (or (and (slips-on-rime-p creature)
                                            (skin-footing (vx loc) (vy loc) (vz loc)))
                                       (nav-footing-at (vx loc) (vy loc) (vz loc)))))))
    (when (and footing (not (footing creature)) (not (dead creature)) (eq (brain creature) :walking))
      (let ((m (momentum creature))
            (speed (walking-speed creature))
            (yaw (facing creature)))
        (when (< (+ (expt (vx m) 2) (expt (vz m) 2)) (* speed speed))
          (setf (vx m) (float (* speed (sin yaw)) 0f0)
                (vz m) (float (* speed (- (cos yaw))) 0f0)))))
    (setf (footing creature) footing)))

(defgeneric calm-p (creature)
  (:documentation "True while CREATURE, a townsperson nobody has provoked (townsfolk.lisp), is at
peace with the player: it talks, and isn't hostile to them (HOSTILE-P).")
  (:method ((creature creature)) NIL))

(defun attacker-p (creature)
  "True if CREATURE has an attack at all; HOSTILE-P says at whom."
  (or (attack-damage creature) (attack-spell creature)))

(defun hunting-p (creature)
  (and (attacker-p creature) (< 0 (alert creature)) (hunt-target creature)))

(defun stop-walking (creature &optional (pause (if (hunting-p creature) *chase-pause* (wander-pause creature))))
  "Stand still, walking or attacking, for PAUSE seconds."
  (setf (brain creature) :idle
        (path creature) ()
        (flanking creature) NIL
        (sidestep creature) 0.0
        (stuck creature) 0.0
        (attack-time creature) NIL
        (idle-timer creature) pause))

(defgeneric nav-hazards (creature)
  (:documentation "How CREATURE's paths treat lava and deep water (*NAV-HAZARDS*, nav.lisp):
a walker keeps out of them, wading lava only when no other way reaches the player; a flyer
ignores lava and paths over water.")
  (:method ((creature creature)) :avoid))

(defgeneric move-lift (creature)
  (:documentation "Metres above its feet that a moving CREATURE ignores solids in: the
ledges it climbs. A flyer has nothing to climb.")
  (:method ((creature creature)) (step-height creature)))

(defgeneric keep-height (creature dt)
  (:documentation "Each tick, dead or alive, move CREATURE to the height it belongs at.
A walker settles onto the floor; a flyer (flyer.lisp) hovers, dives and falls.")
  (:method ((creature creature) dt)
    (unless (dead creature)
      (settle creature dt))))

(defgeneric break-flight (creature)
  (:documentation "A vortex caught CREATURE: forget any flight of its own (an ogre's leap, a
flyer's dive), which KEEP-HEIGHT would otherwise carry on with once it lands.")
  (:method ((creature creature)) NIL))

(defgeneric land-thrown (creature)
  (:documentation "A vortex threw CREATURE and it has just come to the floor: alive, it
staggers; a flyer lies downed.")
  (:method ((creature creature))
    (setf (stagger creature) *stagger-time*)
    (stop-walking creature *hurt-pause*)))

(defun ground-point (creature)
  "Where CREATURE plans its moves from: its feet, or for one in the air, the floor
under them. The nav grid only knows floors."
  (let* ((loc (location creature))
         (floor (and *nav-grid* (nav-floor-at (vx loc) (vy loc) (vz loc)))))
    (if (and floor (< *nav-layer-above* (- (vy loc) floor)))
        (vec (vx loc) floor (vz loc))
        loc)))

(defgeneric walk-share (creature yaw distance)
  (:documentation "The share of its speed CREATURE walks at toward a point DISTANCE metres off in
direction YAW: all of it facing near enough that way, less the further off it faces, none facing away,
so one that turns slowly comes round before it sets off instead of gliding there backward. A flyer
drifts any way it likes (flyer.lisp), and nothing stands turning in lava.")
  (:method ((creature creature) yaw distance)
    (if (or (null (turn-speed creature)) (< distance *walk-near*))
        1.0
        (let ((off (abs (wrap-angle (- (float yaw 0f0) (float (facing creature) 0f0)))))
              (free (float *walk-free-angle* 0f0))
              (stop (float *walk-stop-angle* 0f0))
              (loc (location creature)))
          (cond ((<= off free) 1.0)
                ((< 0 (hazard-at (vx loc) (+ (vy loc) 0.05) (vz loc))) 1.0)
                ((<= stop off) 0.0)
                (T (/ (- stop off) (- stop free))))))))

(defun shuffle-feet (creature from dt)
  "CREATURE has turned from facing FROM in the last DT seconds: step its feet round with it (its walk
frames, *SHUFFLE-FRAMES* a radian), unless it hardly turned."
  (let ((turned (abs (wrap-angle (- (float (facing creature) 0f0) (float from 0f0))))))
    (when (< (* *shuffle-rate* dt) turned)
      (setf (shuffling creature) *shuffle-tail*)
      ;; One that turns at once takes a step, not a whirl of them.
      (incf (walk-distance creature) (* (min turned 0.1) *shuffle-frames* (stride-length creature))))))

(defun skid-path (creature dt)
  "Walk DT seconds toward the next point of the path on ice: face it and push the momentum
toward it (SLIDE does the moving), so it is slow to get going and overshoots. A point is
reached near it or once gone past it. Going too slowly for *STUCK-TIME*, it gives up."
  (let* ((loc (location creature))
         (target (first (path creature)))
         (m (momentum creature))
         (dx (- (vx target) (vx loc)))
         (dz (- (vz target) (vz loc)))
         (distance (sqrt (+ (* dx dx) (* dz dz))))
         (speed (walking-speed creature)))
    (when (< 1f-4 distance)
      (let ((yaw (atan2f dx (- dz))))
        (turn-to creature yaw dt)
        (setf speed (* speed (walk-share creature yaw distance))))
      (footing-push m (/ dx distance) (/ dz distance) speed (footing creature) dt))
    ;; The legs scrabble at the walk's pace, whatever the ice makes of it.
    (incf (walk-distance creature) (* (walking-speed creature) dt))
    (setf (stuck creature) (if (< (+ (expt (vx m) 2) (expt (vz m) 2)) (expt (* 0.25 speed) 2))
                               (+ (stuck creature) dt)
                               0.0))
    (cond ((or (< distance *skid-arrive*)
               (and (< distance *skid-pass*) (< (+ (* dx (vx m)) (* dz (vz m))) 0)))
           (unless (setf (path creature) (rest (path creature)))
             (stop-walking creature)))
          ((< *stuck-time* (stuck creature))
           (ban-slot creature)
           (stop-walking creature *stuck-pause*)))))

(defun body-ahead (creature fx fz)
  "The creature whose body stands in CREATURE's way along FX FZ (a unit vector), or NIL.
Not its target, which it walks into to attack, nor the player."
  (let ((loc (location creature)))
    (multiple-value-bind (box body)
        (body-overlapping (+ (vx loc) (* 0.1 fx)) (+ (vy loc) 0.05) (+ (vz loc) (* 0.1 fz))
                          (float (body-radius creature) 0f0) (- (float (sprite-height creature) 0f0) 0.05)
                          creature)
      (declare (ignore box))
      (and body (not (eq body *player*)) (not (eq body (hunt-target creature))) body))))

(defun walk-path (creature dt)
  "Walk DT seconds toward the next point of the path, facing the way it goes. Blocked
by a body it slides along it, and stopped dead by another creature's it steps round it
for *SIDESTEP-TIME* (the other way if that side is shut too); a hunter stopped by one
standing still plans afresh instead, round it (STANDING-BODIES), unless it just did.
Blocked for *STUCK-TIME*, it gives up the path. On ice it skids instead (SKID-PATH)."
  (when (shoved-p creature)
    (return-from walk-path))
  (when (footing creature)
    (return-from walk-path (skid-path creature dt)))
  (let* ((loc (location creature))
         (target (first (path creature)))
         (dx (- (vx target) (vx loc)))
         (dz (- (vz target) (vz loc)))
         (distance (sqrt (+ (* dx dx) (* dz dz))))
         (speed (walking-speed creature))
         (step (min distance (* speed dt)))
         (x0 (vx loc))
         (z0 (vz loc))
         (fx (if (< 1f-4 distance) (/ dx distance) 0.0))
         (fz (if (< 1f-4 distance) (/ dz distance) 0.0))
         (dodging (< 0.0 (sidestep creature)))
         (from (float (facing creature) 0f0))
         (share 1.0))
    (when (< 1f-4 distance)
      ;; Stepping round a body: mostly across the way, a little on. Its right is (-fz, fx).
      (let* ((side (float (sidestep-side creature) 0f0))
             (across (if dodging *sidestep-across* 0.0))
             (mx (+ (* across side (- fz)) (* (- 1.0 across) fx)))
             (mz (+ (* across side fx) (* (- 1.0 across) fz)))
             (ml (sqrt (+ (* mx mx) (* mz mz)))))
        (let ((yaw (atan2f mx (- mz))))
          (turn-to creature yaw dt)
          (setf share (walk-share creature yaw distance)
                step (* step share)))
        (move-creature creature (* step (/ mx ml)) (* step (/ mz ml)) (move-lift creature))))
    (let* ((moved (sqrt (+ (expt (- (vx loc) x0) 2) (expt (- (vz loc) z0) 2))))
           (blocked (and (< 1f-4 distance) (< moved (* 0.25 step))))
           (dodge (and blocked (not dodging) (body-ahead creature fx fz))))
      (when (< (* 0.5 step) moved)
        (note-gait creature (/ (- (vx loc) x0) moved) (/ (- (vz loc) z0) moved) share))
      ;; Its feet keep pace with the ground or, coming round slowly, with its turn.
      (if (< share 1.0)
          (progn (shuffle-feet creature from dt)
                 (incf (walk-distance creature) (* share moved (gait-quickening creature))))
          (incf (walk-distance creature) (* moved (gait-quickening creature))))
      (when dodging
        (decf (sidestep creature) (* share dt)))
      (cond ((and dodge (hunting-p creature) (not (flanking creature))
                  (not (eq (brain dodge) :walking))
                  (< (replan-timer creature) (- *chase-replan* 0.2)))
             ;; It stopped after this path was planned: the next plan goes round it.
             (setf (replan-timer creature) 0.0))
            (dodge
             ;; Another creature in the way: step round it, on the side away from its centre.
             (let ((loc2 (location dodge)))
               (setf (sidestep-side creature)
                     (if (< 0 (+ (* (- (vx loc2) (vx loc)) (- fz)) (* (- (vz loc2) (vz loc)) fx))) -1 1)
                     (sidestep creature) *sidestep-time*
                     (sidestep-flipped creature) NIL)))
            ((and blocked dodging (not (sidestep-flipped creature)))
             ;; That way round is shut too: try the other.
             (setf (sidestep-side creature) (- (sidestep-side creature))
                   (sidestep creature) *sidestep-time*
                   (sidestep-flipped creature) T)))
      (setf (stuck creature) (if (and blocked (not dodge)) (+ (stuck creature) dt) 0.0))
      (cond ((< (+ (expt (- (vx target) (vx loc)) 2) (expt (- (vz target) (vz loc)) 2)) 1f-6)
             (unless (setf (path creature) (rest (path creature)))
               (stop-walking creature)))
            ((< *stuck-time* (stuck creature))
             (ban-slot creature)
             (stop-walking creature *stuck-pause*))))))

(defun plan-wander (creature)
  "Set off for a random spot it can reach within WANDER-RADIUS of home."
  (let* ((loc (ground-point creature))
         (path (flet ((spot (around)
                        (nav-reachable-spot loc (body-radius creature) (sprite-height creature)
                                            (step-height creature)
                                            :around around :within (wander-radius creature))))
                 ;; Somewhere near home; if it got pushed too far for that, near itself.
                 (or (spot (home creature)) (spot loc)))))
    (if path
        (setf (path creature) path
              (brain creature) :walking)
        (setf (idle-timer creature) (wander-pause creature)))))

;;; Hunting: a creature that can attack notices the player in front of it within
;;; *SIGHT-RANGE* (or close behind it), and when hit. While alert it chases the player
;;; along the nav grid and attacks within reach; the blow lands on ATTACK-HIT-FRAME if
;;; the player is still in reach and in front of it. A caster (ATTACK-SPELL) instead
;;; stops to cast within ATTACK-RANGE wherever it has a clear line to the player, and
;;; backs off when the player comes within KEEP-AWAY.

;;; Targets. What a creature hunts is its target: the player, or any other actor (a
;;; creature). Its bodily questions are the body protocol's (BODY-FEET, BODY-RADIUS,
;;; BODY-HEIGHT); these are the rest a hunt asks of it, a method each for the player
;;; (player.lisp) and for a creature.

(defgeneric aim-height (target)
  (:documentation "Metres above TARGET's feet that a spell is aimed at: the chest.")
  (:method ((creature creature)) (* 0.6 (sprite-height creature))))

(defgeneric target-facing (target)
  (:documentation "The way TARGET faces, as a yaw.")
  (:method ((creature creature)) (facing creature)))

(defgeneric target-live-p (target)
  (:documentation "True while TARGET can be hunted: alive, and not asleep.")
  (:method ((creature creature)) (and (not (dead creature)) (not (dormant-p creature)))))

(defgeneric target-guarding-p (target from &optional margin)
  (:documentation "True if TARGET holds a shield up toward point FROM, within MARGIN radians
past its arc: what a creature that FLANKS walks round. Only the player has one to hold up.")
  (:method ((creature creature) from &optional margin)
    (declare (ignore from margin))
    NIL))

(defgeneric target-swimming-p (target)
  (:documentation "True while TARGET is in deep water, where nothing can be drawn on the floor under it.")
  (:method ((creature creature)) (afloat-p creature)))

(defparameter *creature-blow-shove* 3.0 "Metres per second a creature's blow knocks another creature back.")

(defgeneric strike-target (target amount from &key by shove lift guard-break unblockable)
  (:documentation "A blow of AMOUNT at TARGET from point FROM, by BY. SHOVE is T for the usual
knockback, a speed in m/s, or NIL; LIFT throws the player up too. The player's shield may take it
(HURT-PLAYER: GUARD-BREAK, UNBLOCKABLE); a creature has none. True if a shield took it.")
  (:method ((creature creature) amount from &key by (shove T) lift guard-break unblockable)
    (declare (ignore lift guard-break unblockable))
    (hurt creature amount :from from :by by)
    (when (and shove (not (dead creature)))
      (push-creature creature (v- (location creature) from) (if (eq shove T) *creature-blow-shove* shove)))
    NIL))

(defgeneric shove-target (target from speed &optional lift)
  (:documentation "Push TARGET away from point FROM at SPEED m/s, with no harm (and the player up at LIFT).")
  (:method ((creature creature) from speed &optional lift)
    (declare (ignore lift))
    (push-creature creature (v- (location creature) from) speed)))

(defun hunt-target (creature)
  "What CREATURE hunts: its QUARRY, else the player if it is hostile to them."
  (or (quarry creature)
      (and *player* (hostile-p creature *player*) *player*)))

;;; Who fights whom. Every actor is on a side (ALLEGIANCE): the player's, the monsters', or a
;;; faction's (the settlement's townsfolk). Monsters are hostile to every other side; the
;;; townsfolk to the player only while provoked; any other faction's to the player by their
;;; standing with it; a summoned creature is on its summoner's side. A grudge (NOTE-GRUDGE)
;;; makes two of a side hostile.

(defgeneric allegiance (actor)
  (:documentation "The side ACTOR is on: :PLAYER, :MONSTERS, or a faction (*FACTIONS*).")
  (:method ((creature creature))
    (let ((summoner (summoner creature)))
      (if summoner (allegiance summoner) :monsters))))

(defparameter *hostile-reputation* -50
  "The player's standing with a faction at or under which its people, other than a town's
watch (which goes by PROVOKED), fight them.")

(defgeneric hostile-to-player-p (creature)
  (:documentation "True if CREATURE's side fights the player.")
  (:method ((creature creature))
    (let ((side (allegiance creature)))
      (case side
        (:monsters T)
        (:player NIL)
        (T (and *player* (<= (faction-reputation *player* side) *hostile-reputation*)))))))

(defvar *spectating* NIL
  "Debug: true while nothing is hostile to the player, to watch fights (STAGE-FIGHT, level.lisp).")

(defgeneric bound-p (creature)
  (:documentation "True while CREATURE is held captive (encounters.lisp): no one fights it, though a blow kills it.")
  (:method (creature) (declare (ignore creature)) NIL))

(defgeneric rival-sides-p (x y)
  (:documentation "True if sides X and Y, two factions, fight each other where no town keeps the peace (encounters.lisp).")
  (:method (x y) (declare (ignore x y)) NIL))

(defun hostile-p (a b)
  "True if A and B, actors both alive, fight each other."
  (and a b (not (eq a b)) (target-live-p a) (target-live-p b)
       (not (and *spectating* (or (typep a 'player) (typep b 'player))))
       (not (bound-p a)) (not (bound-p b))
       (cond ((typep b 'creature)
              (if (typep a 'creature)
                  (or (eq (grudge a) b) (eq (grudge b) a)
                      (let ((x (allegiance a)) (y (allegiance b)))
                        (and (not (eq x y)) (or (eq x :monsters) (eq y :monsters) (rival-sides-p x y)))))
                  (hostile-to-player-p b)))
             ((typep a 'creature) (hostile-to-player-p a)))))

(defgeneric keeps-target-p (creature target)
  (:documentation "True if CREATURE goes after TARGET at all: a townsperson only near its post.")
  (:method ((creature creature) target) (declare (ignore target)) T))

(defun set-target (creature target)
  "Make TARGET what CREATURE hunts. A new one starts its attack spots and flanks afresh."
  (unless (eq target (hunt-target creature))
    (setf (slot-yaw creature) NIL
          (slot-bans creature) ()
          (flanking creature) NIL
          (sent creature) NIL
          (replan-timer creature) 0.0))
  (setf (quarry creature) target))

(defun drop-target (creature)
  "CREATURE gives up what it hunted, and looks about at once."
  (setf (quarry creature) NIL
        (sent creature) NIL
        (slot-yaw creature) NIL
        (slot-bans creature) ()
        (alert creature) 0.0
        (look-timer creature) 0.0)
  (when (eq (brain creature) :walking)
    (stop-walking creature *chase-pause*)))

(defun target-within-p (creature reach &optional (target (hunt-target creature)))
  "True if TARGET's body is within REACH metres of CREATURE's, and level with it."
  (let* ((loc (location creature))
         (feet (body-feet target))
         (dx (- (vx feet) (vx loc)))
         (dz (- (vz feet) (vz loc)))
         (r (+ (body-radius creature) (body-radius target) reach)))
    (and (< (+ (* dx dx) (* dz dz)) (* r r))
         (< (vy feet) (+ (vy loc) (sprite-height creature)))
         (< (vy loc) (+ (vy feet) (body-height target))))))

(defun target-angle (creature &optional (target (hunt-target creature)))
  "Radians between the way CREATURE faces and the direction to TARGET."
  (let* ((loc (location creature))
         (feet (body-feet target))
         (dx (- (vx feet) (vx loc)))
         (dz (- (vz feet) (vz loc)))
         (distance (sqrt (+ (* dx dx) (* dz dz)))))
    (if (< distance 1f-4)
        0.0
        (acos (max -1.0 (min 1.0 (/ (+ (* dx (sin (facing creature))) (* dz (- (cos (facing creature))))) distance)))))))

(defun turn-to (creature yaw dt)
  "Turn CREATURE toward YAW, at once or, with a TURN-SPEED, by as much as DT seconds allow."
  (let ((rate (turn-speed creature)))
    (setf (facing creature)
          (if rate
              ;; The short way round, kept within -pi..pi so it doesn't wind up; in single
              ;; floats, since PI is a double.
              (let* ((now (float (facing creature) 0f0))
                     (diff (wrap-angle (- (float yaw 0f0) now)))
                     (most (* (float rate 0f0) (float dt 0f0))))
                (wrap-angle (+ now (max (- most) (min most diff)))))
              (float yaw 0f0)))))

(defun face-target (creature &optional (dt 0.0) (target (hunt-target creature)))
  "Turn CREATURE toward TARGET: at once, or for a slow turner, DT seconds' worth."
  (let ((loc (location creature))
        (feet (body-feet target)))
    (turn-to creature (atan2f (- (vx feet) (vx loc)) (- (vz loc) (vz feet))) dt)))

(defgeneric sight-rise (creature)
  (:documentation "Metres above or below it that CREATURE notices the player: the rooms
it can do something about. The ogre, which leaps down, looks further.")
  (:method ((creature creature)) 3.0))

(defun sees-target-p (creature &optional (target (hunt-target creature)))
  (let* ((loc (location creature))
         (feet (body-feet target))
         (distance (sqrt (+ (expt (- (vx feet) (vx loc)) 2) (expt (- (vz feet) (vz loc)) 2)))))
    (and (target-live-p target)
         (< (abs (- (vy feet) (vy loc))) (sight-rise creature))
         (or (< distance (* *hearing-range* (depth-scale :hearing)))
             (and (< distance (* *sight-range* (depth-scale :sight)))
                  (< (target-angle creature target) #.(float (/ pi 2) 0f0))))
         (clear-path-p loc feet (* 0.8 (sprite-height creature))))))

(defun look-for-target (creature)
  "What CREATURE sees to hunt: what it hunts now, if it still sees it, else the nearest hostile
actor it sees, or NIL. Off the settlement that is only ever the player."
  (let ((now (hunt-target creature)))
    (if (and now (hostile-p creature now) (sees-target-p creature now))
        now
        (let ((best NIL) (best-d 0.0))
          (flet ((consider (actor)
                   (when (and (hostile-p creature actor) (keeps-target-p creature actor)
                              (sees-target-p creature actor))
                     (let ((d (target-distance creature actor)))
                       (when (or (null best) (< d best-d))
                         (setf best actor best-d d))))))
            (when *player*
              (consider *player*))
            (loop for c across *creatures*
                  unless (or (eq c creature) (dead c))
                    do (consider c)))
          best))))

(defun notice-targets (creature dt)
  "Keep track of what CREATURE hunts: give up one gone, at peace with it or out of its reach (KEEPS-TARGET-P),
and look every *LOOK-INTERVAL* for what it sees (LOOK-FOR-TARGET), which keeps it alert."
  (setf (alert creature) (max 0.0 (- (alert creature) dt)))
  (when (and (< 0 (grudge-time creature)) (<= (decf (grudge-time creature) dt) 0))
    (setf (grudge-from creature) NIL
          (grudge-count creature) 0))
  (let ((grudge (grudge creature)))
    (when (and grudge (or (not (target-live-p grudge)) (<= (alert creature) 0)))
      (setf (grudge creature) NIL)))
  (let ((quarry (quarry creature)))
    (when (and quarry (not (eq (brain creature) :attacking))
               (not (and (hostile-p creature quarry) (keeps-target-p creature quarry))))
      (drop-target creature)))
  (when (and (sent creature) (quarry creature))
    (setf (alert creature) (max (alert creature) *look-interval*)))
  (when (<= (decf (look-timer creature) dt) 0)
    (setf (look-timer creature) *look-interval*)
    (let ((seen (look-for-target creature)))
      (when seen
        (when (<= (alert creature) 0)
          ;; Just noticed: cut a wander's pause short, and turn a wander's walk into a chase.
          (setf (idle-timer creature) (min (idle-timer creature) *chase-pause*)
                (replan-timer creature) 0.0)
          (creature-noise creature :alert))
        (unless (and (sent creature) (not (eq seen (quarry creature))) (typep seen 'creature))
          (set-target creature seen))
        (setf (alert creature) (alert-time))))))

(defun target-bearing (target point)
  "Direction from TARGET to POINT, as a yaw."
  (let ((feet (body-feet target)))
    (atan (- (vx point) (vx feet)) (- (vz feet) (vz point)))))

(defun melee-hunter-p (creature)
  (and (not (dead creature)) (not (whirl creature)) (not (flung creature))
       (attack-damage creature) (not (ranged-p creature)) (hunting-p creature)))

(defun angle-between (a b)
  "Radians between yaws A and B, the short way round."
  (abs (wrap-angle (- a b))))

(defparameter *raised-target-margin* 0.15
  "Metres under its head a raised target's feet must be for a creature on the floor below to
strike it from there (OPEN-SPOT-P's BELOW): a player on a sarcophagus or a shelf is no refuge.")

(defun blow-height (creature rise)
  "Metres over CREATURE's feet that its blow's clear line runs (BLOW-CLEAR-P), its target's feet
RISE metres higher: 1 m, or just over a raised target's feet, so the block it stands on doesn't
count as a wall, but never over the creature's head."
  (min (- (sprite-height creature) 0.05) (max 1.0 (+ rise 0.1))))

(defun blow-clear-p (creature target &optional (from (location creature)))
  "True if nothing solid stands between CREATURE, at FROM, and TARGET for a melee blow (BLOW-HEIGHT)."
  (let ((feet (body-feet target)))
    (clear-path-p from feet (blow-height creature (- (vy feet) (vy from))))))

(defun open-spot-p (creature spot &key below)
  "The floor's height if CREATURE fits on the floor at SPOT, within a step of its height, with no
wall between SPOT and its target; else NIL. Not a walk from the target's feet: with their back to a
wall the creature doesn't fit there. Bodies don't count (ATTACK-SLOT keeps spots apart): the cell
under a spot beside another hunter's may reach into it. With BELOW, a floor lower than that counts
too, as long as a target whose feet are at SPOT's height is within its reach from there (its feet
under the creature's head, *RAISED-TARGET-MARGIN*): so a target stood on a block, a sarcophagus or
a shelf is attacked from the floor round it."
  (let* ((r (body-radius creature)) (h (sprite-height creature))
         (drop (- h *raised-target-margin*))
         (floor (let ((*nav-bodies* NIL))
                  (multiple-value-bind (i j k)
                      (nav-nearest-fitting spot r h :search 0 :reach (step-height creature))
                    (cond (i (nav-floor i j k))
                          ((and below (< (step-height creature) drop))
                           ;; The floors between SPOT's height and DROP under it.
                           (multiple-value-bind (i j k)
                               (nav-nearest-fitting (vec (vx spot) (- (vy spot) (* 0.5 drop)) (vz spot)) r h
                                                    :search 0 :reach (* 0.5 drop))
                             (when i (nav-floor i j k)))))))))
    (when (and floor
               (clear-path-p (vec (vx spot) floor (vz spot)) (body-feet (hunt-target creature))
                             (blow-height creature (- (vy spot) floor))))
      floor)))

(defun slot-point (creature yaw &optional radius)
  "The spot at YAW round CREATURE's target, RADIUS metres off (by default where it attacks
from), on the floor it would stand on there, or NIL if it isn't open (OPEN-SPOT-P, below a
raised target too)."
  (let* ((target (hunt-target creature))
         (feet (body-feet target))
         (radius (or radius (+ (body-radius creature) (body-radius target)
                               (* 0.9 *attack-start-reach* (attack-reach creature)))))
         (spot (vec (+ (vx feet) (* radius (sin yaw))) (vy feet) (- (vz feet) (* radius (cos yaw)))))
         (floor (open-spot-p creature spot :below T)))
    (when floor
      ;; Below a raised target the spot is on the floor beneath, where the path goes.
      (when (< (step-height creature) (- (vy spot) floor))
        (setf (vy spot) floor))
      spot)))

(defun nearest-open-spot (creature radius &optional (allowed (constantly T)))
  "The open spot (SLOT-POINT, RADIUS off) round CREATURE's target nearest the way it comes
from, whose yaw ALLOWED accepts, looking a quarter of *SLOT-SPACING* at a time either
side. Returns the spot and its yaw, or NIL."
  (let ((bearing (target-bearing (hunt-target creature) (location creature)))
        (step (/ *slot-spacing* 4)))
    (loop for k from 0 to (floor pi step)
          do (dolist (sign (if (= k 0) '(1) '(1 -1)))
               (let ((yaw (float (+ bearing (* sign k step)) 0f0)))
                 (when (funcall allowed yaw)
                   (let ((spot (slot-point creature yaw radius)))
                     (when spot
                       (return-from nearest-open-spot (values spot yaw))))))))))

(defun ban-slot (creature)
  "Give up CREATURE's attack spot, one it couldn't get to, and keep off it a while."
  (when (slot-yaw creature)
    (push (slot-yaw creature) (slot-bans creature))
    (setf (slot-ban-timer creature) *slot-ban-time*
          (slot-yaw creature) NIL)))

(defparameter *body-avoid-range* 10.0
  "Metres from a planning creature within which standing bodies shut its paths (STANDING-BODIES).")

(defun standing-bodies (creature)
  "The bodies CREATURE's hunting paths keep clear of (*NAV-BODIES*, nav.lisp): the player
and every other live creature not walking, within *BODY-AVOID-RANGE*, standing level with
CREATURE, and not one it already touches. A walking one has moved on by the next replan."
  (let ((loc (location creature))
        (r (body-radius creature))
        (bodies ()))
    (flet ((consider (feet radius height)
             (let ((d2 (+ (expt (- (vx feet) (vx loc)) 2) (expt (- (vz feet) (vz loc)) 2))))
               (when (and (< (vy feet) (+ (vy loc) (sprite-height creature)))
                          (< (vy loc) (+ (vy feet) height))
                          (< d2 (expt *body-avoid-range* 2))
                          ;; Not one it touches: it may walk out of that.
                          (<= (expt (+ r radius) 2) d2))
                 (push (list (vx feet) (vz feet) radius (- (vy feet) 1.0) (+ (vy feet) 1.0)) bodies)))))
      (unless (whirl *player*)
        (consider (feet *player*) *player-radius* *player-height*))
      (loop for c across *creatures*
            unless (or (eq c creature) (dead c) (eq (brain c) :walking) (whirl c) (flung c))
              do (consider (location c) (body-radius c) (sprite-height c))))
    (make-nav-bodies bodies)))

(defun slot-free-test (creature)
  "A function of a yaw round CREATURE's target and NEARER-ONLY, true if CREATURE may claim that
spot: at least *SLOT-SPACING* from every other hunter's claim (with NEARER-ONLY, only those nearer
the target than CREATURE count) and from every hunter already standing in reach there, and not
near a spot it gave up (BAN-SLOT)."
  (let* ((target (hunt-target creature))
         (distance (target-distance creature))
         (claims (loop for c across *creatures*
                       when (and (not (eq c creature)) (slot-yaw c) (melee-hunter-p c)
                                 (eq (hunt-target c) target)
                                 (< (target-distance c) (+ *slot-range* 1.0)))
                         collect (cons (slot-yaw c) (target-distance c))))
         (standing (loop for c across *creatures*
                         when (and (not (eq c creature)) (not (dead c)) (attacker-p c)
                                   (eq (hunt-target c) target)
                                   (target-within-p c (attack-reach c)))
                           collect (target-bearing (hunt-target c) (location c)))))
    (lambda (yaw nearer-only)
      (and (loop for (claim . d) in claims
                 never (and (or (not nearer-only) (< d distance))
                            (< (angle-between yaw claim) (* 0.99 *slot-spacing*))))
           (loop for b in standing
                 never (< (angle-between yaw b) (* 0.99 *slot-spacing*)))
           (loop for ban in (slot-bans creature)
                 never (< (angle-between yaw ban) (* 0.5 *slot-spacing*)))))))

(defun attack-slot (creature)
  "Where CREATURE, a melee hunter within *SLOT-RANGE* of the player, makes for to attack,
so a pack surrounds the player instead of queuing. It claims a direction round the player
(SLOT-YAW) and keeps it while it hunts: the free one nearest the way it comes from, at
least *SLOT-SPACING* from every other hunter's claim and from every one that stands there
already, at arm's length (one that got within reach on the way to its own spot). It
gives its claim up to a hunter nearer the player that claimed close to it or stands on
it, or when a wall comes between it and the player. Returns the spot; NIL and :WAIT when every spot is taken (the rest of the pack
waits its turn); NIL further off, or for anything else."
  (let ((distance (target-distance creature)))
    (if (not (and *nav-grid* (melee-hunter-p creature) (< distance *slot-range*)))
        (setf (slot-yaw creature) NIL)
        (let ((free-p (slot-free-test creature))
              (own (slot-yaw creature)))
          (or (and own (funcall free-p own T) (slot-point creature own))
              ;; A new claim: the free spot nearest the way it comes from.
              (multiple-value-bind (spot yaw)
                  (nearest-open-spot creature NIL (lambda (yaw) (funcall free-p yaw NIL)))
                (setf (slot-yaw creature) yaw)
                spot)
              (values NIL :wait))))))

(defun chase-path (creature)
  "A path to the player, or to the creature's ATTACK-SLOT beside them: straight there when
nothing is in the way, else along the nav grid, round the player and every creature
standing still (STANDING-BODIES). A slot it can't get to is given up (BAN-SLOT) for
another; with none, it waits off."
  (let* ((*nav-bodies* (standing-bodies creature))
         (*nav-body-mask* (nav-body-mask *nav-bodies* (body-radius creature)))
         (loc (ground-point creature))
         (r (body-radius creature))
         (h (sprite-height creature))
         (step (step-height creature))
         (walk (if (sent creature) *sent-max-walk* *chase-max-walk*)))
    (labels ((path-to (goal)
               (cond ((nav-line-clear-p loc goal r h step)
                      (list (vcopy goal)))
                     ((nav-path-to loc goal r h step :max-walk walk))
                     ;; No dry way: through lava, then, the short way across.
                     ((eq *nav-hazards* :avoid)
                      (let ((*nav-hazards* :wade))
                        (nav-path-to loc goal r h step :max-walk walk)))))
             (wait-path ()
               ;; No spot free: stand (NIL) until one is, or come in to *SLOT-WAIT-RADIUS*
               ;; from further off, or back out to it from close in, clear of the others
               ;; waiting.
               (let* ((distance (target-distance creature))
                      (near (+ *slot-wait-radius* 1.5))
                      (waiting (loop for c across *creatures*
                                     when (and (not (eq c creature)) (melee-hunter-p c)
                                               (eq (hunt-target c) (hunt-target creature))
                                               (< (target-distance c) near))
                                       collect (target-bearing (hunt-target c) (location c))))
                      (spot (and (or (< near distance) (< distance (- *slot-wait-radius* 1.0)))
                                 (nearest-open-spot creature *slot-wait-radius*
                                                    (lambda (yaw)
                                                      (loop for b in waiting
                                                            never (< (angle-between yaw b) (* 0.6 *slot-spacing*))))))))
                 (and spot (path-to spot)))))
      (when *nav-grid*
        ;; A spot it can't get to is given up for the next nearest, a few times.
        (loop repeat 3
              do (multiple-value-bind (slot wait) (attack-slot creature)
                   (cond (slot
                          (let ((path (path-to slot)))
                            (if path
                                (return path)
                                (ban-slot creature))))
                         (wait (return (wait-path)))
                         (T (return (or (path-to (body-feet (hunt-target creature)))
                                        ;; Its target up where it can't walk (on a block, a shelf):
                                        ;; to a spot on the floor below, in reach of it.
                                        (and (melee-hunter-p creature)
                                             (let ((spot (nearest-open-spot creature NIL)))
                                               (and spot (path-to spot)))))))))
              finally (return (wait-path)))))))

(defgeneric starting-move (creature)
  (:documentation "The name of the move CREATURE is starting as its attack starts: a boss's power, a
leap, a dive, an ability (omens.lisp asks it, to announce the moves it has a tell for); or NIL.")
  (:method ((creature creature)) NIL))

(defgeneric note-move-start (creature &optional name)
  (:documentation "CREATURE has just started an attack, or NAME (the votary's recoil, which isn't one).
A boss announces it (omens.lisp).")
  (:method ((creature creature) &optional name) (declare (ignore name)) NIL))

(defgeneric note-move-release (creature)
  (:documentation "CREATURE's move has just struck or left: its blow or cast, a leap's take-off, a
dive's or a charge's start, a recoil's burst.")
  (:method ((creature creature)) NIL))

(defgeneric move-in-progress-p (creature)
  (:documentation "True while CREATURE's move is under way: attacking, or in a leap's flight or a
recoil's beat, which aren't attacks.")
  (:method ((creature creature)) (eq (brain creature) :attacking)))

(defgeneric move-windup (creature name)
  (:documentation "Nominal seconds from the start of CREATURE's move NAME to its release, at speed 1.")
  (:method ((creature creature) name) (declare (ignore name)) (attack-hit-time creature)))

(defgeneric move-progress (creature name)
  (:documentation "How far CREATURE's move NAME is through its wind-up, 0 to 1.")
  (:method ((creature creature) name)
    (min 1.0 (/ (or (attack-time creature) 0.0) (max 1f-3 (move-windup creature name))))))

(defgeneric special-ready-p (creature name)
  (:documentation "True if nothing holds CREATURE back from starting its special NAME (an ability, a
leap): not a minion while its boss winds up, and for a boss, not in its window and within its hazard
budget (omens.lisp). The cooldown is asked apart.")
  (:method ((creature creature) name)
    (declare (ignore name))
    (let ((summoner (summoner creature)))
      (not (and summoner (holds-minions-p summoner))))))

(defgeneric budget-allows-p (creature name)
  (:documentation "True if CREATURE may start move NAME within its hazard budget: a boss's one pending
area strike and one standing field (omens.lisp). Always true for anything else.")
  (:method ((creature creature) name) (declare (ignore name)) T))

(defgeneric holds-minions-p (summoner)
  (:documentation "True while SUMMONER's minions should hold their specials: a boss winding up.")
  (:method ((summoner T)) NIL))

(defgeneric standing-field-p (creature)
  (:documentation "True while CREATURE has a standing field up: its own tornado, a burning storm, a
blizzard, a held beam. A boss holds one at a time (omens.lisp).")
  (:method ((creature creature)) NIL))

(defgeneric cast-pace (caster)
  (:documentation "How fast CASTER's cast runs against real time: what a sign drawn through it ages at,
so it is drawn in as the cast's release comes (a boss's wind-up is paced, omens.lisp).")
  (:method ((caster T)) 1.0))

(defun start-attack (creature)
  ;; It attacks from where it got within reach, which needn't be the spot it claimed:
  ;; that is its spot now (ATTACK-SLOT), the one to come back to if shoved off it, unless
  ;; that would crowd another's claim off its own.
  (when (slot-yaw creature)
    (let ((bearing (float (target-bearing (hunt-target creature) (location creature)) 0f0)))
      (when (loop for c across *creatures*
                  never (and (not (eq c creature)) (slot-yaw c) (melee-hunter-p c)
                             (eq (hunt-target c) (hunt-target creature))
                             (< (angle-between bearing (slot-yaw c)) *slot-spacing*)))
        (setf (slot-yaw creature) bearing))))
  (face-target creature)
  (setf (brain creature) :attacking
        (path creature) ()
        (attack-time creature) 0.0
        (attack-pending creature) T)
  (note-move-start creature)
  (creature-noise creature :windup))

(defun chase (creature)
  "Set off along a fresh path toward the player."
  (let ((route (chase-path creature)))
    (setf (replan-timer creature) *chase-replan*)
    (if route
        (setf (path creature) route
              (brain creature) :walking)
        (stop-walking creature *chase-replan*))))

(defun target-distance (creature &optional (target (hunt-target creature)))
  (let ((loc (location creature))
        (feet (body-feet target)))
    (sqrt (+ (expt (- (vx feet) (vx loc)) 2) (expt (- (vz feet) (vz loc)) 2)))))

(defun cast-height (creature)
  "Height above its feet that CREATURE casts from."
  (* 0.7 (sprite-height creature)))

(defun retreat (creature)
  "Walk *RETREAT-STEP* metres away from CREATURE's target, or as near away as the nav grid
allows a straight walk. Returns NIL if every way back is blocked."
  (let* ((loc (ground-point creature))
         (feet (body-feet (hunt-target creature)))
         (away (atan (- (vx loc) (vx feet)) (- (vz feet) (vz loc)))))
    (when *nav-grid*
      (loop for turn in '(0.0 0.6 -0.6 1.2 -1.2)
            for yaw = (+ away turn)
            for to = (vec (+ (vx loc) (* *retreat-step* (sin yaw))) (vy loc)
                          (- (vz loc) (* *retreat-step* (cos yaw))))
            when (nav-line-clear-p loc to (body-radius creature) (sprite-height creature) (step-height creature))
              do (setf (path creature) (list to)
                       (brain creature) :walking
                       (replan-timer creature) *chase-replan*)
                 (incf (retreat-count creature))
                 (return T)))))

(defun backs-off-p (creature distance)
  "True if CREATURE, a caster hunting, should back off (RETREAT) from its target DISTANCE away rather
than cast: while the target is inside its KEEP-AWAY, but after *RETREAT-STEPS* steps back running with
it still that close, it stands its ground for *HOLD-GROUND-TIME* and casts at point-blank. A caster
boss never backs off: it answers a player on top of it with its powers, as a boss answers position."
  (cond ((<= (keep-away creature) distance)
         (setf (retreat-count creature) 0)
         NIL)
        ((and (typep creature 'boss)
              (member :caster (monster-boss-traits (creature-template creature))))
         NIL)
        ((< 0.0 (hold-ground creature)) NIL)
        ((<= *retreat-steps* (retreat-count creature))
         (setf (hold-ground creature) *hold-ground-time*
               (retreat-count creature) 0)
         NIL)
        (T T)))

(defgeneric hunt-from-range (creature)
  (:documentation "Hunt as a caster does: back off from a target too close, attack one in
range and in sight, else close in."))

(defmethod hunt-from-range ((creature creature))
  (let ((distance (target-distance creature)))
    (cond ((and (backs-off-p creature distance) (retreat creature)))
          ((and (< distance (attack-range creature))
                (clear-path-p (location creature) (body-feet (hunt-target creature)) (cast-height creature)))
           (start-attack creature))
          (T (chase creature)))))

(defgeneric ranged-p (creature)
  (:documentation "True if CREATURE attacks from a distance, as HUNT-FROM-RANGE has it:
a caster, or a flyer that dives from out of reach.")
  (:method ((creature creature)) (attack-spell creature)))

(defgeneric holds-back-p (creature)
  (:documentation "True while CREATURE, hunting, doesn't strike a player in reach: an imp
fleeing or carrying off loot (imp.lisp).")
  (:method ((creature creature)) NIL))

(defgeneric special-attack (creature)
  (:documentation "Start an attack of CREATURE's own if it has one ready and it fits, as
the ogre's leap: true if it started one. HUNT asks it first, so a chasing creature asks
every *CHASE-REPLAN*.")
  (:method ((creature creature)) NIL))

(defun flank-yaw (target side)
  "Direction from TARGET, as a yaw, to strike past their shield from on SIDE (1 their
right, -1 their left): just outside the shield's arc."
  (+ (target-facing target) (* side (+ *block-arc* *flank-margin*))))

(defun flank-target (creature side radius)
  "Where CREATURE stands to strike past its target's shield from SIDE, RADIUS metres off."
  (let* ((target (hunt-target creature))
         (feet (body-feet target))
         (yaw (flank-yaw target side)))
    (vec (+ (vx feet) (* radius (sin yaw))) (vy (location creature)) (- (vz feet) (* radius (cos yaw))))))

(defun flank-side (creature)
  "The side of its target's facing CREATURE stands on: 1 their right, -1 their left."
  (let* ((loc (location creature))
         (target (hunt-target creature))
         (feet (body-feet target))
         (yaw (target-facing target))
         ;; The player's right is (cos, sin) of the yaw.
         (right (+ (* (- (vx loc) (vx feet)) (cos yaw)) (* (- (vz loc) (vz feet)) (sin yaw)))))
    (if (< right 0) -1 1)))

(defun flank-taken-p (creature point)
  "True if another creature already flanks toward a point near POINT."
  (loop for c across *creatures*
        thereis (and (not (eq c creature)) (flanking c) (path c)
                     (let ((end (car (last (path c)))))
                       (< (+ (expt (- (vx end) (vx point)) 2) (expt (- (vz end) (vz point)) 2))
                          (* 1.5 1.5))))))

(defun flank (creature)
  "Walk round its target's raised shield, if CREATURE FLANKS, may again, is near and in
front of it: along an arc to where it strikes past the shield, on the side it is on,
or the other if someone else already makes for that one. One creature flanks each side:
with both taken it doesn't. True if it set off."
  (when (and (flanks creature)
             (<= (flank-timer creature) 0)
             (< (target-distance creature) *flank-range*)
             (target-guarding-p (hunt-target creature) (location creature) *flank-margin*)
             *nav-grid*)
    (let* ((*nav-bodies* (standing-bodies creature))
           (*nav-body-mask* (nav-body-mask *nav-bodies* (body-radius creature)))
           (target (hunt-target creature))
           (radius (+ (body-radius creature) (body-radius target)
                      (* *attack-start-reach* (attack-reach creature))))
           (side (let ((side (flank-side creature)))
                   (cond ((not (flank-taken-p creature (flank-target creature side radius))) side)
                         ((not (flank-taken-p creature (flank-target creature (- side) radius))) (- side))
                         (T (return-from flank NIL)))))
           (feet (body-feet target))
           (loc (ground-point creature))
           (from (atan2f (- (vx loc) (vx feet)) (- (vz feet) (vz loc))))
           (to (flank-yaw target side))
           ;; The short way round from where it stands to the flank.
           (turn (wrap-angle (- to from)))
           (out (max radius (target-distance creature)))
           (r (body-radius creature))
           (h (sprite-height creature))
           (step (step-height creature))
           (points (loop for i from 1 to *flank-steps*
                         for yaw = (+ from (* turn (/ i *flank-steps*)))
                         for d = (if (= i *flank-steps*) radius out)
                         collect (vec (+ (vx feet) (* d (sin yaw))) (vy loc) (- (vz feet) (* d (cos yaw)))))))
      (when (loop for a = loc then b
                  for b in points
                  always (nav-line-clear-p a b r h step))
        (setf (path creature) points
              (brain creature) :walking
              (flanking creature) T
              (flank-timer creature) *flank-cooldown*)
        T))))

(defun hunt (creature)
  "Attack its target if within reach, or set off along a fresh path toward it."
  (cond ((special-attack creature))
        ((ranged-p creature) (hunt-from-range creature))
        ((flank creature))
        ((target-within-p creature (* *attack-start-reach* (attack-reach creature)))
         (start-attack creature))
        (T (chase creature))))

(defun attack-hit-time (creature)
  (loop for time in (attack-frame-times creature)
        repeat (attack-hit-frame creature)
        sum time))

(defgeneric charging-p (creature)
  (:documentation "True while CREATURE, hunting the player, charges at them through the air: a
leap or pounce (ogre.lisp) or a harpy's dive (flyer.lisp). A thrust of the spear that lands then is
a counter (spear.lisp). A melee blow's lunge doesn't count: it stops a moment into the wind-up.")
  (:method ((creature creature)) NIL))

(defgeneric impale (creature)
  (:documentation "CREATURE's charge was countered by the spear: what that does to it besides the
blow (a leaper drops out of its leap, ogre.lisp).")
  (:method ((creature creature)) NIL))

(defun winding-up-p (creature)
  "True while CREATURE's attack has yet to land: the moment a shield bash interrupts it."
  (and (eq (brain creature) :attacking)
       (attack-pending creature)
       (attack-time creature)
       (< (attack-time creature) (attack-hit-time creature))))

(defun attack-frame (creature)
  "The attack animation frame showing ATTACK-TIME seconds in."
  (loop with end = 0.0
        for time in (attack-frame-times creature)
        for frame from 0
        do (incf end time)
        when (< (attack-time creature) end)
          return frame
        finally (return frame)))

(defun release-attack-spell (creature)
  "Cast CREATURE's ATTACK-SPELL from in front of it at where its target stands now."
  (let* ((loc (location creature))
         (target (hunt-target creature))
         (feet (body-feet target))
         (out (+ (body-radius creature) 0.15))
         (side (cast-offset creature))
         (yaw (facing creature))
         ;; Forward is (sin, -cos) of the facing, its right (cos, sin).
         (origin (vec (+ (vx loc) (* out (sin yaw)) (* side (cos yaw)))
                      (+ (vy loc) (cast-height creature))
                      (+ (vz loc) (- (* out (cos yaw))) (* side (sin yaw)))))
         (aim (v- (vec (vx feet) (+ (vy feet) (aim-height target)) (vz feet)) origin)))
    (when (< 1f-4 (vlength aim))
      (let ((spell (find-spell (attack-spell creature))))
        (play-sound (spell-sound spell :cast) origin)
        (cast-spell spell origin (nvunit aim) (container creature) :caster creature)))))

(defgeneric release-attack (creature)
  (:documentation "Land CREATURE's attack, on its ATTACK-HIT-FRAME: cast its spell, or
strike its target if still in reach and in front of it.")
  (:method ((creature creature))
    (let ((target (hunt-target creature)))
      (cond ((attack-spell creature)
             (release-attack-spell creature))
            ((and (target-within-p creature (attack-reach creature) target)
                  (< (target-angle creature target) (attack-arc creature))
                  (blow-clear-p creature target))
             (strike-target target (roll (attack-damage creature)) (location creature)
                            :guard-break (guard-break creature) :by creature))))))

(defgeneric face-attack-target (creature dt)
  (:documentation "Turn CREATURE through an attack's wind-up toward what it attacks.")
  (:method ((creature creature) dt) (face-target creature dt)))

(defun attack (creature dt)
  (let ((time (incf (attack-time creature) dt))
        (times (attack-frame-times creature)))
    ;; It turns to follow its target through the wind-up (a caster, until it casts);
    ;; after that the blow is committed.
    (when (< time (if (ranged-p creature) (attack-hit-time creature) (first times)))
      (face-attack-target creature dt))
    ;; A melee blow steps in along the committed line until it lands.
    (let ((speed (lunge-speed creature)))
      (when (and speed (attack-pending creature) (not (ranged-p creature))
                 (< time (attack-hit-time creature))
                 (not (shoved-p creature))
                 (not (target-within-p creature (* *lunge-stop* (attack-reach creature)))))
        (let ((yaw (facing creature))
              (step (* speed dt)))
          (move-creature creature (* step (sin yaw)) (- (* step (cos yaw))) (step-height creature)))))
    (when (and (attack-pending creature) (<= (attack-hit-time creature) time))
      (setf (attack-pending creature) NIL)
      (creature-noise creature :release)
      (release-attack creature))
    (when (<= (reduce #'+ times) time)
      (stop-walking creature (* (attack-pause creature) (depth-scale :pause))))))

(defgeneric attack-step (creature dt)
  (:documentation "Run DT seconds of CREATURE's attack: a blow or a cast (ATTACK), or a
flyer's dive.")
  (:method ((creature creature) dt) (attack creature dt)))

(defgeneric wander (creature)
  (:documentation "CREATURE, not hunting, has stood long enough: set off somewhere (PLAN-WANDER).")
  (:method ((creature creature)) (plan-wander creature)))

(defun think (creature dt)
  "Hunt what it hunts while alert (HUNT-TARGET), wander otherwise."
  (when (attacker-p creature)
    (notice-targets creature dt))
  (let ((hunting (hunting-p creature)))
    (ecase (brain creature)
      (:attacking
       (attack-step creature dt))
      (:idle
       (when hunting
         (let ((from (facing creature)))
           (face-target creature dt)
           (shuffle-feet creature from dt)))
       (when (<= (decf (idle-timer creature) dt) 0)
         (if hunting (hunt creature) (wander creature))))
      (:walking
       ;; A flank is over once the shield no longer faces it: lowered, or got past.
       (when (and (flanking creature) (not (target-guarding-p (hunt-target creature) (location creature))))
         (setf (flanking creature) NIL
               (replan-timer creature) 0.0))
       (cond ((and hunting (not (ranged-p creature)) (not (flanking creature)) (not (holds-back-p creature))
                   (target-within-p creature (* *attack-start-reach* (attack-reach creature))))
              (start-attack creature))
             (T
              ;; A flank walks its arc to the end, then hunts afresh.
              (when (and hunting (not (flanking creature)) (<= (decf (replan-timer creature) dt) 0))
                (hunt creature))
              (when (eq (brain creature) :walking)
                (walk-path creature dt))))))))

(defun settle (creature dt)
  "Ease CREATURE up or down to the floor under it: steps, and knockback off a ledge.
It only sinks while its body has room below, so it never sinks into a ledge it overhangs."
  (let* ((loc (location creature))
         (floor (and *nav-grid* (nav-floor-at (vx loc) (vy loc) (vz loc)))))
    (when floor
      (let* ((most (* *settle-speed* dt))
             (y (+ (vy loc) (max (- most) (min most (- floor (vy loc)))))))
        (when (or (<= (vy loc) y)
                  (fits-at-p (vx loc) y (vz loc) (body-radius creature) (sprite-height creature)))
          (setf (vy loc) y))))))

(defgeneric creature-revived (creature)
  (:documentation "CREATURE has just come back at home (REVIVE): forget what its kind kept.")
  (:method ((creature creature)) NIL))

(defun revive (creature)
  (clear-whirl creature)
  (setf (statuses creature) ())
  (setf (alert creature) 0.0
        (bleeding creature) 0f0
        (gibbed creature) NIL
        (slain-by-player creature) NIL
        (rising creature) 0.0
        (stirring creature) 0.0)
  (stop-walking creature)
  (setf (walk-distance creature) 0.0)
  (setf (dead creature) NIL
        (health creature) (max-health creature)
        (stagger creature) 0.0
        (reel creature) 0.0
        (brace creature) 0.0
        (flash creature) 0.0
        (texture creature) (body-texture creature))
  (v<- (location creature) (home creature))
  (let ((kb (momentum creature)))
    (setf (vx kb) 0.0 (vz kb) 0.0))
  (creature-revived creature))

(defun creature-walking-p (creature)
  "True while CREATURE shows its walk: walking, or shuffling round on the spot."
  (and (or (eq (brain creature) :walking) (and (eq (brain creature) :idle) (< 0.0 (shuffling creature))))
       (not (dead creature)) (walk-animation creature)))

(defgeneric flinch-p (creature)
  (:documentation "True if CREATURE's pose lets it show its flinch when hit: not a flyer
lying knocked down, which squashes its own pose instead.")
  (:method ((creature creature)) T))

(defun creature-hurting-p (creature)
  "True while CREATURE shows its flinch: staggering, or reeling (REEL), which holds the stagger frame."
  (and (or (< 0 (stagger creature)) (< 0 (reel creature)))
       (not (dead creature)) (hurt-animation creature) (flinch-p creature)))

;; The block strip only has the views the shield covers: a deflected spell comes from
;; one of them. Seen from elsewhere, it braces in the standing pose.
(defun creature-blocking-p (creature)
  (and (< 0 (brace creature)) (not (dead creature)) (block-animation creature) (shield-views creature)
       (<= (view-index creature) (shield-views creature))))

(defun creature-attacking-p (creature)
  (and (eq (brain creature) :attacking) (not (dead creature)) (attack-animation creature)))

(defun show-view-frame (creature name frame squash &optional (views (length (getf (atlas creature) :views))))
  "Show FRAME of the view the billboard tick picked, from animation NAME: one sequence
per view, in the turnaround's view order, for the first VIEWS views. SQUASH is the
flinch, 0 to 1."
  (let* ((animation (find-fx-animation name))
         (atlas (animation-atlas animation))
         (count (getf atlas :frames))
         (cycle (floor count views))
         (h (* (size-scale creature) (animation-size animation)))
         (scale (scaling creature)))
    (setf (texture creature) (animation-texture animation))
    (strip-uv (frame-uv creature) atlas (+ (* (view-index creature) cycle) (mod frame cycle))
              count (mirrored creature))
    (setf (vx scale) (* h (/ (float (getf atlas :cell-width) 0f0) (getf atlas :cell-height))
                        (+ 1 (* squash *stagger-squash* 0.7)))
          (vy scale) (* h (- 1 (* squash *stagger-squash*))))))

(defun show-front-frame (creature name frame squash)
  "Show FRAME of animation NAME whatever the view, as a death strip is shown. SQUASH is
the flinch, 0 to 1."
  (let* ((animation (find-fx-animation name))
         (atlas (animation-atlas animation))
         (h (* (size-scale creature) (animation-size animation)))
         (scale (scaling creature)))
    (setf (texture creature) (animation-texture animation))
    (strip-uv (frame-uv creature) atlas frame (getf atlas :frames))
    (setf (vx scale) (* h (/ (float (getf atlas :cell-width) 0f0) (getf atlas :cell-height))
                        (+ 1 (* squash *stagger-squash* 0.7)))
          (vy scale) (* h (- 1 (* squash *stagger-squash*))))))

(defun show-rising (creature)
  "Show CREATURE getting up where it was raised: its death played backwards, or without
one, growing up out of the floor."
  (let* ((duration (death-duration creature))
         (k (max 0.0 (min 1.0 (- 1 (/ (rising creature) duration)))))
         (name (death-animation creature)))
    (if name
        (let ((count (getf (animation-atlas (find-fx-animation name)) :frames)))
          (show-front-frame creature name (- count 1 (min (1- count) (floor (* k count)))) 0.0))
        (setf (vy (scaling creature)) (* (vy (base-scaling creature)) (max 0.02 k))))))

(defgeneric show-own-pose (creature squash)
  (:documentation "Show a pose of CREATURE's own kind (a flyer's wingbeat and dive) with
SHOW-VIEW-FRAME, and return true; or NIL to show the walk or the standing pose. Comes
after the flinch, block and attack.")
  (:method ((creature creature) squash)
    (declare (ignore squash))
    NIL))

(defgeneric attack-squash (creature squash)
  (:documentation "How squashed CREATURE's attack frame is drawn, SQUASH being its flinch's (0 to
1, more for a deeper crouch): an imp crouches lower to leap round the player (imp.lisp).")
  (:method ((creature creature) squash) squash))

(defgeneric rooted-p (creature)
  (:documentation "True if CREATURE never leaves its spot (a bloodroot, bloodroot.lisp): a body that
may stand in a way, which a riftwalker never calls and the level check makes sure blocks none.")
  (:method (creature) NIL))

(defgeneric own-tint (creature tint)
  (:documentation "Tint CREATURE's sprite as its own state shows (a bloodroot's Glut, a red wash),
in TINT, the vec4 its hit flash and status set this tick: only where it is stronger. Every tick,
frozen too.")
  (:method (creature tint) NIL))

(defun update-creature-look (creature)
  "Set texture, frame, tint and scaling from walking, attacking, flash, stagger and death."
  (let ((tint (tint creature))
        (base (base-scaling creature))
        (scale (scaling creature))
        (f (/ (flash creature) *flash-time*))
        (s (/ (stagger creature) *stagger-time*)))
    (setf (vx tint) (vx *flash-color*) (vy tint) (vy *flash-color*) (vz tint) (vz *flash-color*)
          (vw tint) (* f (vw *flash-color*)))
    (unless (dead creature)
      (status-tint creature tint)
      (own-tint creature tint))
    (setf (texture creature) (body-texture creature))
    (setf (vx scale) (* (vx base) (+ 1 (* s *stagger-squash* 0.7)))
          (vy scale) (* (vy base) (- 1 (* s *stagger-squash*)))
          (vz scale) (vz base))
    (cond ((and (< 0 (rising creature)) (not (dead creature)))
           (show-rising creature))
          ((creature-hurting-p creature)
           ;; The frames carry the flinch, so no squash on top.
           (let ((frames (floor (getf (animation-atlas (find-fx-animation (hurt-animation creature))) :frames)
                                (length (getf (atlas creature) :views)))))
             (show-view-frame creature (hurt-animation creature)
                              (min (1- frames) (floor (* (- 1 s) frames))) 0.0)))
          ((and (creature-blocking-p creature) (not (creature-attacking-p creature)))
           (let* ((views (1+ (shield-views creature)))
                  (frames (floor (getf (animation-atlas (find-fx-animation (block-animation creature))) :frames)
                                 views)))
             (show-view-frame creature (block-animation creature)
                              (min (1- frames) (floor (* (- 1 (/ (brace creature) *block-time*)) frames))) 0.0
                              views)))
          ((creature-attacking-p creature)
           (show-view-frame creature (attack-animation creature) (attack-frame creature) (attack-squash creature s)))
          ((show-own-pose creature s))
          ((creature-walking-p creature)
           ;; The frame follows the distance walked, so feet don't skate.
           (show-view-frame creature (walk-animation creature)
                            (walk-frame creature) s)))
    (let ((d (dead creature)))
      (cond ((null d))
            ((gibbed creature)
             ;; Its pieces are in the blood pool; nothing of it stays.
             (setf (vx scale) 0.0 (vy scale) 0.0))
            ((death-animation creature)
             ;; Play the death strip once, then hold its last frame. It replaces
             ;; the flinch, so it isn't squashed.
             (let* ((animation (find-fx-animation (death-animation creature)))
                    (atlas (animation-atlas animation))
                    (count (getf atlas :frames))
                    (h (* (size-scale creature) (animation-size animation))))
               (setf (texture creature) (animation-texture animation))
               (strip-uv (frame-uv creature) atlas (min (1- count) (floor (* d (animation-fps animation)))) count)
               (setf (vx scale) (* h (/ (float (getf atlas :cell-width) 0f0) (getf atlas :cell-height)))
                     (vy scale) h)
               (stir creature)))
            ;; A death pose of its own kind (a flyer reuses its knockdown).
            ((show-own-pose creature 0.0))
            (T
             ;; Collapse into the floor, darkening, then stay flat until revived.
             (let ((k (max 0.02 (- 1 (/ d *death-time*)))))
               (setf (vy scale) (* (vy base) k)
                     (vx tint) 0.1 (vy tint) 0.0 (vz tint) 0.0 (vw tint) (- 1 k))))))))

(defun stir (creature)
  "Twitch CREATURE's corpse while it is STIRRING: something is raising it."
  (when (< 0 (stirring creature))
    (let ((scale (scaling creature))
          (k (* 0.06 (sin (* 47.0 (stirring creature))))))
      (setf (vx scale) (* (vx scale) (+ 1 k))
            (vy scale) (* (vy scale) (- 1 (* 0.5 k)))))))

;;; A burning death lights its surroundings: a lamp that comes up with the fire, fades
;;; with it and is then taken out of *LAMPS*, since a corpse never leaves the scene.

(defparameter *death-glow-flicker* 0.25)

(defun death-glow-strength (creature)
  "How bright CREATURE's death glow is now, 0 to 1."
  (let ((d (dead creature)))
    (if (or (null d) (null (death-glow creature)))
        0.0
        (destructuring-bind (start full fade out) (death-glow-times creature)
          (cond ((<= d start) 0.0)
                ((< d full) (/ (- d start) (- full start)))
                ((<= d fade) 1.0)
                ((< d out) (/ (- out d) (- out fade)))
                (T 0.0))))))

(defun update-death-glow (creature)
  (let ((k (death-glow-strength creature))
        (lamp (death-lamp creature)))
    (cond ((< 0 k)
           ;; A level rebuild empties *LAMPS* under it.
           (unless (and lamp (find lamp *lamps*))
             (setf lamp (add-lamp (location creature) (death-glow creature) (death-glow-radius creature)
                                  :flicker *death-glow-flicker*)
                   (death-lamp creature) lamp))
           (let ((at (location lamp))
                 (loc (location creature))
                 (color (color lamp))
                 (glow (death-glow creature)))
             (setf (vx at) (vx loc) (vy at) (+ (vy loc) (* 0.5 (sprite-height creature))) (vz at) (vz loc))
             (setf (vx color) (* k (vx glow)) (vy color) (* k (vy glow)) (vz color) (* k (vz glow)))))
          (lamp
           (remove-lamp lamp)
           (setf (death-lamp creature) NIL)))))

;; :AFTER so BILLBOARD's tick handler (view selection) still runs.
(define-handler (creature tick :after) (dt)
  (unless (frozen-p)
    (let ((dt (min dt 0.05)))
      (setf (flash creature) (max 0.0 (- (flash creature) dt))
            (stagger creature) (max 0.0 (- (stagger creature) dt))
            (shuffling creature) (max 0.0 (- (shuffling creature) dt))
            (gait-want-x creature) 0.0
            (gait-want-z creature) 0.0
            (brace creature) (max 0.0 (- (brace creature) dt))
            (reel creature) (max 0.0 (- (reel creature) dt))
            (bash-poise creature) (max 0.0 (- (bash-poise creature) dt))
            (hold-ground creature) (max 0.0 (- (hold-ground creature) dt))
            (flank-timer creature) (max 0.0 (- (flank-timer creature) dt))
            (slot-ban-timer creature) (max 0.0 (- (slot-ban-timer creature) dt))
            (stirring creature) (max 0.0 (- (stirring creature) dt))
            (thaw creature) (max 0.0 (- (thaw creature) dt)))
      (when (and (slot-bans creature) (<= (slot-ban-timer creature) 0))
        (setf (slot-bans creature) ()))
      (when (and (statuses creature) (not (dead creature)) (not (dormant-p creature)))
        (update-statuses creature dt))
      (when (or (statuses creature) (status-aura creature) (heal-aura creature))
        (update-status-aura creature))
      ;; Held or thrown by a vortex, it moves and thinks no other way.
      (let ((held (whirl-step creature dt)))
        (unless held
          (update-footing creature)
          (slide creature dt))
        (drip-blood creature dt)
        (unless (or held (dead creature))
          ;; Lava burns, and deep water drowns, what is in it.
          (let* ((loc (location creature))
                 (afloat (afloat-p creature))
                 (damage (if afloat
                             *creature-drown-damage*
                             (hazard-at (vx loc) (+ (vy loc) 0.05) (vz loc)))))
            (multiple-value-bind (timer due) (burn-due (burn-timer creature) dt damage)
              (setf (burn-timer creature) timer)
              (when (< 0 due)
                (unless afloat
                  (play-sound :creature-sizzle loc))
                (burn creature due)))
            (when (and (< 0 damage) (not afloat) (not (dead creature)) (eq (brain creature) :idle))
              (escape-liquid creature))
            (unless (dead creature)
              (cond ((< 0 (rising creature))
                     (decf (rising creature) dt))
                    ((< 0 (stagger creature)))
                    ((< 0 (reel creature)))
                    ((dormant-p creature))
                    ;; Frozen by a rime patch (skins.lisp): it neither thinks nor strikes.
                    ((status-of creature :freeze))
                    (afloat
                     (flounder creature dt))
                    (T
                     (let ((*nav-hazards* (nav-hazards creature)))
                       (think creature dt)))))))
        (unless held
          (keep-height creature dt))
        (ease-gait creature dt)
        (creature-steps creature)
        (setf (flounder-sound creature)
              (hold-loop (flounder-sound creature)
                         (and (not held) (not (dead creature)) (afloat-p creature) :flounder)
                         (location creature)))
        (when (dead creature)
          (incf (dead creature) dt)
          (when (and *revive-time* (eq *level* :test) (not (stays-dead-p creature))
                     (< (+ (death-duration creature) *revive-time*) (dead creature))
                     ;; Wait for whoever stands on its spawn point to move.
                     (let ((home (home creature)))
                       (not (body-overlapping (vx home) (+ (vy home) 0.05) (vz home)
                                              (float (body-radius creature) 0f0)
                                              (- (float (sprite-height creature) 0f0) 0.05)
                                              creature))))
            (revive creature))))))
  (update-creature-look creature)
  (update-death-glow creature))

;;; The acolyte, the ranged caster, is in acolyte.lisp: it needs the abilities (monster.lisp)
;;; and the circle its firestorm is drawn as (spells.lisp).

;;; The knight, the shield monster, is in knight.lisp: it is an ABILITY-USER (monster.lisp),
;;; its second ability the shield charge.
