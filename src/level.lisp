(in-package #:hexmaw)

;;; Greybox test level: a 20 x 20 m hall with pillars, a jumpable platform, a
;;; two-storey annex east and a corridor north to a shrine, with a pool beside it. Units are metres, +Y is up, the
;;; player spawns facing -Z (north). Rebuilt on every scene reload.

(defun build-annex (container)
  "A two-storey annex east of the hall: a lower room through the hall's east doorway, an
upper room right above it, and a stair shaft along their east side that climbs from the
lower room's south-east corner to the upper room's north-east doorway. An imp lives
upstairs."
  (let ((x0 10.5) (x1 18.5) (z0 1) (z1 9) (w 0.5)
        (upper 3.5) (top 6.5) (shaft 21) (rise 0.35) (tread 0.6)
        (hall 4.0))                     ; where the hall's east wall ends
    ;; Floor under the doorway from the hall, the lower room and the stair shaft. Without
    ;; the doorway's strip the nav grid has no floor there, and creatures can't path through.
    (add-box container (- x0 w) -0.5 (- z0 w)  (+ shaft w) 0 (+ z1 w) :surface :floor)
    ;; Lower room: 3 m tall, with a doorway at the south end of its east wall into the shaft.
    (add-box container x0 0 (- z0 w)  (+ x1 w) 3 z0 :surface :wall)
    (add-box container x0 0 z1  (+ x1 w) 3 (+ z1 w) :surface :wall)
    (add-box container x1 0 z0  (+ x1 w) 3 (- z1 2) :surface :wall)
    ;; Its ceiling is the upper room's floor.
    (add-box container x0 3 (- z0 w)  (+ x1 w) upper (+ z1 w) :surface :floor)
    ;; Upper room, with a doorway at the north end of its east wall onto the stair landing.
    ;; Its west wall stands on the hall's east wall.
    (add-box container (- x0 w) hall (- z0 w)  x0 top (+ z1 w) :surface :wall)
    (add-box container x0 upper (- z0 w)  (+ x1 w) top z0 :surface :wall)
    (add-box container x0 upper z1  (+ x1 w) top (+ z1 w) :surface :wall)
    (add-box container x1 upper (+ z0 2)  (+ x1 w) top z1 :surface :wall)
    (add-box container (- x0 w) top (- z0 w)  (+ x1 w) (+ top w) (+ z1 w) :surface :ceiling)
    ;; Stair shaft, open from the floor to its own ceiling.
    (let ((x (+ x1 w)) (roof (+ top w)))
      (add-box container shaft 0 (- z0 w)  (+ shaft w) roof (+ z1 w) :surface :wall)
      (add-box container x 0 (- z0 w)  shaft roof z0 :surface :wall)
      (add-box container x 0 z1  shaft roof (+ z1 w) :surface :wall)
      (add-box container x roof (- z0 w)  (+ shaft w) (+ roof w) (+ z1 w) :surface :ceiling)
      ;; Ten steps climbing north from the lower doorway; the last is the landing.
      (let ((steps (round upper rise)))
        (loop for k from 1 to steps
              for south = (- z1 1 (* tread (1- k)))
              for north = (if (= k steps) z0 (- south tread))
              do (add-box container x 0 north  shaft (* rise k) south :surface :platform))))
    ;; Rooms, so the torches don't light through floors and walls, and the doorways
    ;; between them: hall to lower room, lower room to shaft, shaft to upper room.
    (add-room x0 0 z0  x1 3 z1)
    (add-room x0 upper z0  x1 top z1)
    (add-room (+ x1 w) 0 z0  shaft (+ top w) z1)
    (add-portal 10 0 3.5  x0 3 6.5)
    (add-portal x1 0 (- z1 2)  (+ x1 w) 3 z1)
    (add-portal x1 upper z0  (+ x1 w) top (+ z0 2))
    (add-torch container (- x1 0.5) 2.2 4)
    (add-torch container (+ x0 0.5) (+ upper 2.0) 5)
    (add-torch container (- shaft 0.5) 4.5 6)
    (unless *debug-level-monsters*
      (spawn-creature (make-instance 'imp :location (vec 14.5 upper 5) :facing (/ pi 2)) container))))

(defparameter *debug-level-monsters* NIL
  "The kinds of monster the debug level's hall keeps, or NIL for all of them. With a list, the
annex's imp, the blocks' monsters and the arena's boss stay out too.")

(defparameter *debug-hall-monsters* NIL
  "True to put one of each monster in the debug level's hall (DEBUG-SPAWN); NIL leaves the hall
empty. The annex's imp, the blocks' monsters and the arena's boss don't ask it.")

(defun debug-spawn (creature container)
  "Spawn CREATURE in the debug level's hall, if *DEBUG-HALL-MONSTERS* is on and
*DEBUG-LEVEL-MONSTERS* lets its kind in."
  (when (and *debug-hall-monsters*
             (or (null *debug-level-monsters*) (member (type-of creature) *debug-level-monsters*)))
    (spawn-creature creature container)))

(defun stage-fight (a b &key (at (vec 0 0 -3)) (distance 8.0))
  "Debug: set A and B fighting each other, DISTANCE metres apart along X about AT, each sent at
the other so it keeps after it. A and B are creature classes, a townsfolk role (\"guard\"), or
creatures, moved there. A class takes a creature of it the level has (*DEBUG-LEVEL-MONSTERS*):
one spawned now draws nothing unless the level loaded its kind. Two of a side bear each other a
grudge. Returns them."
  (let ((container (scene +main+)))
    (labels ((make (who x)
             (let ((p (vec (+ (vx at) x) (vy at) (vz at))))
               (cond ((typep who 'creature)
                      (v<- (location who) p)
                      who)
                     ((stringp who)
                      (place-npc who p 0.0 container)
                      (aref *creatures* (1- (length *creatures*))))
                     ((find-if (lambda (c) (and (eq (type-of c) who) (not (dead c)) (not (sent c)))) *creatures*)
                      (make (find-if (lambda (c) (and (eq (type-of c) who) (not (dead c)) (not (sent c)))) *creatures*) x))
                     (T
                      (spawn-creature (make-instance who :location p) container)
                      (aref *creatures* (1- (length *creatures*))))))))
      (let* ((a (make a (* -0.5 distance)))
             (b (progn (setf (sent a) T) (make b (* 0.5 distance)))))
        (loop for (x y) in (list (list a b) (list b a))
              do (unless (hostile-p x y)
                   (setf (grudge x) y))
                 (set-target x y)
                 (face-target x 0.0 y)
                 (setf (sent x) T
                       (alert x) 30.0
                       (idle-timer x) 0.0))
        (list a b)))))

(defun clear-level ()
  "Forget the level last built, ahead of the next."
  (setf *ambient-scale* 1.0 *world-light* 1.0
        *whiteout* 0.0
        *drawn-boss* NIL
        *augury* NIL)
  (setf *skins* ()
        *reliefs-shown* 0
        *pasts-placed* ()
        *tapestries-hung* 0
        *unlit-torch-points* ()
        *debris-solids* (make-hash-table)
        *nav-jump-links* NIL
        *level-doorways* ()
        *arena* NIL
        *settlement* NIL
        *level-entry* NIL
        *level-generator-settings* NIL
        ;; The last level's encounter (encounters.lisp).
        *encounter-group* (make-hash-table :test 'eq)
        ;; A nova in flight when the scene was dropped never left it: its sweep would stay painted.
        *newest-nova* NIL
        *nova-sweep-radius* 0.0
        *nova-sweep-trail* 0.0)
  ;; SHRINK-VECTOR, not just the fill pointer: the slots given up would keep the old level alive.
  (dolist (vector (list *augury-shrines* *solids* *creatures* *lamps* *skin-patches* *torch-points*
                        *prop-spots* *decal-spots* *wyrm-holes* *maw-bites* *phantoms* *windows* *window-bars* *banners* *drip-sources* *torches* *ember-sources* *vortices*
                        *winds* *rooms* *portals* *liquids* *falls-points* *map-blocks* *pickup-spots*
                        *pickups* *pack-leaders* *level-exits* *level-zones* *level-altars*
                        *forges* *cache-spots* *captive-spots* *grooves* *panes*))
    (shrink-vector vector))
  (setf (vx *spawn-point*) 0.0 (vy *spawn-point*) 0.0 (vz *spawn-point*) 5.0))

(defun generate-run-level (container depth seed settings &key settlement (entry (nth (1- depth) (run-levels))))
  "Level DEPTH of the run from SEED and the generator SETTINGS (an alist), as ENTRY (of
RUN-LEVELS) says. The settlement's level makes its SETTLEMENT first, from SETTLEMENT's plist
of :FACTION and :CONDITION when a save gives them, so its town is placed as it was. The level
keeps ENTRY and SETTINGS (*LEVEL-ENTRY*, *LEVEL-GENERATOR-SETTINGS*) for its rules and a save."
  (setf *level-entry* entry
        *level-generator-settings* settings)
  (progv (mapcar #'car settings) (mapcar #'cdr settings)
    (let ((core (getf entry :core)))
      (when core
        (setf *settlement* (apply #'make-settlement seed depth settlement)))
      (generate-level container :seed seed :core core :exit (level-exit (getf entry :exit))
                                :altar-chance (getf entry :altar-chance) :augury (getf entry :augury)
                                :pieces (append (level-set-pieces entry seed) (starbridge-pieces entry seed)
                                                (pantheon-pieces entry seed))))))

(defun build-generated-level (container attempt)
  "The level of the run at *RUN-DEPTH*, or the saved one being loaded."
  (if *pending-load*
      (generate-saved-level container *pending-load*)
      (let ((entry (nth (1- *run-depth*) (run-levels))))
        ;; A level RUN-AUGURY-DEPTHS picks has an augury shrine, and its entry says so, so a save
        ;; builds it again whatever the chances become (augury.lisp).
        (when (and (not (getf entry :augury)) (member *run-depth* (run-augury-depths)))
          (setf entry (list* :augury T entry)))
        ;; Below the town, the factions' people as the player's standing was on arriving
        ;; (FACTION-PRESENCE): carried in the entry, which a save keeps.
        (when *carried-state*
          (let ((presence (carried-presence entry)))
            (when presence
              (setf entry (append entry (list :presence presence))))))
        (generate-run-level container *run-depth* (level-seed (current-run-seed) *run-depth* attempt)
                            (level-settings entry) :entry entry))))

(defun carried-presence (entry)
  "The factions' people for the level of ENTRY at *RUN-DEPTH*, from what the player carries down
\(*CARRIED-STATE*): below the town, FACTION-PRESENCE from their standing; anywhere, the caches a
read letter told of (LETTER-CACHES, encounters.lisp)."
  (let ((deeds (cdr (assoc 'deeds *carried-state*))))
    (append (when (< (settlement-depth (current-run-seed)) *run-depth*)
              (faction-presence (cdr (assoc 'reputation *carried-state*)) deeds
                                (member "arena" (let ((exit (getf entry :exit))) (if (listp exit) exit (list exit)))
                                        :test #'equal)))
            (letter-caches deeds *run-depth*))))

(defun level-needs-rebuilding-p ()
  "Why the level just built won't do, or NIL: it must have a way off it, or the boss's arena,
and the player can't get to one; it is the settlement's and its wing came out too small; or it
must have an altar (:ALTAR-CHANCE 1) and has none the player can get to; or it must have an augury
shrine (:AUGURY, augury.lisp) and has none the player can get to; or it should have gods' rooms
(pantheon.lisp's RUN-PANTHEON) and lacks one."
  (when (and (eq *level* :generated) (not *pending-load*))
    (let* ((entry (current-level-entry))
           (wing (getf entry :min-wing))
           (altar (getf entry :altar-chance)))
      (cond ((and (getf entry :exit) (not (level-goal-reached-p)))
             "has no exit the player can reach")
            ((and wing (< *last-wing-rooms* wing))
             "has too small a wing")
            ((and altar (<= 1 altar) (not (altar-reached-p)))
             "has no altar the player can reach")
            ((and (getf entry :augury) (or (zerop (length *augury-shrines*)) (not (augury-reached-p))))
             "has no augury shrine the player can reach")
            ((pantheon-missing)
             (format NIL "has no room for ~{~a~^, ~}" (pantheon-missing)))))))

(defvar *last-level-checks* ()
  "What BUILD-LEVEL found about the level it built last, as a plist: :ATTEMPTS (seeds tried),
:PROBLEM (why the last of them wouldn't do, or NIL), :UNREACHABLE doorways and :STRANDED
creatures (CHECK-REACHABLE), :ICE-JOINS (CHECK-ICE-JOINS). Level sweeps read it (levelcheck.lisp).")

(defun build-level (container)
  (let ((*block-memo* (make-hash-table :test 'equal))
        (attempts 0) (last-problem NIL))
    (loop for attempt from 0
          for problem = (progn
                          (clear-level)
                          (with-block-batches (container)
                            (ecase *level*
                              (:test (build-test-level container))
                              (:gallery (build-kit-gallery container))
                              (:block (build-check-block container))
                              (:generated (build-generated-level container attempt)
                               ;; Where two themes meet, a sill (generate.lisp).
                               (frame-theme-seams))))
                          (index-solids)
                          ;; Last, once every solid, room and portal is in.
                          (link-rooms)
                          (build-nav-grid)
                          (build-jump-links)
                          (level-needs-rebuilding-p))
          do (setf attempts (1+ attempt) last-problem problem)
          while problem
          do (cond ((< (1+ attempt) *max-level-attempts*)
                    (v:warn :hexmaw "Level ~d ~a; trying another seed." *last-level-seed* problem)
                    ;; Nothing but this level is in the scene yet.
                    (clear container))
                   (T
                    (v:warn :hexmaw "No level that will do in ~d seeds; keeping level ~d, which ~a."
                            *max-level-attempts* *last-level-seed* problem)
                    (return))))
    ;; Before the checks, which count the packs too.
    (spread-packs container *last-level-seed*)
    ;; A rooted creature never moves out of a way it stands in (kit.lisp).
    (uproot-blockers)
    (multiple-value-bind (lost stranded blocked) (check-reachable)
      (setf *last-level-checks* (list :attempts attempts :problem last-problem
                                      :unreachable lost :stranded stranded :blocked-by-rooted blocked
                                      :ice-joins (when (eq *level* :generated) (check-ice-joins))))
      (place-pickups container :guards (remove-if-not #'hoard-guard-p stranded)
                               :budget-health (getf *pending-load* :monster-health))
      ;; Last of all, so the level's own creatures and pickups keep their places (townsfolk.lisp).
      (when (eq *level* :generated)
        (place-faction-presence container)
        (place-faction-encounters container)))
    (setf *built-pickups* (length *pickups*))
    ;; What a boss's kind wants lying in its arena (boss.lisp): last, so neither the checks nor the
    ;; pickups' budget count it.
    (dress-arenas container)))

(defun build-boss-wing (container)
  "South of the hall, a corridor to the boss's arena (BOSS-ARENA: arena.txt and the lairs) and a boss
in it, of a random kind with random powers each time the level is built (*BOSS-OVERRIDE* picks them,
boss.lisp).
Killed, it stays dead and the gate goes up again; a reset brings another."
  (let ((w 0.5) (z0 (+ 10 0.5)) (z1 22))
    ;; Corridor, 3 m wide, 3 m tall, the floor running under the hall's doorway for the nav grid.
    (add-room -1.5 0 z0  1.5 3 z1)
    (add-box container -1.5 -0.5 10  1.5 0 z1 :surface :floor)
    (add-box container -1.5 3 z0  1.5 3.5 z1 :surface :ceiling)
    (add-box container (- -1.5 w) 0 z0  -1.5 3 z1 :surface :wall)
    (add-box container 1.5 0 z0  (+ 1.5 w) 3 z1 :surface :wall)
    (add-torch container 1.0 2.2 16)
    ;; Its one doorway faces back up the corridor; nothing else to plug.
    (attach-block (boss-arena (level-boss-kind)) container "connector_south" :at (vec 0 0 z1) :facing :north
                                     :spawns (null *debug-level-monsters*))))

(defun build-test-level (container)
  (let ((h 4.0) (w 0.5))
    ;; Down to the floor slab's underside, so the lava pit is in the hall's room.
    (add-room -10 -0.5 -10  10 h 10)
    (add-portal -1.5 0 (- -10 w)  1.5 3 -10)
    ;; Hall: floor, ceiling, east/west/south walls, north wall with a doorway.
    ;; The floor leaves a hole for the lava pit, x -9 to -6, z 3 to 7.
    (add-box container -10 -0.5 -10  10 0 3 :surface :floor)
    (add-box container -10 -0.5 7  10 0 10 :surface :floor)
    (add-box container -10 -0.5 3  -9 0 7 :surface :floor)
    (add-box container -6 -0.5 3  10 0 7 :surface :floor)
    (add-lava container -9 3  -6 7)
    (add-box container -10 h -10  10 (+ h 0.5) 10 :surface :ceiling)
    (add-box container (- -10 w) 0 -10  -10 h 10 :surface :wall)
    ;; East wall, with a doorway into the annex.
    (add-box container 10 0 -10  (+ 10 w) h 3.5 :surface :wall)
    (add-box container 10 0 6.5  (+ 10 w) h 10 :surface :wall)
    (add-box container 10 3 3.5  (+ 10 w) h 6.5 :surface :wall)
    ;; South wall, with a doorway into the corridor to the boss's arena.
    (add-box container -10 0 10  -1.5 h (+ 10 w) :surface :wall)
    (add-box container 1.5 0 10  10 h (+ 10 w) :surface :wall)
    (add-box container -1.5 3 10  1.5 h (+ 10 w) :surface :wall)
    (add-portal -1.5 0 10  1.5 3 (+ 10 w))
    (add-box container -10 0 (- -10 w)  -1.5 h -10 :surface :wall)
    (add-box container 1.5 0 (- -10 w)  10 h -10 :surface :wall)
    (add-box container -1.5 3 (- -10 w)  1.5 h -10 :surface :wall)
    ;; Pillars.
    (loop for (x z) in '((-4 -4) (4 -4) (-4 4) (4 4))
          do (add-box container (- x 0.5) 0 (- z 0.5) (+ x 0.5) h (+ z 0.5) :surface :pillar))
    ;; Platform in the north-east corner with two steps up to it.
    (add-box container 5 0 -9.5  9.5 1.2 -5 :surface :platform)
    (add-box container 5 0 -5  6.5 0.8 -3.5 :surface :platform)
    (add-box container 6.5 0 -5  8 0.4 -3.5 :surface :platform)
    ;; Torches on the hall walls, two of them flanking the doorway.
    (loop for (x z) in '((-9.5 0) (9.5 0) (0 9.5) (-5 -9.5) (5 -9.5))
          do (add-torch container x 2.4 z))
    ;; An imp in the middle of the hall, facing the spawn point.
    (debug-spawn (make-instance 'imp :location (vec 0 0 -3) :facing pi) container)
    ;; An acolyte up on the platform, facing the spawn point.
    (debug-spawn (make-instance 'acolyte :location (vec 7.5 1.2 -7.5) :facing -2.6) container)
    ;; A knight by the west pillars, its shield toward the spawn point.
    (debug-spawn (make-instance 'knight :location (vec -6 0 0) :facing pi) container)
    ;; A harpy in the south-east of the hall; it rises to its hover from the floor.
    (debug-spawn (make-instance 'harpy :location (vec 6 0 7) :facing (- (/ pi 2))) container)
    ;; A necromancer at the back of the hall, behind the imp, facing the spawn point.
    (debug-spawn (make-instance 'necromancer :location (vec -2 0 -8) :facing pi) container)
    ;; A gale wraith beside it, floating up from the floor.
    (debug-spawn (make-instance 'gale-wraith :location (vec 3 0 -8) :facing pi) container)
    ;; A riftwalker by the west wall, north of the knight, with the hall's others to call.
    (debug-spawn (make-instance 'riftwalker :location (vec -7 0 -5) :facing (/ pi 2)) container)
    ;; An ogre in the east of the hall, by the annex doorway, which it just fits through;
    ;; the annex's stair shaft and the platform's steps test where it can follow.
    (debug-spawn (make-instance 'ogre :location (vec 7.5 0 1.5) :facing (- (/ pi 2))) container)
    ;; The hall imp's packmate, beside it (imp.lisp): together they hold their nerve.
    (debug-spawn (make-instance 'imp :location (vec 1.5 0 -3.5) :facing pi) container)
    ;; A rime hag by the north wall, between the necromancer and the wraith (hag.lisp).
    (debug-spawn (make-instance 'rime-hag :location (vec 0.5 0 -9) :facing pi) container)
    ;; An arc votary behind the north-west pillar (votary.lisp), for stepping out of its beam.
    (debug-spawn (make-instance 'arc-votary :location (vec -4.5 0 -7) :facing pi) container)
    ;; A bloodroot west of the middle, its roots to spread to the lava pit, the pillars and the
    ;; west wall (bloodroot.lisp).
    (debug-spawn (make-instance 'bloodroot :location (vec -3 0 2) :facing pi) container)
    ;; One of each kind of pickup, behind the spawn point.
    (loop for kind in '(:herbs :health-potion :shard :mana-potion)
          for x from -3 by 2
          do (add-pickup container kind x 0 8.5))
    ;; Enough arcane dust beside them for a few spells at the altar.
    (add-pickup container :dust 5 0 8.5 :count 60)
    ;; The spellforge's altar in the north-west corner (forge-altar.lisp), its maw to the south.
    (add-altar container (vec -7.2 0.0 -7.2) :yaw (float pi 0f0))
    ;; One of each glyph further west along the wall, past the lava pit's south edge.
    (loop for kind in (glyph-kinds)
          for x from -9 by 1
          do (add-pickup container kind x 0 8.5))
    ;; A found weapon and rune or two east of the dust (loot.lisp).
    (place-test-loot container)
    (build-annex container)
    (build-boss-wing container)
    ;; Corridor north, 3 m wide, 3 m tall, 14 m long.
    (let ((z0 (- -10 w)) (z1 -25))
      (add-room -1.5 0 z1  1.5 3 z0)
      ;; The floor runs under the doorway too, for the nav grid.
      (add-box container -1.5 -0.5 z1  1.5 0 -10 :surface :floor)
      (add-box container -1.5 3 z1  1.5 3.5 z0 :surface :ceiling)
      (add-box container (- -1.5 w) 0 z1  -1.5 3 z0 :surface :wall)
      (add-box container 1.5 0 z1  (+ 1.5 w) 3 z0 :surface :wall)
      (add-torch container -1.0 2.2 -18)
      ;; The shrine block (data/blueprints/shrine.txt) at the corridor's end, attached by
      ;; its south doorway. West of it the pool (pool.txt), deep water under a ledge,
      ;; through its east doorway, and east of it the chapel (chapel.txt), its stained-glass
      ;; windows to break (glass.lisp), with no monsters; their other doorways are plugged.
      (let* ((shrine (attach-block 'shrine container "connector_south" :at (vec 0 0 z1) :facing :south
                                                :spawns (null *debug-level-monsters*)))
             (west (find "connector_west" shrine :key #'connector-name :test #'string-equal))
             (east (find "connector_east" shrine :key #'connector-name :test #'string-equal)))
        (dolist (c shrine)
          (unless (member (connector-name c) '("connector_south" "connector_west" "connector_east") :test #'string-equal)
            (seal-connector container c)))
        (dolist (c (attach-block 'chapel container "connector_west" :at (connector-location east) :facing :west
                                         :spawns NIL))
          (if (string-equal (connector-name c) "connector_west")
              (drop-portal c)
              (seal-connector container c)))
        (dolist (c (attach-block 'pool container "connector_east" :at (connector-location west) :facing :east
                                      :spawns (null *debug-level-monsters*)))
          (if (string-equal (connector-name c) "connector_east")
              ;; Two doorways that meet share one portal.
              (drop-portal c)
              (seal-connector container c)))))))
