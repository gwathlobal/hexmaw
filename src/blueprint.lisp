;;;; Level-block blueprints: a block drawn as text (data/blueprints/<name>.txt), built
;;;; into the .glb that blocks.lisp loads (data/blocks/<name>.glb). Its own small system,
;;;; hexmaw-blueprints, so tools/blueprint runs without Trial; the game builds a
;;;; stale block itself when it loads it (ENSURE-BLOCK). The format is in CLAUDE.md
;;;; ("Blueprints"); in short:
;;;;
;;;;   ; comment
;;;;   cells 3 3          footprint in 4 m cells, west-east then north-south
;;;;   storeys 1          5 m each
;;;;   ceiling 4          inside height of the top storey
;;;;   tags room start    for the generator, with WEIGHT
;;;;   material dais 0.58 0.47 0.30
;;;;   remap wall rock    draw what would be wall (border, lintels, plugs) in rock
;;;;   dress plinth stone trim along the walls, by rule (DRESS-PLAN)
;;;;   legend             one indented line per character: char action[, action...]
;;;;     % box 0 0.8 dais
;;;;   plan 0             storey 0, north up, to the next blank line
;;;;   #########nnnnnn#########
;;;;
;;;; A column is 0.5 m wide; a row is 1 m deep, except the first and last, the 0.5 m walls.

