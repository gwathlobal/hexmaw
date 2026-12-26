# Internal changelog

Every change worth recording, internal ones included: an entry in the commit that earns it,
under `## Unreleased`, given its date and version when a release is cut. The changelog
players get is `CHANGELOG.md`, drafted from this one at each release and approved before it
ships ("Releases" in CLAUDE.md). The history before this file is in `git log`.

## Unreleased

## December 26, 2026 v0.3.1

- The release's Linux install note says sound also goes straight through ALSA with no sound server, as it has since 0.2.0.
- The wall round a carved panel (the shrine's false door, the reliefs, the arch of the way down) runs on from the wall beside it on every storey and in every theme. The panels had their wall's stone baked in and repeat every 5 m, a storey, where walls repeat every 4, so on most storeys the courses jumped at the panel's edges, and in the temple, mine, ossuary and wyrm themes the false door and the arch brought a 4 m slab of the crypt's wall. The panels are keyed now (`tools/make_texture.py --panel`), and the greybox shader draws the block's own wall round the picture (`*panel-surfaces*`, `panel-textures`). `relief-door-maw`, the same door on the maw's wall, is gone.

## December 26, 2026 v0.3.0

- The game builds on SBCL 2.6 again (the Windows and macOS releases'): the allocation-free mix callback in `src/patches.lisp` redefined cl-mixed's `virtual-mix` with another argument type, which it refuses. It is a callback of our own now (`mix-virtual-segment`), given to each segment as it is made.

- The Winter Crone's arena has no snow in mid-air: its upper storey left the floor in round the ice columns, in the cut corners and under the icicles.
- The Mother Root's arena likewise has no slabs of cave floor in mid-air, under its hanging rock, in its cut corners and by its spurs.
- The Rift Lord's arena is dressed: dead knights, a face and arms set in its pillars, walls and floor where his rifts put them down, brass masks, skulls and bones, and over the far end the old cult's emblem carved in bare stone, the crown of fangs in a black sun 5.4 m across, lit as its wall is (`*wall-lit-hangings*`) by four torches on the far pillars' backs (`art/lair/`, `relief-black-sun`; the string course breaks wider for it, `*hanging-half-widths*`). None of it is solid. Its east pillars stand a metre in, as far from their wall as the west ones.
- The pit, the Ogre Warlord's and Imp Overlord's arena, is dressed as their den: a carcass on a hook, nailed trophies, a crater and claw marks on its walls and pillars, gnawed bones, crushed armour, skull poles and hide beds on its floor, none solid, and the black sun over its far end (`art/lair/pit-1.png`).
- The Mother Root's arena is dressed as the abandoned yard of the cult that grew her: the black sun split by roots, a wheel, a door and a knight's arms carried up the walls and grown over, pails, tools, cut roots and pots of dead seeds.
- The Winter Crone's arena is dressed as her home: the travellers she took in standing in the ice of the walls, their coats on pegs over a neat row of boots, a table laid for supper under frost, and the black sun showing through the ice.
- Wide pieces on the floor (a table, a nest, a bell) no longer turn their ends into the wall beside them.
- Beds, benches, counters and crates stand on the floor instead of in a stone skirting, in the town and nine other rooms.
- The town's market is a stall: a striped awning, lamps, goods laid out on the counter, a price board, shelves, crates and barrels.
- The town's training yard has straw dummies to strike, practice weapons, targets, and a ring worn into the floor where the trainer stands.
- The watch's banners over the town's gates are no longer cut across by the carved band: it stops either side of them.
- The town's barracks has made beds and a bunk, a table with supper and a dice game on it, a burning iron stove, and the watch's gear on the walls; the temple and barracks have a cornice under their own roofs.
- The town's temple is lit by candles, with offerings by its walls, kneeling mats before the rail, name tags, and ash handprints by its door.
- A faction's stockade camp has a real campfire that burns who steps in it, canvas shelters over bedrolls, its prisoner's days scratched in the wall, and the banner, lights and belongings of whoever holds it.
- A faction's other camp is a checkpoint on a passage: spiked barricades by both doorways, a long shelter behind the fire, the watch's table, and its prisoner at the far end.
- The Free Company's cache rooms' crates and the outpost's cot and platform step stand clear of the walls' skirting; the outpost's cot and table are on legs.
- The plain chamber has one of four pasts on a level, never the same twice until all have come: left to the damp, a storeroom, a last stand behind toppled tables, or a wayside shrine.
- The cistern has a dripping bucket on a chain over its pool, a tide mark round its walls and someone at the bottom.
- The balcony room's lower floor is an old library, with wooden bookcases and a candlelit desk; it had no light.
- The small cell has one of four pasts too: a prison cell, a guards' room, somebody's hideout, or a cell with its way out walled up.
- A level's themes go by its depth (`*run-themes*`), wherever the town falls: crypt and temple first, the mine and ossuary from level 2, the wyrm from 3, and on level 4 the maw at three times the weight of crypt, mine, ossuary and wyrm, no longer alone.
- A sealed doorway the Maw has bitten has no pilaster across the hole (`pilaster_plug_` pieces, left out by `seal-connector`).
- The Arc Hierophant's arena is dressed as the hall of his blind order: copper wire down the pillars to the pools, stone faces with their eyes sewn shut, jars that still hold a little lightning, the crowns of those before him, and the needles that made them.
- The Storm Wraith's arena is dressed as a ruined shrine of the Bolt: prayer strips still streaming toward the black sun, a lightning strike burnt into the wall, a split bell, half-melted rods and the priests' wrappings with nobody in them.
- The Harpy Queen has an arena of her own, the Storm Wraith's floor over again (`arena-nest`), dressed as her nest: nests on the galleries, one with eggs, her hoard, suits of armour dropped from above, perches, droppings and feathers, and the black sun.
- The Halved Coin's counting-house no longer draws an ogre where its pillars, moved since, shut it in (`any-ogre`); every block passes the kit check with an ogre-only pool.
- The Archnecromancer's arena is dressed as a crypt its keeper lets nobody rest in: rows of graves, sealed and filled on one side and burst from inside on the other, name plates scraped bare, the dead's shoes, his own coffin and spades, the black sun, and green candles by each bier that burn on when his turn guts the torches.
- The High Acolyte's arena is dressed as the red robes' burning hall: people's shadows burnt into the walls, charred stakes, ash, penitents' grey robes, shackles, cold censers and stacked wood, none solid, and the black sun over its far end.
- The Black Knight's arena is dressed as the Deepwardens' last guard post, whose champion turned to the Maw: his tally of the watch turning into crowns of fangs, hung keys, the chained king's crown broken, a snapped chain, taken shields and helms, graves, a broken lantern, an open lock and his old cloak and helm, none solid, and the black sun over its far end. One vigil lantern still burns, and goes out as he casts off his shield (`set-prop-lit`).
- Props under a torch no longer shine orange: strong lamp light on them is softened (`*prop-lamp-softness*`).
- Monsters that turn slowly (bosses, ogres, knights) no longer glide backward: they come round before they set off (`walk-share`), and every walker's feet step as it turns on the spot (`shuffle-feet`).
- Walking monsters' legs keep to the ground they cover: each kind's `stride` is measured from its art, and a slow gait moves on with the raised leg instead of gliding evenly over a planted foot (`gait-offset`, `walk-frame`), and ogres stroll at 1.1 m/s, not 0.8.
- A new tall tapestry in the high quarter's pool, an assassin stepping out of a rift behind a king (`tall-rift`).
- The props' strip is laid out in rows (`:columns`, `tools/append_strip.py`, which adds new props and decals without touching the old frames): one row was at the widest a graphics card takes.
- Tall paved ledges (the high hall's dais, the vault's, the terrace's and the stepped gallery's tiers and the upper floors on them) end in a stone kerb, not in paving folded over their masonry (`kerbed-p`).
- The stairs in the flyers' arena stand half a metre in from its galleries' fronts: flush with them, three stones met the steps' in one flat face. Its lower torches hang 2 m over the galleries, where they stood on the gallery floor. Its four cover blocks are ashlar down to their plinths: a strip of red pillar brick showed under their paved tops. The gallery fronts are ashlar too, whole courses under a kerb, where the paving folded over the edge cut the wall's courses; a step's height is no longer taken from a box it meets only at a corner (`step-rise`).
- The floor pictures laid on a grid corner (the arena's old mosaic, the maw's and the wyrm's) keep the floor's own flags under them (`tools/shift_medallion.py`): the flags were cut in a 3 m square round the mosaic.
- The runner in the shrine of the three elements goes all the way from the door to the altar's dais: it stopped two metres short.
- The Halved Coin's four pillars stand a metre back from the sunken square: their carved bases hung over its corners, and its mosaic band is two tiles wide on every side (it was one on two of them).
- The plinth runs round a statue's plinth to the 45° wall it stands against (the Cinder Sun's and the Halved Coin's rooms): it ended raw at the corner, the short side bare.
- The Wyrm's grand stair stands in the water as one wall: no plinth along its landing (`landing-side-p`), which stopped half way along the stair's side, and its foot in the stair's stone rather than the floor's.
- The Crown of Fangs' hall has a beam (`hang`) under the walk over its east doorway's niche, so the string course runs on along it: it broke off at both corners.
- The Chained King's throne steps show their own fronts, with no plinth round them (`step-side-p`), and the platform's sides carry the steps' courses on (`landing-of` takes a platform a rise over the last step).
- The landing at the head of the tower's stair has its sides in the steps' courses, carried on (`landing-of`): it was a block of the wall's bigger stones, a seam down the stair's side. Its floor slab too, and the landing of the Wyrm's grand stair with the wall under it.
- A plinth ends flush at an outer corner with a stair or a drop round it (`plinth-ends-p`): it was wrapped 10 cm past the wall with nothing to meet, by the doorways of the Black Sun's gallery and the starbridge, and in the tower, the flyers' arena and the Wyrm's room.
- A string course runs on along a stair till its steps reach it (`flight-clip`): it stopped at the stair's foot, a scrap in mid-wall, in the Black Sun's pit, the shaft and `gallery-steps`.
- The ribs and pilasters the window spots had taken are back: a timber rib in the corridor, long corridor, narrowing and cell, the crypt's four stone ribs and twelve pilasters, the chamber's two and the forge's four (`dress-plan` counts a window spot as wall, `standing-spots`, and lets a rib rest over one).
- The maw's ribs and their corbels have plain dressed undersides, not slices of the ceiling's flags, which hid them against the roof (`rib_` pieces, a theme's `"rib"` material).
- A cornice runs on over open water (`dress-plan`'s `over-water-p`): a canal's stopped on the lintel at each bank, and the pool's columns had none. The maw's plinths and plain cornices (`stone`, now `maw-stone`) have plain dressed tops and undersides, not slices of the flags.
- The maw's treads and kerbs are whole stones from end to end (`fitted-course`): their courses started anywhere in the texture, so a kerb's corner cut a stone or left a sliver after a joint.
- The coping round water (the pool, cistern, shaft and canals) is kerbstones: its slabs fold over the edge and down the floor's front (`*kerb-out*`, `*kerb-down*`), where a 6 cm skin lay over a front with the floor's joints.
- The starbridge's cornice runs only under its roof (`dress cornice ... roof`): under the landing's slab it was two stumps ending in mid-wall.
- Floors run over their edges: a ledge's, dais's, step's or shore's front shows its top's texture carried on down half a metre, so the joints meet, in every theme and material (`*edged-floors*`, `edge-along`, a third `fit_walls` mode in the greybox shader). A stair's treads run down their risers too (`step-rise`), and the maw's fold their course over (`tread-courses`); its metre-deep steps are courses again, not floor flags. A flight's sides are laid in courses a riser tall, each step the end of one (`stair-sides`, `*course-joints*`). `show-block`'s open doorways leave the window spots shut, as a level does.
- An upper storey's string course runs all round a hall open past it (`dress-plan`'s `aloft-p`): in the terrace and the gallery steps the one at 9.5 m stopped in mid-wall where the upper floor did, and over the terrace's stair head left two half-metre stubs.
- A string course may lie exactly on a flight's headroom line (`*stair-trim-headroom*` over its top), being drawn only: at 2 m over the gallery steps' 2.5 m flight it was left out by a hair, a 6 m gap along the west wall. The solid cornice keeps its margin.
- The gallery chasm's lava is broken off at 45° (`(` and `)` shores, 3.5 to 5 m across), not a rectangle. Trim runs over a pit's or lava's diagonal shore as over the sunk cell (`shore-faces`, `low-box-top`; `diagonal-cut` decides a pair's solid half for both), and the plinth runs on over every sunk cell standing on its floor (`sunk-floor-depth`): it stopped at the lava, the arenas' grooves and pools, the Cinder Sun's trench, and the Wyrm's flooded hall had none.
- A fitted cornice wrapped round a pilaster is carved whole on every face: its strip ran from where the other piece of the corner's face lay flush (`cornice-fits` tested inside the front, where the outer corner's other piece reaches), cutting a 0.3 m sliver of the next crown onto each corner; an end lying in the plane of another cornice's carved face is neither skinned in stone (`cornice-ends`) nor drawn (`flush-cornice-ends`, `batch-piece`'s `:hide`, `hide-faces`), where the two fought. `(show-block NAME THEME T)` leaves its doorways open.
- The plinth runs on along a parapet's foot on its side over a drop (`dress-plan`), from the end it wraps round: it stopped at the corner (the galleried hall's galleries, the Black Sun's pit gallery, the Chained King's and the Crown's high walks).
- A string course runs on along a thick floor's front, a hang going on behind its face (`dress-plan`; not a doorway's lintel), and along a pillar's face between two stretches of such a front: in the galleried hall it turns from the walls onto the thick galleries' fronts, past their pillars, and along the bridge's sides, one line round the room; no cornice runs under the galleries.
- The galleried hall's galleries are a metre thick (`hang 4 wall` under them), their undersides level with the maw's string course's foot, so the course meets the galleries' fronts flush instead of hanging below a thin slab's edge.
- A string course runs only along a wall that goes on up at least a metre past it (`dress-plan`): on the galleried hall's pillars, ending under the gallery, it was a scrap of carving with nothing beside it. Full-height pillars (the high hall's) and pilasters keep their ring.
- `dress cornice MATERIAL [HEIGHT DEPTH] roof` puts a cornice only under the block's roof; the tall blocks with a string course (the galleries, high hall, terrace, vault, galleried hall, the arenas, the gods' rooms, the town) have it, so no cornice runs under a gallery's or walkway's slab, where cornices of other heights met it stepped. The shaft keeps its walkway cornice, level with its string course.
- A carved cornice's end is skinned in plain stone wherever any of its face shows (`cornice-ends`, tested at several heights and depths), not only in the open: where cornices of different heights meet (a gallery's, a bridge's, a room's), the part of an end the other left showing was a slice of the carving.
- The maw makes a tall room's 0.6 m cornices (under its roof and its galleries) its full metre too, as its 0.5 m ones (`taller-cornice-piece`): left at 0.6 they showed the metre-tall crown strip cut short.
- The shaft's string course and its cornices under the walkways and roof are one trim, 0.5 m tall and 0.3 deep at the same height: at different heights and sizes they met stepped at every corner, and the maw made the course its tall cornice and left the cornice as it was. A fitted strip (the maw's crowns) is laid up from its own foot (`fit-along`, `*fit-foot-scale*`), not from the world's whole metres: a 1 m cornice from 8.5 m cut every crown in two.
- A theme may give landings and floors paved in a stair's material their own (`"stair-floor"` in `*themes*`, `piece-material`: a stair piece deeper than `*tread-most*` both ways); the maw's is its floor, since its treads' courses laid flat read as a wall on the floor (the crypt's aisle).
- A prop keeps clear of plinths and the other drawn-only trim too (`clear-of-walls`, gore.lisp's `*debris-solids*`), and one squeezed between two things (a barrel between a wall and a crate stood in the plinth) moves to the nearest spot within `*prop-search*` (1.5 m) on its floor that has room, in a clear line from its own.
- A banner or tapestry on a square wall slides along it, up to `*banner-slide*` (0.5 m), to hang wholly on it (`decal-fits-p`): hung in a cell beside a corner (the outpost's Free Company banner), its rod ran into the other wall. Statues, reliefs and the gods' hangings stay where their rooms put them, and one that fits nowhere stays as it was.
- The chapel's, the outpost's and the town's doorway lintels are `hang`s, not boxes, so the plinth runs on through their doorways: it wrapped round the jambs and stopped a hand's width into the reveal.
- The maw theme covers what was left of the dungeon's own: ashlar facades and the chapel's rock-cut nave in its wall (its underside the ceilings' dark stone: a lintel over a brazier shone), the crypt's sarcophagi and the high quarter's carved pillar bases and capitals recoloured with their carving (`tools/make_maw_carvings.py`; their tops, and the crown cornice's underside, plain dressed stone in the same grey: flags and wall blocks were cut anyhow on strips that narrow), the hall's medallion over its flags (`maw-medallion`, `-corner`), the shrine's false door on its wall (`relief-door-maw`). `show-block` takes a theme, to see one on a block its level doesn't have.
- The maw's stairs have treads of their own (`maw-stair`, `maw-tread`, `tools/make_maw_tread.py`): the wall take's courses, one a step, laid across each step's own box from its front edge to its back (`tread-along`, `*tread-textures*`; the vertex's `uv` attribute, as fitted cornices), so a joint runs along every step's edges whatever its depth; landings show the courses staggered. On the floor's metre flags a flight read as one slope.
- The maw theme, the boss level's (`:themes ((:maw 1))` on run level 4): walls whose joints run with old blood, bloodied flags and gutters, dark stone for ceilings, stairs, daises and pillars, no reliefs; crown sconces (`crown-sconce`, `*torch-looks*` `:crown`); a 1 m cornice of crowns of fangs under glowing runes; the Maw's bites, holes through the wall into a void with stones drifting off its far face and red motes drawn in (`maw-bite-pool`, decals.lisp), in 20% of its theme spots, keeping under the cornice (`wall-headroom`); and 60% of its sealed doors and narrow doorways eaten, one bite over a 0.75 m sill (`eat-doorway`, from `seal-connector`). Textures `maw-wall`, `maw-pillar`, `maw-floor`, `maw-floor-dark`, `maw-gutter`, `maw-frieze`.
- Fitted textures (`*fitted-textures*`, greybox.lisp): a cornice piece drawn in one carries its place along itself as a `uv` vertex attribute (`fit-along`), stretched to whole motifs over the stretch of its front that shows (`cornice-fits`), along 45° walls too, where a chain of wedges is one stretch; so the maw's crowns are whole on every face and break at the corners. A cornice's free-end skins (`cornice-ends`) no longer go on the wedges along a 45° wall (they drew a staircase of thin slabs).
- The cornice runs along the walls beside a flight of stairs where it clears the top tread by `*stair-trim-headroom*` (2 m): it stopped over every flight, leaving only the corners' returns (the tower, shaft, terrace, vault, gallery steps, starbridge, aerie, Black Sun's pit).
- A `relief` wall that rolls plain takes its theme's wall: it was plain wall-stone in every theme.
- The apse hall's, the octagonal chamber's and the tame gods' shrine's 45° walls run straight into the walls they meet (they stopped half a metre short, leaving a square notch), found by scanning every blueprint for such ends; the caves' are rock and left ragged.
- Every god's room on a run's first level (`*pantheon-depth*`), spread through it, the level tried again on the next seed when one is missing (`pantheon-missing`); later levels but the settlement's roll for one each as before. The town leaves a `door shrine` doorway off each quarter (a new connector kind, `shrine`, which meets a door), and `attach-shrines` hangs its faction's tame god's room there before the level grows (`*town-shrines*`: the temple's Cinder Sun, the yard's Chained King, the market's Halved Coin), its other doorways shut, no monsters, counted as its quarter's zone. The gods' rooms take no theme.
- The gods' fire burns: `tools/animate_fire.py` appends frames in which a prop's painted fire alone gutters and shimmers (the serpent brazier, the crown stand, the censer, the vigil lantern, the lamp stand, the offering stand). The props' strip must stay under 16384 px. The prop shader clamps its frame: `mod` by a count that isn't a power of two showed the next prop's first frame.
- Themes (`*themes*`, blocks.lisp): a generated level's wings drawn in the crypt (as built), a temple, a mine, an ossuary or the Wyrm's, by remapping materials as blocks are placed (`piece-material`, after the block's look). Carried through doorways (`connector-theme`); a room off a corridor starts another theme 15% of the time, a themed block off a cave 30%, rolled from where it stands (`next-theme`), so layouts don't change. `*unthemed-tags*` keep their own. Each run level's `:themes` (`*level-themes*`, saved with the generator's settings). Theme spots in every built block's bays of plain wall (`theme-spots`, `theme_<n>` empties) take a theme's decals and props (`*theme-decals*`, `*theme-props*`: the ossuary's burial niches, a new decal set, and bones; the Wyrm's wrung holes). A grey sill across a doorway where two themes meet (`frame-theme-seams`). Textures: `rockcut`, `ossuary-floor`, `bone-band`, `wyrm-wall`, `wyrm-pillar`, `wyrm-floor`, `wyrm-floor-dark`, `wyrm-band`, `wyrm-frieze`, `wyrm-spiral` (and `-corner`), `relief-eye-wyrm`; the chamber's middle floor is the new `spiral` material, plain flags unthemed.
- The Wyrm's theme: torches with a look (`*torch-looks*`, a torch's `hue`), its serpent sconces green (`*theme-torches*`; `tools/overlay_strip.py --at --behind`); its frieze looped round a room's inside corners (`*looped-textures*`, the greybox shader's `loop_walls`), painted over `tools/draw_frieze_template.py`'s template; its cornices 1 m tall (`*cornice-heights*`) with free ends skinned in plain stone (`*cornice-ends*`); its relief walls' eye glowing (`*ember-textures*`); wrung holes in its walls drawn by a shader of their own (`wyrm-hole-pool`, decals.lisp). An infernal theme was made first and taken out.
- An opened window's wall is each block's own wall on its half of the thickness (`window-wall`): it was always plain wall, wrong in any theme.
- The plinth wraps round a pilaster's foot and a doorway's jambs (`*pilaster-base-rise*`): the pilaster and the jamb came down in front of it to the floor. Blood on a wall stands off it past the decals (`*wall-splat-lift*`). The forge room's lava under stone hoods, kerbed in slabs, its bridge between parapets, with braziers, pilasters, crates and rubble.
- A level with a starbridge no longer runs out of spots for its gold: the health and mana pickups (`scatter-pickups`) counted the island's two treasure spots as free, so the spots they kept back for gold and dust were two fewer. Over run seeds 1 to 30 no level is short now.

- A deep cavern (`deep-cavern`, 4 × 4 cells, three storeys, 14 m), drawn by `tools/cave_plans.py` with an outline per storey, so the rock bulges and steps back with height: a lava pool on the floor, a shelf at 5 m with its own pool and a doorway, a stair across the open drop to a perch at 10 m with another, an octagonal column, rock hanging over the drop, glowing crystals; casters on the shelf and perch. The cave tool's `open_rock` turns an upper storey's 45° rock beside the drop into rock with no floor under its open half. Weight 1, tagged `cave`.

- A vertical shaft (`shaft`, 3 × 3 cells, four storeys, 19 m): deep water at the bottom, a ledge all round at 5 m, flights up the west and east walls to walkways at 10 and 15 m, doorways at all three heights; fire bowls over the open middle, braziers on the ledge, damp and moss. A fall anywhere lands in the water. Weight 1, any level.

- A galleried hall (`galleried-hall`, 4 × 4 cells, two storeys): a 9 m nave with a gallery along each long wall on pillars, parapets capped in slabs, a bridge across joining the galleries and two upper doorways, a stair up the nave to it, fire bowls over the band and braziers on the galleries; casters on the galleries, half the time a flyer in the nave. Weight 1, any level.
- `tools/levelcheck --kit --strict` no longer fails at random: blocks whose `spawn any` could draw an ogre that then couldn't walk to their doorways (the cave scatter and doorway lips narrow the grotto, frozen spring and lava spring; the cross chamber's arms and two pantheon rooms are tight too) spawn `any-ogre` there, or `any-rime-hag|ogre`: `grotto`, `frozen-spring`, `lava-spring` (and their mirrors), `chamber-cross`, `pantheon-black-sun`, `pantheon-coin`'s east spawn. Found by checking the kit with `*spawn-pool*` only ogres, which now passes.

