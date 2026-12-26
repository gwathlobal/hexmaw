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
;;;    is a piece of the plug drawn only (a dressed wall's plinth across the doorway), and
;;;    "[deco_]pilaster_plug_<rest>" its pilaster, left out where the Maw has bitten the wall.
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
        ((prefixp "coals_" name) :coals)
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
  (let ((pieces ()) (plugs ()) (connectors ()) (spawns ()) (torches ()) (pickups ()) (exits ()) (altars ()) (obelisks ()) (phantoms ()) (caches ()) (captives ()) (captors ()) (banners ()) (props ()) (decals ()) (theme-spots ()) (liquids ()) (tags ()) (weight 1.0)
        (arrivals ()) (npcs ()) (scatter NIL) (looks ()) (pasts ()) (zone-corners ()) (falls-corners ()) (glass-corners ()) (band-gaps ()) (cresset-pieces ()) (cressets ())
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
                                     ;; Its pilaster and the pilaster's foot, which a bitten doorway leaves out.
                                     ((or (prefixp "pilaster_plug_" name) (prefixp "deco_pilaster_plug_" name))
                                      (push (cons (subseq name (+ (search "plug_" name) (length "plug_"))) (list* :pilaster T piece))
                                            plugs))
                                     ;; Band a tall hanging stands in front of, put back where it is left out.
                                     ((prefixp "deco_bandgap_" name)
                                      (push piece band-gaps))
                                     ;; A cresset's corbel, deco_[chamfer_]cresset<i>_...: left out with its bowl.
                                     ((cresset-piece-index name)
                                      (push (cons (cresset-piece-index name) piece) cresset-pieces))
                                     ;; An invisible platform's mesh is only its box: never drawn, solid
                                     ;; unless it is a false one (phantoms.lisp).
                                     ((prefixp "barrier" name)
                                      (push (list :bounds bounds :barrier T :material (primitive-material-name primitive)) phantoms))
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
                     ((prefixp "theme_" name)
                      (push (vcopy (tlocation transform)) theme-spots))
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
                           (gethash "looks" extras #()))
                pasts (coerce (gethash "pasts" extras #()) 'list)))))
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
          :captives (nreverse captives) :captors (nreverse captors) :banners (nreverse banners) :props (nreverse props) :decals (nreverse decals) :theme-spots (nreverse theme-spots) :liquids (nreverse liquids)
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
          :bounds (list low high) :tags tags :weight weight :scatter scatter :looks looks :pasts pasts)))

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

(define-shader-entity block-piece (greybox)
  ((fitted :initarg :fitted :initform NIL :reader fitted-p
           :documentation "True if its vertices carry their place along their box (*FITTED-TEXTURES*)."))
  (:documentation "A mesh from a block, drawn like the greybox geometry."))

(defun tread-along (data stride location)
  "DATA's vertices, STRIDE floats apart with their place at LOCATION, with two floats more each for a
step's top (greybox.lisp's *TREAD-TEXTURES*): its place along the box's longer side, shifted by a roll
from where the box stands so no two steps show the same blocks, and 2 plus a band rolled from there plus
its place across the shorter side from 0 to 1; or 0 and 0 (laid in world space) for a box wider than
*TREAD-MOST*."
  (let* ((n (floor (length data) stride))
         (out (make-array (* n (+ stride 2)) :element-type 'single-float))
         (lo-x most-positive-single-float) (hi-x most-negative-single-float)
         (lo-z most-positive-single-float) (hi-z most-negative-single-float))
    (dotimes (k n)
      (let ((x (aref data (+ (* k stride) location))) (z (aref data (+ (* k stride) location 2))))
        (setf lo-x (min lo-x x) hi-x (max hi-x x) lo-z (min lo-z z) hi-z (max hi-z z))))
    (let* ((along-x (>= (- hi-x lo-x) (- hi-z lo-z)))
           (depth (if along-x (- hi-z lo-z) (- hi-x lo-x)))
           (middle (vec (* 0.5 (+ lo-x hi-x)) 0 (* 0.5 (+ lo-z hi-z))))
           (shift (* 4.0 (/ (point-roll middle 29) 100.0)))
           (band (point-roll middle 31)))
      (dotimes (k n out)
        (replace out data :start1 (* k (+ stride 2)) :start2 (* k stride) :end2 (* (1+ k) stride))
        (let ((o (+ (* k (+ stride 2)) stride))
              (x (aref data (+ (* k stride) location)))
              (z (aref data (+ (* k stride) location 2))))
          (if (< *tread-most* depth)
              (setf (aref out o) 0f0 (aref out (1+ o)) 0f0)
              (setf (aref out o) (float (+ shift (if along-x x z)) 0f0)
                    (aref out (1+ o)) (float (+ 2 band (/ (if along-x (- z lo-z) (- x lo-x)) (max depth 0.01))) 0f0))))))))

(defun fit-along (data stride location cut &optional fit)
  "DATA's vertices, STRIDE floats apart with their place at LOCATION, with two floats more each: its
place along its box's longer side, from that side's lower end, in metres of a strip stretched so a
whole number of *FIT-PERIOD*s fits, and 1 plus where its foot is (*FIT-FOOT-SCALE* of its height mod 8 m,
so the strip is laid up from its foot, not from the world's whole metres: a 1 m cornice from 8.5 m cut
every crown in two); or 0 and -1 for a wedge (CUT not 0), which is laid in world space as ever. FIT,
(AXIS LOW HIGH) in world space, is the stretch of it that shows (CORNICE-FITS): where another cornice
crosses an end, the strip fits what is left."
  (let* ((n (floor (length data) stride))
         (out (make-array (* n (+ stride 2)) :element-type 'single-float))
         (lo-x most-positive-single-float) (hi-x most-negative-single-float)
         (lo-y most-positive-single-float)
         (lo-z most-positive-single-float) (hi-z most-negative-single-float))
    (dotimes (k n)
      (let ((x (aref data (+ (* k stride) location))) (z (aref data (+ (* k stride) location 2))))
        (setf lo-x (min lo-x x) hi-x (max hi-x x) lo-z (min lo-z z) hi-z (max hi-z z)
              lo-y (min lo-y (aref data (+ (* k stride) location 1))))))
    (let* ((foot (float (+ 1 (* *fit-foot-scale* (mod lo-y 8.0))) 0f0))
           (diagonal (and fit (eq (first fit) :diagonal)))
           ;; (:DIAGONAL DX DZ LOW HIGH): a wedge of a cornice along a 45° wall, its place along the
           ;; whole diagonal (DX DZ) from where that meets the straight cornice.
           (dx (if diagonal (second fit) 0f0)) (dz (if diagonal (third fit) 0f0))
           (fit (if diagonal (cdddr fit) fit))
           (along-x (if fit (eq (first fit) :x) (>= (- hi-x lo-x) (- hi-z lo-z))))
           (start (if fit (second fit) (if along-x lo-x lo-z)))
           (length (max 0.01 (if fit (- (third fit) (second fit)) (if along-x (- hi-x lo-x) (- hi-z lo-z)))))
           (period (float *fit-period* 0f0))
           (scale (/ (* period (max 1 (round length period))) length)))
      (dotimes (k n out)
        (replace out data :start1 (* k (+ stride 2)) :start2 (* k stride) :end2 (* (1+ k) stride))
        (let ((o (+ (* k (+ stride 2)) stride))
              (x (aref data (+ (* k stride) location)))
              (z (aref data (+ (* k stride) location 2))))
          (cond (diagonal
                 (setf (aref out o) (* scale (- (+ (* dx x) (* dz z)) start))
                       (aref out (1+ o)) foot))
                ((/= 0 cut)
                 (setf (aref out o) 0f0 (aref out (1+ o)) -1f0))
                (T
                 (setf (aref out o) (* scale (- (if along-x x z) start))
                       (aref out (1+ o)) foot))))))))

(defun edge-along (data stride location normal)
  "DATA's vertices, STRIDE floats apart with their place at LOCATION and their normal at NORMAL, with two
floats more each: on a side, its place in the texture of the slab's top carried on over the edge, as far
out past it as the point is below the top (greybox.lisp's *EDGED-FLOORS*)."
  (let* ((n (floor (length data) stride))
         (out (make-array (* n (+ stride 2)) :element-type 'single-float))
         (top (loop for k from 0 below n maximize (aref data (+ (* k stride) location 1)))))
    (dotimes (k n out)
      (let* ((i (* k stride)) (o (+ (* k (+ stride 2)) stride))
             (nx (aref data (+ i normal))) (nz (aref data (+ i normal 2)))
             (across (sqrt (+ (* nx nx) (* nz nz))))
             (down (if (< 0.5 across) (/ (- top (aref data (+ i location 1))) across) 0f0)))
        (replace out data :start1 (* k (+ stride 2)) :start2 i :end2 (+ i stride))
        (setf (aref out o) (float (+ (aref data (+ i location)) (* nx down)) 0f0)
              (aref out (1+ o)) (float (+ (aref data (+ i location 2)) (* nz down)) 0f0))))))

(defun fitted-course (starts period length roll)
  "Where a course LENGTH metres long starts in its texture and how much of it it takes, both in metres,
so it begins and ends at a joint: STARTS are the course's joints (*COURSE-JOINTS*, in texels), which come
again every PERIOD metres. ROLL (0 to 99) picks one of the stretches within a tenth of LENGTH, or it is the
nearest."
  (let ((fits ()) (best NIL) (best-off NIL))
    (dolist (a starts)
      (dolist (b starts)
        (let* ((from (/ a *texels-per-metre*))
               (span (- (/ b *texels-per-metre*) from))
               (span (+ span (* period (round (- length span) period))))
               (off (abs (- span length))))
          (when (< 0.2 span)
            (when (< off (* 0.1 length)) (push (list from span) fits))
            (when (or (null best) (< off best-off)) (setf best (list from span) best-off off))))))
    (values-list (cond (fits (nth (mod roll (length fits)) (reverse fits)))
                       (best best)
                       (T (list 0.0 length))))))

(defun tread-courses (lo-x hi-x lo-z hi-z top bottom joints period ends)
  "A step's tread and risers, or a kerb's top and faces, as points (place, normal, place in its texture)
and faces, for a texture of courses half a metre tall (greybox.lisp's *TREAD-TEXTURES*, their joints JOINTS,
come again every PERIOD metres): a course lies along the box's longer side, one each half metre across it,
of whole stones from end to end (FITTED-COURSE), rolled from where the box stands; the outer ones fold over
its long edges down to BOTTOM, so each stone is a tread and a riser. With ENDS, they run on round the box's
ends too; a flight's are STAIR-SIDES'. The underside is left out."
  (let* ((along-x (>= (- hi-x lo-x) (- hi-z lo-z)))
         (l0 (if along-x lo-x lo-z)) (l1 (if along-x hi-x hi-z))
         (a0 (if along-x lo-z lo-x)) (a1 (if along-x hi-z hi-x))
         (middle (vec (* 0.5 (+ lo-x hi-x)) 0 (* 0.5 (+ lo-z hi-z))))
         (base (point-roll middle 31))
         (count (max 1 (round (- a1 a0) 0.5)))
         (points ()) (faces ()) (n 0))
    (flet ((quad (normal &rest corners)
             ;; Each corner its place along, up and across, and its place in the texture.
             (let ((places (loop for (l y a u v) in corners
                                 for p = (if along-x (vec l y a) (vec a y l))
                                 do (dolist (f (list (vx p) (vy p) (vz p) (vx normal) (vy normal) (vz normal) u v))
                                      (push (float f 0f0) points))
                                 collect p)))
               (dolist (k (if (plusp (v. normal (vc (v- (second places) (first places)) (v- (third places) (first places)))))
                              '(0 1 2 0 2 3) '(0 2 1 0 3 2)))
                 (push (+ n k) faces))
               (incf n 4)))
           (way (l y a) (if along-x (vec l y a) (vec a y l))))
      (dotimes (c count)
        (let* ((band (mod (+ base c) (length joints)))
               (from (+ a0 (* (- a1 a0) (/ c count)))) (to (+ a0 (* (- a1 a0) (/ (1+ c) count))))
               (v0 (* 0.5 band)) (v1 (+ v0 0.5)) (deep (- top bottom)))
          (multiple-value-bind (u0 span) (fitted-course (nth band joints) period (- l1 l0) (point-roll middle (+ 29 (* 7 c))))
            (let ((u1 (+ u0 span)))
              (quad (vec 0 1 0) (list l0 top from u0 v0) (list l1 top from u1 v0) (list l1 top to u1 v1) (list l0 top to u0 v1))
              (when (= c 0)
                (quad (way 0 0 -1) (list l0 top a0 u0 v0) (list l1 top a0 u1 v0) (list l1 bottom a0 u1 v1) (list l0 bottom a0 u0 v1)))
              (when (= c (1- count))
                (quad (way 0 0 1) (list l0 top a1 u0 v1) (list l1 top a1 u1 v1) (list l1 bottom a1 u1 v0) (list l0 bottom a1 u0 v0)))
              (when ends
                (quad (way -1 0 0) (list l0 top from u0 v0) (list l0 top to u0 v1)
                      (list l0 bottom to (- u0 deep) v1) (list l0 bottom from (- u0 deep) v0))
                (quad (way 1 0 0) (list l1 top from u1 v0) (list l1 top to u1 v1)
                      (list l1 bottom to (+ u1 deep) v1) (list l1 bottom from (+ u1 deep) v0))))))))
    (values (coerce (nreverse points) '(simple-array single-float (*)))
            (coerce (nreverse faces) '(simple-array (unsigned-byte 32) (*))))))

(defun step-rise (def piece)
  "How far down the step PIECE of block DEF shows its front: to the highest of the block's solids lower
than it that touch it along an edge (the step below, or the floor its flight starts from), or NIL if that is no
step's height: a landing, a floor."
  (destructuring-bind (lo hi) (getf piece :bounds)
    (let ((below NIL))                  ; not LOOP's MAXIMIZE, which gives 0 for nothing at all
      (loop for other in (getf def :pieces)
            for (a b) = (getf other :bounds)
            when (and (getf other :solid) (< (vy b) (- (vy hi) 0.05))
                      (< (- (vx a) 0.01) (vx hi)) (< (vx lo) (+ (vx b) 0.01))
                      (< (- (vz a) 0.01) (vz hi)) (< (vz lo) (+ (vz b) 0.01))
                      ;; Along an edge, not at a corner alone (a kerb beside the flight's head).
                      (or (< (+ (max (vx a) (vx lo)) 0.01) (min (vx b) (vx hi)))
                          (< (+ (max (vz a) (vz lo)) 0.01) (min (vz b) (vz hi)))))
              do (setf below (max (vy b) (or below (vy b)))))
      (when (and below (<= (- (vy hi) below) 0.6)) (- (vy hi) below)))))

(defun step-front (def piece rise)
  "For the step PIECE of block DEF, RISE over the one below: the middles of its tread's front and back
edges, or NIL if no other step of its flight touches it to tell which is which."
  (destructuring-bind (lo hi) (getf piece :bounds)
    (loop for other in (getf def :pieces)
          for (a b) = (getf other :bounds)
          for up = (and (getf other :solid) (string-equal (getf other :material) "stair") (- (vy b) (vy hi)))
          do (when (and up (< (abs (- (abs up) rise)) 0.01))
               (flet ((same-p (axis) (and (< (abs (- (vaxis a axis) (vaxis lo axis))) 0.01)
                                          (< (abs (- (vaxis b axis) (vaxis hi axis))) 0.01)))
                      (mid (axis) (* 0.5 (+ (vaxis lo axis) (vaxis hi axis)))))
                 (loop for (across along) in '((0 2) (2 0))
                       for after = (< (abs (- (vaxis a along) (vaxis hi along))) 0.01)
                       for before = (< (abs (- (vaxis b along) (vaxis lo along))) 0.01)
                       do (when (and (same-p across) (or after before))
                            (let ((ends (list (vec 0 (vy hi) 0) (vec 0 (vy hi) 0))))
                              (setf (vaxis (first ends) across) (mid across) (vaxis (second ends) across) (mid across)
                                    (vaxis (first ends) along) (vaxis lo along) (vaxis (second ends) along) (vaxis hi along))
                              ;; The step below is before it, or the one above after it: its front is low.
                              (return-from step-front
                                (if (eq (minusp up) before) ends (reverse ends)))))))))
    NIL))

(defparameter *landing-most* 1.6
  "The longest a landing (LANDING-OF) is, along its flight, of its width: a gallery a stair climbs to (the
flyers' arena's) keeps its floor's own edge.")

(defun kerbed-p (def piece)
  "True if PIECE of block DEF is a paved ledge of masonry (greybox.lisp's *KERB-LEAST*) or a floor's slab
lying on one: its top is edged with a kerb, not its paving carried over."
  (flet ((ledge-p (piece)
           (destructuring-bind (lo hi) (getf piece :bounds)
             (and (getf piece :solid) (member (getf piece :material) '("floor" "dais") :test #'string-equal)
                  (<= *kerb-least* (- (vy hi) (vy lo)))))))
    (or (ledge-p piece)
        (and (getf piece :solid) (string-equal (getf piece :material) "floor")
             (destructuring-bind (lo hi) (getf piece :bounds)
               (loop for other in (getf def :pieces)
                     for (a b) = (getf other :bounds)
                     thereis (and (< (abs (- (vy b) (vy lo))) 0.01)
                                  (< (+ (vx a) 0.01) (vx hi)) (< (+ (vx lo) 0.01) (vx b))
                                  (< (+ (vz a) 0.01) (vz hi)) (< (+ (vz lo) 0.01) (vz b))
                                  (ledge-p other))))))))

(defun landing-of (def piece)
  "If PIECE of block DEF is a landing a flight arrives at, as wide as it (the tower's), or a platform one
rise over its last step (the Chained King's throne's): the front of the flight's top step (the
platform's own), PIECE's far edge, where PIECE begins (their middles, at the top's height), the flight's
rise and its treads' depth. Its sides carry the steps' courses on (STAIR-SIDES); else NIL."
  (destructuring-bind (lo hi) (getf piece :bounds)
    (dolist (step (getf def :pieces))
      (destructuring-bind (a b) (getf step :bounds)
        (when (and (not (eq step piece)) (getf step :solid) (string-equal (getf step :material) "stair")
                   ;; Level with it, under the slab of the floor it is level with, or a rise over it.
                   (< -0.46 (- (vy b) (vy hi)) 0.51))
          (let* ((rise (step-rise def step)) (ends (and rise (step-front def step rise)))
                 (over (- (vy hi) (vy b))) (next (and rise (< (abs (- over rise)) 0.02))))
            (when (and ends (or next (< over 0.01)))
              (destructuring-bind (front back) ends
                (let* ((along (if (< (abs (- (vx front) (vx back))) 0.01) 2 0)) (across (- 2 along))
                       (forward (< (vaxis front along) (vaxis back along)))
                       (depth (abs (- (vaxis back along) (vaxis front along))))
                       (far (vcopy back)))
                  (when (and (< (abs (- (vaxis a across) (vaxis lo across))) 0.01)
                             (< (abs (- (vaxis b across) (vaxis hi across))) 0.01)
                             (<= (- (vaxis hi along) (vaxis lo along)) (* *landing-most* (- (vaxis hi across) (vaxis lo across))))
                             (< (abs (- (vaxis back along) (vaxis (if forward lo hi) along))) 0.01))
                    (setf (vaxis far along) (vaxis (if forward hi lo) along))
                    (if next
                        (let ((edge (vcopy back)))
                          (setf (vy edge) (vy hi) (vy far) (vy hi))
                          (return (list edge far edge rise depth)))
                        (return (list front far back rise depth)))))))))))))

(defun faces-but (faces data stride normal axis)
  "FACES without the triangles facing along AXIS (0 or 2, x or z), DATA's points STRIDE floats apart with
their normals at NORMAL."
  (let ((kept (loop for k from 0 below (length faces) by 3
                    unless (< 0.5 (abs (aref data (+ (* stride (aref faces k)) normal axis))))
                      append (list (aref faces k) (aref faces (+ k 1)) (aref faces (+ k 2))))))
    (make-array (length kept) :element-type '(unsigned-byte 32) :initial-contents kept)))

(defun stair-sides (front back lo hi bottom rise joints &optional (from front) (ceiling (vy front)) depth)
  "The two sides of a step's box, LO to HI across its flight and down to BOTTOM, as points (place, normal,
place in its treads' texture) and faces: courses RISE tall from its tread down, each the course of the
step at its height, so it starts at that step's front, at a joint (JOINTS, *COURSE-JOINTS*), and runs on
under this one with no break. FRONT and BACK are its tread's edges' middles, in world space. A landing's
(LANDING-OF) are drawn as its flight's top step's, DEPTH deep, from FROM to BACK and up to CEILING."
  (let* ((way (v- front back)) (length (vlength way)) (depth (or depth length)) (way (nv/ way length))
         (across (if (< 0.5 (abs (vx way))) 2 0)) (along (- 2 across))
         (top (vy front))
         (points ()) (faces ()) (count 0))
    (dolist (side (list lo hi))
      (loop for m from 0
            for high = (- top (* m rise))
            while (< (+ bottom 0.005) high)
            do (let* ((low (max bottom (- high rise)))
                      ;; Every box over this course must find the same band: from its height and the side it is on.
                      (band (mod (+ (floor (+ 0.6 (/ high rise)))
                                    (hexmaw.blueprint::cell-hash (round (+ 0.1 (* 100 side))) across 37))
                                 (length joints)))
                      (starts (nth band joints))
                      ;; The step this course ends at: its front, as every box over it finds it too.
                      (nose (+ (vaxis front along) (* m depth (vaxis way along))))
                      (start (/ (nth (mod (hexmaw.blueprint::cell-hash (round (+ 0.1 (* 100 nose))) (round (+ 0.1 (* 100 high))) 41)
                                          (length starts))
                                     starts)
                                *texels-per-metre*))
                      (normal (if (= side lo) -1 1))
                      (over (min high ceiling))
                      (quad (loop for (end y) in (list (list from over) (list from low) (list back low) (list back over))
                                  collect (let ((p (vec 0 y 0)))
                                            (setf (vaxis p across) side (vaxis p along) (vaxis end along))
                                            p))))
                 (dolist (p (and (< (+ low 0.005) over) quad))
                   (dolist (v (list (vx p) (vy p) (vz p)
                                    (if (= across 0) normal 0) 0 (if (= across 2) normal 0)
                                    (+ start (abs (- nose (vaxis p along))))
                                    (* 0.5 (+ band (- 1 (/ (- high (vy p)) rise))))))
                     (push (float v 0f0) points)))
                 (when (< (+ low 0.005) over)
                   (let ((out (vaxis (vc (v- (second quad) (first quad)) (v- (third quad) (first quad))) across)))
                     (dolist (k (if (plusp (* out normal)) '(0 1 2 0 2 3) '(0 2 1 0 3 2)))
                       (push (+ count k) faces)))
                   (incf count 4)))))
    (values (coerce (nreverse points) '(simple-array single-float (*)))
            (coerce (nreverse faces) '(simple-array (unsigned-byte 32) (*))))))

(defun tread-piece-p (piece)
  "True if PIECE's top is narrow enough to be a step's tread, not a landing or a floor."
  (destructuring-bind (lo hi) (getf piece :bounds)
    (<= (min (- (vx hi) (vx lo)) (- (vz hi) (vz lo)))
        (if (getf piece :rise) *step-most* *tread-most*))))

(defclass connector ()
  ((name :initarg :name :reader connector-name)
   (location :initarg :location :reader connector-location :documentation "On the doorway's floor, in world space.")
   (direction :initarg :direction :reader connector-direction :documentation "The way it opens, out of the block.")
   (kind :initarg :kind :reader connector-kind)
   (storey :initarg :storey :reader connector-storey :documentation "The block's storey it is on.")
   (block-name :initarg :block-name :reader connector-block)
   (plug :initarg :plug :initform NIL :reader connector-plug
         :documentation "A function of a container that enters the plug, or NIL. A true second argument leaves out its pilaster.")
   (portal :initarg :portal :initform NIL :reader connector-portal
           :documentation "The portal in its doorway, which sealing it removes.")
   (strata :initarg :strata :initform NIL :reader connector-strata
           :documentation "True if its block's rock is banded, for a cave block attached here to take.")
   (theme :initarg :theme :initform NIL :reader connector-theme
          :documentation "The theme its block was placed in (*THEMES*), for the block attached here to carry on."))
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
  "While a level is built, the batches ENTER-PIECE adds to: (textures colour edge) -> a list
of (vertex-data faces), newest first. NIL enters each piece on its own.")

(defmacro with-block-batches ((container) &body body)
  "Run BODY with the block pieces it places batched, then enter the batches into CONTAINER."
  `(let ((*block-batches* (make-hash-table :test 'equal)))
     (multiple-value-prog1 (progn ,@body)
       (flush-block-batches ,container))))

(defun hide-faces (faces data stride location hide)
  "FACES without the triangles lying wholly in a plane of HIDE, (AXIS VALUE) each (:X or :Z, world
space), DATA's points STRIDE floats apart at LOCATION. FACES itself when HIDE is NIL."
  (if (null hide)
      faces
      (flet ((on-plane-p (index axis value)
               (< (abs (- (aref data (+ (* index stride) location (if (eq axis :x) 0 2))) value)) 0.003)))
        (let ((kept (loop for k from 0 below (length faces) by 3
                          for a = (aref faces k) for b = (aref faces (+ k 1)) for c = (aref faces (+ k 2))
                          unless (loop for (axis value) in hide
                                       thereis (and (on-plane-p a axis value) (on-plane-p b axis value) (on-plane-p c axis value)))
                            append (list a b c))))
          (make-array (length kept) :element-type '(unsigned-byte 32) :initial-contents kept)))))

(defparameter *own-textured* '("bedroll" "mat")
  "Materials whose texture is laid on each box from its own north-west corner, turned with its block, and not on the
world's grid: a camp's bedrolls, whose pillows are at one end whichever way the generator turns the room, and a kneeling mat, whose
border ran through its middle.")

(defun own-place (data stride location normal)
  "DATA's places in a texture laid on its box from its own north-west corner (*OWN-TEXTURED*), two floats a vertex, as
EDGE-ALONG gives them for the box before it is turned."
  (let ((x0 (loop for i from location below (length data) by stride minimize (aref data i)))
        (z0 (loop for i from (+ location 2) below (length data) by stride minimize (aref data i)))
        (uv (edge-along data stride location normal)))
    (loop for k from 0 below (floor (length data) stride)
          for o = (+ (* k (+ stride 2)) stride)
          collect (- (aref uv o) x0) collect (- (aref uv (1+ o)) z0))))

(defun batch-piece (piece textures color world rotation &optional edge)
  "Add PIECE's triangles, placed by WORLD and turned by ROTATION, to their batch. With EDGE, the
textures of its floor carried over its edges (greybox.lisp's *EDGED-FLOORS*), the top *EDGE-DEPTH* of it
(a step's :RISE) is drawn in those and what is under that in TEXTURES."
  (let* ((tf (getf piece :transform))
         (mesh (getf piece :mesh))
         (placed (transform (funcall world (tlocation tf)) (vcopy (tscaling tf)) (q* rotation (trotation tf))))
         (attributes (vertex-attributes mesh))
         (stride (vertex-attribute-stride mesh))
         (location (vertex-attribute-offset 'location mesh))
         (normal (and (member 'normal attributes) (vertex-attribute-offset 'normal mesh)))
         (data (copy-seq (vertex-data mesh)))
         (faces (faces mesh))
         (own (and normal (member (getf piece :material) *own-textured* :test #'string-equal)
                   (own-place data stride location normal)))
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
    ;; Laid on its box its own way, however the block is turned (*OWN-TEXTURED*).
    (when own
      (let* ((n (floor (length data) stride)) (out (make-array (* n (+ stride 2)) :element-type 'single-float)))
        (loop for k below n for (u v) on own by #'cddr
              for o = (* k (+ stride 2))
              do (replace out data :start1 o :start2 (* k stride) :end2 (* (1+ k) stride))
                 (setf (aref out (+ o stride)) (float u 0f0) (aref out (+ o stride 1)) (float v 0f0)))
        (push (list out faces (append attributes (list 'uv)))
              (gethash (list textures (list (vx color) (vy color) (vz color) (vw color)) T) *block-batches*))
        (return-from batch-piece)))
    ;; Before the fit widens each vertex by two floats.
    (setf faces (hide-faces faces data stride location (getf piece :hide)))
    ;; A landing's sides are its flight's courses, carried on (LANDING-OF).
    (let ((joints (and (getf piece :landing) (equal attributes '(location normal))
                       (course-joints (second (getf piece :landing-textures))))))
      (when joints
        (destructuring-bind (front far from rise depth) (getf piece :landing)
          (let* ((front (funcall world front)) (far (funcall world far)) (from (funcall world from))
                 (axis (if (< (abs (- (vx front) (vx far))) 0.01) 0 2))
                 (across (loop for i from (+ location axis) below (length data) by stride collect (aref data i)))
                 (ys (loop for i from (1+ location) below (length data) by stride collect (aref data i)))
                 (tread (second (getf piece :landing-textures))))
            (setf faces (faces-but faces data stride normal axis))
            (multiple-value-bind (points sides)
                (stair-sides front far (reduce #'min across) (reduce #'max across) (reduce #'min ys) rise joints from (reduce #'max ys) depth)
              (push (list points sides '(location normal uv))
                    (gethash (list (list tread tread (third (getf piece :landing-textures))) (list 1.0 1.0 1.0 1.0) T) *block-batches*)))))))
    ;; A fitted strip's box carries its place along itself (greybox.lisp's *FITTED-TEXTURES*).
    (flet ((add (data attributes textures edge)
             (push (list data faces attributes)
                   (gethash (list textures (list (vx color) (vy color) (vz color) (vw color)) edge) *block-batches*))))
      (when edge
        (let* ((ys (loop for i from (1+ location) below (length data) by stride collect (aref data i)))
               (top (reduce #'max ys)) (bottom (reduce #'min ys))
               (depth (or (getf piece :rise) *edge-depth*))
               (cut (- top depth))
               (courses (and (tread-textures-p textures) (tread-piece-p piece) (equal attributes '(location normal))
                             (course-joints (second textures))))
               (joints (and (getf piece :front) (equal attributes '(location normal)) (course-joints (second textures)))))
          ;; A flight's sides are courses of their own (STAIR-SIDES), the box's left out.
          (when joints
            (destructuring-bind (front back) (mapcar world (getf piece :front))
              (let* ((axis (if (< (abs (- (vx front) (vx back))) 0.01) 0 2))
                     (across (loop for i from (+ location axis) below (length data) by stride collect (aref data i))))
                (setf faces (faces-but faces data stride normal axis))
                (multiple-value-bind (points sides)
                    (stair-sides front back (reduce #'min across) (reduce #'max across) bottom (getf piece :rise) joints)
                  (push (list points sides '(location normal uv))
                        (gethash (list edge (list (vx color) (vy color) (vz color) (vw color)) T) *block-batches*))))))
          (flet ((carried (data)
                   (cond
                     ;; A tall ledge's kerb (KERBED-P), its paving stopping at its edge.
                     ((getf piece :kerb-textures)
                      (add data attributes (list (first (getf piece :kerb-textures)) (second textures) (third textures)) NIL))
                     (courses
                       (flet ((least (axis) (loop for i from (+ location axis) below (length data) by stride minimize (aref data i)))
                              (most (axis) (loop for i from (+ location axis) below (length data) by stride maximize (aref data i))))
                         (multiple-value-bind (points sides)
                             (tread-courses (least 0) (most 0) (least 2) (most 2) (most 1) (least 1)
                                            courses *tread-period* (null joints))
                           (push (list points sides '(location normal uv))
                                 (gethash (list edge (list (vx color) (vy color) (vz color) (vw color)) T) *block-batches*)))))
                     (T (add (edge-along data stride location normal) (append attributes (list 'uv)) edge T)))))
            (if (< (- cut bottom) (if (getf piece :rise) 0.02 *edge-least*))
                (carried data)
                (flet ((part (from to)
                         ;; The box from its ends at FROM to TO: every point is at its top or its foot.
                         (let ((part (copy-seq data)))
                           (loop for i from (1+ location) below (length part) by stride
                                 do (setf (aref part i) (float (if (< (aref part i) cut) from to) 0f0)))
                           part)))
                  (carried (part cut top))
                  ;; Its top is hidden: with a fitted one left out, no batch mixes points with a place
                  ;; along their box and points without.
                  (add (part bottom cut) attributes (list (first textures) (first textures) (third textures)) NIL)))))
        (return-from batch-piece))
      (when (fitted-textures-p textures)
        (setf data (if (tread-textures-p textures)
                       (tread-along data stride location)
                       (fit-along data stride location (or (getf piece :cut) 0) (getf piece :fit)))
              attributes (append attributes (list 'uv))))
      (add data attributes textures NIL))))

(defun flush-block-batches (container)
  "Enter each batch of *BLOCK-BATCHES* into CONTAINER as one BLOCK-PIECE, and empty it."
  (maphash (lambda (key parts)
             (destructuring-bind (textures (r g b a) edge) key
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
                                       :face-textures textures
                                       :fitted (if edge :edge (and (member 'uv attributes) T)))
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

(declaim (special *last-level-seed*))    ; run.lisp

(defvar *pasts-placed* () "The rooms with a choice of pasts on the level so far, by what each was built as (BLOCK-PAST).")

(defun block-past (name at)
  "The block to build for NAME at AT: on a generated level itself or one of its blueprint's `pasts`, the same room with
another past, rolled from where it stands among those the level has fewest of (a mirrored one counts as its twin), so
two of them seldom look alike. The generator and a save know only NAME."
  (let ((pasts (and (eq *level* :generated) (getf (find-block name) :pasts))))
    (if (null pasts)
        name
        (let* ((all (cons (string-downcase name) pasts))
               (twin (lambda (p) (let ((n (search "-mirror" p :from-end T))) (if n (subseq p 0 n) p))))
               (had (lambda (p) (count (funcall twin p) *pasts-placed* :key twin :test #'string-equal)))
               (least (loop for p in all minimize (funcall had p)))
               (free (remove-if (lambda (p) (< least (funcall had p))) all))
               ;; A random state of its own, from the level's seed and the place: hashes of the 4 m grid leaned to one.
               (dice (sb-ext:seed-random-state
                      (mod (+ (* 1000003 (or *last-level-seed* 0)) (* 8191 (round (vx at))) (* 131 (round (vy at))) (round (vz at)))
                           4294967296)))
               (past (nth (random (length free) dice) free)))
          (push past *pasts-placed*)
          past))))

;;; Themes: the same built blocks in another dress, by wing. A theme remaps materials as a block is
;;; placed, after its own look; caves, rivers and the set pieces keep theirs, but carry the theme on.

(defparameter *themes*
  '((:crypt)
    (:temple ("wall" . "ashlar") ("pillar" . "marble-white") ("ceiling" . "coffers") ("beam" . "marble-white")
             ("stone" . "marble-black") ("dais" . "marble-black") ("platform" . "marble-black"))
    (:mine ("wall" . "rock-strata") ("ceiling" . "rock") ("floor" . "cave-floor") ("pillar" . "beam")
           ("stone" . "rock") ("frieze" . "beam") ("dais" . "platform") ("marble" . "rock") ("marble-white" . "beam")
           ("marble-black" . "rock") ("mosaic" . "cave-floor") ("medallion" . "cave-floor")
           ("medallion-corner" . "cave-floor") ("spiral" . "cave-floor") ("coffers" . "platform") ("relief" . "rock-strata"))
    (:ossuary ("wall" . "rockcut") ("pillar" . "rockcut") ("ceiling" . "rockcut") ("coffers" . "rockcut")
              ("floor" . "ossuary-floor") ("frieze" . "bone-band") ("marble" . "rockcut")
              ("marble-white" . "rockcut") ("marble-black" . "stone") ("mosaic" . "ossuary-floor")
              ("medallion" . "ossuary-floor") ("medallion-corner" . "ossuary-floor") ("spiral" . "ossuary-floor") ("relief" . "rockcut"))
    (:wyrm ("wall" . "wyrm-wall") ("pillar" . "wyrm-pillar") ("floor" . "wyrm-floor") ("ceiling" . "wyrm-dark")
           ("coffers" . "wyrm-dark") ("frieze" . "wyrm-frieze") ("beam" . "wyrm-pillar") ("stone" . "wyrm-dark")
           ("dais" . "wyrm-dark") ("platform" . "wyrm-dark") ("marble" . "wyrm-dark") ("marble-white" . "wyrm-pillar")
           ("marble-black" . "wyrm-dark") ("mosaic" . "wyrm-band") ("medallion" . "wyrm-spiral")
           ("medallion-corner" . "wyrm-spiral-corner") ("spiral" . "wyrm-spiral") ("relief" . "relief-eye-wyrm"))
    (:maw ("wall" . "maw-wall") ("frieze" . "maw-frieze") ("floor" . "maw-floor") ("mosaic" . "maw-gutter")
          ("ceiling" . "maw-dark") ("coffers" . "maw-dark") ("pillar" . "maw-pillar") ("beam" . "maw-pillar")
          ("stone" . "maw-stone") ("rib" . "maw-stone") ("stair" . "maw-stair") ("dais" . "maw-dark") ("platform" . "maw-dark") ("marble" . "maw-dark")
          ("marble-white" . "maw-pillar") ("marble-black" . "maw-dark") ("spiral" . "maw-floor")
          ;; No reliefs: their pictures are carved in the dungeon's own stone.
          ("relief" . "maw-wall")
          ;; The facades built inside the dungeon, of its wall; the rest of the dungeon's own in its stone.
          ("ashlar" . "maw-wall") ("sarcophagus" . "maw-sarcophagus")
          ;; A free-standing pillar's base and capital: a look's carved ones recoloured, the plain ones and the
          ;; steps under a capital plain dressed stone in the same grey.
          ("column" . "maw-column") ("column-base" . "maw-column") ("column-cap" . "maw-column")
          ("column-base-skull" . "maw-column-base-skull") ("column-base-bones" . "maw-column-base-bones")
          ("column-cap-demon" . "maw-column-cap-demon") ("column-cap-gargoyle" . "maw-column-cap-gargoyle")
          ;; The chapel's nave, cut into the rock: bare rock stood beside the maw's wall.
          ("rock" . "maw-wall") ("medallion" . "maw-medallion")
          ("medallion-corner" . "maw-medallion-corner")
          ;; Landings and floors paved in a stair's material (PIECE-MATERIAL).
          ("stair-floor" . "maw-floor")))
  "Each theme's name and the (FROM . TO) materials it draws in a block placed in it. :CRYPT, the
dungeon as its blueprints draw it, changes nothing; :TEMPLE is ashlar, marble and coffers; :MINE banded
rock shored with timber over a rough floor; :OSSUARY a catacomb hewn out of tufa over grave earth, burial niches in its walls (*THEME-DECALS*);
:WYRM the cult of the Wyrm, the god of descent: plum slate, its relief walls the Wyrm's eye; :MAW the
boss level's, where the Maw, the hunger at the bottom of the world that magic comes from, has drunk the
offerings' blood into the stone and is eating the world from its edges.")

(defparameter *theme-torches* '((:wyrm :serpent) (:maw :crown))
  "Per theme, the look its blocks' torches have (lights.lisp's *TORCH-LOOKS*): the wyrm's serpent sconces,
the maw's crowns of fangs.")

(defparameter *theme-decals*
  '((:ossuary 45 ("loculus" 0.9) ("skull-niche" 0.5) ("bone-niche" 0.45) ("skull-shelf" 1.4))
    (:wyrm 30 (:hole 0.0))
    (:maw 20 (:bite 0.0)))
  "Per theme, the percent of a block's theme spots (along its plain walls) that get a decal, and the
decals it picks from evenly, each with the height of its bottom over the floor: :HOLE is the wyrm's wrung
hole (decals.lisp's ADD-WYRM-HOLE) and :BITE the maw's bite into the void (ADD-MAW-BITE), which stand at
their own height.")

(defparameter *theme-props*
  '((:ossuary 30 "bones" "skulls" "bones" "skulls" "rubble"))
  "Per theme, the percent of a block's theme spots that get a prop on the floor by the wall instead of
a decal (*THEME-DECALS* comes first), and the props it picks from evenly.")

(defparameter *theme-decal-clearance* 2.25
  "Square of the metres across a theme's decal keeps from its block's torches.")

(defparameter *theme-banner-clearance* 6.25
  "Square of the metres across a theme's decal keeps from its block's banners and tapestries.")

(defparameter *theme-prop-clearance* 1.0
  "Square of the metres a theme's prop keeps from its block's pickup spots and props.")

(defparameter *level-themes* '((:crypt 1))
  "The themes a generated level's wings are drawn in, with their weights (*RUN-THEMES*, run.lisp).")

(defparameter *unthemed-tags*
  '(:cave :lava :river :river-end :creek :creek-end :ice :ice-gate :frozen-river :frozen-end :town :arena :augury :cache-room :prison :camp :pantheon)
  "Blocks with any of these tags keep their own materials whatever the theme (they carry it on).")

(defparameter *theme-switch-chance* 15
  "Percent of rooms entered from a corridor that start a wing of another theme.")

(defparameter *theme-cave-switch-chance* 30
  "Percent of themed blocks entered from an unthemed one (a cave) that start a wing of another theme.")

(defvar *block-theme* NIL
  "While PLACE-BLOCK enters a block: the (FROM . TO) materials of its theme, or NIL.")

(defun themed-block-p (name)
  "True if block NAME takes its wing's theme."
  (not (intersection *unthemed-tags* (getf (find-block name) :tags))))

(defun theme-roll (at salt)
  "A percent, 0 to 99, from where AT is and SALT, so a seed keeps its themes and no random state is drawn."
  (hexmaw.blueprint::cell-hash (round (vx at)) (round (vz at)) (+ salt (round (vy at)))))

(defun pick-theme (at salt &optional except)
  "One of *LEVEL-THEMES* by weight, but EXCEPT, rolled from AT and SALT. EXCEPT itself if it is the only one."
  (let* ((choices (or (remove except *level-themes* :key #'first) *level-themes*))
         (total (reduce #'+ choices :key #'second))
         (roll (* total (/ (theme-roll at salt) 100.0))))
    (loop for (theme weight) in choices
          do (decf roll weight)
          when (< roll 0) return theme
          finally (return (first (car (last choices)))))))

(defun next-theme (name at joined seed)
  "The theme block NAME placed at AT, attached by JOINED (a connector or NIL), is drawn in: JOINED's,
or a new one where a wing may start: a room entered from a corridor (*THEME-SWITCH-CHANCE*), a themed
block entered from an unthemed one (*THEME-CAVE-SWITCH-CHANCE*). The first block's is drawn from SEED."
  (let ((from (and joined (connector-theme joined)))
        (salt (mod (or seed 0) 9973)))
    (cond ((null from) (pick-theme at (+ 31 salt)))
          ((null (rest *level-themes*)) from)
          ((not (themed-block-p name)) from)
          ((let ((before (connector-block joined)))
             (< (theme-roll at (+ 37 salt))
                (cond ((not (themed-block-p before)) *theme-cave-switch-chance*)
                      ((and (room-block-p name) (not (room-block-p before))) *theme-switch-chance*)
                      (T 0))))
           (pick-theme at (+ 41 salt) from))
          (T from))))

(defun look-design (design)
  "The glass design a pane of DESIGN shows in its block's look (*BLOCK-LOOK*): a look's pair may name
a design as well as a material, so `look storm lancet-flame lancet-storm` hangs the storm lancet where
the flame's would be."
  (or (cdr (assoc design *block-look* :test #'string-equal)) design))

(defun dressed-material (name)
  "What material NAME is drawn in, in the block being placed: by its look (*BLOCK-LOOK*), then its theme
(*BLOCK-THEME*), or NAME."
  (flet ((drawn (from to) (or (cdr (assoc from to :test #'string-equal)) from)))
    (drawn (drawn name *block-look*) *block-theme*)))

(defun panel-textures (material)
  "MATERIAL's textures (SURFACE-TEXTURES); a panel's (greybox.lisp's *PANEL-SURFACES*) with the wall of
the block being placed for the wall it is set in, so its stone runs on from the wall beside it, whatever
the theme and storey."
  (let ((textures (surface-textures material)))
    (if (panel-surface-p material)
        (let ((wall (first (surface-textures (dressed-material "wall")))))
          (list (first textures) wall wall))
        textures)))

(defun piece-material (piece world)
  "The material PIECE is drawn in: its own, or what its block's look (*BLOCK-LOOK*) draws for it; but a
`relief` wall's is rolled from where it is placed, a relief (*RELIEFS*) or, on a generated level, plain
wall more than half the time; and its rock is banded rock (`rock-strata`) while *BLOCK-STRATA* is true."
  (let ((material (dressed-material (getf piece :material))))
    (when (and *block-strata* (string-equal material "rock"))
      (setf material "rock-strata"))
    ;; A stair's material on a box deeper than a tread both ways (TREAD-PIECE-P) (a landing, an aisle paved in it, the
    ;; crypt's) takes the theme's "stair-floor" if it has one: the treads' courses, laid flat on it, read as
    ;; a wall on the floor.
    (let ((floor (cdr (assoc "stair-floor" *block-theme* :test #'string-equal))))
      (when (and floor (string-equal (getf piece :material) "stair") (not (tread-piece-p piece)))
        (setf material floor)))
    ;; A rib and its corbels (blueprint.lisp's `dress ribs`) take the theme's "rib" if it has one.
    (let ((rib (cdr (assoc "rib" *block-theme* :test #'string-equal))) (name (or (getf piece :name) "")))
      (when (and rib (or (prefixp "rib_" name) (prefixp "deco_chamfer_rib_" name)))
        (setf material rib)))
    (if (string-equal material "relief")
        (let ((at (funcall world (tlocation (getf piece :transform)))))
          (if (and (eq *level* :generated) (<= *relief-chance* (point-roll at 0)))
              ;; Plain wall, in the theme's wall: it was plain wall-stone in every theme.
              (dressed-material "wall")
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

(defparameter *cornice-heights* '(("wyrm-frieze" 1.0) ("maw-frieze" 1.0))
  "Cornices drawn in these materials (a theme's for `frieze`) stand this tall, metres, reaching further
down the wall than the blueprints' 0.5 m: the wyrm's carved stair and pilgrims need the room. Only
where the cornice's foot stays *CORNICE-CLEARANCE* over its storey's floor.")
(defparameter *cornice-clearance* 2.95 "How high over its storey's floor a taller cornice must keep its foot.")

(defun taller-cornice-piece (piece material)
  "PIECE, a 0.5 or 0.6 m cornice (a tall room's, under its roof or a gallery) drawn in MATERIAL,
reaching down to *CORNICE-HEIGHTS*' height for it, or NIL: its :MESH and :BOUNDS changed, as
SIZED-LIP-PIECE's are. A 0.6 m one left as it was showed a strip a metre tall cut short."
  (let ((height (second (assoc material *cornice-heights* :test #'string-equal))))
    (when (and height (string-equal (getf piece :material) "frieze"))
      (destructuring-bind (lo hi) (getf piece :bounds)
        (let ((foot (- (vy hi) height)))
          (when (and (< 0.45 (- (vy hi) (vy lo)) 0.65)
                     (<= *cornice-clearance* (mod foot hexmaw.blueprint:*storey-height*)))
            (let* ((tf (getf piece :transform))
                   (centre (tlocation tf))
                   (mesh (getf piece :mesh))
                   (stride (vertex-attribute-stride mesh))
                   (offset (+ (vertex-attribute-offset 'location mesh) 1))
                   (data (copy-seq (vertex-data mesh)))
                   (lo (vcopy lo)))
              (loop for i from offset below (length data) by stride
                    when (< (aref data i) 0)
                      do (setf (aref data i) (- foot (vy centre))))
              (setf (vy lo) foot)
              (list* :mesh (make-instance 'mesh-data :vertex-data data :faces (faces mesh) :vertex-form :triangles
                                                     :vertex-attributes (vertex-attributes mesh))
                     :bounds (list lo (vcopy hi))
                     piece))))))))

(defun wedge-front (piece bounds world)
  "The ends of cornice wedge PIECE's diagonal face, its BOUNDS placed by WORLD: the two corners of its
box beside the corner cut away (MAKE-SOLID's CUT, as the block lies), in world space, at its middle height."
  (destructuring-bind (lo hi) bounds
    (let ((y (* 0.5 (+ (vy lo) (vy hi)))))
      (flet ((corner (x z) (let ((p (funcall world (vec x y z)))) (vec (vx p) (vz p)))))
        (ecase (getf piece :cut)
          ((1 3) (list (corner (vx lo) (vz lo)) (corner (vx hi) (vz hi))))
          ((2 4) (list (corner (vx hi) (vz lo)) (corner (vx lo) (vz hi)))))))))

(defun cornice-fits (def world material)
  "For block DEF placed by WORLD, its cornices drawn in a fitted MATERIAL (greybox.lisp's
*FITTED-TEXTURES*): a table of each cornice piece to the stretch of its front face that shows, (AXIS
LOW HIGH) in world space. At an inside corner the other wall's cornice covers the end of this one's
front, so its strip starts where that one's face is, not inside it; at an outside corner the two only
overlap behind their fronts, and the end shows whole. Along a 45° wall the cornice is a chain of wedges,
one a step: each wedge of a chain gets (:DIAGONAL DX DZ LOW HIGH), the whole diagonal's stretch along
its way (DX DZ), from where it meets the straight cornice on either side, and the straight cornice's
stretch ends there too, so the motif runs on round the 135° corners, whole on each face."
  (let ((fits (make-hash-table :test 'eq))
        (boxes ()) (wedges ()) (walls ()))
    (when (fitted-textures-p (surface-textures material))
      (dolist (piece (getf def :pieces))
        (let ((bounds (getf (or (and (string-equal (getf piece :material) "frieze")
                                     (taller-cornice-piece piece material))
                                piece)
                            :bounds)))
          (destructuring-bind (lo hi) bounds
            (let* ((a (funcall world lo)) (b (funcall world hi))
                   (box (list (vmin a b) (vmax a b))))
              (cond ((and (string-equal (getf piece :material) "frieze") (/= 0 (or (getf piece :cut) 0)))
                     ;; (piece front-a front-b y0 y1)
                     (push (list* piece (append (wedge-front piece bounds world)
                                                (list (vy (first box)) (vy (second box)))))
                           wedges))
                    ((string-equal (getf piece :material) "frieze") (push (cons piece box) boxes))
                    ((getf piece :solid) (push box walls)))))))
      (flet ((inside (x y z box)
               (destructuring-bind (lo hi) box
                 (and (< (vx lo) x (vx hi)) (< (vy lo) y (vy hi)) (< (vz lo) z (vz hi)))))
             ;; Where the line through wedge front A-B meets the line ALONG-X (or along z) at depth D,
             ;; as the coordinate along that axis; NIL unless it lies on A-B (within a few cm).
             (meet (a b along-x d)
               (let* ((a-across (if along-x (vy a) (vx a))) (b-across (if along-x (vy b) (vx b)))
                      (a-along (if along-x (vx a) (vy a))) (b-along (if along-x (vx b) (vy b))))
                 (unless (< (abs (- b-across a-across)) 1e-4)
                   (let ((u (/ (- d a-across) (- b-across a-across))))
                     (when (<= -0.05 u 1.05)
                       (+ a-along (* u (- b-along a-along)))))))))
        ;; The straight runs.
        (let ((fronts ()))   ; (along-x d y lo hi) each straight front, for the diagonals' ends
          (loop for (piece lo hi) in boxes
                for along-x = (>= (- (vx hi) (vx lo)) (- (vz hi) (vz lo)))
                for y = (* 0.5 (+ (vy lo) (vy hi)))
                for (a0 a1) = (if along-x (list (vx lo) (vx hi)) (list (vz lo) (vz hi)))
                for (d0 d1) = (if along-x (list (vz lo) (vz hi)) (list (vx lo) (vx hi)))
                for mid = (* 0.5 (+ a0 a1))
                ;; Its front: the long face with no wall just beyond it.
                for front = (flet ((walled (d) (some (lambda (w) (if along-x (inside mid y d w) (inside d y mid w))) walls)))
                              (cond ((and (walled (- d0 0.05)) (not (walled (+ d1 0.05)))) d1)
                                    ((and (walled (+ d1 0.05)) (not (walled (- d0 0.05)))) d0)))
                when front
                  ;; Just out from its front: another cornice there crosses the end of this one's face (an
                  ;; inside corner). At an outer corner the other's face is flush with this one's, and the
                  ;; end shows whole (tested just inside, a pilaster's return cut a 0.3 m sliver of the next
                  ;; motif onto each corner).
                  do (let ((in-front (if (= front d1) (+ d1 0.01) (- d0 0.01)))
                           (start a0) (end a1))
                       (dolist (other boxes)
                         (unless (eq (first other) piece)
                           (let ((box (rest other)))
                             (flet ((covers (a) (if along-x (inside a y in-front box) (inside in-front y a box))))
                               (destructuring-bind (lo2 hi2) box
                                 (when (covers (+ a0 0.02)) (setf start (max start (if along-x (vx hi2) (vz hi2)))))
                                 (when (covers (- a1 0.02)) (setf end (min end (if along-x (vx lo2) (vz lo2))))))))))
                       ;; A diagonal's wedge at an end: the front stops where the diagonal's face meets it.
                       (loop for (nil fa fb wy0 wy1) in wedges
                             when (< wy0 y wy1)
                               do (let ((m (meet fa fb along-x front)))
                                    (when m
                                      ;; At whichever end it is nearer: a short run between two
                                      ;; diagonals (an apse's back) meets one at each end.
                                      (cond ((< 1.5 (min (abs (- m a0)) (abs (- m a1)))))
                                            ((< (abs (- m a0)) (abs (- m a1))) (setf start (max start m)))
                                            (T (setf end (min end m)))))))
                       (push (list along-x front y start end) fronts)
                       (when (< start end)
                         (setf (gethash piece fits) (list (if along-x :x :z) start end)))))
          ;; The diagonals: chains of wedges on one line, at one height.
          (let ((chains ()))
            (dolist (wedge wedges)
              (destructuring-bind (piece fa fb y0 y1) wedge
                (declare (ignore piece))
                (let* ((d (v- fb fa))
                       (d (if (< (vx d) 0) (v- d) d))
                       (d (v/ d (vlength d)))
                       (offset (- (* (vx d) (vy fa)) (* (vy d) (vx fa))))
                       (chain (find-if (lambda (c) (destructuring-bind (cd coff cy0 &rest rest) c
                                                     (declare (ignore rest))
                                                     (and (< (vlength (v- cd d)) 0.01) (< (abs (- coff offset)) 0.05)
                                                          (< (abs (- cy0 y0)) 0.05) (<= y1 (+ (fourth c) 0.05)))))
                                       chains)))
                  (if chain
                      (setf (cdr (nthcdr 3 chain)) (cons wedge (nthcdr 4 chain)))
                      (push (list d offset y0 y1 wedge) chains)))))
            (dolist (chain chains)
              (destructuring-bind (d offset y0 y1 &rest members) chain
                (declare (ignore offset))
                ;; Split the line's wedges into runs that touch, end to end along D.
                (let ((spans (sort (loop for (piece fa fb) in members
                                         for pa = (v. fa d) for pb = (v. fb d)
                                         collect (list (min pa pb) (max pa pb) piece fa))
                                   #'< :key #'first))
                      (runs ()))
                  (dolist (span spans)
                    (if (and runs (<= (first span) (+ (second (first runs)) 0.05)))
                        (setf (second (first runs)) (max (second (first runs)) (second span))
                              (third (first runs)) (cons span (third (first runs))))
                        (push (list (first span) (second span) (list span)) runs)))
                  (dolist (run runs)
                    (destructuring-bind (low high spans) run
                      ;; Its ends: where the straight cornice's front meets the diagonal, if one does.
                      (let ((point (fourth (first spans))) (y (* 0.5 (+ y0 y1))))
                        (loop for (along-x front fy) in fronts
                              for across = (if along-x (vy d) (vx d))
                              when (and (< (abs (- fy y)) 0.05) (< 1e-4 (abs across)))
                                do (let ((along (+ (v. point d) (/ (- front (if along-x (vy point) (vx point))) across))))
                                     (cond ((< (abs (- along low)) 0.6) (setf low along))
                                           ((< (abs (- along high)) 0.6) (setf high along))))))
                      (when (< low high)
                        (dolist (span spans)
                          (setf (gethash (third span) fits) (list :diagonal (vx d) (vy d) :d low high)))))))))))))
    fits))

(defparameter *cornice-ends* '(("wyrm-frieze" . "wyrm-wall") ("maw-frieze" . "maw-wall"))
  "Cornices drawn in these materials, whose carving runs on and can't just stop (the wyrm's coil), have
each free end's face drawn in plain stone, this material, instead of a slice of the carving.")

;; An L of two cornice boxes at an outer corner (a pilaster's wrap) puts one's end face in the plane of
;; the other's carved front, over the square where they overlap: the two fought there. So that end face
;; is left out of the drawn mesh (BATCH-PIECE's :HIDE), and the carving shows.
(defun flush-cornice-ends (def world material)
  "For block DEF placed by WORLD, with its cornices drawn in a fitted MATERIAL: a table of each cornice
piece (not a wedge) to the ends of it, (AXIS VALUE) in world space, whose face lies wholly on another
cornice's face in the same plane."
  (let ((ends (make-hash-table :test 'eq))
        (boxes ()))
    (when (fitted-textures-p (surface-textures material))
      (dolist (piece (getf def :pieces))
        (when (and (string-equal (getf piece :material) "frieze") (= 0 (or (getf piece :cut) 0)))
          (destructuring-bind (lo hi) (getf (or (taller-cornice-piece piece material) piece) :bounds)
            (let ((a (funcall world lo)) (b (funcall world hi)))
              (push (list piece (vmin a b) (vmax a b)) boxes)))))
      (flet ((covered-p (self along-x end yy dd)
               (some (lambda (other)
                       (destructuring-bind (piece lo hi) other
                         (and (not (eq piece self))
                              (< (- (vy lo) 0.001) yy (+ (vy hi) 0.001))
                              (if along-x
                                  (and (< (vz lo) dd (vz hi)) (or (< (abs (- (vx lo) end)) 0.005) (< (abs (- (vx hi) end)) 0.005)))
                                  (and (< (vx lo) dd (vx hi)) (or (< (abs (- (vz lo) end)) 0.005) (< (abs (- (vz hi) end)) 0.005)))))))
                     boxes)))
        (loop for (piece lo hi) in boxes
              for along-x = (< (- (vz hi) (vz lo)) (- (vx hi) (vx lo)))
              for d0 = (if along-x (vz lo) (vx lo))
              for d1 = (if along-x (vz hi) (vx hi))
              do (dolist (end (if along-x (list (vx lo) (vx hi)) (list (vz lo) (vz hi))))
                   (when (loop for i from 0 to 4
                               for yy = (+ (vy lo) 0.02 (* i 0.25 (- (vy hi) (vy lo) 0.04)))
                               always (loop for j from 0 to 2
                                            for dd = (+ d0 0.02 (* j 0.5 (- d1 d0 0.04)))
                                            always (covered-p piece along-x end yy dd)))
                     (push (list (if along-x :x :z) end) (gethash piece ends)))))))
    ends))

(defun cornice-ends (def world material)
  "Cover each free end of block DEF's cornices (pieces of `frieze`, as tall as their theme's MATERIAL
makes them, TALLER-CORNICE-PIECE), placed by WORLD, in its plain stone (*CORNICE-ENDS*): a skin a
centimetre thick over the end's face alone, wherever any of that face shows: past it, a point at any
height and depth across it with no wall and no other cornice. An outer corner, where another cornice of
its height crosses its end, keeps its carving; where cornices of different heights meet (a gallery's
and a room's, a bridge's), the part of an end the other leaves showing was a slice of the carving."
  (let ((stone (cdr (assoc material *cornice-ends* :test #'string-equal)))
        (boxes (loop for piece in (getf def :pieces)
                     when (string-equal (getf piece :material) "frieze")
                       collect (destructuring-bind (lo hi) (getf (or (taller-cornice-piece piece material) piece) :bounds)
                                 (let ((a (funcall world lo)) (b (funcall world hi)))
                                   ;; A wedge (along a 45° wall) only stops others' ends being skinned:
                                   ;; its box is no run, and skinning both its ends drew a staircase
                                   ;; of slabs along every 45° wall.
                                   (list (vmin a b) (vmax a b) (/= 0 (or (getf piece :cut) 0))))))))
    (flet ((open-p (x y z)
             (and (not (solid-at (float x 0f0) (float y 0f0) (float z 0f0)))
                  (notany (lambda (box) (destructuring-bind (lo hi &rest rest) box
                                          (declare (ignore rest))
                                          (and (< (vx lo) x (vx hi)) (< (vy lo) y (vy hi)) (< (vz lo) z (vz hi)))))
                          boxes)))
           ;; Another cornice's face lies in the plane of BOX's END and covers (YY DD) on it.
           (flush-p (box along-x end yy dd)
             (some (lambda (other)
                     (destructuring-bind (lo hi wedge) other
                       (and (not (eq other box)) (not wedge)
                            (< (vy lo) yy (vy hi))
                            (if along-x
                                (and (< (vz lo) dd (vz hi)) (or (< (abs (- (vx lo) end)) 0.005) (< (abs (- (vx hi) end)) 0.005)))
                                (and (< (vx lo) dd (vx hi)) (or (< (abs (- (vz lo) end)) 0.005) (< (abs (- (vz hi) end)) 0.005)))))))
                   boxes)))
      (dolist (box boxes)
        (destructuring-bind (lo hi wedge) box
          (unless wedge
          (let* ((along-x (< (- (vz hi) (vz lo)) (- (vx hi) (vx lo))))
                 (d0 (if along-x (vz lo) (vx lo)))
                 (d1 (if along-x (vz hi) (vx hi))))
            (dolist (end (if along-x (list (vx lo) (vx hi)) (list (vz lo) (vz hi))))
              (let* ((out (if (= end (if along-x (vx lo) (vz lo))) -1 1))
                     (beyond (+ end (* out 0.02))))
                ;; Any of its face showing: a point past it, at any height and depth across it, open,
                ;; and not on another cornice's front lying in the same plane (a pilaster's outer corner,
                ;; where the return's carved front runs on over this end: skinned, the corner was plain stone).
                (when (loop for i from 0 to 4
                            for yy = (+ (vy lo) 0.05 (* i 0.25 (- (vy hi) (vy lo) 0.1)))
                            thereis (loop for j from 0 to 2
                                          for dd = (+ d0 0.02 (* j 0.5 (- d1 d0 0.04)))
                                          thereis (and (if along-x (open-p beyond yy dd) (open-p dd yy beyond))
                                                       (not (flush-p box along-x end yy dd)))))
                  (let ((a0 (min end (+ end (* out 0.01)))) (a1 (max end (+ end (* out 0.01)))))
                    (if along-x
                        (frame-box (vec a0 (+ (vy lo) 0.002) (+ (vz lo) 0.002)) (vec a1 (- (vy hi) 0.002) (- (vz hi) 0.002)) stone)
                        (frame-box (vec (+ (vx lo) 0.002) (+ (vy lo) 0.002) a0) (vec (- (vx hi) 0.002) (- (vy hi) 0.002) a1) stone)))))))))))))

(defvar *reliefs-shown* 0 "Reliefs the level built shows (CLEAR-LEVEL resets it), for its report.")

(defun enter-piece (piece container world rotation)
  "Enter PIECE of a block, its points placed by WORLD and turned by ROTATION, into
CONTAINER (or its batch, while a level is built), and add its solid to *SOLIDS*."
  (let* ((tf (getf piece :transform))
         (material (piece-material piece world))
         (sized (if (prefixp "deco_lip_" (getf piece :name))
                    (sized-lip-piece piece world rotation)
                    (and (getf piece :mesh) (taller-cornice-piece piece material))))
         (textures (panel-textures material))
         ;; A floor runs on over its edges (greybox.lisp's *EDGED-FLOORS*), unless its top is laid some way
         ;; of its own, or lies under the slab of the storey over it.
         (edge (and textures (getf piece :mesh)
                    ;; Drawn only, a kerb (blueprint.lisp's `dress coping`), whose slabs fold over its edge.
                    (or (getf piece :solid) (string-equal (getf piece :material) "stair"))
                    (member 'normal (vertex-attributes (getf piece :mesh)))
                    (member (getf piece :material) *edged-floors* :test #'string-equal)
                    (or (tread-textures-p textures) (not (fitted-textures-p textures)))
                    (< 0.01 (abs (- (mod (vy (second (getf piece :bounds))) hexmaw.blueprint:*storey-height*)
                                    (- hexmaw.blueprint:*storey-height* 0.5))))
                    (list (second textures) (second textures) (third textures))))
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
        (batch-piece (flet ((dressed (from) (surface-textures (dressed-material from))))
                       (let ((piece (if (getf piece :kerb)
                                        (list* :kerb-textures (dressed "stone") (or sized piece))
                                        (or sized piece))))
                         ;; The stair's own look, not a landing's floor.
                         (if (getf piece :landing)
                             (list* :landing-textures (dressed "stair") piece)
                             piece)))
                     textures color world rotation edge)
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
      (destructuring-bind (lo hi) (getf (or sized piece) :bounds)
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

(defun place-block (name container &key (at (vec 0 0 0)) (turns 0) (spawns T) (strata :roll) theme)
  "Place block NAME with its origin at AT, turned TURNS quarter turns counter-clockwise
seen from above. Enters its pieces into CONTAINER, adds its solids to *SOLIDS*, its room
and doorway portals, its torches, and spawns its monsters unless SPAWNS is NIL. Its
doorways stay open: returns them as CONNECTORs, for the next block or SEAL-CONNECTOR.
STRATA says whether its rock is banded: :ROLL rolls it from AT (*STRATA-CHANCE*), as for the
first cave of a system; the generator passes on the choice of the cave block it attaches to.
THEME (*THEMES*) remaps its materials, unless its tags keep its own (THEMED-BLOCK-P); its doorways
carry it on either way."
  (let* ((def (find-block (block-past name at)))
         (*block-theme* (when (themed-block-p name) (rest (assoc theme *themes*))))
         (themes *block-theme*)
         (*block-strata* (if (eq strata :roll) (< (point-roll at 11) *strata-chance*) strata))
         (strata *block-strata*)
         (*block-look* (block-look def at))
         (look *block-look*)
         (rotation (qfrom-angle +vy+ (* turns (float (/ pi 2) 0f0))))
         (*map-block* (multiple-value-call #'add-map-block name (block-world-bounds name at turns)))
         (map-block *map-block*))
    (setf (map-block-theme map-block) theme)
    (flet ((world (point) (nv+ (turn-point point turns) at)))
      ;; The whole block is one room, walls and all, and its doorways are portals.
      (multiple-value-bind (low high) (block-world-bounds name at turns)
        (add-room (vx low) (vy low) (vz low) (vx high) (vy high) (vz high)))
      (let ((portals (loop for c in (getf def :connectors)
                           collect (add-doorway-portal (world (getf c :position))
                                                       (turn-direction (getf c :direction) turns)
                                                       (getf c :kind)))))
        (let* ((cornice (cdr (assoc "frieze" *block-theme* :test #'string-equal)))
               (fits (if cornice (cornice-fits def #'world cornice) (make-hash-table)))
               (hidden (if cornice (flush-cornice-ends def #'world cornice) (make-hash-table))))
          (dolist (piece (getf def :pieces))
            (let ((fit (gethash piece fits)) (hide (gethash piece hidden)))
              (when hide (setf piece (list* :hide hide piece)))
              (when (and (getf piece :solid) (string-equal (getf piece :material) "stair"))
                (let ((rise (step-rise def piece)))
                  (setf piece (list* :rise rise :front (and rise (step-front def piece rise))
                                     :landing (and (null rise) (landing-of def piece)) piece))))
              ;; The floor over a landing, and a wall's block under one, as wide as the flight, too.
              (when (and (getf piece :solid) (= 0 (or (getf piece :cut) 0))
                         (member (getf piece :material) '("floor" "wall") :test #'string-equal))
                (let ((landing (landing-of def piece)))
                  (when landing (setf piece (list* :landing landing piece)))))
              (when (kerbed-p def piece) (setf piece (list* :kerb T piece)))
              (enter-piece (if fit (list* :fit fit piece) piece) container #'world rotation))))
        ;; Its carved cornices' free ends in plain stone, after its solids (CORNICE-ENDS).
        (let ((cornice (cdr (assoc "frieze" *block-theme* :test #'string-equal))))
          (when (assoc cornice *cornice-ends* :test #'string-equal)
            (cornice-ends def #'world cornice)))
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
                         (add-torch container (vx w) (vy w) (vz w)
                                    :look (or (and themes (second (assoc theme *theme-torches*))) :torch)))))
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
        ;; And what its theme lays by its plain walls: at each spot, rolled from where it is, a decal on
        ;; the wall, or else a prop on the floor before it, or nothing; never both, which looked wrong
        ;; and fought for the same pixels.
        (when *block-theme*
          (let ((decals (rest (assoc theme *theme-decals*)))
                (props (rest (assoc theme *theme-props*))))
            (flet ((near-p (q p) (and (< (abs (- (vy q) (vy p))) 1.0)
                                      (< (+ (expt (- (vx q) (vx p)) 2) (expt (- (vz q) (vz p)) 2))
                                         *theme-prop-clearance*))))
              (dolist (p (getf def :theme-spots))
                (let* ((at (world p))
                       (roll (point-roll at 23))
                       (decal-share (or (first decals) 0)))
                  (cond ((and (< roll decal-share)
                              ;; Not under or beside a torch, nor over a decal the block lays itself.
                              (notany (lambda (torch) (and (< (abs (- (vy (first torch)) (vy p))) 3.0)
                                                           (< (+ (expt (- (vx (first torch)) (vx p)) 2)
                                                                 (expt (- (vz (first torch)) (vz p)) 2))
                                                              *theme-decal-clearance*)))
                                      (getf def :torches))
                              (notany (lambda (decal) (near-p (second decal) p)) (getf def :decals))
                              ;; Nor behind a prop, a banner or a tapestry.
                              (notany (lambda (prop) (let ((q (second prop)))
                                                       (and (< (abs (- (vy q) (vy p))) 1.0)
                                                            (< (+ (expt (- (vx q) (vx p)) 2) (expt (- (vz q) (vz p)) 2))
                                                               *theme-banner-clearance*))))
                                      (getf def :props))
                              (notany (lambda (banner) (let ((q (second banner)))
                                                         (< (+ (expt (- (vx q) (vx p)) 2) (expt (- (vz q) (vz p)) 2))
                                                            *theme-banner-clearance*)))
                                      (getf def :banners)))
                         (destructuring-bind (name y)
                             (nth (mod (hexmaw.blueprint::cell-hash (round (* 2 (vx at))) (round (* 2 (vz at))) 29)
                                       (length (rest decals)))
                                  (rest decals))
                           ;; Where the spot is, the middle of its bay, or not at all.
                           (cond ((eq name :bite)
                                  (add-maw-bite at))
                                 ((not (eq name :hole))
                                  (add-decal name (v+ at (vec 0 y 0)) 0 0.0))
                                 ;; Not on a relief wall, whose picture the theme may draw (the
                                 ;; wyrm's eye).
                                 ((notany (lambda (piece)
                                            (and (string-equal (getf piece :material) "relief")
                                                 (destructuring-bind (lo hi) (getf piece :bounds)
                                                   (and (< (- (vx lo) 0.8) (vx p) (+ (vx hi) 0.8))
                                                        (< (- (vz lo) 0.8) (vz p) (+ (vz hi) 0.8))))))
                                          (getf def :pieces))
                                  (add-wyrm-hole at)))))
                        ;; Not on a pickup's spot (a pickup there later drew in the same place) nor a prop's.
                        ((and props (< roll (+ decal-share (first props)))
                              (notany (lambda (spot) (near-p (getf spot :position) p)) (getf def :pickups))
                              (notany (lambda (prop) (near-p (second prop) p)) (getf def :props)))
                         (add-prop (nth (mod (point-roll at 43) (length (rest props))) (rest props)) at))))))))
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
              (if (getf phantom :barrier)
                  ;; A blueprint's `barrier`: only its hidden solid.
                  (let ((lo (vmin a b)) (hi (vmax a b)))
                    (vector-push-extend (make-solid (vx lo) (vy lo) (vz lo) (vx hi) (vy hi) (vz hi) 0 0
                                                    (surface-strike (getf phantom :material)) T)
                                        *solids*))
                  (add-phantom (vmin a b) (vmax a b) (getf phantom :false))))))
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
                                                      :strata strata :theme theme
                                                      :plug (when plugs
                                                              (lambda (container &optional bare)
                                                                ;; Sealed later, but still part of this block's map,
                                                                ;; in its rock.
                                                                (let ((*map-block* map-block)
                                                                      (*block-strata* strata) (*block-look* look)
                                                                      (*block-theme* themes))
                                                                  (dolist (piece plugs)
                                                                    (unless (and bare (getf piece :pilaster))
                                                                      (enter-piece piece container #'world rotation)))))))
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
      (funcall (connector-plug connector) container
               ;; In the maw's blocks a sealed doorway may be bitten away onto the void (decals.lisp's
               ;; EAT-DOORWAY), and has no pilaster then: it stood across the hole, cutting it in two.
               (and (eq (connector-theme connector) :maw) (themed-block-p (connector-block connector))
                    (eat-doorway connector)))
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
