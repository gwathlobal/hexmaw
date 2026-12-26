(in-package #:hexmaw)

;;; Level geometry. Faces are shaded by which axis they face (Doom/Quake style), lit by
;;; the lights in lights.lisp, and distance fog hides the far end. A box with a surface
;;; is textured; one without is flat colour with a 1 m grid to show scale. Every
;;; parameter here is a DEFPARAMETER so it can be tuned live.

;; The project's assets (data/). Defined here, in the first file that defines an asset.
(define-pool hexmaw :path #p"../data/")
;; Blocks are built from their blueprints before a standalone build (tools/build-dist).
(define-as-unused hexmaw #p"blueprints/")

(defparameter *fog-color* (vec 0.06 0.05 0.07))
(defparameter *fog-start* 3.0)
(defparameter *fog-end* 12.0)
;; The light lamps add fades into the fog further out than ambient light does, so a lit
;; room shows in the dark distance while the unlit stretch before it stays dark.
(defparameter *lamp-fog-start* 6.0)
(defparameter *lamp-fog-end* 36.0)
(defparameter *grid-strength* 0.25)
;; Under water the fog closes in and turns the water's colour; lamps still show a little further.
(defparameter *underwater-fog-color* (vec 0.02 0.08 0.16))
(defparameter *underwater-fog-start* 0.5)
(defparameter *underwater-fog-end* 8.0)
(defparameter *underwater-lamp-fog-start* 1.0)
(defparameter *underwater-lamp-fog-end* 14.0)
(defvar *eye-underwater* NIL
  "True while the camera is under water (the player's PLACE-CAMERA sets it): the fog is the water's.")

;; A whiteout (the Winter Crone's effigies, hag.lisp): from 0 to 1 the fog turns *WHITEOUT-COLOR*
;; and closes in from every side to *WHITEOUT-FOG-END*, so at 1 nothing shows but the effects.
(defvar *whiteout* 0.0 "How far a whiteout has closed in, 0 (none) to 1 (nothing to see).")
(defparameter *whiteout-color* (vec 0.78 0.84 0.9))
(defparameter *whiteout-fog-end* 0.4 "Metres the fog ends at in a full whiteout.")
(defvar *whiteout-fog* (vec 0 0 0) "The fog's colour mixed toward the whiteout's, kept to allocate nothing.")

(defun fog-color ()
  "The colour everything fades into, and the screen is cleared to: the water's under water, mixed
toward the whiteout's in one."
  (let ((base (if *eye-underwater* *underwater-fog-color* *fog-color*))
        (w (float *whiteout* 0f0)))
    (if (<= w 0.0)
        base
        (let ((out *whiteout-fog*) (white *whiteout-color*))
          (setf (vx out) (+ (vx base) (* w (- (vx white) (vx base))))
                (vy out) (+ (vy base) (* w (- (vy white) (vy base))))
                (vz out) (+ (vz base) (* w (- (vz white) (vz base)))))
          out))))

(defun whiteout-fog (distance closed)
  "DISTANCE, a fog's start or end, closed in by the whiteout toward CLOSED."
  (let ((w (float *whiteout* 0f0)))
    (float (if (<= w 0.0) distance (+ distance (* w (- (min distance closed) distance)))) 0f0)))

;;; Level textures: tiling pixel art made by tools/make_texture.py, laid on the faces in
;;; world space at *TEXELS-PER-METRE*, the monsters' density, so a 256 px texture covers
;;; 4 m and walls line up across boxes. Faces are axis-aligned, so no UVs are needed.

(defparameter *texels-per-metre* 64.0)

(define-asset (hexmaw wall-stone) image #p"textures/wall-stone.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw floor-flags) image #p"textures/floor-flags.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw ceiling-stone) image #p"textures/ceiling-stone.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw pillar-stone) image #p"textures/pillar-stone.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw planks) image #p"textures/planks.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw stair-side) image #p"textures/stair-side.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw stair-tread) image #p"textures/stair-tread.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw dressed-stone) image #p"textures/dressed-stone.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw timber) image #p"textures/timber.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw sarcophagus-side) image #p"textures/sarcophagus-side.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw sarcophagus-lid) image #p"textures/sarcophagus-lid.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw rock) image #p"textures/rock.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw cave-floor) image #p"textures/cave-floor.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw ice) image #p"textures/ice.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw ice-rock) image #p"textures/ice-rock.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw snow) image #p"textures/snow.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw descent-arch) image #p"textures/descent-arch.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw rock-strata) image #p"textures/rock-strata.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw ashlar) image #p"textures/ashlar.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw relief-skull) image #p"textures/relief-skull.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw relief-door) image #p"textures/relief-door.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw relief-mural) image #p"textures/relief-mural.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw relief-eye) image #p"textures/relief-eye.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw frieze) image #p"textures/frieze.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw marble) image #p"textures/marble.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw marble-white) image #p"textures/marble-white.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw marble-black) image #p"textures/marble-black.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw cult-altar) image #p"textures/cult-altar.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw pedestal-warden) image #p"textures/pedestal-warden.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw pedestal-ash) image #p"textures/pedestal-ash.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw pedestal-company) image #p"textures/pedestal-company.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw altar-cinder-sun) image #p"textures/altar-cinder-sun.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw altar-chained-king) image #p"textures/altar-chained-king.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw altar-elements) image #p"textures/altar-elements.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw altar-coin) image #p"textures/altar-coin.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw altar-wyrm) image #p"textures/altar-wyrm.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw altar-crown) image #p"textures/altar-crown.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw floor-coin) image #p"textures/floor-coin.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw column-base-skull) image #p"textures/column-base-skull.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw column-base-bones) image #p"textures/column-base-bones.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw column-cap-demon) image #p"textures/column-cap-demon.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw column-cap-gargoyle) image #p"textures/column-cap-gargoyle.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw floor-medallion) image #p"textures/floor-medallion.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw floor-medallion-corner) image #p"textures/floor-medallion-corner.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw coffers) image #p"textures/coffers.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw bedding) image #p"textures/bedding.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw canvas) image #p"textures/canvas.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw bedroll) image #p"textures/bedroll.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw books) image #p"textures/books.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw mat) image #p"textures/mat.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw bunk) image #p"textures/bunk.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw bedding-side) image #p"textures/bedding-side.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw floor-ring) image #p"textures/floor-ring.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw awning) image #p"textures/awning.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw awning-edge) image #p"textures/awning-edge.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw mosaic) image #p"textures/mosaic.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw rockcut) image #p"textures/rockcut.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw ossuary-floor) image #p"textures/ossuary-floor.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw bone-band) image #p"textures/bone-band.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw wyrm-wall) image #p"textures/wyrm-wall.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw maw-wall) image #p"textures/maw-wall.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw maw-frieze) image #p"textures/maw-frieze.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw maw-floor) image #p"textures/maw-floor.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw maw-gutter) image #p"textures/maw-gutter.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw maw-floor-dark) image #p"textures/maw-floor-dark.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw maw-tread) image #p"textures/maw-tread.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw maw-medallion) image #p"textures/maw-medallion.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw maw-medallion-corner) image #p"textures/maw-medallion-corner.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw maw-sarcophagus-side) image #p"textures/maw-sarcophagus-side.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw maw-sarcophagus-lid) image #p"textures/maw-sarcophagus-lid.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw maw-column-base-skull) image #p"textures/maw-column-base-skull.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw maw-column-base-bones) image #p"textures/maw-column-base-bones.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw maw-column-cap-demon) image #p"textures/maw-column-cap-demon.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw maw-column-cap-gargoyle) image #p"textures/maw-column-cap-gargoyle.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw maw-dressed-stone) image #p"textures/maw-dressed-stone.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw maw-pillar) image #p"textures/maw-pillar.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw wyrm-pillar) image #p"textures/wyrm-pillar.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw wyrm-floor) image #p"textures/wyrm-floor.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw wyrm-floor-dark) image #p"textures/wyrm-floor-dark.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw relief-eye-wyrm) image #p"textures/relief-eye-wyrm.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw wyrm-band) image #p"textures/wyrm-band.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw wyrm-frieze) image #p"textures/wyrm-frieze.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw wyrm-spiral) image #p"textures/wyrm-spiral.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)
(define-asset (hexmaw wyrm-spiral-corner) image #p"textures/wyrm-spiral-corner.png"
  :min-filter :nearest :mag-filter :nearest :wrapping :repeat)

;; A surface is the textures of a box's sides, its top and its underside, as floors and
;; ceilings are flats in Doom. A block's material picks the surface of its name, so
;; :FLOOR and :CEILING are the same slab under the names blocks use.
(defparameter *surfaces*
  '((:wall wall-stone wall-stone wall-stone)
    (:floor wall-stone floor-flags ceiling-stone)
    ;; A floor a theme may draw something in (the chamber's middle: the wyrm's spiral), plain floor else.
    (:spiral wall-stone floor-flags ceiling-stone)
    (:ceiling wall-stone floor-flags ceiling-stone)
    (:pillar pillar-stone pillar-stone pillar-stone)
    (:platform planks planks planks)
    (:dais pillar-stone floor-flags pillar-stone)
    (:stair stair-side stair-tread stair-side)
    (:stone dressed-stone dressed-stone dressed-stone)
    ;; Squared blocks in half-metre courses, for walls built inside the dungeon (the outpost's
    ;; guardhouse, the chapel's facade): dressed stone's one plain face read as render on a wall.
    (:ashlar ashlar dressed-stone dressed-stone)
    (:beam timber timber timber)
    ;; The same for furniture, which no theme redraws (blocks.lisp's *THEMES* turn beams to marble).
    (:timber timber timber timber)
    ;; Its side is a 0.8 m strip on a 1 m texture: a box 0.8 m tall standing on a floor.
    (:sarcophagus sarcophagus-side sarcophagus-lid sarcophagus-side)
    ;; Caves: natural rock, and a floor of rubble and packed earth.
    (:rock rock rock rock)
    ;; Rock in level bands, for the walls of half the caves (PIECE-MATERIAL, blocks.lisp): laid by
    ;; world height, so the bands run on from one block to the next. Floors and roofs stay rock.
    (:rock-strata rock-strata rock rock)
    (:cave-floor rock cave-floor rock)
    ;; Ice: slippery (*FOOTINGS*); a raised block of it is ice all round.
    (:ice ice ice ceiling-stone)
    ;; Ice caves: walls of glacier ice, and a floor of packed snow that grips (its drifts and
    ;; the banks of frozen ponds are snow on their sides too).
    (:ice-rock ice-rock ice-rock ice-rock)
    (:snow snow snow ice-rock)
    ;; Panels (*PANEL-SURFACES*): a wall with one picture on it, see-through round it, where the
    ;; wall it is set in shows, its third texture (a block's own: blocks.lisp's PANEL-TEXTURES).
    ;; The way down, 4 m by 5 m so it stays in the middle of a cell's wall on any storey: a
    ;; storey-tall wall across a cell, standing on its floor.
    (:descent-arch descent-arch wall-stone wall-stone)
    ;; Reliefs, panels as the descent's arch is, but standing on a room's 0.4 m plinth: a horned
    ;; skull, a false door, a faded mural and the Wyrm's eye in its coils, each under 3.4 m, so
    ;; under a 4 m room's cornice.
    (:relief-skull relief-skull wall-stone wall-stone)
    (:relief-door relief-door wall-stone wall-stone)
    (:relief-mural relief-mural wall-stone wall-stone)
    (:relief-eye relief-eye wall-stone wall-stone)
    ;; Trim (a blueprint's dress lines): a carved band 0.5 m tall, repeating every 0.5 m up, so
    ;; it fits a cornice whose foot is on the half metre (3.5 m under a 4 m ceiling, 2.5 m under 3).
    (:frieze frieze dressed-stone dressed-stone)
    ;; Finer materials for a room: green marble slabs (plinths, architraves), a coffered timber
    ;; ceiling (remap ceiling coffers) on a 1 m grid, and small inlaid tiles on a 0.5 m one, for
    ;; borders, whose sides (a pit's step) are the floor's.
    (:marble marble marble marble)
    ;; The green marble baked white and black (a block's `look`, PLACE-BLOCK: the hall's pillars and
    ;; architrave, some of the time).
    (:marble-white marble-white marble-white marble-white)
    (:marble-black marble-black marble-black marble-black)
    ;; The augury shrines' altar: a 0.7 m strip of fanged skulls under a bloodied slab, lifted
    ;; 0.4 m on a 1.25 m texture, so it fits a box from a 0.4 m dais to 1.1 m; 2 m across, its ends
    ;; on odd metres, where the shrines' altars end. Its top is black marble.
    (:cult-altar cult-altar marble-black dressed-stone)
    ;; The factions' cache pedestals: a 0.9 m strip of their emblem in four 0.5 m panels on a 1 m
    ;; texture, so it fits a box 0.9 m tall standing on a floor, its panels whole on any 0.5 m edge.
    (:pedestal-warden pedestal-warden stair-tread stair-tread)
    (:pedestal-ash pedestal-ash pillar-stone pillar-stone)
    (:pedestal-company pedestal-company planks planks)
    ;; The gods' altars (pantheon.lisp): each a 0.7 m strip of four 0.5 m carved panels, as the
    ;; cult's altar is, lifted 0.4 m on a 1.25 m texture, so it fits a box from a 0.4 m dais to 1.1 m;
    ;; a seam at the texture's left edge, so any altar on the half metre shows whole panels.
    (:altar-cinder-sun altar-cinder-sun pillar-stone pillar-stone)
    (:altar-chained-king altar-chained-king stair-tread stair-tread)
    ;; The tame three's: three panels, flame, star and bolt, a 1.5 m texture.
    (:altar-elements altar-elements marble-white marble-white)
    (:altar-coin altar-coin stair-tread stair-tread)
    (:altar-wyrm altar-wyrm marble-black marble-black)
    (:altar-crown altar-crown marble-black marble-black)
    ;; The Halved Coin's mosaic in the middle of a 4 m flagstone tile, as the maw medallion is.
    (:coin wall-stone floor-coin ceiling-stone)
    ;; A free-standing pillar's base and capital (blueprint.lisp's `dress columns`), plain dressed
    ;; stone, which a block's looks make carved: a 0.75 m strip of four 0.5 m panels a 2 m texture,
    ;; turned a quarter metre so a panel's middle is on the half metre, as a pillar's edges are; the
    ;; base's on a 1 m texture from the floor, the capital's on 2.5 m, 0.15 m up it, under a roof 9 m
    ;; over a storey floor less the cornice.
    (:column dressed-stone dressed-stone dressed-stone)
    (:column-base dressed-stone dressed-stone dressed-stone)
    (:column-cap dressed-stone dressed-stone dressed-stone)
    (:column-base-skull column-base-skull dressed-stone dressed-stone)
    (:column-base-bones column-base-bones dressed-stone dressed-stone)
    (:column-cap-demon column-cap-demon dressed-stone dressed-stone)
    (:column-cap-gargoyle column-cap-gargoyle dressed-stone dressed-stone)
    ;; An old worn mosaic of the maw, 2.9 m across, in the middle of a 4 m tile of the flagstones: a
    ;; floor on a 4 m cell's middle shows it whole (the hall's nave, half the halls: its looks).
    (:medallion wall-stone floor-medallion ceiling-stone)
    ;; The same 2 m along both ways, its middle on the grid's corner: an even-sized block's middle
    ;; (the Rift Lord's arena's plaza).
    (:medallion-corner wall-stone floor-medallion-corner ceiling-stone)
    (:coffers timber coffers coffers)
    ;; The town's training yard's: the ring they spar in, worn into the flags of a 4 m cell's middle (tools/make_worn_ring.py).
    (:worn-ring wall-stone floor-ring ceiling-stone)
    ;; Its barracks': the bunks, each its own blanket by where it stands (tools/make_barracks.py).
    (:bedding bedding-side bedding planks)
    (:bunk bedding-side bunk planks)
    ;; Its temple's kneeling mats, a metre square.
    (:mat mat mat mat)
    ;; A bookcase's rows of books, a shelf every half metre of a 2.5 m texture, so they meet its boards on any storey
    ;; (blueprint.lisp's BOOKCASE-BOXES).
    (:books books timber timber)
    ;; A camp's shelters, and its bedrolls, laid on each box in its own way (blocks.lisp's *OWN-TEXTURED*).
    (:canvas canvas canvas canvas)
    (:bedroll bedroll bedroll bedroll)
    ;; The market stall's, in the town: striped canvas, its edge hanging with a hem 2.4 m up (tools/make_valance.py).
    (:awning awning-edge awning awning)
    (:mosaic wall-stone mosaic ceiling-stone)
    ;; The ossuary theme's (blocks.lisp's *THEMES*): walls, pillars and roofs hewn out of dark tufa,
    ;; burial niches laid on them (*THEME-DECALS*); earth and grave dust with bone in it; and a
    ;; cornice of skulls in niches, a 0.5 m strip repeating every 0.5 m up, as the frieze.
    (:rockcut rockcut stair-tread rockcut)
    (:ossuary-floor wall-stone ossuary-floor ceiling-stone)
    (:bone-band bone-band dressed-stone dressed-stone)
    ;; The wyrm theme's: plum slate in long courses, a few blocks carved with worn scales.
    (:wyrm-wall wyrm-wall wyrm-wall wyrm-wall)
    ;; The maw theme's: the game's stone, its joints dark with the blood it drank.
    ;; Its underside (a lintel's, over a window or a doorway) the dark stone of its ceilings: in the wall's
    ;; bloodied stone, lit by a brazier under it, it shone over the facade.
    (:maw-wall maw-wall maw-floor-dark maw-floor-dark)
    ;; Its cornice, 1 m: crowns of fangs in panels a half metre apart under a band of runes that glow
    ;; (*EMBER-TEXTURES*).
    ;; Its underside and top plain dressed stone: a strip that narrow cut the wall's blocks anyhow.
    (:maw-frieze maw-frieze maw-dressed-stone maw-dressed-stone)
    ;; Its floor, the flags' joints dark with blood, and its gutters, where the blueprints lay their
    ;; inlaid bands: slabs a half metre square with a channel round each, crusted with blood, so the
    ;; channels run on along a band both ways.
    (:maw-floor maw-wall maw-floor ceiling-stone)
    (:maw-gutter maw-wall maw-gutter ceiling-stone)
    ;; Its pillars, the wall's blocks smaller and darker, and its dark stone for ceilings, daises,
    ;; altars and what was marble: the floor's flags darker.
    (:maw-pillar maw-pillar maw-floor-dark maw-floor-dark)
    (:maw-dark maw-pillar maw-floor-dark maw-floor-dark)
    ;; Its plinths, plain cornices and ribs: their tops and undersides, narrow, plain dressed stone, as its
    ;; crowns' are, not slices of the flags.
    (:maw-stone maw-pillar maw-dressed-stone maw-dressed-stone)
    ;; Its stairs: treads of dark slabs a half metre square, so a joint runs along every step's edge
    ;; (on the flags, a metre across, the flight read as one slope).
    (:maw-stair maw-pillar maw-tread maw-floor-dark)
    ;; What the maw keeps of the dungeon, in its stone: the hall's old mosaic of the Maw on its bloodied
    ;; flags, the crypt's sarcophagi recoloured, carving and all.
    (:maw-medallion maw-wall maw-medallion ceiling-stone)
    (:maw-medallion-corner maw-wall maw-medallion-corner ceiling-stone)
    (:maw-sarcophagus maw-sarcophagus-side maw-sarcophagus-lid maw-sarcophagus-side)
    ;; The high quarter's carved column bases and capitals, recoloured as the sarcophagi are,
    ;; and the plain dressed stone of their tops and of the plain ones (on the flags, joints ran across a
    ;; base's top anyhow).
    (:maw-column maw-dressed-stone maw-dressed-stone maw-dressed-stone)
    (:maw-column-base-skull maw-column-base-skull maw-dressed-stone maw-dressed-stone)
    (:maw-column-base-bones maw-column-base-bones maw-dressed-stone maw-dressed-stone)
    (:maw-column-cap-demon maw-column-cap-demon maw-dressed-stone maw-dressed-stone)
    (:maw-column-cap-gargoyle maw-column-cap-gargoyle maw-dressed-stone maw-dressed-stone)
    ;; Its pillars and pilasters: the same slate darker, in courses half as tall, so a pilaster's face
    ;; doesn't run on as the wall behind it.
    (:wyrm-pillar wyrm-pillar wyrm-pillar wyrm-pillar)
    ;; Its floor: worn flags of the same slate.
    (:wyrm-floor wyrm-wall wyrm-floor ceiling-stone)
    ;; Its trim, daises and ceilings: the flags darker over the pillars' slate.
    (:wyrm-dark wyrm-pillar wyrm-floor-dark wyrm-floor-dark)
    ;; The Wyrm's eye in its coils, on its slate, the eye left amber.
    (:relief-eye-wyrm relief-eye-wyrm wyrm-wall wyrm-wall)
    ;; Its inlaid border, for the mosaic: slate tiles 0.5 m square, each inlaid with a spiral.
    (:wyrm-band wyrm-pillar wyrm-band wyrm-floor-dark)
    ;; Its cornice: a coil carrying a stair down, two pilgrims on it, an amber eye every 4 m (a 1 m
    ;; strip repeating every 1 m up, for the theme's taller cornice, blocks.lisp's *CORNICE-HEIGHTS*).
    (:wyrm-frieze wyrm-frieze wyrm-floor-dark wyrm-floor-dark)
    ;; Its floors' great inlay: a spiral of pale stone winding in to a black well, like a stair going
    ;; down seen from above, 3 m across in the middle of a 4 m tile of its flags (no more: the chamber's middle is 5 m) (the medallion's
    ;; place, and the chamber's middle, `spiral`); and the same moved 2 m both ways.
    (:wyrm-spiral wyrm-wall wyrm-spiral ceiling-stone)
    (:wyrm-spiral-corner wyrm-wall wyrm-spiral-corner ceiling-stone)))

;; A wall's texture repeats every 4 m and a storey is 5 m, so a panel can't bring its own stone: it met
;; the wall beside it only on one storey in four. The picture is keyed out of its background instead
;; (tools/make_texture.py's --panel), and the greybox shader draws the wall there as the wall beside it.
(defparameter *panel-surfaces* '(:descent-arch :relief-skull :relief-door :relief-mural :relief-eye :relief-eye-wyrm)
  "Surfaces whose side is a picture set in a wall, see-through round it: the wall is their third texture.")

(defun panel-surface-p (name)
  "True if surface NAME (a keyword, or a material's name) is one of *PANEL-SURFACES*."
  (and (member name *panel-surfaces* :test #'string-equal) T))

;; A footing is how a surface holds what stands on it. A solid drawn with a surface named
;; here carries its footing (MAKE-SOLID), and whatever stands on it moves as Hexen's ice
;; (footing.lisp): its speed decays by :FRICTION per second, its push reaches :TOP-SPEED
;; times its usual speed, and below :STOP-SPEED it stops once nothing pushes it.
(defparameter *footings*
  '((:ice :friction 0.97 :top-speed 1.7 :stop-speed 0.1)
    (:snow))
  "Per surface name, its footing: Hexen's ice is 0.973 of the speed kept per 1/35 s tic
against 0.906 on other floors, with half the push, so 0.97 per second and 1.7 times as fast.
One with no :FRICTION (snow) is an ordinary floor, kept for its tread only (FLOOR-TREAD: what
a footstep on it sounds like).")

(defun footing-property (footing key)
  (getf (rest (or (assoc footing *footings*) (error "No footing ~s." footing))) key))

;; What a melee blow that strikes a solid of a surface throws (WALL-STRIKE, sword.lisp): any surface
;; not named here, a flat colour and the arena's gate are stone.
(defparameter *surface-strikes*
  '((:beam :wood) (:platform :wood) (:ice-rock :ice-rock) (:ice :ice) (:snow :snow) (:glass :glass) (:coffers :wood) (:bedding :wood) (:bunk :wood) (:bedroll :snow) (:canvas :wood) (:timber :wood) (:books :wood))
  "Per surface name, its strike kind: :WOOD, :ICE-ROCK, :ICE, :SNOW or :GLASS (a pane's, glass.lisp);
anything else :STONE.")

(defun surface-strike (name)
  "The strike code of surface NAME (a keyword or a material's name) for MAKE-SOLID: its place in
*SURFACE-STRIKES* from 1, or 0 for stone."
  (let ((n (and name (position name *surface-strikes* :key #'first :test #'string-equal))))
    (if n (1+ n) 0)))

(defun surface-footing (name)
  "The footing code of surface NAME (a keyword or a material's name) for MAKE-SOLID:
its place in *FOOTINGS* from 1, or 0 for an ordinary floor."
  (let ((n (and name (position name *footings* :key #'first :test #'string-equal))))
    (if n (1+ n) 0)))

(defun surface-textures (name)
  "The textures of surface NAME (a keyword, or a material's name) as a list (SIDE TOP
BOTTOM), or NIL if there is no such surface."
  (let ((entry (assoc name *surfaces* :test #'string-equal)))
    (when entry
      (mapcar (lambda (asset) (// 'hexmaw asset)) (rest entry)))))

;;; Lighting shared by every lit shader (the level, billboards): LIGHT_AT gives the
;;; light falling on a world position, ambient plus the lights in the LAMP-BLOCK uniform
;;; buffer, which GATHER-LIGHTS (lights.lisp) fills once a frame for every lit shader. A light is down to half at LIGHT_FALLOFF metres and fades smoothly to
;;; nothing at its radius. Callers may snap the position (SNAP_POSITION) or step the
;;; result into bands (BAND_LIGHT) for a retro look. Rooms (rooms.lisp) keep light in: a
;;; light reaches its own rooms, and the rooms beyond their portals only through the
;;; opening. No shadows within a room. FOG_LIT fogs a lit colour: its ambient-lit part
;;; fades out between FOG_START and FOG_END, the part lamps lit carries on to LAMP_FOG_END.

;; Up to 128 lights, the nearest first. The 128 must match *MAX-LIGHTS* (lights.lisp).
;; ROOM-MASK has a bit per room that the light stands in, 0 for none (it then lights
;; everything); PORTAL-IDS are the portals it shines through, -1 for none.
(define-gl-struct lamp-light
  (sphere :vec4)
  (color :vec3)
  (room-mask :uint)
  (portal-ids :ivec4))

;; Rooms and portals are boxes, their corners in ROOM-LOWS and ROOM-HIGHS and so on, in
;; plain arrays rather than arrays of structs: Trial declares only the last struct type
;; a block uses in the shader. A portal's low W is the axis light crosses it along (0 to
;; 2 for X to Z), and PORTAL-MASKS has the bits of the two rooms it joins. The 32s must
;; match *MAX-ROOMS* and *MAX-PORTALS* (rooms.lisp).
(define-gl-struct lamp-block
  (ambient-light :vec3)
  (camera-position :vec3)
  (light-falloff :float)
  (light-count :int)
  (room-count :int)
  (portal-count :int)
  (room-lows (:array :vec4 32))
  (room-highs (:array :vec4 32))
  (portal-lows (:array :vec4 32))
  (portal-highs (:array :vec4 32))
  (portal-masks (:array :uint 32))
  (lights (:array (:struct lamp-light) 128)))

(define-asset (hexmaw lamp-block) uniform-block
    'lamp-block
  :binding NIL)

(define-shader-entity lit-entity () ()
  (:buffers (hexmaw lamp-block)))

(define-class-shader (lit-entity :fragment-shader)
  "uniform float light_snap;
uniform float light_bands;
uniform vec3 fog_color;
uniform float fog_start;
uniform float fog_end;
uniform float lamp_fog_start;
uniform float lamp_fog_end;
uniform vec3 nova_centre;
uniform float nova_radius;
uniform float nova_width;
uniform vec3 nova_color;
uniform int nova_style;
uniform float nova_trail;

bool in_box(vec3 p, vec3 low, vec3 high){
  return all(greaterThanEqual(p, low)) && all(lessThanEqual(p, high));
}

// Bits of the rooms Q is in: its room's, or both rooms' of the portal it is in.
uint rooms_at(vec3 q){
  uint mask = 0u;
  for(int i = 0; i < room_count; ++i)
    if(in_box(q, room_lows[i].xyz, room_highs[i].xyz)) mask |= 1u << uint(i);
  for(int i = 0; i < portal_count; ++i)
    if(in_box(q, portal_lows[i].xyz, portal_highs[i].xyz)) mask |= portal_masks[i];
  return mask;
}

// True if the segment from A to B passes through portal I: wherever it is within the
// portal's thickness, it is inside the opening, so it doesn't clip a wall beside it.
bool through_portal(vec3 a, vec3 b, int i){
  vec3 d = b - a;
  d = mix(d, vec3(0.000001), lessThan(abs(d), vec3(0.000001)));
  vec3 t0 = (portal_lows[i].xyz - a) / d;
  vec3 t1 = (portal_highs[i].xyz - a) / d;
  vec3 enter = min(t0, t1);
  vec3 leave = max(t0, t1);
  int k = int(portal_lows[i].w);
  float from = max(enter[k], 0.0);
  float to = min(leave[k], 1.0);
  if(from > to) return false;
  for(int j = 0; j < 3; ++j)
    if(j != k && (enter[j] > from + 0.0001 || leave[j] < to - 0.0001)) return false;
  return true;
}

// FACING 1 lights a surface with normal N by the angle to each light; 0 ignores the
// angle, for sprites, which are flat cards standing in for round bodies. Q is the
// point whose room decides which lights reach it: just off a wall on the side it is
// seen from, or the middle of a sprite's body, so the whole sprite is lit alike.
vec3 light_at(vec3 p, vec3 n, float facing, vec3 q){
  vec3 total = ambient_light;
  uint here = rooms_at(q);
  for(int i = 0; i < light_count; ++i){
    vec3 d = lights[i].sphere.xyz - p;
    float dist = length(d);
    // Most lights reach only part of the view; skip them everywhere else.
    if(dist >= lights[i].sphere.w) continue;
    uint mask = lights[i].room_mask;
    if(mask != 0u && (mask & here) == 0u){
      // Another room: only through a portal into this one. HERE has none of MASK's bits,
      // so a portal with one of HERE's bits leads here from the light's side.
      bool seen = false;
      for(int k = 0; k < 4 && !seen; ++k){
        int j = lights[i].portal_ids[k];
        if(j < 0) break;
        seen = (portal_masks[j] & here) != 0u
            && through_portal(q, lights[i].sphere.xyz, j);
      }
      if(!seen) continue;
    }
    float edge = dist / lights[i].sphere.w;
    // Inverse-square-like near the light, windowed to reach zero at the radius.
    float window = clamp(1.0 - edge * edge * edge * edge, 0.0, 1.0);
    float k = window * window / (1.0 + (dist * dist) / (light_falloff * light_falloff));
    float angle = mix(1.0, max(dot(n, d / max(dist, 0.001)), 0.0), facing);
    total += lights[i].color * k * angle;
  }
  return total;
}

// P snapped to the centre of its cell in a LIGHT_SNAP world grid; P itself when it's 0.
vec3 snap_position(vec3 p){
  return (light_snap <= 0.0) ? p : (floor(p / light_snap) + 0.5) * light_snap;
}

// LIGHT with its brightness stepped into LIGHT_BANDS steps per unit; unchanged when 0.
vec3 band_light(vec3 light){
  if(light_bands <= 0.0) return light;
  float level = max(light.r, max(light.g, light.b));
  float banded = ceil(level * light_bands) / light_bands;
  return light * (banded / max(level, 0.0001));
}

// The part of LIGHT (from LIGHT_AT) that lamps add above the ambient light.
vec3 lamp_part(vec3 light){
  return max(light - ambient_light, vec3(0.0));
}

// A surface seen DIST metres away, COLOR being what ambient light shows of it and GLOW
// what lamps add, fogged: the ambient part fades into the fog colour by FOG_END, the
// lamps' part only by LAMP_FOG_END.
vec3 fog_lit(vec3 color, vec3 glow, float dist){
  float fog = clamp((dist - fog_start) / (fog_end - fog_start), 0.0, 1.0);
  float lamp_fog = clamp((dist - lamp_fog_start) / (lamp_fog_end - lamp_fog_start), 0.0, 1.0);
  return mix(color, fog_color, fog) + glow * (1.0 - lamp_fog);
}

// A Nova's sphere where it cuts through a surface at P: a bright band just inside its radius,
// on whole texels of the 64-a-metre grid, its trail behind dithered away. Fullbright, unfogged.
// COLOR is the surface's; SURFACE false for a sprite, which takes the band but no mark behind it:
// fire's scorch (darker texels) and frost's rime (pale ones) left where the band has passed.
vec3 nova_sweep(vec3 color, vec3 p, bool surface){
  if(nova_radius <= 0.0) return color;
  vec3 q = (floor(p * 64.0) + 0.5) / 64.0;
  float d = nova_radius - distance(q, nova_centre);
  if(d < 0.0) return color;
  float grain = fract(sin(dot(q, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
  if(d > 4.0 * nova_width){
    if(!surface || nova_trail <= 0.0) return color;
    // In soft blobs about a third of a metre across, ragged at their texels.
    vec3 g = q * 3.0;
    vec3 i0 = floor(g);
    vec3 f = fract(g);
    f = f * f * (3.0 - 2.0 * f);
    float n000 = fract(sin(dot(i0, vec3(39.3468, 11.135, 83.155))) * 43758.5453);
    float n100 = fract(sin(dot(i0 + vec3(1,0,0), vec3(39.3468, 11.135, 83.155))) * 43758.5453);
    float n010 = fract(sin(dot(i0 + vec3(0,1,0), vec3(39.3468, 11.135, 83.155))) * 43758.5453);
    float n110 = fract(sin(dot(i0 + vec3(1,1,0), vec3(39.3468, 11.135, 83.155))) * 43758.5453);
    float n001 = fract(sin(dot(i0 + vec3(0,0,1), vec3(39.3468, 11.135, 83.155))) * 43758.5453);
    float n101 = fract(sin(dot(i0 + vec3(1,0,1), vec3(39.3468, 11.135, 83.155))) * 43758.5453);
    float n011 = fract(sin(dot(i0 + vec3(0,1,1), vec3(39.3468, 11.135, 83.155))) * 43758.5453);
    float n111 = fract(sin(dot(i0 + vec3(1,1,1), vec3(39.3468, 11.135, 83.155))) * 43758.5453);
    float blot = mix(mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
                     mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
    float mark = step(blot, 0.3 * nova_trail) * step(grain, 0.55 + blot);
    if(nova_style == 1) return color * (1.0 - 0.5 * mark);
    if(nova_style == 2) return mix(color, vec3(0.8, 0.9, 1.0), 0.45 * mark);
    return color;
  }
  if(d < nova_width * 0.35) return color + mix(nova_color, vec3(1.0), 0.6);
  if(d < nova_width) return color + nova_color;
  float keep = step(grain, 1.0 - (d - nova_width) / (3.0 * nova_width));
  return color + nova_color * (0.55 * keep);
}")

(define-shader-entity greybox (lit-entity vertex-entity colored-entity transformed-entity)
  ((vertex-array :initform (// 'trial 'unit-cube))
   (face-textures :initform NIL :initarg :face-textures :accessor face-textures
                  :documentation "(SIDE TOP BOTTOM) textures from SURFACE-TEXTURES, or NIL for flat colour.")))

(defmethod stage :after ((box greybox) (area staging-area))
  (dolist (texture (face-textures box))
    (stage texture area)))

(defmethod bind-textures :after ((box greybox))
  (loop for texture in (face-textures box)
        for unit in '(:texture0 :texture1 :texture2)
        do (bind texture unit)))

;; A program keeps its uniforms between draws, so what is the same for every entity
;; drawn with it is set once a frame, by the first: every GL call costs.
(defvar *render-frame* 0 "Frames drawn so far; MAIN's render counts them.")
(defvar *programs-this-frame* (make-hash-table :test 'eq)
  "Program -> the last *RENDER-FRAME* it was set up in.")

(defun first-this-frame-p (program)
  "True the first time it is asked about PROGRAM in a frame."
  (unless (eql (gethash program *programs-this-frame*) *render-frame*)
    (setf (gethash program *programs-this-frame*) *render-frame*)))

;; The newest nova's sphere, where it meets the level (NOVA_SWEEP; SPELL-NOVA, spells.lisp, keeps
;; these): its centre and radius (0 for none), its band's width and colour, its look (0 force, 1 fire,
;; 2 frost, 3 shock, 4 drain) and how strong the scorch or rime behind the band is (0 to 1).
(defvar *nova-sweep-centre* (vec 0 0 0))
(defvar *nova-sweep-radius* 0.0)
(defvar *nova-sweep-width* 0.12)
(defvar *nova-sweep-color* (vec 1.0 0.55 0.2))
(defvar *nova-sweep-style* 0)
(defvar *nova-sweep-trail* 0.0)

(defun set-fog-uniforms (program)
  "Set the fog uniforms FOG_LIT reads (lit-entity), shared by every shader that fogs."
  (let ((under *eye-underwater*))
    (setf (uniform program "fog_color") (fog-color))
    (setf (uniform program "fog_start") (whiteout-fog (if under *underwater-fog-start* *fog-start*) 0.0))
    (setf (uniform program "fog_end") (whiteout-fog (if under *underwater-fog-end* *fog-end*) *whiteout-fog-end*))
    (setf (uniform program "lamp_fog_start") (whiteout-fog (if under *underwater-lamp-fog-start* *lamp-fog-start*) 0.0))
    (setf (uniform program "lamp_fog_end") (whiteout-fog (if under *underwater-lamp-fog-end* *lamp-fog-end*) *whiteout-fog-end*))
    (setf (uniform program "nova_centre") *nova-sweep-centre*
          (uniform program "nova_radius") (float *nova-sweep-radius* 0f0)
          (uniform program "nova_width") (float *nova-sweep-width* 0f0)
          (uniform program "nova_color") *nova-sweep-color*
          (uniform program "nova_style") *nova-sweep-style*
          (uniform program "nova_trail") (float *nova-sweep-trail* 0f0))))

(defvar *depth-prepass* NIL
  "True while the world pass draws the level's batches for depth alone (GAME-PASS's RENDER-FRAME).")

;; Textures whose bright reds and oranges glow on their own, throbbing: the wyrm theme's relief, its
;; eye, and the maw's cornice, its runes. EMBER_GLOW in the shader; *EMBER-GLOW* how brightly at the top of their throb.
(defparameter *ember-textures* '(relief-eye-wyrm maw-frieze))
(defparameter *ember-glow* 0.65)

;; Strips that run round a room unbroken (the wyrm's frieze, a 2 m strip): on a box drawn in one of
;; *LOOPED-TEXTURES* a wall's texture runs left to right as it is seen from the room, every wall the
;; same way round, and each wall's starts *LOOP-STEP* further on than the wall to its left. A room's
;; inner corners stand 0.75 m off the 4 m grid (its 0.5 m walls and the 0.25 m cornice), so at each
;; one the wall ending and the wall beginning are at one point of a 2 m strip: the step is twice
;; that 0.75, and the strip's length must go into both 4 m and four steps (6 m).
(defparameter *looped-textures* '(wyrm-frieze))
(defparameter *loop-step* 1.5)
(defparameter *looped-assets* NIL "*LOOPED-TEXTURES*' assets, found the first time they are asked for.")

(defun looped-box-p (box)
  "True if any of BOX's face textures is one of *LOOPED-TEXTURES*."
  (let ((assets (or *looped-assets*
                    (setf *looped-assets* (mapcar (lambda (name) (// 'hexmaw name)) *looped-textures*)))))
    (loop for texture in (face-textures box) thereis (member texture assets :test #'eq))))
(defparameter *ember-assets* NIL "*EMBER-TEXTURES*' assets, found the first time they are asked for.")

;; Strips of whole motifs (the maw's cornice, a crown every metre): a box drawn in one of
;; *FITTED-TEXTURES* has the strip laid along its length from its own end, stretched or squeezed a
;; little so a whole number of *FIT-PERIOD*s fits it, so no run of the cornice starts or stops halfway
;; through a crown. Laid in world space, a run's ends fell anywhere in the pattern. Its batch carries
;; each point's place along its box as a third vertex attribute (blocks.lisp's BATCH-PIECE).
(defparameter *fitted-textures* '(maw-frieze maw-tread))
(defparameter *fit-period* 1.0 "Metres of a fitted strip's motif.")
(defparameter *fit-foot-scale* 0.06
  "How a fitted strip's foot (its height mod 8 m) is packed into its vertices' second place along it,
after the 1 that marks it fitted: under 1.5, where a tread's begin (*TREAD-TEXTURES*). The greybox
shader's FIT_FOOT_SCALE.")
(defparameter *fitted-assets* NIL "*FITTED-TEXTURES*' assets, found the first time they are asked for.")

(defun fitted-textures-p (textures)
  "True if TEXTURES (a box's face textures) include one of *FITTED-TEXTURES*."
  (let ((assets (or *fitted-assets*
                    (setf *fitted-assets* (mapcar (lambda (name) (// 'hexmaw name)) *fitted-textures*)))))
    (loop for texture in textures thereis (member texture assets :test #'eq))))

;; Treads: a step's top drawn in one of *TREAD-TEXTURES* (bands half a metre tall, each a course of
;; blocks with a joint along both its edges, stacked) lays one band across its own box, from its front
;; edge to its back, the band and how far along it rolled from where the step stands: on the world's grid
;; the steps' edges, 0.5 or 0.67 m apart, fell anywhere in the courses. A box wider than *TREAD-MOST* (a
;; landing) keeps the world's grid, its courses stacked and staggered as a wall's.
(defparameter *tread-textures* '(maw-tread))
(defparameter *tread-most* 0.9 "Metres across a step's top past which it is laid as a floor.")
;; The side of a flight is laid in courses one riser tall, each step's end the end of its course, which
;; runs on back under the steps above (blocks.lisp's STAIR-SIDES), in its treads' texture, whose courses
;; are half a metre tall: here, per texture, where each course's joints are, in texels, from the foot of
;; the picture up, so a course starts at a joint, with a whole block at its step's front.
(defparameter *course-joints*
  '((maw-tread (18.5 87.5 177.5) (61 163.5 221.5) (5 100.5 155.5) (26.5 94 146.5 224) (8 68 179)
     (34.5 107.5 163.5 214.5))
    ;; Every other course from the middle of a slab: its slabs are all one width, and in a grid they were tiles.
    (stair-tread (0 32 64 96) (16 48 80 112) (0 32 64 96) (16 48 80 112))))

(defparameter *tread-period* 4.0 "Metres along a course of *TREAD-TEXTURES* before it comes again.")

(defun course-joints (texture)
  "TEXTURE's courses in *COURSE-JOINTS*, or NIL."
  (rest (find texture *course-joints* :key (lambda (entry) (// 'hexmaw (first entry))))))

(defparameter *step-most* 1.05
  "The same for a step of a flight (blocks.lisp's STEP-RISE): the high quarter's are a metre deep.")
(defparameter *tread-assets* NIL "*TREAD-TEXTURES*' assets, found the first time they are asked for.")

(defun tread-textures-p (textures)
  "True if TEXTURES' top (a box's face textures, sides, top, underside) is one of *TREAD-TEXTURES*."
  (let ((assets (or *tread-assets*
                    (setf *tread-assets* (mapcar (lambda (name) (// 'hexmaw name)) *tread-textures*)))))
    (and (second textures) (member (second textures) assets :test #'eq))))

;; Floors carried over their edges: what a blueprint lays in one of these materials (its own name for
;; it, whatever a theme draws it in) shows its top's texture on down its sides, *EDGE-DEPTH* of them: a
;; side's point shows what the floor would have that far past the edge, so a ledge's front is the
;; thickness of the flags on it and every joint runs on down. The rest of a taller block's sides are its
;; surface's own, a slab on masonry; one with less than *EDGE-LEAST* left is carried all the way. In the
;; sides' own blocks, laid in world space, no joint met another. A side's place in the floor's texture is
;; worked out per vertex (blocks.lisp's EDGE-ALONG). A stair's steps are carried down as far as the step
;; below (STEP-RISE), and one whose tread is a course of its own (*TREAD-TEXTURES*) folds that course over
;; its edges (TREAD-COURSES), so each block is a tread and a riser.
(defparameter *edged-floors*
  '("floor" "spiral" "medallion" "medallion-corner" "coin" "mosaic" "marble-black" "dais" "platform"
    "cave-floor" "snow" "ice" "stair"))
(defparameter *edge-depth* 0.5)
(defparameter *edge-least* 0.25)
;; A ledge at least so tall, and a floor's slab lying on one, has a kerb of dressed stone for its top
;; *EDGE-DEPTH* instead: paving folded over the top of a wall of masonry looked laid on it, not built
;; into it (blocks.lisp's KERBED-P).
(defparameter *kerb-least* 1.7)

(defgeneric fitted-p (box)
  (:documentation "True if BOX's vertices carry where they lie along their box (*FITTED-TEXTURES*); :EDGE
if they carry the place in its texture of every face, the floor's carried over the edge (*EDGED-FLOORS*).")
  (:method ((box T)) NIL))

(defun ember-box-p (box)
  "True if any of BOX's face textures is one of *EMBER-TEXTURES*."
  (let ((assets (or *ember-assets*
                    (setf *ember-assets* (mapcar (lambda (name) (// 'hexmaw name)) *ember-textures*)))))
    (loop for texture in (face-textures box) thereis (member texture assets :test #'eq))))

;; Flicker runs on its own clock, wrapped at 2 pi (ADVANCE-LIGHT-CLOCK, lights.lisp): the flicker's
;; frequencies are whole numbers, so the wrap doesn't show, and the clock stays a small single-float.
(defvar *light-clock* 0.0)

(defmethod render :before ((box greybox) (program shader-program))
  (when (first-this-frame-p program)
    (setf (uniform program "clock") (float *light-clock* 0f0))
    (set-fog-uniforms program)
    (setf (uniform program "light_snap") (float *wall-light-snap* 0f0))
    (setf (uniform program "light_bands") (float *wall-light-bands* 0f0))
    (setf (uniform program "grid_strength") (float *grid-strength* 0f0))
    (setf (uniform program "side_texture") 0)
    (setf (uniform program "top_texture") 1)
    (setf (uniform program "bottom_texture") 2)
    (setf (uniform program "texels_per_metre") (float *texels-per-metre* 0f0))
    (setf (uniform program "loop_step") (float *loop-step* 0f0)))
  (setf (uniform program "textured") (if (face-textures box) 1 0)
        (uniform program "ember") (if (ember-box-p box) (float *ember-glow* 0f0) 0f0)
        (uniform program "loop_walls") (if (looped-box-p box) 1 0)
        (uniform program "fit_walls") (case (fitted-p box) ((NIL) 0) (:edge 2) (T 1))
        (uniform program "depth_only") (if *depth-prepass* 1 0)))

(define-class-shader (greybox :vertex-shader)
  "layout (location = TRIAL_V_UV) in vec2 in_fit;
out vec2 v_fit;

void main(){
  maybe_call_next_method();
  v_fit = in_fit;
}")

(define-class-shader (greybox :fragment-shader)
  "in vec3 v_world_position;
in vec2 v_fit;
uniform int fit_walls;
in vec3 v_view_position;
uniform float grid_strength;
uniform int depth_only;
uniform int textured;
uniform sampler2D side_texture;
uniform sampler2D top_texture;
uniform sampler2D bottom_texture;
uniform float texels_per_metre;
uniform float ember;
uniform float clock;
uniform int loop_walls;
uniform float loop_step;
out vec4 color;

// TEX laid flat on a face with normal N at world position P: floors and ceilings by
// (x, z), walls by the distance along the wall and y. Along the wall runs the way of its
// horizontal tangent that leans to +x and +z, so an X face reads z and a Z face x, and a
// 45° wall its diagonal; that choice is made where it can't flicker. Walls run only at
// 0° and 45°, so the direction is snapped to the nearest 45°: N comes from screen-space
// derivatives, and its slight noise, times a world position 100 m out, would scatter the
// texture by texels from one pixel to the next.
vec4 face_texel(sampler2D tex, vec3 p, vec3 n){
  vec2 st;
  if(fit_walls == 2){
    // A floor carried on over its slab's edge (*EDGED-FLOORS*).
    st = v_fit;
  }else if(abs(n.y) > 0.5){
    st = p.xz;
    // A step's top: one band of its courses laid across it (*TREAD-TEXTURES*), V_FIT.Y 2 + the band at
    // one long edge, a band more at the other.
    if(fit_walls == 1 && v_fit.y >= 1.5 && n.y > 0.0)
      st = vec2(v_fit.x, (v_fit.y - 2.0) * 0.5);
  }else{
    float eighth = 0.78539816;
    float a = round(atan(n.z, n.x) / eighth) * eighth;
    vec2 h = vec2(cos(a), sin(a));
    vec2 t = vec2(h.y, -h.x);
    if(fit_walls == 1 && v_fit.y > 0.0 && v_fit.y < 1.5){
      // Along its own box from its end, a whole number of motifs, and up from its foot (*FITTED-TEXTURES*).
      st = vec2(v_fit.x, p.y - (v_fit.y - 1.0) / 0.06);
    }else if(loop_walls != 0){
      // Left to right as seen from the room (N is turned toward the camera), each wall LOOP_STEP on
      // from the one to its left (*LOOPED-TEXTURES*).
      st = vec2(dot(p.xz, t) - (a / 1.5707963 - 1.0) * loop_step, p.y);
    }else{
      float lean = t.x + t.y;
      if(lean < -0.5 || (abs(lean) <= 0.5 && t.x < 0.0)) t = -t;
      st = vec2(dot(p.xz, t), p.y);
    }
  }
  return texture(tex, st * texels_per_metre / vec2(textureSize(tex, 0)));
}

void main(){
  maybe_call_next_method();
  // The depth pre-pass (GAME-PASS's RENDER-FRAME, main.lisp): only depth, nothing shaded.
  if(depth_only != 0) return;
  // Flat face normal from screen-space derivatives; no mesh normals needed.
  // Turned toward the camera, since the visible side is the one being lit.
  vec3 face = normalize(cross(dFdx(v_world_position), dFdy(v_world_position)));
  if(dot(face, camera_position - v_world_position) < 0.0) face = -face;
  vec3 n = abs(face);
  // Weighted by the squares, so a 45° wall falls between an X face and a Z face.
  float shade = n.y * n.y * 1.0 + n.x * n.x * 0.75 + n.z * n.z * 0.6;
  // 1 m grid on the two axes that lie in the face.
  vec3 g = abs(fract(v_world_position + 0.5) - 0.5);
  vec3 tangent = step(n, vec3(0.5));
  float d = min(min(mix(1.0, g.x, tangent.x), mix(1.0, g.y, tangent.y)), mix(1.0, g.z, tangent.z));
  float line = 1.0 - smoothstep(0.0, 0.02, d);
  vec3 own = vec3(0.0);
  if(textured != 0){
    vec4 texel = (n.y <= 0.5) ? face_texel(side_texture, v_world_position, face)
               : (face.y > 0.0) ? face_texel(top_texture, v_world_position, face)
               : face_texel(bottom_texture, v_world_position, face);
    // Round a panel's picture, the wall it is set in (*PANEL-SURFACES*).
    if(n.y <= 0.5 && texel.a < 0.5) texel = face_texel(bottom_texture, v_world_position, face);
    vec3 tex = texel.rgb;
    color.rgb *= tex;
    line = 0.0;
    // Embers (an *EMBER-TEXTURES* texture's bright reds and oranges) glow on their own, fogged as lamp light,
    // throbbing slowly, each block of 4 texels on its own beat, stepped in quarters as the aurora is.
    if(ember > 0.0 && tex.r > 0.5 && tex.r > 1.6 * tex.g && tex.r > 2.5 * tex.b){
      vec3 block = floor(v_world_position * texels_per_metre / 4.0);
      float phase = fract(sin(dot(block, vec3(12.9898, 78.233, 37.719))) * 43758.5453) * 6.2831853;
      float throb = 0.6 + 0.4 * sin(clock * 2.0 + phase);
      own = tex * floor(ember * throb * 4.0 + 0.5) / 4.0;
    }
  }
  vec3 surface = color.rgb * shade * (1.0 - grid_strength * line);
  vec3 light = band_light(light_at(snap_position(v_world_position), face, 1.0, v_world_position + face * 0.05));
  vec3 lamp = lamp_part(light);
  color.rgb = fog_lit(surface * (light - lamp), surface * lamp + own, length(v_view_position));
  color.rgb = nova_sweep(color.rgb, v_world_position, true);
}")

;;; Solids are axis-aligned boxes stored as #(min-x min-y min-z max-x max-y max-z).
;;; The level rebuilds this list; the player collides against it.

(defvar *solids* (make-array 0 :adjustable T :fill-pointer T))

;;; A wedge is a solid box with one vertical corner cut away along the diagonal between
;;; the two corners beside it: a 45° wall when the box is square. Its 7th value names the
;;; corner cut, seen from above: 1 north-east (max x, min z), 2 north-west, 3 south-west,
;;; 4 south-east; a box has none, or 0. Top and bottom stay flat, so heights read as a
;;; box's, over its solid half.

(defun corner-cut (east south)
  "The cut that takes away the corner on the EAST (else west) and SOUTH (else north) side."
  (+ 1 (if east 0 1) (if south (if east 3 1) 0)))

(defun make-solid (x0 y0 z0 x1 y1 z1 &optional (cut 0) (footing 0) (strike 0) hidden)
  "A solid: its corners, then for a wedge its CUT, then for one with a FOOTING (a code from
SURFACE-FOOTING) that, then for one with a STRIKE (SURFACE-STRIKE) that, then for a HIDDEN one
(a prop's, never drawn: nothing lies on it or climbs it, SOLID-HIDDEN-P) 1; a 0 stands in for
those before a value given."
  (let ((box (make-array (cond (hidden 10) ((/= 0 strike) 9) ((/= 0 footing) 8) ((/= 0 cut) 7) (T 6)) :element-type 'single-float)))
    (setf (aref box 0) (float (min x0 x1) 0f0) (aref box 1) (float (min y0 y1) 0f0) (aref box 2) (float (min z0 z1) 0f0)
          (aref box 3) (float (max x0 x1) 0f0) (aref box 4) (float (max y0 y1) 0f0) (aref box 5) (float (max z0 z1) 0f0))
    (when (< 6 (length box)) (setf (aref box 6) (float cut 0f0)))
    (when (< 7 (length box)) (setf (aref box 7) (float footing 0f0)))
    (when (< 8 (length box)) (setf (aref box 8) (float strike 0f0)))
    (when hidden (setf (aref box 9) 1f0))
    box))

(declaim (inline solid-hidden-p))
(defun solid-hidden-p (s)
  "True if solid S is a prop's box, never drawn (ADD-PROP): blood, skins and roots don't lie on
it, and torches don't stand off it."
  (declare (type (simple-array single-float (*)) s))
  (< 9 (length s)))

(defun solid-tread (s)
  "The key of *FOOTINGS* solid S is made of (:ICE, :SNOW), or NIL for an ordinary floor."
  (declare (type (simple-array single-float (*)) s))
  (when (and (< 7 (length s)) (< 0f0 (aref s 7)))
    (first (nth (1- (truncate (aref s 7))) *footings*))))

(defun solid-strike (s)
  "What a melee blow strikes in solid S (*SURFACE-STRIKES*): :STONE, :WOOD, :ICE-ROCK, :ICE or :SNOW."
  (declare (type (simple-array single-float (*)) s))
  (or (and (< 8 (length s)) (< 0f0 (aref s 8))
           (second (nth (1- (truncate (aref s 8))) *surface-strikes*)))
      :stone))

(defun solid-footing (s)
  "The footing (a key of *FOOTINGS*) of what stands on solid S, or NIL for an ordinary floor:
one that only has a tread is ordinary underfoot."
  (let ((tread (solid-tread s)))
    (and tread (footing-property tread :friction) tread)))

(declaim (inline solid-cut))
(defun solid-cut (s)
  "The corner wedge S has cut away (1 to 4), or 0 for a box."
  (declare (type (simple-array single-float (*)) s))
  (if (< 6 (length s)) (truncate (aref s 6)) 0))

(declaim (inline cut-sides))
(defun cut-sides (cut)
  "1 if CUT's corner is on the +X (east) side, else 0; and 1 if on the +Z (south) side."
  (declare (type (integer 1 4) cut))
  (values (if (member cut '(1 4)) 1 0) (if (member cut '(3 4)) 1 0)))

(declaim (inline %wedge-depth))
(defun %wedge-depth (s x0 z0 x1 z1)
  "How far the XZ rectangle X0..X1 by Z0..Z1 reaches past wedge S's diagonal into its solid
half, as a fraction of the box (0 just touching, below 0 clear of it); 1 for a box."
  (declare (type (simple-array single-float (*)) s)
           (type single-float x0 z0 x1 z1)
           (optimize speed))
  (let ((cut (solid-cut s)))
    (if (= 0 cut)
        1f0
        (multiple-value-bind (cu cv) (cut-sides cut)
          ;; Across the box, f = ±u ± v grows toward the cut corner; the solid half is
          ;; where f is at most its value at the other two corners, CU + CV - 1.
          (let* ((u (/ (- (if (= cu 1) x0 x1) (aref s 0)) (- (aref s 3) (aref s 0))))
                 (v (/ (- (if (= cv 1) z0 z1) (aref s 2)) (- (aref s 5) (aref s 2))))
                 (f (+ (if (= cu 1) u (- u)) (if (= cv 1) v (- v)))))
            (- (float (+ cu cv -1) 0f0) f))))))

(defun solid-covers-p (s x z)
  "True if solid S stands over the point X Z (its edges included)."
  (let ((x (float x 0f0)) (z (float z 0f0)))
    (and (<= (aref s 0) x (aref s 3)) (<= (aref s 2) z (aref s 5))
         (<= -1f-5 (%wedge-depth s x z x z)))))

(declaim (inline %box-overlaps-p))
(defun %box-overlaps-p (s x y z half-width height)
  (declare (type (simple-array single-float (*)) s)
           (type single-float x y z half-width height)
           (optimize speed))
  (let ((eps 1f-4))
    (and (< (- x half-width) (- (aref s 3) eps)) (> (+ x half-width) (+ (aref s 0) eps))
         (< y (- (aref s 4) eps)) (> (+ y height) (+ (aref s 1) eps))
         (< (- z half-width) (- (aref s 5) eps)) (> (+ z half-width) (+ (aref s 2) eps))
         (< 1f-5 (%wedge-depth s (- x half-width) (- z half-width) (+ x half-width) (+ z half-width))))))

(defun solid-flush (s axis delta x z radius)
  "Where an upright body RADIUS out from its centre line at X Z, having moved DELTA along
AXIS (0 for X, 2 for Z) into solid S, stands flush against it: its centre's coordinate on
AXIS. True as the second value if it was a wedge's diagonal that stopped it."
  (let* ((lo (aref s axis)) (hi (aref s (+ axis 3)))
         (edge (if (< 0 delta) (- lo radius) (+ hi radius)))
         (cut (solid-cut s)))
    (if (= 0 cut)
        edge
        (multiple-value-bind (cu cv) (cut-sides cut)
          (let* ((along (if (= axis 0) cu cv))
                 (across (if (= axis 0) cv cu))
                 (clo (aref s (if (= axis 0) 2 0)))
                 (clen (- (aref s (if (= axis 0) 5 3)) clo))
                 (c (if (= axis 0) z x))
                 ;; The across axis's part of f, for the body's extent there.
                 (cterm (if (= across 1)
                            (/ (- (- c radius) clo) clen)
                            (- (/ (- (+ c radius) clo) clen))))
                 (limit (float (+ cu cv -1) 0f0))
                 (flush (if (= along 1)
                            (+ lo radius (* (- hi lo) (- limit cterm)))
                            (+ (- lo radius) (* (- hi lo) (- cterm limit))))))
            ;; Backing off only clears the diagonal if it was moving toward the cut side.
            (if (< (* (if (= along 1) 1 -1) delta) 0)
                (if (< 0 delta)
                    (if (< edge flush) (values flush T) edge)
                    (if (< flush edge) (values flush T) edge))
                edge))))))

(defun slide-along (s axis blocked)
  "The move along wedge S's diagonal that takes the place of BLOCKED metres along AXIS
(0 X, 2 Z) it stopped: the X and Z of the part of BLOCKED that runs along the wall."
  (multiple-value-bind (cu cv) (cut-sides (solid-cut s))
    ;; The diagonal's outward normal is (SU, SV)/sqrt 2: project the blocked move onto
    ;; the wall, which leaves half of it on its own axis and half on the other.
    (let ((sign (* (if (= cu 1) 1 -1) (if (= cv 1) 1 -1) -0.5)))
      (if (= axis 0)
          (values (* 0.5 blocked) (* sign blocked))
          (values (* sign blocked) (* 0.5 blocked))))))

(defun box-overlaps-p (s x y z half-width height)
  "True if box S overlaps an upright box standing at X Y Z, HALF-WIDTH out from its
centre line on X and Z and HEIGHT tall. Touching faces don't count."
  (%box-overlaps-p s (float x 0f0) (float y 0f0) (float z 0f0) (float half-width 0f0) (float height 0f0)))

;;; Finding solids fast. Collision, sight lines, projectiles and blood all ask "what
;;; solid is here?", many times a frame (a sight line asks every 0.1 m), so once a level
;;; is built INDEX-SOLIDS files every solid under the 4 m columns it reaches into, and a
;;; question looks only in the columns it touches. *SOLIDS* stays the list of record:
;;; when it isn't the vector indexed, or has grown since (a box added from the REPL), or
;;; is rebound (the nav grid binds it to the solids near a tile), questions walk it whole.

(defparameter *solid-column* 4.0 "Metres across the columns INDEX-SOLIDS files solids under.")
(defvar *solid-columns* NIL "INDEX-SOLIDS's 2D array of simple-vectors of solids, or NIL.")
(defvar *solid-columns-of* NIL "The *SOLIDS* vector *SOLID-COLUMNS* was made from.")
(defvar *solid-columns-count* 0 "How many solids it had then.")
(defvar *solid-columns-x0* 0f0)
(defvar *solid-columns-z0* 0f0)

(defun index-solids ()
  "File every solid of *SOLIDS* under the columns it reaches into, for DO-SOLIDS-NEAR."
  (let ((n (length *solids*)))
    (if (= 0 n)
        (setf *solid-columns* NIL)
        (let* ((size *solid-column*)
               (x0 (loop for s across *solids* minimize (aref s 0)))
               (z0 (loop for s across *solids* minimize (aref s 2)))
               (x1 (loop for s across *solids* maximize (aref s 3)))
               (z1 (loop for s across *solids* maximize (aref s 5)))
               (columns (make-array (list (1+ (floor (- x1 x0) size)) (1+ (floor (- z1 z0) size)))
                                    :initial-element ())))
          (loop for s across *solids*
                do (loop for i from (floor (- (aref s 0) x0) size) to (floor (- (aref s 3) x0) size)
                         do (loop for k from (floor (- (aref s 2) z0) size) to (floor (- (aref s 5) z0) size)
                                  do (push s (aref columns i k)))))
          (dotimes (i (array-total-size columns))
            (setf (row-major-aref columns i) (coerce (nreverse (row-major-aref columns i)) 'simple-vector)))
          (setf *solid-columns* columns *solid-columns-of* *solids* *solid-columns-count* n
                *solid-columns-x0* (float x0 0f0) *solid-columns-z0* (float z0 0f0))))))

(defun solid-columns-current-p ()
  (and *solid-columns* (eq *solid-columns-of* *solids*) (= *solid-columns-count* (length *solids*))))

(defmacro do-solids-near ((s x0 z0 x1 z1) &body body)
  "Run BODY with S bound to every solid that may reach into the XZ rectangle X0 Z0 X1 Z1
(single-floats): those filed under the columns it touches, or every solid when *SOLIDS*
isn't indexed. A solid in two of those columns comes up twice."
  (let ((columns (gensym "COLUMNS")) (i (gensym "I")) (k (gensym "K")) (size (gensym "SIZE"))
        (ox (gensym "OX")) (oz (gensym "OZ")))
    `(flet ((visit (,s)
              (declare (type (simple-array single-float (*)) ,s))
              ,@body))
       (declare (inline visit))
       (if (solid-columns-current-p)
           ;; Typed, so the column arithmetic is open-coded: with the specials untyped it went
           ;; through generic - and FLOOR, which boxed floats on every question.
           (let ((,columns *solid-columns*)
                 (,size (the single-float *solid-column*))
                 (,ox (the single-float *solid-columns-x0*))
                 (,oz (the single-float *solid-columns-z0*)))
             (declare (type (simple-array T (* *)) ,columns)
                      (type single-float ,size ,ox ,oz))
             (loop for ,i of-type fixnum from (max 0 (column-index ,x0 ,ox ,size))
                     to (min (1- (array-dimension ,columns 0)) (column-index ,x1 ,ox ,size))
                   do (loop for ,k of-type fixnum from (max 0 (column-index ,z0 ,oz ,size))
                              to (min (1- (array-dimension ,columns 1)) (column-index ,z1 ,oz ,size))
                            do (loop for ,s across (the simple-vector (aref ,columns ,i ,k))
                                     do (visit ,s)))))
           (loop for ,s across *solids* do (visit ,s))))))

(declaim (inline column-index))
(defun column-index (x origin size)
  "The column of *SOLID-COLUMNS* coordinate X falls in, from ORIGIN, columns SIZE metres across
(INDEX-SOLIDS' FLOOR); kept within a fixnum's reach whatever X is."
  (declare (type single-float x origin size) (optimize speed))
  (the fixnum (floor (max -1f6 (min 1f6 (/ (- x origin) size))))))

(defun solid-overlapping (x y z half-width height)
  "The first solid overlapped by an upright box standing at X Y Z, HALF-WIDTH out from
its centre line on X and Z and HEIGHT tall, or NIL. Touching faces don't count."
  (let ((x (float x 0f0)) (y (float y 0f0)) (z (float z 0f0))
        (r (float half-width 0f0)) (h (float height 0f0)))
    (do-solids-near (s (- x r) (- z r) (+ x r) (+ z r))
      (when (%box-overlaps-p s x y z r h)
        (return-from solid-overlapping s)))
    NIL))

(defun floor-tread (x y z &optional (radius 0.0))
  "The tread of the floor whose top is at Y under the point X Z, as SOLID-TREAD, or NIL.
As in Hexen, the point decides; but a body RADIUS out from it standing on a ledge's edge,
with nothing at Y under its centre, stands on that ledge's."
  (let ((x (float x 0f0)) (y (float y 0f0)) (z (float z 0f0)) (r (float radius 0f0))
        (edge NIL))
    (do-solids-near (s (- x r) (- z r) (+ x r) (+ z r))
      (when (< (abs (- (aref s 4) y)) 0.02)
        (cond ((solid-covers-p s x z)
               (return-from floor-tread (solid-tread s)))
              ((and (not edge) (< 0 r) (%box-overlaps-p s x (- y 0.05) z r 0.1))
               (setf edge s)))))
    (and edge (solid-tread edge))))

(defvar *skin-patches* (make-array 0 :adjustable T :fill-pointer T)
  "What skins lie over the level's floors and walls for a while (SKIN, skins.lisp: a rime hag's
ice): each a simple-vector (X Y Z RADIUS GRID-X GRID-Z N CELL HEIGHTS FOOTING WALLS KIND WALL-BASE), its
centre and the radius it reaches now, the corner of its grid of N by N cells CELL metres a side,
each cell's floor height row by row (most-negative-single-float where it has none), the footing
it is underfoot (a key of *FOOTINGS*, or NIL for a look only), its wall cells (SKIN-WALL-CELLS),
its kind (*SKIN-KINDS*) and the height its wall cells start from (its floor's, or lower when it
has none). CLEAR-LEVEL empties it.")

(defun skin-footing (x y z)
  "The footing of the skin the point X Y Z stands on (within its radius, on the floor of its cell
there), or NIL."
  (loop for p across *skin-patches*
        do (when (and (aref p 9)
                      (< (+ (expt (- x (aref p 0)) 2) (expt (- z (aref p 2)) 2)) (expt (aref p 3) 2)))
             (let* ((n (aref p 6))
                    (c (aref p 7))
                    (i (floor (- x (aref p 4)) c))
                    (j (floor (- z (aref p 5)) c)))
               (when (and (< -1 i n) (< -1 j n)
                          (< (abs (- y (aref (aref p 8) (+ i (* j n))))) 0.15))
                 (return (aref p 9)))))))

(defun floor-footing (x y z &optional (radius 0.0))
  "The footing of the floor whose top is at Y under the point X Z, as SOLID-FOOTING, or NIL:
a skin's (SKIN-FOOTING), or FLOOR-TREAD's, if it is slippery."
  (or (skin-footing x y z)
      (let ((tread (floor-tread x y z radius)))
        (and tread (footing-property tread :friction) tread))))

(defun add-box (container x0 y0 z0 x1 y1 z1
                &key surface (color (if surface (vec 1 1 1) (vec 0.6 0.6 0.6))) (solid T))
  "Add a box spanning the two corners, in metres, to CONTAINER. SURFACE (a name in
*SURFACES*) textures it, tinted by COLOR; without one it is flat COLOR. A surface with a
footing (*FOOTINGS*) gives the solid that footing, and one in *SURFACE-STRIKES* its strike kind."
  (let ((box (make-solid x0 y0 z0 x1 y1 z1 0 (surface-footing surface) (surface-strike surface)))
        (textures (and surface (or (surface-textures surface) (error "No surface called ~s." surface)))))
    (when solid (vector-push-extend box *solids*))
    (let ((location (vec (/ (+ (aref box 0) (aref box 3)) 2)
                         (/ (+ (aref box 1) (aref box 4)) 2)
                         (/ (+ (aref box 2) (aref box 5)) 2)))
          (scaling (vec (- (aref box 3) (aref box 0))
                        (- (aref box 4) (aref box 1))
                        (- (aref box 5) (aref box 2)))))
      ;; Its twin on the automap (automap.lisp).
      (add-map-piece container (// 'trial 'unit-cube) location (quat) scaling
                     (vec (aref box 0) (aref box 1) (aref box 2)) (vec (aref box 3) (aref box 4) (aref box 5))
                     :surface surface :color color)
      (enter (make-instance 'greybox
                            :color (vec4 (vx color) (vy color) (vz color) 1)
                            :face-textures textures
                            :location location
                            :scaling scaling)
             container))))