- The shrine of the Brazier, the Star and the Bolt, `pantheon-elements`: an octagon, the three gods as one statue carved from one block, each god's light at its feet, their shared altar carved round with flame, star and bolt in bare stone (`altar-elements`; `tools/strip_paint.py` takes the paint off a carved strip), the gods' own banners on the 45° walls (`banner god-flame|god-bolt|god-triad`), doorways on three faces.
- The Halved Coin's counting-house, `pantheon-coin`: the Free Company's god as a bronze statue halved into merchant and mercenary holding a coin cut in two, brass lamp stands (`lamp-stand` prop), a porphyry altar carved with the halved shield and coin (`altar-coin`), a sunken square floored with a mosaic of the coin (`floor-coin`) ringed by carved pillars, the Company's goods and banners. `show-block` places its block on the 4 m grid, as a generated level does, so floor pictures show whole.
- The Cinder Sun's apse and the Coin's statue wall: their 45° walls run straight into the side walls (they stopped half a metre short, leaving a square notch), the statues' plinths half a metre wider each side.
- The Black Sun's offering pit, `pantheon-black-sun`: a gallery over a pit 5 m deep, stairs down its side walls, the god's statue (the black sun over the Maw's jaws) rising 7 m from the pit floor, the cult's altar between offering stands of obsidian and crimson candles (`sun-stand` prop), and two new tall tapestries facing over the pit, the offering and the schism (`tall-offering`, `tall-schism`), which the high quarter's tall walls roll too. `tools/fade_cloth.py` fades a freshly dyed tapestry to the old ones' wear.
- The Wyrm's descent, `pantheon-wyrm`: a grand stair from a doorway a storey up down through open space into a flooded hall, the Wyrm's statue coiled at the bottom with pilgrims walking down a helix stair round it, an unpainted slate altar (`altar-wyrm`) between bronze serpent braziers burning venom green (`serpent-brazier` prop), two new tall tapestries (`tall-shadow`, `tall-tarry`, in the high quarter's pool too), and a new relief, the Wyrm's eye in its coils (`relief-eye`), at the end of each aisle and in the roll for `relief` walls (the chamber's, the treasury's).
- The Crown of Fangs' hall, `pantheon-crown`: the crowned champion's statue, a basalt altar carved with the crown of fangs over the Maw (`altar-crown`), crowns of fangs burning on iron stands (`crown-stand` prop), and the seven power windows of the augury shrines down its side walls, lit from sealed galleries. All seven gods of the pantheon document now have a room.

- The Chained King's vigil hall, `pantheon-chained-king`: the god seated on his throne of skulls (statue), chained, on a platform up steps, the Wardens' vigil lanterns (a new `lantern` prop, cold blue light) beside him, false doors either side, the altar of vigil (`altar-chained-king`) at the foot of the steps, the Wardens' lancets lit from sealed galleries, an unreached high walk, blue cressets.

- The pantheon's rooms begin (src/pantheon.lisp): the Cinder Sun's sanctum, `pantheon-cinder-sun`, two storeys, the god's 6.5 m statue in an apse (a new flat statue sprite, `banner statue-<god>`), its carved altar (`altar-cinder-sun`), two bronze censers (a new prop), a trench of lava with a bridge, carved pillars, orange cressets. A set piece: 40% of a run's levels but the settlement's, each god once a run, rolled from the run's seed apart from the generator. `(show-block NAME)` builds one block alone as the level, doorways sealed, to walk it. A cresset may name its fire (`cresset 1.4 0 2-fire`). Dressing: the string course and cornice run on along a wall over a pit, lava or a ford beside it (`low-box-top`, `*sunk-trim-clear*`), so the pyre, sanctum and shallows arenas and the lava gallery gain trim there; on a 45° wall the string course follows the storey line up an open storey, and no false cornice runs under a 45° wall that goes on up.

- Three rooms that aren't rectangles, drawn with 45° walls: `chamber-octagon` (the chamber with its corners cut, a brazier on a dais), `chamber-cross` (four arms off a crossing, solid corner blocks) and `apse-hall` (a half-octagon apse round an altar on a dais, a cult priest, braziers at its mouth, benches). About one each every five levels.

- The starbridge comes only from level 3 of a run on (`*starbridge-min-depth*`): about one run in three has one.

- A storm lancet, stained glass of a forked gold bolt out of a violet storm cloud (`lancet-storm`, made from the flame and frost lancets as references). The chapel and the treasury each have two looks that show it in the flame lancet's place or in the frost's, a third of the time each: a block look's pair may now name a glass design as well as a material (`look-design`, blocks.lisp). `tools/levelcheck --json` counts the level's windows by design (`window_designs`).

- Windows between blocks (src/windows.lisp): a blueprint's `door window` is a window spot, a doorway kind with a 1.2 m sill that never grows the level and opens only where two blocks' spots meet face to face, as a portal; filled with iron bars (drawn only, too low an opening for any creature), a pane of quarry glass or a slit, rolled from where it is. Spots on the plain outer walls of the built rooms and corridors; about one window every two levels. Opening one takes down decals and banners over it; windows stay out of the walking checks.

- The starbridge's island holds two found items, never plain, every time: a blueprint's `pickup treasure`, filled last by `place-treasure` (loot.lisp) and left out of every other placement (`free-pickup-spots`, which counted them and so shrank gold's and dust's piles until they ran out of spots). Half the time a caster (acolyte, rime hag or arc votary) stands on the island (`on-island-p` keeps it out of the stranded count). The walkway has more pickup spots, and the landing a reward spot. The settlement's level never has a starbridge.

- The starbridge, a jumping puzzle room (src/phantoms.lisp, `data/blueprints/starbridge.txt`): invisible platforms over deep water (a blueprint's `phantom Y0 Y1 [false]`, hidden solids), outlined by twinkling pink and blue stars and shown only while stood on, as half see-through stone (a pink and blue glow was tried first), rising round the room to a floating island with a reward; false clusters of stars with nothing under them; a flyer and sometimes imps. Jump links in the nav grid (`build-jump-links`, `*nav-jump-links*`) let `nav-reached` follow the player's jumps, so the level checks see the island. A set piece on a quarter of a run's levels (`:starbridge-chance`, rolled from the level's seed apart from the generator).

- `tools/imp_surround.sh` measures again: since the debug level started with flasks and scrolls, imps stole one in the first trials and kept away as thieves, so three of its four configurations recorded no contact. Theft is off while it runs, and each trial clears what an imp carries.

- Melee monsters strike a player standing on something they can't climb (a sarcophagus, an arena's corner block, a shelf): an attack spot may be on the floor below, as long as the player's feet are under the monster's head (`open-spot-p`'s BELOW, `*raised-target-margin*`), a hunter with no path to the player walks to such a spot, and the blow's clear line runs just over the player's feet (`blow-clear-p`). Before, a knight or skeleton stood 6 m off, idle, while the player struck from a 0.8 m block.

- The blocks with no trim dressed by rule (`dress` lines): the arenas but the rock and ice ones and the town a plinth, a string course at 4.5 m and a heavy cornice; the forge, the altar's sanctum, the augury gallery, the balcony and the tower a plinth and a carved cornice; the cistern as the pool; the vestry, the narrow passages and the stair as the corridors. The augury gallery's spawn between its fire pits and altar never makes an ogre (`any-ogre|rime-hag`): it had no way out from there, so `check-kit` failed whenever one was rolled. Trim painted into the wall texture was tried and turned down.

- The Rift Lord's arena (the plain `arena`) has the maw medallion in its plaza's middle, always: `floor-medallion-corner`, the hall's texture moved 2 m both ways, since an even-sized block's middle is a corner of the 4 m grid.

- Half the halls have an old worn mosaic of the maw in the middle of their nave (`floor-medallion`, surface `medallion`): a 4 m flagstone texture with the medallion in its middle, on the nave's middle cells, which fall on a 4 m tile of the world's grid; the hall's looks give it apart from their marble.

- The high quarter's terraces and the wall under its upper floors (vault, terrace, gallery steps) are the room's wall stone and flagstones (`floor`), not plain dressed stone, which read as cracked plaster over a whole wall and floor.

- A column's capital stands over two plain steps back to the shaft (`*column-cap-steps*`): seen from the floor it was one flat underside, its carving barely showing.

- Free-standing pillars get a base and a capital (`dress columns`, `dress-columns`, `pillar-regions`): a solid 0.75 m base on the floor and a 0.75 m capital under the cornice, each 0.25 m wider every way. The vault and the high hall have them, plain or, by the block's look, carved (two bases, horned skulls or crossed bones and a manacle, and two capitals, demon heads or gargoyles holding up the roof: four new textures of 0.5 m panels).

- A cresset may be left out (`cresset Y SKIP ...`; 35% in the high blocks), its corbel with it: the corbel's pieces carry its index (`deco_[chamfer_]cresset<i>_`) and an empty at its bowl its skip, so one roll decides both.

- A cresset's bowl stands on its slab: props are moved clear of the walls by their picture's half-width, which pushed the bowls 0.63 m out, past the 0.6 m slab, so the foot hung in the air. A prop kind with `:placed` stands where it is put; the bowl is 0.5 m out on a slab 0.85 m deep.

- A cresset's flame rises from inside its bowl: `tools/assemble_props.py --flame-behind` lays a flame behind its picture, sunk half as deep, so the rim and coals hide its foot (it was drawn over the rim). The flame is a little smaller (1.45 times the brazier's) and the cressets over an upper floor stand 1.9 m up, so the fire, now 2.0 m tall, stays under the roof.

- A cresset over an upper floor stands 2.0 m up on its slab alone (`cresset ... flat`): at 2.6 m its fire burnt through a 4 m storey's roof. A cresset whose fire would reach its ceiling (`*cresset-tall*`) now stops the blueprint building.

- The band and the cornice run on along a 45° wall as the plinth does: the high quarter's gallery corner had its band stopping at both ends of its diagonal whenever no tapestry or relief hung there (the band is a gap piece by a tall hanging, put back where none hangs), and the augury sanctum's 45° head gets its cornice.

- The high quarter's upper halves lit by cressets in place of their upper torches: a blueprint's `cresset Y [DESIGN] [MATERIAL]` builds a corbel (drawn only, a 45° underside) on a border wall and stands an iron fire bowl on its edge, its fire rolled per cresset (orange, green or blue: lamp, embers and coals in that colour). A blueprint's prop may name a choice (`prop a|b|c`); props with `:fire` take a `:light` colour and `:embers` ramp; `tools/assemble_props.py --flame-on NAME[@FRAC][:STRIP][*SCALE]` gives a prop a flame strip and size of its own; the props' strip index is read again with each scene. Hanging chandeliers and lanterns were tried first and dropped: seen from under them they are flat cards.

- A room never shows the same tapestry or relief twice: a banner's choice passes over what its block has hung already (`*room-hangings*`).

- Two more colossal reliefs for the high walls' pool, a horned king on a throne of skulls and a winged wyrm coiled up a column (darkened as the colossus is); a banner's choice is rolled by a full hash of where it hangs, since POINT-ROLL and CELL-HASH gave two vaults' walls the same pair.

- The colossus relief darkened and greyed to sit in the wall: as a sprite it is lit whatever the light's angle, and stood out brighter than the wall round it.

- A blueprint's banner may name a choice (`banner tall-maw|tall-giant|relief-colossus 8.2 25`), one rolled from where it hangs (`banner-choice`), so the high quarter's walls each get one of the three tall tapestries or the relief, a quarter of the time none; where none hangs the band it would have broken is put back (`deco_bandgap_` pieces, `*band-gap-reach*`, blocks.lisp).

- The high quarter's walls: three tall tapestries (the descent into the Maw, a giant with a maul, the high halls being built; 3.4 × 6.5 m, from 8.2 m nearly to the floor) in the vault, the terrace, the tall hall and on the gallery corner's 45° wall (`add-banner` finds a 45° wall, `diagonal-wall-near`), a torch or two given up for them; a colossal carved relief (a hooded colossus over the Maw, 3.7 × 5.6 m) on the tall hall's west wall; the band breaks behind every tall hanging or relief (`tall-hanging-p`, `cut-runs`).

- The high quarter is dressed: a plinth, a carved band at the storey line (`dress band MATERIAL [Y HEIGHT DEPTH]`, new) splitting the 9 m walls, and a heavier cornice under the high roof. Dressing now reaches up through the storeys over a room open to the roof (`cell-covers-up`, and `cell-ceiling` through an open storey).

- The frozen river's blocks have the lava river's jagged 45° shores (river, bend and its 45° corner, narrows, slide, spring, sink), and those with snow banks the ice caves' scatter; hanging ice in a plan no longer overwrites a shore's diagonal (the frozen cavern had one).

- The frozen ford has jagged 45° shores, the ice biting into both banks either side of its causeway as the lava ford's does, and the ice caves' scatter on its snow: ice, frozen remains, glowing crystals, icicles and frost.

- The cornice runs on over a dais, an altar or a sarcophagus standing against a wall (`low-box-top`), where it broke off; the treasury's wall behind its altar is a `relief` wall, a skull or mural now and then.

- The treasury is dressed: a plinth and carved cornice in both rooms, an inlaid mosaic runner up the hall to the altar, candles at the dais's ends, tapestries in the antechamber, an urn, an amphora and a crate, plaques and a crack.

- The pool (cistern room) is dressed: four columns standing in the water to the roof, pilasters in line with them, a plinth, a carved cornice, coping round the water, and urns, an amphora, a crate, bones, skulls, seeps, moss, a crack and a chain.

- A rib may spring from corbels cut at 45° (`dress ribs MATERIAL HEIGHT SPAN CORBEL`), as the canals' arches now do; a blueprint's `torch Y SKIP` is left out SKIP percent of the time on a generated level, rolled from where it stands, and all but one of each canal block's torches are, half the time.

- A blueprint's `dress coping MATERIAL [HEIGHT DEPTH]` lays a strip of slabs, drawn only, along every edge of floor over an open channel, half a metre wide whichever way the edge runs: the canals' coping was floor cells, a metre wide along the rows.

- Dressing runs on through a doorway wall to wall (a canal's, a corridor's) to the block's edge, along the side walls only, so two blocks' plinths and cornices meet; the canals' coping runs through their doorway rows too.

- The canals are dressed: a stone arch over the water on a pilaster each side (ribs may now span an open channel), a plinth and cornice, a coping of grey slabs along each bank's edge, chains, seeps and moss on the walls, and sacks, bones, barrels and crates where the banks are wide enough.

- The river bend's inner bank ends in a 45° rock corner, 2 m across, rather than a square one.

- No water drips from the stalactites of a block with lava (the lava caves and rivers): they still hang there, dry.
- Fix: lava under a 45-degree shore's floor half lost its whole surface, a hole down to the pit floor, since a liquid with a solid just over its middle was taken for one flooded to its ceiling (`add-liquid`). Only a solid starting at its top counts now: five lava boxes on one level got theirs back.
- The ice hall is dressed: a plinth and carved cornice, tapestries, glowing ice crystals in two corners, icicles hanging over the ice, frozen remains on it, frost and cracks on the walls. A blueprint's `prop` of a hanging kind (an icicle) now hangs from the ceiling.
- A sealed lava or frozen river doorway ends in teeth of rock across the river instead of the lava running flat into the wall: its plug brings a slab and 45-degree wedges (`wedge_<n>_plug_`, `river-plug-teeth`). The jagged river plans keep the row by each river doorway plain, so every one gets all three teeth.
- The lava rivers' shores are jagged: the river, ford, bend, narrows, spring and sink wander in 45-degree teeth between their doorways (`tools/cave_plans.py`), and the stream's rock walls step in and out. Narrower banks strand a few more ogres (24 against 17 over run seeds 1 to 10).
- The chapel's and treasury's altar stones are teal marble and the treasury's plinth stair stone, not the pale dressed stone that read as plaster.
- The Deepwardens' pedestals stand on a stair-stone step and are topped with its grey slabs, and the Ashen Temple's are topped with red-brown block: the pale dressed stone read as plaster.
- The Free Company's cache pedestal is carved oak like the others' carved stone: its shield and coin were painted red and gold.

- `*save-version*` is 7: the changed and new blocks lay every level out anew (0 of 40 levels matched 0.2.1's), so a 0.2.x run would only be refused as changed once picked. Now Load game greys it out from the start.

- The apse hall's dais runs on to its 45° walls: it stopped at the half-metre squares the walls cut through, a notch of bare floor in each. A blueprint's 45° wall may hold a low box in its open half (`diagonal / wall, box 0 0.4 dais`) and keep its cornice and band (`*diagonal-trim-box*`).

- Every faction's cache room is dressed, and each cache stands on a carved pedestal of its faction's (new strip textures `pedestal-warden`, `pedestal-ash`, `pedestal-company`, on a 0.3 m step so the room's plinth trim doesn't wrap the pedestal's foot). The Temple's and the Company's rooms: plinth and frieze cornice, their banners (`banner temple`, `banner market`), a runner, urns and amphorae or barrels, crates and sacks, bones and decals.

- The Deepwardens' cache rooms are dressed: plinth and frieze cornice, their banners by the doorway (`banner yard`), a mosaic runner, a step round the plinth (the first room), barrels, crates, sacks, skulls and wall decals.

- The reliquary is dressed: plinth and frieze cornice, a mosaic runner to the screen, skulls by its gaps, urns, amphorae, two tapestries, wall decals, and urns and bones in the sanctum.

- The augury nave is dressed: plinth and frieze cornice; in the narthex two tapestries by the passage, an urn, an amphora, skulls, bones and wall decals; in the nave a black marble aisle and a ring round the dais, skulls, bones, an urn and an amphora by the altar, shackles and a handprint.

- No torch by lava: lava lights its room, and torches over it burnt the room out. Torches taken out of `lava-lake`, `cave` (its north one, by the pool), `forge`, `gallery-chasm`'s lower storey, `ice-bridge`, both camps, both Ashen Temple cache rooms (their sealed niches' stay) and `arena-hearth`'s lower storey (`tools/cave_plans.py` for the caves). `check-kit` now reports a torch with a clear line to its block's lava within `*torch-lava-reach*` (4.5 m).

- Candles within `*candle-merge*` (2.5 m) share one lamp, set between them: the two candle clusters on an augury altar's ends, with the fire pits, burnt out the narrow gallery.

- Candles replace torches one for one (two in the shrine, two in the crypt, one in the vestry), each a little dimmer and reaching further (1.5 against 1.7, 7 m against 6.5), and the augury sanctum's dais-corner candles are gone (four candle lamps there were too bright). A prop standing on a box is kept wholly on its top (`keep-on-top`): candles in a dais's or altar's end cell hung over the edge.

- Candles give light: a prop kind's `:light` (colour and reach) is a low flickering lamp (`*candle-flicker*`), and its brightest texels glow unlit. The shrine, the crypt and the vestry are lit by candles in place of their torches (on the dais, the corner sarcophagi and the benches, never left out). The shrine is dressed: plinth, frieze cornice, a mosaic runner, urn and amphora, two tapestries, wall decals, and candles, skulls and bones before its false door.

- The augury shrines' altar is the cult's: a new strip texture (`cult-altar`, fanged horned skulls under a bloodied black slab, black marble on top) on a 2 m altar with candles on its ends, in all three shrines (the gallery's altar on a step, to keep its reward in reach). The sanctum is dressed: plinth, frieze cornice, a black marble ring round the dais, candles, skulls, bones, an urn, two tapestries and wall decals. `make_texture.py --lift` now works for strips.

- The camps (`camp-stockade`, `camp-post`) are dressed: plinth, barrels, sacks, bones, rubble, candles by the captive, shackles on the stockade's back wall and wall decals.

- A depth pre-pass for the level: the world pass draws the level's batches depth-only first (the greybox shader returning at once under `depth_only`), then the frame as ever, so each pixel of the level is lit once. Measured over 56 views of run seed 11, the level was shaded 1.65 times a pixel on average (2.2 in the rock caves, up to 2.9); the pre-pass saves 0.6 to 1.0 ms of a 1.7 to 3.9 ms GPU frame, and 60 views look the same with it on or off.

- The lamp gathering (and the sight test hit-stop asks) worked out the view's tangent from the double-float PI, and the double result was boxed: 32 bytes a frame. Now in single floats, it allocates nothing.

- Portal culling for lamps: only lamps that light a room the camera could see through doorways in view are sent (`*portal-culling*`, `see-rooms`, `lamp-seen-p`, lights.lisp). Lamps on another storey behind floors were sent whenever their light pointed into the view: in the chapel one view sent 31 lamps, 25 of them a storey up, and the GPU took 8.7 ms a frame; now 6 lamps and 2.6 ms. 60 views on run seed 11 look the same either way; it adds about 4 µs a frame and allocates nothing.

- Debris meets what is drawn only: blood drops, gibs, shards, sparks and grit strike plinths, cave lips and other `deco` pieces (`*debris-solids*`, `debris-solid-at`), which walking and the nav grid still ignore. An urn broken by a wall left its shards half inside the plinth.

- A prop on the floor steps out from any solid it stands closer to than half its picture's width (the props strip's index now records it) and 0.12 m, 45° walls and its own kind's solid ones (urns, crates) too: in a wall's half-metre cell an urn stood in the plinth and, seen aslant, in the wall.

- A dressed room's plinth runs on along its 45° walls (the chapel's nave). The chapel's braziers stand inside its dais instead of over its edge, and the two torches behind the dais are gone, the braziers lighting it.

- Every level built since launch stayed in memory: emptying `*creatures*` and the other level vectors only lowered their fill pointers, and the old creatures in the slots given up held their scenes; `*letter-factions*` held old letters. `shrink-vector` clears what it gives up, and the letters' table is weak. A long session had 27 scenes and a 1 GB heap, and a level change's full GC took 7.6 s; now the heap stays near 300 MB over many levels. Level sweeps run about five times as fast.

- The chapel is dressed. Its front room: plinth, braziers and candles at the facade, urns, an amphora, bones, rubble, a tapestry and wall decals. Its nave: braziers and candles on the dais, two tapestries, urns, bones, rubble, moss, lichen and a seep.

- The prisons (`prison-pit`, `prison-cells`) are dressed: plinth, pilasters and ribs, shackles by the captive, bones, skulls, straw, candles and wall decals.

- White and black marble (`marble-white`, `marble-black`), the green marble baked anew, and a blueprint `look` header: a block rolls one of its looks or none as it is placed. About half the halls now have white marble pillars and pilasters with black marble trim.

- The ice caves' snowy rooms (grotto, lake, cavern, frost shrine) get a scatter of their own (`scatter ice`): ice shards and chunks, frosted stones, frozen skulls, ribs and a lost helmet and shield, glowing ice crystals (most of their torches become these) with glitter drifting down over them, icicles, and hoarfrost, a frozen seep, cracks and a skull and hand frozen in the walls. A scatter set may name the floors it takes (the ice set only snow). Torches become the glowing clumps of the block's scatter set (read from the block), and no floor prop stands within 0.7 m of one. Over run seeds 1 to 30, 77.7 props a level.

- A decal lies wholly on its wall: it slides along it up to 0.6 m to fit, solid behind it and nothing in front out to its edges, or is left out (a scorch hung past a pillar's corner into the air). Over run seeds 1 to 30, 23.5 decals a level against 25.2.

- Two cave lips joined in one doorway agree: each piece's depth is rolled from its world position as the block is placed (`sized-lip-piece`), not in its blueprint, so the join no longer shows as a step down the doorway's side. The corners lost their jitter for the same reason.

- Cave doorway lips are flush with the wall's inner face and overlap at a join and between their own pieces, and their depths come in three steps: set back 2 cm, butted edge to edge and a centimetre or two apart, they showed hairline seams.

- The ice caves, ice gates and frozen rivers get the caves' doorway lips (`lips`), in ice-rock, their top corners cut at 45°.

- Caves, the rest of the list: stalactites, a drip of rock and trailing roots hang from cave roofs
  (props that hang, `:hangs`, stored upside down, `assemble_props.py --flip`); stalactites drip, a
  water spark and the new `cave-drip` plink; glowing clumps send up motes; the scatter lays cave
  decals (new mineral veins and lichen, with moss, seeps, roots, cracks) on square rock walls; half
  the cave systems' rock is the new banded `rock-strata`, rolled for the first block of a system and
  handed on through the doorways (rolled per block, it changed at corners mid-cave). Mirrored caves
  had none of the scatter (`mirrored` didn't copy the header): fixed, and the lava rivers (`scatter
  lava 12`) and creeks (`scatter cave`) have it too. A blueprint's `lips` gives each doorway a
  ragged lip of rock standing out of its reveal, drawn only: where a cave met a built block the two
  reveals lay flush, half rock and half brick on one face; now the rock steps forward of the brick,
  its top corners cut off at 45°, so a cave's doorway reads as a mouth in the rock. The scatter no longer places
  solid props (stalagmites by rule stranded knights and ogres). The scorch decal is redrawn as a flat
  burn stain and is back in the long corridor and the outpost.
- An `ashlar` texture, squared blocks in courses, for walls built inside the dungeon: the outpost's
  guardhouse and the chapel's facade, which were plain dressed stone. The outpost is dressed: a
  plinth, barrels, sacks, bones, rubble, the Free Company's banner on the guardhouse and decals.
- Caves get their own look: a cave prop sheet (stalagmites, a boulder, stones, mushrooms, roots,
  and glowing mushrooms and crystals), stood along the rock of the nine rock caves by a blueprint's
  `scatter cave` rule (`scatter-spots`), one clump in five glowing with a cyan-green or violet lamp,
  and 70% of a cave's torches swapped for glowing clumps (`add-cave-glow`). Glowing props draw their
  brightest texels unlit. `tools/assemble_props.py` reads several sliced sheets. 28.6 props a level
  over run seeds 1 to 30, against 10.7. Caves with lava (`scatter lava 12`) get rock only, fewer, and
  keep their torches. The scorch decal is muted to grey soot (the palette had turned it violet), but still read as a
  bush, so cracks replace it in the long corridor and the outpost.
- Wall reliefs, decals and tapestries. Three relief panels, wall surfaces as the descent's arch
  is: a horned skull and a faded mural flanking the chamber's north doorway, standing on its
  plinth (`make_texture.py --lift`), and a false door in the shrine. Decals (`src/decals.lisp`): a
  blueprint's `decal NAME Y [SKIP]` lays moss, a crack, a scorch mark, a chain, a plaque, a seep, a
  bloody handprint or roots on the nearest wall, all in one static pool drawn in one call and lit as
  the wall; in the corridors, the cell and the crypt. Tapestries hang as banners do (`banner maw
  3.1`, `*tapestries*`): the Maw's cult, a noble hunt, knights against imps and a map of the
  descent, rotting, in the hall's south aisles and the crypt. Mocked up in the game on thin boxes
  first. Spread thinner: the chamber's reliefs are `relief` walls each placement rolls (45%, a skull
  or a mural), its pots skip half the time, banners take a SKIP, every tapestry and decal has one, and
  the tee, vestry and reliquary have some. `tools/levelcheck --json` reports props, decals,
  tapestries and reliefs (9.3 decals, 1.2 tapestries, 1.8 reliefs a level over run seeds 1 to 30).
- Props: urns, an amphora, a crate, a barrel, bones, skulls, candles, a burning brazier, rubble, a
  column stump, sacks and a dead tree (src/props.lisp), one generated sheet assembled into a strip
  (`tools/assemble_props.py`, the brazier given the torch's flame). A blueprint's `prop NAME [SKIP]`
  places one; the solid ones get a box never drawn (`solid-hidden-p`), which blood, skins, roots and
  torches leave alone. All of a level's props are one buffer drawn in one call, lit as the monsters
  are. Placed in the hall (braziers on its raised corners), chamber, cell, crypt and corridors.
  The urn, amphora, crate and barrel break, from any blow that breaks a window, into clay or wood
  pieces flying as gibs, gentler, with their own crash and bounce sounds; a save keeps them broken.
  Gibs sliding along a floor no longer sink into it.
- The dungeon's commonest blocks are dressed. Blueprints have `dress` lines (`dress-plan`,
  blueprint.lisp): a plinth (drawn only), a cornice, pilasters and ribs between facing pilasters,
  added by rule along every wall a plain floor looks onto, finer than the plan's grid; and a `hang Y`
  action, a box hung from the ceiling that no spawn or pickup stands on. Four new surfaces (`frieze`,
  `marble`, `coffers`, `mosaic`, from generated textures). The corridors (`corridor`,
  `corridor-long`, `corner`, `tee`, `cross`) get a plinth and a pilaster and timber rib every 4 m (the rib resting on the pilasters and running into the walls, the cornice broken round it), and a sealed doorway's plug carries the wall's plinth, cornice and pilasters,
  `arch` a plinth, `chamber` a cornice, pilasters, a coffered ceiling and an inlaid frame round its middle, `cell` a
  cornice, pilasters and a rib, `crypt` a marble plinth, stone pilasters, ribs and a paved aisle, and
  `hall` an arcade under a marble architrave with timber-ceiled aisles, a coffered nave sunk in its
  middle inside an inlaid rim, raised corners and four more torches (built alone, world frozen, vsync
  off: the old hall drew in 1.1 to 1.3 ms of GPU a frame from its south door, the dressed one 2.0
  to 2.2; the cost is the torches). Their spawns and pickup spots are where they were, so saves still load: over run seeds 1 to 50
  (`tools/levelcheck --json`), every level's layout, creatures, pickups and stranded ogres are as
  before. Ribs are 0.25 m deep: at 0.3 they left the 2.7 m ogre no headroom in the corridors. Ideas
  and the first slice are in `docs/dungeon-variety.md`.

- The boss's sting is gone: the composed orchestral hit (`boss-sting`) that struck as an arena's gate dropped behind the player, out of place there. The wake's torches, its rising roar (`boss-wake`) and the theme are as they were. The clip, its listing, its MIDI and `compose_boss.py`'s `sting` part are removed.

- The forge allocates nothing a frame: its runes made their cell's size, and its body its glow colour, fill and cavity's box (a ratio of integers), each frame wherever the player stood on the level; they go through scratch vectors now (`*forge-glow-scratch*`, `forge-cavity-uv`), and its lamp's colour is scaled in place.

- A held loop picks up a clip the picker swapped in (`hold-loop` starts a voice of the new clip when the one it holds is a freed clip's): the forge's ward and maw, and every other held loop, fell silent for good after a swap.

- The forge's chains and eyes are drawn as runs of texels (`grid-quads`), 21,216 vertices for the town's four chains and eight eyes against 106,464: under llvmpipe they cost about 6 ms a frame at the vault, against about 18.

- A free forge in the dungeon is the cult's: candles flickering on its dais's corners, a bowl of blood before its maw, skulls and bones (`dress-forge`, `cult-prop`), and blood spilt in its floor ring (`lay-forge-blood`). The town's bound forge has none.

- The bound forge's ward hums (`forge-ward`, a loop: a crystalline shimmer over a drone, layered from two takes since each alone was all treble or all sub-bass), louder as it rises and loudest at a release's flare.

- The bound forge fights its chains through a forging at it: they jerk faster and faster and tremble harder to the release, when it yanks them all at once, sparks flying off every obelisk, and its ward rises and flares (`forging-here-p`, `*fight-pull*`, `*fight-ward*`).

- A forge chain's links are a texel thinner than their wire is wide, so their faces lie on whole texels and the holes' on half ones: links jolted by whole texels while it strains laid faces of two in one plane, which flickered up close; and they are lit where they would be unjolted, since a texel's jolt beside a brazier or the forge's lamp stepped their light. Their links no longer jolt each on its own (they came apart and flickered up close): the chain bends as one, a tremble running along it only through a jerk's rattle, each link turned along the bent chain, the whips lower and longer, and it holds still between jerks (`bend_at`, `*chain-tremble*`). Its links on edge were the flat ones with Y and Z swapped, a mirror, which turned their faces inside out: with back faces culled, every other link showed only its far half, a U, not an O; they are turned a quarter instead.

- The town forge's chains hang from iron eyes (a rosette and an eyelet loop out of the stone, the first link threading it on edge, `chain-eye`) on the obelisks and its pillars, on the faces looking most toward each other, and its ward is Warded's blues and violets, standing on the floor under its ring (`ring-floor`: the pedestal's lower step), where it floated at the top's height. Its ward's numbers were named as boss.lisp's (`*ward-colors*`, `*ward-height*`, `*ward-strength*`) and loaded after them, so a Warded boss or elite was gold and its arc's height a list: now `*forge-ward-...*`.

- The town's obelisks stand three pillar-heights tall, so their chains slope down to the forge. Guards keep to their posts: 0.5 m round them, not 1.5, standing 4 to 9 s between steps (`*guard-pause*`, `pause-range`, a generic `wander-pause` now asks). Idle at its post a townsperson turns to its watch (`post-facing`) and stands a pause before it strolls again, anywhere about its post (it turned only within 1 m of it and set off at once, so it faced the way it walked): the vault's guards watch the forge (`*forge-watch-reach*`).

- The forge holds still under the pause menu, the inventory, the map and a talk (`forge-running-p`): its runes, chains, motes and glow ran on there. It still runs at the spellforge and through a forging, and keeps a clock of its own (`forge-clock`) for its glow, since `*light-clock*` runs on under a menu.

- A bound forge's chains rattle as they jerk (`forge-chain`, four variants). It jerks one chain at a time, each jerk with its rattle, and the chain shakes, glows and throws sparks to the loudness of the take playing, so what is seen and heard keep together. A jerk is a yank: the chain snaps taut and bounces, swings sideways, and a whip runs up it from the forge with the light on it, a smaller one on each loud beat of its rattle: tools/make_sfx.py writes the envelopes of the clips in its `ENVELOPES` into the sound index (`:envelopes`, `sfx-envelopes`), so the picker keeps them current.

- **The town's forge is bound.** It is the enemy's device, so the Ashen Temple keeps it in a vault at
  the back of the temple: on a pedestal of two steps behind a rail, four rune obelisks round it, a chain from each to its
  pillars and a ward of ash-gold light over it, a temple guard either side of the way in. As it
  notices you the chains draw taut, jerk and spark, light running up them. In a sacked town they
  hang broken and the forge is awake. A blueprint's `obelisk` (blueprint.lisp, blocks.lisp). Saves
  made in a settlement before this are refused as changed.
- **The forge's sounds are louder**: 6 dB up, 10 for the six that are mostly sub-bass (wake, gather,
  release, rune, rise, maw), heard at full volume out to 8 m (`*clip-min-distances*`), and played
  at twice their volume (`*forge-volume*`).
- **The spellforge, more alive.** Near it the forge notices you: its braziers flare one after
  another, its grooves burn brighter, more runes burn over it and red motes drift in its dark maw. A
  forging pours the arcane dust it costs from your hands into the maw, stirring them, and
  follows what is forged: a free bolt's is quick and small, a strong mana spell's slower, with more
  runes ringing it, flung further, a taller pillar and a wider sweep. Unweaving a rune or
  disenchanting a weapon has a moment of its own: it flies from its key over the rune bed, strains
  and cracks, a rune crumbling away texel by texel and a weapon's enchantment torn out of it before
  it flies back, and the dust given back streams into your hands. New sounds: the runes' rising whirl and their
  scatter, the dust trickling into the maw, the undoing's strain, a rune's crumble and an
  enchantment's tearing, and the maw's breathing while the forge has noticed you.
- The forging plays in beats (`src/forging.lisp`), five seconds: the view steps back to take in the
  forge, which wakes (its braziers flaring one after another, its floor ring lighting round, embers
  drawn in); the hands pour the spell's light into it as the view pushes in and shakes; the sigil
  burns in under a curtain and a pillar of the spell's light; the forge lets go with a flash, a kick,
  a boom and a band of light sweeping the room (a fire spell's scorch or a frost one's rime after it);
  and the rune gathers over the forge, hangs turning, and streaks to its key. Each element has its touch
  (lightning between the braziers for shock, blood drawn in for a drain, and so on). New sounds:
  `forge-wake`, `forge-gather`, `forge-release`, `forge-rune`. Through it the room goes dark, the
  forge its light (`*world-light*`, lights.lisp), its faces lit by its braziers. Enchanting floats the
  weapon over the rune bed instead, a 3D one: its pickup picture extruded into texel cubes
  (`voxel-weapon`, `tools/make_voxels.py`), so it stays crisp turned; a haft is as deep as it is wide
  and the maul's head a block. It hangs upright over the rune bed from
  the hands on, turning, fills with the sigil's light, its rim and body glowing in the spell's colour,
  and is carried to its key. The forge has no lip.
- The spellforge's altar is a forge shaped like a maw (`src/forge-altar.lisp`): a carved maw, its mouth a
  dark cavity behind its fangs with an iron lip lying in it, a rune bed on top where the rune's sigil burns, a horned brazier on each corner pillar,
  runes of its script burning in and out of the air over it and a ring of runes in the floor, all
  glowing ember red; while a rune is forged its runes flare, and those in the air fly in to
  a ring round it, turning faster and faster till the release flings them out, dissolving, a trail of sparks behind each. The forged rune's
  stone is texel cubes too, a disc two deep, turning as the weapon does. In the sanctum (`shrine-altar`), the town's
  temple and the debug level, replacing the slab and its floating sigil. A blueprint's `altar` takes
  the way its maw faces, and `bare` for one with no dais. E reaches an altar's top from 1.45 m below
  (was 1.3), for the town's from the temple's step.
- Costs are written with a slash everywhere, the inventory's tooltip too ("39 SP/cast", "3 MP/blow"),
  and a rune's tooltip no longer says why it is mana or stamina.
- The forge's cost line reads "54 MP/cast (999 available)". An instant kind's time is a fixed box
  in the time dial's place, "at once" where the other cards' times are.
- The forge's description is a line per effect, saying whom it strikes ("Slows targets within 6.5 m
  by 25-35% for 4 s.", "Knocks the touched target back at 6-8 m/s."). The amount dial shows the range
  forged, slows too ("25-35%", not "35%"); a time of none reads "at once" like an instant kind's (not
  "now"), an area of none "1 target" (not "one"); cut labels end in an ellipsis. A card's rows stand 7 units clear of its edges, 2 apart, the cards 7 apart: the room is the note's, which keeps to one line now at the hint's size (its texts shortened, a long spell name cut with an ellipsis).
  The forge's own `nova-reach` (the draft's) is `draft-nova-reach`: it had replaced the nova's
  accessor of that name, so a fresh build stopped loading spells.lisp.
- The forge: more room between effect cards; a control's hint shows whenever the pointer is on it
  (coming back to one showed nothing until it was pressed); the draft's description starts with its
  delivery ("A nova around you that deals ..."); a rune it shows lists its delivery and no longer why
  it is mana or stamina.
- Nothing on the forge's panel moves when an effect is added or removed, the tab changed or a rune
  looked at: the room missing effects would take is kept above the buttons. More room between the
  deliveries and the first effect.
- Nothing competes with the forge's panel: the HUD, the weapons and the hands are hidden while it is
  up, the altar's floating sigil too and its purple lamp put out, and the world behind is blocked out
  in big greyed, darkened squares (`world-backdrop`) in place of the menu's veil. The cost line gives
  the pool the bars showed: "51 of 999 MP per cast". The forge text sweep runs with a full pool.
- The forge sets each effect on a darker card, and while nothing is hovered its hint row describes
  the draft ("Deals 10-14 frost damage and slows targets by 25-35% for 4 seconds."), kept current as
  the dials move; a hover shows that control's hint, as before. The hint row is three lines and gets
  a new label each time its text changes: Alloy keeps a label's first size and place, which drew a
  longer hint over the row above.

- Costs read "51 MP per cast", "36 SP per second", "5 MP per blow" (were "a cast" and the like), a
  nova "around you", a full bag "No free inventory slot for the rune.", and the forge's Add button
  counts "+ Add an effect (2/3)". The forge shows the dust a draft costs in a chip, its icon and
  number centred in the cost row.

- The forging moment (`src/forging.lisp`, `docs/forge-visual.md` tier 3): making a rune or
  enchanting a weapon at the spellforge now shows it forged, about three seconds that a key or a
  click ends. The panel gives way, the view tilts down to the altar and narrows, the hands cast the
  new spell, its round picture burns onto the altar stone ring first, glyph last, under a flare of
  its light with sparks off the burning front, and the rune rises out of it and flies to its key on
  the hotbar, which flashes gold. Two new sounds, `forge-burn` and `forge-rise` (ElevenLabs, picked
  by measurement: re-pick them in the SFX picker). A new game state, `:forging`.

- The spellforge shows pictures instead of most of its words (`docs/forge-visual.md`, tier 1).
  Each rune has one picture, the same in the bag, the hotbar, its off-hand cell, the tooltip and
  the forge: a stone disc ringed by its delivery's frame in its first effect's colours, that effect's
  glyph in the middle and a gem on the rim for each further effect, all 20 art pixels. These are new
  frames of `data/sprites/icons/weapons` (`tools/draw_weapon_icons.py`): the disc is the icon, and
  `weapon-icon`'s shader lays the glyph and gems over it (`rune-picture-frames`, sword.lisp). The tooltip shows the item's picture at its head. In the forge, deliveries, effect
  kinds and elements are tiles, with those not known yet veiled. The dials are drawn as pips
  (amount), a clock (time) and a disc in a ring (area), over a fill across the whole dial, since a
  click or drag anywhere on it sets it. The cost is a gem in the tier's colour
  beside a tier gauge with a needle at the spell's power. The part that keeps a spell from the tier
  below is outlined in that tier's colour (`tier-fault`'s new second value). The always-on
  explanation box is gone: each control has a hint of at most two lines, shown while it has the
  focus. Alloy draws whole images, so every icon is also a picture of its own in
  `data/sprites/icons/single/` (`tools/split_icons.py`). `tools/forge_text.sh` also checks every
  hint fits: 27,261 states with no fault at 1280 × 720 and at 1920 × 1080.
- Fights allocate less each tick: the pain flash set its colour through a new `vec4` each frame it
  showed (`*flash-uniform*`); `pane-distance` made the box's nearest point each call, and a growing
  nova asks it of every pane every tick (it returns the distance alone now, the same number);
  a body's impact tested the panes with a point made per pane (`*body-glass-point*`); and a leaper's
  `attack-frame-times` made its list every tick of a leap or pounce (kept in `leap-times`). In the
  debug hall with every monster fighting the player, about 35 KB a second, from 65 to 100 before
  this and the carpet pool: what is left is mostly planning (flights, standing bodies) and effects.

- A bloodroot's root carpets reuse their arrays: each carpet's arrays span its window of the nav grid
  (a burrow's patch about 20 KB, a main carpet 300 KB, the Mother Root's 1 MB), and a patch every few
  seconds, or a bulb reviving, made a new set, most of what a fight with one allocated. A carpet
  dropped (a patch run out or past the cap, a dead bulb's carpets withered, a revival, a save's
  restore, a seed with no floor) gives them back (`release-carpet`, `*carpet-pool*`, at most
  `*carpet-pool-depth*` spares a size), and the next carpet of that size takes them cleared
  (`carpet-arrays`). A carpet given back has no arrays left, so a stale use fails at once. Tried on
  the debug level: patches cycling, a bulb killed and revived taking its old arrays with only its new
  cells set, and a save round trip keeping every root.

- The frame counter writes its line into a kept string (`*fps-text*`, `put-digits`, `put-tenths`)
  instead of `format`, which made a stream and a string twice a second; `aimed-creature` (the elite
  bar's aim, a few times a second) takes the view's direction and its hit point into kept vectors
  (`look-direction`'s optional INTO).

- A creature planning a wander, a chase or a flight makes only the path it keeps: the spots a
  wander could go to were collected in a list (hundreds of conses), and every cell along the way got
  a point, a list and a vector before smoothing kept a few. `nav-reachable-spot` counts the spots
  and finds the one drawn again (the same draw, the same spot), and `nav-walk-path` smooths over the
  cells in a kept buffer, making a point only for each it keeps (`nav-smooth-path` and
  `nav-path-points` are gone). 82 paths from random cells, with and without an end point, came out
  the same as before.

- Reading the monotonic clock allocates nothing: precise-time's `get-monotonic-time` read its
  `timespec` through CFFI's slot accessors, which box the pointer, 16 bytes a read, inlined into
  Trial's `current-time` (the render loop, twice a frame) and into the gamepad poll on the main
  thread (about 125 KB a second). `src/patches.lisp` redefines it, inline, reading the two fields in
  place (Linux; Windows' was already free), and compiles Trial's gamepad `poll-input :after` again so
  it inlines the new one.

- The sound thread allocates nothing in steady play: it made about 850 KB a second, and its garbage
  stopped every thread for GC like the game's own. In `src/patches.lisp`, cl-mixed's mix callback for
  every segment written in Lisp takes the segment's address as an integer and catches errors with
  `handler-case` (its pointer was boxed and its `restart-case` made a restart, 32 bytes a call; an
  error is now logged and the mix fails, where it went to the debugger and stopped sound for good),
  and the Vorbis source's and PulseAudio drain's `mix` call their C functions in place (the buffer's
  address was boxed through the CFFI wrapper). Our ALSA drain does the same (audio.lisp). In
  sound.lisp, what `sound-frame` sets each tick (a voice's volume, place and pause, the listener) and
  what a one-shot sets as it connects (its distances, its filter) go through `put-mix-float`,
  `put-mix-bool` and `put-mix-vec3`, which hand libmixed a foreign buffer the mixing thread keeps
  (`*mix-field-buffer*`): cl-mixed's accessors boxed the address of a stack buffer, 16 bytes each.
  A positional clip keeps its distances (checked on the ogre's landing: 10, 50 and 0.75) and music
  decodes at its rate; recorded off the game's own PulseAudio stream, sound plays.

- Trial's own per-frame allocation is patched in the game, since its fixes can't go upstream:
  `src/patches.lisp` (loaded right after `uniforms.lisp`) holds every redefinition of a library's
  method, named by its file, with what to check when the dists are bumped; the three render methods
  that set uniforms moved there from `uniforms.lisp`. New in it: the `3d-camera` `project-view
  :after` inverts the view into a kept matrix (`*inverse-view*`; Trial's `minv` made one a frame),
  `ping-powersave` compares its timer without boxing a double, and `display`'s `update :after` no
  longer declares the clock a double. On our own classes (main.lisp, menu.lisp): `main`'s `update`
  fills Trial's pooled tick events' slots directly (`issue-tick-event`; through `initialize-instance`
  each consed its keyword list), `main`'s `render-loop` is Trial's with the clock handed to `update`
  and the frame time stored as single floats (as doubles each was boxed, a tick and a frame; a tick's
  `tt` is read only by the powersave ping), `layer-pass`'s `construct-frame` walks the bags' vectors
  (Trial's made a closure a frame and two a bag through their sequence iterators), and the menu pass
  skips its ticks while no panel is up (Alloy's layout update allocated each). The stream buffers
  upload through GL's `glNamedBufferSubData` called in place (`stream-vertex-data`), the address no
  longer boxed; without direct state access, through Trial's as before.

- `thanks-due-p` (a skirmish's survivors' thanks, which the E prompt asks every tick while one is
  looked at) walks `*creatures*` instead of making `group-members` lists.

- More of the HUD's and the walk's per-tick allocation: `layout-hud` (every tick) centred texts
  through ratios of integers and walked its full-screen covers through a list made each time;
  `show-status-cell` showed its parts through a list; `nav-line-clear-p` took each sample's share
  of the line as a ratio. `(round (- a b) 2)` gives the same integer as `(round (- (/ a 2) (/ b
  2)))`, and the sample shares are single floats.

- The stream buffers rewritten every frame (blood, sparks, lightning, skins, glass shards, roots
  and their tufts) upload through `stream-vertex-data` (`src/uniforms.lisp`): the array pinned and
  its address handed to Trial's `update-buffer-data/ptr`, 16 bytes a call, where Trial's
  `update-buffer-data` made an `&rest` list and a memory region, about 95.

- Sight lines and other per-tick maths allocate nothing: `clear-path-p`, `clear-line-p` and
  `lowest-ceiling-along` took each sample point's share of the line as a ratio of two integers (a
  rational made every step), now a single-float division, the same float; a flyer's bob phase was
  kept as a double (the double `pi`), boxed every tick; `angle-between`, `flank`'s turn, the
  knight's charge steering, the bloodroot's glut pulse and the boss's ward arc worked in doubles too.
  They use `wrap-angle` and `atan2f` (sprite.lisp), and bloodroot.lisp's own `wrap-angle`, which the
  later load replaced sprite.lisp's with, is gone.

- The player's view is turned without allocating: Trial's `rotate` makes a matrix each time, two
  to four a frame; `turn-view` (player.lisp) turns it through a kept one (`*view-turn*`), the same
  matrix to the last bit. HUD text laid out its glyphs through an `&rest` function, a list a vertex
  (`print-hud-text`, the frame counter twice a second), now a macro.

- Trial's `render :before` for a `colored-entity` (its colour) and a `debug-text` (every HUD text's
  colours) are redefined in `src/uniforms.lisp` beside its `vertex-entity` render, to set their
  vectors through the game's `(setf uniform)`.

- The HUD's ticks allocate less: a status cell was hidden through a list of its parts made each
  tick (`hide-status-cell`); a hotbar or bag cell holding a rune worked its tier out each tick for
  its border (`spell-tier`, which reckons the spell's power in ratios), and now keeps it with the
  rune it was for (the cell's `tier-spell`, `tier-color`); and an enchanted weapon's border and its
  sprite's rim worked its cost a blow out each tick, now remembered by spell (`shown-enchant-cost`,
  sword.lisp, only for what is shown: a stack's enchantment never changes).

- Creatures' facing maths allocates nothing: `billboard-view` (every sprite, every tick) and the
  walks' and `face-target`'s `atan` took arguments the compiler didn't know were single floats, so
  `atan` worked in a boxed double; `turn-to` wrapped angles with the double `pi`. `atan2f` and
  `wrap-angle` (sprite.lisp) do both in single floats. A sprite's width over its height
  (`show-view-frame`, `show-front-frame`, a corpse's) was a ratio of two integers, made afresh each
  tick, and is a float division now.

- The music director's tick allocates nothing: it made its list of tracks afresh every tick
  (`music-tracks`, an `append` and a `remove-duplicates` whose hash table was most of it), and now
  keeps it until `*music-moods*`, `*screen-music*` or `*boss-themes*` changes; and it asked each
  track's voice whether it was paused every tick, which allocates in cl-mixed, and now remembers what
  it found or set (its `paused` plist).

- Trial's `render` for a `vertex-entity`, every entity's draw, is redefined in `src/uniforms.lisp`
  to set its three matrices through the game's `(setf uniform)`: through Trial's, they were 48 bytes
  an entity a frame, about a quarter of what a running frame allocated. A newer Trial that sets
  uniforms without boxing makes it unneeded.

- Setting a uniform allocates nothing: Trial's `(setf uniform)` passes a vector's or matrix's floats
  to GL as a pointer into the Lisp array, and that pointer is boxed on its way into cl-opengl, 16
  bytes for every vector or matrix set. The package now shadows `uniform` (package.lisp,
  `src/uniforms.lisp`, loaded first): its `(setf uniform)` passes a vector's components as floats
  (`%gl:uniform-4f` and the rest) and a matrix through a foreign buffer made once
  (`*uniform-buffer*`, forgotten before an image is saved), and hands anything else to Trial's.
  Every `(setf (uniform ...))` in the game goes through it unchanged.

- A path search no longer allocates the whole nav grid: `nav-flood` made its distance, parent and
  done arrays afresh, one cell each of the grid (155,000 cells, about 1.9 MB, on seed 12345's first
  level), every time a creature planned a wander, a chase or a flight, and that was 30% of what a
  running frame allocated. They are kept per grid now (`nav-flood-scratch`, `*nav-scratch*`), and
  only the cells the last flood reached are put back; the arrays it returns hold until the next
  flood. 87 floods from random cells gave the same arrays as before.

- The ogre's back view no longer shows its hands and maul through its back: the slam's impact
  frame and the leap's landing had been drawn as front poses (hands on the haft over the loincloth,
  toes to the viewer). Each was regenerated with `art/prompts/ogre-view-back-strict.txt` and that one
  frame spliced into `art/ogre/slam-back.png` and `leap-back.png`; the strips were sliced again, and
  only those two cells of `data/sprites/ogre/slam.png` and `leap.png` changed.
- The music is quieter: the music mixer is the Music volume slider times `*music-scale*` (0.4,
  music.lisp; `music-mixer-volume`), so the default slider (0.5, sound at 1) plays the music 14 dB
  under the mixer's full level rather than 6. Measured on the game's own stream with both mixers at
  1, combat-5 held about -15 dB in 400 ms windows and a fight's effects (blows, pains, the ogre's
  slam, a bolt, the shield) peaked about -16.4 dB in their loudest 100 ms: at the old default the
  effects stood only about 5 dB over the music and the torches and room tone were under it; now about
  13 dB, the balance the author had set by hand (music 0.1, sound 0.5). The slider keeps its whole
  range, up to 2.5 times that. The settings file is version 2: `load-settings-file` brings a version 1
  file's Music volume up (`migrate-music-volume`), keeping a level the player chose (divided by the
  scale, at most 1) and taking an untouched 0.5 as the new, quieter default. Boss themes, screen
  tracks, the pause and the low-health dip keep their shares, being on the same mixer.

- A bloodroot drinks only the blood on its own roots. `drink-splats` (bloodroot.lisp) took any splat
  already glowing as its own, so once one bulb's roots lit a splat, any other live bulb on the level
  could drink it, and the blood slid off toward that one, even 46 m away on another storey (run seed
  23's fourth level, filming the v0.2.1 Short). Now a splat must lie on the scanning bulb's live roots
  (`splat-on-roots-p`) to be lit or drunk. A glowing splat no living bulb's roots hold any more (burnt,
  frosted, withered, its bulb dead) stops glowing (`clear-splat-glow`, gore.lisp; `splat-held-p`,
  `unglow-loose-splats` at a bulb's death): the glow means roots are drinking it, and a stale one kept
  its age, so roots reaching it again would have taken it at once instead of after `*drink-delay*`.
  Checked on the debug level with a second bulb 28 m off: the old code had it drink five of the first
  bulb's splats in 8 s, the new none; 138 glowing splats went dark as their bulb died, and the 15 under
  roots burnt by fire went dark while the bulb drank the rest.

## December 11, 2026 v0.2.1

- The game starts again on NVIDIA cards. v0.2.0's firestorm scorch (`storm-scorch`, firestorm-look.lisp) named a
  shader uniform `char`, which NVIDIA's GLSL compiler refuses as a reserved word, so setting up the first
  scene stopped there; Mesa, which CI and this laptop's integrated GPU run, accepts it. It is
  `char_shade` now. Checked on a GTX 1650 (driver 535) through the debug level with every monster, the
  firestorm, the wildfire flask, the Scroll of Tornado, the three novas, a beam, the bloodroot's snare and
  a boss's phase two.

- Screenshots (F12, the self-test's, `tools/hd screenshot`) are saved fully opaque. They kept the frame's
  alpha, which the pain flash and the veils leave below 1, so a viewer that shows alpha drew those parts
  over its checkerboard (`make-frame-opaque`, dev.lisp: the alpha cleared to 1 under a colour mask, the
  framebuffer bound directly since Trial's `activate` clears it).

## December 11, 2026 v0.2.0

- The acolyte's firestorm in a high hall (the 9 m arenas, two-storey rooms) no longer ends in ragged
  billows that looked cut off: with no ceiling over it its top spreads into its cloud of smoke as under
  one, domed and lumpy, billows rolling over it (`*fire-column-dome*`, `column-open`).

- The townsfolk's talk fits the screen. Its prose wrapped at 45 characters and its width guessed its
  title's at 23 units a character; now both are measured in the menu font (`wrap-to-width`,
  `menu-text-width`), the panel is as wide as its title and its widest button need (760 to 1100), and
  its buttons are 40 high (`panel-row-height`, a new generic, 48 for every other menu): a shopkeeper
  the player stood well with, after a purchase, ran its Leave button off the bottom of a 720-row
  screen. New: `tools/dialogue_text.sh`, which checks every talk in every faction's town in every
  condition (33,000 states); clean at 1280 × 720 and 1920 × 1080, as is the camp's encounter panel.

- The spellforge's text fits its boxes. It wrapped and cut by character counts, which Jersey 15 (wide
  and not fixed-width) beat both ways: Unweave's and Disenchant's second-click label ran out of its
  button, a fire touch given a time grew its explanation past its box, a two-line note at size 19
  (66 px) sat in a 54 px row, and a note of three lines or more, or a readout past its two, wasn't
  drawn at all. Text is now measured from the font's advances exactly as Alloy lays it out
  (`menu-text-width`, `wrap-to-width`, `fit-to-width`, `text-height`, menu.lisp), every wrapping row
  is as tall as the longest a dial can bring (the readout by the longest costs its draft's tier can
  show, the note by its text or the dust's longest problem), the Unweave/Disenchant button is as wide
  as its label, and the left column's labels are cut to the button's width. Rows are 5 apart, not 6,
  and Absorb's explanation is shorter, so the tallest draft (two heals and an Absorb) fits 720 rows.
  "Arc votarys" is "arc votaries". New: `menu-text-problems`, a fourth menu check that looks at the
  text itself, and `tools/forge_text.sh`, which builds every draft the forge can show (27,000 states
  a minute) and checks each; clean at 1280 × 720 and 1920 × 1080.

- The town shows whose it is. Each quarter hangs its faction's banners (the Temple's censer and sun of
  cinders, the Wardens' lantern and key, the Company's halved shield and coin) and the watch its own
  over both gates and on the barracks; the temple's lancets are all the Temple's and two of the
  barracks' windows are the watch's, changing with whoever holds the town. Walking into a quarter
  says whose it is and what it offers, walking back onto the plaza who holds the town; the automap
  labels the quarters in their colours and the watch over the plaza; a guard's prompt says whose it
  is; the inventory panel says who holds the town. Guards and keepers walk back to their posts
  after a fight, a push or a raid (they used to wander off and stay there), and a quarter's guard
  fights only in its own quarter, leaving the rest to the watch. New: `src/banner.lisp`, the
  blueprint action `banner`, the yard's zone, the banners' art and the `watch-ash` and `watch-warden`
  windows.

- Set pieces go in as the level grows, not after it: the altar room, the augury shrine, the cache
  rooms and a captive's room are tried on the next doorway growth takes once enough of the level's
  rooms are in and far enough from the start, count as rooms, and lead on through their other
  doorways; one that never fits is appended at the end as before. Over 60 runs every one went in
  during growth. Some are dead ends: the augury nave, each faction's gallery cache room. Captives are
  held in rooms of their own: a prison of monsters (`prison-pit`, a dead end, and `prison-cells`) or a
  rival faction's camp (`camp-stockade`, a dead end, and `camp-post`), its guards on the room's captor
  spots. Every level with an altar or shrine is laid out differently from before. New: blueprint
  actions `captive` and `captor`, `*captive-spots*`, `level-set-pieces` (was `level-caches`).

- A faction's cache is taken with E, not by walking into it, and the prompt says whose it is and
  whether it is theft: "[E] Take the Deepwardens' cache (theft)". A full bag takes nothing and says
  so. Each cache stands on a pedestal in a room of its faction's, two for each: lancets onto a lit
  gallery behind the pedestal, or a hall with windows at both ends, in the faction's own glass (the
  Temple's fire pits, the Wardens' pillars or platform, the Company's crates). The generator places
  one for every cache the level will hold, last, so levels without a cache are unchanged; one it
  couldn't fit leaves the cache on a spot as before. New: `data/blueprints/cache-*`, the blueprint
  action `cache`. The Wardens' map boon is recorded under the Deepwardens, not the watch's faction.

- The acolyte's firestorm looks like a fire tornado (after a reference the author found), within the
  house style: its column is opaque fire in muted palette colours, rows of streaks racing round it,
  bending as it goes, wispy at its edges in blobs a texel fine, its top flaring and breaking into
  rising billows and tongues or, under a ceiling, flaring out along it into a wide whirling
  sheet of smoke, its rim thinning away;
  a funnel of smoke rises through the telegraph, fire catches at its foot and climbs it as the storm
  comes down, and as it dies it lifts off the floor and turns back to smoke; its floor is scorched, with glowing
  cracks running from the column's foot and a burning ring of texels on its rim;
  fireballs and a few small stones whirl round it as fast as it turns and burst where they land; cinders are thrown out of its top. The two inner auras are
  gone and the rim's sinks to 1.5 m once it burns; the telegraph keeps its sign and rising aurora, and
  damage is unchanged. Its drift steers round pillars and walls (a pillar between it and the player
  held it fast), keeps out of lava pits and eases up and down steps (it seemed to jump). The
  column and scorch keep inside the room's walls. Standing in it costs 0.95 ms of GPU a frame against
  2.3 before, and under software rendering 34 ms against 49. New: `src/firestorm-look.lisp`, the debris strip
  (`art/firestorm/debris-1.png`), `tools/turn_frames.py` (a strip's frames turned a quarter at a
  time).

- A rift pull landing while the Rift Lord turned at half health (no target then) raised an error each time;
  it now only turns to face its target when it has one.
- The Imp Overlord's roar no longer shows its tail standing straight up behind its head like an antenna: cleared from the roar strip's two roaring frames, the head's top given its outline back (`data/sprites/imp/roar.png`; the command is under "Monster sprites").

- A boss's entrance and end (the boss plan's slice 4, src/entrance.lisp). It sleeps in the dark, its arena's
  torches out (a torch can now be put out and lit again, with an unlit sprite of its own) and its glow dimmed;
  as the gate drops a composed sting strikes, the torches kindle one by one from the door, each flaring as it
  catches, it rises out of its sleep roaring and its name crosses the view, and nothing hurts either side until
  it is awake (3.4 s). Its death has a beat: a moment of slow motion (the world runs 0.3 of its ticks for 1.1 s),
  its glow bursting into sparks, embers and a curtain of its colour, a camera kick, and the torches flaring and
  settling, lit again if its turn guttered them; then silence and the victory screen. Its theme is one of three,
  picked once a fight from the run's seed and held through it: the first half from the seal, the enraged half from
  its turn at half health, crossfading. Each half is a whole generated piece of about two minutes, a run
  of short sections that each do something else over the whole orchestra, a development and a climax, ending
  on a chord that dies into silence (audio/prompts/music-boss-plan-9.json, -9-rage.json); the game loops it whole
  (tools/whole_loop.py, new), since every loop cut out of a piece left a join that could be heard. It plays
  at 1.4 times the other tracks' volume (`*boss-music-gain*`): levelled alike, it sounded quieter. A composed theme (tools/compose_boss.py) came first and sounded pseudo-epic; only
  its sting ships. New sounds: boss-sting (composed), torch-kindle, boss-wake, boss-fall.
- A boss's break (its stagger meter full, or the Winter Crone's effigy pool emptied) hit-stops only when the
  player sees the boss, as every other hit-stop with a source now does.

- A burrowing root passing under lava or water stirs the surface over it, sparks and embers or droplets with a sizzle or splash (`stir-surface`): it showed nothing there, and seemed to stop at a pit's edge.

- The Mother Root takes fire as anything else, not half again as an ordinary bloodroot does, and its burrowing root aims half the player's velocity over its run ahead of them. Three fights were won with the free Fire Bolt alone from range in under a minute, the burrow landing 0 to 7 damage a fight on a player who kept moving.

- Fire Bolts thrown at the Mother Root no longer hold its root snake's head where it lies: each bolt bursting on the bulb beside the head stalled it 1.5 s, every half second. Only fire landing on the head stalls it now (within 0.2 m of its reach, not 0.6), and not again for 4 s after (`*head-stall-guard*`).

- The Mother Root's root snake and burrowing root reach a player behind a lava pit. The head judged its footing by the exact point and refused the corner of a pit its planned way cut across, so it was boxed in and dived back to the bulb again and again; it now judges it by the nav grid's cells, as its plan does. The burrowing root took a pit's 45-degree edge, a stone wedge up to the floor round it, for a wall; both now look for a wall over a step (0.5 m) above the higher of the two floors.

- The Mother Root's root snake runs at 1.5 m/s (lured 10 m off, it is back in 6.9 s) and follows a way planned on the nav grid round lava pits and walls; it had stopped at a pit between it and the player. A bloodroot's burrowing root runs on under lava and water rather than stopping at their edge, so a pit is no cover from it.

- The Mother Root's root snake runs at 2 m/s, not 2.5 (lured 8 to 12 m off, it is back in 6 to 8.5 s), and in phase two its second head keeps off the first (steering away within 3.5 m) and comes at the player from the side, 3 m off the first's line, until it is close (`head-aim`, `head-want`): the two had run one over the other.

- The Mother Root's roots no longer spread over its arena. A root snake lays them: its head comes up at the bulb and runs after the player at 2.5 m/s (1.5 times that in Glut), turning at most 1.5 rad/s, so it never backs up, leaving a trail 1.5 m wide whose roots die 5.5 s after it passed; reaching the player it snares them at once. Lure it off and strike the bulb while it comes back (5 to 5.7 s from 8 to 12 m). Fire stalls it, frost holds it, the earthshake sends it back under the bulb, blood draws it; in phase two a second snake comes up. Its burrow's patches last 6 s, not 12, and Bloom no longer grows its roots. The bare ring round it is gone (`root-head`, bloodroot.lisp).

- The Mother Root can be fought up close. Its roots leave a bare ring 2.5 m out from its body (`root-bare`, `*mother-root-bare*`: the carpet grows through it but holds no roots there), and its burrowing root comes only at a target 6 m off or more (`burrow-min`; at 2 m from its middle it erupted under a player at sword reach). Melee was under the drain, the snare and the burrow at once: two fights lost in 18 and 24 s with 207 and 252 dealt of its 575. Held at 3 m for 25 s it now deals 70, all Shockwave and Bloom.

- The Mother Root's lair (`arena-hearth`) is a rock cave: rock walls and roof cut off at 45 degrees in the corners, a spur off each side wall, two diamonds of rock hanging from the roof and a cave floor, round the same five fire pits. Its walls were the pale `dressed-stone` tile, made for benches and slabs, which over 9 m walls read as flat wallpaper.

- The Imp Overlord blinks behind the player at any range (`blink-band`, a generic in boss.lisp). A melee boss's Blink waits for its target 9 m off or more, and its pounce covers 3 to 7 m in a 16 m arena, so it never came: 0 blinks in the grammar's trials, now 3 or 4.

- The Imp Overlord's fire volley comes at any range in sight, point blank too (it was 4 to 14 m only), as the High Acolyte's and the Storm Wraith's do (`volley-band`).

- The Ogre Warlord answers a player at either range. Up close a player stood at its back: it turns at 2.4 rad/s (was 1.6; 3.2 was too much), never starts a slam it can't turn onto in the wind-up (begun at its back, the slam struck air), and a target kept 5 s at its back within 2.5 m makes it roar and wheel round at 6 rad/s for 1.5 s (`warlord-mixin`, ogre.lisp). At range it was kited with Fire Bolts: its leap's quake is now the boss's (15 to 27, whole within 2 m, out to 4.5 m; it did 10 to 18, less than its slam), it aims again as it takes off, half the player's velocity over the flight ahead (`leap-lead`, `plan-leap :lead`), and a leap that lands with the target still 4 to 12 m off bounds once, at once (`bounding`). A player in the lair's corner pockets (1.5 m behind a pillar, where its body doesn't fit) threw Fire Bolts while it stood at its spawn: with no path it now walks to the cell it fits nearest them (`approach-pocket`), its leap looks 4 m round them for a landing (`leap-search`), and kept near it out of its slam's reach while it stands for 2.5 s it pounds the ground (Move), a quake through walls out to 8 m, whole within 6.5 m (`count-pound`). Its volley is boulders, lobbed in arcs (three, 2.8 m apart ahead of the player, flying 0.75 to 1.7 s, 12 to 18 over 1.3 m and a throw, 4 to 22 m off; 2.6 m apart over 1.5 m, led 0.6 and flying from 0.7 s, it was too hard to get out of, and 3 to 3.4 m apart over 1.2 to 1.35 m, led less, too easy), which a shield takes and Absorb can't (`release-volley`, a generic in boss.lisp; src/warlord.lisp; art/boulder).

- The Harpy Queen has a dive flurry, a Move of her own every 15 s: one announced hang, then three dives back to back (four enraged), 0.3 s apart, each that strikes veering off to a clear side so the next comes from another angle. Breaking off one of its dives (the spear's counter) ends it.
- The Harpy Queen's downdraft holds the player low for 7 s, not 3.5, and stops their running as well as their jumping: run slowed by its 45%, they still went as fast as a walk.
- A boss's announced Move or Guard holds through pain in its wind-up: only a Strike can be interrupted by a hit (`holds-through-pain-p`), so a killing blow or a break ends the rest. The Harpy Queen no longer falls to every hit in her dive: a hit, the spear's counter included, breaks the dive off (its damage and stagger still count) and she pulls up; a break floors her for its length. She hovers level with a target standing on a ledge within 12 m. Before, the spear won every fight with her in under a minute: each dive met by a thrust downed her, and thrusts at her rise kept her under a ledge for good.
- A hunting flyer with no way on the nav grid to its target flies straight at it, up to 3 m at a time where the air is clear (`fly-straight`, flyer.lisp): the Harpy Queen landed on a cover block's top, an island since no cell beside the block fits her body, and stood there doing nothing while the player stood out of her dive's reach.
- A flyer knocked down or killed over a ledge's edge no longer falls into it and stays there (the Harpy Queen, downed by a Fire Bolt over the aerie's cover blocks, was stuck in one for good): its fall stops on whatever its body comes down on, as a walker's settling does, and one caught in a solid climbs straight out (`fall`, `lift-flyer`, `keep-height` in flyer.lisp).
- Boss fight (the debug menu's) puts a spear in the bag on key 4 besides the starting kit (`setup-scene`, main.lisp).
- The Black Knight's Rune circle no longer leaves a melee player an easy spot: a step aside from the circle under their feet kept them in sword reach. With its target within 4 m as it lands, it lays the circle round itself instead, 4 m out, striking 1.8 s later, and stands planted in it until then, so they must get out of reach as from its Shockwave (`rune-plant`, `lay-boss-circle` in boss.lisp, a ground circle a kind may lay its own way).
- The Black Knight's charge reads "Relentless charge" on the boss bar once its shield is cast aside, not "Shield charge" (`tell-label`, omens.lisp: a kind may rename its own move by phase).
- The Black Knight is no longer one build's walkover in each phase. In phase one a melee player stood at its back and jumped the Shockwave; now a target kept at its back within 2.5 m for 1.2 s makes it wheel round with the mace, a Move that strikes all round it (its turning blow, its own move, so every run's Black Knight has it whatever second power it drew). In phase two a ranged player had nothing to fear once its shield was gone; now its charge is relentless: always taken at a target 3.5 to 10 m off (no 30% roll), every 4 s, a run that misses wheels round and runs once more, and a wall no longer stuns it. Its charge stopped short of every lava groove after its turn, so it fights in a lair of its own, `arena-lists`, the chargers' pit with no grooves (its kit's `:room` NIL).

- The bosses' Shockwave strikes whole within three quarters of its ring (`*boss-quake-full*`, boss.lisp), fading only over the last 1.25 m. It faded from the boss's body out, so a player 3 to 4 m off, where its band starts it, took 5 to 9 of its 12 to 20: the Black Knight's dealt 21 over four waves and 53 over six in two fights. A raised shield never changed it (it is `:unblockable`); a jump still clears it.

- The Black Knight walks with longer steps in phase two, not quicker ones. Hasted and enraged it chased at 3.7 m/s on its 0.48 m stride, 7.7 walk frames a second: a sprint's cadence on a walking pose that seemed to get nowhere. Its stride now takes its walk's whole speed-up (`stride-scale`, a generic on `stride-length`, creature.lisp; `*knight-boss-stride-haste*` 1: its square root, 5.1 frames a second, was still too busy), and its walk without the shield its own strip's step (`*bare-knight-stride*`, 0.35 m, set by `apply-knight-look`): 3.9 frames a second, against 4.6 in phase one.

- The Arc Hierophant is no pushover up close or behind cover. Its static recoil blinks it away as the votary's does (6 to 9 m, kept to its side of the arena's walls; `recoil-spot` now tries more ways and distances, so one backed against a wall gets out), every 8 s at most (`*boss-recoil-cooldown*`, `recoil-cooldown`); it turns at 3 rad/s (was 2), so a walk no longer keeps behind it. A beam stopped on a pillar standing in water runs into the pool and strikes everyone in that water within 2.5 m of the pillar, behind it too (`stone-strike`, any votary). Its phase two, renamed Stone conduit (`:stone-conduit`, was Stone carries, which never struck anyone behind a pillar: its floor strike skipped bodies in water and needed a line the pillar blocked), strikes everyone within 2.5 m of the struck pillar's sides, wet or dry.

- The Rift Lord's Rift flurry comes from the start of its fight, two blinks, three enraged and 0.5 s apart rather than 0.6 (`flurry-blinks`, `flurry-beat`): its phase one at range was trivial, its rifts sidestepped. The lingering rifts are taken out again: they changed nothing.

- The Rift Lord's rifts that miss linger: one bursting on a wall or floor, striking no one, opens on the floor nearest where it burst for 6 s, a rift over a low curtain in its colour, and the player stepping into it is pulled, swapped or pushed as it would have done (`lingering-rift`, riftwalker.lisp; saved). Sidestepping still answers a rift, but every miss mines the floor. The three rifts' moves are functions now (`rift-pull-move`, `rift-swap-move`, `rift-push-move`).

- The Rift Lord's second power is Summon or the Rift volley (Shockwave dropped: it moved nobody, and pushed away a player its push already sends off): five rifts fanned, each a pull, swap or push drawn as it leaves (`boss-volley` giving `cast-fan` a function). From its phase two it also has the Rift flurry (Strike): the rift held up with a sign behind the player, then three blinks round them, a stab after each, the next spot's sign showing ahead (riftwalker.lisp; saved: `flurry-step`, `flurry-clock`, `flurry-spot`).

- A rift never puts anyone where their body touches a solid (`free-spot`, `spot-away`, `rift-spot-ok-p`): the nav grid ignores a step's height, so a summoned riftwalker's push put the player in an arena groove overlapping its rim, inside the floor slab, and collision pushed them out through it past the arena's walls into the void. Nor where the nav grid has no floor, or across a sealed arena's walls; a refused move is logged with a backtrace.

- The Archnecromancer's new moves have sounds of their own: the corpse burst's swell and burst, the bone prison closing and crumbling (the whole cage at once, `crumble-prison`), the grave-walk's sink and surfacing, and a necromantic summon sigil and burst (`summon-look`'s fourth and fifth values). Take 1 of each for now.

- The Archnecromancer's summoning sigils, their light and the flame bursting from them are green (`summon-look`, `tools/draw_summon_sigil.py --look grave`).

- The Archnecromancer doubles down on summoning: its second power is Summon, always, calling up skeletons
  (`minion-class`, `max-minions`: a boss's Summon may call something other than its own kind, and the
  Archnecromancer's cap, 5, counts every skeleton it stood up), no longer Skull barrage or Blink. Its phase
  two is two moves, replacing the grave rise: the **bone prison** (its phase-two power, Move), a ring under
  the player then a cage of 20 bone bars bursting up on it that stands 7 s, a bar broken in a blow or two
  opening a way out (`bone-bar`, new art from `art/prompts/bone-bar.txt`); and the **corpse burst** (its
  own move, Move), corpses round the player filling with green light, motes streaming into them at eye
  height so the tell shows looking straight ahead, then bursting for 14 to 20.
- Fixed: a fresh build of the game failed to load: the grave-walk's `walk-circle` subclassed `spell-circle`
  before spells.lisp defined it. It is in spells.lisp now.
- The Archnecromancer fights in a crypt of its own (`arena-crypt`, 5 × 5 cells): five biers 0.4 m high,
  sarcophagi and a middle pillar, two corpses laid by each bier (ten in all, against four before). And it
  grave-walks (Strike): a player within 4 m of it for 2.5 s, it sinks into the floor through a 1 s
  wind-up and comes up on the bier furthest from them, so a melee player no longer pins it to one spot. Its
  grave circle draws itself in round it through the cast and strikes as it goes; broken by a flinch, it
  stays and the circle fades out.
  Over run seeds 1 to 160, all 8 of its last levels placed the crypt on the first seed.
- Fixed: after any level build the weapons in hand, the hands and the hotbar's icons were gone. An effect
  sprite now faces the camera as it is made, and the HUD's sprites (effect sprites too) were turned edge-on
  with it; HUD pieces are left flat (`faces-camera-p`, fx.lisp and hud.lisp).
- The Archnecromancer exhumes (Move): while fewer than 5 corpses lie round it, every 16 s, three graves
  are ringed round the player through a 1.2 s wind-up (one under them, two either side; four in phase
  two), then bone spikes burst up out of each, 10 to 16 with no shield and the player held 1 s (the
  snare's hold, its root the boss), and each grave leaves a corpse for its raise. A boss power's mark may
  now be `(:points radius)`, a ring at each of its `mark-points` (omens.lisp); the snare's status bar
  takes a hold's own length (`:hold`).

- The Archnecromancer: its Skull barrage is cast at any range in sight, point blank too, as the other
  casters' volleys are (`barrage-band`, boss.lisp; the Harpy Queen's keeps its 16 m); its raise channels
  1 s, half its kind's 2 s (`*boss-raise-frame-times*`); and in phase two each raise stands two skeletons
  up at once (`raise-count`, `*phase-two-raises*`; the corpses beside the first are its `raise-extras`,
  saved, each with its own lamp).

- The Mother Root's ground circle is the Upheaval, not the Blood Ring: no glow, curtain or lamp, its roots
  churning under the floor instead, the earth cracking in a whirlpool at the rim and clouds of dust
  whirling round inside it, growing and rising as it winds up, then its roots erupting in a burst of dust.
  Its red look, then a green one, were lost on its own red carpet or out of place. New sounds: the
  churning loop and the eruption. A circle's spell may now have no aurora or lamp (`:none`).

- The bosses' grave circle is now a ground circle in each kind's look, as the volley is: the Black
  Knight's Rune Circle (its shield's runes, a cold blue curtain, black iron blades bursting up, a raised
  guard knocked down 1 s), the Storm Wraith's Thunder Ring (no sign, lightning crawling round it under a
  yellow curtain, a bolt down onto the middle and bolts racing out, shock, the player thrown up and out)
  and the Mother Root's Blood Ring (since replaced by the Upheaval, above; green ichor veins in a pale ring of root under a green curtain, since red was
  lost on its own red carpet; its snare roots bursting up, a drain
  that heals it, the blood torn out flowing over the floor to the bulb). Same size, wind-up, damage and
  no shield as before. `boss-circle`, and per-spell `circle-charge`, `circle-struck` and `circle-victim`
  hooks and `:aurora-colors` and `:circle-light` (spells.lisp); new signs (`tools/draw_boss_circles.py`),
  the blades' strip and three strike sounds. The augury shrines' window for it is now a neutral rune
  circle, so it gives away no kind.

- Every tornado now bends projectiles passing within about 4 m of its funnel, less further out, dust
  swirling round it as far: the player's Tempest, the gale wraith's and the Harpy Queen's too, not
  only the Storm Wraith's. Before, only a projectile through the funnel itself was bent.

- Storm Wraith, harder from range: its tornadoes bend projectiles passing within about 4 m of the
  funnel (less further out), dust swirling round them as far; it slips 2.5 m aside from a third of the
  player's shots fired from over 7 m off; and in phase two, against a player over 5 m off, catch and
  return (Guard): a 3 s shell of wind catches every projectile of the player's that reaches it, circling
  it, then throws them all back at the player. It raises the shell only with room round it, gliding to
  open floor first: against a wall the projectiles it caught burst on the rock. The gale front's wind
  pushes projectiles along its way, harder as its cast goes on (a Fire Bolt across it bends 13 to 33
  degrees halfway through) and hardest in the gust.

- Storm Wraith: a gale front, its own announced move (Move), cast while none of its tornadoes is up.
  Through a 2.5 s cast a wind rises across its arena, dust flowing on it round and over the lair's four
  blocks, leaving each block's lee empty, and a rising wind sound; then the gust lifts and throws the
  player downwind into the far wall or a block (about 18 damage across the arena) unless they stand in
  a lee. The galleries shelter nothing. It blows toward the doorway; in phase two from any side. The
  wraith rises out of the gust's way. Two new sounds, `gale-rise` and `gale-gust`. The aerie's blocks
  are 1.35 m high, over a jump. Flakes may be lifted by their wind (`wind-carry`'s fourth value), and
  `liquid-at` reads a flat array of the liquids' boxes: on a level of 83 liquids it took 2 µs a point,
  asked by every particle in flight each tick (1.7 ms a tick for 800 dust motes; now under 0.1 µs).

- Imps behind glass: each niche of the treasury and of the augury shrines (behind a lancet) holds an
  imp 30% of the time, its pack with it when it rolls one. It sees nothing through whole glass; once
  the lancet breaks it pounces out at the player, who can jump in to it. `behind-glass-p` keeps them
  out of the stranded creatures, so the kit check and the strict sweep pass. (A first try, a cultist
  behind a power window that smashed it, was reverted: it could never come out.)

- Storm Wraith: harder for a player who pokes it and runs. Its tornadoes move at 2.6 m/s and climb
  ledges up to 2.3 m, so the aerie's gallery is no refuge; its spark volley fires at any range in
  sight, point blank too (a boss's volley wants 4 to 14 m); and in phase two its twin
  tornado cuts off the way they run (ahead of them, else across from the first) instead of standing
  square to their side.
- Quicklisp's downloads are checked: the client, both dists' indexes and every library go over
  HTTPS through curl and are kept only if their SHA-256 matches `tools/ql-lock.txt`
  (`tools/ql-https.lisp`, loaded by `tools/setup-ql` and boot.lisp). Quicklisp alone fetched all of
  it over plain HTTP, checking archives only by size, so anyone on the network path could have
  swapped in code that building the game would run. `setup-ql` no longer uses the quickstart,
  checks `.ql/` against the lock each run and refetches one set up before; `setup-ql --lock` writes
  the lock afresh, for a dist bump or a new dependency.
- The Storm Wraith's twin tempest makes two tornadoes again: the second (`twin-tempest`) flanks the player
  5 m off instead of chasing them, so the two no longer run together within two seconds of rising
  (`flank-point`, vortex.lisp). The twin rises aslant or behind the player, or 3.5 m off, where a wall
  shuts out the spot to their side, which in a corner left it one tornado; and the wraith casts only with
  none of its own up, so a pair never comes three at a time.
- The High Acolyte's moves have sounds of their own: `backdraft`, `ash-step` and the loop `fire-ring`.
  The backdraft, ash step and ring all played the storm's ignite, and the ring burned in silence. Its fire
  beam keeps the player's beam sounds, first-person: placed sounds of its own were too indistinct.
  The backdraft and ash step are 12 and 10 dB up and full out to 10 m, as the ogre's landing is: at the
  level of the storm's ignite they were lost in a fight.

- The High Acolyte has a **fire beam**, kindled by the damage it takes (a spell's point counts 2, a
  blow's 0.5): at about four starter Fire Bolts' worth (five sword blows) it winds up (a Move) and holds a beam of fire up to 3 s, slow to turn,
  which Absorb can't take and a pillar or a raised shield can. Its phase two is now a **ring of fire**,
  not the grave circle: a 5 m ring of tall flames (the torch's flame strip) round where the player stood, 7 s, burning whoever crosses or
  stands in it.
- The nav grid no longer has cells with no headroom where a 45-degree wall or pit edge runs through a
  cell's centre (`solid-over-p`): the floor and ceiling questions counted a wedge touching the centre,
  `fits-at-p` didn't, so the floor under it got the wedge's bottom as a ceiling at its own height (480
  cells on one generated level). Flyers keeping under ceilings and the firestorm's fire column, which
  shrank to 1 m over a dry groove's diagonal end, read those as a ceiling at the floor. Over run seeds 1
  to 15 every level builds as before (layouts, creatures, pickups, warnings).
- The High Acolyte answers a player who keeps off: 5 s past 4.5 m (counted again only once they come
  within 3.2 m) and it winds up an **ash step** (a Move, the backdraft's ring round where it lands),
  bursts into ash, comes up 1.2 m from them and 0.6 s later bursts its backdraft in the same move, every
  12 s. A mage stood off pelting it with Fire Bolts and absorbing its volleys; at 9 m and with the
  backdraft left to its own trigger after a window, the step rarely came and the burst never.
- The High Acolyte's firestorm burns its whole 8 s once lit while the boss fights on (it held its
  hand out the whole time, throwing nothing), and nothing breaks it once lit (its wind-up still can): the +20 pain chance
  while holding a storm is the plain acolyte's only. A mage stood off holding Absorb and broke each storm.
- The High Acolyte answers a player who keeps close: 1.5 s within 3.2 m of it, on any side (behind it
  only, it never fired in play: it turns after a player at its back), and it bursts
  a **backdraft** (a Move, 0.8 s wind-up), a fire nova 3.5 m round it, 10 to 15 and a shove, every 8 s
  at most. It turns at 2.6 rad/s, not 2.2. Its back had been safe to poke with a sword all fight.

- The High Acolyte's fire volley has no range: it throws it at a player anywhere in its sight, point
  blank too (`volley-band`, boss.lisp, NIL for it; every other boss keeps 4 to 14 m). Up close it had
  skipped the volley every time and fought with cinders and storms alone.

- The High Acolyte has a lair of its own, `arena-pyre` (its kit's `:arena`), in place of the casters'
  sanctum, whose eight pillars left it no room to walk out of its firestorm: four pillars pushed out to
  the corners, each in a moat of grooves, and a broken ring of grooves in the middle, its sun wheel.
  At its turn they all fill with lava, about 45 m² against the sanctum's 11.

- The boss bar's row of powers no longer changes while a move winds up (it turned the power being
  cast to its omen's colour and moved the gold to the next): the cast line under it says what is
  coming. It changes again at the release.

- Sounds for the Winter Crone's new moves: `squall-rise` as her squall rises, `whiteout` (round the
  player, so it gives nothing away) as the whiteout closes in, `effigy-shatter` as a copy bursts apart.

- Every boss waits 1.5 s, not 2, after its window before its next power, and its window makes no sound
  (`boss-spent` is gone).

- Every boss has 15% more health (575) and deals 15% more to the player, whatever it hits with
  (`*boss-harm-scale*`, in `hurt-player`), and its window after a move is a quarter shorter (at least
  0.9 s, `*boss-window-scale*`), so a player it froze or threw has something coming.
- The Winter Crone's copies burst apart in ice as they die: frost bursts down the body, three times the
  chips and glints, a flash and a camera kick. Through the whiteout her rim and lamp go dark with it: they
  showed through the fog, and where she went.

- The Winter Crone's squall: from the start, at a player over 8 m off, a 0.8 s cast and a ring where they
  stand, then a whirl of wind and snow 4.5 m across for 8 s that follows them at 3 m/s. Its eye is calm;
  its wind pushes them round and swerves every projectile but hers crossing it once, 21° to 48°
  (`wind-kick`, a new generic in spells.lisp's winds). In her phase two being in it builds chill.
- The Winter Crone's effigies, in her phase two, first straight after her turn, then every 30 s: a whiteout
  closes in over 1.2 s (`*whiteout*`, the fog turning white and closing to nothing), she steps unseen to a
  spot round the player and three pale copies of her stand at others. All throw shards; the copies' only
  chill, and every shard gives Absorb its mana. She casts only shards, icicles and squall meanwhile, the
  copies showing her casts with her. A copy breaks to 24; her harm comes off a hidden pool of 60
  (`soak-damage`, a new generic `hurt` and `burn` ask); all copies broken, it ends; her pool emptied, they
  shatter and she breaks for 1.5 s. Her stagger meter stands still while they stand.
- The icicles' atlas is preloaded (`preload-hag`): a fresh game had every frame's render fail once they
  rose (Trial binds a creature's textures whatever its render does).

- The Winter Crone's icicles are a 3D mesh instead of a flat sprite: a field of faceted ice crystals,
  a 2.6 m core and twelve smaller clusters round it, in the ice caves' ice, lit by the lamps with a faint
  cold glow and lighter edges, growing out of the floor and going pale below half health (`icicle-mesh`,
  hag.lisp; three shapes made once and staged by `preload-hag`). The sprite's eruption and cracked strips
  are gone. Below half health it cracks, lines a texel wide a shade lighter than the ice, more and finer
  as it nears breaking. It stands 12 s (was 7). Broken, its crystals blast apart, tumbling and falling
  to the floor, with a flash of light. Its wind-up ring rises 2.6 m, twice as bright (a
  boss power's `:point` mark may now give its own `:height` and `:boost`, omens.lisp). Touching it now
  hurts anywhere along its body: the touch was a circle, the body a square, so a player stopped at a
  corner was out of reach; its body is 1.3 m to a side (was 1.5).
- The Winter Crone's phase two, Hoarfrost, freezes: her shards (12, 8 through a shield or swallowed),
  nova (35, 25), icicles (30, a touch 8) and blizzard (4 a second) build the player's chill (`add-chill`,
  player.lisp), 0 to 100, which slows the walk by up to 45% and full freezes the player solid for 1.5 s
  (no walk, look, blow, cast or drink; Absorb and beams dropped), then 2.5 s of guard; it drains at 20 a
  second after 6 s with no gain. A frost veil creeps in from every edge as it builds and glasses over
  while frozen (`:frost` veil, `tools/draw_status_veils.py`), and a chill icon leads the status row.
- The Winter Crone's new signature, the icicles: a ring and creeping rime under the player through a
  1.8 s wind-up, then a cluster of ice spires erupts (14 to 20, no shield, a throw out of the ring) and
  stands 7 s as a wall that hurts what touches it (6) and breaks to a full maul blow, three sword or spear
  blows or two Fire Bolts (fire does it double, `element-resistance`, magic.lisp). Her second power is
  now Shard Volley or Blink (Grave Circle was too like the icicles). New art: `art/icicles/sheet-2.png`.
- The Winter Crone's shards (`crone-shard`, her own and her Shard Volley's, aimed at the shins through
  the new `volley-aim-height`) knock back 5 m/s, and her nova's knockback is 6 (was 4): on her rime a
  hit slides you to its edge.
- The rime hag's rime field is merged into her rime shard: every shard is aimed at the shins, so one
  that misses a mover bursts on the floor where they stood, and from level 2 of a run every shard lays
  a rime patch where it bursts (2.5 m for 6 s; the Winter Crone's 3.5 m for 8 s), under the player
  too when Absorb swallows it. The field's ability, tell and aim are gone; `rime-field` names the shard
  for old saves.
- The rime hag's blizzard pushes everyone in it but rime hags round her the way it turns (`wind-push`):
  1.5 m/s², the Winter Crone's 2.5. A floor's grip takes it all; on ice, her rime among it, it slides the
  player and creatures round her, toward 1.5 m/s standing (the Crone's 2.6).
- Casters no longer back away from a melee player for good: after two steps back with the player still
  close, a caster stands its ground for 4 s and casts at point-blank (`backs-off-p`), and a caster boss
  never backs off. The Archnecromancer and the Winter Crone had spent a fight walking away, attacking only
  when an ability's timer came round, while the Imp Overlord, which never retreats, was the deadliest.

- Augury shrines (`src/augury.lisp`): an evil cult's shrines whose stained glass foretells the run's
  boss, with a lie. Each shows two bosses in lancets, the true one and a false one, and three second
  powers (the true boss's, the false boss's and a decoy) in an order of its own; every shrine of a run
  shows the same five, drawn from the run seed beside `boss-for-run`, the false boss as a run would draw
  one and decoys allowed to both, so the draw is symmetric and narrows the boss to two. Three blocks,
  `augury-nave`, `augury-sanctum` and `augury-gallery` (the windows in sealed niches or a gallery lit by
  torches, the room dark but for lava pits, cultists at the altar), placed by the generator after the
  altar room on levels 1 and 2 (`:augury-chance` 0.6 each, at least one a run; `:augury` in the level's
  entry, so saves from before keep loading). 18 new glass designs, one per boss kind and one per second
  power, and two slot designs a blueprint draws them with. `make-boss`'s draw is `planned-boss` now;
  shard pools are made only for the designs on the level. `tools/levelcheck` reports the augury, the
  shrines' windows and the boss built, and `--strict` fails a mismatch.

- A boss's enrage roar is new and as long as its turn (2.8 s: the hit-stop and the 2.5 s turn): a breath,
  then a roar of fury held through it, 6 dB up like its other cues. Every take of the old roar clipped,
  and so did seven of eight new ones; take 12 is take 6 with its ten clipped runs (3 samples at most)
  rebuilt by cubic fits and the whole take put 1 dB under full scale.

- The room's turn at half health has its sound, `arena-turn`: a grinding rumble, a gust and a low boom
  (take 1 of 3, cut under 120 Hz, since every take was nearly all sub-bass, and 12 dB up), one for every kind.

- A boss's enrage roar (and the room's turn, when its sound is made) carries at full volume to 16 m, as its
  omen cues do, so it isn't lost under the combat music across the arena.

- The death screen names a boss without "the" in front of its name ("Killed by Miredam, Mother Root";
  "the Winter Crone" when it has none), and any other creature by its kind's title, elite or not
  ("an elite gale wraith", where it said "an elite wraith"): `killer-phrase`. The death and victory
  screens are 560 wide, not 440: measured over all 396 boss names and every kind, 143 overran their row.

- Bosses roar with poses of their own: each of the eleven has a generated front-only roar strip
  (gathering, then two roaring frames that take turns), played through its turn at half health in place
  of a borrowed attack frame (kit `:roar (STRIP :front)`, `roar-frame`).

- Bosses: three kinds' own lairs, by their kits' `:arena`: the Arc Hierophant's `arena-shallows` (pillars
  standing in shallow pools, where its beam strikes harder), the Winter Crone's `arena-ice` (an ice cave
  with frozen ponds and ice columns) and the Mother Root's `arena-hearth` (bare stone and fire pits of
  lava its roots and burrow stop at). Fixed `run.lisp`'s docstring, which the slice 7 commit broke with
  an unescaped quote. Over run seeds 1 to 100 at depth 4 every arena still fits and is reached first time.

- Bosses, slice 7: a lair by trait. Three new arenas, as big as `arena` with the same doorway:
  `arena-pit` for the leapers and chargers (Ogre Warlord, Imp Overlord, Black Knight; a new `:charger`
  trait), `arena-sanctum` for the casters (High Acolyte, Archnecromancer, Winter Crone, Arc Hierophant,
  Mother Root) and `arena-aerie` for the flyers (Harpy Queen, Storm Wraith); the Rift Lord keeps `arena`.
  `boss-arena` picks by kit `:arena`, then traits (`*trait-arenas*`); the run's last level and the debug
  level draw the boss before placing its arena (`level-boss`). The last level of every run changes, so a
  save made there before this is refused as changed. Over run seeds 1 to 100 at depth 4 every arena fit on
  the first seed and could be reached.

- A guttered arena (the Archnecromancer's, Storm Wraith's, Rift Lord's, Harpy Queen's phase two) is
  much darker: its torches fall to a tenth of their light, and the ambient light to 0.35 of itself
  (`*ambient-scale*`, lights.lisp), which was what kept it bright before.

- Save and exit's sound is the quill's scratch alone: the bell after it sounded like a system error.
  A clip's pick takes `end=` (tools/make_sfx.py, kept by the picker), cutting its take there.

- A boss's turn at half health shows: it holds a roar pose of its own (a frame of its attack or cast
  strip, its kit's `:roar`), swells and shakes, a crimson curtain rises round its feet and bursts out
  across the arena as the room turns, with dust and a full camera kick (the view rumbling through
  the roar), and the message line says it is
  enraged. Before, it stood idle for 2.5 s with only its rim changing colour.

- The arena's grooves are shallower (0.25 m, 0.15 m of lava) and less rectangular: west and east a
  channel with 45° ends that bends toward the middle, north and south a pointed diamond. And a leap
  ignores a step's worth over its feet near either end (`arc-lift`, ogre.lisp), as a walk does: an imp
  standing in a groove, as wide as its body, had every pounce refused at its first point in the air.
  For players: *imps no longer get stuck in a boss arena's grooves; leapers take off from pits and
  ledges' feet as they should.*

- Slice 5 of the boss plan: phase two turns the room. At half health the boss stops for 2.5 s: it
  roars, can't be hurt, and takes a crimson rim for the rest of the fight; then its phase-two power
  comes first, slow as a first use. The arena turns by its kit's `:room`: the ogre's, imp's,
  acolyte's and knight's arenas fill the four new dry grooves with lava (the nav grid marks them, so
  walkers keep out), the necromancer's, wraith's, riftwalker's and harpy's torches gutter to a fifth
  of their light, and the Crone's hoarfrost is her rime. Enraged, a shown power may chain straight into
  the next shown one (rare: their cooldowns). Saved (`:arena :turned`), turned back by a reset. New:
  `src/turn.lisp`, a blueprint's `groove` action (`groove_` meshes, `*grooves*`), `remove-liquid`, and
  `add-liquid` and `add-map-piece` return what they made. The `arena-turn` sound isn't made yet. For
  players: *at half health a boss stops to roar, untouchable for a moment, and its arena turns against
  you: lava floods the channels in the floor, or the torches gutter low.*

- Three boss bugs from the grammar's review. The Rift Lord's call keeps to its side of the
  arena's walls, so it no longer pulls a monster from outside into the sealed arena. Summon counts
  only the minions it made: the Archnecromancer's raised skeletons no longer fill its cap, and only
  a boss's own summons die with it. And bosses answer where the player stands, never a press
  (rule 5): the Rift Lord pushes a player on top of it whatever they hold, the Black Knight's charge
  isn't drawn by a raised shield, the High Acolyte's firestorm and the Winter Crone's wariness aren't
  set off by Absorb held at them (cinders and shards swallowed still count). Ordinary monsters keep
  all of it. For players: *the Rift Lord no longer brings monsters in from outside the arena; the
  Archnecromancer's raised dead no longer stop it summoning; and no boss reacts to your shield or
  Absorb merely being held up.*

- The Black Knight has art for its phase two. For players: *when the Black Knight throws down its
  shield it really does: it fights on with its mace in both hands, charges horns first, and its
  shield lies on the floor where it fell.* A shieldless turnaround and walk, attack, flinch, charge and
  death strips (`data/sprites/knight-bare/`), swapped in by `sync-boss-look` from its powers, so a load
  puts the right look back.

- Each boss kind is one boss with a kit (slice 3 of the boss plan). For players: *every boss has a
  name and its own fight: a signature move, a second power that changes from run to run, and at half
  health a power of its own: the Ogre Warlord sends a line of quakes at you, the Black Knight throws
  down its shield and speeds up, the Harpy Queen pins you low with a downdraft between her dives, the
  Archnecromancer raises the dead lying in its arena (warded while they stand) and later sinks into the
  floor to rise under you, the Storm Wraith raises two tornadoes at once, the Rift Lord trades places
  with its minions, the Winter Crone freezes the whole floor, the Arc Hierophant's beam electrifies the
  floor at the foot of whatever stone stops it, and the Mother Root grows for good and burrows three
  roots abreast. Volleys come in the boss's element, and blows from behind hurt most bosses more.*
  - Kits are template data (`:boss :kit`, `:names`); `pick-boss-powers` is gone. Kind, second power
    and name come from the run's seed (`boss-for-run`), so the last level's layout no longer depends on
    the boss's draws: run seeds' last levels change once (depths 1 to 3 are unchanged), and a save made
    on a last level by an older build is refused as changed.
  - The Black Knight no longer leaps; a load skips saved slots whose accessor no longer applies.
  - Summon keeps at most three minions alive; each slain drops a mana shard, four a fight. Every boss
    turns at its kit's speed; walkers take 1.25× from behind.
  - New mark kinds (`power-mark`: a ring at a point, a line of rings, rift signs), `power-tick`,
    `boss-enraged`, `hasted-p`, `holds-powers-p`, `boss-warded-p`, `dress-arena`, `draw-sink`; the
    player's `pinned`; the bloodroot's `side-burrows`; `tools/boss_grammar.sh` sweeps kits.

- A boss can be broken (src/stagger.lisp; slice 2 of the boss plan). For players: *a thin gold bar
  under a boss's health fills as you answer its moves well: a shield bash or spear sweep as it winds
  up, the spear against its leap or charge, a full maul blow or overcharged spell, Absorb taking its
  projectiles, blows while it stands spent after a move; filled, it reels for a few seconds, its guard
  and ward down, taking half again as much damage.* Each break makes the next harder, and it can't be
  frozen or broken again for 2 s after one. The fight log records the breaks; the new `boss-break`
  sound; saves keep the meter (older saves load with it empty).

- A boss's Blink flashes a rift where it leaves and where it arrives, not the Fire Bolt's burst, matching the rift sign that marks where it will appear.

- The boss's omen cues carry across the arena: full volume to 16 m, 6 dB louder, and generated again as magical whooshes, loud at once and bright (1 to 6 kHz, where the combat music is 10 dB quieter than below), since the low swells were lost under it.

- Bosses fight by a grammar (src/omens.lisp; slice 1 of the boss plan). For players: *every boss move
  now warns the same way: its glow turns red (move away), blue (block or dodge) or green (interrupt
  it), a rising sound plays, the bar names it, and ground strikes are marked; the first time each
  move comes it is slower, and after each the boss stands spent for a moment. Its powers come in a
  fixed order, shown on its bar, the next in gold, and its bar shows from the arena's doorway.*
  - An announced move is a boss power or one of its kind's own its template's new `:tells` names.
    Its wind-up runs at a fixed pace, at least 0.8 s, 1.5× the first time, whatever Haste and enrage
    do (they made 0.8 s 0.52). After it, a window of at least 1.2 s (`spent`), then 2 s before the
    next power (3 s after any first use). Moves are latched at their start and release and ended in
    the tick, so a dive that ends as it aims and a leap in flight are seen.
  - Powers come in the order drawn (a rotation), each waiting up to 3 s for the player to stand in its
    band (near or far), then skipped. The kind's own moves wait only for the window: with the gap
    they would never have fired. One area strike pending and one standing field at a time; minions
    hold their specials while the boss winds up.
  - Fixed on the way: a power took the kind's last ability's predicates (a Crone's volley after her
    nova showed the nova's gather, with its pain bonus); enrage cancelled the move in progress and
    zeroed the gap, and now waits for the move to end; the Rift Lord no longer blinks on a hit or
    evades projectiles, nor blinks in a window; the Rift Lord's undrawable Leap is left out of its
    rotation; the votary's recoil bursts only outside a wind-up and window.
  - New sounds: `boss-gather-move`, `-guard`, `-strike` (each a generated take reversed, since the
    generator gave only falling takes for a 1 s swell) and `boss-spent`.
  - A fight log, `boss-fights.txt` in the user directory, one record a fight: seeds, kind, powers,
    time, damage dealt by weapon and spell, damage taken by source, moves, enrage time, result.
    `*damage-source*` carries what dealt damage; statuses keep their `origin` (saved, optional).
  - `tools/boss_grammar.sh`: every allowed power of every kind alone, in pairs and enraged, run
    faster than real time in the game, checking pace, windows and overlaps.
- Encounters before the town: on a level before the settlement, at most one meeting with a faction's
  people. A captive held by monsters (free them for their faction's thanks and a gift in town, or
  kill them for their purse); a captive held by a rival faction's camp (pay the ransom, fight the
  camp, or walk away, which the camp's faction likes and the captive's doesn't); a dead courier's
  letter (deliver it sealed, read it to find a cache of the addressee's on a later level, or sell it
  to a rival); a faction's cache; and two rival patrols fighting, whose survivors thank whoever helped
  them win. Factions know their dead: killing their people anywhere costs standing. New art: the
  captive (generated, recoloured per faction), the letter's icons and pickup.

- The factions follow the player down. On each level below the town, a faction that hates the
  player (or whose people they murdered, or whose quarter they plundered) sends three guards to
  hunt them; one that trusts them leaves a waystone cache of supplies; one that honours them leaves
  two guards holding a room, and killing a monster beside them earns their standing. At the boss,
  the faction that stands highest with the player sends a champion to wait inside the arena's
  door, and every faction that hates them stands two guards with the boss; both wake as the gate
  drops. What came is said on arriving, a line at a time. Waystone caches have sprites of their
  own (`tools/draw_loot.py`).

- **Saves from earlier builds won't load** (`*save-version*` 6): the town has new townsfolk and
  pickups, and saves keep both by index. The release with this is a minor version.
- Forks in the town. Each quarter has a guard in its faction's tabard, who takes up a crime against
  the quarter. Each keeper has a job that harms its faction's rival (lift the Temple's offering,
  take the Company's ledger, find the Company's contraband in the wing), and a theft the watch sees
  is a crime. The council's reliquary can be claimed, given to a quarter not holding the watch, or
  kept and opened for a full restore. Raids go at the quarters in turn, and holding a quarter
  through the siege earns its faction's standing; a quarter whose keeper and guards the player kills
  is plundered: its faction hates them, its rivals thank them, and the keeper's purse drops.
  New item icons and pickup sprites for the offering, the ledger and the contraband
  (`tools/draw_item_icons.py`, `tools/draw_loot.py`).

- The contested town: every town has all three factions. The priest keeps the Ashen Temple's
  temple, the trainer the Deepwardens' yard, the shopkeeper the Free Company's market; the faction
  drawn holds the watch (the quest-giver, the guards, the commoners) and its rule. A keeper's prices,
  refusals and boons go by the player's standing with its own faction, shown in the talk panel and
  the E prompt. A blow at a quarter's people costs with that faction as well as being the watch's
  crime. Rivals: every standing gained costs half as much with each rival (the Free Company against
  the Temple and the Deepwardens).

- Reputation moves only through deeds (`*deeds*`, `do-deed`, settlement.lisp), a ledger carried down
  the stairs and saved (the player's `deeds`; an older save has none). New deeds: a raid beaten off
  with the player's help (+3 each), the siege broken by the player (+15), and on leaving the town,
  the rule kept (+5), a held gate abandoned (−15) or a job left undone (−5); a murder costs −10 more
  even where no watch counts it. Standing has steps: hated townsfolk refuse all but the shop, at
  ×1.5; distrusted gets no warning before a fine and no blessing; trusted gets the faction's boon
  (a free blessing, the Company's back-room item, the Wardens marking the next level's stairs on the
  automap); honoured gets its best service free once. Each change is said on the message line, the
  inventory panel shows the standings, and the death and victory screens tell the deeds.
- A necromancer's raised skeletons no longer raid a besieged town: raised from the same bones again
  and again, they kept the siege from ever breaking.

- Fixed the weapons, shield and hotbar icons vanishing after a new run, a load or a reset with
  the player facing anywhere but north. They are effect sprites, which since the flask's merge face
  the camera as they are made, so they were turned edge-on to the screen. A HUD element is now put
  back flat as it is made.
- A sword or spear blow that lands kicks the weapon's sprite back against the blow (the slash 7
  art pixels right and 3 up, against the cut; the thrust 8 down the shaft), held through the hit-stop and
  eased back over 0.08 s, so a hit no longer looks like a miss in the hand. The view doesn't move.
  Half as much on a wall, half again off a knight's shield; the spear's counter keeps its jolt frame
  alone. Data on the blow (`:sprite-recoil`), so another weapon opts in with a line. A sword blow
  that strikes something also skips its follow-through frame, holding the frame where it struck
  instead (`:stopped-frames`), so a hit stops dead and a miss sweeps through; a spear
  thrust that strikes holds full extension through its pull back; the swing's timing
  doesn't change.
- The HP, MP, SP and AIR bars show what was lost: the span lost stays in a pale tone of the bar's
  colour for 0.4 s, then drains to the value a whole art pixel at a time (`update-bar-trail`,
  hud.lisp; a second loss holds it again, a gain cuts it back, steady spending such as running shows
  none). An action refused for want of mana or stamina blinks what is left of its bar three times,
  at least one art pixel so an empty bar blinks too (`refuse-for-want`, player.lisp): a fizzled
  cast, a beam or Absorb run dry, an overcharge or maul charge that can't grow, a jump, the maul's
  press, a sweep or earthshake (with the `refused` sound), and the shield giving way for want of
  stamina. Two uniforms more in the `hud-bar` shader.
- Damage shows where it came from: a blow lays a band of blood red on the screen's edge facing its
  source, along a rounded oval, ahead at the top and behind at the bottom, sliding round as the
  player turns, deeper and stronger with the damage and never faint for a source out of view; up to
  four at once (`pain-veil`, hud.lisp, a pain tile added to the veils' strip). The full-screen pain flash is
  fainter for such a blow, 0.12 at 8 damage or less (it was 0.4 for every hit), whole at 25; the
  killing blow and harm with no direction (lava, drowning, burns, crashes) flash as before. The
  firestorm and the wildfire patch now pass the player's feet as where their harm comes from, since
  it is underfoot.
- A low-health warning (`src/low-health.lisp`): at a quarter of the player's most health or less, a
  heartbeat (the new `heartbeat` clip, one-shots timed by the code) quickens from about 78 to 125 a
  minute as health falls, an oval of clotted blood darkens the view's edges and swells on each
  beat, thin at the middle of each side and deepest in the corners (a tile of its own, `tools/draw_heart_veil.py`), and the music dips to 0.7.
  It goes off over 30%, so it doesn't flicker at the line, and only shows in play. Settings has a Low
  health warning toggle for it.
- Hit-stop freezes the world only when the player sees what caused it (`hit-stop`'s source,
  `player-sees-p`: in view and in a clear line): an ogre landing behind the player, a blow from
  behind, a knight crashing out of sight no longer freeze it. A killing melee blow by the player holds
  it `*kill-hit-stop*` (0.10 s, against a hit's 0.06; 0.14 for a creature of 100 health or more).
  A first-person kill thud was tried and dropped: the classic games confirm a kill with the death
  itself.
- Sound plays straight through ALSA on Linux with no sound server (GitHub issue 3). It was meant
  to already, but cl-mixed's ALSA output took a memory fault whenever ALSA's default device opened,
  and the game fell back to silence. `src/audio.lisp` chooses the output on Linux (PipeWire,
  PulseAudio, ALSA, none) and has an ALSA output of its own: a 100 ms buffer, integer formats for
  cards that refuse float, `default` then `sysdefault`, and a lost device going quiet instead of
  hanging the sound thread. `HEXMAW_AUDIO` and `HEXMAW_AUDIO_DEVICE` force a choice; `hexmaw check`
  names the output.
- The main menu has its music and sounds at launch. Trial sets up the first scene inside `main`'s
  `initialize-instance`, and the sound server started in an `:after` method, so `add-sounds` made no
  voices and no music track was allocated: the title screen was silent until a level was built.
  `start-sound` now runs in an `:before`.
- The tornado is a consumable: the Scroll of Tornado (`:tornado-scroll`), read from the quickslot
  (Q), raises it where the aim meets the floor for no mana; one scroll, one tornado. It is no longer
  a rune (`*loot-spells*` is empty); levels 2 and 3 each hold a pickup of two, the shop sells one, and
  an older save's tornado rune becomes three scrolls (`migrate-tempest-runes`).
- New consumable, the wildfire flask (Hexen's flechette, `src/flask.lisp`): Q throws it on an arc; it
  bursts in green fire, 14 to 20 over 2 m, hurting the thrower too (`*self-harming-spells*`; death
  reads "your own fire"), breaks windows, and leaves the ground burning 7 s (a `fire-patch` skin):
  6 a second to creatures in it, half that to the player, melting rime and burning bloodroot carpets,
  which frees a snared player. Levels hold 2, 3 and 4 of them, the settlement 1, and the shop sells
  them. The warrior's ranged option and answer to the bloodroot.
- A GLFW error the game can live with no longer freezes it: one from reading a clipboard another
  program owned in a format GLFW couldn't take as text (X11's FORMAT-UNAVAILABLE) stopped the main
  thread in the debugger as the window got focus back, and in a build it would have ended in an
  error box. `launch` logs such errors and carries on (`*passing-glfw-errors*`); a window that can't
  be made still fails.
- Reading the clipboard through Trial (`(clipboard context)`) returns instead of waiting for ever:
  Trial's GLFW backend waited on the request's argument where its input loop marks the type.
  main.lisp redefines its `await-event-queue`. Nothing in the game read the clipboard yet.
- Resuming from the pause menu no longer turns the view: the first mouse move after the mouse is
  captured only resyncs (`look-resync`), since GLFW starts the locked cursor's virtual position
  afresh while Trial kept the last one, and that move's delta was a long turn.
- A wildfire flask that lands in water, deep or shallow, is doused: no burst, no explosion, no
  fire (`projectile-doused-p`), but a splash with a puff of steam on the surface (a generated
  animation), droplets (the `:water` spark ramp) and a `flask-splash` sound. No skin lies on deep water's surface any more, which
  the nav grid counts as a floor: the burning ground and the rime hag's rime both lay on it.
- The quickslot takes consumables as well as potions (`quick-kind-p`, `use-item`); Q's action is
  "Use quickslot".
- An imp's theft takes any consumable from the bag, a potion, scroll or flask, its kind drawn at
  random from those held, no longer the quickslot's first; wandering imps also lift flask and scroll
  pickups. An imp keeps how many it carries (`stolen-count`, saved), so a scroll taken from the bag
  drops as one, a scroll pickup's pair as two.
- Skin kinds may glow (`:glow`: bright green texels unlit, flickering) and set how far up walls they
  climb (`:wall-height`). New spark ramp `:wildfire`.
- The shop's selling has a page of its own: with four goods the panel ran off a 720-row screen.
- The debug level's key 4 is empty (the tornado rune was there) and the bag starts with 5 flasks and
  5 scrolls (`*debug-starting-items*`); a starting kit entry may be NIL.
- Art: the flask (pickup and tumbling flight), its burst and the burning pitch texture generated;
  the green flame is the torch's turned green; the scroll's pickup and both icons drawn. Sounds:
  `flask-throw`, `flask-flight`, `flask-shatter`, `fire-patch-ignite` (the spell-secondary branch's
  prompt) and the `fire-patch` loop. The flask's burst was made again with more weight (a punchy
  mid-range blast, not sub-bass, take 8 at +10 dB, picked by ear), and is heard at full volume to 10 m. Under it the
  fireball's own boom plays, `flask-explosion` (take 6 at +12 dB, picked by ear; full volume to 12 m).
- Levels' pickups are scattered differently (the flasks and scrolls take spots), so saves made
  before this are refused as changed.
- **Saves from earlier builds won't load (`*save-version*` 5), so the next release is a minor
  version, 0.2.0.** At launch the game deletes their `slot-1.sav` .. `slot-3.sav` and `quick.sav`
  (`remove-old-saves`).
- Saving is a roguelike's. A new game is a run with a save of its own (`run-<n>.sav`), written by
  the game as each level is reached (the first and the settlement too), on the pause menu's Save
  and exit, and however the game is quit, the window's close button included. Death deletes it at
  the killing blow, and victory deletes it. A crash keeps the last save written.
- Loading is off the death screen: no Quickload or Load game rows there, and no F9. Quicksave,
  Quickload (F5, F9), the three slots and the pause menu's Save game and Load game are gone; a
  settings file that still binds those actions loads, without them.
- The main menu has Continue (the run played last), New game and Load game (every run's save,
  six a page). A save begins with a small header, so listing them doesn't read the runs.
- In development saves are the checkout's own (`saves/`, gitignored), so test games don't touch
  the player's runs; `settings.lisp` stays shared in the user directory. The self-test and Boss
  fight never save.
- Load game has Delete beside every run, behind a question, so abandoned runs don't pile up. A
  failed delete says so.
- A save that can't be loaded is shown in Load game, greyed with the reason, and never hidden,
  overwritten or restarted: picking it says why and offers Delete (`save-problem`). That covers
  another version, an unreadable or damaged file, a level that no longer rebuilds the same or at
  all, and state that won't restore; the last three return to the main menu. Such a save used to
  start its level fresh, and an error while building one was not caught.
- `uiop:delete-file-if-exists` reports a failed delete as no file; saves are deleted with
  `delete-if-there`, so a failure is logged.
- Closing the game while a level is built waits for the build and then saves (`*quit-patience*`).
  Trial gave the game thread a second and then signalled an error, which skipped the save: a
  build exited on it, and in development the game hung in the debugger.
- `*level-seed*` no longer changes the seed of a run that has a save: set while one was played or
  loaded, it was written into the save, which then didn't restore.
- Rime hags no longer spawn in a room with lava: the eight blocks with lava and monsters spawn
  `any-rime-hag`. Her weight in the pool goes from 1 to 1.7 on level 1 and 1.5 on level 2, which keeps
  her as common as before (1.78 and 2.0 a level over run seeds 1 to 60); layouts are unchanged.
  **The next release is a minor version**: a save keeps its pool's weights but not its blocks, so one
  from before this on level 1 or 2 mostly builds other monsters or pickups (105 of 120 levels swept)
  and can't be restored (`save-matches-level-p`); with the roguelike saves' `*save-version*` 5
  those saves don't load at all. The player changelog must say so.
- Sound no longer carries through walls (`src/hearing.lisp`). A positional sound is heard by the way
  to it through the rooms' portals: as loud as that way is long (faded out from 36 to 50 m of it,
  where it used to stay at -16 dB however far), from the side of the doorway it comes through, and
  low-passed by how much of a detour the way is. Ambient loops pick their sources by the way and
  fade over the last quarter of their reach. On run seed 41's level 3 a waterfall 7 m behind a wall,
  142 m of walk away, was recorded at -15 to -17 dBFS before and is silent now; one 6 m off round
  a corner (10 m of way) is 3.5 dB quieter with 26 dB less of its share above 4 kHz. A water
  doorway's portal reaches down through its channel for sound, so swimming under one doesn't jump.
  A level of 60 portals costs 10 to 50 µs a tick, nothing allocated, no measurable change in frame
  time.
- A looping sound turned down to exactly 0 no longer stays silent for good (the room tone, after
  the first dive): libmixed takes a new volume only at a zero crossing of its output, so voices
  are given at least -80 dB (`*silent-volume*`).
- Monsters are templates, as the weapons are (`src/monster.lisp`, `define-monster`). What a kind is
  (turnaround and strips, stats, abilities and their first cooldowns, sounds, resistances, what it
  teaches, kill gold, its elite and its boss) is one definition in its file, and its class keeps only
  its behaviour's state. `define-creature-sounds`, the `<kind>-abilities` functions, the per-kind
  `stage` and wind-up methods, `*element-resistances*`, `*kill-gold*`, `*elite-kinds*` and
  `*elite-trait-denied*` are gone; `*boss-kinds*` is the kinds alone, in the seed's draw order. The
  art audit reads the strips' sizes from the templates. Nothing changes in play: levels, numbers and
  fights came out the same, and class and saved-slot names are kept, so saves load as before.
- The riftwalker drops 12 gold when killed, as much as the gale wraith (40 health to its 45, both from
  level 2 on). It had no amount of its own and dropped the default 5, less than a harpy. Its elite
  drops 12 too and the Rift Lord still 120. Saves load as before.
- Reloading a file that defines assets, and `reload-system`, carry the run over where they used to
  start the level over with a fresh player: the run is recorded in memory before the file loads and
  the rebuilt scene loads it (`kept-run`, save.lisp), writing no file. `tools/hd reset` still starts
  the level over, and so does an edit that rebuilds another level: the run then saves apart, its
  file left as it was, and nothing is refused. `reload-system` waits up to 180 s for the compile: past 30 it gave up and never
  rebuilt the scene.
- A save outlives a change to a monster's `max-health`: it keeps what the level's pickups were
  budgeted by and each creature's most health, so the pickups don't move and a wound keeps its
  share. One its kind lost an ability of, or gained one with a first cooldown, loads too. Saves of
  version 5 written before this have neither key and load as before, without that protection.
- A load no longer adds a second sigil over each altar (one more with every save and load): the
  sigils were saved among the effects in flight. Saves that hold them load without them.
- The reload hook works in a worktree's session, which runs the main checkout's copy of it: that
  copy took only main's own files and exited silently for a worktree's. It finds the edited file's
  checkout and reloads only into a game run from there, so a worktree with no `.eval-port` can't
  reload into the main game. It takes effect once master has it.

## November 21, 2026 v0.1.2

- Killing a rime hag (or an arc votary, a bloodroot) before you know its element no longer freezes
  the picture when the level placed no glyph of that kind: its dropped glyph's texture was never
  loaded, so drawing it failed every frame while the game ran on underneath. `preload-pickups`
  loads every kind that can drop in play (`dropped-kinds`: what imps steal, every glyph, and kill
  gold the bag can't hold). Nothing else spawned in play was found unloaded: every effect
  animation and image not loaded on a generated level belongs to a creature, townsperson, block or
  pickup placed as the level is built, which stages its own.

- What the player's weapon is doing is a `wield` (player.lisp) the player holds: the swing, charge,
  second blow, guard and jolt timers moved off the player's own slots, reached by the same
  accessors, so saves keep their names. `spear-jolt` is `weapon-jolt`; an older save's is read
  as it (`*renamed-saved-slots*`, save.lisp).

- A weapon in the bag is an instance of its template, a `weapon-item` (weapons.lisp) holding its
  enchantment: a stack is `(:sword 1 #<weapon-item>)` (`make-weapon-stack`), saved as
  `(:sword 1 (:weapon-item :sword ENCHANTMENT))`. An older save's `(:sword 1)` or `(:sword 1 SPELL)`
  gets its item on loading and on the stairs (`migrate-weapon-items`, `stack-item`); a found
  weapon is copied with `copy-stack`. Saves from before this load as they did; a save from this
  build won't load in an older one, so `*save-version*` stays.

- A weapon's item entry, icon, loot sprite, forge noun and whether levels hand it out come from its
  template: `*item-kinds*` lost its sword, spear and maul lines (`item-property` reads
  `template-item-entry`), `*loot-weapons*` is `loot-weapons`, and the forge, the tooltips and the
  Deepwardens' rule ask the template or its guard (`guard-sink-p`, the shield by its name) instead of
  naming `:sword`, `:spear`, `:maul` and `:shield`. Over run seeds 1 to 30 every level's loot is
  the same item, enchantment and spot as before.

- The weapons on screen are one class, `weapon-sprite`, one made for each template with a strip
  (`add-weapon-sprites`), and the shield a `guard-sprite`, one for each guard; the `sword`,
  `spear`, `maul` and `shield` entities, `add-sword` and its siblings, `held-weapon`,
  `idle-frames`, `swing-first`, `weapon-aim` and `shield-frame` are gone. A sprite's frame comes
  from its template's `:frames` (`weapon-frame`, `blow-frame`; a `charged-blow` shows its
  charge). `*weapon-sprites*` is keyed by weapon and guard name. Screenshots of every weapon and
  move match master's.

- What a weapon does is its blows' classes (`thrust`, `charged-blow`, `bash`, `sweep`,
  `earthshake`) and its template's: `weapon-attack` and `weapon-alternate` (the hands a
  `hands-template` that casts), `start-blow`, and `swing-strike`, `swing-miss` and `bash-strike`
  specialised on the blow. The `case`s on the weapon's keyword in `player-attack` and
  `player-press` are gone, `maul-heaving-p` and `maul-speed-scale` are `heaving-p` and
  `heave-speed-scale` (any blow with a speed, or a charge), `update-maul-charge` is
  `update-blow-charge`, `maul-lerp` is `charge-lerp`, and the tooltips are each blow's
  `blow-lines` and `second-blow-lines`. `shield-facing-p` asks for a guard. Nothing plays
  differently.

- Weapons are templates (`src/weapons.lisp`): `define-weapon` holds a weapon's numbers, frames,
  icon, sounds and moves, each move a `blow` (its frame times, hit frame, reach, arc, damage,
  knockback, stamina, sound, wall strike and tip), and `define-guard` the shield. The sword's,
  spear's and maul's `defparameter`s, the keyword generics (`swing-frame-times`, `swing-reach`,
  `bash-frame-times`, `guard-raise-time` and the rest) and the tables `*weapon-sounds*`,
  `*wall-strikes*`, `*weapon-tips*` and `*weapon-icons*` are gone into them. `wall-strike` takes a
  blow. Nothing plays differently.

- A save from before the weapon on screen was saved (`held-rune`) takes what its wanted hotbar
  slot holds in hand on loading (`settle-held`), as it did before: with that slot empty it had
  loaded with the casting hands up and no spell in them.

- Rime laid with no floor under it (a frost patch struck high over a drop) ends in the same
  jagged frosted top as any other on the walls: the drawer measured the top from the patch's
  floor height, 1.25 m above where its wall cells end, so the cut never reached them.

- A saved frost patch keeps its freeze duration. Loading places it back underfoot, and
  renewing it can freeze creatures again.

- A level keeps the run entry and generator settings it was built from (`*level-entry*`,
  `*level-generator-settings*`): its rules in play (`depth-scale`, `level-ability-p`), its
  rebuild check, its loot and a save read those, never `run-levels` again, so changing
  `*settlement-override*` or `*run-levels*` mid-level no longer changes the rules of the level on
  screen or what its save describes. Replaces the combat-rules cache, which also called
  `current-run-seed` every creature tick.

- Quicksave and Quickload respond to mouse buttons assigned in Controls.

- Projectiles in a save remember who first fired them, including after a reflection, so
  absorbing one after loading returns the right mana and its shooter reacts.

- Buying, selling and looting potions at the settlement act on the potion named on the button.

- Loading during a weapon switch keeps the weapon and rune in hand until the queued switch
  completes. A saved melee swing or bash finishes with the weapon that started it.

- `release.yml` keeps its archives and reports 3 days instead of 30 (a public repository's
  artifacts don't count against the account's Actions storage, and three days still cover the
  itch job's approval).
- The chapel's facade runs wall to wall in dressed stone: its two end cells were rock, a slice of
  cave between the front room's brick and the facade.
- Lightning draws after the sprites (`late-rank` 0.45 on `bolt-lines`): drawn in hash order, a
  sprite drawn after it covered it, so the arc votary's own sprite hid its beam.
- Death can be undone by a save: the death screen offers Quickload (while a quicksave exists)
  and Load game (while any slot holds a save, the load panel over the death screen), and F9
  quickloads from the moment of death, the fall included; F5 and Esc still do nothing there.
  With no save the screen is as before and death ends the run. The load panels are wider
  (600), so the quicksave's label fits its row.

- A new room, the `treasury`: an antechamber, then a hall with four sealed niches behind paired
  stained-glass lancets, raised to the sill as Hexen's are, a torch and a reward in each, reached
  only through the glass; pilasters, a plinth and an altar dais in the hall. Adding a
  tagged block changes every seed's layout.
- Stained glass (src/glass.lisp): coloured windows over a sill at least 1 m high, a wall to
  everything until a blow, a projectile or beam, a burst or nova, the earthshake, an ogre's quake or a
  body flung into one shatters it into its pieces, leaving teeth of glass in an empty frame that the
  player can jump through. The shards are the pane's own glass cut along its lead (big pieces
  cracked), tumbling, bouncing, lying on the floor and dissolving: `make_texture.py --glass` writes
  each design's piece map, and a shard pool a design draws them. Drawn as a filter over what is behind and its own light, the lamps
  behind it shining through; a window lit from one side hangs a dim lamp of its colour on the other,
  near windows sharing one. Seven designs (lancets of flame and frost, a rose window round the maw, a
  guardhouse's diamond quarries, and one for each faction: the Ashen Temple's censer lancet, the
  Deepwardens' lantern-and-key lancet, the Free Company's shield pane), mixed so no room has more
  than two of one; the rose window's round frame thickened so it reads as the frame, and every
  broken window keeps teeth of glass along its frame, round an arch or a circle, a blueprint `glass DESIGN Y0` action, `make_texture.py --glass`, the
  `glass-shatter` sound. Two new rooms built round them, the `chapel` (a facade of lancets before a
  nave cut into the rock) and the `outpost` (a yard and a guardhouse with leaded windows); the
  reliquary's screen has a rose window. In the town the temple and the barracks are now buildings,
  walled to flat roofs with a doorway each, the temple with six lancets and the barracks with four
  leaded windows; the temple's front pillars, two of its guards and one of the plaza's move out. A save keeps the broken
  windows, a reset mends them. The debug level's shrine has the chapel off its east doorway. The new
  rooms change every seed's layout, so a save from before starts its level fresh. `tools/levelcheck`
  reports windows a level.
- The spark ramp for snow struck loose was unreachable (`:snow` twice in `*spark-ramps*`); it is
  `:snow-chips` now.
- The knight's shield charge, from level 2 of a run (`:shield-charge` in `*run-levels*`' `:abilities`):
  at a target 3.5 to 10 m off in sight with a straight run, always when their shield faces it, else
  30% each time it hunts, every 10 s. A 0.8 s tell crouched behind its shield, then a run at 7.5 m/s
  along the way it faced, still crouched, its shield's foot on the floor throwing sparks, hardly turning, to 3 m past where the target stood: 14 to 20 and a throw
  down the line on the target (a raised shield knocked aside), other creatures bowled aside, a stop
  short of lava, water and drops, and a crash into a wall that reels it 1.5 s with its guard down.
  The spear set against it from the front stops it dead; the earthshake flinches it out of the run.
  The Black Knight and elite knights charge too. The knight moved to `src/knight.lisp` and became an
  `ability-user` (`:mace`, `:shield-charge`); `leaper`'s `charging-p` and `impale` call on when it
  isn't airborne. Its own strip, `knight-charge` (the crouch, two running frames and the crash, five
  views, crouched with the shield's foot on the ground throughout); its run grates its shield along
  the floor (`shield-scrape`, a loop, quieter off stone), the rest reused sounds; `tools/hd status`
  shows the charge.

