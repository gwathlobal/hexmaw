# A visual spellforge: proposals

**Status (2026-12-17): tier 1 is built, and tier 3's forging moment** (`src/forging.lisp`; the
altar slots were turned down; tier 2, the preview, skipped). Tier 1, with the round sigils of the first mockup redrawn at 20
art pixels as every rune's picture (`forge-visual/mock-round-forge.png` was the try that led there),
not the square badge and pips below, as "Recommended first slice" below plans it, except
that resistances are a short line in the element's hint ("Resisted: rime hags 75%, skeleton
warriors 50%. Weak: …"), not monster faces. Kind and element tiles set what they show directly,
instead of cycling. What it is now is in CLAUDE.md's `src/forge.lisp` and `src/inventory.lisp`
entries. Screenshots of the built screen: `forge-visual/built-*.png`. Later the world behind the panel was
calmed (the HUD, weapons and the altar's sigil hidden, the world blocked out):
`forge-visual/before-calm.png` against `built-calm-altar.png` and `built-calm-hall.png`. Then its
rows were held in place whatever the number of effects (`built-steady-1.png`, `built-steady-3.png`),
the cards spaced and the description led by its delivery (`built-spaced.png`, `built-rune.png`);
then a line per effect in the description, the dials' wording matched to it (`built-lines.png`). The altar is now a forge shaped like a maw (`src/forge-altar.lisp`; `forge-altar-front.png`,
`-sanctum.png`, `-town.png`, `-forging.png`; concepts in `art/forge/concept-*-1.png`); the forging plays in
beats (`forging-beats.png`, `forging-touches.png`); the enchanting on the lip is still to come.

The spellforge works, but it reads like a form. This is a set of ideas for making it show
pictures in place of most of its words, so players take it in faster and so it looks good in a
trailer. Nothing here is built yet. The pictures are in `docs/forge-visual/`. The mockups are
made by `docs/forge-visual/mockup.py` from the game's own icons, sprites and font, plus a real
in-game frame of the frost nova. Nothing in that script ships.

## The forge as it is

Screenshots at 1280 × 720, taken from this branch with every effect known:

| Draft | Screenshot |
| --- | --- |
| Fire Bolt (the default draft) | `now-fire-bolt.png` |
| Frost nova with a slow, area 1.5 m | `now-frost-nova.png` |
| Heal over time plus a ward, cast on yourself | `now-heal-ward.png` |
| Sword enchanted with shock and knockback | `now-enchant-sword.png` |
| Shock beam over time, knockback, drain (three effects) | `now-shock-beam.png` |

![The frost nova today](forge-visual/now-frost-nova.png)

The whole screen is buttons whose labels are sentences ("Effect: Damage", "Element: Frost",
"Delivery: Nova"), with text between them. The text is in four places:

1. **The explanation box** (`effect-about`, under the dials). This is the heaviest part: 20 to 45
   words of small, dim text about one effect at a time. It covers the element's quirk, who
   resists it ("Arc votaries take a quarter; gale wraiths take half"), what time and area do, and
   for Absorb a whole paragraph. Its box is sized for the longest text a dial could bring, so it
   takes up room even when it says little: on the heal-plus-ward draft it holds one line inside
   a box sized for two. The player has to read it to learn anything, it describes only the
   effect last touched, and in a trailer it is unreadable.
2. **The readout** (`forge-readout-text`): the name, the cost, the dust, and the tier's reason,
   all in one sentence: "Frost Nova of Binding - 51 MP a cast, 101 dust to make. Mana: power 101
   is over 40". The most important fact, what a cast costs and why, is the end of a run-on line.
