(in-package #:hexmaw)

;;; Level generator (*LEVEL* :GENERATED): grows a level from the kit's blocks on the
;;; 4 m grid. It starts from a block tagged :START, keeps a frontier of open doorways,
;;; and at each step picks one, picks a block that fits it (rooms lead into corridors
;;; and stairs, corridors run on or open into rooms), and tries each of that block's
;;; doorways of the same kind against it, turned to face it, until one fits in free
;;; cells. A new doorway that meets an open one face to face joins it, which makes
;;; loops; one that runs into another block's wall is plugged. Growth stops when the rooms
;;; in and the corridors still open add up to the rooms wanted. Then each open corridor gets
;;; a room, or a plug only if no room fits, and every doorway still open is plugged.
;;;
;;; Networks: blocks joined through their own kind of doorway, which ordinary blocks don't
;;; have (*NETWORKS*): rivers, through river doorways (lava down the middle, between banks)
;;; and stream doorways (lava wall to wall, waded), and high quarters, through high doorways
;;; (two storeys of room, for the ogre's leaps), and flooded runs, through underwater
;;; doorways (passages full of water, swum on one breath, a cistern at each end, whose
;;; ledges go on into the dungeon), and canals, through canal doorways (a river's, deep
;;; water in place of lava), and frozen rivers, the ice caves' own, through frozen doorways
;;; (a river's with a sunken channel of ice in place of lava) and slide doorways (ice wall to
;;; wall), whose banks open onto the ice caves by ice doorways. The first block of one comes in like any
;;; corridor or room, through an ordinary doorway, and starts a network with a target length
;;; in blocks. Its open network doorways are tried before any other, with pieces until the
;;; network has its length and ends from then on, so each arm ends in an end block (whose
;;; other doorways go on into the dungeon), in a join with another of its doorways, or, if
;;; nothing fits, in a plug.
;;;
;;; Ice: the ice caves' doorways are all of kind ice, so they join only each other and the
;;; ice gates, blocks half rock and half ice with one ordinary doorway and one ice. A gate's
;;; rock side joins only a cave without lava (GATE-ALLOWED-P), so the ice is a frozen wing
;;; of the caves.

(defparameter *generator-rooms* 16
  "How many rooms GENERATE-LEVEL aims for, the start included. A run's levels say their own (*RUN-LEVELS*).")
(defparameter *generator-attempts* 300 "How many frontier doorways the generator tries before it stops.")
(defparameter *corridor-run* 0.55
  "From a corridor, the chance of another corridor piece, to the power of the run so far.")
(defparameter *generator-storeys* '(-2 2) "The lowest and highest storey a level may reach.")
(defparameter *river-length* '(5 9) "The fewest and most blocks a river runs to before it ends.")
(defparameter *max-rivers* 1 "How many rivers a level may start.")
(defparameter *high-length* '(3 6) "The fewest and most blocks a high quarter runs to before it ends.")
(defparameter *max-high-networks* 1 "How many high quarters a level may start.")
(defparameter *flooded-length* '(2 4)
  "The fewest and most blocks a flooded run has before its ends, its first cistern included:
short, so it is swum on one breath.")
(defparameter *max-flooded-networks* 1 "How many flooded runs a level may start.")
(defparameter *canal-length* '(3 6) "The fewest and most blocks a canal runs to before it ends.")
(defparameter *max-canals* 1 "How many canals a level may start.")
(defparameter *creek-length* '(4 8) "The fewest and most blocks a creek, a cave river of water, runs to before it ends.")
(defparameter *max-creeks* 1 "How many creeks a level may start.")
(defparameter *creek-chance* 0.6
  "The chance a level may have a creek at all: from any of a level's many doorways some creek
block nearly always fits, so its weights alone would put one on nearly every level.")
(defparameter *frozen-length* '(4 7)
  "The fewest and most blocks a frozen river runs to before it ends: the ice wing is small.")
(defparameter *max-frozen-rivers* 1 "How many frozen rivers a level may start.")
(defparameter *networks*
  '((:river ("river" "stream") :river :river-end *river-length* *max-rivers*)
    (:high ("high") :high :high-end *high-length* *max-high-networks*)
    (:flooded ("underwater") :flooded :cistern *flooded-length* *max-flooded-networks*)
    (:canal ("canal") :canal :canal-end *canal-length* *max-canals*)
    (:creek ("creek" "rill") :creek :creek-end *creek-length* *max-creeks* *creek-chance*)
    (:frozen ("frozen" "slide") :frozen-river :frozen-end *frozen-length* *max-frozen-rivers*))
  "The networks the generator grows: each family, the doorway kinds that join its blocks,
the tags of its pieces and of its ends, and the variables that hold its length in blocks and
how many a level may start, and optionally the one that holds the chance a level may have one
at all (rolled from the level's seed, NETWORK-BARRED). A block may have doorways of two families (a creek's sink with an
underwater way on): it is then in a network of each.")
(defparameter *start-clearance* 16.0
  "Metres round the player's start where no monster spawns: the start block's neighbours
would see the player the moment the level begins.")
(defvar *level-cells* (make-hash-table :test 'equal)
  "The generated level's grid cells (i j k), each the name of the block that fills it.")
(defparameter *generator-blocks* NIL
  "The blocks the generator chooses from, or NIL for every block with tags (KIT-BLOCKS).")

(defvar *generator-random* (make-random-state T)
  "The generator's own random state: placing a block spawns monsters, whose own use of
RANDOM depends on the old level, so the seed alone would not decide the level.")

(defun generator-roll (limit) (random limit *generator-random*))

(defparameter *altar-block* "shrine-altar" "The block a generated level's spellforge altar stands in (forge.lisp).")

(defun weighted-order (names)
  "NAMES in a random order, the heavier (BLOCK-WEIGHT) more likely first."
  (let ((left (copy-list names)) (out ()))
    (loop while left
          do (let ((pick (generator-roll (reduce #'+ left :key #'block-weight))))
               (let ((name (loop for n in left
                                 do (decf pick (block-weight n))
                                 when (< pick 0) return n
                                 finally (return (car (last left))))))
                 (push name out)
                 (setf left (remove name left :test #'string=)))))
    (nreverse out)))

(defun shuffle (list)
  (let ((v (coerce list 'vector)))
    (loop for i from (1- (length v)) downto 1
          do (rotatef (aref v i) (aref v (generator-roll (1+ i)))))
    (coerce v 'list)))

(defun outside-cells (connector)
  "The grid cells just outside CONNECTOR's doorway: one, or two for a doorway two cells wide."
  (let* ((p (connector-location connector))
         (d (ecase (connector-direction connector)
              (:north '(0 -1)) (:south '(0 1)) (:west '(-1 0)) (:east '(1 0))))
         (size hexmaw.blueprint:*cell-size*)
         (wide (< size (connector-size (connector-kind connector))))
         ;; A wide doorway is centred on a cell boundary: the cells either side of it.
         (along (if wide '(-1 1) '(0))))
    (loop for a in along
          collect (list (floor (+ (vx p) (* 2 (first d)) (* a (abs (second d)))) size)
                        (floor (+ (vz p) (* 2 (second d)) (* a (abs (first d)))) size)
                        (round (vy p) hexmaw.blueprint:*storey-height*)))))

(defun kind-network (kind)
  "The family of network a doorway of KIND joins (*NETWORKS*), or NIL for an ordinary one."
  (first (find-if (lambda (spec) (member kind (second spec) :test #'string-equal)) *networks*)))

(defun block-network (name)
  "The family of network block NAME is a piece or an end of, by its tags, or NIL."
  (first (find-if (lambda (spec) (intersection (list (third spec) (fourth spec)) (block-tags name))) *networks*)))

(defun block-families (name)
  "Every family of network block NAME is in: by its tags, and by its doorways' kinds."
  (remove-duplicates
   (remove NIL (list* (block-network name)
                      (mapcar (lambda (c) (kind-network (getf c :kind))) (getf (find-block name) :connectors))))))

(defun network-barred (seed)
  "The families of network level SEED may not have: each with a chance (the seventh of its
entry in *NETWORKS*) that the level's roll missed. Rolled on a random state of its own from the
seed, so the generator's own draws are those it would make without it."
  (let ((random (sb-ext:seed-random-state (logxor seed #xC4EE7))))
    (loop for spec in *networks*
          for chance = (and (seventh spec) (symbol-value (seventh spec)))
          when (and chance (<= chance (random 1.0 random)))
            collect (first spec))))

(defun network-end-p (name family)
  (member (fourth (assoc family *networks*)) (block-tags name)))

(defclass network ()
  ((family :initarg :family :reader network-family :documentation "Its entry in *NETWORKS*: :RIVER, :HIGH, :FLOODED, :CANAL, :CREEK or :FROZEN.")
   (target :initarg :target :reader network-target :documentation "How many blocks it runs to.")
   (pieces :initform 0 :accessor network-pieces :documentation "How many blocks it has.")
   (ends :initform () :accessor network-ends :documentation "How each arm ended: :END, :JOIN or :PLUG."))
  (:documentation "A network being grown: its blocks, joined by its own kind of doorway."))

(defun facing-p (a b)
  "True if doorways A and B meet face to face: one place, opposite ways, one kind (a town's shrine
doorway is a door to the god's room that meets it)."
  (flet ((kind (c) (let ((k (connector-kind c))) (if (string-equal k "shrine") "door" k))))
    (and (< (vdistance (connector-location a) (connector-location b)) 0.1)
         (eq (connector-direction a) (opposite-direction (connector-direction b)))
         (string-equal (kind a) (kind b)))))

(defun gate-allowed-p (a b kind)
  "True if blocks A and B may join through a doorway of KIND: an ice gate's ordinary,
rock side joins only a block tagged cave, and not one tagged lava: ice beside lava makes
no sense."
  (flet ((gate-p (n) (member :ice-gate (block-tags n)))
         (cave-p (n) (let ((tags (block-tags n))) (and (member :cave tags) (not (member :lava tags))))))
    (or (string-not-equal kind "door")
        (and (or (not (gate-p a)) (cave-p b))
             (or (not (gate-p b)) (cave-p a))))))

(defun joined-p (a b)
  "True if placed doorways A and B were joined: face to face, one portal left between them.
Sealing a doorway takes its portal away, joining takes away one of the two."
  (and (facing-p a b)
       (or (find (connector-portal a) *portals*) (find (connector-portal b) *portals*))))

(defun check-ice-joins ()
  "Warn about every pair of joined doorways that GATE-ALLOWED-P forbids: an ice gate's
rock side opening onto anything but a cave. (An ice doorway's kind keeps it to ice.)
Returns the pairs."
  (let ((bad ()))
    (loop for (a . rest) on *level-doorways*
          do (dolist (b rest)
               (when (and (joined-p a b)
                          (not (gate-allowed-p (connector-block a) (connector-block b) (connector-kind a))))
                 (push (list a b) bad)
                 (v:warn :hexmaw "Ice gate joined to something not a cave: ~a and ~a." a b))))
    bad))

(defclass open-door ()
  ((connector :initarg :connector :reader door-connector)
   (run :initarg :run :initform 0 :reader door-run
        :documentation "How many corridor pieces lead to it since the last room.")
   (depth :initarg :depth :initform 0 :reader door-depth
          :documentation "How many blocks lie between it and the start.")
   (network :initarg :network :initform NIL :reader door-network
            :documentation "The NETWORK a network's doorway belongs to.")))

(defvar *level-networks* () "The last generated level's networks: its rivers and high quarters.")

(defparameter *set-piece-tags* '(:altar :augury :cache-room :prison :camp :starbridge :pantheon)
  "The tags of the rooms the generator places itself (set pieces, GENERATE-LEVEL), never picking
them in its growth: they count as rooms all the same.")

(defparameter *set-piece-depth* 4
  "Blocks from the start a doorway must be before a set piece may go on it during growth, unless the
piece says otherwise (GENERATE-LEVEL).")

(defun room-block-p (name)
  "True if block NAME counts as a room for the generator: a room, a set piece, or a town, which
its gates lead out of."
  (intersection (list* :room :town *set-piece-tags*) (block-tags name)))

(defun block-arrival (name at turns)
  "Where the player arrives in block NAME placed at AT, turned TURNS: its first ARRIVE
empty, or its origin."
  (let ((p (first (getf (find-block name) :arrivals))))
    (if p (nv+ (turn-point p turns) at) (vcopy at))))

(defun generate-level (container &key (seed (or *level-seed* (random most-positive-fixnum (make-random-state T))))
                                      (rooms *generator-rooms*) exit core altar-chance augury pieces)
  "Grow a level from SEED, aiming for ROOMS rooms. EXIT names a block to put on the open
doorway furthest from the start once it has grown, or is a list of them, tried in order.
CORE names the block to grow from in place of a start block, with its monsters and townsfolk,
the player arriving at its ARRIVE point: the settlement's town, whose gates are its doorways.
Set pieces, the rooms a level must have, go in as it grows: with ALTAR-CHANCE (0 to 1, or NIL)
the spellforge's altar room (*ALTAR-BLOCK*), with AUGURY an augury shrine (*AUGURY-BLOCKS*), and
each of PIECES, a list of (LABEL NAMES FROM [DEPTH]) (LEVEL-SET-PIECES, encounters.lisp: a cache's
room, a captive's). Once FROM of ROOMS are in, the next doorway at least DEPTH (*SET-PIECE-DEPTH*)
blocks from the start that growth takes, or a corridor it ends, tries the piece's blocks first; placed, the piece
is one of the rooms, and its other doorways lead on (or none: a dead end). One growth never placed
goes on a doorway still open at the end, as far in as FROM says.
Returns the seed and whether EXIT went in."
  (setf *last-level-seed* seed)
  (let* ((*generator-random* (sb-ext:seed-random-state seed))
         (*block-random* *generator-random*)
         (*elite-random* (sb-ext:seed-random-state (logxor seed #xE117E)))
         (*spawn-clearance* NIL)
         (all (or *generator-blocks* (remove-if-not #'block-tags (kit-blocks))))
         ;; Only blocks whose named monsters the level's pool has.
         (kit (remove-if-not #'block-fits-pool-p all))
         (cells (setf *level-cells* (make-hash-table :test 'equal)))
         (frontier ()) (shut ()) (doors ()) (placed-rooms 0) (networks ()) (exit-placed NIL)
         ;; Windows waiting for another to meet them, and the pairs that met (windows.lisp).
         (windows ()) (opened ())
         (barred (network-barred seed)))
    (when (< (length kit) (length all))
      (v:info :hexmaw "Generated level ~d: the pool leaves out ~{~a~^, ~}."
              seed (remove-if (lambda (n) (member n kit :test #'string=)) all)))
    (labels ((full-p (family)
               ;; True once the level has as many networks of FAMILY as it may, or may have none.
               (or (member family barred)
                   (<= (symbol-value (sixth (assoc family *networks*))) (count family networks :key #'network-family))))
             (tagged (&rest tags)
               ;; Once the level has a family's networks, no ordinary doorway starts another.
               (remove-if (lambda (n) (some #'full-p (block-families n)))
                          (remove-if-not (lambda (n) (intersection tags (block-tags n))) kit)))
             (with-doorway (kind) (remove-if-not (lambda (n) (find kind (getf (find-block n) :connectors)
                                                                 :key (lambda (m) (getf m :kind)) :test #'string-equal))
                                                 kit))
             (free-p (list)
               (destructuring-bind (lowest highest) *generator-storeys*
                 (loop for cell in list
                       always (and (<= lowest (third cell) highest) (not (gethash cell cells))))))
             (shut (door)
               (push (door-connector door) shut)
               (when (door-network door) (push :plug (network-ends (door-network door)))))
             (place (name at turns run &key (spawns T) joined network (depth 0))
               (dolist (cell (block-cells name at turns)) (setf (gethash cell cells) name))
               (when (room-block-p name) (incf placed-rooms))
               (let ((run (if (room-block-p name) 0 (1+ run)))
                     (connectors (place-block name container :at at :turns turns :spawns spawns
                                              ;; A cave attached to a cave takes its rock, so a cave
                                              ;; system is banded or plain throughout.
                                              :strata (if (and joined (block-has-rock-p (connector-block joined)))
                                                          (connector-strata joined)
                                                          :roll)
                                              :theme (next-theme name at joined seed))))
                 ;; A network's block joins the network it was reached by, or starts one, for
                 ;; each family its doorways belong to.
                 (let ((here ()))
                   (dolist (family (remove-duplicates (remove NIL (mapcar (lambda (c) (kind-network (connector-kind c)))
                                                                          connectors))
                                                      :from-end T))
                     (let ((net (if (and network (eq family (network-family network)))
                                    network
                                    (destructuring-bind (low high) (symbol-value (fifth (assoc family *networks*)))
                                      (let ((new (make-instance 'network :family family
                                                                         :target (+ low (generator-roll (1+ (- high low)))))))
                                        (push new networks)
                                        new)))))
                       (incf (network-pieces net))
                       (when (network-end-p name family) (push :end (network-ends net)))
                       (push (cons family net) here)))
                   (setf network here))
                 (dolist (c (remove-if #'window-connector-p connectors))
                   (push c doors)
                   (let ((other (find-if (lambda (d) (let ((o (door-connector d)))
                                                       (and (facing-p c o)
                                                            (gate-allowed-p name (connector-block o) (connector-kind c)))))
                                         frontier))
                         (network (cdr (assoc (kind-network (connector-kind c)) network))))
                     ;; A doorway that meets another shares its portal.
                     (cond ((and joined (facing-p c joined)) (drop-portal c))
                           (other (drop-portal c) (setf frontier (remove other frontier))
                                  (when network (push :join (network-ends network))))
                           (T (push (make-instance 'open-door :connector c :run run :depth (1+ depth) :network network)
                                    frontier)))))
                 ;; A window never grows the level: it opens only when another meets it face to face.
                 (dolist (c (remove-if-not #'window-connector-p connectors))
                   (push c doors)
                   (let ((other (find-if (lambda (o) (facing-p c o)) windows)))
                     (if other
                         (progn (drop-portal c)
                                (setf windows (remove other windows))
                                (push (cons other c) opened))
                         (push c windows)))))
               ;; Doorways that now open into a block's wall get plugged.
               (dolist (d frontier)
                 (let ((c (door-connector d)))
                   (when (some (lambda (cell) (gethash cell cells)) (outside-cells c))
                     (setf frontier (remove d frontier))
                     (shut d)))))
             (attach-shrines ()
               ;; The town's tame gods: each of its shrine doorways gets its quarter's god's room
               ;; (pantheon.lisp's TOWN-SHRINE), by the room's own south doorway, with no monsters,
               ;; its other doorways shut, and the quarter's zone laid over it; none fits, the
               ;; doorway is shut. Not counted among the wing's rooms.
               (dolist (door (copy-list frontier))
                 (let ((c (door-connector door)))
                   (when (string-equal (connector-kind c) "shrine")
                     (setf frontier (remove door frontier))
                     (let* ((out (ecase (connector-direction c)
                                   (:north (vec 0 0 -1)) (:south (vec 0 0 1)) (:west (vec -1 0 0)) (:east (vec 1 0 0))))
                            (zone (zone-at (v+ (v- (connector-location c) out) (vec 0 1 0))))
                            (name (town-shrine zone)))
                       (multiple-value-bind (at turns)
                           (when name
                             (attach-placement name "connector_south" (connector-location c)
                                               (opposite-direction (connector-direction c))))
                         (cond ((and at (free-p (block-cells name at turns)))
                                (let ((before frontier))
                                  (place name at turns 0 :joined c :spawns NIL)
                                  (decf placed-rooms)
                                  (dolist (d frontier)
                                    (unless (member d before)
                                      (setf frontier (remove d frontier))
                                      (shut d)))
                                  (multiple-value-bind (low high) (block-world-bounds name at turns)
                                    (vector-push-extend (list zone low high) *level-zones*))))
                               (T (shut door)))))))))
             (attach (door names)
               ;; Place the first of NAMES that fits DOOR, by any doorway of its kind.
               (let ((c (door-connector door)))
                 (dolist (name names NIL)
                   (dolist (mine (shuffle (remove-if-not (lambda (m) (string-equal (getf m :kind) (connector-kind c)))
                                                         (getf (find-block name) :connectors))))
                     (multiple-value-bind (at turns)
                         (attach-placement name (getf mine :name) (connector-location c)
                                           (opposite-direction (connector-direction c)))
                       (when (free-p (block-cells name at turns))
                         (setf frontier (remove door frontier))
                         (place name at turns (door-run door) :joined c :network (door-network door)
                                                              :depth (door-depth door))
                         (return-from attach T)))))))
             (fitting (door)
               ;; The blocks with DOOR's kind of doorway, but not one that would start another
               ;; network of a family already full.
               (let ((family (network-family (door-network door))))
                 (remove-if (lambda (n) (some (lambda (f) (and (not (eq f family)) (full-p f))) (block-families n)))
                            (with-doorway (connector-kind (door-connector door))))))
             (ends (door)
               ;; The blocks that may end DOOR's arm: its end blocks, heavier first, then any
               ;; other room with its doorway, for when no end block fits.
               (let* ((family (network-family (door-network door)))
                      (fitting (fitting door)))
                 (append (weighted-order (remove-if-not (lambda (n) (network-end-p n family)) fitting))
                         (weighted-order (remove-if-not (lambda (n) (and (member :room (block-tags n))
                                                                         (not (network-end-p n family))))
                                                        fitting)))))
             (network-choices (door)
               ;; Pieces until the network has its length, ends from then on; before it, an
               ;; end is still tried when no piece fits, ahead of a plug.
               (let* ((network (door-network door))
                      (pieces (weighted-order (remove-if (lambda (n) (network-end-p n (network-family network)))
                                                         (fitting door)))))
                 (if (< (network-pieces network) (network-target network))
                     (append pieces (ends door))
                     (ends door))))
             (allowed (door names)
               ;; Only the blocks that may join DOOR's block through it: an ice gate's rock
               ;; side, and the rock side of a gate brought to it, join only caves; and a
               ;; gate's ice side leads into the ice, not straight to another gate.
               (let* ((c (door-connector door))
                      (from (connector-block c)))
                 (remove-if-not (lambda (n) (and (gate-allowed-p from n (connector-kind c))
                                                 (not (and (member :ice-gate (block-tags from))
                                                           (member :ice-gate (block-tags n))))))
                                names)))
             (try-piece (door)
               ;; The first set piece due (FROM of the rooms are in) that fits DOOR, far enough in.
               (unless (door-network door)
                 (loop for piece in pieces
                       for (label names from placed depth) = piece
                       thereis (and (not placed) (<= (* from rooms) placed-rooms) (<= depth (door-depth door))
                                    (attach door (allowed door names))
                                    (progn (setf (fourth piece) T)
                                           (v:info :hexmaw "Generated level ~d: ~a, ~d blocks in." seed label (door-depth door))
                                           T)))))
             (try (door)
               (if (door-network door)
                   (attach door (network-choices door))
                   (let* ((from-room (= 0 (door-run door)))
                          (corridor (or from-room (< (generator-roll 1.0) (expt *corridor-run* (door-run door)))))
                          (first (weighted-order (if corridor (tagged :corridor :stair) (tagged :room))))
                          ;; A corridor tries both before it ends in a plug. So does an ice
                          ;; doorway, since few blocks have one.
                          (then (when (or (not from-room)
                                          (string-equal (connector-kind (door-connector door)) "ice"))
                                  (weighted-order (if corridor (tagged :room) (tagged :corridor :stair))))))
                     (or (try-piece door)
                         (attach door (allowed door (append first then)))))))
             (corridor-door-p (door)
               ;; True if DOOR leads on from a corridor or stair, so a plug there is a stub.
               (not (room-block-p (connector-block (door-connector door)))))
             (finish (door)
               ;; End DOOR's corridor in a room. Few rooms take a narrow doorway, and a stair has
               ;; to arrive somewhere, so when none fits those take one more corridor piece,
               ;; which is finished in turn. Nothing here starts a network: its arms would be
               ;; plugged.
               (let ((c (door-connector door)))
                 (or (try-piece door)
                     (attach door (allowed door (weighted-order (remove-if #'block-network (tagged :room)))))
                     (when (or (string-equal (connector-kind c) "narrow")
                               (member :stair (block-tags (connector-block c))))
                       (attach door (allowed door (weighted-order (remove-if #'block-network (tagged :corridor)))))))))
             (next-door ()
               ;; A network's doorways come first, so it is finished early.
               (let ((open (remove-if-not #'door-network frontier)))
                 (if open
                     (nth (generator-roll (length open)) open)
                     (nth (generator-roll (length frontier)) frontier)))))
      ;; The set pieces, each (LABEL NAMES FROM PLACED DEPTH): drawn first, so growth knows them.
      (setf pieces (append (when (and altar-chance (< (generator-roll 1.0) altar-chance))
                             (list (list "the altar" (list *altar-block*) 0.25 NIL 3)))
                           (when augury
                             (list (list "an augury shrine" (shuffle *augury-blocks*) 0.55 NIL 5)))
                           (loop for (label names from depth) in pieces
                                 collect (list label (shuffle names) from NIL (or depth *set-piece-depth*)))))
      ;; The start, lined up so its walls fall on the grid. A core keeps its own monsters,
      ;; so the clearance round the arrival is set before it is placed.
      (let* ((start (or core (first (weighted-order (tagged :start))) (error "No block is tagged start.")))
             (low (block-world-bounds start (vec 0 0 0) 0))
             (at (vec (mod (- (vx low)) hexmaw.blueprint:*cell-size*) 0
                      (mod (- (vz low)) hexmaw.blueprint:*cell-size*)))
             (arrival (if core (block-arrival start at 0) (vcopy at))))
        (setf *spawn-clearance* (cons (vcopy arrival) *start-clearance*))
        (place start at 0 0 :spawns (and core T))
        (when core (attach-shrines))
        (v<- *spawn-point* arrival)
        (when *player* (v<- (feet *player*) arrival)))
      ;; Grow, then finish what is open. A corridor that no room fits leaves the level short
      ;; of its rooms, so growth goes on from the rooms' doorways until it has them.
      (let ((attempts *generator-attempts*) (tried ()))
        (loop
          ;; Each corridor still open will end in a room, so it counts as one already.
          (loop while (and frontier (< 0 attempts)
                           (< (+ placed-rooms (count-if #'corridor-door-p frontier)) rooms))
                do (decf attempts)
                   (let ((door (next-door)))
                     (unless (try door)
                       (setf frontier (remove door frontier))
                       (shut door))))
          ;; The room quota doesn't cut a network short: each open arm still gets its end.
          (dolist (d frontier)
            (when (and (member d frontier) (door-network d) (not (member d tried)))
              (push d tried)
              (attach d (ends d))))
          ;; No corridor ends in a plug while a room fits, an ice gate's included: ice on its
          ;; ice side, a cave on its rock side.
          (loop for d = (find-if (lambda (d) (and (corridor-door-p d) (not (door-network d)) (not (member d tried))))
                                 frontier)
                while d
                do (push d tried)
                   (finish d))
          ;; Whatever corridor or arm no room took is plugged now.
          (dolist (d frontier)
            (when (corridor-door-p d)
              (setf frontier (remove d frontier))
              (shut d)))
          (unless (and frontier (< 0 attempts) (< placed-rooms rooms))
            (return))))
      ;; The way off the level, as far from the start as a doorway is still open.
      (when exit
        (setf exit-placed (loop for d in (stable-sort (copy-list frontier) #'> :key #'door-depth)
                                thereis (attach d (allowed d (uiop:ensure-list exit))))))
      ;; A set piece growth never placed goes on a doorway still open, from FROM of the way in.
      (loop for (label names from placed) in pieces
            unless placed
              do (let* ((deepest (reduce #'max frontier :key #'door-depth :initial-value 0))
                        (far (remove-if-not (lambda (d) (<= (* from deepest) (door-depth d) (* 0.9 deepest))) frontier))
                        (done (loop for d in (append (shuffle far) (shuffle (set-difference frontier far)))
                                    thereis (attach d (allowed d names)))))
                   (v:info :hexmaw "Generated level ~d: ~:[no room for ~a~;~a at the end~]." seed done label)))
      (dolist (d frontier) (shut d))
      ;; Windows nothing met are wall; those that met are opened and filled.
      (setf shut (append windows shut))
      (dolist (c shut) (seal-connector container c))
      (loop for (a . b) in opened do (open-window container a b))
      (when opened (v:info :hexmaw "Generated level ~d: ~d window~:p." seed (length opened)))
      ;; Every doorway left open should meet another.
      (dolist (c doors)
        (unless (or (member c shut) (find-if (lambda (o) (facing-p c o)) doors))
          (v:warn :hexmaw "Generated level ~d: ~a opens onto nothing." seed c)))
      (setf *level-networks* (reverse networks)
            *last-wing-rooms* (- placed-rooms (if core 1 0)))
      (v:info :hexmaw "Generated level ~d: ~d rooms, ~d cells~{, a ~(~a~) network of ~d block~:p (target ~d) ending ~{~(~a~)~^, ~}~}."
              seed placed-rooms (hash-table-count cells)
              (loop for n in *level-networks*
                    append (list (network-family n) (network-pieces n) (network-target n) (reverse (network-ends n)))))
      (values seed exit-placed))))

(defun level-map (&optional (stream *standard-output*))
  "Print the generated level's cells, a storey at a time, north up: each cell is the first
letter of its block's name, upper case for rooms, @ for the settlement's town, ~ for a river's blocks, ^ for a high
quarter's, = for a flooded run's, - for a canal's, % for a creek's and * for a frozen river's."
  (let ((keys (loop for k being the hash-keys of *level-cells* collect k)))
    (when keys
      (loop for k from (reduce #'min keys :key #'third) to (reduce #'max keys :key #'third)
            do (format stream "~&storey ~d~%" k)
               (loop for j from (reduce #'min keys :key #'second) to (reduce #'max keys :key #'second)
                     do (loop for i from (reduce #'min keys :key #'first) to (reduce #'max keys :key #'first)
                              for name = (gethash (list i j k) *level-cells*)
                              do (write-char (cond ((null name) #\.)
                                                   ((member :town (block-tags name)) #\@)
                                                   ((eq (block-network name) :river) #\~)
                                                   ((eq (block-network name) :high) #\^)
                                                   ((eq (block-network name) :flooded) #\=)
                                                   ((eq (block-network name) :canal) #\-)
                                                   ((eq (block-network name) :creek) #\%)
                                                   ((eq (block-network name) :frozen) #\*)
                                                   ((member :room (block-tags name)) (char-upcase (char name 0)))
                                                   (T (char-downcase (char name 0))))
                                             stream))
                        (terpri stream))))))

;;; Seams between themes. Two blocks drawn in different themes (blocks.lisp's *THEMES*) meet in their
;;; doorway's reveal, each block's floor and walls stopping halfway through the wall. A sill of grey
;;; slabs across the doorway hides where the floors change; the walls are left as they are.

(defparameter *seam-kinds* '("door" "narrow" "high")
  "The kinds of doorway a seam between themes gets a sill in.")
(defparameter *seam-sill* 0.03 "How far a seam's sill stands over the floor.")
(defparameter *seam-sill-material* "stair" "What a seam's sill is drawn in.")

(defvar *box-mesh* NIL "A box piece's mesh from the kit, the template FRAME-BOX scales.")

(defun box-template ()
  "A plain box's mesh and its half extents, taken from the corridor's first piece."
  (or *box-mesh*
      (setf *box-mesh*
            (let ((piece (find-if (lambda (p) (and (= 0 (or (getf p :cut) 0)) (= 144 (length (vertex-data (getf p :mesh))))))
                                  (getf (find-block "corridor") :pieces))))
              (destructuring-bind (lo hi) (getf piece :bounds)
                (list (getf piece :mesh) (v* (v- hi lo) 0.5)))))))

(defun frame-box (lo hi material)
  "Add a drawn-only box from LO to HI, in world space, in MATERIAL, to the level's batches."
  (destructuring-bind (mesh half) (box-template)
    (let* ((size (v* (v- hi lo) 0.5))
           (stride (vertex-attribute-stride mesh))
           (offset (vertex-attribute-offset 'location mesh))
           (data (copy-seq (vertex-data mesh))))
      (loop for i from offset below (length data) by stride
            do (loop for k below 3
                     do (setf (aref data (+ i k)) (* (aref data (+ i k)) (/ (vaxis size k) (vaxis half k))))))
      (batch-piece (list :mesh (make-instance 'mesh-data :vertex-data data :faces (faces mesh) :vertex-form :triangles
                                                         :vertex-attributes (vertex-attributes mesh))
                         :transform (transform (vlerp lo hi 0.5) (vec 1 1 1) (quat)))
                   (surface-textures material) (vec4 1 1 1 1) #'identity (quat))
      (add-debris-solid lo hi 0))))

(defun drawn-theme (connector)
  "The material pairs the block of CONNECTOR is drawn with: its theme's, or none for an unthemed block."
  (when (themed-block-p (connector-block connector))
    (rest (assoc (connector-theme connector) *themes*))))

(defun lay-seam-sill (c)
  "Lay a sill across doorway C, the wall's whole thickness and the doorway's width."
  (destructuring-bind (w &rest _) (rest (assoc (connector-kind c) hexmaw.blueprint:*connector-kinds* :test #'string-equal))
    (declare (ignore _))
    (let* ((at (connector-location c))
           (across-x (member (connector-direction c) '(:north :south)))
           (hw (/ w 2)) (d 0.52))
      (frame-box (v+ at (if across-x (vec (- hw) -0.05 (- d)) (vec (- d) -0.05 (- hw))))
                 (v+ at (if across-x (vec hw *seam-sill* d) (vec d *seam-sill* hw)))
                 *seam-sill-material*))))

(defun frame-theme-seams ()
  "Lay a sill (LAY-SEAM-SILL) in every doorway two blocks drawn in different themes share. Returns
how many."
  (let ((n 0))
    (loop for (a . rest) on *level-doorways*
          do (dolist (b rest)
               (when (and (member (connector-kind a) *seam-kinds* :test #'string-equal)
                          (joined-p a b)
                          (not (equal (drawn-theme a) (drawn-theme b))))
                 (lay-seam-sill a)
                 (incf n))))
    n))