- The bloodroot streamlined: the husk and its red lamp are gone (and `blow-damage` with them), and the
  burrowing root is its one attack in place of the lobbed blood seed (gone, with `lobbed-projectile`,
  the seed's art and the `bloodroot-spit` sound): 2 to 20 m, every 3 s (1.5 in Glut), erupting as a
  patch of roots. It leaves a trail of tufts and tall thorned roots bursting up behind it
  (`burrow-root`). A blow frees the player from its roots as it lands, not as it is pressed.
- The bloodroot glows red, pulsing with its heartbeat, and its light goes out while its husk is shut,
  so it can be seen to be shut across a room. Its husk closing and cracking and its burrowing root
  (a rumble that follows the root under the floor, and its eruption) have sounds.
- While the bloodroot's husk is shut, the heartbeats on its roots run back in to the bulb, dimmer,
  so it can be seen to be shut from a distance.
- The bloodroot answers attacks from afar: three blows from beyond 4 m shut its husk for 4 s (a
  quarter of ranged damage gets through, it heals 3 a second; a close blow or a forced flinch cracks it
  open for 1.5 times the blow and a reel), and at a target 9 to 26 m off it sends a root burrowing under
  the floor at where they stood, erupting as a root patch that strikes and starts to snare them.
  `hurt` and `burn` now ask `blow-damage`.
- The bloodroot's snare warns for 1.1 s before it grabs (0.6 before), and its roots spread at 0.25 m/s
  (0.1 m a ring), not 0.6.
- A bloodroot's roots spread in round rings, bulging smoothly toward the player and blood, not in
  squares: each ring moves a circle out (`carpet-spread`) and cells grow only inside it.
- Blood a bloodroot drinks now slides to it as itself: the splat, made round and glowing, moves along
  the floor to the bulb and dissolves there (a wall splat sends one from the floor at its foot), and
  the glow on the roots under it is a round drop with two smaller ones trailing, not a square streak.
- Any attack (a swing, thrust, the maul's charge, a cast or a bash) tears the player free of a
  bloodroot's snare, and a status icon (`:snare`, a red-bordered pair of twisting roots) shows it:
  blinking while the roots close, steady with the seconds left while they hold.
- The bloodroot's snare warns plainly: six 1.4 m roots shoot up in a ring 1.1 m round the player's
  feet and writhe, reaching the lower third of the view looking straight ahead (the four 0.8 m mounds
  at 0.45 m stood under the view). The strip is sliced finer, at the house density.
- Once the bloodroot's snare holds, taller roots (2.2 m, `snare-grip`, a new strip) surge up in place
  of the tell's, arch over the player and coil, reaching over half the view's height.
- The debug level lays puddles of blood round its bloodroot when built and each time it revives
  (`lay-debug-blood`), so its drinking can be watched.

- The bloodroot's drinking shows: blood on its roots glows crimson and pulses (a splat bit the blood
  shader reads), lies a second, then dissolves with blood motes rising off it, and a streak of light
  runs through the roots and tufts from where it lay to the bulb, which flushes red and heals as it
  arrives. The roots are drawn under the splats now (2.5 mm off the floor, was 14). Before, the
  splats were drunk unseen: dark red on the red carpet, gone the moment they landed.

- The bloodroot's roots stand up and glow: tufts of thorned roots (a new generated strip, eight
  tufts) rise out of most rooted cells, facing the camera, and the veins of the floor roots and the
  tufts glow, flaring with a heartbeat that runs out from the bulb, so the carpet shows across a
  dark room. About 0.7 ms of GPU a frame with a full carpet in view.

