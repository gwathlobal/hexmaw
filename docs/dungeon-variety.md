# Dungeon variety: ideas

Ideas for making generated levels less monotonous, set against Heretic and Hexen.

**Built so far: steps 1 to 32** (below). The first slice was four new surfaces (`frieze`, `marble`, `coffers`,
`mosaic`), the blueprints' `dress` lines and `hang` action, the commonest blocks dressed with
them, and props (`prop` lines, src/props.lisp). Since then: reliefs, decals and tapestries, the caves' own
props and light, marble halls, nearly every room dressed (the arenas and the town too), the high quarter's
tall tapestries, colossal reliefs, cressets and carved columns, the maw medallion, the starbridge, a
jumping puzzle room, windows between blocks, a storm lancet, rooms that aren't rectangles, and tall rooms: a
galleried hall, a vertical shaft and a three-storey cavern, and a room for each of the seven gods. What is left is under "What's left" at the end. ✅ marks what is built, ❌ what was
tried and turned down, ⏸ what was tried and put off. The sample room this note first had, `hall-dressed`, became the `hall`. CLAUDE.md's
"Blueprints" and "Level textures" describe what was built.

![The dressed hall, chamber, crypt, corridor and cell](dungeon-variety/dressed-blocks.jpg)

## What makes our rooms read flat

![Our hall, crypt, chapel and balcony](dungeon-variety/current-rooms.jpg)

Next to the Heretic hall (raised platforms with carved trim, a green-marble ledge over an
overhang, a wooden coffered ceiling, a skull relief, glass) and the Hexen courtyard (pilastered
walls, planters, braziers, a path paved apart from the ground), these things stand out:

1. ✅ **One material per room, and all of it the same brown-grey.** Walls, floor and ceiling are
   wall-stone, flags and cobbled ceiling-stone, close in hue and value. The pillar's brick is
   the only contrast. Heretic puts wood beside grey stone beside green marble, and each reads at a
   glance. *(The common blocks now mix stone, marble, timber and inlay.)*
2. ✅ **No scale cues on walls.** A wall is one plane from floor to ceiling. It has no plinth, no
   cornice, no trim band and no pilaster, so the 4 m texture repeat is all the eye can measure by.
