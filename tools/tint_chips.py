#!/usr/bin/env python3
"""Give the broken stone of the bosses' lairs' wall pieces the colour of the stone they are set in.

    tools/tint_chips.py art/lair/rift-2.png /tmp/lair/rift-tinted.png
    tools/tint_chips.py art/lair/pit-1.png /tmp/lair/pit-tinted.png
    tools/tint_chips.py art/lair/post-2.png /tmp/lair/post-tinted.png
    tools/tint_chips.py art/lair/pyre-1.png /tmp/lair/pyre-tinted.png
    tools/tint_chips.py art/lair/crypt-1.png /tmp/lair/crypt-tinted.png
    tools/tint_chips.py art/lair/storm-2.png /tmp/lair/storm-tinted.png

The generator drew pale grey chips round each, which stood out from the dark red pillars and grey
walls. Each piece's figure is outlined by hand below, in the sheet's pixels (none for a piece that is
all broken stone, a crater or claw marks); whatever
in its cell lies outside the outline, but the magenta, takes the hue and saturation of its wall's
texture and that texture's brightness, a little down: they lie in the shade of the break.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

PIECES = {'rift-2': [
    # The knight in the wall and the face, on the pillars.
    ("data/textures/pillar-stone.png", (4, 4, 380, 508),
     [(130, 130), (145, 100), (165, 95), (190, 105), (212, 130), (216, 170), (235, 180), (245, 150), (262, 160),
      (290, 170), (308, 195), (310, 225), (325, 240), (328, 262), (300, 268), (275, 255), (270, 290), (245, 325),
      (225, 340), (222, 372), (185, 372), (150, 345), (130, 320), (120, 280), (112, 300), (108, 380), (112, 420),
      (122, 450), (112, 492), (80, 494), (55, 450), (55, 410), (53, 330), (63, 290), (68, 240), (75, 215),
      (100, 200), (118, 180), (130, 180)]),
    ("data/textures/pillar-stone.png", (774, 4, 1146, 508),
     [(935, 150), (965, 133), (1000, 140), (1018, 170), (1022, 220), (1015, 250), (1030, 285), (1060, 270),
      (1085, 262), (1092, 280), (1078, 300), (1087, 345), (1070, 354), (1055, 380), (1030, 380), (1015, 355),
      (988, 348), (983, 330), (1000, 312), (985, 288), (965, 308), (940, 288), (932, 320), (927, 347), (905, 352), (885, 347),
      (848, 347), (843, 300), (820, 265), (835, 250), (870, 256), (900, 285), (893, 255), (900, 210), (915, 168)]),
    # The arm, on the walls.
    ("data/textures/wall-stone.png", (390, 4, 762, 508),
     [(640, 118), (668, 135), (665, 185), (640, 210), (590, 235), (560, 265), (580, 300), (572, 322), (542, 326),
      (542, 470), (532, 492), (503, 460), (493, 332), (450, 334), (450, 303), (488, 293), (478, 260), (480, 220),
      (495, 200), (495, 170), (537, 170), (537, 205), (560, 210), (580, 180), (585, 140), (605, 120)]),
], 'pit-1': [
    # The crater, on the walls, and the claw marks, on the pillars.
    ("data/textures/wall-stone.png", (774, 4, 1146, 508), None),
    ("data/textures/pillar-stone.png", (1158, 4, 1532, 508), None),
], 'post-2': [
    # The tally, lifted off its tablet (MARKS), and the broken crown, on the pillars.
    ("data/textures/pillar-stone.png", (4, 4, 380, 508), None),
    ("data/textures/pillar-stone.png", (774, 4, 1146, 508), None),
], 'crypt-1': [
    # The burial niches, on the walls: their stone, not what lies in them.
    ("data/textures/wall-stone.png", (4, 4, 380, 508), None),
    ("data/textures/wall-stone.png", (390, 4, 762, 508), [(422, 190), (728, 190), (728, 304), (422, 304)]),
    ("data/textures/wall-stone.png", (774, 4, 1146, 508),
     [(804, 190), (1112, 190), (1112, 290), (1078, 330), (1048, 402), (1015, 370), (990, 304), (804, 304)]),
]}

# Scratches the generator drew on a tablet of stone, wanted alone: (cell, the boxes they lie in). What is
# not dark, or right beside dark, goes to the background.
MARKS = {'post-2': [((4, 4, 380, 508), [(64, 114, 326, 205), (62, 208, 328, 306), (54, 312, 333, 388)])]}

# Shadows, and lightning, burnt into a wall: (cell, brightness under which a texel is the stain). Made one flat soot, its
# lighter clumps a shade up, and the brown fringe the generator blended into the background taken away.
SOOT = {'pyre-1': [((4, 4, 380, 508), 75), ((390, 4, 762, 508), 75)],
        'storm-2': [((1158, 4, 1532, 508), 75)]}

ASHEN = {'storm-2'}

# Painted out: (outline, the texels off to clean metal like it). The storm god's bolt on the bell, which said
# too much: the shading round it spread over it, with that metal's grain.
PAINTED_OUT = {'storm-2': [([(268, 764), (278, 772), (269, 783), (291, 793), (291, 797), (264, 817), (281, 822), (281, 828),
                             (244, 857), (236, 857), (253, 830), (236, 828), (236, 822), (264, 799), (239, 798),
                             (239, 791)], (26, 44))]}


def grown(mask, by):
    """MASK grown BY pixels every way."""
    out = mask.copy()
    for dx in range(-by, by + 1):
        for dy in range(-by, by + 1):
            if dx * dx + dy * dy <= by * by:
                out |= np.roll(np.roll(mask, dy, 0), dx, 1)
    return out


def paint_out(sheet, outline, off):
    x0, y0 = (min(p[k] for p in outline) - 20 for k in (0, 1))
    x1, y1 = (max(p[k] for p in outline) + 20 + max(0, off[k]) for k in (0, 1))
    a = sheet[y0:y1, x0:x1]             # only round it: the whole sheet takes minutes
    outline = [(x - x0, y - y0) for x, y in outline]
    mask = Image.new("L", (a.shape[1], a.shape[0]))
    ImageDraw.Draw(mask).polygon(outline, fill=255)
    hole = grown(np.array(mask) > 0, 7)
    was = a.astype(float)
    blur = lambda v: sum(np.roll(np.roll(v, i, 0), j, 1) for i in range(-6, 7) for j in range(-6, 7)) / 169
    grain = was - blur(was)
    fill = was.copy()
    fill[hole] = was[grown(hole, 6) & ~hole].mean(axis=0)
    for _ in range(1500):               # its edges' colours, spread smoothly over it
        near = (np.roll(fill, 1, 0) + np.roll(fill, -1, 0) + np.roll(fill, 1, 1) + np.roll(fill, -1, 1)) / 4
        fill[hole] = near[hole]
    for y, x in np.argwhere(hole):
        g = grain[y + off[1], x + off[0]]
        a[y, x] = np.clip(fill[y, x] + (g if np.abs(g).max() < 25 else 0), 0, 255)


def main():
    src, out = sys.argv[1:3]
    im = Image.open(src).convert("RGB")
    a = np.array(im).astype(int)
    for outline, off in PAINTED_OUT.get(Path(src).stem, []):
        paint_out(a, outline, off)
    for (x0, y0, x1, y1), boxes in MARKS.get(Path(src).stem, []):
        near = np.zeros(a.shape[:2], bool)
        for bx0, by0, bx1, by1 in boxes:
            near[by0:by1, bx0:bx1] = True
        dark = near & (a.max(axis=2) < 62)
        # Not the stone's own specks: a scratch has a good deal of dark round every bit of it.
        crowd = sum(np.roll(np.roll(dark, i, 0), j, 1) for i in range(-5, 6) for j in range(-5, 6))
        dark &= crowd > 30
        lip = dark.copy()               # a lip of pale stone right and below each scratch
        for dx, dy in ((5, 0), (0, 5), (5, 5), (3, 3)):
            lip |= np.roll(np.roll(dark, dx, 1), dy, 0)
        cell = np.zeros(a.shape[:2], bool)
        cell[y0:y1, x0:x1] = True
        a[cell & ~lip] = (255, 0, 255)
        a[cell & lip & ~dark] = np.clip(a[cell & lip & ~dark] * 1.25, 0, 255)
    for (x0, y0, x1, y1), most in SOOT.get(Path(src).stem, []):
        cell = a[y0:y1, x0:x1]
        value = cell.max(axis=2)
        stain, clump = value < most, value > 48
        cell[~stain] = (255, 0, 255)
        cell[stain] = (12, 10, 10)
        cell[stain & clump] = (26, 22, 21)
        if Path(src).stem in ASHEN:
            # Thin branches vanish among the stone's dark joints: thicker, with a rim of burnt white stone.
            core, rim = grown(stain, 3), grown(stain, 7)
            cell[rim] = (92, 85, 79)
            cell[core] = (14, 12, 12)
    im = Image.fromarray(a.astype("uint8"), "RGB")
    hsv = np.array(im.convert("HSV")).astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    ground = (r > 150) & (b > 150) & (g < 110)
    for texture, (x0, y0, x1, y1), outline in PIECES.get(Path(src).stem, []):
        t = np.array(Image.open(texture).convert("HSV")).reshape(-1, 3).astype(float)
        t = t[t[:, 2] > 40]                       # the stone, not its joints
        hue, sat, val = np.median(t[:, 0]), np.median(t[:, 1]), np.median(t[:, 2])
        body = Image.new("L", im.size, 0)
        if outline:
            ImageDraw.Draw(body).polygon(outline, fill=255)
        cell = np.zeros(ground.shape, bool)
        cell[y0:y1, x0:x1] = True
        chips = cell & ~ground & (np.array(body) == 0)
        v = hsv[..., 2]
        lit = np.median(v[chips & (v > 60)])
        hsv[..., 0][chips] = hue
        hsv[..., 1][chips] = sat
        v[chips] = np.clip(v[chips] * 0.9 * val / lit, 0, 255)
        print(f"{texture}: {chips.sum()} px, brightness {lit:.0f} to {0.9 * val:.0f}")
    Image.fromarray(hsv.astype("uint8"), "HSV").convert("RGB").save(out)


if __name__ == "__main__":
    main()