- **The bloodroot, the last level's new monster** (src/bloodroot.lisp): a heart-bulb rooted in the
  floor that never moves, on the third `*run-levels*` entry only (its pool, and the hall's and the
  crypt's named spawns; a settlement before it borrows the pool without it, `*last-level-kinds*`).
  Its roots (`root-carpet`) spread over the nav grid's cells a ring at a time, leaning toward its
  target and spilt blood, and climb the walls as a look; standing on them drains the player (3 a
  second, the bulb healing what they lose) and slows them, and a second on them snares (a 0.6 s
  tell a jump or a step off escapes, then 1.5 s held at 8 a second; a bash, a sweep, the earthshake,
  fire or frost under the feet frees). They drink blood splats. It spits seeds (`lobbed-projectile`,
  the first arcing projectile) that plant 2.5 m patches, and its Bloom is an 8 m drain nova that
  feeds on its own side too; after a Bloom or a big drink it gluts (twice as fast, washed red,
  `own-tint`). Fire burns roots back and any frost holds them, through the shared engine's
  `strike-skins`; a rime patch over them holds them too. Resists drain and frost, takes half again
  from fire, teaches drain. Elite (never warded) and boss, the Mother Root (no leap, blink, tornado
  or ward; roots over the whole arena). Drawn by its own `root-floor`, cells cut ragged from each
  corner's cover and spread and climbed in the shader, rewritten only when a carpet changes: 1.3
  ms of GPU with a full carpet filling the view. Saved with its carpets (`root-state`), and the
  player's snare.
- **A creature's drain strikes the player and heals any caster** (`apply-effect :drain` on the
  player, `heal-caster`, `drain-share`), for what the target lost; drain is resisted as an element.