3. ✅ **One ceiling plane.** Every room has a flat ceiling at 4 m (3 m in corridors), in the same
   texture. It is the largest surface on screen, and it never changes. *(Coffers, ribs and the
   hall's lower aisles; still one height elsewhere.)*
4. ✅ **Flat floors.** Most rooms are one floor height. Only a few blocks have platforms or steps:
   the vault, the balcony, the shrine, the crypt's sarcophagi and the caves' shelves. *(The hall
   now has a sunken nave and raised corners; the other rooms are still flat.)*
5. ✅ **Light only at the edges.** Torches hang on the border walls, so the middle and far end of a
   20 m hall fall to black. Nothing gives off light inside a room (no braziers), and every area
   has the same ambient light. Doom-engine games vary light level by sector, which does a lot of
   work. *(The hall's pillar torches and braziers, candles, the high quarter's cressets; light levels by area
   were tried as a demo and put off.)*
6. ✅ **Empty floors.** Nothing stands between the spawns and pickups. No urns, bones, chains,
   crates or candles. *(Props now, in the common blocks.)*
7. ✅ **The same few blocks.** Over 60 levels (run seeds 1 to 20, every depth), a level averaged
   1.5 `corridor`, 1.2 `chamber`, 2.1 `cell`, 0.8 `corner`, 1.4 `grotto` and 0.7 `crypt`.
   Corridor pieces come to about 4.6 a level and chambers and cells to 3.3. So eight or so
   blocks make up most of what the player sees. Anything that dresses only new blocks will
   barely show. *(Those eight are the ones dressed.)*

What in the tools holds this back:

- ✅ **The plan grid is coarse.** A plan column is 0.5 m wide and a row is 1 m deep (0.5 m on the
  border). Heretic's trim is 0.125 to 0.25 m. A blueprint can't draw a plinth, a cornice, a
  capital or a thin pilaster. On north and south walls, the shallowest feature it can draw is
  1 m deep. *(The dressing pass draws below it.)*
- ✅ **A spot stands on its cell's highest `box`.** A spawn or pickup in a cell with a hanging box
  (`box 3.2 top beam`) stands on top of it, at 4 m. The sample uses `deco` there instead, which
  has no collision. *(`hang` fixes it.)*
- **A textured material ignores its colour.** `enter-piece` draws a textured surface in white,
  so there is no cheap "same stone, green" variant.
- ✅ **No props.** The only sprites a level places are torches, pickups, banners and glass.
- **No sky.** Every block is roofed.

## The sample: the hall, dressed with what blueprints could already say

The sample, `hall-dressed` (now the `hall`), had the hall's footprint, doorways, spawns and pickup spots. The dressing:

- The pillars carry an architrave (`box 3.2 top stone`), and pilasters on the east and west walls
  answer them (`box 0 top pillar`, 0.5 m out). Two of those pilasters frame each side doorway.
- The aisles have a low timber ceiling (`box 3.2 top beam`).
- The nave is paved apart from the aisles (`floor stair`), under the stone ceiling with timber
  beams across it at 3.6 m.
- The middle of the nave is sunk a step (`pit`) inside a rim of dressed stone (`floor stone`).
- The north corners are raised 0.8 m with a step in front, and a reward stands on each.
- Four torches on the pillars' nave faces light the middle of the room.

Left is the hall, right the dressed hall:

![From the south door](dungeon-variety/hall-vs-dressed-south.jpg)
![From the south-west corner](dungeon-variety/hall-vs-dressed-corner.jpg)
![Down the east aisle](dungeon-variety/hall-vs-dressed-aisle.jpg)

It reads as a building: layers, a lit middle, wood against stone, and a floor that tells you
where the path is. `tools/levelcheck --kit hall-dressed` finds nothing wrong. It took an hour,
with no code.

Its limits are the grid's. The beams are 1 m wide, so they read as slabs. The architrave's
underside is a broad band of pale stone. The timber texture streaks at grazing angles.
Nothing is finer than 0.5 m, so there are no mouldings, capitals or bases. Its 100 boxes against
the hall's 26 cost nothing measurable, since they are batched. The 8 torches against 4 do cost:
built alone, world frozen, vsync off, the hall drew in 1.1 to 1.3 ms of GPU a frame and the
dressed hall in 2.0 to 2.2.

## Ideas, by tier

Effort is rough working days. Frame cost is what CLAUDE.md says matters: the lamps sent, and
pixels under llvmpipe. Boxes cost next to nothing. ✅ marks what is built, with what was left
out where it is only part of the idea; ❌ what was tried and turned down.

### Tier 1: cheap detail

| Idea | What it takes | Effort | Frame cost | Nav risk |
| --- | --- | --- | --- | --- |
| ✅ **Mixed materials in each room** (as the sample) | Blueprint edits only, using `floor MATERIAL` and surfaces that already exist: `stair`'s tread grid, `stone`, `beam`, `pillar`, `dais` | ¼ a room | none | none |
| ✅ **New surfaces**: green or black marble, a wooden plank or coffered ceiling, mosaic or inlay floor, iron grate, carved frieze (not the planks or the grate) | Generated textures and `make_texture.py`, then an entry in `*surfaces*` and a `define-asset` | ½ (four or five textures) | none | none |
| ✅ **Tinted material variants** (baked: white and black marble; the hall's `look`) (`material marble-red :surface stone :tint ...`) | `enter-piece` keeps the colour for textured pieces, and the blueprint passes a surface and a tint. The tint must stay on the palette, so bake it with `make_texture.py --tone` where it doesn't | ½ | none | none |
| ❌ **Trim painted on the wall**: plinth and frieze bands in the wall texture (rejected: tried on the arenas and the vestry, it reads flat beside the geometry trim, its fixed heights fit only 4 m rooms, and it would double the trim in dressed blocks; the undressed blocks got `dress` lines instead, step 22) | A wall texture 5 m tall, the storey's period, with a carved band at 0 to 0.4 m and one under the ceiling. Textures are laid by world height, so the bands line up on every storey (the `descent-arch` and `sarcophagus` trick). Needs one variant for 4 m rooms and one for 3 m corridors | ½ | none | none |
| ✅ **Trim as geometry**: plinth, chair rail, cornice and string course as thin boxes (plinth and cornice, by the dressing pass) | A blueprint action below the plan grid (`band Y0 Y1 DEPTH MATERIAL` on every wall face of a cell), or the dressing pass in tier 2. As `deco` below 2.5 m and solid above | 1 | none (batched) | none as `deco` |
| ✅ **Pilasters, buttresses and engaged columns** (pilasters 0.5 × 0.2 m; free-standing pillars get a base and a capital, `dress columns`) | Possible now at 0.5 × 1 m (sample). 0.25 m pilasters with a base and capital need the sub-grid action | as above | none | narrows a passage; skip doorways |
| ✅ **Stepped ceilings, beams and coffers** | Possible now (sample). A coffered ceiling underside texture makes flat ceilings read as coffers for free | — | none | none above 2.5 m |
| ✅ **A `hang Y` action** | A box from Y to the top that never counts as a floor for spawns and pickups. It fixes the trap the sample met | ¼ | none | none |
| ✅ **Floor inlays and medallions** (borders, and a worn mosaic of the maw in half the halls and the Rift Lord's arena) | `floor MATERIAL` per cell for borders and paths. A medallion is a panel texture laid on the floor (world-space, 4 m), centred on a cell. Being symmetrical, it survives the block turning | ¼ plus art | none | none |
| ✅ **Wall reliefs and decals** (and tapestries) | Panel surfaces like `descent-arch`: a skull relief, a carved door, a mural, one cell wide and a storey tall on `wall-stone`. And a static decal pool (quads lying on a face, one draw call) for moss, cracks, scorch marks, chains and plaques anywhere | ½ panels, 1 pool | none, one draw | none |
| ✅ **Props**: urns, bone piles, candles, crates, barrels, chains, braziers, planters with dead trees (no chains) | A `prop` pool (as `shard-pool`: plain arrays, one stream buffer, one draw), upright sprites lit like monsters. A `prop NAME [Y]` action (a `prop_` empty) and one generated sheet of 10 to 12 props, sliced and restyled. Solid ones stand on a `box` cell, and the rest are `deco`. A brazier is a pedestal box plus the torch's flame and a lamp | 2 | one draw, plus a lamp per brazier | none if props sit on box cells |
| ✅ **Light in the middle of rooms** (the hall's pillars and braziers; cressets in the high quarter's upper halves) | Torches on pillars work now (sample). Braziers come with props | — | about 0.2 ms GPU a lamp in view | none |
| ⏸ **Light level by area** (Doom's sectors; postponed: shown in a demo, the same hall at five ambient levels and with warm and cold casts) | An `ambient` header per block (bright halls, dark crypts), sent with the rooms in `lamp-block` as a per-room ambient. `*ambient-scale*` already exists as a global, and the shader already finds each surface's room | 1 | none | none |

### Tier 2: geometry

| Idea | What it takes | Effort | Nav risk |
| --- | --- | --- | --- |
| ✅ **Platforms at several heights, steps, sunken areas** (the hall) | Possible now (sample, `vault`). Keep doorways at floor level and a 1.5 m path between them. `check-kit` catches mistakes | ¼ a room | checked |
| ❌ **Ledges over overhangs** (Heretic's green ledge; rejected: tried in the shrine, the pool and the cistern, a slab on its own read as a block left in the room; jumping wants a room built for it, see step 23) | A floating slab, `box 1.0 1.5 marble`, over a recess with floor under it: a shelf the player jumps onto. Within one storey's 4 m it has to stay low. A true balcony needs two storeys | ¼ | recess cells too low for bodies are closed, which is fine |
| ✅ **Two-storey rooms with galleries** (the galleried hall, step 29) | `storeys 2` blocks (as `balcony` and `vault`): a nave open to 9 m with walkways at 5 m, a bridge across, and stairs. More room types of this kind, not only in the high quarter | 1 a room | checked; tall rooms fit less often |
| ✅ **Windows inside a block** (the chapel, treasury, outpost and the town's buildings) | Openings between parts of one block (`box 0 1, box 2.5 top`), glazed or not: the chapel's facade, the town's buildings | ¼ | none |
| ✅ **Windows between blocks** (bars, glass or a slit; about one every two or three levels, step 25) | A `window` connector kind: a portal for light and sound, joined only to another window. Needs generator support | 2 | none for walking |
| ✅ **A room built for jumping** (the starbridge, step 24) | Invisible platforms (`phantom` boxes, hidden solids) outlined by stars, over deep water, to a reward island; jump links so the level checks see it | 2 | checked with jump links |
| ⏸ **Columns that break sight lines** (postponed) | Possible now. Use more of them in more rooms | — | keep 1.5 m clear |
| ✅ **Rooms that aren't rectangles** (an octagonal chamber, a cross and an apse hall, step 27) | 45° pairs, as the caves use: chamfered corners, octagonal chambers, apses. `chapel` already does it | ¼ a room | none |
| ✅ **A dressing pass** (below) | | 2 to 3 | deco only below 2.5 m |

**The dressing pass** gives the most for the least. It is a step in `src/blueprint.lisp`, after a
plan is read, that adds detail by rule to every block that asks for it (`dress ...` in the
header), so 140 blueprints don't each need it drawn by hand:

- ✅ a plinth along every wall face, a cornice under the ceiling, and a string course at storey
  floors in two-storey rooms (the string course in the high quarter, `dress band`);
- ✅ pilasters every N m on walls longer than M, skipping doorways, torches, windows and anything
  the plan put against the wall;
- ✅ beams across spans wider than X, or coffers on flat ceilings (ribs between facing pilasters;
  coffers by `remap ceiling coffers`);
- a border one cell in from the walls in a second floor material;
- ✅ a door frame and lintel trim round every doorway (caves only: the rock lip, `lips`);
- ✅ presets by look (caves only, as `scatter cave`, `scatter lava` and `scatter ice`; no `dress hall` or `dress crypt`).

It can emit boxes of any size, since the `.glb` takes floats, so it gets past the plan grid.
Everything below 2.5 m is `deco` (no collision), so the nav grid and reachability don't change.
Cornices and beams above head height are solids. A whole level would gain a few thousand
triangles in its batches, which is nothing. Dressing the 8 blocks that make up most of a level
changes every level at once.

### Tier 3: big spaces

| Idea | What it takes | Effort | Risks |
| --- | --- | --- | --- |
| ✅ **Three-storey caves and halls** (the deep cavern, step 31; 14 m; the starbridge is one, 16 m, built for jumping) | `storeys 3` works today (`terrace` and `gallery-steps` are 14 m). Ledges at 0, 5 and 10 m joined by stairs, falls and pools (fall damage starts at a 4 m drop, and deep water doesn't hurt). One room for light and sound. The fog (ambient light gone by 12 m, lamp light by 36 m) makes the roof a dark vault, which suits caves. More lamps are in view, so it costs | 2 a block | fit: big blocks place less often, so give them a set-piece slot as the shrine has |
| ✅ **Vertical shafts** (the shaft, step 30) | A 2 × 2 cell block, three or more storeys, with a stair spiralling round a drop and a pool at the bottom (`tower` is the start of one). Doorways only on the sides, at each storey. Generator: none, if it is one block | 1 | none; checked |
| **A sky, Doom's way** | A `sky` surface: any face drawn with it shows a panorama looked up by view direction, unlit and unfogged. This is how Doom, Heretic and Hexen do it: the ceiling is simply sky. One shader branch, a generated night sky in house style, and an `open-sky` ceiling in blueprints. The fog colour should match the sky's horizon. Rain and snow can use the spark pool's flakes | 2 | small; a courtyard must be tall (9 to 14 m) so walls hide the neighbours |
| **Courtyards** (Hexen's) | The sky plus a tall walled block with buttressed walls, planters, braziers, a paved path and parapets. Generator: the block claims every storey above it, so nothing is placed over the sky. Light: a faint ambient boost for the room (the per-room ambient above) rather than a moon, which needs shadows we don't have | 3 with the sky | fit; a lit wall under an overhang is wrong without shadows, so keep courtyards open |
| **Themes by level or wing** | Remap surfaces as a block is placed: the same chamber in marble and gold in a temple wing, timber and rock in a mine. This is the blueprint `remap` done at placement, from the level's entry in the run. It changes what every block looks like without new blocks | 1 plus textures | none |

## Recommended first slice

Dress the blocks players see most, by rule, with a few new materials. Steps 1 to 4 are built,
without the tinted materials and door frames. Played, a floor wholly of metre
tiles with a star in each was too repetitive and too decorative at once, so the mosaic is now
small tiles and only outlines (the chamber's middle, the rim of the hall's sunken nave), on plain
flagstones: patterned floors are for edges and accents, not fills.

1. ✅ **Four textures**, as new surfaces: a carved frieze strip, green or black marble, wooden
   ceiling planks or coffers, and a mosaic or inlay floor. *`art/prompts/texture-*.txt`,
   `data/textures/`, `src/greybox.lisp` (`*surfaces*` and the assets), CLAUDE.md's "Level
   textures".*
2. ✅ **The dressing pass and `hang`** (no presets or tint), below the plan grid, `deco` below 2.5 m. *`src/blueprint.lisp`
   (a `dress` header, the presets, sub-grid boxes, a `hang` action, a material's tint),
   `src/blocks.lisp` (`enter-piece` keeping a textured tint), CLAUDE.md's "Blueprints".*
3. ✅ **Dress the common blocks**: `corridor`, `corridor-long`, `corner`, `tee`, `arch`,
   `chamber`, `cell`, `crypt` and `hall`. That means `dress` presets plus mixed floors and
   ceilings, with the sample's ideas folded into `hall`. Then `tools/levelcheck --kit --strict`
   and a sweep of 50 runs. *`data/blueprints/`.*
4. ✅ **Props**, as a second step: a prop pool, a `prop` action and one generated sheet (urns,
   bones, candles, a brazier, chains, crates). *`src/props.lisp` (new, after `sparks.lisp`),
   `src/blocks.lisp` (`prop_` empties), `art/props/`, `data/sprites/props/`.*

5. ✅ **Wall reliefs, decals and tapestries.** Three relief panels (a horned skull and a mural in the
   chamber, a false door in the shrine), eight decals in one static pool (`decal NAME Y [SKIP]`:
   moss, a crack, a scorch mark, a chain, a plaque, a seep, a handprint, roots) in the corridors,
   the cell and the crypt, and four old tapestries hung as banners (`banner maw 3.1`: the Maw's
   cult, a hunt, a war against the imps, a map of the descent) in the hall's aisles and the crypt.
   *`src/decals.lisp` (new, after `props.lisp`), `src/banner.lisp` (`*tapestries*`),
   `src/greybox.lisp` (the relief surfaces), `src/blueprint.lisp` (`decal`), `tools/make_texture.py`
   (`--lift`), `art/relief/`, `art/decals/`, `art/tapestry/`.* They were mocked up in the game first
   on thin boxes in front of the walls. Decals in an unlit corridor barely show; by a torch they read.
   Played, the chamber had everything every time (both reliefs, four pots) while other rooms had
   nothing, so the chamber's walls are now `relief` slots rolled per placement (45%), its pots left
   out half the time, every tapestry and decal has a skip, and the tee, vestry and reliquary have some
   too: over runs 1 to 30, 9.3 decals, 1.2 tapestries and 1.8 reliefs a level.
6. ✅ **Caves: their own light and props.** A cave prop sheet (stalagmites, a boulder, stones,
   mushrooms, glowing mushrooms and crystals, roots), stood along the rock by a `scatter cave` rule,
   one clump in five glowing cyan-green or violet with a lamp, and 70% of a cave's torches swapped
   for glowing clumps (lava caves get rock only, fewer, and keep their torches: their mushrooms lit
   gold by the lava were too much). *`src/blueprint.lisp` (`scatter`, `scatter-spots`), `src/props.lisp` (glow,
   `add-cave-glow`), `art/props/cave-1.png`.* Props went from 10.7 to 28.6 a level.

![A cavern lit violet by crystals](dungeon-variety/cave-cavern.jpg)
![A cave: glowing mushrooms by the lava](dungeon-variety/cave-cave.jpg)
![The magma pool's shore](dungeon-variety/cave-magma.jpg)
   Then the rest of the caves list: stalactites and roots hanging from the roofs, dripping onto the
   floor with a plink; motes rising off the glowing clumps; mineral veins, lichen, moss and seeps on
   the rock; half the cave systems in banded rock (chosen once a system and handed on through its
   doorways: chosen per block, it switched at corners mid-cave). Where a cave meets a built block the
   two doorway reveals lay flush, half rock and half brick on one face; the caves' doorways now have a
   ragged rock lip (`lips`) standing out of the reveal, so the change of material happens at an edge, its top
   corners cut off at 45°. The ice caves, ice gates and frozen rivers have it too, in ice-rock.

   ![An ice cave's doorway](dungeon-variety/ice-doorway.jpg)

   The ice caves' snowy rooms got a scatter of their own (`scatter ice`): ice shards and chunks, frozen
   remains, glowing ice crystals in place of most torches with glitter drifting down over them, icicles,
   hoarfrost and things frozen into the walls. Only on snow: the slick passages stay bare.

   ![The frost shrine](dungeon-variety/ice-scatter.jpg)

![A cave's doorway seen from a corridor](dungeon-variety/cave-doorway.jpg) No solid props by rule: they narrowed passages below a
   knight's width.

![Lichen, lit violet by crystals](dungeon-variety/cave-lichen.jpg)
![A burn mark](dungeon-variety/decal-scorch.jpg)
7. ✅ **Built walls in ashlar, and the outpost dressed.** The outpost's guardhouse and the chapel's
   facade were plain dressed stone, one flat face that read as grey render on a whole wall: now
   `ashlar`, squared blocks in courses. The outpost got a plinth, barrels, sacks, bones and rubble,
   the Free Company's banner on the guardhouse and a few decals.

![The outpost's guardhouse from its yard](dungeon-variety/outpost-guardhouse.jpg)
![The chapel's facade](dungeon-variety/chapel-facade.jpg)

8. ✅ **Marble halls.** The green marble baked white and black, and a `look` a block rolls as it is placed:
   about half the halls have white marble pillars and pilasters with black marble trim.

![A hall in white and black marble](dungeon-variety/hall-marble.jpg)

9. ✅ **The prisons dressed.** The pit and the cells got a plinth, pilasters and timber ribs, shackles on the
   walls by the captive, bones, skulls, straw and a stub of candle, cracks, a handprint and a seep.

![The prison pit's alcove](dungeon-variety/prison-pit.jpg)

   And the camps (`camp-stockade`, `camp-post`), where a rival faction holds a captive: a plinth, barrels,
   sacks, scraps, rubble, a stub of candle by the captive, shackles on the stockade's back wall, wall decals.

![The stockade](dungeon-variety/camp-stockade.jpg)

10. ✅ **The chapel's front room dressed.** A stone plinth, braziers and candles at the facade's foot, urns and
    an amphora, bones and rubble, the descent tapestry on the west wall, a plaque, a crack and moss.

![The chapel's front room](dungeon-variety/chapel-front.jpg)

    And its nave: braziers on the dais's front corners, candles by the altar, the maw and war tapestries,
    urns, bones and rubble, moss, lichen and a seep on the rock.

![The chapel's nave](dungeon-variety/chapel-nave.jpg)

11. ✅ **The augury shrines' altar and the sanctum dressed.** The cult's altar (`cult-altar`): 2 m of
    fanged horned skulls under a bloodied black slab, candles on its ends, in all three shrines (the
    gallery's on a step now, to reach its reward). The sanctum: a plinth and a carved cornice, its dais
    ringed in black marble, candles on the dais's front corners, skulls, bones and an urn, the maw and
    descent tapestries by the south doorway, shackles, a handprint and a crack.

![The sanctum](dungeon-variety/augury-sanctum.jpg)
![The cult's altar](dungeon-variety/augury-altar.jpg)

12. ✅ **Candles give light, and the shrine dressed.** Candles (`:light` in `*prop-kinds*`) have a low,
    flickering lamp and flames that glow. The shrine, the crypt and the vestry lose their torches to
    candles, one for each: on the shrine's dais, two of the crypt's corner sarcophagi, a vestry bench. The shrine: a
    plinth and a carved cornice, a mosaic runner from the south doorway to the step, urn and amphora,
    the maw and hunt tapestries, a plaque, a crack and moss, and candles, skulls and bones left as
    offerings before its false door. A prop on a box stays on its top (candles hung off a dais's end).

![The shrine's dais by candlelight](dungeon-variety/shrine-candles.jpg)
![Offerings before the false door](dungeon-variety/shrine-false-door.jpg)

13. ✅ **The augury nave dressed.** A plinth and a carved cornice throughout. The narthex: the maw and the
    descent hung either side of the passage, an urn and an amphora, skulls and bones, a handprint and a
    crack. The nave: a black marble aisle to a black ring round the dais, skulls by the altar, bones by
    the fire pits, an urn and an amphora either side of the altar, shackles and a handprint behind.

![The augury nave](dungeon-variety/augury-nave.jpg)
![Its narthex](dungeon-variety/augury-narthex.jpg)

14. ✅ **The reliquary dressed.** A plinth and a carved cornice, a mosaic runner from the south doorway to
    the screen, skulls either side of the screen's gaps, urns and amphorae along the walls, the hunt and
    the war on the front room's south wall, a plaque, a crack and moss; in the sanctum urns and bones.

![The reliquary's screen](dungeon-variety/reliquary.jpg)

15. ✅ **The Deepwardens' cache rooms dressed.** A plinth and a carved cornice, the Wardens' own banners by
    the doorway (`banner yard`: their quarter's), a runner, a step round the strongbox's plinth, barrels,
    crates and sacks in the corners, skulls, shackles, a plaque and a crack.

![The Deepwardens' cache room](dungeon-variety/cache-deepwardens.jpg)

16. ✅ **Every faction's cache room dressed, and carved pedestals.** Each faction's cache now stands on a
    pedestal carved with its emblem (`pedestal-warden`, `-ash`, `-company`: the Wardens' lantern and key,
    the Temple's censer under a sun of cinders, the Company's halved shield and coin on iron-bound oak),
    on a step. The Temple's and the Company's rooms: a plinth and a carved cornice, their banners, a
    runner, urns and amphorae (the Temple) or barrels, crates and sacks (the Company), bones and decals.

![The Ashen Temple's cache room](dungeon-variety/cache-ashen-temple.jpg)
![The Free Company's cache room](dungeon-variety/cache-free-company.jpg)

![The chamber's skull and mural flanking its north doorway](dungeon-variety/reliefs-chamber.jpg)
![The shrine's false door](dungeon-variety/reliefs-shrine.jpg)
![The cell: chains, a handprint, a seep under the cornice](dungeon-variety/decals-cell.jpg)
![A handprint in the long corridor](dungeon-variety/decals-corridor.jpg)
![The war tapestry at the end of the hall's aisle](dungeon-variety/tapestry-hall.jpg)
![The hunt in the crypt](dungeon-variety/tapestry-crypt.jpg)
![The map of the descent over a sarcophagus](dungeon-variety/tapestry-crypt-descent.jpg)

17. ✅ **The canals and the pool dressed.** A plinth, a cornice, pilasters every 4 m with stone
    ribs springing from 45° corbels over the channel, grey coping slabs along every edge of the
    banks (`dress coping`), torches that burn only some of the time (`torch Y SKIP`), and sacks,
    barrels, bones, chains and seeps on the banks. The pool got pillars round its ledge and the same trim.

18. ✅ **The treasury dressed.** A plinth and a carved cornice, a mosaic runner up to the altar, candles on
    the dais (no braziers: too many lights), tapestries, urns and decals, and behind the altar a relief
    some of the time (`wall relief`).

19. ✅ **The frozen river made jagged and dressed.** Its shores cut at 45° as the lava rivers' are
    (`tools/cave_plans.py`), a sealed doorway ending in teeth of ice-rock, and the ice caves' scatter on
    its snowy banks; all of its blocks, the ford, bends, narrows, slides, spring and sink.

20. ✅ **The high quarter dressed** (the vault, the high hall, the terrace and the galleries). A plinth,
    a carved string course at the storey line (`dress band`) and a heavier cornice under the 9 m roof,
    run along the 45° walls too. Tall tapestries (the maw, the giant, the tower) and colossal reliefs (a
    colossus, a king on a throne of skulls, a wyrm), 6.5 m from nearly the floor to 8 m, a choice rolled
    per wall that never repeats in a room (`banner a|b|c`), a quarter of the time none; the band breaks
    behind one and is put back where none hangs. The upper halves are lit by **cressets** in place of
    their upper torches: iron fire bowls on stone corbels (`cresset Y SKIP DESIGN`), in three bowl
    designs and three fires (orange, green, blue, with coals, embers and light of their colour), a third
    of the time none. Free-standing pillars got **a base and a capital** (`dress columns`): plain stone, or
    by the block's look skulls or bones and a manacle below, demon heads or gargoyles above. The terraces
    and the walls under the upper floors are the room's wall stone and flagstones. Hanging chandeliers
    and lanterns were tried first and dropped: from under them a sprite is a flat card.

![Cressets over the galleries' band: one fire of each colour](dungeon-variety/high-cressets.jpg)
![A tall tapestry on the gallery corner's 45° wall](dungeon-variety/high-corner-tapestry.jpg)
![The vault's pillars with carved bases and capitals](dungeon-variety/high-columns.jpg)
![A skull base](dungeon-variety/high-column-base.jpg)

21. ✅ **The maw medallion.** An old worn mosaic of the maw, 2.9 m across, in the middle of half the halls'
    sunken naves and always in the Rift Lord's arena's plaza (`floor-medallion`, and `-corner` for an
    even-sized block's middle): tiles missing, cracks, grime and faded colours, so it reads as something
    the dungeon swallowed, not luxury. A mosaic border and ring in the corridors was turned down as too ornate.

![The maw in the hall's nave](dungeon-variety/medallion-hall.jpg)
![The maw in the Rift Lord's arena](dungeon-variety/medallion-arena.jpg)

22. ✅ **The undressed blocks dressed.** The arenas (all but the hearth's and the ice cave's rock) and the town
    have the high quarter's plinth, string course at the storey line and heavy cornice under the 9 m roof;
    in the town the string course caps the buildings' flat roofs. The forge, the altar's sanctum, the augury
    gallery, the balcony and the tower a plinth and a carved cornice; the cistern the pool's (pilasters and a
    coping too); the vestry, the narrow passages and the stair the corridors' plinth, pilasters and ribs.
    The descent (its painted arch would be cut by a plinth or a pilaster), the flooded passages and the
    caves are left as they are. Painted trim, the cheaper way, was tried and turned down (tier 1).

![The pyre arena's door wall: string course and cornice](dungeon-variety/arena-dressed.jpg)
![The town: the string course capping the buildings](dungeon-variety/town-dressed.jpg)

23. ❌ **Ledges over overhangs** (tried and taken out). Green marble slabs with a thick front and a shadow under
    them, a reward on top: a shelf 1.3 m up in the shrine's corner reached from a stepping stone, and a ledge 1 m
    up over the water in the pool and the cistern. On their own in a room they read as a block left there, so
    jumping is better given a room built for it. What came of it to keep: melee monsters now strike a player
    stood on something they can't climb from the floor below, so a sarcophagus or a block is no refuge.

24. ✅ **The starbridge**, a room built for jumping (src/phantoms.lisp, `starbridge`). Deep water with a walkway
    and four doorways round it, a stair to a landing and one doorway high in the wall, and from the landing five
    invisible platforms, each 0.4 m higher than the last, outlined only by twinkling pink and blue stars and shown as
    half see-through stone while stood on, round the room to a floating island with two found items, never
    plain (`pickup treasure`). Two clusters of stars have nothing under them. A fall is a swim back to the
    walkway. A flyer and sometimes imps harry the jumper, and half the time a caster stands on the island. The
    level checks follow the player's jumps (jump links), so the island counts as reachable. A set piece on a
    quarter of a run's levels from level 3 on (about one run in three), never the settlement's. A pink and blue glow on the platform underfoot was
    tried first; plain stone read better.
    Its treasure spots once counted among the free ones when the health and mana pickups were placed, so a level
    with a starbridge could be left no spot for its gold (fixed: `scatter-pickups` leaves them out).

![The starbridge from its landing: the platforms' stars, the island beyond](dungeon-variety/starbridge.jpg)
![A platform underfoot, half see-through stone](dungeon-variety/starbridge-glow.jpg)

25. ✅ **Windows between blocks** (src/windows.lisp). Window spots on the plain outer walls of the built rooms and
    corridors open where two blocks happen to stand with spots face to face, as a portal for light and sound with
    nothing walking through; every other spot stays wall. An opened window is iron bars (half the time: drawn only,
    the 1.4 m opening too low for any creature, so shots and sight pass), a pane of quarry glass (a quarter of the
    time) or a slit 0.5 m wide (a quarter). Opening one takes down any decal or tapestry over it. Most spots back
    onto caves and rivers, so about one opens every two or three levels (22 in 60); more would need spots in the
    caves' rock. The hall has none: a pilaster, a pillar, a brazier or a tapestry stands in front of every stretch
    of its walls, and a window behind a column looked wrong.

![Bars between two rooms, and a slit](dungeon-variety/windows.jpg)
![A glass window from the altar room, and a slit from a cell](dungeon-variety/windows-glass-slit.jpg)

26. ✅ **The storm lancet.** A third stained-glass lancet, a forked bolt out of a storm cloud, shown by a block's
    `look` in the flame's or the frost's place in the chapel and the treasury (`look-design`), so a third of each
    show it.

27. ✅ **Rooms that aren't rectangles.** Three new rooms drawn with 45° walls, the plinth and cornice following them:
    `chamber-octagon`, the chamber with its corners cut, reading as round about a brazier on a dais; `chamber-cross`,
    four arms off a crossing with solid blocks in the corners, so each arm is seen apart (good for an ambush); and
    `apse-hall`, a long room ending in a half-octagon apse round the cult's carved altar (2 m, its skulls whole) on a
    dais and a cult priest, braziers at the apse's mouth (no candles as well), benches down the aisle. Over 60 levels
    each came up 11 to 14 times, against 83 plain chambers.

![The octagon round its brazier, and the cross from its south arm](dungeon-variety/room-shapes.jpg)
![The apse hall](dungeon-variety/apse-hall.jpg)
![The apse's carved altar](dungeon-variety/apse-altar.jpg)

28. ✅ **No plain dressed stone on raised surfaces.** Read across a whole face, the pale dressed stone looks like
    cracked plaster. The high quarter's terraces, the hall's raised corners and their steps, the town's vault rail
    and the flyers' arena galleries are now the room's flagstones on top and its wall stone on the sides; the
    vestry's benches are timber, and altars are the cult's carved altar. Dressed stone stays for small things: plinth
    trim and the cressets' corbels.


29. ✅ **A galleried hall.** `galleried-hall`, a two-storey room outside the high quarter: a 9 m nave with a gallery
    along each long wall (2 m to walk behind a parapet, on pillars), a 3 m bridge across a third of the way along that
    joins the galleries and the two upper doorways, and a stair up the middle of the nave to it. No gallery on the
    north wall, which rises the full 9 m for a tall hanging, so from the floor the nave is open overhead (a first
    demo with galleries on three walls read as narrow). Fire bowls over the band, braziers at the galleries' ends;
    casters on the galleries and half the time a flyer in the nave. The bridge has no parapet (one would take a whole
    1 m row off it). A room of weight 1 on any level: over run seeds 1 to 60 it was on 7 first levels and one
    second; tall blocks fit less often.

![The galleried hall: the stair to the bridge, the bridge, a gallery, an aisle, under the bridge](dungeon-variety/galleried-hall.jpg)

30. ✅ **A vertical shaft.** `shaft`, 12 × 12 m and four storeys, 19 m from the pool's floor to the roof: deep water
    fills the bottom storey, a ledge runs all round over it at 5 m, a flight climbs the west wall to a walkway along
    the north at 10 m, and another the east wall to walkways along the south and west at 15 m. Doorways open at all
    three heights. A spiral rising a storey a lap would leave under a metre of headroom where one lap passes over the
    next, so each storey's flight is on its own wall with the space over it left open. Anyone falling lands in the
    water, which doesn't hurt: the fast way down is a jump. Fire bowls over the string courses light the open middle,
    braziers the ledge; a flyer on the ledge, a caster on the top walkway. Still weak: nothing lights the water, so
    from the top the pool is a dark square, and the flights' open sides are plain stair masonry.

![The shaft: down from the top walkway, up from the ledge, across from the first flight, the fire bowls](dungeon-variety/shaft.jpg)

31. ✅ **A deep cavern.** `deep-cavern`, 16 × 16 m and three storeys, 14 m to its roof, drawn by the cave tool with an
    outline per storey, every wall at 0 or 45 degrees, so the rock bulges out over the floor below and steps back
    above (a first try with straight walls and square corners read as a room, not a cave). A lava pool on the floor
    lights it from below; a shelf at 5 m over the east half has a pool of its own and a doorway out; from the shelf
    a stair climbs west across the open drop to a perch at 10 m with its doorway. An octagonal column stands floor
    to roof, rock hangs over the drop, glowing crystals light the shelf and perch, and casters shoot down from both.
    The roof stays black: the fog takes everything above the perch, which suits a cave but hides the full height.

![The deep cavern: up from the floor, past the column, down from the stair over the drop, the floor's lava from the perch](dungeon-variety/deep-cavern.jpg)

32. ✅ **The gods' rooms** (src/pantheon.lisp, after the "Hexmaw: pantheon" design document). Each of the seven
    gods has a set piece of its own, two storeys tall, built round a colossal statue of the god (a flat sprite against
    the back wall, 6 to 7 m), its altar front (a carved strip, unpainted) and one light of its own beside it:
    the Cinder Sun's sanctum (a hooded penitent with a censer under a sun of cinders, an apse, a lava trench, bronze
    censers), the Chained King's vigil hall (the horned king on his throne of skulls above steps, false doors, iron
    lanterns, the Wardens' lancets), the shrine of the Brazier, the Star and the Bolt (an octagon, the three as one
    statue, their banners), the Halved Coin's counting-house (a bronze statue halved into merchant and mercenary, a
    sunken mosaic of the coin, brass lamp stands), the Black Sun's offering pit (a gallery over a 5 m pit, the black
    sun over the Maw's jaws, offering stands of crimson candles), the Wyrm's descent (a grand stair down into a
    flooded hall, the Wyrm coiled with pilgrims walking down a helix stair round it, serpent braziers burning venom
    green) and the Crown of Fangs' hall (the crowned champion, burning crowns of fangs, the seven power windows lit
    from sealed galleries). Four new tall tapestries (the offering, the schism, the pilgrim's winged shadow, those who
    stopped on the way down) and a relief (the Wyrm's eye in its coils) came with them and joined the high quarter's
    and the relief walls' rolls. A run rolls 0.4 for each of its levels but the settlement's, and each level that comes
    up takes the next god of a shuffle, so no god stands twice in a run: over run seeds 1 to 30, 38 rooms on 90
    levels, in 26 runs, every one placed, 5 to 11 blocks in. Nothing in them can be used yet: the oaths and gifts are
    the design document's next part.

![The seven gods' rooms](dungeon-variety/pantheon.jpg)

33. ✅ **Themes by wing** (`*themes*`, blocks.lisp). The same built blocks in another dress, their materials
    remapped as each is placed, a wing at a time: the crypt (the blueprints as drawn), a temple (ashlar, white
    marble pillars, coffers, black marble), a mine (banded rock, timber, a rough floor), an ossuary (walls hewn out
    of tufa, grave earth, a cornice of stacked bones, burial niches and bones along the walls) and the Wyrm's (plum
    slate, green serpent sconces, its eye on the relief walls). A room entered from a corridor starts another theme
    15% of the time, the first room past a cave 30%; caves, rivers and set pieces keep their own and carry the
    theme on. Every roll is a hash of where the block stands, so a seed's layout doesn't change. Where two themes
    meet, a sill of grey slabs across the doorway (a frame round it looked like a door to nowhere). A theme lays
    things by rule at the middle of each bay of plain wall: the ossuary's niches and bones, the Wyrm's holes.
    An infernal theme (basalt with embers in its joints, an iron cornice of skulls) was made and dropped for the
    Wyrm, who stands for the descent itself, not a dragon at the bottom.
34. ✅ **The Wyrm's theme, piece by piece.** Walls, pillars (their own texture: the walls' looked flat on them),
    floor, tiles inlaid with spirals (a dark stone band looked cheap), and a frieze of the Wyrm's body coiling
    along a 1 m cornice, a stair cut into its back and pilgrims walking down it. It runs on round a room's inside
    corners (each wall's strip moved by its facing), and a cornice that stops in the open ends in plain stone while
    an outer corner keeps its carving. Asked for a strip that loops, the generator drew a coil that kinked where it
    met itself (a mirrored strip, a cross-fade and a seam cut only moved the kink), so it painted over a template
    that loops by construction, a sine wave with the treads and pilgrims blocked in. Eyes following the player
    were tried and taken out. Serpent sconces burn venom green. The chamber's middle has its spiral stair seen
    from above. And holes wrung into the wall (`add-wyrm-hole`): the wall's own stone twisted into a swirl by the
    shader, its seams running on into it, and through it a tunnel narrowing into the dark with red motes; a
    picture pasted on the wall read as a decal, and a checked spiral inside it as a pattern.
35. ✅ **Every god on the first level, the tame three in the town.** A run's first level has all seven gods'
    rooms, spread from 10% to 80% of its rooms; later levels roll for one each as before. The town's three
    quarters each have their faction's god's room off them (the Temple's Cinder Sun, the Wardens' Chained King,
    the Company's Halved Coin), attached to a doorway the town leaves for it, at full size: a chapel squeezed into
    the temple behind the forge had no clear way to it, and an oath to a god wants the architecture the dungeon's
    shrines have. Over run seeds 1 to 30 every first level had all seven on its first seed (16 to 20 rooms), a
    third of the later levels one, every settlement its three. The gods' fire burns (the idols' and braziers' fire
    was painted still). The rooms take no theme.
36. ✅ **The maw theme, the boss level's.** The Maw taken metaphorically, as the Wyrm was: the hunger at the bottom
    of the world that magic comes from, fed by blood, crowning its champions with the crown of fangs and eating the
    world from its edges. From four concepts, the fourth's stone and the third's bites: walls whose joints run with
    old blood (boosted, or the warm light lost it), bloodied flags, gutters where the blueprints lay inlaid bands,
    dark stone for ceilings, stairs and pillars, crown sconces, and a cornice of crowns of fangs under glowing runes.
    The crowns are fitted: whole on every face, breaking at the corners, the 45° ones too (laid in world space they
    were cut at every corner). The Maw's bites go through the wall into a void, stones drifting off its far face
    and red motes drawn in; sealed doorways are eaten too, over a sill, so none reads as a way through. Their shape
    is star-shaped from its middle (lobes left islands of wall) and kept under the cornice. Found on the way: the
    cornice skipped every stair's side walls, and three rooms' 45° walls stopped short of the walls they meet.

## What's left

- ⏸ **Light level by area**: per-block brightness and a colour cast, put off after the demo.
- **More themes**, and themes with more of their own than materials and wall dressing (the mine's carts and
  props, the temple's statues); the ossuary and the Wyrm are the only ones that lay anything.
- **A sky and courtyards**: the biggest change in kind, about five days together.
- More tall rooms like the galleried hall, the shaft and the deep cavern; a three-storey hall. The tall rooms want
  more light up their height: the shaft's pool and the cavern's roof are still dark.
- ⏸ **Columns that break sight lines**: more free-standing columns in more rooms, put off.
- **A floor border** one cell in from the walls, by the dressing pass, and **tinted textured materials**
  (`enter-piece` still draws a textured surface in white).
