(in-package #:hexmaw)

;;; Level blocks: pieces of dungeon in glTF, placed by the level and the generator. Most
;;; are built from text blueprints (data/blueprints/, src/blueprint.lisp); any Blender
;;; export that keeps the conventions works too. Authoring conventions, also in CLAUDE.md:
;;;
;;;  - Metres, +Y up, the block's origin at its centre on the floor. On the grid, a block
;;;    is whole 4 m cells across and whole 5 m storeys tall.
;;;  - Every mesh object is drawn and its bounding box is a solid, unless its name
;;;    starts with "deco_" (drawn, no collision), "plug_" (see below), or "lava_",
;;;    "water_" or "shallows_" (not drawn: a liquid's volume, liquids.lisp), or "groove_"
;;;    (not drawn: a dry pit's volume that lava may fill in play, *GROOVES*). One named
;;;    "wedge_<n>_..." is that box with a vertical corner cut away along the diagonal
;;;    (n: 1 north-east, 2 north-west, 3 south-west, 4 south-east, as the block lies),
;;;    a 45° wall when the box is square; the mesh must be that shape.
;;;  - Empties named "connector_<rest>" mark doorways, on the block's outer face. A
;;;    connector faces out through the face it lies on. <rest> starting with a kind and
;;;    "_" (connector_narrow_north) gives its kind, else it's a door.
;;;  - Meshes named "plug_<rest>" fill the doorway of connector_<rest>. They're left out
;;;    when the block is placed, and SEAL-CONNECTOR puts them in to shut it. "deco_plug_<rest>"
;;;    is a piece of the plug drawn only (a dressed wall's plinth across the doorway).
;;;  - Empties named "spawn_<monster>" place a monster facing the empty's -Z ("spawn_skip30_<monster>":
;;;    with a 30% chance of none), and empties named "torch_<anything>" a torch whose flame
;;;    stands there (ADD-TORCH), empties named "exit_<anything>" a way off the level
;;;    (*LEVEL-EXITS*), and empties named "altar_<anything>" a spellforge altar standing
;;;    there, its maw toward the empty's -Z ("altar_bare_<n>": with no dais; forge-altar.lisp),
;;;    "obelisk_<anything>" the foot of an obelisk chained to the block's altar, and "cache_<anything>" the top of a
;;;    cache room's pedestal (*CACHE-SPOTS*, encounters.lisp), "captive_<anything>" and
;;;    "captor_<anything>" a prison's or camp's captive and its captors (*CAPTIVE-SPOTS*), and
;;;    "banner_[skip<n>_]<who>_<n>" a faction's banner or a tapestry (banner.lisp), "prop_[skip<n>_]<name>_<n>"
;;;    a prop (props.lisp) and "decal_[skip<n>_]<name>_<n>" a decal on the nearest wall (decals.lisp).
;;;  - A material named after a surface in *SURFACES* (wall, floor, ceiling, ...) draws
;;;    that surface's textures; any other material is flat in its base colour. The
;;;    textures come from the game, laid on in world space; a .glb's own aren't read.
;;;  - The scene's extras may give "tags" and a "weight", for the generator.
;;;  - Blender's duplicate suffix (".001") is ignored in every name.
;;;
;;; Blocks turn in quarter turns only, so solids stay axis-aligned boxes.

(defun gltf-mesh-data (mesh)
  "Trial mesh data for each primitive of glTF MESH, in primitive order."
  (org.shirakumo.fraf.trial.gltf::load-mesh mesh))

(defun gltf-node-transform (node)
  "NODE's transform within its file, parents included."
  (org.shirakumo.fraf.trial.gltf::gltf-node-transform* node))

(defun wedge-name-cut (name)
  "The corner a piece named wedge_<n>_... (or deco_wedge_<n>_..., drawn only, or deco_bandgap_wedge_<n>_...,
a band gap on a 45° wall) has cut away (1 to 4), or 0."
  (let* ((name (if (and (< 5 (length name)) (string-equal "deco_" name :end2 5)) (subseq name 5) name))
         (name (if (and (< 8 (length name)) (string-equal "bandgap_" name :end2 8)) (subseq name 8) name)))
    (if (and (< 7 (length name)) (string-equal "wedge_" name :end2 6) (digit-char-p (char name 6)))
        (digit-char-p (char name 6))
        0)))

(defun cresset-piece-index (name)
  "The cresset a piece named deco_cresset<i>_... or deco_chamfer_cresset<i>_... belongs to, or NIL."
  (let ((at (search "cresset" name)))
    (when (and at (prefixp "deco_" name))
      (multiple-value-bind (i end) (parse-integer name :start (+ at 7) :junk-allowed T)
        (and i (< end (length name)) (char= #\_ (char name end)) i)))))

(defvar *room-hangings* NIL
  "While PLACE-BLOCK hangs a block's banners: the names hung in it so far, which a choice passes
over (banner.lisp's BANNER-CHOICE), so a room never shows one tapestry or relief twice.")

(defparameter *band-gap-reach* 2.0
  "How near across a hanging must hang to a band gap (PLACE-BLOCK) for the gap to stay open.")

(defun prefixp (prefix string)
  (and (<= (length prefix) (length string))
       (string-equal prefix string :end2 (length prefix))))

(defun liquid-name-kind (name)
  "The liquid kind a piece named NAME is the volume of, or NIL."
  (cond ((prefixp "lava_" name) :lava)
        ((prefixp "groove_" name) :groove)
        ((prefixp "water_" name) :water)
        ((prefixp "shallows_" name) :shallows)))

(defun base-name (name)
  "NAME without a Blender duplicate's suffix, \".001\"."
  (subseq name 0 (position #\. name)))

;;; Directions and quarter turns. Turning counter-clockwise seen from above takes
;;; north to west to south to east.

(defparameter *directions* '(:north :west :south :east))

(defun snap-direction (position)
  (if (< (abs (vz position)) (abs (vx position)))
      (if (< 0 (vx position)) :east :west)
      (if (< 0 (vz position)) :south :north)))

(defun turn-direction (direction turns)
  (nth (mod (+ (position direction *directions*) turns) 4) *directions*))

(defun opposite-direction (direction)
  (turn-direction direction 2))

(defun turns-between (from to)
  "Quarter turns counter-clockwise that take direction FROM to direction TO."
  (mod (- (position to *directions*) (position from *directions*)) 4))

(defun turn-point (point turns)
  "A new vector: POINT turned TURNS quarter turns counter-clockwise about the Y axis."
  (let ((x (vx point)) (y (vy point)) (z (vz point)))
    (ecase (mod turns 4)
      (0 (vec x y z))
      (1 (vec z y (- x)))
      (2 (vec (- x) y (- z)))
      (3 (vec (- z) y x)))))

(defun rotation-yaw (rotation)
  "Yaw, in the player's convention (0 faces -Z), of the -Z axis turned by ROTATION."
  (let ((forward (q* rotation (vec 0 0 -1))))
    (float (atan (vx forward) (- (vz forward))) 0f0)))

;;; Connector kinds, shared with the blueprint builder.

(defun connector-size (kind)
  "The width and height of a doorway of KIND."
  (let ((spec (or (assoc kind hexmaw.blueprint:*connector-kinds* :test #'string-equal)
                  (error "No connector kind ~s." kind))))
    (values (second spec) (third spec))))

(defun connector-name-kind (rest)
  "The kind a connector named connector_REST has."
  (or (loop for (kind) in hexmaw.blueprint:*connector-kinds*
            when (and (string-not-equal kind "door") (prefixp (format NIL "~a_" kind) rest))
            return (string-downcase kind))
      "door"))

;;; Reading blocks.

(defun primitive-color (primitive)
  (let* ((material (org.shirakumo.fraf.gltf:material primitive))
         (pbr (and material (org.shirakumo.fraf.gltf:pbr material)))
         (c (and pbr (org.shirakumo.fraf.gltf:albedo-factor pbr))))
    (if c
        (vec4 (aref c 0) (aref c 1) (aref c 2) 1)
        (vec4 0.6 0.6 0.6 1))))

(defun primitive-material-name (primitive)
  (let ((material (org.shirakumo.fraf.gltf:material primitive)))
    (and material (org.shirakumo.fraf.gltf:name material))))

(defun primitive-bounds (primitive transform)
  "(MIN MAX) of PRIMITIVE's positions after TRANSFORM, as vectors."
  (let* ((positions (gethash :position (org.shirakumo.fraf.gltf:attributes primitive)))
         (lo (org.shirakumo.fraf.gltf:minimum positions))
         (hi (org.shirakumo.fraf.gltf:maximum positions))
         (min (vec most-positive-single-float most-positive-single-float most-positive-single-float))
         (max (vec most-negative-single-float most-negative-single-float most-negative-single-float)))
    (dolist (x (list (aref lo 0) (aref hi 0)))
      (dolist (y (list (aref lo 1) (aref hi 1)))
        (dolist (z (list (aref lo 2) (aref hi 2)))
          (let ((p (t*p transform (vec x y z))))
            (setf min (vmin min p) max (vmax max p))))))
    (list min max)))

(defun face-direction (position low high)
  "The direction out of the face of the box LOW HIGH that POSITION lies on, or nearest."
  (let ((faces (list (cons (abs (- (vz position) (vz low))) :north)
                     (cons (abs (- (vz position) (vz high))) :south)
                     (cons (abs (- (vx position) (vx low))) :west)
                     (cons (abs (- (vx position) (vx high))) :east))))
    (cdr (first (sort faces #'< :key #'car)))))

(defun conditions-from-name (string)
  "The conditions an empty's name gives, as CONDITIONS-NAME (blueprint.lisp) writes them:
\"thriving+sacked50\" is ((\"thriving\" 100) (\"sacked\" 50)), \"all\" NIL."
  (unless (string-equal string "all")
    (loop for part in (uiop:split-string string :separator "+")
          collect (let ((digits (position-if #'digit-char-p part)))
                    (if digits
                        (list (subseq part 0 digits) (parse-integer part :start digits))
                        (list part 100))))))

(defun spawn-name-parts (rest)
  "The monster, the percent chance of no monster and the settlement conditions it is limited
to, in what follows an empty's \"spawn_\": \"any\", \"skip30_any\" or \"when-sacked_skip30_any\"."
  (let ((conditions NIL))
    (when (prefixp "when-" rest)
      (let ((end (position #\_ rest)))
        (setf conditions (conditions-from-name (subseq rest 5 end))
              rest (subseq rest (1+ end)))))
    (if (prefixp "skip" rest)
        (let ((end (position #\_ rest)))
          (values (subseq rest (1+ end)) (parse-integer rest :start 4 :end end) conditions))
        (values rest 0 conditions))))

(defun read-block (path)
  "Read the block at PATH into a plist of :PIECES, :CONNECTORS, :SPAWNS, :TORCHES, :PICKUPS
(each :TIER and :POSITION), :EXITS, :ARRIVALS and :ALTARS (points), :NPCS (each :ROLE
:CONDITIONS :POSITION and :YAW), :ZONES (each :NAME and :BOUNDS), :LIQUIDS (each :KIND and
:BOUNDS), :BOUNDS (min and max corners of its pieces), :TAGS and :WEIGHT. A connector is a plist
of :NAME :KIND :POSITION :DIRECTION :STOREY and :PLUGS, the pieces that shut it."
  (let ((pieces ()) (plugs ()) (connectors ()) (spawns ()) (torches ()) (pickups ()) (exits ()) (altars ()) (obelisks ()) (phantoms ()) (caches ()) (captives ()) (captors ()) (banners ()) (props ()) (decals ()) (liquids ()) (tags ()) (weight 1.0)
        (arrivals ()) (npcs ()) (scatter NIL) (looks ()) (zone-corners ()) (falls-corners ()) (glass-corners ()) (band-gaps ()) (cresset-pieces ()) (cressets ())
        (low (vec most-positive-single-float most-positive-single-float most-positive-single-float))
        (high (vec most-negative-single-float most-negative-single-float most-negative-single-float)))
    (org.shirakumo.fraf.gltf:with-gltf (gltf path)
      (loop for node across (org.shirakumo.fraf.gltf:nodes gltf)
            for name = (base-name (or (org.shirakumo.fraf.gltf:name node) ""))
            for transform = (gltf-node-transform node)
            for mesh = (org.shirakumo.fraf.gltf:mesh node)
            do (cond (mesh
                      (loop for primitive across (org.shirakumo.fraf.gltf:primitives mesh)
                            for data in (gltf-mesh-data mesh)
                            for bounds = (primitive-bounds primitive transform)
                            for piece = (list :name name
                                              :mesh data
                                              :vertex-array (make-vertex-array data NIL)
                                              :color (primitive-color primitive)
                                              :material (primitive-material-name primitive)
                                              :transform transform
                                              :bounds bounds
                                              :solid (not (or (prefixp "deco_" name) (liquid-name-kind name)))
                                              :cut (wedge-name-cut name))
                            do (setf low (vmin low (first bounds)) high (vmax high (second bounds)))
                               (cond ((prefixp "plug_" name)
                                      (push (cons (subseq name (length "plug_")) piece) plugs))
                                     ;; A wedge of a plug, wedge_<n>_plug_<rest> (a sealed river's teeth).
                                     ((and (plusp (wedge-name-cut name)) (prefixp "plug_" (subseq name 8)))
                                      (push (cons (subseq name (length "wedge_1_plug_")) piece) plugs))
                                     ;; A plug's trim, drawn only (a plinth).
                                     ((prefixp "deco_plug_" name)
                                      (push (cons (subseq name (length "deco_plug_")) piece) plugs))
                                     ;; Band a tall hanging stands in front of, put back where it is left out.
                                     ((prefixp "deco_bandgap_" name)
                                      (push piece band-gaps))
                                     ;; A cresset's corbel, deco_[chamfer_]cresset<i>_...: left out with its bowl.
                                     ((cresset-piece-index name)
                                      (push (cons (cresset-piece-index name) piece) cresset-pieces))
                                     ;; An invisible platform's mesh is only its box: never drawn, solid
                                     ;; unless it is a false one (phantoms.lisp).
                                     ((prefixp "phantom" name)
                                      (push (list :bounds bounds :false (prefixp "phantom-false" name)) phantoms))
                                     ;; A liquid's mesh is only its volume; LIQUID-SURFACE draws it.
                                     ((liquid-name-kind name)
                                      (push (list :kind (liquid-name-kind name) :bounds bounds) liquids))
                                     (T
                                      (push piece pieces)))))
                     ((prefixp "connector_" name)
                      (let ((rest (subseq name (length "connector_"))))
                        (push (list :name name :rest rest :kind (connector-name-kind rest)
                                    :position (vcopy (tlocation transform)))
                              connectors)))
                     ((prefixp "spawn_" name)
                      (multiple-value-bind (kind skip conditions) (spawn-name-parts (subseq name (length "spawn_")))
                        (push (list :kind kind :skip skip :conditions conditions
                                    :position (vcopy (tlocation transform))
                                    :yaw (rotation-yaw (trotation transform)))
                              spawns)))
                     ;; torch_[skip<n>_]<n>
                     ((prefixp "torch_" name)
                      (let ((rest (subseq name (length "torch_"))))
                        (push (list (vcopy (tlocation transform))
                                    (or (and (prefixp "skip" rest) (parse-integer rest :start 4 :junk-allowed T)) 0))
                              torches)))
                     ;; cresset_[skip<n>_]<i>: where cresset I's bowl stands and its skip.
                     ((prefixp "cresset_" name)
                      (let* ((rest (subseq name (length "cresset_")))
                             (skip (and (prefixp "skip" rest) (parse-integer rest :start 4 :junk-allowed T)))
                             (rest (if skip (subseq rest (1+ (position #\_ rest))) rest)))
                        (push (list (parse-integer rest :junk-allowed T) (vcopy (tlocation transform)) (or skip 0))
                              cressets)))
                     ((prefixp "pickup_" name)
                      (push (list :tier (cond ((prefixp "pickup_reward" name) :reward)
                                              ((prefixp "pickup_treasure" name) :treasure)
                                              (T :floor))
                                  :position (vcopy (tlocation transform)))
                            pickups))
                     ((prefixp "exit_" name)
                      (push (vcopy (tlocation transform)) exits))
                     ((prefixp "altar_" name)
                      (push (list :position (vcopy (tlocation transform))
                                  :yaw (rotation-yaw (trotation transform))
                                  :bare (prefixp "altar_bare_" name))
                            altars))
                     ((prefixp "cache_" name)
                      (push (vcopy (tlocation transform)) caches))
                     ((prefixp "obelisk_" name)
                      (push (vcopy (tlocation transform)) obelisks))
                     ((prefixp "banner_" name)
                      ;; banner_[skip<n>_]<who>_<n>
                      (let* ((rest (subseq name (length "banner_")))
                             (skip (and (prefixp "skip" rest) (parse-integer rest :start 4 :junk-allowed T)))
                             (rest (if skip (subseq rest (1+ (position #\_ rest))) rest)))
                        (push (list (subseq rest 0 (position #\_ rest :from-end T)) (vcopy (tlocation transform)) (or skip 0))
                              banners)))
                     ((or (prefixp "prop_" name) (prefixp "decal_" name))
                      ;; prop_[skip<n>_]<name>_<n>, decal_[skip<n>_]<name>_<n>
                      (let* ((decal (prefixp "decal_" name))
                             (rest (subseq name (length (if decal "decal_" "prop_"))))
                             (skip (and (prefixp "skip" rest) (parse-integer rest :start 4 :junk-allowed T)))
                             (rest (if skip (subseq rest (1+ (position #\_ rest))) rest))
                             (entry (list (subseq rest 0 (position #\_ rest :from-end T)) (vcopy (tlocation transform)) (or skip 0))))
                        (if decal (push entry decals) (push entry props))))
                     ((prefixp "captive_" name)
                      (push (vcopy (tlocation transform)) captives))
                     ((prefixp "captor_" name)
                      (push (vcopy (tlocation transform)) captors))
                     ((prefixp "arrive_" name)
                      (push (vcopy (tlocation transform)) arrivals))
                     ((prefixp "npc_" name)
                      ;; npc_<conditions>_<role>: the role may have dashes, not underscores.
                      (let* ((rest (subseq name (length "npc_")))
                             (end (position #\_ rest)))
                        (push (list :role (subseq rest (1+ end))
                                    :conditions (conditions-from-name (subseq rest 0 end))
                                    :position (vcopy (tlocation transform))
                                    :yaw (rotation-yaw (trotation transform)))
                              npcs)))
                     ((prefixp "falls_" name)
                      ;; falls_<n>_lo and _hi, the corners of the box a waterfall pours through.
                      (let ((parts (uiop:split-string name :separator "_")))
                        (push (list (second parts) (third parts) (vcopy (tlocation transform))) falls-corners)))
                     ((prefixp "glass_" name)
                      ;; glass_<n>_<design>_lo and _hi, the corners of a window's pane (glass.lisp).
                      (let ((parts (uiop:split-string name :separator "_")))
                        (push (list (second parts) (third parts) (fourth parts) (vcopy (tlocation transform)))
                              glass-corners)))
                     ((prefixp "zone_" name)
                      ;; zone_<name>_<n>_lo and _hi, the corners of one box of the zone.
                      (let* ((parts (uiop:split-string name :separator "_")))
                        (push (list (second parts) (third parts) (fourth parts) (vcopy (tlocation transform)))
                              zone-corners)))))
      (let* ((scenes (org.shirakumo.fraf.gltf:scenes gltf))
             (extras (and (plusp (length scenes)) (org.shirakumo.fraf.gltf:extras (aref scenes 0)))))
        (when (hash-table-p extras)
          (setf tags (map 'list (lambda (tag) (intern (string-upcase tag) :keyword)) (gethash "tags" extras #()))
                weight (float (gethash "weight" extras 1.0) 0f0)
                scatter (gethash "scatter" extras)
                looks (map 'list (lambda (look)
                                   (let ((parts (coerce look 'list)))
                                     (cons (first parts) (loop for (from to) on (rest parts) by #'cddr collect (cons from to)))))
                           (gethash "looks" extras #()))))))
    (setf connectors
          (loop for c in connectors
                for position = (getf c :position)
                collect (list* :direction (face-direction position low high)
                               :storey (round (vy position) hexmaw.blueprint:*storey-height*)
                               :plugs (loop for (rest . piece) in plugs
                                            when (string-equal rest (getf c :rest)) collect piece)
                               c)))
    (loop for (rest) in plugs
          unless (find rest connectors :key (lambda (c) (getf c :rest)) :test #'string-equal)
          do (v:warn :hexmaw "~a: plug_~a has no connector_~:*~a." (file-namestring path) rest))
    (list :pieces (nreverse pieces) :connectors (nreverse connectors) :spawns (nreverse spawns)
          :torches (nreverse torches) :pickups (nreverse pickups) :exits (nreverse exits)
          :altars (nreverse altars) :obelisks (nreverse obelisks) :phantoms (nreverse phantoms) :caches (nreverse caches)
          :captives (nreverse captives) :captors (nreverse captors) :banners (nreverse banners) :props (nreverse props) :decals (nreverse decals) :liquids (nreverse liquids)
          :arrivals (nreverse arrivals) :npcs (nreverse npcs) :band-gaps (nreverse band-gaps) :cressets (nreverse cressets) :cresset-pieces (nreverse cresset-pieces)
          :falls (loop for (n corner lo) in falls-corners
                       when (string= corner "lo")
                         collect (list lo (third (find-if (lambda (c) (and (string= (first c) n) (string= (second c) "hi")))
                                                          falls-corners))))
          :panes (sort (loop for (n design corner lo) in glass-corners
                             when (string= corner "lo")
                               collect (list :n (parse-integer n) :design design
                                             :bounds (list lo (fourth (find-if (lambda (c) (and (string= (first c) n)
                                                                                                   (string= (third c) "hi")))
                                                                                  glass-corners)))))
                       #'< :key (lambda (p) (getf p :n)))
          :zones (loop for (zone n corner lo) in zone-corners
                       when (string= corner "lo")
                         collect (let ((hi (fourth (find-if (lambda (c) (and (string= (first c) zone) (string= (second c) n)
                                                                              (string= (third c) "hi")))
                                                             zone-corners))))
                                   (list :name zone :bounds (list lo hi))))
          :bounds (list low high) :tags tags :weight weight :scatter scatter :looks looks)))

(defvar *blocks* (make-hash-table :test 'equal)
  "Read blocks by file name: (file-date . definition).")

(defun block-path (name)
  (data-path (format NIL "blocks/~(~a~).glb" name)))

(defvar *block-memo* NIL
  "While a level is built (BUILD-LEVEL), a table of the definitions FIND-BLOCK has given, by
name. The generator asks for every block's tags and weight thousands of times a level, and
each FIND-BLOCK looks at the files: half a millisecond.")

(defun find-block (name)
  "The definition of block NAME (data/blocks/<name>.glb), re-read when the file changes.
A block with a blueprint is built from it first if the blueprint is newer."
  (let ((key (and *block-memo* (string-downcase (string name)))))
    (or (and key (gethash key *block-memo*))
        (let ((def (progn
                     (hexmaw.blueprint:ensure-block name)
                     (let* ((path (block-path name))
                            (date (file-write-date path))
                            (cached (gethash (namestring path) *blocks*)))
                       (if (and cached (eql date (car cached)))
                           (cdr cached)
                           (cdr (setf (gethash (namestring path) *blocks*) (cons date (read-block path)))))))))
          (when key (setf (gethash key *block-memo*) def))
          def))))

;;; Where a block goes, before placing it.

(defun block-world-bounds (name at turns)
  "The min and max corners of block NAME placed at AT, turned TURNS quarter turns."
  (destructuring-bind (lo hi) (getf (find-block name) :bounds)
    (let ((a (nv+ (turn-point lo turns) at)) (b (nv+ (turn-point hi turns) at)))
      (values (vmin a b) (vmax a b)))))

(defun block-cells (name at turns)
  "The grid cells (i j k) that block NAME fills placed at AT, turned TURNS: cell i j
spans x 4i..4i+4 and z 4j..4j+4, storey k from 5k - 0.5."
  (multiple-value-bind (low high) (block-world-bounds name at turns)
    (let ((size hexmaw.blueprint:*cell-size*)
          (storey hexmaw.blueprint:*storey-height*))
      (loop for i from (round (vx low) size) below (round (vx high) size)
            nconc (loop for j from (round (vz low) size) below (round (vz high) size)
                        nconc (loop for k from (round (+ (vy low) 0.5) storey)
                                      below (ceiling (- (+ (vy high) 0.5) 1e-3) storey)
                                    collect (list i j k)))))))

(defun attach-placement (name connector at facing)
  "Where block NAME goes so its connector named CONNECTOR sits at AT, facing FACING:
its origin and its quarter turns."
  (let* ((def (find-block name))
         (c (or (find connector (getf def :connectors) :key (lambda (c) (getf c :name)) :test #'string-equal)
                (error "Block ~a has no connector ~s; it has ~{~a~^, ~}." name connector
                       (mapcar (lambda (c) (getf c :name)) (getf def :connectors)))))
         (turns (turns-between (getf c :direction) facing)))
    (values (v- at (turn-point (getf c :position) turns)) turns)))

;;; Placing blocks.

(define-shader-entity block-piece (greybox) ()
  (:documentation "A mesh from a block, drawn like the greybox geometry."))

(defclass connector ()
  ((name :initarg :name :reader connector-name)
   (location :initarg :location :reader connector-location :documentation "On the doorway's floor, in world space.")
   (direction :initarg :direction :reader connector-direction :documentation "The way it opens, out of the block.")
   (kind :initarg :kind :reader connector-kind)
   (storey :initarg :storey :reader connector-storey :documentation "The block's storey it is on.")
   (block-name :initarg :block-name :reader connector-block)
   (plug :initarg :plug :initform NIL :reader connector-plug
         :documentation "A function of a container that enters the plug, or NIL.")
   (portal :initarg :portal :initform NIL :reader connector-portal
           :documentation "The portal in its doorway, which sealing it removes.")
   (strata :initarg :strata :initform NIL :reader connector-strata
           :documentation "True if its block's rock is banded, for a cave block attached here to take."))
  (:documentation "A placed block's doorway, as PLACE-BLOCK returns them."))

(defmethod print-object ((c connector) stream)
  (print-unreadable-object (c stream :type T)
    (format stream "~a ~a ~(~a~)" (connector-block c) (connector-name c) (connector-direction c))))

(defvar *level-doorways* ()
  "Every doorway of the blocks placed in the level, plugged or not. BUILD-LEVEL empties it,
and CHECK-REACHABLE walks to each.")

;;; Batching. Every entity costs about 20 GL calls a frame whatever its size, and a
;;; jagged block is dozens of boxes, so while a level is built (WITH-BLOCK-BATCHES) the
;;; pieces don't become entities: their triangles are gathered in world space, one batch
;;; per look (textures and colour), and each batch is drawn as one BLOCK-PIECE. The
;;; greybox shader works in world space, so nothing shows the difference.

(defvar *block-batches* NIL
  "While a level is built, the batches ENTER-PIECE adds to: (textures colour) -> a list
of (vertex-data faces), newest first. NIL enters each piece on its own.")

(defmacro with-block-batches ((container) &body body)
  "Run BODY with the block pieces it places batched, then enter the batches into CONTAINER."
  `(let ((*block-batches* (make-hash-table :test 'equal)))
     (multiple-value-prog1 (progn ,@body)
       (flush-block-batches ,container))))

(defun batch-piece (piece textures color world rotation)
  "Add PIECE's triangles, placed by WORLD and turned by ROTATION, to their batch."
  (let* ((tf (getf piece :transform))
         (mesh (getf piece :mesh))
         (placed (transform (funcall world (tlocation tf)) (vcopy (tscaling tf)) (q* rotation (trotation tf))))
         (attributes (vertex-attributes mesh))
         (stride (vertex-attribute-stride mesh))
         (location (vertex-attribute-offset 'location mesh))
         (normal (and (member 'normal attributes) (vertex-attribute-offset 'normal mesh)))
         (data (copy-seq (vertex-data mesh)))
         (point (vec3)))
    (loop for i from 0 below (length data) by stride
          do (flet ((turn (offset place)
                      (setf (vx point) (aref data (+ i offset))
                            (vy point) (aref data (+ i offset 1))
                            (vz point) (aref data (+ i offset 2)))
                      (let ((p (if place (t*p placed point) (q* (trotation placed) point))))
                        (setf (aref data (+ i offset)) (vx p)
                              (aref data (+ i offset 1)) (vy p)
                              (aref data (+ i offset 2)) (vz p)))))
               (turn location T)
               (when normal (turn normal NIL))))
    (push (list data (faces mesh) attributes)
          (gethash (list textures (list (vx color) (vy color) (vz color) (vw color))) *block-batches*))))

(defun flush-block-batches (container)
  "Enter each batch of *BLOCK-BATCHES* into CONTAINER as one BLOCK-PIECE, and empty it."
  (maphash (lambda (key parts)
             (destructuring-bind (textures (r g b a)) key
               (let* ((parts (reverse parts))
                      (attributes (third (first parts)))
                      (stride (loop for a in attributes sum (vertex-attribute-size a)))
                      (data (make-array (reduce #'+ parts :key (lambda (p) (length (first p))))
                                        :element-type 'single-float))
                      (faces (make-array (reduce #'+ parts :key (lambda (p) (length (second p))))
                                         :element-type '(unsigned-byte 32)))
                      (d 0) (f 0))
                 (loop for (part-data part-faces) in parts
                       for base = (floor d stride)
                       do (replace data part-data :start1 d)
                          (loop for index across part-faces
                                do (setf (aref faces f) (+ base index)) (incf f))
                          (incf d (length part-data)))
                 (enter (make-instance 'block-piece
                                       :vertex-array (make-vertex-array
                                                      (make-instance 'mesh-data :vertex-data data :faces faces
                                                                                :vertex-form :triangles
                                                                                :vertex-attributes attributes)
                                                      NIL)
                                       :color (vec4 r g b a)
                                       :face-textures textures)
                        container))))
           *block-batches*)
  (clrhash *block-batches*))

(defparameter *relief-chance* 45
  "Percent of a blueprint's `relief` walls that show a relief on a generated level; the rest are
plain wall. Elsewhere (the gallery, the debug level) every one does.")
(defparameter *reliefs* '("relief-skull" "relief-mural" "relief-eye")
  "The reliefs a `relief` wall may show, each as likely: those standing on a room's plinth.")

(defun point-roll (point salt)
  "A number from 0 to 99 for POINT, the same every build: a hash of where it is, so a seed's level
keeps its look and no random state is drawn. SALT gives another roll for the same point."
  ;; Its own hash, not SXHASH, which may change between SBCL's versions and so builds.
  (mod (logxor (* 73856093 (round (* 4 (vx point))))
               (* 19349663 (round (* 4 (vy point))))
               (* 83492791 (+ salt (round (* 4 (vz point))))))
       100))

(defparameter *strata-chance* 50
  "Percent of cave systems whose rock is the banded `rock-strata` (PLACE-BLOCK's STRATA).")

(defvar *block-strata* NIL
  "True while PLACE-BLOCK enters a block whose rock is banded: PIECE-MATERIAL reads it.")

(defun block-has-rock-p (name)
  "True if block NAME draws any of itself in rock, so its rock choice means something to the next."
  (some (lambda (piece) (string-equal (getf piece :material) "rock")) (getf (find-block name) :pieces)))

(defvar *block-look* NIL
  "While PLACE-BLOCK enters a block: the (FROM . TO) materials of the look it rolled, or NIL.")

(defun block-look (def at)
  "The look block DEF is placed in at AT: one of its blueprint's `look`s or none, evenly, rolled from
where it stands, so a seed keeps it. Its (FROM . TO) material pairs, or NIL."
  (let ((looks (getf def :looks)))
    (when looks
      ;; Not POINT-ROLL: its low bits are the same for every block on the 4 m grid.
      (rest (nth (mod (hexmaw.blueprint::cell-hash (round (vx at)) (round (vz at)) (+ 13 (round (vy at))))
                      (1+ (length looks)))
                 (cons NIL looks))))))

(defun look-design (design)
  "The glass design a pane of DESIGN shows in its block's look (*BLOCK-LOOK*): a look's pair may name
a design as well as a material, so `look storm lancet-flame lancet-storm` hangs the storm lancet where
the flame's would be."
  (or (cdr (assoc design *block-look* :test #'string-equal)) design))

(defun piece-material (piece world)
  "The material PIECE is drawn in: its own, or what its block's look (*BLOCK-LOOK*) draws for it; but a
`relief` wall's is rolled from where it is placed, a relief (*RELIEFS*) or, on a generated level, plain
wall more than half the time; and its rock is banded rock (`rock-strata`) while *BLOCK-STRATA* is true."
  (let ((material (let ((m (getf piece :material)))
                    (or (cdr (assoc m *block-look* :test #'string-equal)) m))))
    (when (and *block-strata* (string-equal material "rock"))
      (setf material "rock-strata"))
    (if (string-equal material "relief")
        (let ((at (funcall world (tlocation (getf piece :transform)))))
          (if (and (eq *level* :generated) (<= *relief-chance* (point-roll at 0)))
              "wall"
              (nth (mod (point-roll at 7) (length *reliefs*)) *reliefs*)))
        material)))

(defun vaxis (v axis)
  "V's coordinate on AXIS, 0 to 2 for x, y and z."
  (ecase axis (0 (vx v)) (1 (vy v)) (2 (vz v))))

(defun (setf vaxis) (value v axis)
  (ecase axis (0 (setf (vx v) value)) (1 (setf (vy v) value)) (2 (setf (vz v) value))))

(defun lip-depth-at (key)
  "How far a doorway's lip piece anchored at KEY (a world point, its wall-thickness axis set to 0)
stands out: one of HEXMAW.BLUEPRINT::*LIP-DEPTH-LEVELS* steps from the least to the most depth."
  (destructuring-bind (lo hi) hexmaw.blueprint::*lip-depth*
    (let ((levels hexmaw.blueprint::*lip-depth-levels*))
      (+ lo (* (- hi lo) (/ (mod (point-roll key 11) levels) (max 1 (1- levels))))))))

(defun sized-lip-piece (piece world rotation)
  "PIECE, a doorway's lip piece (deco_lip_<free>_<along>_...: the way it stands out and the axis its
doorway runs along, in the block's frame), cut to a depth rolled from where it stands in the world,
its wall-thickness axis left out. Two blocks joined in a doorway lay their lips' pieces on the same
spots either side of the join, so they get the same depths: rolled in each blueprint, the two met
in a step all down the join. Its :MESH changes, for its batch, and its :BOUNDS, for debris."
  (let* ((name (getf piece :name))
         (free (subseq name 9 11)) (along (subseq name 12 13))
         (axis (position (char free 1) "xyz"))
         (sign (if (char-equal (char free 0) #\p) 1 -1))
         (tf (getf piece :transform))
         (centre (tlocation tf))
         (lo (first (getf piece :bounds))) (hi (second (getf piece :bounds)))
         (half (/ (- (vaxis hi axis) (vaxis lo axis)) 2))
         ;; The anchored face's middle in the block, then in the world.
         (anchor (let ((p (vcopy centre))) (setf (vaxis p axis) (- (vaxis centre axis) (* sign half))) p))
         (world-anchor (funcall world anchor))
         (along-world (q* rotation (if (string-equal along "x") (vec 1 0 0) (vec 0 0 1))))
         (key (if (< 0.5 (abs (vx along-world)))
                  (vec (vx world-anchor) (vy world-anchor) 0)
                  (vec 0 (vy world-anchor) (vz world-anchor))))
         ;; The piece reaches 1 cm into its wall, behind its anchored face.
         (free-at (+ (- (* sign half)) (* sign (+ 0.01 (lip-depth-at key)))))
         (mesh (getf piece :mesh))
         (stride (vertex-attribute-stride mesh))
         (offset (+ (vertex-attribute-offset 'location mesh) axis))
         (data (copy-seq (vertex-data mesh))))
    (loop for i from offset below (length data) by stride
          when (< 1e-4 (* sign (aref data i)))
            do (setf (aref data i) free-at))
    (let ((lo (vcopy lo)) (hi (vcopy hi)))
      (if (plusp sign)
          (setf (vaxis hi axis) (+ (vaxis centre axis) free-at))
          (setf (vaxis lo axis) (+ (vaxis centre axis) free-at)))
      (list* :mesh (make-instance 'mesh-data :vertex-data data :faces (faces mesh) :vertex-form :triangles
                                             :vertex-attributes (vertex-attributes mesh))
             :bounds (list lo hi)
             piece))))

(defvar *reliefs-shown* 0 "Reliefs the level built shows (CLEAR-LEVEL resets it), for its report.")

(defun enter-piece (piece container world rotation)
  "Enter PIECE of a block, its points placed by WORLD and turned by ROTATION, into
CONTAINER (or its batch, while a level is built), and add its solid to *SOLIDS*."
  (let* ((tf (getf piece :transform))
         (sized (when (prefixp "deco_lip_" (getf piece :name)) (sized-lip-piece piece world rotation)))
         (material (piece-material piece world))
         (textures (surface-textures material))
         (color (if textures (vec4 1 1 1 1) (getf piece :color)))
         (cut (or (getf piece :cut) 0)))
    (when (and (string-equal (getf piece :material) "relief") (string/= material "wall"))
      (incf *reliefs-shown*))
    ;; Its twin on the automap, in the block being placed (automap.lisp). Never batched:
    ;; the map shows a block's pieces only once it's revealed.
    (add-map-piece container (getf piece :vertex-array)
                   (funcall world (tlocation tf)) (q* rotation (trotation tf)) (vcopy (tscaling tf))
                   (funcall world (first (getf piece :bounds))) (funcall world (second (getf piece :bounds)))
                   :surface material :color (getf piece :color)
                   :cut (if (= 0 cut) 0 (turn-cut cut (q* rotation (trotation tf)))))
    ;; A block read before batching existed (*BLOCKS* outlives reloads) has no :MESH.
    (if (and *block-batches* (getf piece :mesh))
        (batch-piece (or sized piece) textures color world rotation)
        (enter (make-instance 'block-piece :vertex-array (getf piece :vertex-array)
                                           :color color
                                           :face-textures textures
                                           :location (funcall world (tlocation tf))
                                           :orientation (q* rotation (trotation tf))
                                           :scaling (vcopy (tscaling tf)))
               container))
    ;; Drawn only: no collision, but debris (blood, shards, sparks, grit) meets it (gore.lisp).
    (unless (or (getf piece :solid) (prefixp "deco_chamfer_" (getf piece :name)))
      (destructuring-bind (lo hi) (getf (or sized piece) :bounds)
        (let ((a (funcall world lo)) (b (funcall world hi)))
          (add-debris-solid (vmin a b) (vmax a b)
                            (if (= 0 cut) 0 (turn-cut cut (q* rotation (trotation tf))))))))
    (when (getf piece :solid)
      (destructuring-bind (lo hi) (getf piece :bounds)
        (let* ((a (funcall world lo)) (b (funcall world hi))
               (min (vmin a b)) (max (vmax a b))
               (cut (or (getf piece :cut) 0)))
          (vector-push-extend (make-solid (vx min) (vy min) (vz min) (vx max) (vy max) (vz max)
                                          (if (= 0 cut) 0 (turn-cut cut (q* rotation (trotation tf))))
                                          (surface-footing material)
                                          (surface-strike material))
                              *solids*))))))

(defun turn-cut (cut rotation)
  "Wedge corner CUT (1 to 4) as it lies once turned by ROTATION, a quarter turn about Y."
  (multiple-value-bind (east south) (case cut (1 (values 1 -1)) (2 (values -1 -1)) (3 (values -1 1)) (4 (values 1 1)))
    (let ((d (q* rotation (vec east 0 south))))
      (corner-cut (< 0 (vx d)) (< 0 (vz d))))))

(defparameter *spawn-pool* '(("imp" 3) ("acolyte" 1) ("knight" 1) ("harpy" 1) ("necromancer" 1) ("ogre" 1)
                             ("gale-wraith" 1) ("riftwalker" 1) ("rime-hag" 1)
                             ("arc-votary" 1))
  "What a block's spawn_any picks from, each monster with its weight. A level of the run sets
its own (*RUN-LEVELS*' :POOL). On a generated level it limits named spawns too: a choice keeps
only the monsters in it, and a block with a named spawn it has none of isn't used
(BLOCK-FITS-POOL-P).")

(defparameter *spawn-skip-scale* 1.0
  "Scales a spawn's chance of no monster on a generated level; a level of the run sets its own.")

(defparameter *elite-chance* 0.0
  "A generated level's chance that a spawn is an elite (elite.lisp); a level of the run sets its own.")

(defvar *elite-random* (make-random-state T)
  "Draws which spawns are elites. The generator binds it to a state seeded with the level's, apart
from its own, so elites leave the layout as it was.")

(defvar *spawn-clearance* NIL
  "(point . metres) while a level is generated: no block spawns a monster that close to
the point, the player's start.")

(defvar *spawn-override* NIL
  "When non-NIL, the monster every block spawn places instead of its own, to try a block
with one kind only.")

(defvar *block-random* (make-random-state T)
  "Picks among a spawn's choices. The generator binds it to its own, seeded, state.")

(defvar *pickup-spots* (make-array 0 :adjustable T :fill-pointer T)
  "Where the placed blocks allow a pickup (PLACE-PICKUPS, pickups.lisp), each a plist of :TIER,
:POSITION and :BLOCK, its MAP-BLOCK. BUILD-LEVEL empties it.")

(defvar *level-exits* (make-array 0 :adjustable T :fill-pointer T)
  "The ways off the level: each a cons of the point on its floor where the player leaves and
its block's MAP-BLOCK. BUILD-LEVEL empties it.")

(defvar *level-zones* (make-array 0 :adjustable T :fill-pointer T)
  "The placed blocks' zones (a blueprint's zone action): each a list of its name, as a
keyword, and the low and high corners of one of its boxes. BUILD-LEVEL empties it.")

(defun condition-excluded-p (conditions)
  "True if a spawn or townsperson limited to CONDITIONS (settlement condition names, each with
a percent chance) stays out under the settlement's condition (settlement.lisp). With no
settlement (the gallery, a checked block) everything is placed. The roll is made either way,
so a seed builds the same level whatever the condition."
  (and conditions
       (let ((roll (random 100 *block-random*))
             (now (settlement-condition-name)))
         (and now
              (let ((entry (assoc now conditions :test #'string-equal)))
                (or (null entry) (<= (second entry) roll)))))))

(defvar *grooves* (make-array 0 :adjustable T :fill-pointer T)
  "Dry pits lava may fill in play, each a solid's box from the pit's floor to the surface the lava
would have (a blueprint's groove; turn.lisp fills an arena's). BUILD-LEVEL empties it.")

(defvar *cache-spots* (make-array 0 :adjustable T :fill-pointer T)
  "The cache rooms' pedestals (encounters.lisp), placement order: each (POINT MAP-BLOCK TAGS), the
point on top of the pedestal. BUILD-LEVEL empties it.")

(defvar *captive-spots* (make-array 0 :adjustable T :fill-pointer T)
  "The prisons' and camps' captives (encounters.lisp), placement order: each (POINT CAPTORS MAP-BLOCK
TAGS), the captive's place and its captors' places. BUILD-LEVEL empties it.")

(defvar *level-altars* (make-array 0 :adjustable T :fill-pointer T)
  "The spellforge's altars (forge-altar.lisp): each its rune bed's middle, on top of it. BUILD-LEVEL empties it.")

(defun pooled-kind-p (kind)
  "True if KIND, a spawn's kind, is one of *SPAWN-POOL*'s."
  (find kind *spawn-pool* :key #'first :test #'string-equal))

(defun native-kind-p (kind)
  "True if KIND, one choice of a named spawn, is marked \"!kind\": placed even on a level whose
pool hasn't the kind, the block being its home (the ice caves' rime hags, hag.lisp)."
  (and (< 1 (length kind)) (char= #\! (char kind 0))))

(defun spawn-kind-name (kind)
  "KIND, one choice of a named spawn, without its native mark."
  (if (native-kind-p kind) (subseq kind 1) kind))

(defun named-spawn-p (kind)
  "True if a spawn of KIND names its monsters, \"a\" or \"a|b\", rather than drawing from the
pool (\"any\", \"any-a|b\") or being the boss."
  (not (or (string-equal kind "any") (string-equal kind "boss")
           (and (< 4 (length kind)) (string-equal kind "any-" :end1 4)))))

(defun block-fits-pool-p (name)
  "True if every spawn of block NAME that names its monsters names one in *SPAWN-POOL*: a
generated level uses only such blocks, so its pool decides which monsters it has (the high
quarter's rooms, which spawn ogres, wait for a level whose pool has the ogre)."
  (every (lambda (spawn)
           (let ((kind (getf spawn :kind)))
             (or (not (named-spawn-p kind))
                 (some (lambda (k) (or (native-kind-p k) (pooled-kind-p k)))
                       (uiop:split-string kind :separator "|")))))
         (getf (find-block name) :spawns)))

(defun spawn-choice (kind)
  "The monster a spawn of KIND places: KIND itself, one of \"a|b|c\" (alike), for
\"any\" one of *SPAWN-POOL* by weight, or for \"any-a|b\" one of the pool but those (a
block too tight for them). On a generated level a named one is limited to the pool too, so
the hall's knight|...|ogre is no ogre where the pool has none."
  (let* ((choices (cond ((string-equal kind "any") *spawn-pool*)
                        ((and (< 4 (length kind)) (string-equal kind "any-" :end1 4))
                         (let ((left-out (uiop:split-string (subseq kind 4) :separator "|")))
                           (remove-if (lambda (choice) (member (first choice) left-out :test #'string-equal))
                                      *spawn-pool*)))
                        ((string-equal kind "boss") '(("boss" 1)))
                        ;; A native choice (\"!kind\") is kept whatever the pool.
                        (T (loop for k in (uiop:split-string kind :separator "|")
                                 when (or (not (eq *level* :generated)) (native-kind-p k) (pooled-kind-p k))
                                   collect (list (spawn-kind-name k) 1)))))
         ;; One float draw, whatever the weights and even with no choice left: an integer
         ;; RANDOM draws a varying number of times, so changing a pool's weights would change
         ;; the rest of the level.
         (roll (random 1.0 *block-random*))
         (pick (and choices (* roll (reduce #'+ choices :key #'second)))))
    (loop for (name weight) in choices
          do (decf pick weight)
          when (< pick 0) return name
          ;; NIL when every choice was left out.
          finally (return (first (car (last choices)))))))

(defun spawn-skipped-p (spawn)
  "Whether SPAWN stays empty. One with a :SKIP, a percent chance of no monster, is rolled on a
generated level; the test level, which keeps its one of each, leaves it out, and the gallery and
a checked block, which look over every spawn, always place it."
  (let ((skip (getf spawn :skip 0)))
    (and (< 0 skip)
         (let ((roll (random 100 *block-random*)))
           (case *level*
             (:generated (< roll (* skip *spawn-skip-scale*)))
             (:test T)
             (T NIL))))))

(defun place-block (name container &key (at (vec 0 0 0)) (turns 0) (spawns T) (strata :roll))
  "Place block NAME with its origin at AT, turned TURNS quarter turns counter-clockwise
seen from above. Enters its pieces into CONTAINER, adds its solids to *SOLIDS*, its room
and doorway portals, its torches, and spawns its monsters unless SPAWNS is NIL. Its
doorways stay open: returns them as CONNECTORs, for the next block or SEAL-CONNECTOR.
STRATA says whether its rock is banded: :ROLL rolls it from AT (*STRATA-CHANCE*), as for the
first cave of a system; the generator passes on the choice of the cave block it attaches to."
  (let* ((def (find-block name))
         (*block-strata* (if (eq strata :roll) (< (point-roll at 11) *strata-chance*) strata))
         (strata *block-strata*)
         (*block-look* (block-look def at))
         (look *block-look*)
         (rotation (qfrom-angle +vy+ (* turns (float (/ pi 2) 0f0))))
         (*map-block* (multiple-value-call #'add-map-block name (block-world-bounds name at turns)))
         (map-block *map-block*))
    (flet ((world (point) (nv+ (turn-point point turns) at)))
      ;; The whole block is one room, walls and all, and its doorways are portals.
      (multiple-value-bind (low high) (block-world-bounds name at turns)
        (add-room (vx low) (vy low) (vz low) (vx high) (vy high) (vz high)))
      (let ((portals (loop for c in (getf def :connectors)
                           collect (add-doorway-portal (world (getf c :position))
                                                       (turn-direction (getf c :direction) turns)
                                                       (getf c :kind)))))
        (dolist (piece (getf def :pieces))
          (enter-piece piece container #'world rotation))
        (dolist (liquid (getf def :liquids))
          (destructuring-bind (lo hi) (getf liquid :bounds)
            (let ((a (world lo)) (b (world hi)))
              (if (eq (getf liquid :kind) :groove)
                  ;; Dry until something fills it (FILL-GROOVES, turn.lisp).
                  (vector-push-extend (make-solid (vx a) (vy a) (vz a) (vx b) (vy b) (vz b)) *grooves*)
                  (add-liquid container (getf liquid :kind)
                              (vx a) (vy a) (vz a) (vx b) (vy b) (vz b))))))
        (dolist (falls (getf def :falls))
          (destructuring-bind (lo hi) falls
            (let ((a (world lo)) (b (world hi)))
              (add-waterfall container (vmin a b) (vmax a b)))))
        ;; After the solids, so ADD-TORCH finds the walls.
        ;; A cave's torches are mostly its scatter's glowing growths instead (props.lisp), but not by
        ;; a liquid, nor in an ice gate, half rock and half ice.
        (let ((glows (third (assoc (getf def :scatter) hexmaw.blueprint::*scatter-sets* :test #'equal))))
          (loop for (p skip) in (getf def :torches)
                for w = (world p)
                unless (prop-skipped-p w skip)
                  do (if (and glows (null (getf def :liquids)) (not (member :ice-gate (getf def :tags)))
                              (cave-glow-p w))
                         (add-cave-glow w glows)
                         (add-torch container (vx w) (vy w) (vz w)))))
        ;; Each cresset's corbel, unless its bowl is left out by the same roll (props.lisp).
        (loop for (i p skip) in (getf def :cressets)
              unless (prop-skipped-p (world p) skip)
                do (loop for (j . piece) in (getf def :cresset-pieces)
                         when (eql i j) do (enter-piece piece container #'world rotation)))
        ;; Props (props.lisp).
        ;; No water drips from the roof of a block with lava.
        (loop with drips = (notany (lambda (l) (eq (getf l :kind) :lava)) (getf def :liquids))
              for (prop p skip) in (getf def :props)
              do (add-prop prop (world p) skip drips))
        ;; A faction's banner, after the solids, so it finds its wall (banner.lisp).
        (let* ((*room-hangings* NIL)
               (hung (loop for (who p skip) in (getf def :banners)
                          for banner = (add-banner container who (world p) skip)
                          when banner collect banner)))
          ;; The band a tall hanging stands in front of, where none was hung (blueprint.lisp's band
          ;; gaps): a piece with no hanging within *BAND-GAP-REACH* across of its middle.
          (dolist (piece (getf def :band-gaps))
            (destructuring-bind (lo hi) (getf piece :bounds)
              (let ((mid (world (vlerp lo hi 0.5))))
                (unless (find-if (lambda (b) (< (+ (expt (- (vx (location b)) (vx mid)) 2) (expt (- (vz (location b)) (vz mid)) 2))
                                                (expt *band-gap-reach* 2)))
                                 hung)
                  (enter-piece piece container #'world rotation))))))
        ;; Decals, after the solids too: each lies on the wall nearest it (decals.lisp).
        (loop for (decal p skip) in (getf def :decals)
              do (add-decal decal (world p) skip))
        ;; After the torches: no torch stands off glass, and a pane's lamp knows where they are.
        ;; An augury shrine's slots are given their designs here (augury.lisp).
        (loop for pane in (getf def :panes)
              for design in (mapcar #'look-design
                                    (watch-designs (augury-designs (mapcar (lambda (p) (getf p :design)) (getf def :panes)) map-block)))
              do (destructuring-bind (lo hi) (getf pane :bounds)
                   (let ((a (world lo)) (b (world hi)))
                     (add-pane container design (vmin a b) (vmax a b)))))
        (dolist (spot (getf def :pickups))
          (vector-push-extend (list :tier (getf spot :tier) :position (world (getf spot :position)) :block map-block)
                              *pickup-spots*))
        (dolist (p (getf def :exits))
          (vector-push-extend (cons (world p) map-block) *level-exits*))
        (dolist (altar (getf def :altars))
          (add-altar container (world (getf altar :position))
                     :yaw (- (getf altar :yaw) (* turns (float (/ pi 2) 0f0)))
                     :bare (getf altar :bare)
                     ;; The block's obelisks, chained to it (forge-altar.lisp).
                     :obelisks (mapcar #'world (getf def :obelisks))))
        ;; Invisible platforms and false ones (phantoms.lisp).
        (dolist (phantom (getf def :phantoms))
          (destructuring-bind (lo hi) (getf phantom :bounds)
            (let ((a (world lo)) (b (world hi)))
              (add-phantom (vmin a b) (vmax a b) (getf phantom :false)))))
        ;; A cache room's pedestal (encounters.lisp): its faction is in the block's tags.
        (dolist (p (getf def :caches))
          (vector-push-extend (list (world p) map-block (getf def :tags)) *cache-spots*))
        ;; A prison's or camp's captive and the captors' places (encounters.lisp).
        (dolist (p (getf def :captives))
          (vector-push-extend (list (world p) (mapcar #'world (getf def :captors)) map-block (getf def :tags))
                              *captive-spots*))
        (dolist (zone (getf def :zones))
          (destructuring-bind (lo hi) (getf zone :bounds)
            (let ((a (world lo)) (b (world hi)))
              (vector-push-extend (list (intern (string-upcase (getf zone :name)) :keyword) (vmin a b) (vmax a b))
                                  *level-zones*))))
        ;; The settlement's townsfolk (townsfolk.lisp), placed with the monsters.
        (dolist (npc (and spawns (getf def :npcs)))
          (unless (condition-excluded-p (getf npc :conditions))
            (place-npc (getf npc :role) (world (getf npc :position))
                       (- (getf npc :yaw) (* turns (float (/ pi 2) 0f0))) container)))
        (dolist (spawn (and spawns (getf def :spawns)))
          ;; The choice is made even for a spawn left out, so a seed builds the same level.
          (let* ((kind (let ((choice (spawn-choice (getf spawn :kind))))
                         (and choice (or *spawn-override* choice))))
                 (skipped (or (spawn-skipped-p spawn) (condition-excluded-p (getf spawn :conditions))))
                 ;; Drawn for every spawn, so a seed's elites stay where they were.
                 (elite (elite-roll kind))
                 (class (and kind (find-symbol (string-upcase kind) '#:hexmaw)))
                 (at (world (getf spawn :position))))
            (cond
              ((null kind))
              (skipped)
              ;; The boss: an empowered monster of a kind and powers picked here (boss.lisp).
              ;; It sleeps until the player is in its arena, so the start's clearance doesn't
              ;; keep it out.
              ((string-equal kind "boss")
               (spawn-creature (make-boss at (- (getf spawn :yaw) (* turns (float (/ pi 2) 0f0)))) container))
              ((and *spawn-clearance* (< (vdistance at (car *spawn-clearance*)) (cdr *spawn-clearance*))))
              ((and class (find-class class NIL) (subtypep class 'creature))
               (let* ((facing (- (getf spawn :yaw) (* turns (float (/ pi 2) 0f0))))
                      (creature (if elite
                                    (make-instance (first elite) :location at :facing facing :trait (second elite))
                                    (make-instance class :location at :facing facing))))
                 (spawn-creature creature container)
                 ;; It may bring a pack, once the nav grid is built (imp.lisp).
                 (when (typep creature 'imp)
                   (vector-push-extend creature *pack-leaders*))))
              (T (v:warn :hexmaw "Block ~a: no creature called ~s; spawn ignored." name kind)))))
        (let ((connectors
                (loop for c in (getf def :connectors)
                      for portal in portals
                      collect (let ((plugs (getf c :plugs)))
                                (first
                                 (push (make-instance 'connector
                                                      :name (getf c :name) :block-name name
                                                      :location (world (getf c :position))
                                                      :direction (turn-direction (getf c :direction) turns)
                                                      :kind (getf c :kind) :storey (getf c :storey) :portal portal
                                                      :strata strata
                                                      :plug (when plugs
                                                              (lambda (container)
                                                                ;; Sealed later, but still part of this block's map,
                                                                ;; in its rock.
                                                                (let ((*map-block* map-block)
                                                                      (*block-strata* strata) (*block-look* look))
                                                                  (dolist (piece plugs)
                                                                    (enter-piece piece container #'world rotation))))))
                                       *level-doorways*))))))
          ;; The boss's lair: its doorway shuts behind the player (boss.lisp).
          (when (member :arena (getf def :tags))
            (note-arena map-block connectors))
          (when (member :town (getf def :tags))
            (note-town map-block))
          connectors)))))

(defun add-doorway-portal (position direction &optional (kind "door"))
  "A flat portal filling the doorway of a connector at POSITION facing DIRECTION. If
nothing is attached there, LINK-ROOMS finds no room beyond and drops it."
  (multiple-value-bind (width height) (connector-size kind)
    (let* ((x (vx position)) (y (vy position)) (z (vz position))
           (half (/ width 2))
           (across (member direction '(:north :south)))
           (hx (if across half 0)) (hz (if across 0 half))
           ;; A window's opening starts at its sill.
           (portal (add-portal (- x hx) (+ y (hexmaw.blueprint:connector-sill kind)) (- z hz)
                               (+ x hx) (+ y height) (+ z hz))))
      ;; A swimmer, and sound, go on under the doorway by its channel.
      (when (eq :water (hexmaw.blueprint:kind-liquid kind))
        (setf (sound-box portal) (make-solid (- x hx) (- y hexmaw.blueprint:*storey-height*) (- z hz)
                                             (+ x hx) (+ y height) (+ z hz))))
      portal)))

(defun drop-portal (connector)
  "Take CONNECTOR's portal out of *PORTALS*: its doorway is shut, or another doorway's
portal already fills it."
  (let ((at (position (connector-portal connector) *portals*)))
    (when at
      (setf (aref *portals* at) (aref *portals* (1- (fill-pointer *portals*))))
      (decf (fill-pointer *portals*)))))

(defun seal-connector (container connector &key (surface :wall))
  "Shut CONNECTOR's doorway with the block's plug, and take away its portal so no light
goes through. A block without a plug gets a wall outside it instead, which sticks into
the next grid cell."
  (drop-portal connector)
  (if (connector-plug connector)
      (funcall (connector-plug connector) container)
      (multiple-value-bind (width height) (connector-size (connector-kind connector))
        (v:warn :hexmaw "~a has no plug; walling it off outside the block." connector)
        (let* ((position (connector-location connector))
               (x (vx position)) (y (vy position)) (z (vz position))
               (half (/ width 2)) (top (+ y height)) (thick 0.5))
          (ecase (connector-direction connector)
            (:north (add-box container (- x half) y (- z thick) (+ x half) top z :surface surface))
            (:south (add-box container (- x half) y z (+ x half) top (+ z thick) :surface surface))
            (:west (add-box container (- x thick) y (- z half) x top (+ z half) :surface surface))
            (:east (add-box container x y (- z half) (+ x thick) top (+ z half) :surface surface)))))))

(defun attach-block (name container connector &key at facing (spawns T))
  "Place block NAME so that its connector named CONNECTOR sits at AT, facing FACING:
the direction the doorway opens toward, back at whatever it attaches to.
Returns the placed block's connectors, as PLACE-BLOCK does."
  (multiple-value-bind (origin turns) (attach-placement name connector at facing)
    (place-block name container :at origin :turns turns :spawns spawns)))