- **`*unblockable-spells*`**, `launch-projectile`'s `:class`, gore.lisp's splat readers
  (`splat-lying-p`, `splat-place`, `dissolve-splat`), `rooted-p`, `own-tint`.
- **`tools/levelcheck` fails a level where a rooted creature cuts a doorway off** (`rooted-blocks`,
  kit.lisp; `blocked_by_rooted`), and `build-level` uproots one that would (`uproot-blockers`), and `make_texture.py --key` keys a texture drawn on magenta to
  see-through.
- Lightning bolts (the arc votary's arcs and beam, the shock nova's cage) shrink with distance: an art
  pixel of a bolt is never more than a world texel where it is, so far off they no longer stand out
  as huge pixels on a small sprite; up close they are as before.
- **The arc votary, a shock monster from level 2 on** (src/votary.lisp). A blind storm-priest that charges
  for 0.9 s (a crackle between its hands, a swelling lamp, a faint ranging line) and then holds a
  shock beam up to 2 s, 3 to 4 a pulse every 0.25 s, turning after its target at only 0.9 rad/s: run
  round it or step behind cover and it lets go after 0.75 s. Each pulse on the player is a blow the
  shield meets at 12 stamina, with no shove or hit-stop; Absorb does nothing. The beam strikes whatever it
  reaches, its own allies too (a body in the way blocks it), and electrifies the floor round that body
  out to 3.5 m: anyone else standing there takes half a pulse, past any shield, unless they jump. In
  water it strikes 1.5 times as hard and
  runs to every body in the same water within 6 m, and the water is shown electrified as the floor is
  (bolts skating over the surface, a flash, an arc to each body struck). +20 pain chance while it holds; resists shock 0.75;
  teaches shock (the shared `taught-effect`); kill gold 10. In the pools of run levels 2 and 3 and
  `*spawn-pool*`, and the 30% spawn of the pool, cistern, canal end and creek blocks is
  `arc-votary|acolyte`. Boss: the Arc Hierophant (4 to 6 a pulse, its floor 5 m round); elite: `elite-votary`.
  Engine: `beam-end` reaches the player's body for any other caster; a `beam-pulse` strike source,
  `effect-shove` and `effect-block-cost`, and `hurt-player`'s `:blockable` and `:block-cost`; a beam's
  `strength`. New boss and pool kinds change which monsters and boss some seeds place, so a save
  made before starts its level fresh. Sounds: votary-alert, -pain, -death, -charge, -beam-start,
  -beam (loop), arc-zap. The debug hall has one behind its north-west pillar (index 10, after the hag).
  Its first design, a beige linen habit, was the walls' own colour with no hard outline; it is now a
  storm-teal robe over black with brass fittings, blazing sewn-shut eyes and a crown of lightning rods,
  2 m with the crown, its beam from its hands (`*votary-hand-height*`). `tools/yellow_sparks.py` turns
  the salmon-pink fringe the slicers leave on yellow lightning back to yellow. At rest it crackles as
  the shock nova does, arcs between its hands and between its crown's rods (`idle-arcs`), and its lamp
  stays lit low in the lightning's yellow while it lives, so the lightning lights it and the floor round
  it.
  Its held beam is drawn as lightning from its palms to what it strikes, redrawn 25 times a second as
  the shock nova's bolts, not a straight ribbon; struck head-on, the bolt stops 1.5 m short of the eye
  and has no forks. The charge's ranging line is lightning too, faint: one broken thread an art pixel
  wide that firms as the charge grows. The lightning ends in the middle of a creature it strikes, where its
  sprite is, not at the edge of the beam's reach (0.55 m short of an imp), and on the player runs on
  from 1.5 m off in a short, nearly straight stretch into the bottom of the view. A first try, the beam jumping
  off an ally onto the nearest foe and sparing the ally, read as the beam passing through it however it
  was drawn, and is gone. Each bolt off the electrified floor throws sparks from its foot, and a
  flickering lamp jumps from foot to foot so the floor flashes under them. Its hands' lamp, moved as it
  walked, kept the room it was first placed in; moved lamps are now placed again. `beam`'s `strength` slot, added for the old ranging line, is gone. Its hand arcs and the charge's crackle sit where its sprite draws its hands in each
  view, and none from behind.
  From level 3 of a run it has **static recoil**: damage it takes is stored, and as it fills (18) the
  votary goes dark (lamp, idle lightning and sprite dimming, sparks drawn into its chest, a rising
  whine); 3 s with no more damage and it dissipates in 1.5 s at most, the sparks scattering out; full, it stands dark and silent for 0.5 s, then bursts in a 4 m shock nova (6 to 9, knockback
  8, its allies too) and blinks 6 to 9 m away along a bolt. 14 s cooldown. Sounds: votary-whine (loop),
  votary-recoil.