(defpackage #:hexmaw.blueprint
  (:use #:cl)
  (:export #:*cell-size* #:*storey-height* #:*connector-kinds* #:*lava-depth* #:*lava-surface* #:*water-surface* #:*shallow-depth*
           #:kind-liquid #:connector-sill #:*glass-designs* #:*pane-thickness* #:*prop-kinds* #:*decal-kinds*
           #:blueprint-error #:read-blueprint #:blueprint-names #:blueprint-path
           #:build-blueprint #:build-blueprints #:*build-blocks* #:ensure-block #:main))

(in-package #:hexmaw.blueprint)

(defparameter *cell-size* 4.0 "Blocks are whole cells this many metres across.")
(defparameter *storey-height* 5.0 "Storey K's floor is K times this many metres up.")
(defparameter *border* 0.5 "How thick the border walls and the floor and ceiling slabs are.")
(defparameter *max-riser* 0.45 "The most a stair step rises: the player's *STEP-HEIGHT*.")
(defparameter *connector-kinds* '(("door" 3.0 3.0) ("shrine" 3.0 3.0) ("narrow" 2.0 2.5) ("river" 7.0 3.5 3.0 :lava)
                                   ("stream" 3.0 3.5 3.0 :lava) ("high" 7.0 9.0) ("ice" 3.0 3.0)
                                   ("underwater" 3.0 3.0) ("canal" 7.0 3.5 3.0 :water)
                                   ("creek" 7.0 3.5 3.0 :water) ("rill" 3.0 3.5 3.0 :water)
                                   ("frozen" 7.0 3.5 3.0 :ice) ("slide" 3.0 3.5 3.0 :ice)
                                   ("window" 3.0 2.7 NIL NIL 1.2))
  "Each kind of doorway: its name, width and height in metres, and for a river the width of
its middle, between two banks, and what fills it: :LAVA, in a pit in the floor; :WATER, the
middle open down to deep water filling the storey below, which runs on through the wall under
it; or :ICE, a pit floored with ice. A stream's lava fills it wall to wall, no banks, and so
does a rill's water and a slide's ice.
Each kind joins only itself. One wider than a cell spans two and is centred on the boundary
between them. A high doorway joins the high blocks, two storeys tall: at 9 m it is as tall
as they are inside, so it runs on up through the storey above (^ in that plan). An ice
cave's ice doorways join only ice caves and the ice gates that lead into them. An underwater doorway, full of water, joins a flooded passage
to the cisterns at either end of it. A canal's doorway is a river's with deep water in
place of lava. A creek's is the same doorway in the caves, a network of its own, and a rill is
its narrow kind. A frozen river's is a river's with a channel of ice sunk in place of the lava,
and a slide is its narrow kind: the ice caves' river. A window is no doorway: its sixth value is
its sill, the wall standing under it, and it opens only between two blocks whose windows meet face to
face, never growing the level (windows.lisp), filled with bars, a pane of glass or a slit. A shrine is a door
the town leaves for a tame god's room (generate.lisp's ATTACH-SHRINES), which joins it by its own door.")

(defun connector-sill (name)
  "Metres of wall under a doorway of kind NAME: a window's sill, else 0."
  (or (sixth (assoc name *connector-kinds* :test #'string-equal)) 0))
(defparameter *prop-kinds*
  '(("urn" :height 0.8 :solid 0.3 :material "stone" :debris :clay)
    ("amphora" :height 1.2 :solid 0.25 :material "stone" :debris :clay)
    ("crate" :height 0.9 :solid 0.45 :material "beam" :debris :wood)
    ("barrel" :height 1.0 :solid 0.35 :material "beam" :debris :wood)
    ("bones" :height 0.35)
    ("skulls" :height 0.5)
    ("candles" :height 0.45 :light (1.5 1.0 0.48 7.0))   ; a lamp: its colour and reach (props.lisp)
    ("brazier" :height 0.95 :solid 0.35 :material "stone" :fire 0.8)
    ("rubble" :height 0.45)
    ("stump" :height 1.1 :solid 0.35 :material "stone")
    ("sacks" :height 0.6)
    ("tree" :height 1.9 :solid 0.3 :material "stone")
    ;; The caves' (art/props/cave-*.png): a scatter's, and the glowing growths a cave's torches
    ;; become (props.lisp's ADD-CAVE-GLOW), each with a lamp of its :GLOW colour.
    ("stalagmite" :height 1.6 :solid 0.3 :material "rock")
    ("stalagmites" :height 0.9 :solid 0.35 :material "rock")
    ("boulder" :height 0.8 :solid 0.4 :material "rock")
    ("stones" :height 0.45)
    ("mushrooms" :height 0.5)
    ("glowcaps" :height 0.6 :glow (0.25 0.95 0.7))
    ("crystals" :height 0.9 :glow (0.55 0.35 1.0))
    ("roots" :height 0.8)
    ;; Hanging from a cave's roof, their point on the ceiling (HANGS): stalactites, a drip of rock and
    ;; roots trailing down. A stalactite's tip drips (props.lisp's drips).
    ("stalactite" :height 1.4 :hangs T :drips T)
    ("stalactites" :height 0.9 :hangs T :drips T)
    ("drip" :height 0.5 :hangs T :drips T)
    ("hanging-roots" :height 0.8 :hangs T)
    ;; The ice caves' (art/props/ice-*.png): the `ice` scatter's, and the glowing crystals their
    ;; torches become. Their icicles don't drip: the cold is the point.
    ("ice-shards" :height 0.3)
    ("ice-chunks" :height 0.55)
    ("frozen-skull" :height 0.45)
    ("frozen-ribs" :height 0.5)
    ("ice-crystals" :height 1.0 :glow (0.45 0.8 1.0))
    ("frost-crystals" :height 0.5 :glow (0.4 0.75 1.0))
    ("frosted-stones" :height 0.45)
    ("frozen-helm" :height 0.5)
    ("icicle" :height 1.2 :hangs T)
    ("icicles" :height 0.8 :hangs T)
    ("ice-drip" :height 0.45 :hangs T)
    ("icicle-fringe" :height 0.6 :hangs T)
    ;; Cressets, iron fire bowls on corbels high on the walls (art/props/cressets-*.png, the `cresset`
    ;; action): each bowl with the torch's flame in three fires, a lamp and embers of its colour.
    ("cresset-1-fire" :height 1.0 :placed T :fire 0.8 :light (1.7 1.0 0.45 9.0))
    ("cresset-1-green" :height 1.0 :placed T :fire 0.8 :light (0.6 1.5 0.5 9.0) :embers :wildfire)
    ("cresset-1-blue" :height 1.0 :placed T :fire 0.8 :light (0.55 0.85 1.9 9.0) :embers :frost)
    ("cresset-2-fire" :height 1.0 :placed T :fire 0.8 :light (1.7 1.0 0.45 9.0))
    ("cresset-2-green" :height 1.0 :placed T :fire 0.8 :light (0.6 1.5 0.5 9.0) :embers :wildfire)
    ("cresset-2-blue" :height 1.0 :placed T :fire 0.8 :light (0.55 0.85 1.9 9.0) :embers :frost)
    ("cresset-3-fire" :height 1.0 :placed T :fire 0.8 :light (1.7 1.0 0.45 9.0))
    ("cresset-3-green" :height 1.0 :placed T :fire 0.8 :light (0.6 1.5 0.5 9.0) :embers :wildfire)
    ("cresset-3-blue" :height 1.0 :placed T :fire 0.8 :light (0.55 0.85 1.9 9.0) :embers :frost)
    ;; The gods' idols, standing by their statues (art/pantheon/idol-*.png, pantheon.lisp): the Cinder
    ;; Sun's bronze censer, its coals the altar's light; the Chained King's iron vigil lantern, its
    ;; flame cold.
    ("censer" :height 1.35 :fire 0.45 :light (2.0 1.05 0.45 9.0))
    ("lantern" :height 1.95 :light (0.8 1.0 1.8 9.0))
    ;; The Halved Coin's brass oil-lamp stand, three small flames in its dish.
    ("lamp-stand" :height 1.95 :light (1.7 1.25 0.6 9.0))
    ;; The Black Sun's offering stand, an obsidian disc ringed by crimson candles.
    ("sun-stand" :height 1.95 :light (2.0 0.4 0.3 9.0))
    ;; The Wyrm's bronze serpent brazier, its fire venom green.
    ("serpent-brazier" :height 1.95 :light (0.7 1.8 0.5 9.0))
    ;; The Crown of Fangs' iron stand, a crown of fangs held up with fire burning in it.
    ("crown-stand" :height 1.95 :fire 0.6 :light (2.0 0.85 0.4 9.0))
    ;; The bosses' lairs' own dressing (art/lair/), never solid, so it's never in a fight's way. The Rift
    ;; Lord's: those his rifts put down inside the stone.
    ("knight-in-floor" :height 0.85)
    ("arm-in-floor" :height 0.65)
    ("mask-heap" :height 0.5)
    ("boots" :height 0.65)
    ;; The pit's, the Ogre Warlord's and Imp Overlord's den: what brutes who eat and smash leave.
    ("gnawed-bones" :height 0.75)
    ("crushed-armour" :height 0.5)
    ("skull-pole" :height 1.75)
    ("hide-bed" :height 0.75)
    ;; The Black Knight's: the Deepwardens' last guard post, whose champion turned to serve what he was
    ;; set to contain. The graves of the Wardens who came for him, their lantern broken, and the things
    ;; he took off.
    ("grave-marker" :height 1.25)
    ("broken-lantern" :height 0.7)
    ("open-lock" :height 0.6)
    ("folded-cloak" :height 1.0)
    ;; The High Acolyte's: the red robes' burning hall, what they burnt captives on and what is left.
    ("burnt-stake" :height 1.95)
    ("ash-heap" :height 0.5)
    ("grey-robes" :height 0.6)
    ("firewood" :height 0.8)
    ;; The Archnecromancer's crypt, whose keeper he was: candles burning green by each bier (a lamp each), the
    ;; dead's shoes in a row, his own coffin, his spades.
    ("corpse-candles" :height 0.95 :light (0.45 1.35 0.5 6.0))
    ("dead-shoes" :height 0.35)
    ("open-coffin" :height 1.95)
    ("grave-tools" :height 1.25)
    ;; The Harpy Queen's nest: what she wove, laid, stole and dropped.
    ("nest-eggs" :height 1.5)
    ("nest-hatched" :height 1.15)
    ("hoard" :height 0.8)
    ("dropped-armour" :height 0.7)
    ("feather-drift" :height 0.4)
    ;; The Storm Wraith's: a shrine of the Bolt whose priests called the storm down and were torn apart by it.
    ("storm-bell" :height 1.5)
    ("lightning-rods" :height 1.95)
    ("empty-wrappings" :height 0.95)
    ("empty-robe" :height 0.5)
    ;; The Arc Hierophant's: a blind order that kept lightning in water and copper. One jar in it still holds some.
    ("storm-jar" :height 1.1 :light (1.3 1.05 0.4 5.0))
    ("dead-jars" :height 1.15)
    ("old-crowns" :height 0.85)
    ("needle-stand" :height 1.15)
    ;; The Winter Crone's: her guests' things. She can't bear to be alone, and nobody she took in ever left.
    ("supper-table" :height 1.2)
    ("boots-in-a-row" :height 0.5 :row ("boots-1" "boots-2" "boots-3" "boots-4" "boots-5") :gap 0.3)
    ("boots-1" :height 0.5) ("boots-2" :height 0.4) ("boots-3" :height 0.35) ("boots-4" :height 0.25) ("boots-5" :height 0.2)
    ("frozen-packs" :height 1.0)
    ("dead-lanterns" :height 0.75)
    ;; The Mother Root's: the yard of those who grew her. Seed pods hang from the roof, their light let down to the
    ;; black sun (radius and lift, as SUN-CRYSTALS').
    ("blood-buckets" :height 0.95)
    ("garden-tools" :height 1.7)
    ("cut-roots" :height 0.9)
    ("seed-pots" :height 0.42 :row ("seed-pot-1" "seed-pot-2" "seed-pot-3" "seed-pot-4" "seed-pot-5") :gap 0.36)
    ("seed-pot-1" :height 0.42) ("seed-pot-2" :height 0.28) ("seed-pot-3" :height 0.42) ("seed-pot-4" :height 0.28) ("seed-pot-5" :height 0.38)
    ;; The town's market, the Free Company's stall.
    ("awning-post" :height 1.76)    ; to the tie beams of its frame
    ("scales" :height 0.65)
    ("cloth-bolts" :height 0.45)
    ("bottles" :height 0.42)
    ("food" :height 0.36)
    ("blades" :height 0.5)
    ("strongbox" :height 0.42)
    ("veg-basket" :height 0.5)
    ;; And its training yard, the Deepwardens': what is there to be struck stands in the way, and can be.
    ("training-dummy" :height 1.85 :solid 0.3 :material "beam")
    ("hacked-dummy" :height 1.75 :solid 0.3 :material "beam")
    ("pell" :height 1.8 :solid 0.25 :material "beam")
    ("practice-rack" :height 1.55)
    ("water-stool" :height 0.95)
    ("training-bench" :height 0.8)
    ("straw-bales" :height 0.9)
    ;; And its barracks, the watch's: the stove its light.
    ("stove" :height 1.2 :solid 0.32 :light (1.7 0.8 0.3 8.0))
    ("stool" :height 0.48)
    ("foot-chest" :height 0.55)
    ("foot-chest-open" :height 0.72)
    ("log-pile" :height 0.6)
    ("dice-game" :height 0.28)
    ("supper" :height 0.42)
    ;; And its temple, the Ashen Temple's: what people bring there, low and by the walls, since the nave is narrow.
    ("candle-stubs" :height 0.32 :light (1.4 0.92 0.42 7.0))
    ("offering-bread" :height 0.42)
    ("offering-shoe" :height 0.36)
    ("offering-helm" :height 0.5)
    ;; A faction's camp. Its fire stands in a pit of coals (a blueprint's `coals`), ringed with stones.
    ("campfire" :height 1.2 :placed T :fire 0.3 :light (2.6 1.35 0.5 9.5)
     :ring ("fire-stone-1" "fire-stone-2" "fire-stone-3" "fire-stone-2" "fire-stone-1" "fire-stone-3" "fire-stone-1"
            "fire-stone-2" "fire-stone-3") :radius 0.72)
    ("fire-stone-1" :height 0.2 :placed T) ("fire-stone-2" :height 0.24 :placed T) ("fire-stone-3" :height 0.14 :placed T)
    ("barricade" :height 1.15 :solid 0.35 :material "beam")
    ;; What the chamber's pasts left (data/blueprints/chamber*.txt): goods on racks, each a thing of its own, a jar burst
    ;; and its grain gone grey, a man dead behind his table, a traveller's figure, a bucket a leak still drips into (:LEAK).
    ("shelf-jars" :height 0.42 :row ("shelf-jar-1" "shelf-jar-2" "shelf-jar-3" "shelf-jar-5") :gap 0.24)
    ("shelf-jars-2" :height 0.42 :row ("shelf-jar-3" "shelf-jar-4" "shelf-jar-2") :gap 0.28)
    ("shelf-boxes" :height 0.4 :row ("shelf-box-1" "shelf-box-2" "shelf-box-4") :gap 0.35)
    ("shelf-boxes-2" :height 0.4 :row ("shelf-box-3" "shelf-box-2") :gap 0.38)
    ("shelf-jar-1" :height 0.42) ("shelf-jar-2" :height 0.42) ("shelf-jar-3" :height 0.42) ("shelf-jar-4" :height 0.42) ("shelf-jar-5" :height 0.42)
    ("shelf-box-1" :height 0.4) ("shelf-box-2" :height 0.4) ("shelf-box-3" :height 0.4) ("shelf-box-4" :height 0.4)
    ("smashed-jar" :height 0.7)
    ("last-defender" :height 0.95)
    ("broken-weapons" :height 0.4)
    ("wayside-figure" :height 1.15 :solid 0.25 :material "stone")
    ("drip-bucket" :height 0.45 :leak T)
    ("pale-fungus" :height 0.5)
    ;; The cistern's: a chain from the roof and the bucket on its end, two pieces, for a strip's cell is 2 m tall at most;
    ;; and what lies at the bottom.
    ("bucket-chain" :height 1.9 :hangs T :ends "well-bucket")
    ("well-bucket" :height 1.9 :hangs T :drips T)
    ;; The library's (the balcony room).
    ;; The cell's pasts'.
    ("straw-bed" :height 0.4) ("slop-bucket" :height 0.55) ("dead-fire" :height 0.3) ("floor-shackles" :height 0.3)
    ("fallen-books" :height 0.3) ("fallen-books-2" :height 0.34) ("fallen-pages" :height 0.15) ("book-stack" :height 0.45)
    ("open-book" :height 0.32) ("inkwell" :height 0.26)
    ("drowned-one" :height 0.85)
    ("sunken-things" :height 0.45)
    ("camp-pot" :height 0.5)
    ("water-bowl" :height 0.2)
    ("pack" :height 0.65)
    ("drying-boots" :height 0.6)
    ;; What whoever holds the camp has brought (ADD-PROP, encounters.lisp's CAMP-HOLDER): a light, and something on a crate.
    ("holder-light" :height 1.95 :by-holder ((:ashen-temple . "censer") (:deepwardens . "lantern") (:free-company . "lamp-stand")))
    ("holder-thing" :height 0.5 :by-holder ((:ashen-temple . "candle-stubs") (:deepwardens . "supper") (:free-company . "dice-game")))
    ("seed-pods" :height 1.9 :hangs T :glow (1.5 0.9 0.35 8.0 -3.6))
    ;; ICE-CRYSTALS again, their light reaching further and from higher (radius and lift, ADD-PROP), up to the black sun.
    ("sun-crystals" :height 1.0 :glow (0.7 1.2 1.5 9.5 2.0)))
  "The props a blueprint's `prop NAME` stands on the floor (props.lisp draws them): each its
HEIGHT in metres (its picture's, standing on the floor: tools/assemble_props.py), and for one that
blocks the way SOLID, the half-width of the box round it, as high as it is, in MATERIAL (what a
blow on it strikes): solid and never drawn (SOLID-HIDDEN-P). One with no SOLID is walked through.
One with GLOW gives light: a lamp of that colour, and its brightest texels drawn unlit. One that HANGS
hangs from the ceiling over its point, its picture stored upside down in the strip (its root on the
cell's bottom: tools/assemble_props.py --flip), and one that DRIPS lets fall drops of water. One
PLACED stands exactly where it is put (a cresset's bowl, on its slab), not moved clear of the walls.
One with LIGHT (R G B RADIUS) has a flickering lamp (a hanging one's near its foot), and one with FIRE burns
(embers, of its EMBERS spark ramp if it names one, a brazier's lamp, in its LIGHT if it has one, and a
crackle) from that share of its height up from its foot.")

(defun split-choice (string)
  "STRING's names between bars: `a|b|c` is (\"a\" \"b\" \"c\"), a plain name a list of itself."
  (loop with start = 0
        for bar = (position #\| string :start start)
        collect (subseq string start bar)
        while bar do (setf start (1+ bar))))

(defun prop-hangs-p (name)
  (getf (rest (assoc name *prop-kinds* :test #'string-equal)) :hangs))

(defparameter *decal-kinds* '("moss" "crack" "chain" "plaque" "seep" "handprint" "roots" "scorch" "veins" "lichen"
                               "hoarfrost" "frozen-seep" "ice-cracks" "skull-in-ice" "hand-in-ice"
                               "knight-in-wall" "arm-in-wall" "face-in-wall" "brass-masks"
                               "carcass" "trophies" "crater" "claw-marks"
                               "beaten-shield" "hung-helms" "watch-tally" "hung-keys" "broken-crown" "broken-chain"
    "burnt-shadow" "burnt-shadow-kneeling" "cold-censer" "shackles"
    "sealed-niche" "shroud-niche" "broken-niche" "name-plates"
    "droppings" "droppings-narrow" "perch"
    "prayer-strips" "prayer-strips-torn" "lightning-burst" "prayer-strips-left" "prayer-strips-torn-left"
    "copper-wire" "sewn-face" "sewn-face-old"
    "guest-in-ice" "guest-in-ice-2" "guest-in-ice-3" "frozen-coats"
    "dead-roots" "dead-roots-2" "taken-armour" "taken-wheel" "taken-door"
    "price-board" "jar-shelf" "target" "target-torn" "practice-arms"
    "spear-rack" "cloaks" "watch-horn" "ash-hands" "ash-hands-few" "name-tags"
    "day-marks" "camp-gear" "arrows-in-wall" "scratched-prayers" "scratched-prayers-2"
    "tide-mark" "walled-doorway" "barred-hatch")
  "The decals a blueprint's `decal NAME Y` lays on a wall (decals.lisp draws them), in the order of
their strip (tools/assemble_props.py): moss, a crack, a chain with a manacle, a bronze plaque, a seep
of damp, a bloody handprint, hanging roots, a scorch mark, the caves' mineral veins and lichen, and the
ice caves' hoarfrost, frozen seep, cracks in the ice, and a skull and a hand frozen in it; and the Rift Lord's lair's
dead set in the stone and hung brass masks, and the pit's hung carcass, nailed trophies, crater and
claw marks, and the fallen Warden's: shields and helms he took, his tally of the watch, keys, the
chained king's crown broken, a snapped chain; and the High Acolyte's: shadows burnt into the wall, a cold
censer, shackles; and the Archnecromancer's: burial niches, sealed, filled and broken open from inside, and
name plates scraped bare; and the Harpy Queen's: droppings under her perches; and the
Storm Wraith's: prayer strips still streaming in a wind long gone (-LEFT, the other way), lightning burnt
into the stone; and the Arc Hierophant's: copper wire down its pillars, faces with their eyes sewn shut; and the Winter Crone's: her guests, standing in the ice, and their coats; and the Mother Root's:
her old dead roots, and what they carried up the walls;
and the town's: the market's price board and shelves, the yard's
targets and practice arms, the barracks' spears, cloaks and horn,
the temple's handprints and name tags, a camp's
tally of days and hung gear.")

(defparameter *scatter-sets*
  '(("cave" (("stones" 3) ("mushrooms" 3) ("roots" 2))
     ("glowcaps" "crystals")
     (("stalactite" 2) ("stalactites" 2) ("drip" 2) ("hanging-roots" 1))
     (("moss" 3 0.15) ("veins" 2 0.9) ("lichen" 2 0.6) ("seep" 2 1.6) ("roots" 1 2.0) ("crack" 1 0.7)))
    ;; A cave with lava: rock only, nothing that grows, and no glowing clumps, the lava being its light.
    ;; No solid props in either: a stalagmite by rule kept narrowing some passage below a knight's or
    ;; an ogre's width (stalagmites and the boulder are there to place by hand).
    ("lava" (("stones" 1)) ()
     (("stalactite" 1) ("stalactites" 2) ("drip" 2))
     (("veins" 3 0.9) ("crack" 2 0.7)))
    ;; The ice caves': ice and frozen remains, glowing ice crystals, icicles, frost. Only on snow
    ;; (its sixth, the floors it takes): never the slick ponds and sheets, nor an ice gate's rock half.
    ("ice" (("ice-shards" 3) ("ice-chunks" 2) ("frosted-stones" 2) ("frozen-skull" 1) ("frozen-ribs" 1) ("frozen-helm" 1))
     ("ice-crystals" "frost-crystals")
     (("icicle" 2) ("icicles" 3) ("ice-drip" 1) ("icicle-fringe" 2))
     (("hoarfrost" 3 0.2) ("frozen-seep" 2 0.6) ("ice-cracks" 2 0.9) ("skull-in-ice" 1 1.1) ("hand-in-ice" 1 0.9))
     ("snow")))
  "What a blueprint's `scatter SET [SHARE SKIP]` stands along its walls (SCATTER-SPOTS): each set's
props with their weights (then its hanging ones, HANG-SPOTS, and its decals with their weights and
heights, DECAL-SPOTS), then its glowing ones, if it has any: one spot in five (at least one a
storey) is a glowing clump instead, never left out, the room's light. SHARE percent of the floor cells beside
a wall (18 by default) get one, none beside another or near a doorway, and *HANG-SHARE* percent of
the open floor cells a hanging one over them (only those whose tip stays *HANG-CLEARANCE* over the
floor), none beside another, the solid ones only with room round them; each is left out
SKIP percent of the time on a generated level (40), as a prop's SKIP is. A sixth, if given, is the
floor materials it takes (SCATTER-FLOOR-P): its props, hangings and decals only by those.")

(defun scatter-floor-p (blueprint actions)
  "True if a cell of ACTIONS has a floor BLUEPRINT's scatter set takes (the set's sixth, any if none)."
  (let ((floors (sixth (assoc (first (scatter blueprint)) *scatter-sets* :test #'string-equal))))
    (or (null floors)
        (member (remapped blueprint (or (second (action :floor actions)) "floor")) floors :test #'string-equal))))

(defparameter *glass-designs* '(("lancet-flame" 1.0 2.5) ("lancet-frost" 1.0 2.5) ("lancet-storm" 1.0 2.5)
                                 ("rose-maw" 2.0 2.0)
                                 ("quarry" 1.0 1.5)
                                 ;; The settlement's factions' (settlement.lisp).
                                 ("lancet-ash" 1.0 2.5) ("lancet-warden" 1.0 2.5) ("company" 1.0 1.5)
                                 ;; The town's watch's (banner.lisp): the slot, given the design of the
                                 ;; faction holding it, the Company's or one of these.
                                 ("watch-window" 1.0 1.5) ("watch-ash" 1.0 1.5) ("watch-warden" 1.0 1.5)
                                 ;; The augury shrines' slots (augury.lisp), each given its design as the
                                 ;; block is placed: a boss, true or false, and a second power.
                                 ("augury-kind" 1.0 2.5) ("augury-power" 1.0 1.5)
                                 ;; What they are given.
                                 ("augury-imp" 1.0 2.5) ("augury-acolyte" 1.0 2.5) ("augury-knight" 1.0 2.5)
                                 ("augury-harpy" 1.0 2.5) ("augury-necromancer" 1.0 2.5) ("augury-ogre" 1.0 2.5)
                                 ("augury-gale-wraith" 1.0 2.5) ("augury-riftwalker" 1.0 2.5) ("augury-rime-hag" 1.0 2.5)
                                 ("augury-arc-votary" 1.0 2.5) ("augury-bloodroot" 1.0 2.5)
                                 ("augury-fire-volley" 1.0 1.5) ("augury-skull-barrage" 1.0 1.5)
                                 ("augury-grave-circle" 1.0 1.5) ("augury-shockwave" 1.0 1.5) ("augury-tornado" 1.0 1.5)
                                 ("augury-summon" 1.0 1.5) ("augury-blink" 1.0 1.5))
  "Each stained-glass design a window may hold (glass.lisp): its name and its pane's width and
height in metres. Its texture is laid on the pane at 64 texels a metre, so the window drawn for
it is exactly that wide.")
(defparameter *glass-min-sill* 1.0
  "The lowest a window's sill may be: higher than any creature steps, so a broken window never
opens a walk and the nav grid never changes.")
(defparameter *pane-thickness* 0.2
  "How thick a pane's solid is: 0.1 m lets a line tested every 0.1 m step through it.")
(defparameter *default-ceiling* 4.0)
(defparameter *torch-height* 2.4 "Where T puts a torch's flame, above the storey's floor.")
(defparameter *torch-inset* 0.3
  "How far into the room a torch drawn on a border wall goes; ADD-TORCH stands it off the wall.")
(defparameter *cresset-designs* '(1 2 3) "The cressets' bowls (*PROP-KINDS*' cresset-<n>-<fire>).")
(defparameter *cresset-fires* '("fire" "fire" "green" "blue")
  "What a cresset burns, rolled from where it stands: each as likely as its share of this list.")
(defparameter *cresset-reach* 0.85 "How far a cresset's corbel stands out from its wall, its top slab.")
(defparameter *cresset-half* 0.4 "Half the width of a cresset's top slab along its wall.")
(defparameter *cresset-slab* 0.12 "How thick a cresset's top slab is.")
(defparameter *cresset-corbel* 0.5 "How far out and how far down the prism under a cresset's slab reaches.")
(defparameter *cresset-tall* 2.0 "How far a cresset's fire reaches over its slab: the bowl and its flame (props.lisp).")
(defparameter *cresset-bowl-out* 0.5
  "How far out from its wall a cresset's bowl stands: well in from its slab's front edge, since its picture
turns to face the camera and, seen aslant, a foot at the edge hung past it; but no less than half the bowl's
width (its picture reaches 0.5 m either side), so the picture never turns into the wall.")

(defun cresset-choice (design &optional fire)
  "The prop choice a cresset of DESIGN stands: its bowl with each of *CRESSET-FIRES*, or FIRE alone."
  (format NIL "~{cresset-~d-~a~^|~}" (loop for f in (if fire (list fire) *cresset-fires*) collect design collect f)))

(defparameter *lava-depth* 0.4 "Metres a lava pit's floor lies below the storey's floor: less than a step.")
(defparameter *lava-surface* 0.1 "Metres the lava's surface lies below the storey's floor.")
(defparameter *shallow-depth* 0.45
  "Metres a ford's shallows pit sinks below the floor: its water, to *WATER-SURFACE* under the
floor, is then 0.15 m deep and level with deep water's in the storey below.")
(defparameter *water-surface* 0.3
  "Metres deep water's surface lies below the floor of the storey above it: the ledge round a
pool stands this far out of the water, within a step.")
(defparameter *materials*
  '(("floor" 0.45 0.42 0.38) ("wall" 0.62 0.6 0.56) ("timber" 0.35 0.25 0.18) ("books" 0.3 0.22 0.16) ("ceiling" 0.32 0.31 0.3) ("stair" 0.4 0.46 0.56)
    ("lava" 1.0 0.45 0.1) ("coals" 0.8 0.3 0.1) ("barrier" 0.5 0.5 0.5) ("groove" 1.0 0.45 0.1) ("water" 0.2 0.36 0.45) ("shallows" 0.25 0.42 0.5) ("ice" 0.72 0.86 0.95)
    ("ice-rock" 0.55 0.68 0.78) ("snow" 0.78 0.82 0.86) ("phantom" 0.85 0.55 0.95) ("phantom-false" 0.85 0.55 0.95))
  "The colours every blueprint has; its MATERIAL lines add to them or replace them.")

(defparameter *dress-features*
  '(("plinth" (0.3 0.08) height depth)
    ("cornice" (0.5 0.25 0) height depth roof)
    ("pilasters" (4.0 0.5 0.2 0.0) spacing width depth offset)
    ("ribs" (0.25 8.0 0.0) height span corbel)
    ("coping" (0.06 0.5) height depth)
    ("band" (4.5 0.5 0.2) y height depth)
    ("columns" (0.75 0.75 0.25 0.6) base cap out drop))
  "What a blueprint's dress lines may add (DRESS-PLAN), each with its numbers' defaults and names.
A plinth runs along the foot of every wall, HEIGHT tall and DEPTH out from it, and is drawn only
(no collision), so the nav grid never sees it. A cornice runs under the ceiling, HEIGHT tall,
DEPTH out, and over a doorway whose lintel reaches it; it is solid, but above every head; with ROOF
(the word, or 1) only under the block's roof, none under a gallery's or walkway's slab (where cornices
of other heights met it, stepped, in a tall room). Both
wrap round a pillar's corners. Pilasters stand from floor to ceiling every SPACING metres along
walls, OFFSET plus whole SPACINGs from the block's corner, WIDTH wide and DEPTH out, solid; never
by a torch, nor on a wall too short for one. Coping runs along every edge of floor
over an open cell (a canal's channel), DEPTH into the floor and HEIGHT over it, drawn only: a
row is a metre deep, too deep for a band of floor slabs along the edge. Ribs join two pilasters facing each other across at
most SPAN metres of floor under one ceiling: a beam their width, HEIGHT deep under the ceiling,
resting on both (they stop under it) and running on into the walls, the cornice broken round it.
Under a 3 m ceiling it must leave the ogre its 2.7 m. Columns (DRESS-COLUMNS) give every free-standing
pillar a base on its floor, BASE tall and OUT wider every way, solid, of MATERIAL-base, and a capital
CAP tall, DROP under the roof (so the cornice caps it), OUT wider, drawn only, of MATERIAL-cap: a
block's looks give them their carving.")

(defparameter *pilaster-torch-reach* 1.0
  "How far along a wall from a torch's cell no pilaster stands: ADD-TORCH stands a torch off the
nearest wall, which a pilaster would become.")

(defun root () (asdf:system-source-directory :hexmaw-blueprints))

(defun blueprint-path (name)
  (merge-pathnames (format NIL "data/blueprints/~(~a~).txt" name) (root)))

(defun block-output-path (name)
  (merge-pathnames (format NIL "data/blocks/~(~a~).glb" name) (root)))

(defun blueprint-names ()
  "Every blueprint's name, sorted."
  (sort (mapcar #'pathname-name (directory (merge-pathnames "data/blueprints/*.txt" (root))))
        #'string<))

;;; Errors point at the file, line and column.

(define-condition blueprint-error (error)
  ((file :initarg :file :initform NIL :reader error-file)
   (line :initarg :line :initform NIL :reader error-line)
   (column :initarg :column :initform NIL :reader error-column)
   (message :initarg :message :reader error-message))
  (:report (lambda (c s)
             (format s "~@[~a:~]~@[~d:~]~@[~d:~] ~a"
                     (and (error-file c) (file-namestring (error-file c)))
                     (error-line c) (error-column c) (error-message c)))))

(defvar *file* NIL "The blueprint being read, for errors.")

(defun fail (line column control &rest args)
  (error 'blueprint-error :file *file* :line line :column column
                          :message (apply #'format NIL control args)))

;;; Reading.

(defclass blueprint ()
  ((name :initarg :name :accessor name)
   (path :initarg :path :initform NIL :accessor path)
   (cells :initform NIL :accessor cells :documentation "(WIDTH DEPTH) in cells.")
   (storeys :initform 1 :accessor storeys)
   (ceiling-height :initform *default-ceiling* :accessor ceiling-height)
   (tags :initform () :accessor tags)
   (weight :initform 1 :accessor weight)
   (grid-free :initform NIL :accessor grid-free :documentation "True to skip the grid checks.")
   (mirror :initform NIL :accessor mirror :documentation "True to also build <name>-mirror.")
   (materials :initform (copy-tree *materials*) :accessor materials)
   (remaps :initform () :accessor remaps
           :documentation "(FROM . TO) material names: the block draws TO wherever it would draw FROM.")
   (dress :initform () :accessor dress
          :documentation "The trim the dressing pass adds (DRESS-PLAN): (FEATURE MATERIAL . NUMBERS) each.")
   (lips :initform NIL :accessor lips
         :documentation "True to give each doorway a ragged lip of its border wall's material (DOOR-LIPS).")
   (looks :initform () :accessor looks
          :documentation "(NAME (FROM . TO) ...) each: a look the block may be placed in, drawing TO for FROM (PLACE-BLOCK rolls one, or none).")
   (pasts :initform () :accessor pasts
          :documentation "Other blueprints a generated level may build in this one's place, the same room with another past (BLOCK-PAST, blocks.lisp).")
   (scatter :initform NIL :accessor scatter
            :documentation "(SET SHARE SKIP): props of *SCATTER-SETS*' SET along the walls (SCATTER-SPOTS), or NIL.")
   (legend :initform (make-hash-table) :accessor legend
           :documentation "Character -> (line . actions), for the characters this file defines.")
   (plans :initform () :accessor plans :documentation "One plan per storey, storey 0 first.")))

(defclass plan ()
  ((storey :initarg :storey :reader storey)
   (rows :initarg :rows :reader rows :documentation "A vector of strings, north first.")
   (line :initarg :line :reader line :documentation "The line its first row is on.")))

(defun blank-p (string)
  (every (lambda (c) (member c '(#\Space #\Tab))) string))

(defun words (string)
  (loop with start = 0
        for space = (position-if (lambda (c) (member c '(#\Space #\Tab))) string :start start)
        for word = (subseq string start space)
        unless (string= word "") collect word
        while space do (setf start (1+ space))))

(defun strip-comment (string)
  (subseq string 0 (position #\; string)))

(defun parse-number (word line)
  (unless (and word (plusp (length word))
               (every (lambda (c) (find c "0123456789.-+")) word)
               (some #'digit-char-p word))
    (fail line NIL "Expected a number, got ~s." word))
  (let ((value (let ((*read-default-float-format* 'single-float)
                     (*read-eval* NIL))
                 (read-from-string word))))
    (unless (realp value) (fail line NIL "Expected a number, got ~s." word))
    (float value 1f0)))

(defun parse-count (word line)
  (let ((n (parse-number word line)))
    (unless (and (= n (round n)) (plusp n)) (fail line NIL "Expected a whole number, got ~s." word))
    (round n)))

(defun parse-direction (word line)
  (or (cdr (assoc word '(("north" . :north) ("east" . :east) ("south" . :south) ("west" . :west))
                  :test #'string-equal))
      (fail line NIL "Expected north, east, south or west, got ~s." word)))

(defun parse-height (word line)
  "A height above the storey's floor, or :TOP for the storey's top."
  (if (string-equal word "top") :top (parse-number word line)))

(defparameter *npc-conditions* '("thriving" "besieged" "sacked")
  "The conditions a settlement may be in, which an npc or spawn may be limited to.")

(defun parse-conditions (words line)
  "WORDS as a list of (CONDITION PERCENT): \"sacked:50\" is there half the time when sacked."
  (loop for word in words
        collect (let* ((colon (position #\: word))
                       (name (string-downcase (subseq word 0 colon)))
                       (percent (if colon (parse-number (subseq word (1+ colon)) line) 100)))
                  (unless (member name *npc-conditions* :test #'string=)
                    (fail line NIL "No settlement condition ~s; there are ~{~a~^, ~}." name *npc-conditions*))
                  (unless (<= 0 percent 100)
                    (fail line NIL "A condition's chance is a percent, 0 to 100, not ~a." percent))
                  (list name (round percent)))))

(defun conditions-name (conditions)
  "CONDITIONS as they stand in an empty's name: thriving+sacked50, or all for none."
  (if conditions
      (format NIL "~{~a~^+~}" (loop for (name percent) in conditions
                                     collect (if (= percent 100) name (format NIL "~a~d" name percent))))
      "all"))

(defun parse-action (words line)
  (destructuring-bind (op &rest args) words
    (flet ((arg (n) (or (nth n args) (fail line NIL "~a needs more arguments." op))))
      (cond ((string-equal op "wall") (list :wall (or (first args) "wall")))
            ((string-equal op "floor") (list :floor (or (first args) "floor")))
            ((string-equal op "open") (list :open))
            ((or (string-equal op "box") (string-equal op "deco"))
             (list (if (string-equal op "box") :box :deco)
                   (parse-height (arg 0) line) (parse-height (arg 1) line) (or (third args) "wall")))
            ((string-equal op "awning")
             ;; awning EAVE RIDGE [HEM]: a tent roof of canvas over every cell drawn with it, whatever their
             ;; characters (AWNING-FACES), its edges hanging to HEM (0.3 m under the eave).
             (let ((eave (parse-number (arg 0) line)) (ridge (parse-number (arg 1) line)))
               (unless (< eave ridge) (fail line NIL "An awning's ridge is over its eave."))
               (list :awning eave ridge (if (third args) (parse-number (third args) line) (- eave 0.3)))))
            ((string-equal op "legs")
             ;; legs Y1 [MATERIAL OUT]: a thin leg, drawn only, from the floor to Y1 at each corner of the rectangle
             ;; of cells drawn with it, whatever their characters, OUT past its corner (-0.05: in under a table's top).
             (list :legs (parse-number (arg 0) line) (or (second args) "beam")
                   (if (third args) (parse-number (third args) line) -0.05)))
            ((string-equal op "bookcase")
             ;; bookcase DIR [HEIGHT]: a bookcase facing DIR along the wall behind the rectangle of cells drawn with it, off
             ;; the wall's skirting, which runs on behind it (BOOKCASE-BOXES). HEIGHT a multiple of *SHELF* (2.5).
             (list :bookcase (parse-direction (arg 0) line) (if (second args) (parse-number (second args) line) 2.5)))
            ((string-equal op "toppled")
             ;; toppled DIR [MATERIAL]: a table on its side over the rectangle of cells drawn with it, its top toward DIR and
             ;; its legs sticking out behind, solid as high as it stands (*TOPPLED-HEIGHT*).
             (list :toppled (parse-direction (arg 0) line) (or (second args) "timber")))
            ((string-equal op "nudge")
             ;; nudge DX DZ: what stands in these cells (boxes, legs, a toppled table, a prop), moved that many metres off the grid:
             ;; furniture stood against a wall, off it by more than its skirting is deep, which runs on behind it (DRESS-PLAN).
             (list :nudge (parse-number (arg 0) line) (parse-number (arg 1) line)))
            ((string-equal op "phantom")
             ;; phantom Y0 Y1 [false]: an invisible platform from Y0 to Y1 over the storey's floor,
             ;; solid but never drawn, its edges outlined by stars (phantoms.lisp); FALSE, the stars
             ;; alone with nothing under them. Its piece is named phantom_<n> or phantom-false_<n>.
             (list :phantom (parse-height (arg 0) line) (parse-height (arg 1) line)
                   (and (third args) (string-equal (third args) "false"))))
            ((string-equal op "hang")
             ;; hang Y [material]: solid from Y up to the top, hung from the ceiling. Unlike a
             ;; box, never what a spawn or pickup in the cell stands on.
             (list :hang (parse-height (arg 0) line) (or (second args) "wall")))
            ((string-equal op "door")
             (let ((kind (or (first args) "door")))
               (unless (assoc kind *connector-kinds* :test #'string-equal)
                 (fail line NIL "No doorway kind ~s; there are ~{~a~^, ~}." kind (mapcar #'first *connector-kinds*)))
               (list :door (string-downcase kind))))
            ((string-equal op "stairs")
             (list :stairs (parse-direction (arg 0) line) (parse-number (arg 1) line)
                   (parse-number (arg 2) line) (or (fourth args) "stair")))
            ((string-equal op "lava")
             (list :lava (if args (parse-number (first args) line) *lava-depth*)
                   (if (second args) (parse-number (second args) line) *lava-surface*)))
            ((string-equal op "coals")
             ;; coals [DEPTH SURFACE]: lava's sunken cell filled with burning coals, a campfire's (liquids.lisp).
             (list :lava (if args (parse-number (first args) line) *lava-depth*)
                   (if (second args) (parse-number (second args) line) *lava-surface*) "coals"))
            ((string-equal op "barrier")
             ;; barrier Y0 Y1: solid and never drawn, for what is drawn some other way (the back of a lean-to).
             (list :barrier (parse-height (arg 0) line) (parse-height (arg 1) line)))
            ((string-equal op "lean-to")
             ;; lean-to DIR HIGH LOW: a sheet of canvas on poles over the rectangle of cells drawn with it, HIGH at its
             ;; open side and falling to LOW toward DIR, a wall (LEAN-TO-FACES). Drawn only: give its back a barrier.
             (let ((dir (parse-direction (arg 0) line)) (high (parse-number (arg 1) line)) (low (parse-number (arg 2) line)))
               (unless (< low high) (fail line NIL "A lean-to's high side is over its low one."))
               (list :lean-to dir high low)))
            ((string-equal op "groove")
             ;; groove [SURFACE]: a dry pit's cells (the same cell's PIT) that lava may fill in
             ;; play, to SURFACE under the floor (an arena's channels, turn.lisp).
             (list :groove (if args (parse-number (first args) line) *lava-surface*)))
            ((string-equal op "shallow")
             ;; shallow [DEPTH]: a pit DEPTH deep holding water to *WATER-SURFACE* under the floor.
             (let ((depth (if args (parse-number (first args) line) *shallow-depth*)))
               (unless (< *water-surface* depth *border*)
                 (fail line NIL "Shallows are more than ~a and less than ~a m deep, the floor slab." *water-surface* *border*))
               (list :shallow depth)))
            ((string-equal op "falls")
             ;; falls Y0 Y1: a waterfall pouring down through these cells from Y1 to Y0
             ;; above the storey's floor.
             (list :falls (parse-height (arg 0) line) (parse-height (arg 1) line)))
            ((string-equal op "water")
             ;; water [Y]: to Y above the storey's floor, TOP, or by default *WATER-SURFACE*
             ;; under the next storey's floor.
             (list :water (and args (parse-height (first args) line))))
            ((string-equal op "diagonal")
             ;; diagonal DIR [material] [Y0 Y1] [SIDE], in any order after DIR.
             (let ((dir (arg 0)) (material "wall") (heights ()) (side NIL))
               (unless (member dir '("/" "\\") :test #'string=)
                 (fail line NIL "diagonal takes / or \\, got ~s." dir))
               (dolist (word (rest args))
                 (cond ((member word '("ne" "nw" "se" "sw") :test #'string-equal)
                        (setf side (intern (string-upcase word) :keyword)))
                       ((or (string-equal word "top") (find-if #'digit-char-p word))
                        (push (parse-height word line) heights))
                       (T (setf material word))))
               (unless (member (length heights) '(0 2))
                 (fail line NIL "diagonal takes both heights, Y0 and Y1, or neither."))
               (when (and side (not (member side (if (string= dir "/") '(:nw :se) '(:ne :sw)))))
                 (fail line NIL "A ~a diagonal is solid on its ~a side or its ~a side, not ~(~a~)." dir
                       (if (string= dir "/") "nw" "ne") (if (string= dir "/") "se" "sw") side))
               (setf heights (nreverse heights))
               (list :diagonal material (char dir 0) (first heights) (second heights) side)))
            ((string-equal op "pit")
             (let ((depth (if args (parse-number (first args) line) *lava-depth*)))
               ;; The pit's floor is what is left of the slab.
               (unless (< 0 depth *border*)
                 (fail line NIL "A pit is more than 0 and less than ~a m deep, the floor slab." *border*))
               (list :pit depth)))
            ((string-equal op "cresset")
             ;; cresset Y [SKIP] [DESIGN] [MATERIAL] [flat]: an iron fire bowl of DESIGN (1, 2 or 3) on
             ;; a stone corbel of MATERIAL, its top Y up, on the border wall this cell is (props.lisp),
             ;; left out, corbel and all, SKIP percent of the time on a generated level; flat, the slab
             ;; alone, for one low over an upper floor, where the prism would meet a head. Its fire is
             ;; rolled from *CRESSET-FIRES*, unless DESIGN names it: 2-fire, 1-green.
             (let* ((skip (if (second args) (parse-integer (second args)) 0))
                    (dash (and (third args) (position #\- (third args))))
                    (design (if (third args) (parse-integer (third args) :end dash) 1))
                    (fire (and dash (subseq (third args) (1+ dash)))))
               (unless (member design *cresset-designs*)
                 (fail line NIL "A cresset's design is one of ~{~a~^, ~}." *cresset-designs*))
               (when (and fire (not (member fire *cresset-fires* :test #'string-equal)))
                 (fail line NIL "A cresset's fire is one of ~{~a~^, ~}." (remove-duplicates *cresset-fires* :test #'string=)))
               (when (and (fifth args) (not (string-equal (fifth args) "flat")))
                 (fail line NIL "A cresset's last word is flat or nothing, not ~s." (fifth args)))
               (list :cresset (parse-number (arg 0) line) design (or (fourth args) "stone") (and (fifth args) T) skip fire)))
            ((string-equal op "torch")
             (list :torch (if args (parse-number (first args) line) *torch-height*)
                   (if (rest args) (parse-integer (second args)) 0)))
            ((string-equal op "spawn")
             ;; spawn MONSTER [FACING] [SKIP] [when:COND|COND]
             (let* ((when (find-if (lambda (w) (and (< 5 (length w)) (string-equal "when:" w :end2 5))) args))
                    (args (remove when args))
                    (skip (if (third args) (parse-number (third args) line) 0)))
               (unless (<= 0 skip 100)
                 (fail line NIL "A spawn's chance of no monster is a percent, 0 to 100, not ~a." skip))
               (list :spawn (string-downcase (arg 0))
                     (if (second args) (parse-direction (second args) line) :south)
                     (round skip)
                     (when when (parse-conditions (uiop:split-string (subseq when 5) :separator "|") line)))))
            ((string-equal op "npc")
             ;; npc ROLE [FACING] [COND[:PCT] ...]: a townsperson (townsfolk.lisp), only under
             ;; those conditions of the settlement, each with a percent chance of being there.
             (let ((facing (if (second args) (parse-direction (second args) line) :south)))
               (list :npc (string-downcase (arg 0)) facing (parse-conditions (cddr args) line))))
            ((string-equal op "zone") (list :zone (string-downcase (arg 0))))
            ((string-equal op "arrive") (list :arrive))
            ((string-equal op "pickup")
             (let ((tier (or (first args) "floor")))
               ;; A treasure spot holds a found item, never plain, always (PLACE-TREASURE); no other
               ;; pickup goes on one.
               (unless (member tier '("floor" "reward" "treasure") :test #'string-equal)
                 (fail line NIL "A pickup spot is floor, reward or treasure, not ~s." tier))
               (list :pickup (string-downcase tier))))
            ((string-equal op "glass")
             ;; glass DESIGN Y0 [MATERIAL]: a stained-glass window from Y0 up, in a wall of
             ;; MATERIAL that fills these cells under it and over it.
             (let ((design (assoc (arg 0) *glass-designs* :test #'string-equal)))
               (unless design
                 (fail line NIL "No glass design ~s; there are ~{~a~^, ~}." (arg 0) (mapcar #'first *glass-designs*)))
               (let ((y0 (parse-number (arg 1) line)))
                 (unless (<= *glass-min-sill* y0)
                   (fail line NIL "A window's sill is ~a m up at least, not ~a: a broken one mustn't open a walk." *glass-min-sill* y0))
                 (list :glass (first design) y0 (or (third args) "wall")))))
            ((string-equal op "exit") (list :exit))
            ;; unskirted: no plinth along this wall's cells (what a decal shows there stands on the floor: a doorway walled up).
            ((string-equal op "unskirted") (list :unskirted))
            ((string-equal op "altar")
             ;; altar [FACING] [bare]: the spellforge's (forge-altar.lisp), standing on the floor of
             ;; these cells (or the box in them) with its maw toward FACING; bare, with no dais or
             ;; floor ring of its own.
             (let ((bare (find "bare" args :test #'string-equal))
                   (facing (find "bare" args :test-not #'string-equal)))
               (list :altar (if facing (parse-direction facing line) :south) (and bare T))))
            ((string-equal op "cache") (list :cache))
            ;; obelisk: one standing on the floor of these cells (or the box in them), a chain from
            ;; it binding the spellforge in its block (forge-altar.lisp).
            ((string-equal op "obelisk") (list :obelisk))
            ((string-equal op "banner")
             ;; banner WHO Y [SKIP]: a faction's banner hung from Y on the wall nearest these cells,
             ;; WHO a town quarter's name or "watch", or a tapestry's name (banner.lisp), left out
             ;; SKIP percent of the time on a generated level.
             (list :banner (string-downcase (arg 0)) (parse-number (arg 1) line)
                   (if (third args) (parse-integer (third args)) 0)))
            ((string-equal op "prop")
             ;; prop NAME [SKIP [Y]]: a prop standing on the floor or the cell's highest box (or Y up: a shelf's lower board), left out
             ;; SKIP percent of the time on a generated level (props.lisp). NAME may be a choice,
             ;; `stones|bones`, rolled from where it stands; all of one choice hang or all stand.
             (let ((names (split-choice (arg 0))))
               (dolist (name names)
                 (unless (assoc name *prop-kinds* :test #'string-equal)
                   (fail line NIL "No prop ~s; there are ~{~a~^, ~}." name (mapcar #'first *prop-kinds*))))
               (unless (every (lambda (n) (eq (not (prop-hangs-p (first names))) (not (prop-hangs-p n)))) names)
                 (fail line NIL "A prop choice's names must all hang or all stand.")))
             (list :prop (string-downcase (arg 0)) (if (second args) (parse-integer (second args)) 0)
                   (and (third args) (parse-number (third args) line))))
            ((string-equal op "decal")
             ;; decal NAME Y [SKIP]: a decal on the wall nearest these cells, its bottom Y up, left
             ;; out SKIP percent of the time on a generated level (decals.lisp).
             (unless (member (arg 0) *decal-kinds* :test #'string-equal)
               (fail line NIL "No decal ~s; there are ~{~a~^, ~}." (arg 0) *decal-kinds*))
             (list :decal (string-downcase (arg 0)) (parse-number (arg 1) line)
                   (if (third args) (parse-integer (third args)) 0)))
            ((string-equal op "captive") (list :captive))
            ((string-equal op "captor") (list :captor))
            (T (fail line NIL "Unknown action ~s." op))))))

(defun parse-legend-line (blueprint string line)
  (let* ((trimmed (string-left-trim '(#\Space #\Tab) string))
         (char (char trimmed 0))
         (rest (strip-comment (subseq trimmed 1))))
    (unless (or (= 1 (length trimmed)) (member (char trimmed 1) '(#\Space #\Tab)))
      (fail line NIL "A legend line is one character, a space, then its actions."))
    (let ((actions (loop for part in (let ((parts ()) (start 0))
                                       (loop for comma = (position #\, rest :start start)
                                             do (push (subseq rest start comma) parts)
                                             while comma do (setf start (1+ comma)))
                                       (nreverse parts))
                         for ws = (words part)
                         when ws collect (parse-action ws line))))
      (unless actions (fail line NIL "~s has no actions." (string char)))
      ;; A window's wall: its sill under the pane and its lintel over it.
      (let ((glass (action :glass actions)))
        (when glass
          (destructuring-bind (design y0 material) (rest glass)
            (let ((y1 (+ y0 (third (assoc design *glass-designs* :test #'string=)))))
              (setf actions (append actions (list (list :box 0 y0 material) (list :box y1 :top material))))))))
      (setf (gethash char (legend blueprint)) (cons line actions)))))

(defun parse-header (blueprint key args line)
  (flet ((need (n) (unless (= n (length args)) (fail line NIL "~a takes ~d argument~:p." key n))))
    (cond ((string-equal key "cells") (need 2)
           (setf (cells blueprint) (mapcar (lambda (w) (parse-count w line)) args)))
          ((string-equal key "storeys") (need 1) (setf (storeys blueprint) (parse-count (first args) line)))
          ((string-equal key "ceiling") (need 1) (setf (ceiling-height blueprint) (parse-number (first args) line)))
          ((string-equal key "tags") (setf (tags blueprint) (mapcar #'string-downcase args)))
          ((string-equal key "weight") (need 1) (setf (weight blueprint) (parse-number (first args) line)))
          ((string-equal key "material") (need 4)
           (let ((name (string-downcase (first args))))
             (setf (materials blueprint)
                   (cons (cons name (mapcar (lambda (w) (parse-number w line)) (rest args)))
                         (remove name (materials blueprint) :key #'first :test #'string=)))))
          ((string-equal key "remap") (need 2)
           (let ((from (string-downcase (first args))))
             (when (member from '("lava" "coals" "groove" "water" "shallows") :test #'string=)
               (fail line NIL "~a can't be remapped: its boxes are the liquid." from))
             (setf (remaps blueprint)
                   (acons from (string-downcase (second args)) (remove from (remaps blueprint) :key #'car :test #'string=)))))
          ((string-equal key "dress")
           ;; dress FEATURE MATERIAL [NUMBERS...]: see *DRESS-FEATURES*.
           (let* ((feature (and args (find (first args) *dress-features* :key #'first :test #'string-equal)))
                  ;; A word for a flag: `roof` (the cornice's) is 1.
                  (numbers (mapcar (lambda (w) (if (string-equal w "roof") 1 (parse-number w line))) (cddr args))))
             (unless feature
               (fail line NIL "dress takes ~{~a~^, ~}, then a material." (mapcar #'first *dress-features*)))
             (unless (second args) (fail line NIL "dress ~a needs a material." (first feature)))
             (when (< (length (cddr feature)) (length numbers))
               (fail line NIL "dress ~a takes at most ~d number~:p: ~{~(~a~)~^, ~}." (first feature)
                     (length (cddr feature)) (cddr feature)))
             (setf (dress blueprint)
                   (append (remove (first feature) (dress blueprint) :key #'first :test #'string-equal)
                           (list (list* (first feature) (string-downcase (second args))
                                        (append numbers (nthcdr (length numbers) (second feature)))))))))
          ((string-equal key "lips") (need 0) (setf (lips blueprint) T))
          ((string-equal key "look")
           ;; look NAME FROM TO [FROM TO ...]: placed, the block rolls one of its looks or none, evenly.
           (when (or (< (length args) 3) (evenp (length args)))
             (fail line NIL "look takes a name, then FROM TO material pairs."))
           (setf (looks blueprint)
                 (append (looks blueprint)
                         (list (cons (string-downcase (first args))
                                     (loop for (from to) on (rest args) by #'cddr
                                           collect (cons (string-downcase from) (string-downcase to))))))))
          ((string-equal key "pasts")
           ;; pasts NAME...: a generated level builds this block or one of these in its place, blueprints of the same
           ;; cells and doorways with no tags of their own.
           (unless args (fail line NIL "pasts takes the names of other blueprints."))
           (setf (pasts blueprint) (append (pasts blueprint) (mapcar #'string-downcase args))))
          ((string-equal key "scatter")
           ;; scatter SET [SHARE SKIP]: see *SCATTER-SETS*.
           (unless (<= 1 (length args) 3) (fail line NIL "scatter takes a set, then a share and a skip if wanted."))
           (unless (assoc (first args) *scatter-sets* :test #'string-equal)
             (fail line NIL "scatter takes ~{~a~^, ~}." (mapcar #'first *scatter-sets*)))
           (setf (scatter blueprint)
                 (list (string-downcase (first args))
                       (if (second args) (parse-number (second args) line) 18)
                       (if (third args) (parse-integer (third args)) 40))))
          ((string-equal key "grid") (need 1) (setf (grid-free blueprint) (string-equal (first args) "free")))
          ((string-equal key "mirror") (need 1) (setf (mirror blueprint) (string-equal (first args) "yes")))
          (T (fail line NIL "Unknown keyword ~s." key)))))

(defun read-lines (path)
  (with-open-file (s path :external-format :utf-8)
    (coerce (loop for l = (read-line s NIL) while l
                  collect (string-right-trim '(#\Space #\Tab #\Return) l))
            'vector)))

(defun read-blueprint (path)
  "Read and check the blueprint at PATH."
  (let* ((*file* path)
         (blueprint (make-instance 'blueprint :name (pathname-name path) :path path))
         (lines (read-lines path))
         (n (length lines))
         (i 0))
    (flet ((indented-p (l) (and (plusp (length l)) (member (char l 0) '(#\Space #\Tab)))))
      (loop while (< i n)
            do (let ((raw (aref lines i)) (line (1+ i)))
                 (incf i)
                 (cond ((or (blank-p raw) (char= #\; (char (string-left-trim '(#\Space #\Tab) raw) 0))))
                       ((indented-p raw) (fail line 1 "An indented line outside a legend."))
                       (T
                        (destructuring-bind (key &rest args) (words (strip-comment raw))
                          (cond ((string-equal key "legend")
                                 (loop while (and (< i n) (indented-p (aref lines i)))
                                       do (let ((l (aref lines i)))
                                            (unless (or (blank-p l) (char= #\; (char (string-left-trim '(#\Space #\Tab) l) 0)))
                                              (parse-legend-line blueprint l (1+ i))))
                                          (incf i)))
                                ((string-equal key "plan")
                                 (unless (= 1 (length args)) (fail line NIL "plan takes the storey's number."))
                                 (let ((storey (round (parse-number (first args) line)))
                                       (start (1+ i)))
                                   (when (find storey (plans blueprint) :key #'storey)
                                     (fail line NIL "A second plan for storey ~d." storey))
                                   (let ((rows (loop while (and (< i n) (not (blank-p (aref lines i))))
                                                     collect (aref lines i) do (incf i))))
                                     (when (null rows) (fail line NIL "plan ~d has no rows." storey))
                                     (push (make-instance 'plan :storey storey :line start :rows (coerce rows 'vector))
                                           (plans blueprint)))))
                                (T (parse-header blueprint key args line)))))))))
    (setf (plans blueprint) (sort (plans blueprint) #'< :key #'storey))
    (check-blueprint blueprint)
    blueprint))

;;; Characters.

(defun char-actions (blueprint char)
  "CHAR's actions: from the legend, else built in, else NIL."
  (let ((entry (gethash char (legend blueprint))))
    (if entry
        (cdr entry)
        (case char
          (#\# '((:wall "wall")))
          (#\. '((:floor "floor")))
          (#\Space '((:open)))
          ((#\n #\e #\s #\w) '((:door "door")))
          (#\^ '((:over-door)))
          (#\T `((:torch ,*torch-height*)))
          (#\/ '((:diagonal "wall" #\/ NIL NIL NIL)))
          (#\\ '((:diagonal "wall" #\\ NIL NIL NIL)))))))

(defun side-letter (char)
  (case char (#\n :north) (#\e :east) (#\s :south) (#\w :west)))

(defun action (kind actions) (find kind actions :key #'first))

(defun remapped (blueprint material)
  "The material BLUEPRINT draws in place of MATERIAL."
  (or (cdr (assoc material (remaps blueprint) :test #'string-equal)) material))

(defun wall-like-p (actions)
  (or (action :wall actions) (action :torch actions)))

(defun connector-kind (name)
  (or (assoc name *connector-kinds* :test #'string-equal) (error "No doorway kind ~s." name)))

;;; Layout: where each row and column is, in metres from the block's origin, the
;;; centre of its floor.

(defun plan-size (blueprint)
  (let ((rows (rows (first (plans blueprint)))))
    (values (length rows) (length (aref rows 0)))))

(defun block-width (blueprint)
  (multiple-value-bind (nr nc) (plan-size blueprint) (declare (ignore nr)) (* nc 0.5)))

(defun block-depth (blueprint)
  (multiple-value-bind (nr nc) (plan-size blueprint) (declare (ignore nc)) (float (1- nr) 1f0)))

(defun col-span (blueprint c)
  (let ((x (+ (/ (block-width blueprint) -2) (* c 0.5))))
    (values x (+ x 0.5))))

(defun row-span (blueprint r)
  (let* ((nr (plan-size blueprint))
         (z (/ (block-depth blueprint) -2)))
    (cond ((= r 0) (values z (+ z *border*)))
          ((= r (1- nr)) (values (- (- z) *border*) (- z)))
          (T (let ((z0 (+ z *border* (- r 1)))) (values z0 (+ z0 1)))))))

(defun storey-base (k) (* k *storey-height*))

(defun kind-liquid (name)
  "What fills the middle of a doorway of kind NAME: :LAVA, :WATER, :ICE, or NIL for none."
  (fifth (connector-kind name)))

(defun middle-cell-p (liquid actions)
  "True if a cell of ACTIONS is what fills a banked doorway's middle, LIQUID as KIND-LIQUID
gives it: lava, open down to the water in the storey below, or a pit floored with ice."
  (ecase liquid
    (:lava (action :lava actions))
    (:water (action :open actions))
    (:ice (and (action :pit actions)
               (equalp "ice" (second (action :floor actions)))))))

(defun under-channel-p (blueprint k r c)
  "True if cell R C of storey K lies under the open channel of a water doorway (a canal's,
a creek's, a rill's)."
  (let ((above (find (1+ k) (plans blueprint) :key #'storey)))
    (and above
         (let* ((actions (char-actions blueprint (char (aref (rows above) r) c)))
                (door (action :door actions)))
           (and (action :open actions) door (eq :water (kind-liquid (second door))))))))

(defun storey-top (blueprint k)
  "How high storey K's walls go: the next storey's floor, or the ceiling for the top one."
  (if (= k (1- (storeys blueprint)))
      (+ (storey-base k) (ceiling-height blueprint))
      (storey-base (1+ k))))

(defun door-top-under (blueprint k r c)
  "How high above storey K's floor the doorway under cell R C reaches, going down through
the ^ cells between; NIL if there is no doorway under it."
  (loop for j from (1- k) downto 0
        for actions = (char-actions blueprint (char (aref (rows (find j (plans blueprint) :key #'storey)) r) c))
        for door = (action :door actions)
        do (cond (door (return (- (+ (storey-base j) (third (connector-kind (second door)))) (storey-base k))))
                 ((not (action :over-door actions)) (return NIL)))))

;;; Checks.

(defun check-blueprint (blueprint)
  (let ((plans (plans blueprint)))
    (when (null plans) (fail NIL NIL "No plans."))
    (unless (equal (mapcar #'storey plans) (loop for k below (storeys blueprint) collect k))
      (fail NIL NIL "storeys is ~d, so it needs plans 0 to ~:*~d, one each; it has ~{~d~^, ~}."
            (storeys blueprint) (1- (storeys blueprint)) (mapcar #'storey plans)))
    (unless (or (cells blueprint) (grid-free blueprint))
      (fail NIL NIL "No cells line (or grid free)."))
    (let ((nr (length (rows (first plans))))
          (nc (length (aref (rows (first plans)) 0))))
      (dolist (plan plans)
        (unless (= nr (length (rows plan)))
          (fail (line plan) NIL "plan ~d has ~d rows; plan ~d has ~d." (storey plan) (length (rows plan))
                (storey (first plans)) nr))
        (loop for row across (rows plan) for line from (line plan)
              do (unless (= nc (length row))
                   (fail line (1+ (min nc (length row))) "This row is ~d long; the plan's first is ~d." (length row) nc))))
      (when (or (< nr 3) (< nc 3)) (fail (line (first plans)) NIL "A plan needs at least 3 rows and 3 columns."))
      (unless (grid-free blueprint)
        (destructuring-bind (w d) (cells blueprint)
          (unless (and (= nc (* w 8)) (= nr (1+ (* d 4))))
            (fail (line (first plans)) NIL "cells ~d ~d needs plans ~d wide and ~d rows tall; this one is ~d by ~d."
                  w d (* w 8) (1+ (* d 4)) nc nr))))
      ;; Materials named in the legend.
      (maphash (lambda (char entry)
                 (declare (ignore char))
                 (dolist (a (cdr entry))
                   (let ((material (case (first a) ((:box :deco) (fourth a)) ((:stairs :glass) (car (last a))) ((:wall :diagonal :floor) (second a)) (:hang (third a)))))
                     (when (and material (not (assoc material (materials blueprint) :test #'string-equal)))
                       (fail (car entry) NIL "No material ~s; add a material line." material)))))
               (legend blueprint))
      (loop for (feature material) in (dress blueprint)
            unless (assoc material (materials blueprint) :test #'string-equal)
              do (fail NIL NIL "dress ~a ~a: no material ~s; add a material line." feature material material))
      (loop for (from . to) in (remaps blueprint)
            unless (assoc to (materials blueprint) :test #'string-equal)
              do (fail NIL NIL "remap ~a ~a: no material ~s; add a material line." from to to))
      (dolist (plan plans)
        (loop for row across (rows plan) for r from 0 for line from (line plan)
              do (loop for char across row for c from 0
                       for actions = (char-actions blueprint char)
                       for border = (or (= r 0) (= c 0) (= r (1- nr)) (= c (1- nc)))
                       for corner = (and (or (= r 0) (= r (1- nr))) (or (= c 0) (= c (1- nc))))
                       do (cond ((null actions) (fail line (1+ c) "Unknown character ~s; give it a legend line." (string char)))
                                ((and corner (not (wall-like-p actions)) )
                                 (fail line (1+ c) "A corner must be wall."))
                                ((and corner (action :torch actions))
                                 (fail line (1+ c) "A torch can't stand in a corner."))
                                ;; Under a water doorway its water runs on through the wall.
                                ((and border (action :water actions) (under-channel-p blueprint (storey plan) r c)))
                                ((and border (not (or (wall-like-p actions) (action :door actions) (action :over-door actions))))
                                 (fail line (1+ c) "The border must be wall, torch or doorway, not ~s." (string char)))
                                ((and (not border) (action :door actions))
                                 (fail line (1+ c) "A doorway must be on the border."))
                                ((and border (action :glass actions))
                                 (fail line (1+ c) "A window can't be on the border: it would look out onto nothing.")))
                          ;; A doorway taller than its storey runs on up through the plans above.
                          (when (action :over-door actions)
                            (unless (< 1e-3 (or (door-top-under blueprint (storey plan) r c) 0))
                              (fail line (1+ c) "^ goes on up a doorway, but none reaches this storey from below.")))
                          (let ((door (action :door actions)))
                            (when door
                              (let ((top (+ (storey-base (storey plan)) (third (connector-kind (second door))))))
                                (when (< (+ (storey-top blueprint (1- (storeys blueprint))) 1e-3) top)
                                  (fail line (1+ c) "A ~a doorway reaches ~,1f m, over this block's ceiling." (second door) top))
                                (dolist (above plans)
                                  (when (and (< (storey plan) (storey above))
                                             (< (+ (storey-base (storey above)) 1e-3) top)
                                             (not (action :over-door (char-actions blueprint (char (aref (rows above) r) c)))))
                                    (fail (+ (line above) r) (1+ c) "A ~a doorway reaches ~,1f m: draw ^ here, over it." (second door) top))))))))))))

;;; Geometry. A box is (name material solid x0 y0 z0 x1 y1 z1); an empty is
;;; (name (x y z) rotation), the rotation a quaternion (x y z w) or NIL.

(defun merge-rectangles (grid)
  "The rectangles (r0 c0 r1 c1) that cover GRID's true cells, greedily. Clears GRID."
  (let ((nr (array-dimension grid 0)) (nc (array-dimension grid 1)) (out ()))
    (dotimes (r nr (nreverse out))
      (dotimes (c nc)
        (when (aref grid r c)
          (let ((c1 c) (r1 r))
            (loop while (and (< (1+ c1) nc) (aref grid r (1+ c1))) do (incf c1))
            (loop while (and (< (1+ r1) nr) (loop for cc from c to c1 always (aref grid (1+ r1) cc)))
                  do (incf r1))
            (loop for rr from r to r1 do (loop for cc from c to c1 do (setf (aref grid rr cc) NIL)))
            (push (list r c r1 c1) out)))))))

(defun region (rows r c)
  "The cells (r c) joined to R C by the same character, side by side."
  (let ((char (char (aref rows r) c)) (seen (make-hash-table :test 'equal)) (todo (list (list r c))) (out ()))
    (loop while todo
          do (destructuring-bind (rr cc) (pop todo)
               (when (and (< -1 rr (length rows)) (< -1 cc (length (aref rows rr)))
                          (char= char (char (aref rows rr) cc))
                          (not (gethash (list rr cc) seen)))
                 (setf (gethash (list rr cc) seen) T)
                 (push (list rr cc) out)
                 (push (list (1+ rr) cc) todo) (push (list (1- rr) cc) todo)
                 (push (list rr (1+ cc)) todo) (push (list rr (1- cc)) todo))))
    out))

(defun region-bounds (cells)
  (values (reduce #'min cells :key #'first) (reduce #'min cells :key #'second)
          (reduce #'max cells :key #'first) (reduce #'max cells :key #'second)))

(defun facing-rotation (facing)
  "The quaternion that turns -Z to FACING about +Y."
  (let ((h (sqrt 0.5)))
    (ecase facing
      (:north NIL)
      (:south (list 0.0 1.0 0.0 0.0))
      (:east (list 0.0 (- h) 0.0 h))
      (:west (list 0.0 h 0.0 h)))))

(defun door-runs (blueprint plan)
  "Each doorway on PLAN's border, as a plist: :side :char :kind :start :end (cells)."
  (let* ((rows (rows plan)) (nr (length rows)) (nc (length (aref rows 0))) (runs ()))
    (flet ((scan (side cells)
             (let ((current NIL))
               (dolist (rc (append cells (list NIL)))
                 (let* ((char (and rc (char (aref rows (first rc)) (second rc))))
                        (door (and char (action :door (char-actions blueprint char)))))
                   ;; A doorway is the cells of one kind side by side, whatever their
                   ;; characters: a river's lava cells and bank cells make one.
                   (if (and current door (string-equal (second door) (getf current :kind)))
                       (setf (getf current :end) rc)
                       (progn (when current (push current runs))
                              (setf current (and door (list :side side :char char :kind (second door)
                                                            :start rc :end rc))))))))))
      (scan :north (loop for c from 1 below (1- nc) collect (list 0 c)))
      (scan :south (loop for c from 1 below (1- nc) collect (list (1- nr) c)))
      (scan :west (loop for r from 1 below (1- nr) collect (list r 0)))
      (scan :east (loop for r from 1 below (1- nr) collect (list r (1- nc)))))
    (nreverse runs)))

(defun near (a b) (< (abs (- a b)) 1e-3))

(defun border-wall (blueprint rows r c)
  "The material of the border wall nearest the doorway cell R C, along its side: what its
lintel and plug are drawn in, so an ice doorway in ice-rock is shut with ice-rock."
  (let* ((nr (length rows)) (nc (length (aref rows 0)))
         (ns (or (= r 0) (= r (1- nr)))))
    (loop for d from 1 below (max nr nc)
          do (dolist (s '(-1 1))
               (let ((rr (if ns r (+ r (* s d)))) (cc (if ns (+ c (* s d)) c)))
                 (when (and (< -1 rr nr) (< -1 cc nc))
                   (let ((wall (action :wall (char-actions blueprint (char (aref rows rr) cc)))))
                     (when wall (return-from border-wall (second wall))))))))
    "wall"))

(defun slab-cell-p (blueprint k r c)
  "True if cell R C of storey K has a floor slab: everything but open cells and walls."
  (let ((plan (find k (plans blueprint) :key #'storey)))
    (when plan
      (let* ((rows (rows plan))
             (actions (char-actions blueprint (char (aref rows r) c)))
             (border (or (= r 0) (= c 0) (= r (1- (length rows))) (= c (1- (length (aref rows 0)))))))
        (not (or (action :open actions) (action :wall actions) (action :over-door actions)
                 (and border (action :torch actions))
                 ;; A window's cells are wall under its sill.
                 (let ((door (action :door actions))) (and door (< 0 (connector-sill (second door)))))))))))

(defun diagonal-extent (blueprint k actions)
  "The heights above storey K's floor that the diagonal in ACTIONS runs between: its own,
or from the cell's floor (a pit's, lava's, or an open cell's slab bottom) to the top."
  (let ((diagonal (action :diagonal actions))
        (pit (or (action :lava actions) (action :pit actions) (action :shallow actions)))
        (top (- (storey-top blueprint k) (storey-base k))))
    (flet ((height (h) (if (eq h :top) top h)))
      (if (fourth diagonal)
          (values (height (fourth diagonal)) (height (fifth diagonal)))
          (values (cond (pit (- (second pit))) ((action :open actions) (- *border*)) (T 0.0))
                  top)))))

(defun cell-covers-p (blueprint k r c y0 y1)
  "True if cell R C of storey K is solid all the way from Y0 to Y1 above the storey's floor:
its wall, floor slab, boxes and door lintel together. A diagonal doesn't count."
  (let* ((plan (find k (plans blueprint) :key #'storey))
         (rows (rows plan))
         (actions (char-actions blueprint (char (aref rows r) c)))
         (border (or (= r 0) (= c 0) (= r (1- (length rows))) (= c (1- (length (aref rows 0))))))
         (top (- (storey-top blueprint k) (storey-base k)))
         (spans ()))
    (flet ((height (h) (if (eq h :top) top h)))
      (when (or (action :wall actions) (and border (action :torch actions)))
        (push (cons (- *border*) top) spans))
      (when (slab-cell-p blueprint k r c)
        (let ((pit (or (action :lava actions) (action :pit actions) (action :shallow actions))))
          (push (cons (- *border*) (if pit (- (second pit)) 0.0)) spans)))
      (dolist (a actions)
        (case (first a)
          ((:box :hang) (push (cons (height (second a)) (if (eq (first a) :hang) top (height (third a)))) spans))
          (:door (push (cons (third (connector-kind (second a))) top) spans))
          (:over-door (push (cons (door-top-under blueprint k r c) top) spans)))))
    ;; Covered if the spans, end to end, leave no gap from Y0 to Y1.
    (let ((reach y0))
      (dolist (span (sort spans #'< :key #'car))
        (when (<= (car span) (+ reach 1e-3))
          (setf reach (max reach (cdr span)))))
      (<= (- y1 1e-3) reach))))

(defun diagonal-cut (blueprint k r c)
  "The corner MAKE-SOLID cuts from the diagonal pair whose west column is C on row R of storey K (1
north-east, 2 north-west, 3 south-west, 4 south-east): the side away from its solid half, its SIDE or
the side whose neighbours are solid over its heights; NIL if they can't tell."
  (let* ((rows (rows (find k (plans blueprint) :key #'storey)))
         (nr (length rows)) (nc (length (aref rows 0)))
         (actions (char-actions blueprint (char (aref rows r) c)))
         (diagonal (action :diagonal actions)))
    (multiple-value-bind (y0 y1) (diagonal-extent blueprint k actions)
      (flet ((solid-at (rr cc)
               (if (and (< -1 rr nr) (< -1 cc nc))
                   (if (cell-covers-p blueprint k rr cc y0 y1) 1 0)
                   1)))
        (let* ((dir (third diagonal))
               (north (+ (solid-at (1- r) c) (solid-at (1- r) (1+ c))))
               (south (+ (solid-at (1+ r) c) (solid-at (1+ r) (1+ c))))
               (west (solid-at r (1- c)))
               (east (solid-at r (+ c 2)))
               ;; / runs south-west to north-east, \ north-west to south-east.
               (a (if (char= dir #\/) (+ north west) (+ north east)))
               (b (if (char= dir #\/) (+ south east) (+ south west))))
          (case (sixth diagonal)
            (:ne 3) (:nw 4) (:se 2) (:sw 1)
            (T (cond ((= a b) NIL)
                     ((char= dir #\/) (if (< b a) 4 2))
                     (T (if (< b a) 3 1))))))))))

(defun shore-faces (blueprint k r c)
  "If cell R C of storey K is half of a sunk cell's diagonal shore (a pit's or lava's, its floor half no
higher than the floor) with nothing else in it, the sides of the cell its floor half lies along (:NORTH
:SOUTH :WEST :EAST), and T as a second value; else NIL. Trim runs along a wall there as over a sunk
cell (LOW-BOX-TOP's *SUNK-TRIM-CLEAR*, SUNK-FLOOR-DEPTH)."
  (let* ((rows (rows (find k (plans blueprint) :key #'storey)))
         (row (aref rows r))
         (char (char row c))
         (actions (char-actions blueprint char)))
    (when (and (< 0 r (1- (length rows))) (< 0 c (1- (length row)))
               (action :diagonal actions) (slab-cell-p blueprint k r c)
               (some (lambda (kind) (action kind actions)) '(:pit :lava :shallow))
               (notany (lambda (kind) (action kind actions)) '(:box :deco :water :stairs :glass :falls :door :hang :wall))
               (<= (nth-value 1 (diagonal-extent blueprint k actions)) 1e-3))
      ;; The pair's west column: runs of the character pair up from the west.
      (let* ((start (loop for cc downfrom c while (and (<= 0 cc) (char= (char row cc) char)) finally (return (1+ cc))))
             (west (if (evenp (- c start)) c (1- c)))
             (cut (diagonal-cut blueprint k r west))
             ;; The solid half lies along the two sides away from the cut corner.
             (sides (case cut (1 '(:south :west)) (2 '(:south :east)) (3 '(:north :east)) (4 '(:north :west)))))
        (values (remove-if (lambda (side) (or (and (eq side :west) (/= c west)) (and (eq side :east) (= c west))))
                           sides)
                T)))))

(defun sunk-floor-depth (blueprint k r c)
  "If cell R C of storey K is sunk (a pit, lava or a ford, or such a cell's diagonal shore) with
nothing else in it, how far below the floor its floor lies; else NIL. The plinth runs along a wall
behind it down to that floor, rising out of the lava."
  (let* ((rows (rows (find k (plans blueprint) :key #'storey)))
         (actions (char-actions blueprint (char (aref rows r) c)))
         (pit (or (action :lava actions) (action :pit actions) (action :shallow actions))))
    (when (and pit (< 0 r (1- (length rows))) (< 0 c (1- (length (aref rows 0)))) (slab-cell-p blueprint k r c)
               (notany (lambda (kind) (action kind actions)) '(:box :deco :water :stairs :glass :falls :door :hang :wall))
               (or (not (action :diagonal actions)) (nth-value 1 (shore-faces blueprint k r c))))
      (second pit))))

(defun dress-floor-p (blueprint k r c)
  "True if cell R C of storey K is plain floor the dressing pass runs trim along: an interior
cell with a slab and nothing standing in it or sunk into it."
  (let* ((rows (rows (find k (plans blueprint) :key #'storey)))
         (actions (char-actions blueprint (char (aref rows r) c))))
    (and (< 0 r (1- (length rows))) (< 0 c (1- (length (aref rows 0)))) (slab-cell-p blueprint k r c)
         (notany (lambda (kind) (action kind actions))
                 '(:box :deco :phantom :toppled :pit :lava :shallow :water :stairs :diagonal :glass :falls :door)))))

(defparameter *sunk-trim-clear* 0.5
  "How high over a sunk cell (a pit, lava, a ford) trim along the wall behind it starts (LOW-BOX-TOP):
the band and the cornice run on over a trench of fire, the plinth and pilasters don't.")

(defparameter *stair-trim-headroom* 2.0
  "How far over a flight's top trim along the wall beside it must start (LOW-BOX-TOP): the cornice
is solid, so it runs over a stair only where no head on the stair meets it.")

(defun low-box-top (blueprint k r c)
  "If cell R C of storey K is an interior floor cell with only boxes standing on it (a dais, an
altar, a sarcophagus), how high above the floor the highest reaches; if it is sunk (a pit, lava,
a ford) with nothing else in it, *SUNK-TRIM-CLEAR*; if it holds a flight of stairs (boxes beside it
allowed), its top and *STAIR-TRIM-HEADROOM*; else NIL. Trim above that height still runs along the
walls behind it: the cornice over a dais, the band over a trench of lava, the cornice over a stair
(it stopped over every flight, leaving the corners' returns alone)."
  (let* ((rows (rows (find k (plans blueprint) :key #'storey)))
         (actions (char-actions blueprint (char (aref rows r) c)))
         (top (- (storey-top blueprint k) (storey-base k))))
    (when (and (< 0 r (1- (length rows))) (< 0 c (1- (length (aref rows 0)))) (slab-cell-p blueprint k r c))
      (cond ((and (action :stairs actions)
                  (notany (lambda (kind) (action kind actions))
                          '(:deco :pit :lava :shallow :water :diagonal :glass :falls :door :hang)))
             (+ *stair-trim-headroom*
                (reduce #'max (loop for a in actions
                                    when (eq (first a) :box)
                                      collect (let ((h (third a))) (if (eq h :top) top h)))
                        :initial-value (fourth (action :stairs actions)))))
            ((and (action :box actions)
                  (notany (lambda (kind) (action kind actions))
                          '(:deco :pit :lava :shallow :water :stairs :diagonal :glass :falls :door :hang)))
             (loop for a in actions
                   when (eq (first a) :box)
                     maximize (let ((h (third a))) (if (eq h :top) top h))))
            ((or (and (some (lambda (kind) (action kind actions)) '(:pit :lava :shallow))
                      (notany (lambda (kind) (action kind actions))
                              '(:box :deco :water :stairs :diagonal :glass :falls :door :hang)))
                 ;; A pit's or lava's shore at 45°: sunk on its other half.
                 (nth-value 1 (shore-faces blueprint k r c)))
             *sunk-trim-clear*)))))

(defun edge-door-p (blueprint k r c)
  "True if cell R C of storey K is a doorway's floor on the block's border, not in a corner."
  (let* ((rows (rows (find k (plans blueprint) :key #'storey)))
         (nr (length rows)) (nc (length (aref rows 0))))
    (and (or (= r 0) (= c 0) (= r (1- nr)) (= c (1- nc)))
         (not (and (member r (list 0 (1- nr))) (member c (list 0 (1- nc)))))
         (action :door (char-actions blueprint (char (aref rows r) c)))
         (slab-cell-p blueprint k r c))))

(defun cell-covers-up (blueprint k r c y0 y1)
  "CELL-COVERS-P, Y0 to Y1 above storey K's floor reaching on up through the storeys over it:
the walls round a room open to the roof of a storey above (a high block's)."
  (let ((top (- (storey-top blueprint k) (storey-base k))))
    (cond ((<= y1 (+ top 1e-3)) (cell-covers-p blueprint k r c y0 y1))
          ((not (find (1+ k) (plans blueprint) :key #'storey)) NIL)
          (T (and (or (>= y0 (- top 1e-3)) (cell-covers-p blueprint k r c y0 top))
                  (cell-covers-up blueprint (1+ k) r c (max (- y0 *storey-height*) (- *border*))
                                  (- y1 *storey-height*)))))))

(defun cell-ceiling (blueprint k r c)
  "How high above storey K's floor cell R C's ceiling is: the block's ceiling, the slab of the
storey above, or the wall above it; NIL if it is open above, or something hangs in it."
  (let* ((rows (rows (find k (plans blueprint) :key #'storey)))
         (actions (char-actions blueprint (char (aref rows r) c)))
         (top (- (storey-top blueprint k) (storey-base k))))
    (cond ((action :hang actions) NIL)
          ((= k (1- (storeys blueprint))) top)
          ((slab-cell-p blueprint (1+ k) r c) (- top *border*))
          ((cell-covers-p blueprint (1+ k) r c 0.0 0.1) top)
          ;; Open to the storey above (a high block's, its high doorway too): the roof up there.
          ((let ((above (char-actions blueprint (char (aref (rows (find (1+ k) (plans blueprint) :key #'storey)) r) c))))
             (and above (every (lambda (a) (member (first a) '(:open :over-door))) above)))
           (let ((up (cell-ceiling blueprint (1+ k) r c)))
             (and up (+ up *storey-height*)))))))

(defparameter *column-cap-steps* '((0.15 0.12) (0.06 0.12))
  "The plain steps under a column's capital (DRESS-COLUMNS), down from it: how far each is out from
the shaft and how tall.")

(defun pillar-regions (blueprint k)
  "The free-standing pillars of storey K, as (R0 C0 R1 C1): rectangles of interior cells solid
the storey's whole height, with no cell round them solid a metre up from its floor."
  (let* ((plan (find k (plans blueprint) :key #'storey))
         (rows (rows plan)) (nr (length rows)) (nc (length (aref rows 0)))
         (top (- (storey-top blueprint k) (storey-base k)))
         (seen (make-hash-table :test 'equal)) (regions ()))
    (flet ((pillar-p (r c)
             (and (< 0 r (1- nr)) (< 0 c (1- nc)) (cell-covers-p blueprint k r c 0.05 (- top 0.05)))))
      (dotimes (r nr regions)
        (dotimes (c nc)
          (when (and (pillar-p r c) (not (gethash (list r c) seen)))
            (let ((r1 r) (c1 c))
              (loop while (pillar-p r (1+ c1)) do (incf c1))
              (loop while (loop for cc from c to c1 always (pillar-p (1+ r1) cc)) do (incf r1))
              (loop for rr from r to r1 do (loop for cc from c to c1 do (setf (gethash (list rr cc) seen) T)))
              (when (loop for rr from (1- r) to (1+ r1)
                          always (loop for cc from (1- c) to (1+ c1)
                                       always (or (and (<= r rr r1) (<= c cc c1))
                                                  (and (< -1 rr nr) (< -1 cc nc)
                                                       (not (cell-covers-p blueprint k rr cc 0.05 1.0))))))
                (push (list r c r1 c1) regions)))))))))

(defun dress-columns (blueprint plan box)
  "A base and a capital for each free-standing pillar of storey PLAN (`dress columns`, *DRESS-FEATURES*):
the base where the pillar starts, the capital under the roof where it ends, in the storey it ends in."
  (destructuring-bind (material base-h cap-h out drop)
      (rest (find "columns" (dress blueprint) :key #'first :test #'string-equal))
    (let* ((k (storey plan)) (base (storey-base k))
           (top (storey-top blueprint k))
           (below (and (plusp k) (pillar-regions blueprint (1- k))))
           (above (and (< k (1- (storeys blueprint))) (pillar-regions blueprint (1+ k)))))
      (loop for region in (pillar-regions blueprint k)
            do (destructuring-bind (r0 c0 r1 c1) region
                 (let ((x0 (- (col-span blueprint c0) out)) (x1 (+ (nth-value 1 (col-span blueprint c1)) out))
                       (z0 (- (row-span blueprint r0) out)) (z1 (+ (nth-value 1 (row-span blueprint r1)) out)))
                   ;; Its foot is here unless the same pillar stands in the storey below.
                   (unless (member region below :test #'equal)
                     (funcall box "" (format NIL "~a-base" material) T x0 base z0 x1 (+ base base-h) z1))
                   ;; Its head is here unless it goes on up, under the block's roof or a slab.
                   (unless (member region above :test #'equal)
                     (let* ((roof (if (= k (1- (storeys blueprint))) top (- top *border*)))
                            (under (- roof drop cap-h)))
                       (funcall box "deco_" (format NIL "~a-cap" material) NIL
                                x0 under z0 x1 (- roof drop) z1)
                       ;; Under it, plain steps back to the shaft (*COLUMN-CAP-STEPS*), so from the
                       ;; floor it has an outline, not one flat underside.
                       (loop for (step-out height) in *column-cap-steps*
                             for y1 = under then y0
                             for y0 = (- y1 height)
                             for d = (- out step-out)
                             do (funcall box "deco_" material NIL (+ x0 d) y0 (+ z0 d) (- x1 d) y1 (- z1 d)))))))))))

(defparameter *kerb-out* 0.01
  "Metres a coping's slabs stand out over the open cell they edge (DRESS-PLAN), so their fronts are drawn
before the floor's.")
(defparameter *kerb-down* 0.49 "Metres they reach down its floor's front: all but the slab's underside.")

(defparameter *pilaster-base-rise* 0.04
  "Metres a pilaster's base stands over the plinth it wraps (DRESS-PLAN).")

(defparameter *landing-longest* 1.6
  "How long a landing may be, of its flight's width, for its sides to run on in the flight's courses with no
plinth (DRESS-PLAN; as blocks.lisp's *LANDING-MOST*).")

(defparameter *unskirted* '("beam" "timber" "platform" "bedding" "bunk" "mat" "bedroll")
  "The materials a box may be of that no plinth runs round (DRESS-PLAN): timber. Skirted in stone the town's beds
stood in stone tubs and its counters on a stone base.")

(defparameter *leg* 0.09 "How thick a table's or bunk's leg is, in metres.")

(defparameter *shelf* 0.5 "How far apart a bookcase's shelves are, and its books' rows in their texture (`books`, 2.5 m tall).")
(defparameter *bookcase-off* 0.14 "How far a bookcase stands from its wall, past the skirting.")
(defparameter *bookcase-deep* 0.42 "How deep it is.")

(defun bookcase-boxes (x0 z0 x1 z1 dir height)
  "A bookcase facing DIR against the far edge of the rectangle, as (MATERIAL X0 Y0 Z0 X1 Y1 Z1) over the floor: its
books, one box with a picture of five rows of them, first, then the frame round it standing out before them: posts at
its ends and every metre and a half or so, a board under every row and one on top."
  (let* ((deep (if (member dir '(:north :south)) :z :x))
         (u0 (if (eq deep :z) x0 z0)) (u1 (if (eq deep :z) x1 z1))
         (wall (ecase dir (:north z1) (:south z0) (:west x1) (:east x0)))
         (s (if (member dir '(:north :west)) -1 1))
         (back *bookcase-off*) (front (+ back *bookcase-deep*)) (post 0.06))
    (flet ((piece (material u0 y0 v0 u1 y1 v1)
             (let ((a (+ wall (* s v0))) (b (+ wall (* s v1))))
               (if (eq deep :z)
                   (list material u0 y0 (min a b) u1 y1 (max a b))
                   (list material (min a b) y0 u0 (max a b) y1 u1)))))
      (append (list (piece "books" (+ u0 0.02) 0.02 (+ back 0.02) (- u1 0.02) (- height 0.02) (- front 0.12)))
              (loop with n = (max 1 (round (- u1 u0) 1.5))
                    for i from 0 to n
                    for u = (+ u0 (* i (/ (- u1 u0 post) n)))
                    collect (piece "timber" u 0 back (+ u post) (- height 0.03) front))
              (loop for k from 0 below (round height *shelf*)
                    for y = (* k *shelf*)
                    collect (piece "timber" (+ u0 0.01) (max 0.0 (- y 0.02)) (+ back 0.01) (- u1 0.01) (+ y (if (= k 0) 0.06 0.03)) (- front 0.015)))
              (list (piece "timber" (- u0 0.03) (- height 0.04) (- back 0.02) (+ u1 0.03) (+ height 0.03) (+ front 0.03)))))))

(defparameter *toppled-height* 0.95 "How high a table on its side stands, in metres: its top's width.")
(defparameter *toppled-top* 0.08 "How thick its top is.")
(defparameter *toppled-legs* 0.68 "How far its legs stick out behind it.")

(defun toppled-boxes (x0 z0 x1 z1 dir)
  "A table on its side in the rectangle, its top at the DIR edge: (X0 Y0 Z0 X1 Y1 Z1) each over the floor, the top first,
then its rail and four legs."
  (let* ((deep (if (member dir '(:north :south)) :z :x))
         (u0 (if (eq deep :z) x0 z0)) (u1 (if (eq deep :z) x1 z1))
         (front (ecase dir (:north z0) (:south z1) (:west x0) (:east x1)))
         (s (if (member dir '(:north :west)) 1 -1))
         (h *toppled-height*) (l *leg*))
    (flet ((piece (u0 y0 v0 u1 y1 v1)    ; V from the top's face, back
             (let ((a (+ front (* s v0))) (b (+ front (* s v1))))
               (if (eq deep :z)
                   (list u0 y0 (min a b) u1 y1 (max a b))
                   (list (min a b) y0 u0 (max a b) y1 u1)))))
      (let ((top *toppled-top*) (in 0.07))
        (list* (piece u0 0 0 u1 h top)
               (loop for u in (list (+ u0 in) (- u1 in l))
                     collect (piece u in top (+ u l) (+ in l) *toppled-legs*)
                     collect (piece u (- h in l) top (+ u l) (- h in) *toppled-legs*)))))))

(defparameter *diagonal-trim-box* 1.5
  "The tallest box, in metres, in a 45° wall's own cell that the band and cornice still run over (a dais
running on to the wall).")

(defun dress-plan (blueprint plan box &optional plug-box)
  "Add the trim BLUEPRINT's dress lines ask for (*DRESS-FEATURES*) to storey PLAN, through BOX
(BLUEPRINT-GEOMETRY's). Each face of a wall, pillar or lintel that a plain floor cell
(DRESS-FLOOR-P) looks onto gets the features its height reaches; the pieces along one face
are joined into runs, so a band is one box per wall. A doorway gets, through PLUG-BOX (called
with the face's direction before BOX's arguments), what its wall would have if it were shut: the
plinth, the cornice and pilasters the opening leaves out, which go in with its plug."
  (let* ((k (storey plan)) (base (storey-base k)) (rows (rows plan))
         (nr (length rows)) (nc (length (aref rows 0)))
         (runs (make-hash-table :test 'equal))      ; (feature dir face y0 y1) -> ((a0 . a1) ...)
         (plug-runs (make-hash-table :test 'equal)) ; the same, across doorways
         (way-runs (make-hash-table :test 'equal))  ; and of those, across the ways through,
         (window-runs (make-hash-table :test 'equal)) ; and across window spots
         (torches (make-hash-table :test 'equal))   ; (dir face) -> torch cells' middles along it
         (band-cuts (make-hash-table :test 'equal))) ; (dir face) -> tall hangings' (middle . half-width) along it
    (labels ((covers (rr cc y0 y1)
               (and (< -1 rr nr) (< -1 cc nc) (cell-covers-up blueprint k rr cc y0 y1)))
             (along (dir r c)
               ;; The cell's extent along the face, and the face's coordinate across it.
               (multiple-value-bind (x0 x1) (col-span blueprint c)
                 (multiple-value-bind (z0 z1) (row-span blueprint r)
                   (ecase dir
                     (:north (values x0 x1 z0)) (:south (values x0 x1 z1))
                     (:west (values z0 z1 x0)) (:east (values z0 z1 x1))))))
             (open-p (rr cc)
               ;; Open, its doorway's open channel too (a canal's `door canal, open`).
               (and (< -1 rr nr) (< -1 cc nc)
                    (let ((actions (char-actions blueprint (char (aref rows rr) cc))))
                      (and (action :open actions) (every (lambda (a) (member (first a) '(:open :door))) actions)))))
             (aloft-p (rr cc)
               ;; An open cell of an upper storey, the hall below reaching up past it: the band alone
               ;; runs on along its walls. It stopped in mid-wall where the upper floor did (the
               ;; terrace), and broke over the head of a stair.
               (and (plusp k) (< 0 rr (1- nr)) (< 0 cc (1- nc)) (open-p rr cc)))
             (flight-p (rr cc)
               ;; A stair: the band runs on along it till its steps climb past, though its top is higher.
               ;; It stopped at the stair's foot, a scrap of carving in mid-wall (the Black Sun's pit).
               (and (< 0 rr (1- nr)) (< 0 cc (1- nc)) (action :stairs (char-actions blueprint (char (aref rows rr) cc)))))
             (step-box-p (rr cc)
               ;; A step built of a box (the Chained King's throne's): it shows its own front, no plinth.
               ;; With one round it, the lowest looked like a tray.
               (and (< 0 rr (1- nr)) (< 0 cc (1- nc))
                    (let ((box (action :box (char-actions blueprint (char (aref rows rr) cc)))))
                      (and box (fourth box) (string-equal (fourth box) "stair")
                           (eql 0.0 (float (second box) 0f0)) (realp (third box)) (< (third box) (- (* 2 *max-riser*) 0.01))))))
             (wooden-p (rr cc)
               ;; A box of timber standing on the floor: a bed, a counter, a crate, a palisade.
               (and (< -1 rr nr) (< -1 cc nc)
                    (let ((box (action :box (char-actions blueprint (char (aref rows rr) cc)))))
                      (and box (eql 0.0 (float (second box) 0f0)) (fourth box)
                           (find (fourth box) *unskirted* :test #'string-equal)))))
             (step-side-p (rr cc sr sc)
               ;; A step (STEP-BOX-P), or the side of the platform its flight climbs to, along the same face:
               ;; the plinth stopped half way along it.
               (loop for way in '(1 -1)
                     thereis (loop for m from 0
                                   for r2 = (+ rr (* m way sr)) for c2 = (+ cc (* m way sc))
                                   while (and (< 0 r2 (1- nr)) (< 0 c2 (1- nc))
                                              (action :box (char-actions blueprint (char (aref rows r2) c2))))
                                   thereis (step-box-p r2 c2))))
             (landing-side-p (rr cc r c sr sc)
               ;; The side of a short landing whose flight's side runs on from it in one plane, seen from R C
               ;; (the Wyrm's grand stair's): laid in the steps' courses (blocks.lisp's LANDING-OF), so a
               ;; plinth along it stopped half way along one face.
               (flet ((side-p (m) (let ((r2 (+ rr (* m sr))) (c2 (+ cc (* m sc))))
                                    (and (< 0 r2 (1- nr)) (< 0 c2 (1- nc)) (covers r2 c2 0.0 0.4)
                                         (not (flight-p r2 c2)) (not (covers (+ r (* m sr)) (+ c (* m sc)) 0.0 0.4))))))
                 (loop for way in '(1 -1)
                       for end = (loop for m = 0 then (+ m way) while (side-p m) finally (return m))
                       for rf = (+ rr (* end sr)) for cf = (+ cc (* end sc))
                       thereis (and (flight-p rf cf) (not (flight-p (+ r (* end sr)) (+ c (* end sc))))
                                    (multiple-value-bind (r0 c0 r1 c1) (region-bounds (region rows rf cf))
                                      (let* ((back (loop for m = 0 then (- m way) while (side-p m) finally (return m)))
                                             (cells (1- (abs (- end back))))
                                             (north-south (/= 0 sr)))
                                        (<= (* cells (if north-south 1.0 0.5))
                                            (* *landing-longest* (if north-south (* 0.5 (1+ (- c1 c0))) (float (1+ (- r1 r0))))))))))))
             (plinth-ends-p (ra ca rr cc)
               ;; Round the corner of wall cell RR CC, cell RA CA has no plinth to meet: a stair, or a drop
               ;; (but a parapet's face, whose plinth runs on over it). Wrapped round it all the same, a
               ;; doorway's stuck out past the wall over the stair (the Black Sun's gallery).
               (or (flight-p ra ca)
                   (and (open-p ra ca)
                        (not (and (< 0 rr (1- nr)) (< 0 cc (1- nc))
                                  (action :box (char-actions blueprint (char (aref rows rr) cc))))))))
             (flight-clip (dir r c y lo hi)
               ;; LO to HI along DIR's face of stair cell R C, as far as its steps are lower than Y: a step
               ;; level with the band's top would lie in one plane with it. NIL NIL where none is.
               (destructuring-bind (climb from to &rest rest) (rest (flight-p r c))
                 (declare (ignore rest))
                 (if (or (<= to from) (< to (- y 1e-3)))
                     (values lo hi)
                     (multiple-value-bind (r0 c0 r1 c1) (region-bounds (region rows r c))
                       (let* ((n (max 1 (ceiling (- (- to from) 1e-4) *max-riser*)))
                              (low (/ (loop for i from 1 to n count (< (+ from (* (- to from) (/ i n))) (- y 1e-3))) n))
                              (x0 (col-span blueprint c0)) (x1 (nth-value 1 (col-span blueprint c1)))
                              (z0 (row-span blueprint r0)) (z1 (nth-value 1 (row-span blueprint r1))))
                         ;; The face it climbs to, or its foot's: buried behind the top step.
                         (unless (eq (null (member climb '(:north :south))) (null (member dir '(:west :east))))
                           (return-from flight-clip (values NIL NIL)))
                         (ecase climb
                           (:north (setf lo (max lo (- z1 (* low (- z1 z0))))))
                           (:south (setf hi (min hi (+ z0 (* low (- z1 z0))))))
                           (:east (setf hi (min hi (+ x0 (* low (- x1 x0))))))
                           (:west (setf lo (max lo (- x1 (* low (- x1 x0)))))))
                         (if (< (+ lo 1e-3) hi) (values lo hi) (values NIL NIL)))))))
             (over-water-p (rr cc)
               ;; An open cell right over one the trim doesn't run along (a canal's water): the cornice
               ;; over it is this storey's to lay. Over a floor below, that floor's cell lays it.
               (let ((below (and (plusp k) (find (1- k) (plans blueprint) :key #'storey))))
                 (and below
                      (action :water (char-actions blueprint (char (aref (rows below) rr) cc))))))
             (floor-p (rr cc)
               (and (< -1 rr nr) (< -1 cc nc) (slab-cell-p blueprint k rr cc) (not (covers rr cc 0.0 0.1))))
             (convex-p (rr cc fr fc y0 y1)
               ;; Past the end of a face: an interior cell on the wall's side that doesn't cover,
               ;; beside floor that doesn't either, is the wall's outer corner (a pillar's).
               (and (< 0 rr (1- nr)) (< 0 cc (1- nc))
                    (not (covers rr cc y0 y1)) (not (covers fr fc y0 y1))))
             (note (feature dir face y0 y1 a0 a1)
               (push (cons a0 a1) (gethash (list feature dir face y0 y1) runs)))
             (merge-runs (pieces)
               ;; Join pieces end to end into runs.
               (let ((merged ()))
                 (dolist (p (sort (copy-list pieces) #'< :key #'car) merged)
                   (if (and merged (<= (car p) (+ (cdar merged) 1e-3)))
                       (setf (cdar merged) (max (cdar merged) (cdr p)))
                       (push (cons (car p) (cdr p)) merged)))))
             (spec-of (name)
               (find name (dress blueprint) :key (lambda (f) (intern (string-upcase (first f)) :keyword))))
             (pilaster-base (box dir face p width depth)
               ;; The plinth wrapped round a pilaster's foot, a little taller than the plinth beside
               ;; it so no two tops share a plane: without it the pilaster came down in front of the
               ;; plinth to the floor.
               (let ((plinth (spec-of :plinth)))
                 (when plinth
                   (destructuring-bind (height out) (cddr plinth)
                     (dress-box box dir face (+ depth out) (- p (/ width 2) out) (+ p (/ width 2) out)
                                base (+ base height *pilaster-base-rise*) (second plinth) NIL)))))
             (pilaster-spots (merged dir face)
               ;; Where pilasters stand along the runs MERGED of the face at FACE.
               (destructuring-bind (spacing width depth offset) (cddr (spec-of :pilasters))
                 (declare (ignore depth))
                 (let ((origin (+ (/ (if (member dir '(:north :south)) (block-width blueprint) (block-depth blueprint)) -2)
                                  offset))
                       (near (gethash (list dir face) torches)))
                   (loop for (a0 . a1) in merged
                         when (<= (+ width 1.0) (- a1 a0))
                           nconc (loop for p = (+ origin (* spacing (ceiling (- a0 origin (/ width -2) 1e-3) spacing)))
                                         then (+ p spacing)
                                       while (<= (+ p (/ width 2)) (+ a1 1e-3))
                                       when (and (<= (- a0 1e-3) (- p (/ width 2)))
                                                 (notany (lambda (tz) (< (abs (- tz p)) *pilaster-torch-reach*)) near))
                                         collect p)))))
             (across-p (p width pieces)
               ;; True if a pilaster WIDTH wide at P stands across any of PIECES, (a0 . a1) each.
               (some (lambda (r) (and (< (car r) (+ p (/ width 2))) (> (cdr r) (- p (/ width 2))))) pieces))
             (standing-spots (key dir face width)
               ;; Where KEY's pilasters stand for good: a window's spot counts as the wall it mostly is,
               ;; or the metre of wall between two had none, but one across a spot goes with its plug.
               (let ((windows (gethash key window-runs)))
                 (remove-if (lambda (p) (across-p p width windows))
                            (pilaster-spots (merge-runs (append windows (gethash key runs))) dir face)))))
      ;; A parapet's face over a drop (a gallery's): the plinth runs on along its foot there too, from
      ;; the end it wraps round, as along its face on the floor's side. It stopped at the corner.
      (let ((plinth (spec-of :plinth)))
        (when plinth
          (destructuring-bind (height depth) (cddr plinth)
            (dotimes (r nr)
              (dotimes (c nc)
                (when (and (< 0 r (1- nr)) (< 0 c (1- nc)) (open-p r c))
                  (loop for (dir dr dc) in '((:north -1 0) (:south 1 0) (:west 0 -1) (:east 0 1))
                        for rr = (+ r dr) for cc = (+ c dc)
                        for (sr sc) = (if (zerop dr) '(1 0) '(0 1))
                        when (and (< 0 rr (1- nr)) (< 0 cc (1- nc)) (slab-cell-p blueprint k rr cc)
                                  (action :box (char-actions blueprint (char (aref rows rr) cc)))
                                  (covers rr cc 0.0 height))
                          do (multiple-value-bind (a0 a1 face) (along dir r c)
                               (let ((lo a0) (hi a1))
                                 (when (convex-p (- rr sr) (- cc sc) (- r sr) (- c sc) 0.0 height) (decf lo depth))
                                 (when (convex-p (+ rr sr) (+ cc sc) (+ r sr) (+ c sc) 0.0 height) (incf hi depth))
                                 (note :plinth dir face 0.0 height lo hi))))))))))
      (dotimes (r nr)
        (dotimes (c nc)
          (when (or (dress-floor-p blueprint k r c) (edge-door-p blueprint k r c) (low-box-top blueprint k r c)
                    (aloft-p r c))
            (let ((ceiling (cell-ceiling blueprint k r c))
                  (aloft (aloft-p r c))
                  (edge (edge-door-p blueprint k r c))
                  (standing (and (not (dress-floor-p blueprint k r c)) (low-box-top blueprint k r c))))
              (loop for (dir dr dc) in '((:north -1 0) (:south 1 0) (:west 0 -1) (:east 0 1))
                    for rr = (+ r dr) for cc = (+ c dc)
                    ;; Along the face: the cells before and after this one, on each side.
                    for (sr sc) = (if (zerop dr) '(1 0) '(0 1))
                    ;; A doorway's cell dresses only the side wall it runs up against at the
                    ;; block's corner, and its jambs only with the plinth, which wraps round
                    ;; them (else it stopped at the corner and the jamb came down to the floor): so a doorway wall to wall (a canal's)
                    ;; carries the trim on to the block's edge, to meet the next block's.
                    for corner = (and (member rr (list 0 (1- nr))) (member cc (list 0 (1- nc))))
                    ;; A doorway's jamb takes the plinth only (EDGE below), turned round its corner.
                    when (and (< -1 rr nr) (< -1 cc nc)
                              (or (not edge) corner (open-p rr cc)
                                  (find "plinth" (dress blueprint) :key #'first :test #'string-equal)))
                    do (multiple-value-bind (a0 a1 face) (along dir r c)
                         ;; A tall hanging or a relief on this face breaks the band behind it, and so
                         ;; does a banner hung from above the band's foot (over the town's gates).
                         (let ((banner (action :banner (char-actions blueprint (char (aref rows r) c))))
                               (band (spec-of :band)))
                           (when (and banner (or (tall-hanging-p (second banner))
                                                 (and band (< (third band) (third banner)))))
                             (push (cons (/ (+ a0 a1) 2) (hanging-half-width (second banner)))
                                   (gethash (list dir face) band-cuts))))
                         (when (action :torch (char-actions blueprint (char (aref rows rr) cc)))
                           (push (/ (+ a0 a1) 2) (gethash (list dir face) torches)))
                         (loop for (feature material . numbers) in (dress blueprint)
                               for name = (intern (string-upcase feature) :keyword)
                               unless (eq name :columns)  ; DRESS-COLUMNS', by pillar, not by face
                               do (multiple-value-bind (y0 y1)
                                      (ecase name
                                        (:plinth (values 0.0 (first numbers)))
                                        (:cornice (if (and ceiling
                                                           ;; ROOF: under the block's roof alone.
                                                           (or (eql 0 (third numbers)) (null (third numbers))
                                                               (<= (- (storey-top blueprint (1- (storeys blueprint))) 0.01)
                                                                   (+ (storey-base k) ceiling))))
                                                      (values (- ceiling (first numbers)) ceiling)
                                                      (values NIL NIL)))
                                        (:pilasters (if ceiling (values 0.0 ceiling) (values NIL NIL)))
                                        (:ribs (values NIL NIL))
                                        (:coping (values 0.0 (first numbers)))
                                        (:band (if (and ceiling (< (+ (first numbers) (second numbers) 0.5) ceiling))
                                                   (values (first numbers) (+ (first numbers) (second numbers)))
                                                   (values NIL NIL))))
                                    ;; Over lava, a pit or a ford, the plinth stands on the sunk floor (SUNK-FLOOR-DEPTH).
                                    (when (and y0 (eq name :plinth) (sunk-floor-depth blueprint k r c))
                                      (setf y0 (- (sunk-floor-depth blueprint k r c))))
                                    (cond ((null y0))
                                          ((and aloft (not (eq name :band))
                                                (not (and (eq name :cornice) (over-water-p r c)))))
                                          ;; Over a dais or an altar, only what clears it: the cornice.
                                          ;; The band is drawn only, so it may lie on the line itself (a flight's
                                          ;; headroom: at 2 m over a 2.5 m flight's top it was left out by a hair).
                                          ((and standing (or (< y0 (+ standing (if (eq name :band) -0.05 0.05))) (member name '(:pilasters :coping)))
                                                (not (and (eq name :plinth) (sunk-floor-depth blueprint k r c)))
                                                ;; Furniture nudged clear of the wall: the plinth runs on behind it.
                                                (not (and (eq name :plinth)
                                                          (action :nudge (char-actions blueprint (char (aref rows r) c)))))
                                                (not (and (eq name :band) (flight-p r c)))))
                                          ((eq name :coping)
                                           (when (open-p rr cc)
                                             (let ((depth (second numbers)) (lo a0) (hi a1))
                                               ;; A strip along a west or east edge gives way to one along
                                               ;; the cell's north or south edge, which runs across it,
                                               ;; and runs on round a corner of the channel into the
                                               ;; floor beyond, where the next cell's strip begins.
                                               (when (member dir '(:west :east))
                                                 (if (open-p (- r 1) c) (incf lo depth)
                                                     (when (floor-p (- r 1) c) (unless (or (open-p (- rr 1) cc) (not (floor-p (- rr 1) cc))) (decf lo depth))))
                                                 (if (open-p (+ r 1) c) (decf hi depth)
                                                     (when (floor-p (+ r 1) c) (unless (or (open-p (+ rr 1) cc) (not (floor-p (+ rr 1) cc))) (incf hi depth)))))
                                               ;; Out over the open cell round a corner of the floor, as
                                               ;; its front is.
                                               (when (member dir '(:north :south))
                                                 (when (open-p r (- c 1)) (decf lo *kerb-out*))
                                                 (when (open-p r (+ c 1)) (incf hi *kerb-out*)))
                                               (note name dir face y0 y1 lo hi))))
                                          ((and edge (not corner) (not (eq name :plinth))))
                                          ;; A string course only along a wall that goes on up past it,
                                          ;; or a gallery's or bridge's thick floor (a hang) whose front
                                          ;; it runs on along, and a pillar's face between two stretches
                                          ;; of such a front: on a gallery's pillar under a thin gallery,
                                          ;; it was a scrap of carving with nothing beside it.
                                          ((and (eq name :band) (not (covers rr cc y0 (+ y1 1.0)))
                                                ;; A thick floor's front: a hang going on behind its face (a
                                                ;; gallery's, a bridge's), not a lintel the wall's thickness
                                                ;; over a doorway (the town's), which had a scrap over each door.
                                                (flet ((hang-p (r2 c2)
                                                         (flet ((hang-at (r3 c3)
                                                                  (and (< -1 r3 nr) (< -1 c3 nc)
                                                                       (action :hang (char-actions blueprint (char (aref rows r3) c3))))))
                                                           (and (hang-at r2 c2) (hang-at (+ r2 (- rr r)) (+ c2 (- cc c)))))))
                                                  (not (or (hang-p rr cc)
                                                           ;; Along the face, either way, past the pillar's width.
                                                           (loop for k from 1 to 4
                                                                 thereis (and (hang-p (+ rr (* k sr)) (+ cc (* k sc)))
                                                                              (hang-p (- rr (* k sr)) (- cc (* k sc))))))))))
                                          ((and (eq name :plinth) (or (action :unskirted (char-actions blueprint (char (aref rows rr) cc)))
                                                                      (wooden-p rr cc) (step-side-p rr cc sr sc) (landing-side-p rr cc r c sr sc))))
                                          ((covers rr cc y0 y1)
                                           (let ((depth (if (eq name :band) (third numbers) (second numbers))) (lo a0) (hi a1))
                                             (unless (eq name :pilasters)
                                               (when (and (convex-p (- rr sr) (- cc sc) (- r sr) (- c sc) y0 y1)
                                                          (not (and (eq name :plinth) (plinth-ends-p (- rr sr) (- cc sc) rr cc))))
                                                 (decf lo depth))
                                               (when (and (convex-p (+ rr sr) (+ cc sc) (+ r sr) (+ c sc) y0 y1)
                                                          (not (and (eq name :plinth) (plinth-ends-p (+ rr sr) (+ cc sc) rr cc))))
                                                 (incf hi depth)))
                                             (when (and (eq name :band) (flight-p r c))
                                               (multiple-value-setq (lo hi) (flight-clip dir r c y1 lo hi)))
                                             (when lo (note name dir face y0 y1 lo hi))))
                                          ;; A doorway: what its plug's face would have.
                                          ((and plug-box (action :door (char-actions blueprint (char (aref rows rr) cc))))
                                           (push (cons a0 a1) (gethash (list name dir face y0 y1) plug-runs))
                                           (push (cons a0 a1)
                                                 (gethash (list name dir face y0 y1)
                                                          (if (equal (second (action :door (char-actions blueprint (char (aref rows rr) cc)))) "window")
                                                              window-runs way-runs)))))))))))))
      (let ((pilasters ())    ; (dir face p width depth y1 material) each
            (plug-pilasters ()) ; and those across a doorway or a window's spot, for its plug
            (cornices ()))    ; (dir face depth y0 y1 material runs) each
        (maphash
         (lambda (key pieces)
           (destructuring-bind (name dir face y0 y1) key
             (let* ((spec (spec-of name))
                    (material (second spec)) (numbers (cddr spec))
                    (depth (if (member name '(:pilasters :band)) (third numbers) (second numbers)))
                    (merged (merge-runs pieces)))
               (if (eq name :pilasters)
                   (dolist (p (standing-spots key dir face (second numbers)))
                     (push (list dir face p (second numbers) depth y1 material) pilasters))
                   (if (eq name :cornice)
                       (push (list dir face depth y0 y1 material merged) cornices)
                       (let ((kept (if (eq name :band) (cut-runs merged (gethash (list dir face) band-cuts)) merged)))
                         (loop for (a0 . a1) in kept
                               do (if (eq name :coping)
                                      ;; Kerbstones: over the edge and down the floor's front.
                                      (dress-box box dir (if (member dir '(:north :west)) (- face *kerb-out*) (+ face *kerb-out*))
                                                 (+ depth *kerb-out*) a0 a1 (- base *kerb-down*) (+ base y1) material NIL)
                                      (dress-box box dir face depth a0 a1 (+ base y0) (+ base y1) material NIL)))
                         ;; What a hanging cut out of the band, kept apart: PLACE-BLOCK puts it back
                         ;; where the hanging was left out (blocks.lisp's band gaps).
                         (when (eq name :band)
                           (loop for (a0 . a1) in (subtract-runs merged kept)
                                 do (dress-box (lambda (prefix &rest rest) (declare (ignore prefix))
                                                 (apply box "deco_bandgap_" rest))
                                               dir face depth a0 a1 (+ base y0) (+ base y1) material NIL)))))))))
         runs)
        ;; A pilaster where a doorway's or window's wall, shut, would have one that it hasn't now.
        (when plug-box
          (maphash
           (lambda (key pieces)
             (destructuring-bind (name dir face y0 y1) key
               (declare (ignore y0))
               (when (eq name :pilasters)
                 (let* ((spec (spec-of name)) (numbers (cddr spec)) (width (second numbers))
                        (old (standing-spots key dir face width)))
                   (dolist (p (pilaster-spots (merge-runs (append pieces (gethash key runs))) dir face))
                     (when (and (notany (lambda (q) (near q p)) old)
                                (across-p p width pieces))
                       (push (list dir face p width (third numbers) y1 (second spec)) plug-pilasters)))))))
           plug-runs))
        ;; Ribs: a beam from each pilaster on a north or west face to the one facing it. It rests on
        ;; both pilasters, which stop under it, and runs on into the walls, the cornice breaking round
        ;; it, so the timber is carried by stone rather than ending in the frieze.
        ;; A window's spot carries one too: its top, wall whether it opens or not, is under the rib.
        (let ((ribs (find "ribs" (dress blueprint) :key #'first :test #'string-equal))
              (carriers (append pilasters
                                (remove-if (lambda (pilaster)
                                             (destructuring-bind (dir face p width depth y1 material) pilaster
                                               (declare (ignore depth material))
                                               (loop for (name d f nil y) being the hash-keys of way-runs using (hash-value ways)
                                                     thereis (and (eq name :pilasters) (eq d dir) (near f face) (near y y1)
                                                                  (across-p p width ways)))))
                                           plug-pilasters)))
              (rested ())     ; (pilaster . the rib's underside) each
              (breaks ()))    ; (dir face a0 a1 y0) each: a rib's end in a wall
          (when ribs
            (destructuring-bind (material height span &optional (corbel 0.0)) (rest ribs)
              (loop for pilaster in carriers
                    for (dir face p width depth y1) = pilaster
                    for other = (find-if (lambda (q) (and (eq (first q) (if (eq dir :north) :south :east))
                                                          (near (third q) p) (near (sixth q) y1)
                                                          (< face (second q) (+ face span 1e-3))))
                                         carriers)
                    when (and (member dir '(:north :west)) other
                              (rib-clear-p blueprint k dir face (second other) p width y1))
                      do (let ((a0 (- p (/ width 2))) (a1 (+ p (/ width 2))) (under (- y1 height)))
                           (dress-box box dir face (- (second other) face) a0 a1
                                      (+ base under) (+ base y1) material T "rib_")
                           ;; A corbel under each end, against its pilaster, cut off at 45°: the
                           ;; rib springs from the pilaster rather than resting on its top.
                           (when (plusp corbel)
                             (let* ((ns (eq dir :north))
                                    (near0 (+ face depth)) (far0 (- (second other) (fifth other)))
                                    (y0 (+ base under (- corbel))) (y1 (+ base under)))
                               (loop for (f0 f1 corner) in (list (list near0 (+ near0 corbel) :left)
                                                                 (list (- far0 corbel) far0 :right))
                                     do (if ns
                                            (funcall box "deco_chamfer_rib_" material NIL a0 y0 f0 a1 y1 f1 (list :chamfer :x corner))
                                            (funcall box "deco_chamfer_rib_" material NIL f0 y0 a0 f1 y1 a1 (list :chamfer :z corner))))))
                           (push (cons pilaster under) rested)
                           (push (cons other under) rested)
                           (push (list dir face a0 a1 under) breaks)
                           (push (list (first other) (second other) a0 a1 under) breaks)))))
          (loop for (dir face p width depth y1 material) in plug-pilasters
                for under = (cdr (assoc-if (lambda (q) (and (eq (first q) dir) (near (second q) face) (near (third q) p) (near (sixth q) y1)))
                                           rested))
                ;; Named apart from the plug's other trim: a doorway the Maw has bitten leaves it out.
                do (let ((plug (lambda (prefix material solid &rest coords)
                                 (apply plug-box dir (format NIL "~apilaster_" prefix) material solid coords))))
                     (dress-box plug dir face depth (- p (/ width 2)) (+ p (/ width 2)) base (+ base (or under y1)) material T)
                     (pilaster-base plug dir face p width depth)))
          (loop for pilaster in pilasters
                for (dir face p width depth y1 material) = pilaster
                do (dress-box box dir face depth (- p (/ width 2)) (+ p (/ width 2))
                              base (+ base (or (cdr (assoc pilaster rested)) y1)) material T)
                   (pilaster-base box dir face p width depth))
          (loop for (dir face depth y0 y1 material runs) in cornices
                for cuts = (sort (loop for (d f a0 a1 under) in breaks
                                       when (and (eq d dir) (near f face) (< under y1))
                                         collect (cons a0 a1))
                                 #'< :key #'car)
                do (loop for (a0 . a1) in runs
                         do (let ((from a0))
                              (loop for (c0 . c1) in cuts
                                    when (and (< c0 a1) (> c1 from))
                                      do (when (> c0 (+ from 1e-3))
                                           (dress-box box dir face depth from c0 (+ base y0) (+ base y1) material T))
                                         (setf from (max from c1)))
                              (when (> a1 (+ from 1e-3))
                                (dress-box box dir face depth from a1 (+ base y0) (+ base y1) material T))))))
        ;; Across the doorways, for their plugs: the plinth and cornice where the opening is.
        (when plug-box
          (maphash
           (lambda (key pieces)
             (destructuring-bind (name dir face y0 y1) key
               (let* ((spec (spec-of name)) (material (second spec)) (numbers (cddr spec))
                      (plug (lambda (prefix material solid &rest coords)
                              (apply plug-box dir prefix material solid coords))))
                 (unless (eq name :pilasters)
                   (loop for (a0 . a1) in (merge-runs pieces)
                         do (dress-box plug dir face (if (eq name :band) (third numbers) (second numbers))
                                       a0 a1 (+ base y0) (+ base y1) material (eq name :cornice)))))))
           plug-runs))))))

(defparameter *hanging-half-width* 2.0
  "Half the width of the band a tall hanging or relief breaks (DRESS-PLAN): it hangs in front of it.")

(defparameter *banner-half-width* 0.65
  "And half of what a plain banner breaks, 1.14 m wide, where it hangs across the band.")

(defun tall-hanging-p (who)
  "True if a banner of WHO (or one it may choose) is one of the high quarter's tall tapestries, a
relief or a god's statue, as tall as the band is high: the band breaks round it rather than running
across it."
  (or (search "tall-" who) (search "relief-" who) (search "statue-" who)))

(defparameter *hanging-half-widths* '(("relief-black-sun" . 2.9))
  "And for those wider than the rest: the black sun of the bosses' halls is 5.4 m across.")

(defun hanging-half-width (who)
  "Half the width of the band a banner of WHO breaks."
  (cond ((cdr (assoc who *hanging-half-widths* :test #'search)))
        ((tall-hanging-p who) *hanging-half-width*)
        (T *banner-half-width*)))

(defun diagonal-hung-p (blueprint plan x z)
  "True if a tall hanging (TALL-HANGING-P) is drawn in PLAN within its HANGING-HALF-WIDTH of X Z: a 45°
wall's band there is a gap piece, as behind one on a square wall."
  (let ((rows (rows plan)))
    (loop for r below (length rows)
          thereis (loop for c below (length (aref rows r))
                        for banner = (action :banner (char-actions blueprint (char (aref rows r) c)))
                        thereis (and banner (tall-hanging-p (second banner))
                                     (multiple-value-bind (cx0 cx1) (col-span blueprint c)
                                       (multiple-value-bind (cz0 cz1) (row-span blueprint r)
                                         (< (+ (expt (- (/ (+ cx0 cx1) 2) x) 2) (expt (- (/ (+ cz0 cz1) 2) z) 2))
                                            (expt (hanging-half-width (second banner)) 2)))))))))

(defun cut-runs (runs cuts)
  "RUNS, (A0 . A1) each, with each of CUTS, a (MIDDLE . HALF-WIDTH), cut out."
  (let ((runs (copy-list runs)))
    (loop for (m . half) in cuts
          for c0 = (- m half) for c1 = (+ m half)
          do (setf runs (loop for (a0 . a1) in runs
                              if (or (<= a1 c0) (>= a0 c1)) collect (cons a0 a1)
                              else nconc (append (when (> c0 (+ a0 1e-3)) (list (cons a0 c0)))
                                                 (when (> a1 (+ c1 1e-3)) (list (cons c1 a1)))))))
    runs))

(defun subtract-runs (runs taken)
  "The parts of RUNS, (A0 . A1) each, that none of TAKEN covers."
  (let ((left (copy-list runs)))
    (loop for (t0 . t1) in taken
          do (setf left (loop for (a0 . a1) in left
                              if (or (<= a1 (+ t0 1e-3)) (>= a0 (- t1 1e-3))) collect (cons a0 a1)
                              else nconc (append (when (> t0 (+ a0 1e-3)) (list (cons a0 t0)))
                                                 (when (> a1 (+ t1 1e-3)) (list (cons t1 a1)))))))
    left))

(defun dress-box (box dir face depth a0 a1 y0 y1 material solid &optional (prefix (if solid "" "deco_")))
  "A box of trim DEPTH out into the room from the face at FACE (looked onto from DIR's side),
A0 to A1 along it, Y0 to Y1 up, through BOX (BLUEPRINT-GEOMETRY's), its name starting with PREFIX."
  (let* ((into (if (member dir '(:north :west)) depth (- depth)))
         (f0 (min face (+ face into))) (f1 (max face (+ face into))))
    (if (member dir '(:north :south))
        (funcall box prefix material solid a0 y0 f0 a1 y1 f1)
        (funcall box prefix material solid f0 y0 a0 f1 y1 a1))))

(defun rib-clear-p (blueprint k dir from to p width ceiling)
  "True if every cell under a rib WIDTH wide at P along DIR's faces, from FROM to TO across, is
plain floor or open (a canal's channel, which it arches over) under a ceiling CEILING high:
nothing for the rib to run into."
  (multiple-value-bind (nr nc) (plan-size blueprint)
    (flet ((inside (lo hi a0 a1) (and (< lo (- a1 1e-3)) (< (+ a0 1e-3) hi))))
      (loop for r below nr
            always (loop for c below nc
                         always (multiple-value-bind (x0 x1) (col-span blueprint c)
                                  (multiple-value-bind (z0 z1) (row-span blueprint r)
                                    (or (not (if (eq dir :north)
                                                 (and (inside x0 x1 (- p (/ width 2)) (+ p (/ width 2))) (inside z0 z1 from to))
                                                 (and (inside z0 z1 (- p (/ width 2)) (+ p (/ width 2))) (inside x0 x1 from to))))
                                        (and (or (dress-floor-p blueprint k r c)
                                                 (equal (char-actions blueprint (char (aref (rows (find k (plans blueprint) :key #'storey)) r) c))
                                                        '((:open))))
                                             (let ((ceil (cell-ceiling blueprint k r c))) (and ceil (near ceil ceiling))))))))))))

;; A cave's doorways (`lips`): where a cave meets a built block, the two blocks' reveals lay flush,
;; half rock and half masonry on one face, which read as wallpaper. A lip of rough rock standing
;; proud of the cave's reveal turns that seam into an edge.
(defparameter *lip-depth* '(0.08 0.22) "Least and most metres a lip's pieces stand out of the reveal.")
(defparameter *lip-depth-levels* 3 "How many depths a lip's pieces come in, from the least to the most: neighbours level or a step apart (a centimetre or two apart, they read as cracks).")
(defparameter *lip-pieces* 5 "Pieces a lip's jamb is made of up its height, and its lintel across.")
(defparameter *lip-overlap* 0.01 "How far each piece of a lip overlaps the next, so no crack shows between them.")
(defparameter *lip-chamfer* 0.3 "A lip's top corners, cut off at 45°: how far along the lintel and down the jamb, of the doorway's width (at most a third of its height).")

(defun door-lips (side centre half base height w d)
  "The boxes (X0 Y0 Z0 X1 Y1 Z1 CUT) of a doorway's lip: each jamb in *LIP-PIECES* pieces up its
height and its lintel in as many across, so the edge is ragged. Drawn only (no collision): the doorway
keeps its width for walking. A jamb's or the lintel's piece is drawn its whole *LIP-DEPTH* deep, its CUT
(:LIP FREE ALONG) the way it stands out (:PX :NX :PZ :NZ, or :NY for the lintel's) and the axis its
doorway runs along: placing the block cuts it to a depth rolled from where it stands in the world
(SIZE-LIP-PIECE, blocks.lisp), so two lips joined in one doorway agree. The corners' CUT is
(:CHAMFER AXIS CORNER). They are flush with the wall's inner face, as a plug is: where a plug fills the
doorway the two draw the same rock in the same place, so whichever wins the depth test looks the same."
  (let* ((hi (second *lip-depth*))
         (ns (member side '(:north :south)))
         (along (if ns :x :z))
         ;; Across the wall's whole thickness, flush with its inner face (set back, a sliver of the
         ;; reveal showed round it as a bright seam) and *LIP-OVERLAP* past its outer one, so two
         ;; lips joined there overlap. That centimetre is only ever seen in a doorway joined to
         ;; another block: a sealed one's outer face looks out of the dungeon or into a wall.
         (t0 (ecase side
               (:north (- (/ d -2) *lip-overlap*)) (:south (- (/ d 2) *border*))
               (:west (- (/ w -2) *lip-overlap*)) (:east (- (/ w 2) *border*))))
         (t1 (+ t0 *border* *lip-overlap*))
         (pieces ()))
    (flet ((piece (a0 a1 y0 y1 &optional cut)
             ;; A0 A1 along the doorway, Y0 Y1 up; T0 T1 through the wall.
             (push (append (if ns (list a0 y0 t0 a1 y1 t1) (list t0 y0 a0 t1 y1 a1)) (list cut)) pieces)))
      ;; Each piece overlaps its neighbours (and the floor) by *LIP-OVERLAP*: pieces meeting edge
      ;; to edge left the odd pixel uncovered along the join, a bright crack.
      (dotimes (i *lip-pieces*)
        (let ((y0 (- (+ base (* height (/ i *lip-pieces*))) *lip-overlap*))
              (y1 (+ base (* height (/ (1+ i) *lip-pieces*)) *lip-overlap*)))
          ;; Each jamb from 1 cm into the wall, so its back face never shares the jamb's plane.
          (piece (- centre half 0.01) (+ (- centre half) hi) y0 y1 (list :lip (if ns :px :pz) along))
          (piece (- (+ centre half) hi) (+ centre half 0.01) y0 y1 (list :lip (if ns :nx :nz) along)))
        (let ((a0 (- (+ (- centre half) (* 2 half (/ i *lip-pieces*))) *lip-overlap*))
              (a1 (+ (- centre half) (* 2 half (/ (1+ i) *lip-pieces*)) *lip-overlap*)))
          (piece a0 a1 (- (+ base height) hi) (+ base height 0.01) (list :lip :ny along))))
      ;; Each top corner cut off at 45°: a prism across the wall's thickness, its legs along the lintel
      ;; and down the jamb. The same at every corner, so two lips joined in a doorway agree.
      (dolist (left '(T NIL))
        (let* ((r (min (* *lip-chamfer* 2 half) (/ height 3)))
               (top (+ base height 0.01))
               (edge (if left (- centre half) (+ centre half))))
          (piece (if left (- edge 0.01) (- edge r)) (if left (+ edge r) (+ edge 0.01)) (- top r) top
                 (list :chamfer (if ns :z :x) (if left :left :right))))))
    pieces))

(defparameter *hang-share* 7 "Percent of a scatter's open floor cells with something hanging over them.")
(defparameter *hang-clearance* 2.3 "The least a hanging prop's tip may be over the floor: a head clears it.")

(defun hang-spots (blueprint plan)
  "The cells of PLAN a `scatter` hangs things over, as (R C NAME Y): plain floor cells under a
ceiling Y over their floor, not by a doorway nor beside another, *HANG-SHARE* percent of them,
each a hanging prop of the set's whose tip stays *HANG-CLEARANCE* up."
  (let* ((k (storey plan)) (rows (rows plan))
         (nr (length rows)) (nc (length (aref rows 0)))
         (hangs (fourth (assoc (first (scatter blueprint)) *scatter-sets* :test #'string-equal)))
         (chosen (make-hash-table :test 'equal))
         (spots ()))
    (dotimes (r nr)
      (dotimes (c nc)
        (let ((ceiling (and (dress-floor-p blueprint k r c)
                            (scatter-floor-p blueprint (char-actions blueprint (char (aref rows r) c)))
                            (cell-ceiling blueprint k r c))))
          (when (and ceiling hangs
                     (every (lambda (a) (member (first a) '(:floor))) (char-actions blueprint (char (aref rows r) c)))
                     (< (cell-hash r c (+ 503 k)) *hang-share*)
                     (not (loop for dr from -1 to 1 thereis
                                (loop for dc from -3 to 3 thereis
                                      (let ((rr (+ r dr)) (cc (+ c dc)))
                                        (or (and (< -1 rr nr) (< -1 cc nc)
                                                 (action :door (char-actions blueprint (char (aref rows rr) cc))))
                                            (gethash (list rr cc) chosen)))))))
            (let* ((fits (remove-if (lambda (h) (< (- ceiling (getf (rest (assoc (first h) *prop-kinds* :test #'string-equal)) :height))
                                                   *hang-clearance*))
                                    hangs))
                   (total (reduce #'+ fits :key #'second)))
              (when (plusp total)
                (let* ((roll (mod (cell-hash r c (+ 601 k)) total))
                       (name (loop for (n w) in fits when (< roll w) return n do (decf roll w))))
                  (setf (gethash (list r c) chosen) T)
                  (push (list r c name ceiling) spots))))))))
    (nreverse spots)))

(defparameter *decal-scatter-share* 30 "Percent of a scatter's floor cells by a square wall with a decal on it.")

(defun decal-spots (blueprint plan)
  "The cells of PLAN a `scatter` lays decals by, as (R C NAME Y): plain floor cells beside a square
wall (a decal lies on no 45° wall), not by a doorway nor near another, *DECAL-SCATTER-SHARE* percent
of them, each a decal of the set's, its bottom Y up."
  (let* ((k (storey plan)) (rows (rows plan))
         (nr (length rows)) (nc (length (aref rows 0)))
         (decals (fifth (assoc (first (scatter blueprint)) *scatter-sets* :test #'string-equal)))
         (total (reduce #'+ decals :key #'second))
         (chosen (make-hash-table :test 'equal))
         (spots ()))
    (flet ((actions (r c) (char-actions blueprint (char (aref rows r) c)))
           (inside (r c) (and (< -1 r nr) (< -1 c nc))))
      (dotimes (r nr)
        (dotimes (c nc)
          (when (and decals (dress-floor-p blueprint k r c)
                     (every (lambda (a) (member (first a) '(:floor :hang))) (actions r c))
                     (scatter-floor-p blueprint (actions r c))
                     (loop for (dr dc) in '((-1 0) (1 0) (0 -1) (0 1))
                           thereis (let ((rr (+ r dr)) (cc (+ c dc)))
                                     (and (inside rr cc) (wall-like-p (actions rr cc)))))
                     (< (cell-hash r c (+ 701 k)) *decal-scatter-share*)
                     (not (loop for dr from -2 to 2 thereis
                                (loop for dc from -4 to 4 thereis
                                      (let ((rr (+ r dr)) (cc (+ c dc)))
                                        (and (inside rr cc)
                                             (or (gethash (list rr cc) chosen)
                                                 (and (<= -1 dr 1) (<= -3 dc 3) (action :door (actions rr cc))))))))))
            (let* ((roll (mod (cell-hash r c (+ 809 k)) total))
                   (pick (loop for d in decals when (< roll (second d)) return d do (decf roll (second d)))))
              (setf (gethash (list r c) chosen) T)
              (push (list r c (first pick) (third pick)) spots))))))
    (nreverse spots)))

(defun theme-spots (blueprint plan)
  "The points of PLAN where a theme may lay something on a wall (blocks.lisp's *THEME-DECALS*), as
(X Z) in the block: the middle of each 4 m bay of plain wall (the cell's middle along it, where a
relief or the descent's arch is, between the pilasters), on the floor in front of it (a pickup or a prop may be there too), when the wall is
plain a metre either side of it (wall, a relief or a window's spot: no torch, doorway or glass) and the floor
before it is plain. Every built block has them; a theme rolls each as the block is placed."
  (let* ((k (storey plan)) (rows (rows plan))
         (nr (length rows)) (nc (length (aref rows 0)))
         (spots ()))
    (labels ((ch (r c) (and (< -1 r nr) (< -1 c nc) (char (aref rows r) c)))
             (plain (r c) (and (ch r c) (dress-floor-p blueprint k r c)
                               (not (action :bookcase (char-actions blueprint (ch r c))))))
             ;; Wall, a relief's too (a theme with niches draws it plain), or a window's spot, which
             ;; is wall unless a neighbour's window meets it (and opening one takes down what lies on it).
             (wall (r c) (let ((a (and (ch r c) (char-actions blueprint (ch r c)))))
                           (or (eql #\# (ch r c))
                               (and (action :wall a) (not (action :glass a)) (not (action :torch a))
                                    (not (action :decal a)) (not (action :banner a)))
                               (equal (second (action :door a)) "window"))))
             (mid-col (c) (/ (+ (col-span blueprint c) (nth-value 1 (col-span blueprint c))) 2))
             (mid-row (r) (/ (+ (row-span blueprint r) (nth-value 1 (row-span blueprint r))) 2)))
      ;; Walls running west to east: a bay's middle is the edge between columns 8i+3 and 8i+4.
      (loop for c from 3 below (1- nc) by 8
            do (dotimes (r nr)
                 (loop for dr in '(-1 1)
                       when (and (plain r c) (plain r (1+ c))
                                 (loop for cc from (- c 1) to (+ c 2) always (wall (+ r dr) cc)))
                         do (push (list (nth-value 1 (col-span blueprint c)) (mid-row r)) spots))))
      ;; Walls running north to south: a bay's middle is the middle of row 4j+2.
      (loop for r from 2 below nr by 4
            do (dotimes (c nc)
                 (loop for dc in '(-1 1)
                       when (and (plain r c)
                                 (loop for rr from (- r 1) to (+ r 1) always (wall rr (+ c dc))))
                         do (push (list (mid-col c) (mid-row r)) spots)))))
    (nreverse spots)))

(defun cell-hash (r c salt)
  "A number from 0 to 99 for cell R C: the same every build (not SXHASH, which may change between
SBCL's versions)."
  (let* ((h (logand #xffffffff (logxor (* 73856093 (+ r 1)) (* 19349663 (+ c 1)) (* 83492791 (+ salt 1)))))
         (h (logand #xffffffff (* (logxor h (ash h -13)) 1274126177))))
    (mod (ash (logxor h (ash h -16)) -4) 100)))

(defun scatter-spots (blueprint plan)
  "The cells of PLAN its `scatter` stands props in, as (R C NAME GLOWS): plain floor cells (DRESS-FLOOR-P)
with nothing else in them, beside a wall or a 45° wall, at least 2 cells from any doorway and not
beside another chosen cell, SHARE percent of them, picked by CELL-HASH; a solid prop only where
there are floor cells all round it for 2 m but by the one wall it stands against. GLOWS is true for a glowing one (*SCATTER-SETS*)."
  (destructuring-bind (set share skip) (scatter blueprint)
    (declare (ignore skip))
    (let* ((k (storey plan)) (rows (rows plan))
           (nr (length rows)) (nc (length (aref rows 0)))
           (props (second (assoc set *scatter-sets* :test #'string-equal)))
           (glows (third (assoc set *scatter-sets* :test #'string-equal)))
           (total (reduce #'+ props :key #'second))
           (chosen (make-hash-table :test 'equal))
           (spots ()))
      (labels ((actions (r c) (char-actions blueprint (char (aref rows r) c)))
               (inside (r c) (and (< -1 r nr) (< -1 c nc)))
               (solid (r c) (or (not (inside r c))
                                (let* ((a (actions r c)) (d (action :diagonal a)))
                                  ;; A 45° wall up to the roof, not a pool's or a pit's shore.
                                  (or (wall-like-p a) (and d (member (fifth d) '(NIL :top)))))))
               (door (r c) (and (inside r c) (action :door (actions r c))))
               (plain (r c) (and (inside r c) (dress-floor-p blueprint k r c)
                                 (every (lambda (a) (member (first a) '(:floor :hang))) (actions r c))
                                 (scatter-floor-p blueprint (actions r c))))
               (near-door (r c) (loop for dr from -1 to 1 thereis (loop for dc from -3 to 3 thereis (door (+ r dr) (+ c dc)))))
               (roomy (r c)
                 ;; Floor for 2 m round it but on the side of the one wall it stands by: a solid prop
                 ;; there leaves a passage as wide as it was for a knight, not just an imp.
                 (let ((walls 0))
                   (loop for dr from -2 to 2
                         always (loop for dc from -4 to 4
                                      for rr = (+ r dr) for cc = (+ c dc)
                                      always (cond ((solid rr cc) (incf walls) T)
                                                   (T (and (inside rr cc) (dress-floor-p blueprint k rr cc)))))
                         finally (return (<= walls 16)))))
               (crowded (r c) (loop for dr from -1 to 1 thereis (loop for dc from -2 to 2 thereis (gethash (list (+ r dr) (+ c dc)) chosen)))))
        (dotimes (r nr)
          (dotimes (c nc)
            (when (and (plain r c)
                       (loop for dr from -1 to 1 thereis (loop for dc from -1 to 1 thereis (solid (+ r dr) (+ c dc))))
                       (< (cell-hash r c (* 3 k)) share)
                       (not (near-door r c)) (not (crowded r c)))
              (let* ((roll (mod (cell-hash r c (+ 101 k)) total))
                     (name (loop for (n w) in props when (< roll w) return n do (decf roll w))))
                (when (and (getf (rest (assoc name *prop-kinds* :test #'string-equal)) :solid) (not (roomy r c)))
                  ;; No room for a solid one: one of the others, by weight.
                  (let* ((open (remove-if (lambda (p) (getf (rest (assoc (first p) *prop-kinds* :test #'string-equal)) :solid))
                                          props))
                         (roll (mod (cell-hash r c (+ 401 k)) (reduce #'+ open :key #'second))))
                    (setf name (loop for (n w) in open when (< roll w) return n do (decf roll w)))))
                (setf (gethash (list r c) chosen) T)
                (push (list r c name NIL) spots))))))
      ;; One in five (at least one) glows: those the hash puts first.
      (let ((lights (if (null glows) () (subseq (sort (copy-list spots) #'< :key (lambda (s) (cell-hash (first s) (second s) 211)))
                            0 (min (length spots) (max 1 (floor (length spots) 5)))))))
        (dolist (spot lights)
          (setf (third spot) (nth (mod (cell-hash (first spot) (second spot) 307) (length glows)) glows)
                (fourth spot) T)))
      (nreverse spots))))

;; The corners a sealed river's tooth cuts from its two wedges, the one at the low end
;; along the wall (west, or north) and the one at the high end, by the side its doorway is
;; on: each cuts the corner away from the wall at its own end, so the two meet in a point.
(defparameter *plug-tooth-cuts* '(:north (3 4) :south (2 1) :west (1 4) :east (2 3)))

(defun river-plug-teeth (blueprint rows side spec centre base top w d nr nc)
  "The rock a river doorway's plug brings when the doorway is sealed, so its lava ends in
teeth rather than flat against the wall: for each 1 m square across its middle just
inside the wall, a slab 0.5 m deep against the wall and two 0.5 m wedges in front of it
meeting in a point, from the pit's floor to the storey's top, each (X0 Y0 Z0 X1 Y1 Z1 CUT),
CUT 0 for the slab. Only squares wholly over the river's plain middle (no shore diagonal,
box or pit edge in them) get one. None for water, whose plug reaches down a storey."
  (when (and (fourth spec) (not (eq :water (fifth spec))))
    (let* ((ns (member side '(:north :south)))
           (lh (/ (fourth spec) 2))
           (cuts (getf *plug-tooth-cuts* side))
           ;; The wall's inner face, and which way the block's inside lies from it.
           (face (ecase side
                   (:north (+ (/ d -2) *border*)) (:south (- (/ d 2) *border*))
                   (:west (+ (/ w -2) *border*)) (:east (- (/ w 2) *border*))))
           (in (if (member side '(:north :west)) 1 -1)))
      (loop for i from 0 below (round (fourth spec))
            for a0 = (+ (- centre lh) i)
            for cells = (if ns
                            (let ((r (if (eq side :north) 1 (- nr 2)))
                                  (c (1+ (round (- (+ a0 (/ w 2)) *border*) 0.5))))
                              (list (list r c) (list r (1+ c))))
                            (let ((r (1+ (round (- (+ a0 (/ d 2)) *border*))))
                                  (c (if (eq side :west) 1 (- nc 3))))
                              (list (list r c) (list r (1+ c)))))
            for actions = (char-actions blueprint (char (aref rows (first (first cells))) (second (first cells))))
            when (every (lambda (rc)
                          (let ((actions (char-actions blueprint (char (aref rows (first rc)) (second rc)))))
                            (and (middle-cell-p (fifth spec) actions)
                                 (not (action :diagonal actions)) (not (action :box actions)))))
                        cells)
              append (let ((y0 (- base (or (second (or (action :lava actions) (action :pit actions))) *lava-depth*))))
                       (flet ((piece (b0 b1 d0 d1 cut)
                                ;; B along the wall, D the depth in from its face.
                                (let ((p0 (+ face (* in d0))) (p1 (+ face (* in d1))))
                                  (if ns
                                      (list b0 y0 (min p0 p1) b1 top (max p0 p1) cut)
                                      (list (min p0 p1) y0 b0 (max p0 p1) top b1 cut)))))
                         (list (piece a0 (+ a0 1) 0 0.5 0)
                               (piece a0 (+ a0 0.5) 0.5 1 (first cuts))
                               (piece (+ a0 0.5) (+ a0 1) 0.5 1 (second cuts)))))))))

(defun blueprint-geometry (blueprint)
  "The boxes, empties and scene extras of BLUEPRINT's block."
  (let* ((*file* (path blueprint))
         (boxes ()) (empties ()) (doors ()) (plug-dress ()) (counts (make-hash-table :test 'equal))
         (w (block-width blueprint)) (d (block-depth blueprint)))
    (multiple-value-bind (nr nc) (plan-size blueprint)
      (labels ((box (prefix material solid x0 y0 z0 x1 y1 z1 &optional cut)
                 (let* ((material (remapped blueprint material))
                        (name (format NIL "~a~a_~d" prefix material (incf (gethash (list prefix material) counts 0)))))
                   (push (list* name material solid x0 y0 z0 x1 y1 z1 (and cut (list cut))) boxes)))
               (wedge (material cut x0 y0 z0 x1 y1 z1)
                 ;; A wedge is a box with a corner cut: wedge_<cut>_..., its cut the
                 ;; corner's number (1 north-east, 2 north-west, 3 south-west, 4 south-east).
                 (let ((name (format NIL "wedge_~d_~a_~d" cut material (incf (gethash (list "wedge" material) counts 0)))))
                   (push (list name material T x0 y0 z0 x1 y1 z1 cut) boxes)))
               (cell-centre (r c)
                 (multiple-value-bind (x0 x1) (col-span blueprint c)
                   (multiple-value-bind (z0 z1) (row-span blueprint r)
                     (values (/ (+ x0 x1) 2) (/ (+ z0 z1) 2))))))
        (dolist (plan (plans blueprint))
          (let* ((k (storey plan)) (base (storey-base k)) (top (storey-top blueprint k))
                 (rows (rows plan))
                 (spans (make-hash-table :test 'equal))) ; (y0 y1 material solid dx dz) -> grid
            (flet ((span (r c y0 y1 material solid)
                     (when (< (+ y0 1e-4) y1)
                       (let* ((key (list* y0 y1 material solid
                                          (or (and (stringp material) (string/= material "floor")
                                                   (rest (action :nudge (char-actions blueprint (char (aref rows r) c)))))
                                              '(0 0))))
                              (grid (or (gethash key spans)
                                        (setf (gethash key spans) (make-array (list nr nc) :initial-element NIL)))))
                         (setf (aref grid r c) T))))
                   (height (h) (if (eq h :top) top (+ base h))))
              ;; Columns: what stands on each cell.
              (dotimes (r nr)
                (dotimes (c nc)
                  (let* ((actions (char-actions blueprint (char (aref rows r) c)))
                         (border (or (= r 0) (= c 0) (= r (1- nr)) (= c (1- nc))))
                         ;; A wall stands on the wall below it, or on storey 0 reaches
                         ;; down through the floor slab: a slab under it would put a
                         ;; face in the wall's plane, and the two would flicker.
                         (wall-bottom (if (= k 0) (- base *border*) base))
                         ;; Under a floor slab in the storey above, whatever reaches the
                         ;; top stops below the slab, so the floor shows its own colour
                         ;; and no two top faces share a plane.
                         (cap (if (slab-cell-p blueprint (1+ k) r c) (- top *border*) top)))
                    (when (slab-cell-p blueprint k r c)
                      ;; In a pit the slab is the pit's floor, and lava or shallows may fill it.
                      (let* ((lava (action :lava actions))
                             (shallow (action :shallow actions))
                             (pit (or lava shallow (action :pit actions))))
                        (span r c (- base *border*) (if pit (- base (second pit)) base)
                              (or (second (action :floor actions)) "floor") T)
                        (when lava
                          (span r c (- base (second lava)) (- base (third lava)) (or (fourth lava) "lava") :liquid))
                        (let ((groove (action :groove actions)) (dry (action :pit actions)))
                          (when groove
                            (unless dry
                              (error "~a: a groove is a pit's cells; give it a pit too." *file*))
                            (span r c (- base (second dry)) (- base (second groove)) "groove" :liquid)))
                        (when shallow
                          (span r c (- base (second shallow)) (- base *water-surface*) "shallows" :liquid))))
                    ;; Deep water stands on the cell's floor, up to its height, and never
                    ;; above the slab over it or a doorway's lintel: a flooded cell.
                    (let ((water (action :water actions)) (door (action :door actions)))
                      (when water
                        (span r c base
                              (min cap
                                   (if door (+ base (third (connector-kind (second door)))) top)
                                   (case (second water)
                                     ((NIL) (- top *water-surface*))
                                     (:top top)
                                     (T (+ base (second water)))))
                              "water" :liquid)))
                    (dolist (a actions)
                      (case (first a)
                        (:wall (span r c wall-bottom cap (second a) T))
                        (:box (span r c (height (second a)) (min cap (height (third a))) (fourth a) T))
                        (:hang (span r c (height (second a)) cap (third a) T))
                        (:deco (span r c (height (second a)) (height (third a)) (fourth a) NIL))
                        (:phantom (span r c (height (second a)) (height (third a))
                                        (if (fourth a) "phantom-false" "phantom") :phantom))
                        (:barrier (span r c (height (second a)) (height (third a)) "barrier" :phantom))
                        (:door (span r c (+ base (third (connector-kind (second a)))) cap
                                     (border-wall blueprint rows r c) T)
                               ;; A window's sill: the wall under it, down through the floor slab.
                               (when (< 0 (connector-sill (second a)))
                                 (span r c wall-bottom (+ base (connector-sill (second a)))
                                       (border-wall blueprint rows r c) T)))
                        (:over-door (span r c (+ base (door-top-under blueprint k r c)) cap
                                          (border-wall blueprint rows r c) T))))
                    (when (and border (action :torch actions) (not (action :wall actions)))
                      (span r c wall-bottom cap "wall" T)))))
              (maphash (lambda (key grid)
                         (destructuring-bind (y0 y1 material solid dx dz) key
                           (loop for (r0 c0 r1 c1) in (merge-rectangles grid)
                                 do (box (if solid "" "deco_") material (eq solid T)
                                         (+ dx (col-span blueprint c0)) y0 (+ dz (row-span blueprint r0))
                                         (+ dx (nth-value 1 (col-span blueprint c1))) y1
                                         (+ dz (nth-value 1 (row-span blueprint r1)))))))
                       spans)
              ;; Awnings, lean-tos and legs: one over each patch of cells drawn with one, whatever else they hold.
              (dolist (kind '(:awning :lean-to :legs :toppled :bookcase))
                (let ((seen (make-hash-table :test 'equal)))
                  (dotimes (r nr)
                    (dotimes (c nc)
                      (let ((action (action kind (char-actions blueprint (char (aref rows r) c)))))
                        (when (and action (not (gethash (list r c) seen)))
                          (let ((cells ()) (todo (list (list r c))))
                            (loop while todo
                                  do (destructuring-bind (r2 c2) (pop todo)
                                       (when (and (< -1 r2 nr) (< -1 c2 nc) (not (gethash (list r2 c2) seen))
                                                  (equal action (action kind (char-actions blueprint (char (aref rows r2) c2)))))
                                         (setf (gethash (list r2 c2) seen) T)
                                         (push (list r2 c2) cells)
                                         (loop for (dr dc) in '((1 0) (-1 0) (0 1) (0 -1))
                                               do (push (list (+ r2 dr) (+ c2 dc)) todo)))))
                            (multiple-value-bind (r0 c0 r1 c1) (region-bounds cells)
                              (unless (= (length cells) (* (1+ (- r1 r0)) (1+ (- c1 c0))))
                                (fail (+ (line plan) r) (1+ c)
                                      (format NIL "The cells under ~(~a~) aren't a rectangle." kind)))
                              (let ((x0 (col-span blueprint c0)) (x1 (nth-value 1 (col-span blueprint c1)))
                                    (z0 (row-span blueprint r0)) (z1 (nth-value 1 (row-span blueprint r1))))
                                (ecase kind
                                  (:awning
                                   (destructuring-bind (eave ridge hem) (rest action)
                                     (let* ((hx (/ (- x1 x0) 2)) (hz (/ (- z1 z0) 2)) (mid (/ (+ hem ridge) 2))
                                            (along (if (<= hz hx) :x :z)))
                                       ;; deco_chamfer_: far less than its box, so debris leaves it be.
                                       (loop for (material faces) in (list (list "awning" (awning-faces hx hz along (- eave mid) (- ridge mid) (- hem mid)))
                                                                           (list "beam" (awning-frame hx hz along (- eave mid) (- ridge mid))))
                                             do (box "deco_chamfer_" material NIL x0 (+ base hem) z0 x1 (+ base ridge) z1
                                                     (list :faces faces))))))
                                  (:lean-to
                                   (destructuring-bind (dir high low) (rest action)
                                     (loop for (material faces) in (lean-to-faces (/ (- x1 x0) 2) (/ (- z1 z0) 2) dir high low)
                                           do (box "deco_chamfer_" material NIL x0 base z0 x1 (+ base high) z1 (list :faces faces)))))
                                  (:bookcase
                                   (loop for (material a b c d e f) in (bookcase-boxes x0 z0 x1 z1 (second action) (third action))
                                         for books = (string= material "books")
                                         do (box (if books "" "deco_") material books a (+ base b) c d (+ base e) f)))
                                  (:toppled
                                   (destructuring-bind ((dir material) (dx dz))
                                       (list (rest action)
                                             (or (rest (action :nudge (char-actions blueprint (char (aref rows r) c)))) '(0 0)))
                                     (setf x0 (+ x0 dx) x1 (+ x1 dx) z0 (+ z0 dz) z1 (+ z1 dz))
                                     (loop for (a b c d e f) in (toppled-boxes x0 z0 x1 z1 dir)
                                           do (box "deco_" material NIL a (+ base b) c d (+ base e) f))
                                     ;; Solid as deep as its legs: a thin top alone a spell could step through.
                                     (box "barrier" material :phantom x0 base z0 x1 (+ base *toppled-height*) z1)))
                                  (:legs
                                   (destructuring-bind ((top material out) (dx dz))
                                       (list (rest action)
                                             (or (rest (action :nudge (char-actions blueprint (char (aref rows r) c)))) '(0 0)))
                                     (loop for (a s) in (list (list (+ x0 dx) 1) (list (+ x1 dx) -1))
                                           for x = (- a (* s out))
                                           do (loop for (b q) in (list (list (+ z0 dz) 1) (list (+ z1 dz) -1))
                                                    for z = (- b (* q out))
                                                    do (box "deco_" material NIL (min x (+ x (* s *leg*))) base (min z (+ z (* q *leg*)))
                                                            (max x (+ x (* s *leg*))) (+ base top) (max z (+ z (* q *leg*))))))))))))))))))
              ;; Stairs, spawns, pickup spots, exits, altars and torches, one per region or cell.
              (let ((done (make-hash-table :test 'equal)))
                (dotimes (r nr)
                  (dotimes (c nc)
                    (let* ((char (char (aref rows r) c))
                           (actions (char-actions blueprint char))
                           (stairs (action :stairs actions))
                           (spawn (action :spawn actions))
                           (pickup (action :pickup actions))
                           (exit (action :exit actions))
                           (npc (action :npc actions))
                           (zone (action :zone actions))
                           (arrive (action :arrive actions))
                           (altar (action :altar actions))
                           (cache (action :cache actions))
                           (obelisk (action :obelisk actions))
                           (captive (action :captive actions))
                           (banner (action :banner actions))
                           (prop (action :prop actions))
                           (decal (action :decal actions))
                           (captor (action :captor actions))
                           (falls (action :falls actions))
                           (glass (action :glass actions))
                           (torch (action :torch actions))
                           (cresset (action :cresset actions)))
                      (when (and (or stairs spawn pickup exit npc zone arrive altar cache obelisk captive captor banner prop decal falls glass) (not (gethash (list r c) done)))
                        (let ((cells (region rows r c)))
                          (dolist (cell cells) (setf (gethash cell done) T))
                          (multiple-value-bind (r0 c0 r1 c1) (region-bounds cells)
                            (let ((x0 (col-span blueprint c0)) (x1 (nth-value 1 (col-span blueprint c1)))
                                  (z0 (row-span blueprint r0)) (z1 (nth-value 1 (row-span blueprint r1))))
                              (when stairs
                                (unless (= (length cells) (* (1+ (- r1 r0)) (1+ (- c1 c0))))
                                  (fail (+ (line plan) r) (1+ c) "The stairs drawn with ~s aren't a rectangle." (string char)))
                                (when (or (= r0 0) (= c0 0) (= r1 (1- nr)) (= c1 (1- nc)))
                                  (fail (+ (line plan) r) (1+ c) "Stairs can't be on the border."))
                                (destructuring-bind (dir from to material) (rest stairs)
                                  (let* ((n (max 1 (ceiling (- (abs (- to from)) 1e-4) *max-riser*)))
                                         (length (if (member dir '(:north :south)) (- z1 z0) (- x1 x0)))
                                         (tread (/ length n)))
                                    (loop for i from 1 to n
                                          for h = (+ base from (* (- to from) (/ i n)))
                                          do (ecase dir
                                               (:north (box "" material T x0 base (- z1 (* i tread)) x1 h (- z1 (* (1- i) tread))))
                                               (:south (box "" material T x0 base (+ z0 (* (1- i) tread)) x1 h (+ z0 (* i tread))))
                                               (:east (box "" material T (+ x0 (* (1- i) tread)) base z0 (+ x0 (* i tread)) h z1))
                                               (:west (box "" material T (- x1 (* i tread)) base z0 (- x1 (* (1- i) tread)) h z1)))))))
                              (when spawn
                                (let ((y (reduce #'max (remove :box actions :key #'first :test-not #'eq)
                                                 :key (lambda (a) (height (third a))) :initial-value base)))
                                  (push (list (format NIL "spawn_~:[~*~;when-~a_~]~:[~*~;skip~d_~]~a"
                                                      (fifth spawn) (conditions-name (fifth spawn))
                                                      (plusp (fourth spawn)) (fourth spawn)
                                                      (second spawn))
                                              (list (/ (+ x0 x1) 2) y (/ (+ z0 z1) 2))
                                              (facing-rotation (third spawn)))
                                        empties)))
                              (when pickup
                                ;; On top of any box in the cell, or down in its pit.
                                (let* ((pit (or (action :pit actions) (action :shallow actions)))
                                       (y (reduce #'max (remove :box actions :key #'first :test-not #'eq)
                                                  :key (lambda (a) (height (third a)))
                                                  :initial-value (if pit (- base (second pit)) base))))
                                  (push (list (format NIL "pickup_~a_~d" (second pickup) (incf (gethash "pickup" counts 0)))
                                              (list (/ (+ x0 x1) 2) y (/ (+ z0 z1) 2)) NIL)
                                        empties)))
                              (when exit
                                (push (list (format NIL "exit_~d" (incf (gethash "exit" counts 0)))
                                            (list (/ (+ x0 x1) 2) base (/ (+ z0 z1) 2)) NIL)
                                      empties))
                              (when arrive
                                (push (list (format NIL "arrive_~d" (incf (gethash "arrive" counts 0)))
                                            (list (/ (+ x0 x1) 2) base (/ (+ z0 z1) 2)) NIL)
                                      empties))
                              (when npc
                                ;; Standing on any box in the cell, as a spawn does.
                                (let ((y (reduce #'max (remove :box actions :key #'first :test-not #'eq)
                                                 :key (lambda (a) (height (third a))) :initial-value base)))
                                  (push (list (format NIL "npc_~a_~a" (conditions-name (fourth npc)) (second npc))
                                              (list (/ (+ x0 x1) 2) y (/ (+ z0 z1) 2))
                                              (facing-rotation (third npc)))
                                        empties)))
                              (when zone
                                ;; The region's bounding box, the storey's height, as two corners.
                                (let ((n (incf (gethash "zone" counts 0))))
                                  (push (list (format NIL "zone_~a_~d_lo" (second zone) n) (list x0 base z0) NIL) empties)
                                  (push (list (format NIL "zone_~a_~d_hi" (second zone) n)
                                              (list x1 (+ base *storey-height*) z1) NIL)
                                        empties)))
                              (when falls
                                ;; The box the water falls through, as two corners: the sheet
                                ;; hangs across its longer side (waterfall.lisp).
                                (let ((n (incf (gethash "falls" counts 0))))
                                  (push (list (format NIL "falls_~d_lo" n) (list x0 (height (second falls)) z0) NIL) empties)
                                  (push (list (format NIL "falls_~d_hi" n) (list x1 (height (third falls)) z1) NIL) empties)))
                              (when glass
                                ;; One row runs along x, else one column along z; the pane
                                ;; stands in the middle of the wall, *PANE-THICKNESS* thick,
                                ;; as two corners (glass.lisp).
                                (destructuring-bind (design y0 material) (rest glass)
                                  (declare (ignore material))
                                  (let* ((size (assoc design *glass-designs* :test #'string=))
                                         ;; A single cell runs the way it is longer.
                                         (along-x (if (and (= r0 r1) (= c0 c1)) (<= (- z1 z0) (- x1 x0)) (= r0 r1)))
                                         (length (if along-x (- x1 x0) (- z1 z0)))
                                         (half (/ *pane-thickness* 2))
                                         (n (incf (gethash "glass" counts 0))))
                                    (unless (or along-x (= c0 c1))
                                      (fail (+ (line plan) r) (1+ c) "The window drawn with ~s is more than one row or column thick." (string char)))
                                    (unless (= (length cells) (1+ (if along-x (- c1 c0) (- r1 r0))))
                                      (fail (+ (line plan) r) (1+ c) "The window drawn with ~s isn't one straight line." (string char)))
                                    (unless (< (abs (- length (second size))) 1e-3)
                                      (fail (+ (line plan) r) (1+ c) "A ~a window is ~a m wide; this one is ~a m." design (second size) length))
                                    (when (< (+ top 1e-3) (height (+ y0 (third size))))
                                      (fail (+ (line plan) r) (1+ c) "A ~a window ~a m up reaches over this storey's top." design y0))
                                    (let ((mx (/ (+ x0 x1) 2)) (mz (/ (+ z0 z1) 2)))
                                      (push (list (format NIL "glass_~d_~a_lo" n design)
                                                  (if along-x (list x0 (height y0) (- mz half)) (list (- mx half) (height y0) z0)) NIL)
                                            empties)
                                      (push (list (format NIL "glass_~d_~a_hi" n design)
                                                  (if along-x
                                                      (list x1 (height (+ y0 (third size))) (+ mz half))
                                                      (list (+ mx half) (height (+ y0 (third size))) z1))
                                                  NIL)
                                            empties)))))
                              (when altar
                                ;; Its foot, on top of the box it stands on, if any, facing its maw's way:
                                ;; the spellforge's (forge-altar.lisp); down in its pit, if any.
                                (let ((y (reduce #'max (remove :box actions :key #'first :test-not #'eq)
                                                 :key (lambda (a) (height (third a)))
                                                 :initial-value (let ((pit (action :pit actions)))
                                                                  (if pit (- base (second pit)) base)))))
                                  (push (list (format NIL "altar_~:[~;bare_~]~d" (third altar) (incf (gethash "altar" counts 0)))
                                              (list (/ (+ x0 x1) 2) y (/ (+ z0 z1) 2))
                                              (facing-rotation (second altar)))
                                        empties)))
                              (when cache
                                ;; On top of its pedestal, as an altar: a faction's cache (encounters.lisp).
                                (let ((y (reduce #'max (remove :box actions :key #'first :test-not #'eq)
                                                 :key (lambda (a) (height (third a))) :initial-value base)))
                                  (push (list (format NIL "cache_~d" (incf (gethash "cache" counts 0)))
                                              (list (/ (+ x0 x1) 2) y (/ (+ z0 z1) 2)) NIL)
                                        empties)))
                              (when obelisk
                                (let ((y (reduce #'max (remove :box actions :key #'first :test-not #'eq)
                                                 :key (lambda (a) (height (third a))) :initial-value base)))
                                  (push (list (format NIL "obelisk_~d" (incf (gethash "obelisk" counts 0)))
                                              (list (/ (+ x0 x1) 2) y (/ (+ z0 z1) 2)) NIL)
                                        empties)))
                              (when (or banner decal)
                                ;; In the middle of its cells, moved in off the border as a torch is;
                                ;; the game hangs it on the nearest wall (banner.lisp, decals.lisp).
                                (let ((x (/ (+ x0 x1) 2)) (z (/ (+ z0 z1) 2)))
                                  (cond ((= r0 0) (setf z (+ (nth-value 1 (row-span blueprint 0)) *torch-inset*)))
                                        ((= r1 (1- nr)) (setf z (- (row-span blueprint r1) *torch-inset*)))
                                        ((= c0 0) (setf x (+ (nth-value 1 (col-span blueprint 0)) *torch-inset*)))
                                        ((= c1 (1- nc)) (setf x (- (col-span blueprint c1) *torch-inset*))))
                                  (when banner
                                    (destructuring-bind (who y skip) (rest banner)
                                      (push (list (format NIL "banner_~:[~*~;skip~d_~]~a_~d" (plusp skip) skip who
                                                          (incf (gethash "banner" counts 0)))
                                                  (list x (+ base y) z) NIL)
                                            empties)))
                                  (when decal
                                    (destructuring-bind (name y skip) (rest decal)
                                      (push (list (format NIL "decal_~:[~*~;skip~d_~]~a_~d" (plusp skip) skip name
                                                          (incf (gethash "decal" counts 0)))
                                                  (list x (+ base y) z) NIL)
                                            empties)))))
                              (when prop
                                ;; In the middle of its cells, on the highest box there (props.lisp);
                                ;; one that hangs (an icicle), from the ceiling.
                                (destructuring-bind ((name skip &optional up) (dx dz)) (list (rest prop) (or (rest (action :nudge actions)) '(0 0)))
                                  (let ((y (cond
                                             ((prop-hangs-p (first (split-choice name))) top)
                                             (up (+ base up))
                                             (T (reduce #'max (remove :box actions :key #'first :test-not #'eq)
                                                       :key (lambda (a) (height (third a))) :initial-value base)))))
                                    (push (list (format NIL "prop_~:[~*~;skip~d_~]~a_~d" (plusp skip) skip name
                                                        (incf (gethash "prop" counts 0)))
                                                (list (+ dx (/ (+ x0 x1) 2)) y (+ dz (/ (+ z0 z1) 2))) NIL)
                                          empties))))
                              ;; A captive's place and its captors' (encounters.lisp), one per group.
                              (loop for (on what) in (list (list captive "captive") (list captor "captor"))
                                    when on
                                      do (let ((y (reduce #'max (remove :box actions :key #'first :test-not #'eq)
                                                          :key (lambda (a) (height (third a))) :initial-value base)))
                                           (push (list (format NIL "~a_~d" what (incf (gethash what counts 0)))
                                                       (list (/ (+ x0 x1) 2) y (/ (+ z0 z1) 2)) NIL)
                                                 empties)))))))
                      (when cresset
                        ;; A corbel on the border wall, drawn only: a slab over a prism cut off at 45°
                        ;; below, toward the wall; and on it a fire bowl, its flame rolled (props.lisp).
                        (destructuring-bind (y design material flat skip fire) (rest cresset)
                          (multiple-value-bind (x z) (cell-centre r c)
                            (let* ((side (cond ((= r 0) :north) ((= r (1- nr)) :south) ((= c 0) :west) ((= c (1- nc)) :east)
                                               (T (fail (+ (line plan) r) (1+ c) "A cresset stands on a border wall."))))
                                   (ns (member side '(:north :south)))
                                   (sign (if (member side '(:north :west)) 1 -1))
                                   (face (ecase side
                                           (:north (nth-value 1 (row-span blueprint 0)))
                                           (:south (row-span blueprint r))
                                           (:west (nth-value 1 (col-span blueprint 0)))
                                           (:east (col-span blueprint c))))
                                   (along (if ns x z))
                                   (top (+ base y))
                                   (under (- top *cresset-slab*))
                                   (index (incf (gethash "cresset" counts 0)))
                                   ;; The cell in front of it, whose ceiling its fire must stay under.
                                   (ceiling (cell-ceiling blueprint k (case side (:north 1) (:south (- nr 2)) (T r))
                                                          (case side (:west 1) (:east (- nc 2)) (T c)))))
                              (when (and ceiling (< ceiling (+ y *cresset-tall*)))
                                (fail (+ (line plan) r) (1+ c) "A cresset ~a m up, its fire ~a m tall, reaches its ceiling ~a m up."
                                      y *cresset-tall* ceiling))
                              (flet ((piece (prefix out half y0 y1 &optional cut)
                                       (let ((o0 face) (o1 (+ face (* sign out))))
                                         (if ns
                                             (box prefix material NIL (- along half) y0 (min o0 o1) (+ along half) y1 (max o0 o1) cut)
                                             (box prefix material NIL (min o0 o1) y0 (- along half) (max o0 o1) y1 (+ along half) cut)))))
                                (piece (format NIL "deco_cresset~d_" index) *cresset-reach* *cresset-half* under top)
                                (unless flat
                                  (piece (format NIL "deco_chamfer_cresset~d_" index) *cresset-corbel* (* 0.8 *cresset-half*) (- under *cresset-corbel*) under
                                         (list :chamfer (if ns :x :z) (if (= sign 1) :left :right)))))
                              ;; Its bowl, and an empty at the same point naming it and its skip: the
                              ;; same roll leaves out both, and PLACE-BLOCK its corbel's pieces with them.
                              (let* ((out (+ face (* sign *cresset-bowl-out*)))
                                     (at (list (if ns along out) top (if ns out along))))
                                (push (list (format NIL "prop_~:[~*~;skip~d_~]~a_~d" (plusp skip) skip (cresset-choice design fire)
                                                    (incf (gethash "prop" counts 0)))
                                            at NIL)
                                      empties)
                                (push (list (format NIL "cresset_~:[~*~;skip~d_~]~d" (plusp skip) skip index) at NIL)
                                      empties))))))
                      (when torch
                        (multiple-value-bind (x z) (cell-centre r c)
                          (cond ((= r 0) (setf z (+ (nth-value 1 (row-span blueprint 0)) *torch-inset*)))
                                ((= r (1- nr)) (setf z (- (row-span blueprint r) *torch-inset*)))
                                ((= c 0) (setf x (+ (nth-value 1 (col-span blueprint 0)) *torch-inset*)))
                                ((= c (1- nc)) (setf x (- (col-span blueprint c) *torch-inset*))))
                          (push (list (format NIL "torch_~@[skip~d_~]~d"
                                              (let ((skip (third torch))) (and skip (plusp skip) skip))
                                              (incf (gethash "torch" counts 0)))
                                      (list x (+ base (second torch)) z) NIL)
                                empties))))))))
            ;; Diagonals: each pair of / or \ (or a diagonal action) is a 1 m square cut
            ;; along the diagonal it draws, solid on one side over its heights: rock to the
            ;; top, a pit's dry edge, a shelf's. The solid side is its SIDE, or the side
            ;; whose neighbours are solid over the same heights.
            (dotimes (r nr)
              (let ((c 0))
                (loop while (< c nc)
                      do (let* ((char (char (aref rows r) c))
                                (actions (char-actions blueprint char))
                                (diagonal (action :diagonal actions)))
                           (if (not diagonal)
                               (incf c)
                               (let ((line (+ (line plan) r)))
                                 (unless (and (< (1+ c) nc) (char= char (char (aref rows r) (1+ c))))
                                   (fail line (1+ c) "~s draws a 1 m square, two columns wide: write it as a pair." (string char)))
                                 (multiple-value-bind (y0 y1) (diagonal-extent blueprint k actions)
                                   (progn
                                     (let* ((cut (or (diagonal-cut blueprint k r c)
                                                     (fail line (1+ c) "Can't tell which side of ~s is solid: put solid beside one side only, or give it a side." (string char)))))
                                       (multiple-value-bind (x0) (col-span blueprint c)
                                         (multiple-value-bind (z0 z1) (row-span blueprint r)
                                           (let ((x1 (nth-value 1 (col-span blueprint (1+ c))))
                                                 (cap (if (slab-cell-p blueprint (1+ k) r c) (- top *border*) top)))
                                             (wedge (remapped blueprint (second diagonal)) cut
                                                    x0 (+ base y0) z0 x1 (min cap (+ base y1)) z1)
                                             ;; A dressed room's plinth runs on along a 45° wall: the
                                             ;; wedge again, its diagonal moved the plinth's depth out
                                             ;; (its two sides at the cut corner pushed out by depth √2).
                                             (let ((plinth (find "plinth" (dress blueprint) :key #'first :test #'string-equal)))
                                               (when (and plinth (<= y0 1e-3) (<= 2.5 y1)
                                                          (every (lambda (a) (member (first a) '(:diagonal :floor))) actions))
                                                 (destructuring-bind (material height depth) (rest plinth)
                                                   (let ((e (* depth (sqrt 2.0))) (px0 x0) (px1 x1) (pz0 z0) (pz1 z1))
                                                     (ecase cut
                                                       (1 (incf px1 e) (decf pz0 e))
                                                       (2 (decf px0 e) (decf pz0 e))
                                                       (3 (decf px0 e) (incf pz1 e))
                                                       (4 (incf px1 e) (incf pz1 e)))
                                                     (box (format NIL "deco_wedge_~d_" cut) material NIL px0 base pz0 px1 (+ base height) pz1 cut))
                                                   ;; Its open half's two straight sides: something standing there (a
                                                   ;; statue's plinth against an apse) has no floor cell beside it for
                                                   ;; DRESS-PLAN to look from, and its trim ended raw at the corner.
                                                   (flet ((stands-p (rr cc)
                                                            (and (< 0 rr (1- nr)) (< 0 cc (1- nc))
                                                                 (not (action :diagonal (char-actions blueprint (char (aref rows rr) cc))))
                                                                 (cell-covers-p blueprint k rr cc 0.0 (+ height 0.05))))) ; not a dais as low as it
                                                     (let* ((north (member cut '(1 2))) (east (member cut '(1 4)))
                                                            (rn (if north (1- r) (1+ r))) (ce (if east (+ c 2) (1- c)))
                                                            (y (+ base height)))
                                                       ;; Each runs on past the square round the corner, over the front's end.
                                                       (when (stands-p r ce)
                                                         (let ((past (if (stands-p rn ce) 0 depth)))
                                                           (box "deco_" material NIL
                                                                (if east (- x1 depth) x0) base (if north (- z0 past) z0)
                                                                (if east x1 (+ x0 depth)) y (if north z1 (+ z1 past)))))
                                                       (when (and (stands-p rn c) (stands-p rn (1+ c)))
                                                         (let ((past (if (stands-p rn ce) 0 depth)))
                                                           (box "deco_" material NIL
                                                                (if east x0 (- x0 past)) base (if north z0 (- z1 depth))
                                                                (if east (+ x1 past) x1) y (if north (+ z0 depth) z1)))))))))
                                             ;; So do the band and, under the roof, the cornice: each
                                             ;; the wedge at its heights, moved its depth out. The band
                                             ;; is a gap piece by a tall hanging (PLACE-BLOCK puts it
                                             ;; back where none hangs), as on a square wall.
                                             (flet ((trim (material depth y0* y1* prefix)
                                                      (progn
                                                        (let ((e (* depth (sqrt 2.0))) (px0 x0) (px1 x1) (pz0 z0) (pz1 z1))
                                                          (ecase cut
                                                            (1 (incf px1 e) (decf pz0 e))
                                                            (2 (decf px0 e) (decf pz0 e))
                                                            (3 (decf px0 e) (incf pz1 e))
                                                            (4 (incf px1 e) (incf pz1 e)))
                                                          (box (format NIL "~awedge_~d_" prefix cut) material NIL
                                                               px0 y0* pz0 px1 y1* pz1 cut)))))
                                               ;; A low box in its open half (a dais running on to the
                                               ;; wall) leaves the trim over it.
                                               (when (every (lambda (a)
                                                              (or (member (first a) '(:diagonal :floor :open))
                                                                  (and (eq (first a) :box) (realp (third a)) (<= (third a) *diagonal-trim-box*))))
                                                            actions)
                                                 (let ((band (find "band" (dress blueprint) :key #'first :test #'string-equal))
                                                       (cornice (find "cornice" (dress blueprint) :key #'first :test #'string-equal))
                                                       (wedge-top (min cap (+ base y1))))
                                                   ;; The band at this storey's height, or the storey
                                                   ;; below's where this wedge carries that storey's
                                                   ;; wall on up (an open upper storey's, whose wedge
                                                   ;; starts under its floor line).
                                                   (when band
                                                     (destructuring-bind (material by bh depth) (rest band)
                                                       (dolist (b (list base (- base *storey-height*)))
                                                         (when (<= (+ base y0) (+ b by) (+ b by bh) wedge-top)
                                                           (trim material depth (+ b by) (+ b by bh)
                                                                 (if (diagonal-hung-p blueprint plan (/ (+ x0 x1) 2) (/ (+ z0 z1) 2))
                                                                     "deco_bandgap_" "deco_"))))))
                                                   ;; Under a ceiling only: not where the 45° wall
                                                   ;; goes on up through the storey above.
                                                   (when (and cornice (>= (+ base y1) (- cap 1e-3))
                                                              (or (= k (1- (storeys blueprint)))
                                                                  (and (slab-cell-p blueprint (1+ k) r c)
                                                                       (not (action :diagonal (char-actions blueprint (char (aref (rows (find (1+ k) (plans blueprint) :key #'storey)) r) c)))))))
                                                     (destructuring-bind (material ch depth &optional roof) (rest cornice)
                                                       ;; ROOF: under the block's roof alone.
                                                       (unless (and roof (/= roof 0) (< k (1- (storeys blueprint))))
                                                         (trim material depth (- cap ch) cap "deco_")))))))))))))
                                 (incf c 2)))))))
            ;; Spots on the walls a block's theme may dress (blocks.lisp's *THEME-DECALS*); a cave has
            ;; its own scatter and takes no theme.
            (unless (scatter blueprint)
              (loop for (x z) in (theme-spots blueprint plan)
                    do (push (list (format NIL "theme_~d" (incf (gethash "theme" counts 0))) (list x base z) NIL)
                             empties)))
            ;; Props along the walls, by rule (scatter).
            (when (scatter blueprint)
              ;; Decals on the walls beside the floor (decals.lisp places each on the wall nearest).
              (loop for (r c name y) in (decal-spots blueprint plan)
                    for skip = (third (scatter blueprint))
                    do (push (list (format NIL "decal_~:[~*~;skip~d_~]~a_~d" (plusp skip) skip name
                                           (incf (gethash "decal" counts 0)))
                                   (list (/ (+ (col-span blueprint c) (nth-value 1 (col-span blueprint c))) 2)
                                         (+ base y)
                                         (/ (+ (row-span blueprint r) (nth-value 1 (row-span blueprint r))) 2))
                                   NIL)
                             empties))
              ;; And things hanging from the ceiling over the open floor, their point on it.
              (loop for (r c name y) in (hang-spots blueprint plan)
                    for skip = (third (scatter blueprint))
                    do (push (list (format NIL "prop_~:[~*~;skip~d_~]~a_~d" (plusp skip) skip name
                                           (incf (gethash "prop" counts 0)))
                                   (list (/ (+ (col-span blueprint c) (nth-value 1 (col-span blueprint c))) 2)
                                         (+ base y)
                                         (/ (+ (row-span blueprint r) (nth-value 1 (row-span blueprint r))) 2))
                                   NIL)
                             empties))
              (loop for (r c name glows) in (scatter-spots blueprint plan)
                    for skip = (if glows 0 (third (scatter blueprint)))
                    do (push (list (format NIL "prop_~:[~*~;skip~d_~]~a_~d" (plusp skip) skip name
                                           (incf (gethash "prop" counts 0)))
                                   (list (/ (+ (col-span blueprint c) (nth-value 1 (col-span blueprint c))) 2)
                                         base
                                         (/ (+ (row-span blueprint r) (nth-value 1 (row-span blueprint r))) 2))
                                   NIL)
                             empties)))
            ;; Trim along the walls, by rule.
            (when (dress blueprint)
              (dress-plan blueprint plan #'box
                          (lambda (dir prefix material solid &rest coords)
                            (push (list* k dir prefix (remapped blueprint material) solid coords) plug-dress))))
            ;; A free-standing pillar's base and capital.
            (when (find "columns" (dress blueprint) :key #'first :test #'string-equal)
              (dress-columns blueprint plan #'box))
            ;; Doorways: a connector on the outer face and a plug filling the hole.
            (dolist (run (door-runs blueprint plan))
              (destructuring-bind (&key side char kind start end) run
                (let* ((line (+ (line plan) (first start))) (column (1+ (second start)))
                       (letter (side-letter char))
                       (spec (connector-kind kind))
                       (ns (member side '(:north :south)))
                       (lo (if ns (col-span blueprint (second start)) (row-span blueprint (first start))))
                       (hi (if ns (nth-value 1 (col-span blueprint (second end))) (nth-value 1 (row-span blueprint (first end)))))
                       (centre (/ (+ lo hi) 2))
                       (half (/ (second spec) 2)))
                  (when (and letter (not (eq letter side)))
                    (fail line column "~s is a ~(~a~) doorway, but it is on the ~(~a~) wall." (string char) letter side))
                  (unless (near (- hi lo) (second spec))
                    (fail line column "A ~a doorway is ~,1f m wide (~d ~a); this one is ~,1f m." kind (second spec)
                          (if ns (round (second spec) 0.5) (round (second spec))) (if ns "columns" "rows") (- hi lo)))
                  ;; One cell wide, it is centred on a cell's middle; two, on the boundary.
                  (unless (or (grid-free blueprint)
                              (let ((off (mod (+ centre (/ (if ns w d) 2)) *cell-size*)))
                                (if (or (< (second spec) *cell-size*) (oddp (round (+ (second spec) 1) *cell-size*)))
                                    (near off (/ *cell-size* 2))
                                    (or (near off 0) (near off *cell-size*)))))
                    (fail line column "This doorway isn't centred on a cell's edge~:[~; (a ~a doorway spans two cells: centre it on the boundary between them)~]."
                          (< *cell-size* (second spec)) kind))
                  ;; A river's lava runs down its middle, LAVA wide, the rest is bank (none
                  ;; when it is the doorway's width), so every doorway of a kind meets every other.
                  ;; A water doorway's middle is open, down to its water in the storey below;
                  ;; a frozen river's is a pit floored with ice.
                  (when (fourth spec)
                    (loop for i from (if ns (second start) (first start)) to (if ns (second end) (first end))
                          for rc = (if ns (list (first start) i) (list i (second start)))
                          for mid = (/ (+ (if ns (col-span blueprint i) (row-span blueprint i))
                                          (nth-value 1 (if ns (col-span blueprint i) (row-span blueprint i))))
                                       2)
                          for actions = (char-actions blueprint (char (aref rows (first rc)) (second rc)))
                          for lava = (middle-cell-p (fifth spec) actions)
                          for what = (ecase (fifth spec) (:lava "lava") (:water "open channel") (:ice "sunken ice"))
                          do (unless (eq (not lava) (not (< (abs (- mid centre)) (/ (fourth spec) 2))))
                               (fail (+ (line plan) (first rc)) (1+ (second rc))
                                     "~:[A ~a doorway has ~a m of ~a down its middle and bank on each side~;A ~a doorway is all ~*~a~]; this cell should be ~:[bank~;~a~]."
                                     (<= (second spec) (fourth spec)) kind (fourth spec) what (not lava) what))))
                  ;; A cave's ragged lip in its doorway (`lips`).
                  (when (lips blueprint)
                    (loop for (x0 y0 z0 x1 y1 z1 cut) in (door-lips side centre half base (third spec) w d)
                          for material = (border-wall blueprint rows (first start) (second start))
                          do (if (eq (first cut) :lip)
                                 (box (format NIL "deco_lip_~(~a~)_~(~a~)_" (second cut) (third cut)) material NIL
                                      x0 y0 z0 x1 y1 z1)
                                 ;; deco_chamfer_: its box is twice the prism, so debris leaves it be.
                                 (box "deco_chamfer_" material NIL x0 y0 z0 x1 y1 z1 cut))))
                  (push (list :storey k :side side :kind kind :along centre :width (second spec)
                              :wall (border-wall blueprint rows (first start) (second start))
                              :teeth (river-plug-teeth blueprint rows side spec centre base top w d nr nc)
                              :position (ecase side
                                          (:north (list centre base (/ d -2)))
                                          (:south (list centre base (/ d 2)))
                                          (:west (list (/ w -2) base centre))
                                          (:east (list (/ w 2) base centre)))
                              :plug (let ((y1 (+ base (third spec)))
                                          ;; A window's plug fills it from its sill.
                                          (base (+ base (connector-sill kind))))
                                      (ecase side
                                        (:north (list (- centre half) base (/ d -2) (+ centre half) y1 (+ (/ d -2) *border*)))
                                        (:south (list (- centre half) base (- (/ d 2) *border*) (+ centre half) y1 (/ d 2)))
                                        (:west (list (/ w -2) base (- centre half) (+ (/ w -2) *border*) y1 (+ centre half)))
                                        (:east (list (- (/ w 2) *border*) base (- centre half) (/ w 2) y1 (+ centre half)))))
                              ;; Under a river's lava (a frozen river's ice) the floor is sunk, so
                              ;; its plug goes down to the pit's floor there, or the pit shows beneath
                              ;; it. Under a water doorway's open channel, down a storey to the water's bottom.
                              :lava-plug (when (fourth spec)
                                           (let* ((depth (if (eq :water (fifth spec))
                                                             *storey-height*
                                                             (or (loop for i from (if ns (second start) (first start))
                                                                         to (if ns (second end) (first end))
                                                                       for ch = (if ns (char (aref rows (first start)) i) (char (aref rows i) (second start)))
                                                                       for actions = (char-actions blueprint ch)
                                                                       thereis (second (or (action :lava actions) (action :pit actions))))
                                                                 *lava-depth*)))
                                                  (y0 (- base depth)) (lh (/ (fourth spec) 2)))
                                             (ecase side
                                               (:north (list (- centre lh) y0 (/ d -2) (+ centre lh) base (+ (/ d -2) *border*)))
                                               (:south (list (- centre lh) y0 (- (/ d 2) *border*) (+ centre lh) base (/ d 2)))
                                               (:west (list (/ w -2) y0 (- centre lh) (+ (/ w -2) *border*) base (+ centre lh)))
                                               (:east (list (- (/ w 2) *border*) y0 (- centre lh) (/ w 2) base (+ centre lh)))))))
                        doors))))))
        ;; The ceiling over the whole block.
        (let ((top (storey-top blueprint (1- (storeys blueprint)))))
          (box "" "ceiling" T (/ w -2) top (/ d -2) (/ w 2) (+ top *border*) (/ d 2)))
        ;; Name the doorways: connector_[kind_]side, numbered from the second on a side.
        (let ((seen (make-hash-table :test 'equal)))
          (dolist (door (sort (nreverse doors) (lambda (a b) (or (< (getf a :storey) (getf b :storey))
                                                                  (and (= (getf a :storey) (getf b :storey))
                                                                       (< (getf a :along) (getf b :along)))))))
            (let* ((stem (format NIL "~:[~a_~;~*~]~(~a~)" (string= (getf door :kind) "door") (getf door :kind) (getf door :side)))
                   (n (incf (gethash stem seen 0)))
                   (suffix (if (= n 1) stem (format NIL "~a_~d" stem n))))
              (push (list (format NIL "connector_~a" suffix) (getf door :position) NIL) empties)
              (push (list* (format NIL "plug_~a" suffix) (remapped blueprint (getf door :wall)) T (getf door :plug)) boxes)
              ;; A second piece of the same plug (blocks.lisp drops the ".001").
              (when (getf door :lava-plug)
                (push (list* (format NIL "plug_~a.001" suffix) (remapped blueprint (getf door :wall)) T (getf door :lava-plug)) boxes))
              ;; A sealed river ends in teeth of rock across its lava, not flat against the plug.
              (loop for (x0 y0 z0 x1 y1 z1 cut) in (getf door :teeth)
                    for n from 101
                    for material = (remapped blueprint (getf door :wall))
                    do (push (if (= cut 0)
                                 (list (format NIL "plug_~a.~3,'0d" suffix n) material T x0 y0 z0 x1 y1 z1)
                                 (list (format NIL "wedge_~d_plug_~a.~3,'0d" cut suffix n) material T x0 y0 z0 x1 y1 z1 cut))
                             boxes))
              ;; The wall's trim across the doorway (DRESS-PLAN), more pieces of the plug.
              (let ((n 1))
                (loop for (k dir prefix material solid x0 y0 z0 x1 y1 z1) in plug-dress
                      when (and (= k (getf door :storey)) (eq dir (getf door :side))
                                (< (abs (- (if (member dir '(:north :south)) (/ (+ x0 x1) 2) (/ (+ z0 z1) 2))
                                           (getf door :along)))
                                   (/ (getf door :width) 2)))
                        do (let* ((kind (getf door :kind)) (base (storey-base k))
                                  (sill (+ base (connector-sill kind)))
                                  (top (+ base (third (connector-kind kind)))))
                             (if (and (< base sill) (or (<= y1 (+ sill 1e-3)) (<= (- top 1e-3) y0)))
                                 ;; Under a window's sill or over its top the wall stays, and its trim with it.
                                 (box (subseq prefix 0 (search "pilaster_" prefix)) material solid x0 y0 z0 x1 y1 z1)
                                 (push (list (format NIL "~aplug_~a.~3,'0d" prefix suffix (incf n)) material solid x0 y0 z0 x1 y1 z1)
                                       boxes))))))))
        (values (nreverse boxes) (nreverse empties)
                (let ((extras (make-hash-table :test 'equal)))
                  (setf (gethash "tags" extras) (coerce (tags blueprint) 'vector)
                        (gethash "weight" extras) (weight blueprint)
                        (gethash "storeys" extras) (storeys blueprint))
                  (when (scatter blueprint)
                    (setf (gethash "scatter" extras) (first (scatter blueprint))))
                  (when (looks blueprint)
                    (setf (gethash "looks" extras)
                          (coerce (loop for (name . pairs) in (looks blueprint)
                                        collect (coerce (list* name (loop for (from . to) in pairs collect from collect to)) 'vector))
                                  'vector)))
                  (when (pasts blueprint)
                    (setf (gethash "pasts" extras) (coerce (pasts blueprint) 'vector)))
                  (when (cells blueprint)
                    (setf (gethash "cells" extras) (coerce (cells blueprint) 'vector)))
                  extras))))))

;;; Mirroring west to east, for pieces a quarter turn can't make.

(defun mirror-char (c) (case c (#\e #\w) (#\w #\e) (#\/ #\\) (#\\ #\/) (T c)))
(defun mirror-direction (d) (case d (:east :west) (:west :east) (T d)))
(defun mirror-action (a)
  (case (first a)
    (:stairs (list* :stairs (mirror-direction (second a)) (cddr a)))
    (:spawn (list :spawn (second a) (mirror-direction (third a)) (fourth a) (fifth a)))
    ((:toppled :bookcase :lean-to) (list* (first a) (mirror-direction (second a)) (cddr a)))
    (:nudge (list :nudge (- (second a)) (third a)))
    (:npc (list :npc (second a) (mirror-direction (third a)) (fourth a)))
    (:diagonal (list :diagonal (second a) (if (char= (third a) #\/) #\\ #\/) (fourth a) (fifth a)
                     (case (sixth a) (:ne :nw) (:nw :ne) (:se :sw) (:sw :se))))
    (T a)))

(defun mirrored (blueprint)
  (let ((m (make-instance 'blueprint :name (format NIL "~a-mirror" (name blueprint)) :path (path blueprint))))
    (dolist (slot '(cells storeys ceiling-height tags weight grid-free materials remaps dress scatter lips looks))
      (setf (slot-value m slot) (slot-value blueprint slot)))
    ;; Its pasts are theirs mirrored.
    (setf (pasts m) (mapcar (lambda (p) (format NIL "~a-mirror" p)) (pasts blueprint)))
    (maphash (lambda (char entry)
               (setf (gethash (mirror-char char) (legend m))
                     (cons (car entry) (mapcar #'mirror-action (cdr entry)))))
             (legend blueprint))
    (setf (plans m)
          (loop for plan in (plans blueprint)
                collect (make-instance 'plan :storey (storey plan) :line (line plan)
                                             :rows (map 'vector (lambda (row) (map 'string #'mirror-char (reverse row)))
                                                        (rows plan)))))
    m))

;;; Writing glTF: one box mesh per box (24 vertices, so each face has its own normal),
;;; centred on its node, which is at the box's centre; one material per colour.

(defun obj (&rest pairs)
  (let ((table (make-hash-table :test 'equal)))
    (loop for (k v) on pairs by #'cddr do (setf (gethash k table) v))
    table))

(defun octets () (make-array 0 :element-type '(unsigned-byte 8) :adjustable T :fill-pointer 0))

(defun put-u32 (v n) (dotimes (k 4) (vector-push-extend (ldb (byte 8 (* 8 k)) n) v)))
(defun put-u16 (v n) (dotimes (k 2) (vector-push-extend (ldb (byte 8 (* 8 k)) n) v)))
(defun put-f32 (v x) (put-u32 v (ldb (byte 32 0) (sb-kernel:single-float-bits (float x 1f0)))))
(defun pad4 (v &optional (byte 0)) (loop until (zerop (mod (length v) 4)) do (vector-push-extend byte v)))

(defun box-faces (sx sy sz)
  "Each face of a box with half-sizes SX SY SZ: its normal and 4 corners, counter-clockwise outside."
  `(((1 0 0) ((,sx ,(- sy) ,sz) (,sx ,(- sy) ,(- sz)) (,sx ,sy ,(- sz)) (,sx ,sy ,sz)))
    ((-1 0 0) ((,(- sx) ,(- sy) ,(- sz)) (,(- sx) ,(- sy) ,sz) (,(- sx) ,sy ,sz) (,(- sx) ,sy ,(- sz))))
    ((0 1 0) ((,(- sx) ,sy ,sz) (,sx ,sy ,sz) (,sx ,sy ,(- sz)) (,(- sx) ,sy ,(- sz))))
    ((0 -1 0) ((,(- sx) ,(- sy) ,(- sz)) (,sx ,(- sy) ,(- sz)) (,sx ,(- sy) ,sz) (,(- sx) ,(- sy) ,sz)))
    ((0 0 1) ((,(- sx) ,(- sy) ,sz) (,sx ,(- sy) ,sz) (,sx ,sy ,sz) (,(- sx) ,sy ,sz)))
    ((0 0 -1) ((,sx ,(- sy) ,(- sz)) (,(- sx) ,(- sy) ,(- sz)) (,(- sx) ,sy ,(- sz)) (,sx ,sy ,(- sz))))))

(defun wedge-faces (sx sy sz cut)
  "Each face of a box with half-sizes SX SY SZ and corner CUT cut away (1 north-east, 2
north-west, 3 south-west, 4 south-east): its normal and corners, counter-clockwise outside."
  (let* ((ring (list (list (- sx) sz 3) (list sx sz 4) (list sx (- sz) 1) (list (- sx) (- sz) 2)))
         (tri (remove cut ring :key #'third))
         (cx (/ (reduce #'+ tri :key #'first) 3)) (cz (/ (reduce #'+ tri :key #'second) 3))
         (faces (list (list '(0 1 0) (loop for (x z) in tri collect (list x sy z)))
                      (list '(0 -1 0) (loop for (x z) in (reverse tri) collect (list x (- sy) z))))))
    (loop for (p q) on (append tri (list (first tri)))
          while q
          do (destructuring-bind (px pz qx qz) (list (first p) (second p) (first q) (second q))
               ;; Outward is (-dz, dx) along P to Q, if that points away from the middle.
               (when (< (+ (* (- (- qz pz)) (- (/ (+ px qx) 2) cx)) (* (- qx px) (- (/ (+ pz qz) 2) cz))) 0)
                 (rotatef px qx) (rotatef pz qz))
               (let* ((nx (- (- qz pz))) (nz (- qx px)) (len (sqrt (+ (* nx nx) (* nz nz)))))
                 (push (list (list (/ nx len) 0 (/ nz len))
                             (list (list px (- sy) pz) (list qx (- sy) qz) (list qx sy qz) (list px sy pz)))
                       faces))))
    faces))

(defun chamfer-faces (sx sy sz axis corner)
  "Each face of a box with half-sizes SX SY SZ cut along its diagonal across AXIS (:X or :Z, the
way the prism runs), keeping the half at its top and its CORNER side (:LEFT toward -X, or -Z for
an :X prism; :RIGHT the other): a doorway's corner cut off at 45°. Normal and corners, counter-clockwise outside."
  (let* ((su (if (eq axis :z) sx sz)) (sw (if (eq axis :z) sz sx))
         (side (if (eq corner :left) -1 1))
         (tri (list (list (* side su) sy) (list (* side (- su)) sy) (list (* side su) (- sy))))
         (point (lambda (u v w) (if (eq axis :z) (list u v w) (list w v u))))
         (centre (list (/ (* side su) 3) (/ sy 3)))
         (faces ()))
    (flet ((face (corners)
             (let* ((p0 (first corners)) (p1 (second corners)) (p2 (third corners))
                    (a (mapcar #'- p1 p0)) (b (mapcar #'- p2 p0))
                    (n (list (- (* (second a) (third b)) (* (third a) (second b)))
                             (- (* (third a) (first b)) (* (first a) (third b)))
                             (- (* (first a) (second b)) (* (second a) (first b)))))
                    (mid (apply #'mapcar (lambda (&rest xs) (/ (reduce #'+ xs) (length xs))) corners))
                    (out (mapcar #'- mid (funcall point (first centre) (second centre) 0))))
               (when (< (reduce #'+ (mapcar #'* n out)) 0)
                 (setf corners (reverse corners) n (mapcar #'- n)))
               (let ((len (sqrt (reduce #'+ (mapcar #'* n n)))))
                 (push (list (mapcar (lambda (x) (/ x len)) n) corners) faces)))))
      (face (loop for (u v) in tri collect (funcall point u v sw)))
      (face (loop for (u v) in tri collect (funcall point u v (- sw))))
      (loop for (p q) on (append tri (list (first tri)))
            while q
            do (face (list (funcall point (first p) (second p) (- sw)) (funcall point (first q) (second q) (- sw))
                           (funcall point (first q) (second q) sw) (funcall point (first p) (second p) sw)))))
    faces))

(defparameter *awning-sag* 0.09 "Metres an awning's canvas hangs under a straight line from ridge to eave.")
(defparameter *awning-pole* 0.08 "How thick an awning's poles are, in metres.")

(defun flat-face (corners &optional back)
  "A face (normal and corners) of CORNERS, counter-clockwise from the side its normal is on, or with BACK
the other side of it."
  (let* ((corners (if back (reverse corners) corners))
         (a (mapcar #'- (second corners) (first corners))) (b (mapcar #'- (third corners) (first corners)))
         (n (list (- (* (second a) (third b)) (* (third a) (second b)))
                  (- (* (third a) (first b)) (* (first a) (third b)))
                  (- (* (first a) (second b)) (* (second a) (first b)))))
         (len (max 1e-9 (sqrt (reduce #'+ (mapcar #'* n n))))))
    (list (mapcar (lambda (x) (/ x len)) n) corners)))

(defun awning-faces (hx hz along eave ridge hem)
  "An awning's canvas, HX by HZ metres each way from its middle, its ridge running ALONG :X or :Z, heights over its
middle: two slopes from RIDGE down to EAVE, sagging a little between (*AWNING-SAG*), and a strip hanging from
the eave to HEM all round, its gable ends closed over it. Cloth, so a sheet with nothing in it, seen from
under as from over: every face twice, once from each side, a centimetre apart."
  (let* ((faces ()) (hu (if (eq along :x) hx hz)) (hv (if (eq along :x) hz hx)) (steps 5) (thin 0.005))
    (labels ((at (u y v) (if (eq along :x) (list u y v) (list v y u)))
             (sheet (a b c d nudge)
               ;; Both sides of the sheet A B C D, pushed NUDGE apart.
               (push (flat-face (mapcar (lambda (p) (mapcar #'+ p nudge)) (list a b c d))) faces)
               (push (flat-face (mapcar (lambda (p) (mapcar #'- p nudge)) (list a b c d)) T) faces))
             (height (f) (- ridge (* f (- ridge eave)) (* *awning-sag* 4 f (- 1 f)))))
      (dolist (side '(1 -1))
        (loop for i below steps
              for f0 = (/ i steps) for f1 = (/ (1+ i) steps)
              for corners = (list (at (- hu) (height f0) (* side hv f0)) (at (- hu) (height f1) (* side hv f1))
                                  (at hu (height f1) (* side hv f1)) (at hu (height f0) (* side hv f0)))
              ;; Its first side is the one facing up.
              do (apply #'sheet (append (if (plusp (second (first (flat-face corners)))) corners (reverse corners))
                                        (list (list 0 thin 0))))
                 ;; And the gable ends under it, from the eave up to the canvas, a slice at a time.
                 (dolist (end '(1 -1))
                   (let* ((u (* end hu)) (v0 (* side hv f0)) (v1 (* side hv f1))
                          (slice (if (< (height f1) (+ eave 1e-3))
                                     (list (at u eave v0) (at u eave v1) (at u (height f0) v0))
                                     (list (at u eave v0) (at u eave v1) (at u (height f1) v1) (at u (height f0) v0)))))
                     (flet ((nudged (s) (mapcar (lambda (p) (mapcar #'+ p (at (* s end thin) 0 0))) slice)))
                       ;; Out of the tent, then into it.
                       (loop for s in '(1 -1)
                             for face = (flat-face (nudged s))
                             do (push (if (plusp (* s end (reduce #'+ (mapcar #'* (first face) (at 1 0 0))))) face (flat-face (nudged s) T))
                                      faces))))))
        (sheet (at (- hu) hem (* side hv)) (at hu hem (* side hv)) (at hu eave (* side hv)) (at (- hu) eave (* side hv))
               (second (list 0 (let ((n (first (flat-face (list (at (- hu) hem (* side hv)) (at hu hem (* side hv)) (at hu eave (* side hv)))))))
                                 (mapcar (lambda (x) (* thin x)) n)))))
        (sheet (at (* side hu) hem (- hv)) (at (* side hu) hem hv) (at (* side hu) eave hv) (at (* side hu) eave (- hv))
               (mapcar (lambda (x) (* thin x))
                       (first (flat-face (list (at (* side hu) hem (- hv)) (at (* side hu) hem hv) (at (* side hu) eave hv))))))))
    (nreverse faces)))

(defun pole-faces (from to)
  "A square pole *AWNING-POLE* thick between two points, its ends left open."
  (let* ((d (mapcar #'- to from)) (len (sqrt (reduce #'+ (mapcar #'* d d)))) (d (mapcar (lambda (x) (/ x len)) d))
         (up (if (< (abs (second d)) 0.9) '(0 1 0) '(1 0 0))) (h (/ *awning-pole* 2)))
    (flet ((cross (a b) (list (- (* (second a) (third b)) (* (third a) (second b)))
                              (- (* (third a) (first b)) (* (first a) (third b)))
                              (- (* (first a) (second b)) (* (second a) (first b)))))
           (unit (v) (let ((l (sqrt (reduce #'+ (mapcar #'* v v))))) (mapcar (lambda (x) (/ x l)) v)))
           (off (p a s b q) (mapcar (lambda (p a b) (+ p (* s h a) (* q h b))) p a b)))
      (let* ((a (unit (cross up d))) (b (unit (cross d a))))
        (loop for ((s0 q0) (s1 q1)) on '((1 1) (-1 1) (-1 -1) (1 -1) (1 1))
              while s1
              collect (let* ((face (flat-face (list (off from a s0 b q0) (off to a s0 b q0) (off to a s1 b q1) (off from a s1 b q1))))
                             (out (mapcar (lambda (a b) (+ (* (+ s0 s1) a) (* (+ q0 q1) b))) a b)))
                        (if (minusp (reduce #'+ (mapcar #'* (first face) out)))
                            (list (mapcar #'- (first face)) (reverse (second face)))
                            face)))))))

(defun awning-frame (hx hz along eave ridge)
  "The poles that hold an awning up: ridge, eaves, and three trusses, a tie beam on the posts under it and two
rafters over it, 0.75 m in from either end and in the middle."
  (let* ((hu (if (eq along :x) hx hz)) (hv (if (eq along :x) hz hx)) (p *awning-pole*) (y (- eave (* 0.6 p))))
    (flet ((at (u y v) (if (eq along :x) (list u y v) (list v y u))))
      (append (pole-faces (at (- 0.03 hu) (- ridge p) 0) (at (- hu 0.03) (- ridge p) 0))
              (loop for s in '(1 -1) append (pole-faces (at (- 0.03 hu) y (* s (- hv p))) (at (- hu 0.03) y (* s (- hv p)))))
              (loop for u in (list (- 0.75 hu) 0 (- hu 0.75))
                    append (pole-faces (at u y (- p hv)) (at u y (- hv p)))
                    append (loop for s in '(1 -1)
                                 ;; Under the canvas's sag.
                                 append (pole-faces (at u (- ridge 0.18) 0) (at u (- eave 0.16) (* s (- hv p))))))))))

(defun lean-to-faces (hx hz dir high low)
  "A lean-to's canvas and its poles, (MATERIAL FACES) each, HX by HZ metres each way from its middle, heights over the
floor less half of HIGH: open and HIGH at one side, falling to LOW 0.15 m short of the other, DIR, clear of a wall's
skirting, sagging a little; a hem hangs from both ends."
  (let* ((thin 0.008) (p *awning-pole*) (mid (/ high 2))
         (hu (if (member dir '(:west :east)) hz hx)) (hv (if (member dir '(:west :east)) hx hz))
         (length (- (* 2 hv) 0.15)) (faces ()) (poles ()))
    (labels ((at (u y f)            ; F from the open side, 0, to the low one, 1
               (let ((v (- (* f length) hv)) (y (- y mid)))
                 (ecase dir
                   (:west (list (- v) y u)) (:east (list v y u)) (:north (list u y (- v))) (:south (list u y v)))))
             (sheet (&rest corners)
               (let ((nudge (mapcar (lambda (x) (* thin x)) (first (flat-face corners)))))
                 (push (flat-face (mapcar (lambda (c) (mapcar #'+ c nudge)) corners)) faces)
                 (push (flat-face (mapcar (lambda (c) (mapcar #'- c nudge)) corners) T) faces)))
             (height (f) (- high (* f (- high low)) (* *awning-sag* 4 f (- 1 f))))
             (pole (from to) (setf poles (append (pole-faces from to) poles))))
      (loop with n = 6
            for i below n for f0 = (/ i n) for f1 = (/ (1+ i) n)
            do (sheet (at (- hu) (height f0) f0) (at hu (height f0) f0) (at hu (height f1) f1) (at (- hu) (height f1) f1)))
      (sheet (at (- hu) (- high 0.16) 0) (at hu (- high 0.16) 0) (at hu high 0) (at (- hu) high 0))
      (sheet (at (- hu) 0.08 1) (at hu 0.08 1) (at hu low 1) (at (- hu) low 1))
      (let ((front 0.03) (back 0.96))
        (dolist (u (list (- p hu) (- hu p)))
          (pole (at u 0.0 front) (at u (- high 0.05) front))
          (pole (at u 0.0 back) (at u low back))
          (pole (at u (- high 0.08) front) (at u (- low 0.03) back)))
        (pole (at (- 0.02 hu) (- high 0.1) front) (at (- hu 0.02) (- high 0.1) front))))
    (list (list "canvas" (nreverse faces)) (list "beam" poles))))

(defun write-glb (path blueprint boxes empties extras)
  (let ((blob (octets))
        (views ()) (accessors ()) (meshes ()) (nodes ())
        (material-names (remove-duplicates (mapcar #'second boxes) :test #'string= :from-end T)))
    (labels ((view (bytes target)
               (pad4 blob)
               (push (obj "buffer" 0 "byteOffset" (length blob) "byteLength" (length bytes) "target" target) views)
               (loop for b across bytes do (vector-push-extend b blob))
               (1- (length views)))
             (accessor (view component count type &rest more)
               (push (apply #'obj "bufferView" view "componentType" component "count" count "type" type more) accessors)
               (1- (length accessors))))
      (dolist (b boxes)
        (destructuring-bind (name material solid x0 y0 z0 x1 y1 z1 &optional cut) b
          (declare (ignore solid))
          (let ((sx (/ (- x1 x0) 2)) (sy (/ (- y1 y0) 2)) (sz (/ (- z1 z0) 2))
                (positions (octets)) (normals (octets)) (indices (octets))
                (vertices 0) (index-count 0))
            (loop for (normal corners) in (cond ((and (consp cut) (eq (first cut) :faces)) (second cut))
                                                ((consp cut) (chamfer-faces sx sy sz (second cut) (third cut)))
                                                (cut (wedge-faces sx sy sz cut))
                                                (T (box-faces sx sy sz)))
                  for n = (length corners)
                  do (dolist (p corners) (dolist (x p) (put-f32 positions x)))
                     (dotimes (k n) (dolist (x normal) (put-f32 normals x)))
                     (dolist (i (if (= n 4) '(0 1 2 0 2 3) '(0 1 2)))
                       (put-u16 indices (+ vertices i))
                       (incf index-count))
                     (incf vertices n))
            (let ((pos (accessor (view positions 34962) 5126 vertices "VEC3"
                                 "min" (vector (- sx) (- sy) (- sz)) "max" (vector sx sy sz)))
                  (nrm (accessor (view normals 34962) 5126 vertices "VEC3"))
                  (idx (accessor (view indices 34963) 5123 index-count "SCALAR")))
              (push (obj "name" name
                         "primitives" (vector (obj "attributes" (obj "POSITION" pos "NORMAL" nrm)
                                                   "indices" idx
                                                   "material" (position material material-names :test #'string=))))
                    meshes)
              (push (obj "name" name "mesh" (1- (length meshes))
                         "translation" (vector (/ (+ x0 x1) 2) (/ (+ y0 y1) 2) (/ (+ z0 z1) 2)))
                    nodes)))))
      (dolist (e empties)
        (destructuring-bind (name position rotation) e
          (let ((node (obj "name" name "translation" (coerce position 'vector))))
            (when rotation (setf (gethash "rotation" node) (coerce rotation 'vector)))
            (push node nodes))))
      (pad4 blob)
      (let* ((json (com.inuoe.jzon:stringify
                    (obj "asset" (obj "version" "2.0" "generator" "hexmaw src/blueprint.lisp")
                         "scene" 0
                         "scenes" (vector (obj "name" (name blueprint) "nodes" (coerce (loop for i below (length nodes) collect i) 'vector)
                                               "extras" extras))
                         "nodes" (coerce (reverse nodes) 'vector)
                         "meshes" (coerce (reverse meshes) 'vector)
                         "accessors" (coerce (reverse accessors) 'vector)
                         "bufferViews" (coerce (reverse views) 'vector)
                         "buffers" (vector (obj "byteLength" (length blob)))
                         "materials" (coerce (loop for m in material-names
                                                   for (r g b) = (rest (assoc m (materials blueprint) :test #'string-equal))
                                                   collect (obj "name" m "pbrMetallicRoughness"
                                                                (obj "baseColorFactor" (vector r g b 1.0)
                                                                     "metallicFactor" 0.0 "roughnessFactor" 1.0)))
                                             'vector))))
             (json-bytes (let ((v (octets)))
                           (loop for b across (sb-ext:string-to-octets json :external-format :utf-8)
                                 do (vector-push-extend b v))
                           (pad4 v 32)
                           v)))
        (ensure-directories-exist path)
        (with-open-file (s path :direction :output :element-type '(unsigned-byte 8) :if-exists :supersede)
          (let ((header (octets)))
            (put-u32 header #x46546C67) (put-u32 header 2)
            (put-u32 header (+ 12 8 (length json-bytes) 8 (length blob)))
            (put-u32 header (length json-bytes)) (put-u32 header #x4E4F534A)
            (write-sequence header s)
            (write-sequence json-bytes s)
            (let ((bin (octets)))
              (put-u32 bin (length blob)) (put-u32 bin #x004E4942)
              (write-sequence bin s))
            (write-sequence blob s)))
        path))))

;;; Building.

(defun build-one (blueprint &key (write T))
  "Build BLUEPRINT's block, writing it unless WRITE is NIL. Returns a one-line summary."
  (multiple-value-bind (boxes empties extras) (blueprint-geometry blueprint)
    (let ((path (block-output-path (name blueprint))))
      (when write (write-glb path blueprint boxes empties extras))
      (flet ((named (prefix) (loop for e in empties when (eql 0 (search prefix (first e))) collect (first e))))
        (format NIL "~a: ~:[~*free grid~;~{~d×~d~} cells~], ~d storey~:p, ~d boxes, ~d doorway~:p (~{~a~^ ~}), ~d spawn~:p, ~d pickup spot~:p, ~d torch~:*~[es~;~:;es~]~@[ -> ~a~]"
                (name blueprint) (cells blueprint) (cells blueprint) (storeys blueprint)
                (count-if-not (lambda (b) (search "plug_" (first b))) boxes)
                (length (named "connector_"))
                (mapcar (lambda (n) (subseq n (length "connector_"))) (named "connector_"))
                (length (named "spawn_")) (length (named "pickup_")) (length (named "torch_"))
                (and write (enough-namestring path (root))))))))

(defun build-blueprint (name &key (write T))
  "Read blueprint NAME and build its block (and its mirror, if it asks for one).
Returns the summaries."
  (let ((blueprint (read-blueprint (blueprint-path name))))
    (cons (build-one blueprint :write write)
          (when (mirror blueprint) (list (build-one (mirrored blueprint) :write write))))))

(defun build-blueprints (&key (names (blueprint-names)) (write T))
  "Build every blueprint in NAMES, carrying on past errors. Returns the summaries and the errors."
  (let ((summaries ()) (errors ()))
    (dolist (name names)
      (handler-case (setf summaries (append summaries (build-blueprint name :write write)))
        (blueprint-error (e) (push e errors))))
    (values summaries (nreverse errors))))

(defun blueprint-for-block (name)
  "The blueprint block NAME is built from, or NIL: NAME's own, or for <base>-mirror, <base>'s."
  (let ((name (string-downcase name)))
    (cond ((probe-file (blueprint-path name)) name)
          ((and (< 7 (length name)) (string= "-mirror" name :start2 (- (length name) 7))
                (probe-file (blueprint-path (subseq name 0 (- (length name) 7)))))
           (subseq name 0 (- (length name) 7))))))

(defvar *build-blocks* T
  "Whether ENSURE-BLOCK builds anything. A standalone build turns it off: it ships its
blocks built, and has no blueprints to build them from.")

(defun ensure-block (name)
  "Build block NAME from its blueprint if the .glb is missing or older. True if it was built."
  (let ((source (and *build-blocks* (blueprint-for-block name))))
    (when source
      (let ((glb (probe-file (block-output-path name))))
        (when (or (null glb) (< (file-write-date glb) (file-write-date (blueprint-path source))))
          (build-blueprint source)
          T)))))

(defun main (args)
  "tools/blueprint: build the named blueprints, or all; --check only checks, --stale builds only
those newer than their block (ENSURE-BLOCK). Returns the exit code."
  (let* ((check (member "--check" args :test #'string=))
         (stale (member "--stale" args :test #'string=))
         (names (or (remove-if (lambda (a) (member a '("--check" "--stale") :test #'string=)) args)
                    (blueprint-names))))
    (when stale
      (return-from main
        (let ((failed NIL))
          (dolist (name names (if failed 1 0))
            (handler-case (when (ensure-block name) (format T "Built ~a.~%" name))
              (error (e) (setf failed T) (format *error-output* "~a~%" e)))))))
    (multiple-value-bind (summaries errors) (build-blueprints :names names :write (not check))
      (dolist (s summaries) (format T "~a~%" s))
      (dolist (e errors) (format *error-output* "~a~%" e))
      (if errors 1 0))))