3. **The tier line**, the end of that sentence ("Mana: it heals", "Stamina: power 39 is over
   14"). The rule it states is right, but it is a sentence, and it never points at the control
   that caused it.
4. **The dials and their labels**: "Amount 10-14", "Time at once", "Area one", "On what it
   strikes", "No area", "Instant". They are short, but there are three to nine of them, each the
   same tan bar, so nothing tells a slow from a damage dial at a glance.

What the screen never shows is the spell itself: not its look (the frost flight and burst, the
nova's dome), not its icon, nothing of its shape. A spell's art exists (`*spell-looks*`, the
novas' domes and lightning, the beams, the weapon and rune icons, `*spell-icons*`) but the forge
doesn't use any of it. On the frost-nova screen, counting labels, the explanation and the readout,
the player sees about 110 words. On the three-effect beam it is about 130.

## Ideas, in tiers

### Tier 1: pictures for parts (cheap, mostly UI work)

**An icon per part.** Effects and elements already have pixel icons in
`data/sprites/icons/weapons.png` (flame, snowflake, lightning, blood drop, cross, shield,
hourglass, shockwave, whirlpool). Deliveries have none. `delivery-icons.png` is a first pass at
them, drawn in the manner of `tools/draw_weapon_icons.py`: projectile, seeker, beam, nova,
touch, self, and the sword for a weapon. In the redesign:

- the "Delivery: Nova" button becomes a row of seven tiles with the chosen one framed in gold,
  and a single line under it ("Nova: bursts round you, 5 m");
- "Effect: Damage" + "Element: Frost" become one big tile showing the snowflake, plus three small
  chips (flame, snowflake, bolt) for the elements the player knows. An element they don't know
  yet is shown greyed out or as a locked glyph, so the screen teaches what glyphs are out there
  without the note having to say so;
- "On what it strikes" and "On you" become an arrow pointing out, or an arrow curling back.

![Delivery icons](forge-visual/delivery-icons.png)

**One picture per rune, the same everywhere.** Today a rune's icon is only its first effect's
(`spell-icon`), so Fire Bolt, Flame Lance and Fire Ray are the same flame, and Frost Nova and
Frost Seeker the same snowflake. A rune's picture is made from its parts, and it is a single
20-pixel image that the bag, the hotbar, the tooltip and the forge all show, just at different
sizes:

- the first effect's icon, exactly as the inventory draws it now;
- a badge in the bottom-right corner with the delivery's glyph: an arrow for a projectile, a
  curving arrow for a seeker, a ray for a beam, a ring for a nova, a spark for touch, a figure for
  self;
- a coloured pip in the bottom-left for each further effect (violet knockback, sand slow, red
  drain, gold ward, and so on).

The top corners stay empty, because the game draws the key there and, on the hotbar, the off
hand's cell. The cell's border keeps its tier colour, so Fire Bolt and Flame Lance (both fire
projectiles) still differ: one is plain and the other stamina green.

![Compact rune pictures](forge-visual/compact-sigils.png)

How it looks in the inventory (`mockup-inventory.png`, drawn over a real screenshot of the same
bag, `inventory-now.png`). The tooltip shows the picture at three times the size at its head. It
is placed beside the bag here so both can be seen; in the game it sits up and to the right of the
pointer, as now (`inventory-tooltip-now.png`):

![Mockup: the inventory with rune pictures](forge-visual/mockup-inventory.png)

The forge mockup uses the same picture: twice the size in the rune list and on the Make button,
six times in the header. At six times the badge reads plainly, which is the price of one picture
at every size. A first try drew a separate, larger sigil for the forge (a stone disc with the
delivery as its frame, `sigils.png`). It was dropped because it couldn't fit a 20-pixel cell, so a
rune would have looked different at the altar and on its key.

- *Cost:* a drawing script (`tools/draw_forge_icons.py`, or more frames in
  `draw_weapon_icons.py`) for 7 delivery icons, 6 badge glyphs and the pips, then
  `tools/restyle.py --house`. In the game a rune's picture is its icon plus a badge and up to two
  pips, drawn as extra quads in `weapon-slot` and the bag cells, and as stacked atlas cells in
  Alloy. About half a day for the art and a day to draw it in all four places.

**Dials as pictures.** One control per kind of quantity, each a picture of what it measures:

- *Amount*: a row of pips that fill as it grows, with the range ("10-14") small underneath;
- *Time*: a clock that fills, or a spark meaning "at once";
- *Area*: a disc inside a faint ring drawn at the most it can be, so 1.5 m of 3 shows as half the
  ring, and "one target" is a dot.

They are still `forge-slider`s (drag, wheel and keys work as before), drawn differently.

**Cost and tier as a gem and a gauge.** The cost moves out of the readout into a gem in the
tier's colour (the colours `*tier-colors*` already gives the bag: plain, green, blue) and a short
number, "51 MP a cast". The dust shows as the dust pile icon and a number. Under it a **tier
gauge**: one bar split into Free (power to 14), Stamina (to 40) and Mana, with a needle at the
draft's power. Turning a dial moves the needle, so the player can see how far a spell is from the
cheaper tier, which no sentence tells them today.

**"Why it isn't free" as a highlight.** `tier-fault` already knows the cause ("it lasts", "its
area is over 1.5 m", "a nova costs mana", "it heals"). If it also says which part is to blame (the
delivery, one effect's kind, its time, its area, or the power overall), the forge can flash that
control in the tier's colour. The gauge's needle covers the "power N is over M" case. The sentence
can move into that control's tooltip.

**Less text, on hover.** The explanation box goes away. Each control gets a one- or two-line
tooltip when hovered or focused (the box already follows focus through `*forge-about-index*`).
Who resists an element shows as monster faces (the front cell of each turnaround, small) with
"½", "¼" or "×1.5" beside them, in place of "Arc votaries take a quarter; gale wraiths take half".
What stays as text: the spell's name, the cost number, the delivery's one line, each dial's
number, the forge's note when something can't be made (dust, bag room), and the Make/Leave
buttons. In the mockup the screen carries about 25 words, plus one hover line of 9.

![Mockup: the frost nova redesigned](forge-visual/mockup-frost-nova.png)

The mockup, at 1280 × 720, has the rune's picture and name, the cost gem and dust, the tier gauge, the
delivery tiles, two effect cards with their dials as pictures, the empty third slot, a hover line
on the slow's area dial, and a preview box (tier 2). It fits with more room to spare than today's
three-effect drafts have: today's tallest takes 715 of the 720 rows.

### Tier 2: a live preview (medium to large)

Show the spell being cast instead of describing it. Three ways, cheapest first:

1. **Card animation.** In an Alloy box: the draft's real flight and burst strips (`*spell-looks*`)
   played over a still of a room, with a dummy (the imp's front cell), the numbers as they would
   roll, and the slow or burn icon over its head. The nova and the beam don't have sprites (they
   are shaders), so this case would need short looping clips pre-rendered from the game for each
   look, or a stand-in made of their spark ramps. Cost: about two days. It looks like a game, but
   not like a real cast.
2. **In the world, beside the panel.** The forge panel moves to the left half, and the right half
   shows the real room in front of the altar, where a target dummy stands. Each change to a dial
   recasts the draft there for real: the real projectile, nova dome, beam, statuses and auras.
   The world stays frozen except for the preview's own spell, the dummy and their effects. That
   needs a "preview" set that `frozen-p` lets through, a dummy creature that can't die and never
   counts toward kills, gold or the run, and a way to make sure nothing the preview spell does
   gets into a save. It also needs **damage numbers**, which the game doesn't have yet (a world-space
   HUD label in the HUD font that rises and fades). Cost: three to five days, mostly in making sure
   nothing leaks. **This is the trailer shot**: dials moving and the real spell changing in front
   of the altar.
3. **A viewport.** A second render of a tiny room through a pass of its own, drawn into the panel.
   It is the cleanest version, but it is the most work: a scene with its own lights and lamp
   buffer, a camera, and the fixed cost per pass under software OpenGL ("Slow machines").
   Not recommended.

### Tier 3: crafting in the world (large; for the trailer first)

- **A forging moment.** On "Forge it", the panel fades. The camera tilts to the altar, the
  rune's picture burns itself onto the altar stone stroke by stroke (drawn in the house style at
  64 texels a metre, like `altar-sigil` and the grave and gale signs), the hands take on the
  spell's motif, and the rune tablet rises out of the light and flies to the hotbar, about 1.5
  seconds, skippable. Cost: two to three days. It uses existing pieces (the hand motifs, sign
  drawing in the manner of `tools/draw_*_sign.py`, `loot-rune-<look>` tablets, sparks) plus a
  camera move. A strong trailer moment that costs the player nothing in time.
- **Slots on the altar.** The glyph tablets the player finds (`glyph-frost`, `glyph-area`, ...)
  are laid into slots on the altar with first-person hands, and the delivery chosen by turning a
  carved ring. It is a pleasure the first time and a chore the twentieth, and dials still need a
  panel. It would need new hand poses (generated with `tools/gen_image.py`, as the hand motifs
  were), a model of the altar's top, and its own controls. Best left as a later idea, or kept to
  the first visit as a tutorial.

## Constraints

- **House style.** Icons are pixel art at the HUD's art pixel (×2 at 720 rows, ×3 at 1080), on
  the palette, through `restyle.py --house`. Sigils drawn on the altar are 64 texels a metre.
  Gauges and dials drawn with Alloy's shapes use flat palette colours and whole pixels: no
  gradients, no soft edges.
- **Layout.** 1280 × 720 is the binding case, and the column rule in `menu.lisp` still holds: a
  panel's rows are laid out at their real sizes, never guessed. Icons make rows easier to size
  than wrapped text did.
- **Text checks.** `tools/forge_text.sh` and `menu-text-problems` keep working on whatever text
  remains (names, tooltips, the note). A new check would make sure every icon a draft can show
  exists (a delivery, a look or an effect with no frame is an error), and `menu-layout-problems`
  still covers the tiles.
- **Art is AI-made or drawn by script.** Icons, badge glyphs and pips come from a
  `draw_*.py` script, as all the HUD icons do now. A dummy, an altar close-up or new hand poses
  would be generated with `gen_image.py` and attach the style anchor.
- **Alloy can draw pictures.** The splash already uses `simple:icon` with nearest filtering, and
  an icon has a `size` and `shift`, so one cell of an atlas strip can be drawn without cutting
  the strip into files. This hasn't been tried on an atlas yet.

## Recommended first slice

**Tier 1 whole, without the preview:** the icon tiles, the rune pictures, the dials as
pictures, the gem and tier gauge, the highlight on the part to blame, and hover tooltips in place
of the explanation box. This removes the most text and is the biggest win for the player: the
gauge and the highlight teach the tier rules, which today are only a sentence at the end of a
line. It also gives a trailer a clean, colourful screen, and runes that differ at a glance. It needs no change
to how spells work, only to how the forge draws them, plus one extra value from `tier-fault`.

Rough plan by file:

- `tools/draw_forge_icons.py` (new): delivery icons, the badges' glyphs, the pips and the gem,
  into `data/sprites/icons/forge.png` with its index. Then `restyle.py --house` and
  `art_audit.py`.
- `src/spells.lisp`: `tier-fault` also returns its culprit (`:delivery`, `(:effect n :kind)`,
  `(:effect n :duration)`, `(:effect n :area)` or `:power`); `tier-reason` passes it on.
- `src/forge.lisp`: `build-panel` rebuilt around a delivery tile row, effect cards (an icon tile,
  element chips, three dial controls), a header (the rune's picture, name, cost gem, dust, tier gauge) and a
  tooltip line that follows focus. `forge-slider` gets three looks (pips, clock, ring). The
  explanation box and `about-lines` go; `effect-about` becomes the source of the tooltips, cut to
  a line or two each. `refresh-readout` also moves the needle and the highlight.
- `src/menu.lisp`: an atlas-cell icon element (a `simple:icon` with `size` and `shift`), and a
  rune's picture as its icon, badge and pips stacked.
- `src/sword.lisp` and `src/inventory.lisp`: `spell-icon` gives the badge and pips too; the hotbar
  slot, the bag cell and the tooltip's head draw them; `spell-lines` stays as it is.
- `tools/forge_text.lisp`: fewer texts to check; add the check that every icon exists.
- `CLAUDE.md`: the forge entry, once built.

About three to four days. After that, the forging moment (tier 3, first item) is the cheapest big
trailer piece, and the preview in the world (tier 2, option 2) the most useful one for players.