- **Faster solid questions.** `do-solids-near` (greybox.lisp) did its column arithmetic generically, on
  untyped specials; now typed (`column-index`), a point question (`solid-at`) takes 56 ns against 120 and
  a body question 76 against 120 on seed 11, a 10 m `clear-path-p` 23 µs against 30. Same levels and
  checks. None of them allocates: a global `get-bytes-consed` read from the eval thread had counted the
  frames drawn meanwhile.
- **A blow that misses strikes the wall.** A sword slash, spear thrust, maul blow, shield bash or haft
  sweep that finds no one strikes the wall within its reach where the weapon's tip is on screen in
  its hit frame, floors too (`wall-strike` and `weapon-tip-direction`, sword.lisp, `*weapon-tips*`;
  `wall-strike-point` in gore.lisp, a ray to the face and its normal, wedges' diagonals included),
  so the sparks start at the tip at any window size: steel sparks and dust off stone and rock, fewer sparks and frost chips
  off ice-rock, chips off slick ice, a puff off snow, pale splinters off beams and planks
  (`wall-sparks`, sparks.lisp, with new `:wood` and `:snow` ramps), each solid knowing what it is by a
  9th value (`surface-strike`, `*surface-strikes*`, greybox.lisp). New sounds `blade-hit-stone`,
  `maul-hit-stone` and `blade-hit-wood`; a little of a hit's feel, always less (`*wall-strikes*`: the
  maul's camera kick and a short hit-stop by charge, the bash's small recoil).
  `tools/spark_shots.sh` stages each (`wall-*`). `solid-tread` no longer reads a strike-only solid's
  footing of 0 as a tread.
- **The rime hag's blizzard, and winds.** From level 3 she raises a storm round her (6 m, 10 s, every
  18 s) when her target is 3 m off or more. Its wind bends every projectile but hers flying through it,
  more the further it flies (a Fire Bolt at her strikes from 3 m, rarely from 4, never from 5), each
  projectile by its own gust so long shots can't be aimed off for it; and her foes inside walk at 60%
  of their speed, so she walks in on them with her nova. She had died at range to free Fire Bolts.
  Winds are general (`*winds*`, `wind-turn`, `wind-slow` in spells.lisp): the tornado is one too, and
  turns any projectile through its funnel about 45 degrees. It shows only as snow: up to about a thousand
  flakes at 12 m/s, a new kind of particle in the spark pool (now 2048 slots) that the winds carry,
  streaking round her and thinning out toward its edge, so no boundary is drawn. Each cast turns it
  clockwise or counterclockwise at random, and projectiles bend with it.
  Its sound is its own loop, `blizzard` (a roar of driving snow and icy wind), not the tornado's.
- A level rebuilt while a nova's sweep was showing kept its scorch or rime painted on the new level for
  good (`clear-level` now clears the sweep).
- **The rime hag shuns Absorb.** For 10 s after Absorb swallows one of her shards, or while she sees
  it held at her, she throws no shards (one in its wind-up is kept): she drops her rime field on the
  floor short of the player, where Absorb can't take it, and comes in to 2.5 m for her nova. Holding
  Absorb at her had been an endless mana spring, as the acolyte's cinders were.
