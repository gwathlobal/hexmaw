(in-package #:hexmaw)

;;; Music, through Harmony (trial-harmony, set up by MAIN). In play the MUSIC-DIRECTOR,
;;; entered by setup-scene, plays the level's playlist (MUSIC-PLAYLIST: exploration only in
;;; the settlement, combat only on a run's level with the boss's arena, both elsewhere) at random,
;;; one track at a time, crossfading to another every *MUSIC-TRACK-TIME* of play (never the
;;; one playing); the main menu, the death screen and the victory screen have tracks of
;;; their own (*SCREEN-MUSIC*), which start from the top whenever their screen comes up. MUSIC-WANTED
;;; says which track the game state wants and MUSIC-TARGET how loud: full in play, the
;;; automap, the inventory and the screens, ducked under the pause menu, silent on the
;;; loading screen. A playlist track faded out pauses, and picks up where it paused when it
;;; comes round again. (Music that followed the fighting, combat while a monster hunted the
;;; player, swapped every few seconds, since monsters notice and lose the player that often.)
;;;
;;; Every track is started once, when its voice first appears, and from then on only
;;; paused and unpaused (HARMONY:PAUSED-P, a flag on the voice's unpacker that the mixing
;;; thread reads: paused, its source stops decoding and it outputs silence). Never
;;; HARMONY:STOP and PLAY again: PLAY only queues the voice's connection for the mixing
;;; thread, while STOP decides on the game thread, from whether it is connected yet, to do
;;; nothing. A stop right after a start (a scene rebuilt into a fight, picking a fresh
;;; track and then switching at once) left a voice connected that the director believed
;;; stopped, and its next start left it silent for good. Each track is a seamless loop, cut
;;; from a longer generated piece (audio/music/, tools/gen_music.py and tools/make_loop.py)
;;; or composed as notes and rendered through a GM soundfont (tools/compose_explore.py,
;;; explore-2; tools/compose_explore_4.py and _5.py, explore-4 and -5; tools/compose_combat.py,
;;; combat-5; tools/compose_combat_6.py and _7.py, combat-6 and -7; tools/compose_title.py, the
;;; main menu's), encoded to Ogg Vorbis in data/music/. The Settings sliders set
;;; *MUSIC-VOLUME* and *SOUND-VOLUME*, which the director applies to Harmony's mixers, the
;;; music's times *MUSIC-SCALE*.

(defvar *music-volume* 0.5 "The Music volume slider, 0 to 1 (Settings): the music mixer is this
times *MUSIC-SCALE*.")
(defvar *sound-volume* 1.0 "Volume of the sound effect and speech mixers, 0 to 1 (Settings).")

(defparameter *music-scale* 0.4
  "The music mixer's volume at a Music volume of 1, so the slider's whole range is usable: at 1
the tracks (levelled to -14 and -11 LUFS) drowned the sound effects. 0.4 puts the default slider
(0.5, sound at 1) where the author had set it by hand before: music 0.1, sound 0.5.")
(defparameter *old-default-music-volume* 0.5
  "The Music volume a settings file of version 1 holds if the player never moved it.")

(defun music-mixer-volume ()
  "The music mixer's volume for the slider's setting."
  (* *music-volume* *music-scale*))

(defun migrate-music-volume (version)
  "Bring a Music volume read from a settings file of VERSION up to *MUSIC-SCALE*. Before version
2 the slider was the mixer's volume, so a setting the player chose keeps its loudness (divided
by the scale, at most 1); the old default takes the slider's new meaning, quieter."
  (when (and (< version 2) (/= *music-volume* *old-default-music-volume*))
    (setf *music-volume* (min 1.0 (float (/ *music-volume* *music-scale*) 0f0)))))

(defparameter *music-pause-volume* 0.35 "Share of the music's volume under the pause menu.")
(defparameter *music-fade-time* 2.0 "Seconds a fade between silence and full takes.")
(defparameter *music-track-time* 180.0
  "Seconds of play before the music moves on to another track of the playlist.")

(define-asset (hexmaw music-explore-1) org.shirakumo.fraf.trial.harmony:sound #p"music/explore-1.ogg" :repeat T :mixer :music)
(define-asset (hexmaw music-explore-2) org.shirakumo.fraf.trial.harmony:sound #p"music/explore-2.ogg" :repeat T :mixer :music)
(define-asset (hexmaw music-explore-3) org.shirakumo.fraf.trial.harmony:sound #p"music/explore-3.ogg" :repeat T :mixer :music)
(define-asset (hexmaw music-explore-4) org.shirakumo.fraf.trial.harmony:sound #p"music/explore-4.ogg" :repeat T :mixer :music)
(define-asset (hexmaw music-explore-5) org.shirakumo.fraf.trial.harmony:sound #p"music/explore-5.ogg" :repeat T :mixer :music)
(define-asset (hexmaw music-combat-1) org.shirakumo.fraf.trial.harmony:sound #p"music/combat-1.ogg" :repeat T :mixer :music)
(define-asset (hexmaw music-combat-2) org.shirakumo.fraf.trial.harmony:sound #p"music/combat-2.ogg" :repeat T :mixer :music)
(define-asset (hexmaw music-combat-3) org.shirakumo.fraf.trial.harmony:sound #p"music/combat-3.ogg" :repeat T :mixer :music)
(define-asset (hexmaw music-combat-4) org.shirakumo.fraf.trial.harmony:sound #p"music/combat-4.ogg" :repeat T :mixer :music)
(define-asset (hexmaw music-combat-5) org.shirakumo.fraf.trial.harmony:sound #p"music/combat-5.ogg" :repeat T :mixer :music)
(define-asset (hexmaw music-combat-6) org.shirakumo.fraf.trial.harmony:sound #p"music/combat-6.ogg" :repeat T :mixer :music)
(define-asset (hexmaw music-combat-7) org.shirakumo.fraf.trial.harmony:sound #p"music/combat-7.ogg" :repeat T :mixer :music)
(define-asset (hexmaw music-title) org.shirakumo.fraf.trial.harmony:sound #p"music/title.ogg" :repeat T :mixer :music)
(define-asset (hexmaw music-death) org.shirakumo.fraf.trial.harmony:sound #p"music/death.ogg" :repeat T :mixer :music)
(define-asset (hexmaw music-boss-1) org.shirakumo.fraf.trial.harmony:sound #p"music/boss-1.ogg" :repeat T :mixer :music)
(define-asset (hexmaw music-boss-1-rage) org.shirakumo.fraf.trial.harmony:sound #p"music/boss-1-rage.ogg" :repeat T :mixer :music)
(define-asset (hexmaw music-boss-2) org.shirakumo.fraf.trial.harmony:sound #p"music/boss-2.ogg" :repeat T :mixer :music)
(define-asset (hexmaw music-boss-2-rage) org.shirakumo.fraf.trial.harmony:sound #p"music/boss-2-rage.ogg" :repeat T :mixer :music)
(define-asset (hexmaw music-boss-3) org.shirakumo.fraf.trial.harmony:sound #p"music/boss-3.ogg" :repeat T :mixer :music)
(define-asset (hexmaw music-boss-3-rage) org.shirakumo.fraf.trial.harmony:sound #p"music/boss-3-rage.ogg" :repeat T :mixer :music)

(defparameter *music-moods*
  '(:explore (music-explore-1 music-explore-2 music-explore-3 music-explore-4 music-explore-5)
    :combat (music-combat-1 music-combat-2 music-combat-3 music-combat-4 music-combat-5
             music-combat-6 music-combat-7))
  "The tracks (asset names) play draws from at random, by mood.")

(defun music-playlist ()
  "The tracks play draws from on this level: no combat music in the settlement, and no
exploration music on a run's level with the boss's arena (the debug level's arena plays
everything)."
  (cond (*settlement* (getf *music-moods* :explore))
        ((and *arena* (eq *level* :generated)) (getf *music-moods* :combat))
        (T (loop for (nil tracks) on *music-moods* by #'cddr append tracks))))

(defparameter *screen-music*
  '(:title music-title :dead music-death :victory music-combat-4)
  "The track each screen plays, by *GAME-STATE*: the main menu's, the death screen's (the
first explore-2, too much drone to explore to) and the victory screen's.")

(defparameter *boss-themes*
  '((music-boss-1 music-boss-1-rage) (music-boss-2 music-boss-2-rage) (music-boss-3 music-boss-3-rage))
  "The boss's themes, one a fight (BOSS-THEME): each the
fight's first half, and from its turn at half health the enraged half. Each half is a whole generated
piece of about two minutes, its whole orchestra playing throughout, that ends dying away into
silence, so its loop's only join is that silence running into its first note
(audio/prompts/music-boss-plan-9.json's three takes, and -9-rage.json's takes 1, 2 and the second of
two extra takes, in that order; tools/whole_loop.py). The
gate's sting is a sound (boss-sting, entrance.lisp).")

(defparameter *boss-music-gain* 1.4
  "What the boss's themes play at against the other tracks, all levelled alike (-11 LUFS for combat):
they sounded quieter in the game, their openings and passages softer than the combat loops' steady
drive, and a gain here squashes nothing, as a louder file's limiter would.")

(defun track-gain (track)
  "TRACK's volume at its full level: *BOSS-MUSIC-GAIN* for a boss's theme, 1 for the rest."
  (if (member track *boss-themes* :test #'member) *boss-music-gain* 1.0))

(defvar *music-random* (make-random-state T)
  "The music's own random state, so picking tracks leaves the game's rolls alone.")

(defun boss-theme (arena)
  "The theme ARENA's fight plays, one of *BOSS-THEMES*, held for the whole fight: drawn from the run's
seed on a run's level, so a load or a rebuild plays the same; elsewhere (the debug level) at random,
once a build."
  (nth (or (arena-theme arena)
           (setf (arena-theme arena)
                 (random (length *boss-themes*)
                         (if (and (eq *level* :generated) *run-seed*)
                             (sb-ext:seed-random-state (logxor *run-seed* #x7EE3))
                             *music-random*))))
       *boss-themes*))

(defun boss-music ()
  "The boss's track the fight wants, from its gate dropping until it dies: its theme's first half, then
from its turn the enraged half; :SILENT once it is dead, until the victory screen's; NIL with no fight
on."
  (let* ((arena *arena*)
         (boss (and arena (sealed arena) (arena-boss arena))))
    (cond ((null boss) NIL)
          ((dead boss) :silent)
          ((enraged boss) (second (boss-theme arena)))
          (T (first (boss-theme arena))))))

(defvar *music-tracks* (list NIL NIL NIL)
  "MUSIC-TRACKS' list and the *MUSIC-MOODS*, *SCREEN-MUSIC* and *BOSS-THEMES* it was made from:
the director asks for it every tick, and making it allocated.")

(defun music-tracks ()
  "Every track, every mood's and the screens'."
  (destructuring-bind (moods screens bosses &optional tracks) *music-tracks*
    (if (and tracks (eq moods *music-moods*) (eq screens *screen-music*) (eq bosses *boss-themes*))
        tracks
        (fourth (setf *music-tracks*
                      (list *music-moods* *screen-music* *boss-themes*
                            (remove-duplicates
                             (append (loop for (nil tracks) on *music-moods* by #'cddr append tracks)
                                     (loop for (nil track) on *screen-music* by #'cddr collect track)
                                     (reduce #'append *boss-themes*)))))))))

(defun music-voice (track)
  (// 'hexmaw track))

(defun music-target ()
  "How loud the music should be now, 0 to 1 of the music mixer."
  (case *game-state*
    (:paused *music-pause-volume*)
    (:loading 0.0)
    ;; Under the heartbeat at low health (low-health.lisp).
    (T (if (low-health-p) *low-health-music* 1.0))))

(defclass music-director (entity listener)
  ((name :initform :music-director)
   (levels :initform NIL :accessor levels
           :documentation "Each track's fade, 0 to 1, as a plist by asset name. NIL until the
first tick, which takes them from the voices, so a scene rebuild doesn't dip a track that
plays on.")
   (current :initform NIL :accessor current
            :documentation "The playlist track play plays, picked on the first tick.")
   (track-time :initform 0.0 :accessor track-time
               :documentation "Seconds of play the current track has had.")
   (wanted :initform NIL :accessor wanted
           :documentation "The track wanted last tick, to see a screen track come up.")
   (paused :initform NIL :accessor paused
           :documentation "Whether each track's voice is paused, as a plist by asset name, as this
director last found or set it: asking the voice allocates. Filled in on the first tick.")
   (applied :initform (cons -1.0 -1.0) :accessor applied
            :documentation "The music and sound volumes last set on the mixers.")))

(defun pick-track (&optional other-than)
  (let* ((playlist (music-playlist))
         (choices (or (remove other-than playlist) playlist)))
    (nth (random (length choices) *music-random*) choices)))

(defun music-wanted (director)
  "The track the game state wants: its screen's, or in play (and on the pause menu, the
automap and the inventory) the playlist's current one; NIL on the loading screen."
  (case *game-state*
    (:loading NIL)
    ((:title :dead :victory) (getf *screen-music* *game-state*))
    ;; In a boss fight, its theme (BOSS-MUSIC), and silence once it is dead.
    (T (let ((boss (boss-music)))
         (cond ((eq boss :silent) NIL)
               (boss)
               (T (or (current director) (setf (current director) (pick-track)))))))))

(defun apply-volumes (director)
  (let ((applied (applied director)))
    (unless (and (= (car applied) (music-mixer-volume)) (= (cdr applied) *sound-volume*))
      (setf (car applied) (music-mixer-volume) (cdr applied) *sound-volume*)
      (flet ((set-mixer (name volume)
               (let ((mixer (harmony:segment name harmony:*server* NIL)))
                 (when mixer (setf (mixed:volume mixer) (float volume 0f0))))))
        (set-mixer :music (music-mixer-volume))
        (set-mixer :effect *sound-volume*)
        (set-mixer :speech *sound-volume*)))))

(defun update-playlist (director dt)
  "Move on to another playlist track every *MUSIC-TRACK-TIME* of play."
  (when (and (member *game-state* '(:playing :map :inventory :talk :forge :forging))
             (< *music-track-time* (incf (track-time director) dt)))
    (setf (current director) (pick-track (current director))
          (track-time director) 0.0)))

(defun restart-track (resource)
  "Send RESOURCE's track back to its start, in the mixing thread, which reads its decoder."
  (let ((source (harmony:source (org.shirakumo.fraf.trial.harmony:voice resource))))
    (harmony:with-server (harmony:*server* :synchronize NIL)
      (mixed:seek source 0))))

(defvar *connected-voices* ()
  "The Harmony voices (inside the tracks' Trial resources) started once, paused, and only
paused and unpaused since. It outlives scene rebuilds, so a rebuild's new director never
starts one twice; a voice Trial reallocates (an asset reload) is a new object, started anew.")

(defun connected-voice (resource)
  "RESOURCE's Harmony voice, started paused and silent the first time it is asked for."
  (let ((voice (org.shirakumo.fraf.trial.harmony:voice resource)))
    (unless (member voice *connected-voices*)
      (setf *connected-voices*
            (cons voice (loop for track in (music-tracks)
                              for other = (music-voice track)
                              when (and (allocated-p other)
                                        (member (org.shirakumo.fraf.trial.harmony:voice other) *connected-voices*))
                              collect (org.shirakumo.fraf.trial.harmony:voice other))))
      (setf (harmony:paused-p voice) T
            (mixed:volume resource) 0.0)
      (harmony:play resource))
    voice))

(define-handler (music-director tick) (dt)
  (when harmony:*server*
    (apply-volumes music-director)
    (update-playlist music-director dt)
    (let ((wanted (music-wanted music-director))
          (target (music-target))
          (step (/ dt *music-fade-time*)))
      (dolist (track (music-tracks))
        (let ((resource (music-voice track)))
          (when (allocated-p resource)
            (let* ((voice (connected-voice resource))
                   (was-paused (let ((known (getf (paused music-director) track :unknown)))
                                 (if (eq known :unknown)
                                     (setf (getf (paused music-director) track)
                                           (not (not (harmony:paused-p voice))))
                                     known)))
                   (old (or (getf (levels music-director) track)
                            (if was-paused
                                0.0
                                (min 1.0 (/ (mixed:volume resource) (track-gain track))))))
                   (goal (if (eq track wanted) target 0.0))
                   (new (if (< old goal) (min goal (+ old step)) (max goal (- old step))))
                   (pause (= new 0.0)))
              ;; A screen's track coming up from silence starts from the top, even one the
              ;; playlist has too (the victory screen's), and so does the boss's theme.
              (when (and (eq track wanted) (not (eq wanted (wanted music-director))) (= old 0.0)
                         (or (getf *screen-music* *game-state*) (member track *boss-themes* :test #'member)))
                (restart-track resource))
              (setf (getf (levels music-director) track) new)
              (let ((volume (float (* new (track-gain track)) 0f0)))
                (when (/= volume (mixed:volume resource))
                  (setf (mixed:volume resource) volume)))
              (unless (eq pause was-paused)
                (setf (harmony:paused-p voice) pause
                      (getf (paused music-director) track) pause))))))
      (setf (wanted music-director) wanted))))

(defun add-music (scene)
  (dolist (track (music-tracks))
    ;; The voice, not the asset: staging an asset only loads it, while staging its resource
    ;; loads the asset and allocates the voice.
    (preload (music-voice track) scene))
  (enter (make-instance 'music-director) scene))