- **The rime hag, the first frost enemy** (`src/hag.lisp`). A stooped crone of the ice caves who
  throws rime shards (frost, a chill), from level 2 a ball of rime at the floor ahead of her target
  that ices the floor and walls round it for 10 s, and when her target comes within 3 m gathers the
  cold for 1.0 s (a cold lamp, frost drawn in, a breath) and bursts a 5 m frost nova round her (8 to
  12, a 35% slow, knockback), leaving rime round her feet. A run outruns the nova, a bash or the
  earthshake breaks the gather, fire melts her rime; she walks her own ice, takes a quarter of frost
  and half again of fire, and killed by a player who doesn't know frost drops its glyph. She is in
  the pools of levels 1 and 2 and named by the ice caves (`frost-shrine`, `ice-cavern`,
  `ice-grotto`) on any level; an elite, and a boss, the Winter Crone, whose nova reaches 7 m. Her
  art is generated and sliced as the other monsters'; her sounds are nine new clips. Adding a pool
  kind, spawns and a boss kind changes which monsters some seeds place and every seed's boss draw:
  a save from before starts its level fresh. `*save-version*` is unchanged.
- **Skins** (`src/skins.lisp`): something laid over the floor and wall cells for a while, of a kind
  (texture, rim colours, footing or a look only), drawn per kind in one call. The frost patch and
  ice floor are ported from the spell-secondary branch and made general, so the bloodroot's roots can
  use them; they also climb the walls round them now (a look only), never lie on liquids, take a
  radius and time per patch, and their freeze spares the caster's side. Ice underfoot through
  `skin-footing` (`slips-on-rime-p` keeps a creature off it). Elements reach skins through
  `strike-skins` (bursts, novas, projectile and beam impacts, the firestorm). Saved under `:skins`.
- **Engine hooks for the new enemies**: `spell-impact` (a spell's landing hook), `:nova-radius` per
  spell, negative resistances named by the forge ("take half again as much"), `taught-effect` (an
  elemental foe drops its glyph), and `!kind` in a named spawn (placed whatever the level's pool).

- **An elite says what its glow means.** While the crosshair is on one (`aimed-elite`, elite.lisp: the
  nearest body the line of sight meets, `ray-body-hit`, within 15 m and no wall before it), a bar half the
  boss's takes the boss bar's place at the top of the screen: its name over it, as the boss's title
  is ("Elite Acolyte", `elite-title`), its health, and its trait's name under it ("Haste", "Warded", "Tough", `*elite-trait-labels*`) in the glow's colour. It stays
  0.25 s after the crosshair leaves it (`*elite-bar-linger*`), goes at once when the elite dies, and in the
  arena covers the boss's bar while an elite that followed the player in is aimed at (`shown-foe`,
  hud.lisp). A warded elite now shows the boss's violet arc on the floor over the sector its front
  turns spells back from, and hums within 12 m of the player: `update-ward` and the `ward` slots
  moved from the boss onto `ward-arc-mixin` (boss.lisp), asked through `ward-up-p` and
  `ward-hum-p`. Nothing new is saved or carried down the stairs.
- **The casting hands' thumbs point inward in the fire cast's release and the hands flung open
  after it** (every striking spell, the nova's too). Both pictures show the backs of the gauntlets,
  so the thumbs can only be on the inner edges, but they had the hands swapped, a right hand on the
  left and a left on the right, thumbs toward the screen's sides. They are drawn again
  (`release-thumbs-1`, `open-thumbs-3` in `art/hands/`), `hands-common.txt` now saying which edge
  the thumbs are on, and the hands strip and its five recoloured looks rebuilt. Healing's rise
  turns the palms up to the camera, so its thumbs rightly stay outside. The code was right:
  `hands-split` cuts each picture in two and mirrors nothing. The old takes are in the art attic.
- **The acolyte calls down a firestorm**, from the second level of a run on (`:abilities` in
  `*run-levels*`, `level-ability-p`) and on the debug level. A lone acolyte had become a mana
  spring: the player stood holding Absorb Projectiles and swallowed its cinders. Now, when the
  player holds Absorb facing it or has swallowed two of its cinders, or on a 30% roll, with its
  16 s cooldown up, it draws a sun-wheel sign under the player (1.6 s to step out), then holds a
  storm of fire for 8 s that drifts after them at 2.5 m/s, faster than a walk with Absorb held,
  burning about 9 a second; a flinch or its death puts it out, and holding it makes it easier to
  flinch. The acolyte moved to `src/acolyte.lisp` as an `ability-user` (`:cinder`, `:firestorm`);
  the storm is a `spell-circle` with a fire aurora on its rim and, inside, a column of fire whirling
  like a tornado in its middle (`fire-column`, on the tornado's funnel mesh), two more auroras turning
  opposite ways, flame wisps (the burn aura's strip) going round its centre, whirling embers and
  sparks, cinders slanting down with the swirl, and a lamp (0.5 ms of GPU seen from outside, about 1.7
  standing in it), and its sign is drawn by `tools/draw_fire_sign.py`. Three new clips:
  `firestorm-sign`, `firestorm-ignite`, `firestorm-roar`.
- **Imps leap round the player.** An imp in a pack, in front of the player while a packmate holds
  their front or their shield faces it, crouches lower and longer, turned to where it will land,
  screeches, and leaps past or over them to a free attack spot at their side or back, with no claw
  in the air; it claims that spot and claws at once from close (`start-flank-leap`,
  `plan-flank-leap`, imp.lisp). On the pounce's cooldown, one imp of a pack at a time, from level 2
  of a run on (`:flank-leap` in a run level's `:abilities`, `level-ability-p`). A vault over the head
  needs a 4 m ceiling and lands 1.6 to 2.4 m behind. The spear's counter brings it down with no
  claw after. For it: `try-leap` takes a planner, `arc-clear-p` can sweep past bodies,
  `leap-apex-under` and `leap-passes-bodies-p` (ogre.lisp), `slot-free-test` out of `attack-slot`,
  and `attack-squash` (creature.lisp). `tools/imp_surround.sh` measures how a pack of three
  surrounds a strafing or tracking player: the leap's gain is modest (37% to 43% of the time at the
  flank or back against a tracking player, the first flank contact a second sooner).
- **The settlement's trainer has a full sprite set**, so once the town is sacked it walks, chops
  two-handed with its wooden sword, flinches and leaves a corpse like the guard, instead of gliding,
  striking standing and sinking into the floor. Made the walkers' way from its lineup cell
  (`art/trainer/`: a turnaround, then walk, attack, flinch and a front-only death, prompts
  `art/prompts/trainer-*.txt`), sliced into `data/sprites/trainer/` at 118 px and hooked up with
  `define-townsfolk-set trainer ... :attack T`; the old single picture is gone, and a thriving
  town's trainer still stands at its post, now seen from every side, and talks. Its blow is timed to
  its strip (0.4 s raised overhead, 0.9 m reach). Its sheets came with a cyan frame round their
  edges, whose pale blends `slice_turnaround.py` and `stack_views.py` didn't key, scaling each view
  by the whole sheet's height; both now skip such a frame (the guard's and townsman's slices are
  unchanged).

## November 16, 2026 v0.1.1

- **Windows lets the game hold 2048 files open.** Every sound voice keeps its Vorbis file open,
  and with 0.1.1's clips that came to 548 (534 sound voices, 14 tracks) against v0.1.0's 492; the
  Universal C runtime allows 512, so the next voice failed (FILE-OPEN-FAILURE, at
  `water-lap.ogg`, 504 voices in) and the release run's Windows self-test failed on its first
  level. `raise-open-file-limit` (main.lisp, from `start-sound`) calls `_setmaxstdio` with
  `*max-open-files*` in each C runtime loaded (`*c-runtimes*`: ucrtbase.dll, msvcrt.dll), each
  found by its module through GetModuleHandleA and GetProcAddress when the game starts rather
  than linked into the image, and logs the limits it got. Found by name alone, `_setmaxstdio` was
  msvcrt's, and the vorbis DLL's runtime stayed at 512. The self-test's report now carries the
  first runtime error's backtrace, which is how the file was found.
- **CI's art audit updates the package index first.** Its `apt-get install` of Pillow and NumPy
  ran on the runner image's index, which named a Pillow build the mirror no longer had (404), and
  failed CI on the release commit before it built anything. It now runs `apt-get update` first,
  as the build step after it does.
- **Four new music loops.** Two for exploration and two for combat, composed as MIDI and
  rendered through FluidR3_GM, each unlike every track before it (`tools/compose_explore_4.py`,
  `_explore_5.py`, `_combat_6.py`, `_combat_7.py`; `*music-moods*`): explore-4, a harpsichord
  lament in 12/8 in F# minor with English horn, bassoon and viola; explore-5, tense, B minor, a
  footstep pulse and heartbeat under a cello's half-step theme; combat-6, a war dance in 7/8 in C#
  Phrygian dominant on bassoon riff, hand drums, oboe and shanai; combat-7, G minor battle music in
  the trailer's vein, a half-step violin figure over drums on every beat and bare brass fifths.
  `tools/midi_music.py` takes the beats a bar (`beats`) for the 7/8. ElevenLabs takes of a
  music-box waltz and a danse macabre were turned down, and the plans written to replace them
  wait for credits (`audio/prompts/music-*-tense-plan.json`, `-battle-plan.json`). For players'
  CHANGELOG at the next release: "Four new music tracks, two for exploring and two for fights."

- **Effects face the screen at any angle.** `face-camera` (fx.lisp) turned an effect sprite about
  +Y by the yaw and then about world X by the pitch, which is the view's plane only when one of
  them is 0: looking up or down at most headings tipped projectiles, bursts and flashes over (a
  bolt's burst on the ceiling, seen from a stair below). It now turns by the pitch first and then
  the yaw, as the camera does: at pitch ±0.6 and ±0.9, yaw 0.9 to 2.2, the sprite's right and
  facing are the camera's. Taken from `claude/gifted-varahamihira-2db85e` (9b6a04e) without its
  glow-layer half, which this branch doesn't have. For players' CHANGELOG at the next release:
  "Spells and other effects no longer tip over when you look up or down."

- **Fixed falling out of the world beside a 45° wall.** Walking into a monster with a 45° rock
  wall at the player's back (a cave passage, run seed 3269847334651320094) could put the player
  through the rock and out of the level: the push back off the monster left the feet a hair behind
  where the move started, inside the wedge's diagonal, and a wedge pushes a body that moves toward
  its cut corner out of its far face. A sideways move is now never pushed back past where it started
  (`move-axis`, player.lisp), as a vertical one already wasn't, unless the body began it inside a
  solid. Holding Absorb Projectiles no longer logs "No :ABSORB effect" each time.

- **Spell tiers: free, stamina and mana, decided by the spell.** A mage was an enchantment with no
  sword under it: every cast paid all of its price in mana that doesn't regenerate (the Fire Bolt 14 mana
  for 7-9, a full pool three bolts). Now a spell's tier follows from what it is (`spell-tier`,
  spells.lisp), from its power (today's price formula, renamed `spell-power`), delivery, effects,
  durations and area. **Free**: a projectile, touch or seeker of one damage effect (knockback up to 4
  beside it), nothing lasting, no area, power up to 14: the Fire Bolt stays as it was and costs nothing,
  every 0.5 s, its projectile flying 20 m; a free touch of fire 10-14 is the sword's equal. **Stamina**: up
  to two effects of damage, knockback and slow, up to 4 s and 1.5 m, power up to 40 (a beam 20), costing
  its power in stamina. **Mana**: everything else, every heal, ward and drain, at its power with striking
  effects halved (`*cast-strike-scale*`, so a cast costs what the same spell does as an enchantment).
  Dust, enchantments and found runes are priced by power as before. **Overcharge**: a striking stamina or
  mana spell held grows to × 1.6 for twice its price by 1.35 s, slowing the player as the maul's charge
  does; full, it knocks a shield or ward aside and always flinches (the knight took 37 through its shield).
  **Absorb Projectiles** (`:absorb`, magic.lisp): a new self effect, held on stamina (its power a second, no
  stamina back meanwhile, and a stamina a point of the mana it gains: free, a live acolyte was a mana
  spring), that swallows hostile
  projectiles carrying damage from in front for its percent of their power in mana, or of the mana an own
  spell sent back cost (a free one gives none); rifts and gusts still strike. Held, it hums low
  (`absorb-channel`), and a projectile swallowed swoops up and down in pitch (`absorb-take`, the hum
  bent). **Off hands**: each hotbar
  slot holding a rune can hold an off-hand rune, cast with the right button, set by dragging onto the
  slot's corner (`offhands`, `offhand-cells` in saves and the stairs); the left hand's fire shows the
  slot's rune, cast with the left button, the right hand's the off hand's; the hands share one cast at a time,
  and a rune is in one place at a time. A held spell's button held down starts it once the hands are
  free (`start-held-casts`), so a press during a cooldown or a weapon switch isn't lost. The forge's
  Effect button cycles heal, ward and Absorb on a self spell (Absorb had no starting dials in
  `*new-effects*`, and the click errored), and a save from before Absorb learns it on load and on the
  stairs (`migrate-known-effects`). A run starts with the sword, the Fire Bolt with Absorb in its off
  hand, and heal on key 3. **Deliveries**: Seeker and Beam ported from the spell-secondary branch (its
  repricing left out; the beam's first-strike sound now plays, and a beam's self effects land), and Nova,
  a sphere growing from the caster that strikes each body as it reaches it, its look the element's: an
  aurora dome (fire's licking flames, frost's shards, drain's curtains hanging from the top, force's
  plain streaks; a slow halves their pace), or for shock a crackling cage of lightning (`bolt-lines`,
  sparks.lisp, a new renderer of jagged pixel-stepped bolts) with arcs round and between the
  creatures struck; a band where it meets the level (`nova_sweep` in the lit shaders), fire's scorch
  and frost's rime behind it, and each element's particles. **Art**: the hands show Absorb, healing and ward spells as their own magic,
  not fire (`*hand-motifs*`, hands.lisp): Absorb a void in each palm and, held, a void between the hands
  drinking in streaks of blue light (turned by `tools/turn_spiral.py --all`); healing ribbons of light
  round the forearms that rise, wrap them as it lands and fade into motes; ward gold hexagons over
  each palm that become a honeycomb pane. Their idles (4 frames, the ward's 3) move the magic over still
  hands by `tools/animate_idle.py`: the void's specks orbit, and both voids have an ornate rim (a navy,
  deep blue and ice-lit ring with a glint, pale dashes turning round it, the held void's streaks shaded
  navy to ice as they fall in); only a band of light
  running up the ribbons is drawn, the gauntlet showing elsewhere; three gold hexagons, one above two,
  take turns bold. Each hand shows its own rune at rest, so fire in one and a
  void in the other. The heal hand look (green fire) is gone, `make_shield.py`'s frames take a `magic`
  flag for pictures whose light isn't fire, and an Absorb icon and status veils at the
  screen's edges for a ward, the blessing and healing over time (`status-veil`, hud.lisp;
  `tools/draw_status_veils.py`). The forge shows the derived tier, cost and reason, and its magnitude dial
  is "Amount". Found runes over run seeds 1 to 30: level 1, 11 free, 7 stamina, 12 mana; deeper, about two
  thirds mana; the layouts, creatures and health and mana pickups match master, the hoards' items and
  piles move with the runes' draws. No save version change: old runes load as what they are, and an old
  save has empty off hands. For players' CHANGELOG: "Spells now cost by their strength: weak ones are
  free (the Fire Bolt among them), stronger ones cost stamina, and the strongest, and every heal, cost
  mana. Hold a stamina or mana spell to overcharge it; a full charge breaks a shield. New: Absorb
  Projectiles turns enemy spells into mana, every rune slot can hold a second rune for the right button,
  and Seeker, Beam and Nova spells at the Spellforge."

- **Sparks, embers and grit.** Hexmaw's impacts were all strips playing in place; now blows throw
  simulated particles (`src/sparks.lisp`), built as the blood pool is: 512 slots of plain arrays, one
  stream-draw buffer, one draw call, nothing allocated a frame, no art (the shader lays whole
  64-a-metre texels in palette colours, fullbright and opaque). Sparks are two-tone streaks as long as
  their speed across the view, falling, bouncing off solids and cooling down a three-colour ramp:
  off a shield (the knight's steel, a ward's violet) whenever a spell, bash, sweep, sword or spear
  glances off it, from the spear's counter, from the maul's blow (more and faster with the charge)
  and where an earthshake or an ogre's maul hits the floor. Grit flies from every dust puff, bounces
  once, settles and dissolves. Embers rise from torches and lava near the player, each source on its
  own timer, and blink out. Left out of saves. The idea of the kinds is pixelfx's (Patch and Hugo
  Duprez), written anew for 3D; no code was taken. `tools/spark_shots.sh` stages each hook. GPU cost
  is within noise (2.32 ms a frame against 2.30 with 495 particles in view), and about 1% under
  llvmpipe. For players' CHANGELOG at the next release: "Blows on steel and stone throw sparks and
  grit, and embers rise from torches and lava."

- **Camera shake for heavy blows.** The view jerks up and down and across and rolls, about 21
  screen pixels at 720 rows at full strength, swinging back and forth some seven times as it dies
  away evenly over 0.5 s (eased out, as first made, it was one nod: a slam seemed to shake once), when the maul lands (strongest
  at full charge), the earthshake strikes, an ogre lands or slams nearby, the boss's Shockwave goes
  off, the player crashes into a wall or floor, or takes a blow of 8 or more (`kick-camera`,
  player.lisp). It first moved the eye a few centimetres, which shifted nothing past a metre or two
  by more than a pixel or two: an ogre's slam went unnoticed in play. It turns only the view matrix,
  so aim and hit tests don't shake, holds through hit-stop, shows only in play and is never saved.
  Settings has a Screen shake checkbox (`*screen-shake*`, kept in the settings file) to turn it off.
  The idea is pixelfx's {stop, shake, amp}; no code from it. For players' CHANGELOG at the next
  release: "Heavy blows shake the view; Settings → Screen shake turns it off."
- **The mouse cursor no longer flickers over menu buttons.** Each mouse move over a button had
  Alloy set the hand (the button) and then the arrow (the layout tree and the ui, since nothing in
  Alloy takes a pointer move, so the move counted as unhandled). The cursor rested on the arrow and
  flashed the hand while the mouse moved, on every menu. The menu pass now owns the cursor: it drops
  Alloy's sets and, after each move, shows the hand over any row the player clicks (sliders and
  toggles too, which never had it) and the arrow elsewhere, set only when that changes
  (`set-menu-cursor`, menu.lisp). `menu-cursor-problems` checks it beside the layout and click checks;
  it found every point of every button before the fix and nothing on any menu after, at 1280 × 720
  and 1920 × 1080. For players' CHANGELOG at the next release: "The mouse cursor no longer flickers
  between the arrow and the hand over menu buttons."
- **The Spellforge shows when a draft can't be made.** A playtester couldn't tell they lacked the
  dust: the reason was in the note, but in the same cream as every line, and Make looked and lit up
  like any button (a click did nothing visible). Now the note turns ember red while it says why
  (`forge-status-note`, `*forge-warning-color*`), and the Make or Enchant button is greyed, with no
  orange on hover (`forge-make-button`). Every `draft-problem` reason shows the same way (over the mana you hold, a
  weapon's caps, a full bag). A slider that pushes the cost past the dust held, or back under it,
  updates it at once (`refresh-readout`, no remake); a click on the greyed button plays `:refused`.
  For the player changelog: "The Spellforge greys out Make and says in red why, when you lack the
  dust or the spell can't be made."

- **Area bursts are a ball again, in look and in reach.** The copies that fill an area burst at its
  sprite's own size (`burst-rings`, from the art-consistency pass) lay on flat rings at the impact's
  height, a line of flames from the front and a disc from above: `burst-shells` lays them on shells
  1 m apart, Fibonacci spheres, at most `*burst-max-copies*` (120; a 3 m burst has room for 96, about 1.2 ms a
  frame), none in a solid or behind one from the middle, so on a floor it is a dome and on a wall half
  a ball. `burst-victims` reached a cylinder, the area across and above and below the body, with a
  clear line only across at the burst's height, so a burst under a ceiling hit what stood on the
  storey above: it is a sphere against the body's cylinder now (`burst-reaches-p`), with a line up,
  down or across to it (`clear-line-p`, gore.lisp). (Players will see this.)
- `tools/make_palette.py --data DIR` samples art from another folder, so a palette can be made
  again from art not yet on one (an older commit's `data/`, from `git archive`): from master's art
  before the palette, at 128 colours, it gives the shipped palette exactly. A 256-colour palette
  made so halved the colour error (the sword's warm-shifted steel and leather most of all) but
  spent most of its new colours on near-duplicate warm browns and greys; 128 was kept.
- **The casting hands are remade: the weapons' gauntlets, at the weapons' pixel size.** They were
  bare hands in red sleeves at 8 screen pixels an art pixel at 1080 rows, against the weapons' 5,
  in two halves spread apart. Now they are the sword's and spear's steel gauntlets, their backs to
  the camera and the fire burning behind the fingers, one generated picture a pose (rest, gather,
  the fireball held, the release, the hands flung open) placed by `tools/make_shield.py` from
  `art/hands/hands-frames.txt` at 0.2 art pixels a source pixel (the spear's 0.254 hid the middle
  of the view), so they cover about what the old hands did and draw at `sword-scale`, centred by
  their aim (`*hands-aim*`; `*hands-height*`, `*hands-stretch*` and `*hands-drop*` are gone). Each
  hand still draws its half of the frame, `*hands-spread*` (28 art pixels) out from the middle,
  and they close up where the fire joins between them (`*hands-together*`). The idle loop is
  three frames: the rest pose, and its hands over two other takes' fire alone
  (`tools/swap_fire.py`; a first version kept the rest pose's own fire too, and that frame showed
  two flames at once). `make_shield.py --glow` leaves fire out of its darkening. The six spell
  looks are recoloured from the new strip. CLAUDE.md has a rule against waiting on a `pgrep -f`
  loop that matches its own command line. (Players will see these.)
- **House style written down, and checked in CI.** CLAUDE.md's "House style" gives the rules the
  art now keeps (64 art pixels a metre, first-person and HUD screen scales, the master palette,
  upper-left shading with selective outlines and nothing part transparent, shaders on the texel
  grid) and how to keep them: `tools/restyle.py --house` after every slicer or recolour (the palette,
  and sel-out for the solid things, by path), the texture command lines with their `--contrast`,
  `--tone` and `--palette`, `art/style/anchor.png` (`tools/art_sheets.py --anchor`) and
  `art/prompts/style-common.txt` for new prompts. CI runs `tools/art_audit.py --check`. The casting
  hands are allowlisted at 8 screen pixels an art pixel until they are made again.
- **The script-drawn pickups are shaded as the generated ones are.** `pixelart.house_finish`
  (relief, sel-out, the palette) gives every frame `draw_glyphs.py`, `draw_loot.py` and
  `draw_gold.py` draw a light from the upper left (`relief`: a bevel on the edges, a gradient that
  rounds the shape, a groove cut round each glowing stroke with its lip lit, seeded grain for wear,
  the same pixels in every frame), selective outlines and the master palette, with nothing part
  transparent: the glyphs' and runes' soft halos and the altar sigil's glow, which the game's
  alpha test cut away anyway, are gone. (Players will see these.)
- **Shader effects in whole texels and few tones.** The aurora (the grave circle, the boss's ward
  and summoning flames, the gale sign) is laid on the world's 64-a-metre grid round its ring and up
  it, its light stepped into `*aurora-light-steps*` (10) levels and its colour into a few hues, as the
  funnel already was. Lava's and water's waves move whole texels (one offset per texel of the grid),
  so their texture no longer smears finer than its pixels. The hit flash peaks at 0.5 (was 0.85,
  which turned a close sprite into a flat cream shape) and leans warmer. The rim of bosses, elites
  and enchanted weapons goes `*rim-mix*` (0.85) of the way to its colour and never darker than the
  lit texel under it, a lit edge rather than a neon line. `tools/art_shots.sh` has `flash` and
  `lava` shots. (Players will see these.)
- **One palette for all the art; textures with the sprites' contrast; selective outlines.** Every
  shipped sprite and texture is quantized onto `art/style/palette.txt`, 128 colours in 16 ramps that
  `tools/make_palette.py` clusters (Lab k-means) from the art itself, each group given a share
  (`quantize_to_palette` in `tools/pixelart.py`; `--palette` on `make_texture.py`, `tools/restyle.py`
  for strips). The textures were rebuilt from their sources with their contrast raised to the
  sprites' (`--contrast`, 1.6 for the stones), the cool and off-family stones (stair, dressed stone,
  sarcophagus, ceiling) shifted into the wall's warm grey-brown (`--tone`) and the pillar's orange
  brick muted (`--chroma`). The creatures, townsfolk, pickups, gate, torch, hands and weapons have
  their black outline turned into a dark tone of what it borders (`selout`, `restyle.py --house`), so
  they no longer look cut out against the walls. Splash screens keep every colour (allowlisted). Of
  three variants tried in a test room, this one: the light stays smooth (texel-snapped, banded light
  was the third). (Players will see these.)
- **The HUD's text is Jersey 15, the menus' typeface, and its art is drawn in whole art pixels.**
  Trial's 9 × 17 font is gone from the HUD: `hud-text` draws a bitmap of Jersey 15
  (`data/fonts/hud-font`, made by `tools/make_hud_font.py`) at 27 px, where its outlines fall on
  whole pixels, one screen pixel per font pixel, with a one-pixel shadow; text is laid out by its
  advances (`text-width`), so `+glyph-height+` is now `*glyph-height*` (23). The bars, slots, icons
  and the status time bar are in HUD art pixels, `hud-pixel-scale` screen pixels across
  (`round(rows / *hud-pixel-rows*)`: 2 at 720 rows, 3 at 1080), so they no longer stay 2 px at any
  window size; `*weapon-icon-scale*` is gone, and `*weapon-slot-padding*` and `*weapon-slot-gap*` are
  art pixels (`slot-padding`, `slot-gap`). The bars are 64 × 7 art pixels in a dark frame, each fill
  three tones of a darker, less saturated ramp. The rift burst is drawn at 0.6 m (48 px a metre, was
  36). (Players will see these.)
- **Effects keep the monsters' pixel size.** An area spell's impact was one burst scaled up to the
  area, its art pixels growing coarse (12 px a metre at a 2 m radius, against the monsters' 64): now
  it is scaled at most `*burst-scale-limit*` (1.5) and rings of bursts at their own size fill the
  rest (`burst-rings`). A status aura was one strip stretched to its creature's height (46 px a metre
  on an imp, about 23 on a boss): now it is copies at `*aura-texels-per-metre*` (64) up the body,
  each scaled at most `*aura-stretch-limit*`, the first with the lamp. The casting hands' pixels are
  square (`*hands-stretch*` 1.0, was 1.25), as every other art pixel is. (Players will see these.)
- **Art audit tools.** `tools/art_audit.py` measures every shipped image (art pixels per metre from
  the `define-fx-animation` sizes, colours, part-transparent pixels, outline share, lightness range,
  the first-person and HUD screen scale) and `--check` fails on a house-style rule broken that
  `tools/art_audit_allow.txt` doesn't excuse. `tools/art_sheets.py` makes contact sheets of the art at
  the size it reaches the screen, and `tools/art_shots.sh` staged screenshots on the debug level where
  groups of art meet (a monster at a wall, a torch, an area burst, the hands, the circle, pickups).
- **The boss's Blink is `boss-blink`.** boss.lisp and riftwalker.lisp both defined `blink`, so
  reloading boss.lisp (the live-reload hook, after an edit there) put the boss's in the
  riftwalker's place: its tick then errored every blink ("FX-SPRITE is not of type BOOLEAN", since
  the riftwalker's returns T) and its walk got a NIL path point. Every frame that errored, the runtime-error guard also skipped the tick of each entity
  after the riftwalker in the scene's queue, so the creatures spawned before it stopped turning to
  the camera and only caught up on frames without a blink.
- **A blow between two creatures never hit-stops.** The world-wide 0.06 s freeze stays on blows the
  player deals or takes and on harm from no one (lava); a fight between creatures doesn't freeze the
  game wherever it is (`felt-hit-p` and `*hit-stop-reach*`, its 10 m limit, are gone).
- **A vertical move can't push the player through a solid, and a fall out of the world is
  logged.** `move-axis` put the feet under the bottom of whatever a rise overlapped, and on top of
  whatever a fall overlapped, even a solid the body was already inside: a jump from inside a
  ledge put them under the floor (the slab under it next, then the void), and a fall beside a tall
  45° wall could put them on top of it. Now the feet never pass where the move started. The player
  fell out of the world after jumping on ice by the frost shrine, but its cause wasn't found:
  600,000 random moves through that level's geometry around the shrine left no one inside a solid
  or moved them more than 0.6 m. So `report-fall` logs the last 2 s of movement
  (`*fall-trace*`, kept by `note-fall-trace` every tick, no allocation) when the player drops
  below `*kill-height*` and goes back to the start.
- **No slot to fall into beside the frost shrine's dais.** Where the rock's 45° wall met the dais's
  45° edge they ran parallel 1 m apart, leaving a slot of floor 0.8 m down between them (and a
  triangle 0.4 m down beside the step); the player fell in. The rock pairs there now stand on ice
  filled up to the dais's or step's height, and the dais runs square up to them (`tools/cave_plans.py`,
  new legend characters `a` to `d`). `tools/levelcheck --kit --strict` is clean.
- **A creature's standing picture is always loaded with its scene.** A creature was staged with
  only the picture it showed at that moment plus its strips, so one restored from a save mid-walk
  left its turnaround out of the scene's staging area, and Trial unloaded it if the scene before
  had loaded it fresh: once that creature stood still, every frame with it in view failed to draw
  and the game looked frozen (seen after a quickload in a town, on a commoner). `stage :after` on
  `creature` now stages its `body-texture` too. Reproduced on 1 in 4 tries of a quickload with a
  commoner walking, none in 6 after.
- **One combat for every actor: `fight-foe` is gone.** Every monster, boss power and townsperson
  fights a creature with the same hunt it uses on the player ("Targets and sides" in CLAUDE.md), so
  `fight-foe`, its `:around` methods, `foe-attack` and the conversion gate are removed. Fights against
  the player are unchanged: scripted fights of every kind against a standing player matched a
  baseline recorded before the work, and run seeds 1 to 10 build the same levels, creatures and
  pickups. For the player changelog at release: "Monsters fight the town's guards and townsfolk with
  everything they have (an ogre leaps at a guard, a harpy dives at one, a necromancer draws its
  circle under one), and a monster struck again and again by another kind turns on it."
- **A boss's powers aim at its target.** Fire volleys, skull barrages, the grave circle, the
  shockwave's reach, the tornado's sign and the blink read `hunt-target` (`boss-sees-target-p`), and
  its summons are on its side and hunt its target. Waking it and sealing the arena stay the
  player's.
- **The riftwalker fights creatures too.** Its pulls, swaps and pushes are aimed at its target,
  the push's "shield up" asks `target-guarding-p`, the swap's pounce lands behind any target, its
  blinks keep the target in sight, and its call brings only allies of its own side, set on its
  target.
- **The gale wraith fights creatures too.** Its sign is laid under its target and a creature's
  tornado chases what its caster hunts (`vortex-target`), so a wraith's tornado takes a guard.
- **The necromancer fights creatures too.** Its grave circle is drawn under its target, its skulls
  home on what it hunted as it cast (a projectile's `homing-target`, saved; NIL is the player), and
  a skeleton it raises is on its side (`summoner`) and hunts its target.
- **The harpy dives at creatures too.** Its dive aims at its target's head (`strike-height`, or a
  shorter target's chest, `aim-height`) and its talons strike through `strike-target`.
- **The imp and the ogre fight creatures as they fight the player.** The leap (`plan-leap`,
  `try-leap`) aims at the leaper's target, so an imp pounces and an ogre leaps at a guard, and an
  ogre's quake shakes it as it does anyone; the claw, the pounce's claw and the slam go through
  `strike-target`, the imp springs back from its target (`spring-from-target`) and flees from it,
  and its shriek sets its allies on its target. A slam's victim isn't shoved again by the slam's
  own shake (`quake`'s `:spare`). Theft stays the player's: an imp steals only from them.
- **Creatures hunt a target, and `hostile-p` says who fights whom.** A creature's `quarry` (the
  player or a creature) replaces `foe`; `hunt-target` falls back to the player when it is hostile
  to them, so off the settlement nothing changes. Sides (`allegiance`): the player, the monsters,
  the settlement's faction, a summoned creature its `summoner`'s. Monsters are hostile to every
  other side, townsfolk to the player while provoked, any other faction's people to the player at
  standing -50 or under (`*hostile-reputation*`). `notice-targets` (was `notice-player`) looks for
  the nearest hostile actor it sees, so monsters notice townsfolk on sight and guards notice
  monsters (`guards-watch` is gone), within 20 m of their post (`*town-leash*`). Struck by a hostile
  actor, a creature turns on it unless its target is in reach. **Grudges**: three blows within 12 s
  from a creature of another kind it isn't hostile to turn it on that one (`note-grudge`), so a
  stray ogre landing doesn't set the level fighting. Attack spots are claimed round each hunter's
  own target. A raid sends its monsters (`sent`: kept after their guard unseen, a 60 m walk). A blow
  between creatures hit-stops only within 10 m of the player. The acolyte, knight, skeleton and the
  townsfolk hunt creatures with the full hunt; the rest still use `fight-foe` until converted.
- **A creature's hunt asks about its target, not the player.** The first step toward one combat
  for every actor: the hunt's helpers (`target-within-p`, `target-angle`, `target-distance`,
  `face-target`, `target-bearing`, `sees-target-p`, attack slots, flanks, retreats, the plain
  blow and spell) read `hunt-target`, still always the player, through a small protocol with a
  method for the player and one for a creature (`aim-height`, `target-facing`, `target-live-p`,
  `target-guarding-p`, `target-swimming-p`, `strike-target`, `shove-target`). No change in play.
- **A clip swapped into the running game no longer comes up silent.** `reload-sound` (the sfx
  picker's swap) freed the clip's old voices, and Harmony kept their unpackers for the next voices
  made, ended and, for a stopped loop or a cut one-shot, still paused: the new voices played
  nothing, until a second swap happened to get clean ones. `free-voices` now frees the unpackers
  too (Harmony's internal `free-unpackers` pool), so new voices get fresh ones.
- **The maul, a third weapon.** Two-handed, no shield (src/maul.lisp). The left button held charges
  the blow (15 stamina a blow, paid as it rises, and none without it; 0.4 s up, full at 1.35 s, 30
  stamina a second past the least, landing 0.19 s after the release and done 0.4 s later, the player slowed to 0.6
  of a walk with no run, jump or stamina coming back), and letting go strikes one creature: 18-24
  to 34-44, knockback 8 to 15 m/s with heft (the square root of `knockback-scale`, so knights and
  ogres move too, and what it throws into walls, bodies, lava, water or across ice pays there). A
  full blow always flinches (a boss rolls), knocks a shield or ward aside for 1.2 s (`reel` on
  creatures: the stagger frame held, no thinking, `shielded-p` false, so spells reach the front),
  and its kills gib from 0.1 overkill, the undead's always, so its skeletons can't be raised. A
  blow on no one living pulps a raisable corpse. The right button is the earthshake: 30 stamina,
  3-6 and a sure flinch (unless poised; bosses roll) to everything standing within 3 m all round,
  a 5 m/s shove out with heft, unblockable, nothing off the floor feels it, and it shares the
  bash's poise. Regular loot from level 2 on (`*loot-weapons*`, a third as likely as each other
  kind; level 1's first weapon stays the spear; ogre hoards too), so a seed's found weapon may be
  another kind than before. New: `attack-held` (the left button, set and cleared by
  `player-press`/`player-release`), `charge-time` and `blow-charge` on the player (saved, not
  `attack-held`, so a loaded charge comes down on resume), `push-creature :heft`, `hurt
  :gib-overkill`, the `swing-miss` generic, and the tooltip's `weapon-lines` generic in place of
  `(eq weapon :spear)` branches. Its strip is the renders of a 3D model built by script
  (`tools/render_maul.py`, `tools/blender_maul.py`, `art/maul/maul.blend`), each redrawn as pixel art
  by the image generator with the render as its first reference (`art/maul/restyle/`), since image generators
  couldn't keep its head upright in the plane of the blow (broadside, end-on and mace-like tries are
  in the art attic); `blender_sword.py` runs its `main` only when called, for its helpers. Also a hotbar icon and a loot sprite drawn, eight clips in
  `audio/sfx.md`, picked by ear (draw-maul 6, earthshake 6 at +10 dB, maul-crush 6, maul-hit 6,
  maul-swing 5, maul-charge 17, maul-full 6, maul-guard-break 6; draw-maul 5 is the spear's draw).
  The charge's cry is a one-shot, not a loop (a loop held while the charge grew sounded for good
  once stamina stopped it short of full), started once the button has been held `*maul-cry-delay*`
  (0.2 s, so a click has none) and cut off as the blow comes down: `cut-sound` (sound.lisp) pauses a
  one-shot `play-sound` returned until it is next played. `make_sfx.py` given clip names checks only their picks, since a worktree has only its own
  takes. The debug level's hotbar has it on key 6. The `:block`
  action reads "Block, alt attack" (the longer label ran into its key on Controls), and the Deepwardens' rule "No weapon is drawn".
- **The spear counters and sweeps.** A thrust that lands on a creature charging through the air
  (`charging-p`: an imp's pounce or ogre's leap in flight, a harpy's dive) is a counter
  (`swing-strike`'s spear method, `spear-counter`): 18 to 26, a sure flinch (a boss only a bonus),
  the jolt frame, the spear's enchantment, and a leaper dropping out of the air with no quake. The
  right button with the spear sweeps the haft through every creature in a 1.4 rad arc (the bash's
  rules, no enchantment, 15 stamina) to clear space. A first try held the right button to set the
  spear and skewered whatever came onto it every tick, walkers too: in play it stunlocked imps
  (the reset and the stamina came back faster than they did) and read as a bug against casters,
  which never walked onto it; it is gone, with its set frames and the `spear-set` sound. The
  shield's guard and bash became generics on the weapon (`guard-raise-time`, `bash-frame-times`,
  `bash-strike`), `looked-at-creature`'s test `blow-reaches-p`, and the sprite's frame
  `weapon-frame`. Four new poses (the jolt, the sweep's three, the wind-up and follow-through
  drawn again at the spear's full length, both their hafts lengthened by `tools/extend_shaft.py`,
  and the follow-through moved right, its spearhead off the screen's edge: `make_shield.py
  --side-margin` and the index's `:overhang`) and two sounds (`spear-impale`, `haft-sweep`). The
  `:block` action reads "Raise shield, sweep with spear".
- **A new footstep for the skeleton.** `step-bone` was take 3, a thin hiss of a click ringing
  0.29 s (a chasing skeleton steps every 0.23 s). It is now take 18: take 2, a quick dry
  clack-clack-clack of three bone clicks, pitched 1.5 semitones down (`step-bone-18.prompt.json`
  says how), picked by ear over fifteen takes from two newer prompts, kept in
  `step-bone-4`, `-8`, `-11` and `-14.prompt.json`.
- **Gold and dust on every level, and far fewer potions.** Gold and arcane dust are placed after the
  health and mana pickups, on the spots they leave, and over run seeds 1 to 30 half of a run's first
  levels had neither (run seed 5's first among them), the settlement's two thirds. `scatter-pickups`
  now leaves `*pile-spots*` (3) of them, and piles grow to hold the whole budget, so every one of
  the 120 levels gets all its gold and dust. Health and mana pickups were budgeted per monster (10
  and 15), which imp packs had doubled, and half of them were potions: a run handed out 66 potions,
  1,780 health and 2,670 mana to a 100-health, 50-mana player, who reached the boss with the bag
  full. They now restore `*health-per-monster-health*` (0.09) and `*mana-per-monster-health*` (0.18)
  of the monsters' total health (`monster-health`), and every 3rd is a potion: a run has 25 potions,
  810 health and 1,590 mana, the health about half of what a rough estimate of the fights takes. A
  save keeps the built pickups' kinds (`:pickup-kinds`), and one whose pickups differ, an older save
  too, starts its level fresh rather than marking the wrong ones taken, so `*save-version*` stays 4.
- **Level sweeps without a window.** `tools/levelcheck` builds generated levels and kit blocks in
  plain SBCL processes, with no window, GL, music or sound, several at once: `build-level` already
  needed no context, so `build-level-alone` (new `src/levelcheck.lisp`) builds into a bare scene,
  and the levels are a live game's (run seeds 1 to 10, 40 levels: layout, counts, creatures,
  pickups and warnings all matched). It prints a line per level and each depth's averages, or JSON
  records (`--json`), checks the kit (`--kit`, `check-kit` headless: 143 blocks in 5 s), and with
  `--strict` fails on the findings that are bugs. Runs 1 to 10 take 24 s with 4 workers against
  80 s through `reload-scene`. `build-level` keeps what its checks found in
  `*last-level-checks*`; `tools/blueprint --stale` builds only blueprints newer than their block.
  CI sweeps runs 1 to 3 and the kit on every push.
- **Holding the gates can always be finished.** A besieged town raids only with the wing's
  monsters, and once none were left `start-raid` set the raid timer to 0, which stopped the raids
  for good: a player who cleared the wing before two raids had come could never finish the
  quest. Now a wing with no raiders left breaks the siege (`siege-broken-p`, saved): no more
  raids, "The undercroft falls quiet", and the quest counts as held. A town whose siege is
  already broken doesn't offer the quest.
- **The town's way down is easier to find.** The recess north of the plaza had no light of its
  own, so its arch read as a dark gap between two walls; a torch now stands on each side wall in
  front of the landing (`tools/town_plan.py`). The automap's "Stairs down" was drawn at its
  block's middle, which in the town is the plaza where the player arrives; it now stands over the
  exit itself (`label-point`).
- **A frozen river in the ice caves.** A sixth network, `:frozen`: the lava river made of ice, a
  3 m channel of slick ice sunk 0.4 m between 2 m snow banks under icicles, and the slide, ice wall
  to wall. Its doorway kinds are `frozen` (7 × 3.5 m) and `slide` (3 × 3.5 m), and its banks open
  onto the ice caves through `ice` doorways, so it lives wholly in the ice wing and never meets
  lava. It burns nothing; its risk is control. The channel is the fastest road in the game, but
  it stops only on snow: bends carry a sliding player into the outer rock, and a monster struck
  on it skates into the walls. Ten blocks drawn by `tools/cave_plans.py`, nine with mirrors:
  `frozen-river`, `frozen-ford`, `frozen-bend`, `frozen-cavern`, `frozen-narrows`, `frozen-slide`,
  `frozen-slide-bend`, and the ends `frozen-spring`, `frozen-sink`, `frozen-slide-spring`
  (`frozen-slide*` rather than `rill`, which the creek took first). `*frozen-length*`
  (4 to 7) and `*max-frozen-rivers*` (1). `check-kit` is clean on all of them, with ogres too.
  Over run seeds 1 to 150, every level (601), 132 levels had an ice wing and 35 of them a frozen
  river, 4.5 blocks on average (1 to 9), with no unreachable doorway, bad ice join, stranded
  creature but ogres, or doorway opening onto nothing.
  Merged with the creek: over run seeds 1 to 60 (240 levels), 15 frozen rivers (4.1 blocks), no
  warnings.
- **Ice is a doorway's third liquid.** `kind-liquid` (the 5th element of `*connector-kinds*`) may
  be `:ice` beside `:lava` and `:water`: a pit floored with ice, which `middle-cell-p` checks in a
  doorway's middle and whose depth its plug reaches down to. `(level-map)` draws a frozen river's
  blocks as `*`.
- **Walkers keep off ice when they can.** `nav-flood` charges a step onto a slippery footing
  `*nav-ice-cost*` (1.5) times its length for walkers (`*nav-hazards*` `:avoid` and `:wade`), so
  paths keep to a frozen river's banks and cross it the short way. Straight walks and flyers are
  unchanged.
- New kit blocks change what each seed grows, so an older save on a generated level starts fresh
  with the usual warning.
- **Gold is an item in the bag.** The spellforge branch added a `:gold` item kind and the
  settlement, built beside it, a purse slot on the player; their merge kept the purse, so the item
  was never given. Gold is now the bag's `:gold`, in stacks of 999: pickups and kill gold go in
  with `give-item`, prices take it with `take-item`, and the purse label in the HUD's lower-right
  corner is gone (the talk panel still says how much). A pile the bag can't hold all of leaves a
  pile of the rest (dust's too, which lost it), kill gold that doesn't fit falls where the monster
  died, and a sale or quest reward with no room for its coins is refused. Piles are scaled to
  their depth as they're placed (`gold-coins`), not on taking, so a dropped pile holds what it
  says, and a save's `:drops` keep their counts. An older save's purse comes into the bag through
  `(setf gold)`, so `*save-version*` stays 4.
- **A waterfall made of the water's own texture.** Its white streaks were hashed lanes of solid
  white an eighth of a metre wide, crude beside the textured water around them, and the texture
  stretched eight times was still blocky. The sheet is now two layers of the water texture,
  only twice as long down its length and rippling across like the surface, pouring at two speeds
  and averaged, their brightest texels softly whitened, more toward the foot: the surface's grain.
- **Climbing out onto a ledge just under the water.** A swimmer climbed out only onto a ledge
  standing over the surface, so a creek ford's sill (0.15 m under it) and a waterfall's lip
  stopped them dead, and only the banks could be climbed. `ledge-ahead-p` now also takes a ledge
  up to `*climb-out-depth*` (0.3 m) under the surface.
- **No gap at the top of a waterfall.** The sheet hung in the middle of the metre-wide opening it
  pours through, so from above the dark drop showed either side of it and the lip was bare rock.
  `add-waterfall` now finds the pool it pours from (within `*spill-reach*`), stands the sheet at
  the opening's far edge, and lays a spill of water at the pool's height from the pool over the
  lip to the sheet's top.
- **The creek, a cave river of water.** A fifth network (`:creek`, doorways `creek` and `rill`,
  `*creek-length*` 4 to 8, `*max-creeks*` 1, `%` in `(level-map)`): rock caves with deep water a
  storey down between 45° banks, built like the lava river but two storeys (three for the falls).
  Twelve blocks, all drawn by `tools/cave_plans.py`, which now writes a plan per storey: `creek`,
  `creek-bend`, `creek-ford`, `creek-cavern`, `creek-narrows`, `creek-falls`, `rill`,
  `rill-sump`, and the ends `creek-spring`, `rill-spring`, `creek-sink` and `creek-sink-sump`,
  whose underwater doorway starts a flooded run. No creature swims, so walkers cross only at the
  fords' **shallows**, a new liquid kind (`:shallows`, a blueprint's `shallow`): a hand of water
  level with the deep water beside it, waded by everything. **Waterfalls**
  (`src/waterfall.lisp`, a blueprint's `falls`): a sheet of water pouring in lanes, foam churning
  at its foot and a looping roar (`waterfall`, a new clip). `*connector-kinds*` gives each kind
  with a middle its liquid (`kind-liquid`), which replaces the canal's special cases
  (`under-channel-p`), and `check-kit` swims a block with a rill's doorway. A block may now have
  doorways of two networks' kinds: the generator keeps a network per family, and leaves out a
  block that would start another of a family already full. `check-kit` is clean.
- **A level has a creek 56% of the time.** Its weights decided little (every level at full weight,
  94% at half), so a network may carry a chance a level has one at all, rolled from the level's
  seed on a random state of its own (`network-barred`): `*creek-chance*` 0.6, the creek's weights
  halved. Over run seeds 1 to 100 (300 levels): 6.4 creek blocks on average, never two, every
  doorway reachable, only ogres stranded; flooded runs on 27% of levels (11% before), the sink
  starting them. Creek blocks cost 6.1 ms of GPU a frame against the canal's 6.5 (seed 17, level 4).
- **Music from a composition plan.** `tools/gen_music.py --plan FILE` sends ElevenLabs a plan of
  timed sections (`music_v2_5`'s chunks, each its text, styles and length) in place of a prompt,
  so a track can be written to a cut: `audio/prompts/music-trailer-plan.json` is the trailer's,
  six sections on its join cards and cuts at 160 BPM, and its take 2 is the trailer's score.
- **The rift's sound lands on its flash.** `rift-blink` (take 14) is a low hum swelling for half
  a second into a bright burst at 0.55 s, while the flash where something steps through a rift
  lasts 0.43 s, so the burst came after it was gone. It now starts 0.42 s in (`start=0.42` in
  `audio/sfx-picks.txt`, a new flag of `tools/make_sfx.py`, faded in over 30 ms; the picker keeps
  it), 0.4 s long with its burst 0.1 to 0.3 s in.
- **A new ice cave, `ice-sheet`.** Every other ice cave sinks its frozen pond 0.2 m inside a
  snow shore, which stops a skating monster at its ledge; this one, 2 × 3 cells and narrow, has
  its ice flush to the rock, snow only at its four doorways (north and south on opposite cells)
  and icicles over it, so a blow sends a monster sliding into the walls. Drawn by
  `tools/cave_plans.py` (`ice_sheet`), tagged `room`, weight 0.5; `check-kit` is clean, with
  ogres too. A new block changes what seeds grow: seed 12345's last level no longer has the hall
  the trailer's knight and ogre were filmed in (the trailer's takes leave it out,
  `*generator-blocks*`).
- **Knockback on ice carries and hurts.** On ice a creature's walk and a blow's knockback share
  its momentum, so a hunter kept steering through the push (`skid-path`), braking it within a
  metre or two, and counted as walking, so the wall it was thrown into never hurt it. Now it is
  `shoved-p` on ice while faster than its walk reaches there (`walk-top-speed`: walk speed times
  the footing's `:top-speed`), sliding on the ice's drag alone, and a hit faster than its walk
  could carry it is an impact (`slide`). A Force burst at the forge's cap throws an imp about
  4 m across ice against 2 before.
- **A sleeping Warded boss no longer hums across its whole level.** Its ward's loop played from
  the moment the level was built, and past `*sound-max-distance*` (50 m) a sound gets no
  quieter, so on the run's last level the hum was heard from anywhere. `update-ward` (boss.lisp)
  holds it only once the boss is awake (`dormant-p`).
- **Bosses and elites walk with strides their size.** A walk frame came every `stride` metres
  whatever size the creature was drawn, so a boss (1.6 times its kind and more) cycled its legs
  1.6 times too fast in short, skittering steps, and an elite (1.15) a little. `stride-length`
  (creature.lisp) is the stride at `size-scale`, for the walk's frame and the footsteps timed
  from it.

## November 6, 2026 v0.1.0

- **The release publishes the Windows archive.** The archives are uploaded as files of their
  own (`archive: false`), but `download-artifact` unpacks any that is a zip, so the publish job
  found `hexmaw-0.1.0-windows-x86_64` as a folder and failed before making the release; the
  itch job would have failed on it too. Both download steps now pass `skip-decompress`.
  Dispatch runs never reach the publish job, so only the first tag found it.
- **Playable on software OpenGL.** A Windows VM with no 3D driver (Mesa's llvmpipe) ran the
  game at 2 to 3 fps; reproduced here at 4 (llvmpipe, 4 cores, 1280×720). Three causes: drawing
  every pixel; Trial's loop catching up every tick a slow frame took (27 a frame, 80 of 270 ms),
  which made the next frame slower; and two passes the window's size that did little (an empty
  menu pass, 25 ms, and the blend over it). Settings has a Render scale (full to ¼, the world
  scaled up without smoothing; the HUD, hands and menus stay sharp in a pass of their own); a
  frame runs at most `*max-ticks-per-frame*` (5) ticks; the menu pass draws only while a panel is
  up, and the HUD pass, which draws the world as its background and the menus over all, is what
  reaches the screen. Now 11 fps at full scale, 28 at ½, 44 at ¼. The frame counter shows tick
  and draw time.
- **Menu buttons click wherever they are drawn.** A panel's column had a guessed height (48 a
  row, 30 a line of text, a slack of 10 that the grid's cell margins ate), and since Jersey 15 a
  line measures 35 and the title 55, so the last rows hung out of the column, where Alloy sends no
  click: the death and victory screens' only button took clicks on 7 px of its 48, the shop's and
  every townsperson's Leave on about half, Controls' Reset and Back on 21 (a Windows
  playtester's report; it happens on Linux the same, at any window size). The column now gets the
  screen's whole height and centres its rows itself, or lays them from the panel's top as far
  as they fit (`panel-backdrop`, `menu-column`), the forge's two columns in one grid row; Controls' body was also 7 px wider than
  its column. `menu-layout-problems` and `menu-click-problems` (menu.lisp) check the panel on
  screen.
- **A Windows build quits with TerminateProcess.** With Mesa's software OpenGL beside the
  exe (a VM with no 3D driver), the game could hang after its window closed, and Task
  Manager couldn't end it: an exit, even an abort one, goes through ExitProcess, which runs
  every DLL's shutdown after killing the other threads, and `libgallium_wgl.dll`'s waited
  there for one of its own. `quit-process` (dist.lisp) still runs Deploy's quit hooks and
  writes out the log and the streams, then ends the process without any DLL's shutdown
  (`terminate-process`), as do the self-test's watchdog and its start-up error exit.
- **The Windows release builds on SBCL 2.6.9.** Under 2.4.10 its image dump crashed on CI
  ("access violation in dynamic space") on some commits and not others, the same commit
  alike on every re-run, whatever it changed: one that touched only Markdown failed. The same
  commits dumped under 2.6.9. Linux stays on 2.4.10, whose binary runs on ubuntu-22.04's glibc
  (2.6.9's needs 2.38). Release.yml's `SBCL_VERSION_WINDOWS`.
- **The game's `impact` is its own.** The projectile's `impact` (spells.lisp) was Trial's
  symbol, so its DEFUN replaced Trial's physics generic; a macOS build that loaded Trial's
  rigidbody again then failed on it ("TRIAL:IMPACT already names an ordinary function").
  `hexmaw` now shadows it.
- **Builds for Linux, Windows and macOS, and a release pipeline.** The game has a version,
  `:version` in `hexmaw.asd` (0.1.0), which Trial reports with the commit as `0.1.0-<hash>`
  and the death and victory screens show under the seed. A build answers Trial's command
  line: `hexmaw version`, `hexmaw check` (files and shipped libraries, `check.txt`) and
  `hexmaw selftest` (the window, the menu, a generated level, a screenshot, a clean quit,
  `selftest.txt`); with no arguments it plays as before. Its log and F12 screenshots go to
  the user directory with the saves. `tools/setup-ql` pins the two library dists in one
  place. `tools/notices` writes `THIRD-PARTY-NOTICES.txt` from the dependency tree and
  `notices/`, and its `--check` fails on a copyleft library outside the three LGPL ones
  Alloy brings (text.editing, utilities.print-items, flexichain), or a release with no
  licence text. The build ships `README.txt` (from `README-PLAYERS.txt`), `EULA.txt`,
  `CHANGELOG.md`, the notices and `licenses/`, with the LGPL libraries' sources.
- **Settings for the playtest: fullscreen, mouse sensitivity and key bindings, kept in a
  file.** Settings gains Fullscreen (the monitor's own resolution, or the 1280×720 window),
  Mouse sensitivity (¼× to 4× the old speed, 1× in the middle) and Controls, two pages of
  actions to rebind by pressing a key or mouse button (Esc cancels; an input taken from
  another action says so; Reset to defaults). The defaults are the old keys. Every key and
  button now goes through a binding table (`src/input.lisp`), and the HUD's key names follow
  it. Those settings, the volumes and Show FPS are kept in `settings.lisp` in the user
  directory (`src/settings.lisp`), read before the window opens; they used to be lost when
  the game closed.
