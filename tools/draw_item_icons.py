#!/usr/bin/env python3
"""Draw the item icons for the inventory and quickslot, one strip in the format
tools/slice_frames.py writes, so the game reads it like any other animation strip:

  tools/draw_item_icons.py data/sprites/icons/items

writes items.png (frames left to right, 2 px transparent gaps) and items.lisp. Frames, in
order: the health potion, the mana potion, arcane dust (a glittering violet heap), gold (a
pile of coins), the quest-giver's reliquary, the Scroll of Tornado (a rolled scroll under a
storm-grey seal), the wildfire flask (a squat clay flask, its wick burning green), and the
quarters' jobs' items (dialogue.lisp): the Ashen Temple's offering (a brass bowl of ash and
coins), the Free Company's ledger (a red book with brass corners) and its contraband (a crate
in iron bands, sealed). tools/draw_loot.py draws their pickups from the same pictures. Then a
courier's letter (encounters.lisp), sealed with red wax, and opened. Each is SIZE art pixels square, the weapon icons'
size, drawn pixel by pixel in the palette of the potion's pickup sprite, then outlined in
near-black so it reads on any background. The game draws a stack's count over the bottom-right
corner and the quickslot's key over the top-left, so the bottle keeps to the middle.
"""

import sys
from pathlib import Path

from PIL import Image

SIZE = 20
GAP = 2

OUTLINE = (18, 12, 10, 255)
GOLD = (226, 188, 70, 255)
GOLD_DARK = (150, 112, 30, 255)
GLASS = (176, 170, 160, 255)
GLASS_DARK = (110, 104, 100, 255)
SHINE = (255, 244, 236, 255)


def potion(light, mid, dark, deep):
    px = {}
    # The stopper, the band round the neck and the neck itself.
    for x in range(8, 12):
        px[(x, 2)] = GOLD
        px[(x, 3)] = GOLD_DARK
    px[(9, 2)] = (250, 226, 130, 255)
    for x in range(7, 13):
        px[(x, 4)] = GOLD
    px[(12, 4)] = GOLD_DARK
    for x in range(8, 12):
        px[(x, 5)] = GLASS
        px[(x, 6)] = GLASS
    px[(11, 5)] = GLASS_DARK
    px[(11, 6)] = GLASS_DARK
    # The belly: a disc of liquid, lit from the upper left and dark along its lower right.
    cx, cy, r = 9.5, 12.0, 6.6
    for y in range(6, 19):
        for x in range(2, 18):
            dx, dy = x - cx, y - cy
            if dx * dx + dy * dy <= r * r and (x, y) not in px:
                shade = dx * 0.5 + dy * 0.8
                px[(x, y)] = light if shade < -2.5 else mid if shade < 1.5 else dark if shade < 4.0 else deep
    # The liquid's surface shows as a pale line across the top of the belly, and the glass shines.
    for x, y in ((6, 8), (7, 8)):
        px[(x, y)] = SHINE
    px[(6, 9)] = SHINE
    px[(13, 15)] = light
    return px


def dust():
    """A low heap of violet powder, lit from the upper left, flecked with bright grains."""
    px = {}
    light, mid, dark, deep = (226, 196, 255, 255), (164, 110, 240, 255), (106, 56, 186, 255), (62, 26, 120, 255)
    for y in range(8, 18):
        half = round((y - 7) * 0.85) + 1
        for x in range(10 - half, 10 + half):
            shade = (x - 10) * 0.4 + (y - 12) * 0.6
            px[(x, y)] = light if shade < -1.5 else mid if shade < 1.0 else dark if shade < 3.0 else deep
    for x, y in ((8, 10), (12, 12), (6, 15), (10, 14), (14, 16), (9, 9)):
        px[(x, y)] = (255, 255, 255, 255)
    for x, y in ((2, 17), (17, 17), (4, 16)):
        px[(x, y)] = mid
    return px


def gold():
    """A short stack of coins seen edge-on, and one coin face-on beside it, gold lit from the
    upper left."""
    px = {}
    light, mid, dark = (255, 236, 140, 255), (226, 180, 50, 255), (150, 104, 20, 255)
    # The stack: each coin an ellipse's top face over a dark rim, one on another.
    for i, cy in enumerate((16, 14, 12, 10)):
        cx = 7 + (i % 2)
        for x in range(cx - 4, cx + 5):
            px[(x, cy + 1)] = dark
            px[(x, cy)] = mid
        for x in range(cx - 3, cx + 4):
            px[(x, cy - 1)] = light if x < cx else mid
    # The face-on coin: a disc with a darker rim and a struck centre.
    for y in range(9, 18):
        for x in range(11, 19):
            d = ((x - 14.5) ** 2 + (y - 13) ** 2) ** 0.5
            if d <= 3.9:
                px[(x, y)] = dark if d > 3.0 else (light if x + y < 27 else mid)
    px[(14, 13)] = dark
    px[(15, 13)] = dark
    return px


def relic():
    """The quest-giver's reliquary (its pickup, sprites/pickups/relic): a little gabled shrine of
    gilded wood with a cross on its ridge and red cloth behind its front, on two feet."""
    px = {}
    light, mid, dark, deep = (240, 196, 110, 255), (196, 140, 64, 255), (130, 84, 36, 255), (78, 46, 20, 255)
    red, red_dark = (196, 40, 32, 255), (120, 20, 18, 255)
    # The cross on the ridge.
    for y in range(1, 5):
        px[(10, y)] = light if y < 3 else mid
    px[(9, 2)] = light
    px[(11, 2)] = mid
    # The gable roof, lit on its left slope.
    for y in range(5, 9):
        half = (y - 4) * 2 + 1
        for x in range(10 - half, 11 + half):
            px[(x, y)] = light if x < 10 else mid if x < 10 + half - 1 else dark
    # The box: a gilded frame round a red panel, split by a post.
    for y in range(9, 17):
        for x in range(3, 18):
            frame = x in (3, 4, 16, 17) or y in (9, 16) or x == 10
            px[(x, y)] = (light if x == 3 else dark if x == 17 else mid) if frame else \
                (red if y < 13 else red_dark)
    for x in range(3, 18):
        px[(x, 16)] = deep
    # The feet.
    for x in (4, 5, 15, 16):
        px[(x, 17)] = dark
    return px


PARCH_LIGHT, PARCH_MID, PARCH_DARK = (240, 222, 172, 255), (204, 172, 114, 255), (142, 108, 62, 255)
STORM = ((240, 244, 255, 255), (200, 206, 240, 255), (150, 156, 210, 255), (104, 104, 170, 255), (64, 60, 120, 255))
CLAY_LIGHT, CLAY_MID, CLAY_DARK, CLAY_DEEP = (176, 112, 74, 255), (132, 76, 48, 255), (88, 48, 32, 255), (56, 30, 22, 255)
GREEN = ((246, 255, 214, 255), (196, 255, 110, 255), (110, 226, 60, 255), (40, 150, 40, 255), (20, 84, 30, 255))


def scroll():
    """The Scroll of Tornado: a sheet of parchment rolled at both ends, lying across, a storm-grey
    seal in its middle with the tornado's swirl pressed into it."""
    px = {}
    # The sheet between the rolls, lit from above.
    for y in range(6, 15):
        for x in range(4, 16):
            px[(x, y)] = PARCH_LIGHT if y < 9 else PARCH_MID if y < 13 else PARCH_DARK
    # The two rolls: upright cylinders at the ends, lit on the left.
    for cx in (3, 16):
        for y in range(4, 17):
            px[(cx - 1, y)] = PARCH_LIGHT
            px[(cx, y)] = PARCH_MID
            px[(cx + 1, y)] = PARCH_DARK
        px[(cx, 3)] = PARCH_DARK
        px[(cx, 17)] = PARCH_DARK
    # Lines of writing.
    for y in (8, 12):
        for x in range(6, 14, 2):
            px[(x, y)] = PARCH_DARK
    # The seal: a disc of storm-grey wax, a swirl in it.
    for y in range(7, 14):
        for x in range(7, 14):
            d = ((x - 10) ** 2 + (y - 10) ** 2) ** 0.5
            if d <= 3.3:
                px[(x, y)] = STORM[3] if d > 2.5 else (STORM[1] if x + y < 20 else STORM[2])
    for x, y in ((10, 10), (11, 10), (11, 11), (10, 12), (9, 11), (9, 9), (10, 8)):
        px[(x, y)] = STORM[0] if (x, y) == (10, 10) else STORM[4]
    return px


def flask():
    """The wildfire flask: a squat round-bellied flask of dark clay, its cracks glowing green, a
    rag stopper with a green flame burning on it."""
    px = {}
    # The belly.
    for y in range(8, 19):
        for x in range(3, 17):
            d = (((x - 9.5) / 6.6) ** 2 + ((y - 13.2) / 5.2) ** 2) ** 0.5
            if d <= 1.0:
                shade = (x - 9.5) * 0.5 + (y - 13.2) * 0.6
                px[(x, y)] = CLAY_LIGHT if shade < -2.5 else CLAY_MID if shade < 1.0 else CLAY_DARK if shade < 3.5 else CLAY_DEEP
    # The neck and the rag tied round it.
    for y in range(6, 9):
        for x in range(8, 12):
            px[(x, y)] = CLAY_MID if x < 10 else CLAY_DARK
    for x in range(7, 13):
        px[(x, 5)] = PARCH_MID if x < 10 else PARCH_DARK
    px[(8, 4)] = PARCH_LIGHT
    px[(9, 4)] = PARCH_MID
    # The green flame on the wick, white at its root.
    for x, y, i in ((10, 4, 0), (10, 3, 1), (11, 3, 1), (10, 2, 2), (11, 2, 2), (11, 1, 3), (9, 3, 2), (12, 2, 3)):
        px[(x, y)] = GREEN[i]
    # Cracks in the clay, glowing.
    for x, y, i in ((6, 11, 2), (7, 12, 1), (7, 13, 2), (12, 14, 2), (13, 15, 1), (11, 16, 2), (5, 14, 3)):
        px[(x, y)] = GREEN[i]
    return px


BRASS = ((255, 230, 150, 255), (220, 170, 70, 255), (156, 108, 36, 255), (96, 62, 22, 255))
ASH = ((176, 168, 160, 255), (130, 122, 118, 255), (88, 82, 80, 255))
EMBER = ((255, 220, 120, 255), (246, 130, 40, 255))
LEATHER = ((176, 70, 52, 255), (132, 44, 34, 255), (90, 26, 22, 255), (58, 16, 14, 255))
PAGE = ((246, 236, 206, 255), (214, 198, 160, 255))
PLANK = ((176, 126, 76, 255), (140, 96, 56, 255), (100, 66, 36, 255), (66, 42, 24, 255))
IRON = ((140, 136, 134, 255), (92, 88, 90, 255), (58, 54, 58, 255))


def offering():
    """The Ashen Temple's offering: a brass bowl on a short foot, heaped with grey ash and coins,
    an ember glowing in the ash."""
    px = {}
    # The heap of ash, rounded, over the rim.
    for y in range(5, 11):
        for x in range(4, 16):
            if ((x - 9.5) / 6.0) ** 2 + ((y - 10.5) / 5.0) ** 2 <= 1.0:
                px[(x, y)] = ASH[0] if x + y < 15 else ASH[1] if x + y < 21 else ASH[2]
    # Coins in it, and the ember.
    for x, y in ((6, 8), (7, 8), (12, 7), (13, 7), (9, 9), (10, 9)):
        px[(x, y)] = BRASS[0] if x < 10 else BRASS[1]
    px[(10, 6)] = EMBER[0]
    px[(11, 6)] = EMBER[1]
    px[(10, 7)] = EMBER[1]
    # The bowl: a wide band narrowing to its base, lit from the left.
    for y, (x0, x1) in zip(range(10, 15), ((2, 17), (3, 16), (4, 15), (5, 14), (7, 12))):
        for x in range(x0, x1 + 1):
            px[(x, y)] = BRASS[0] if x < x0 + 2 else BRASS[1] if x < x1 - 2 else BRASS[2]
    for x in range(2, 18):
        px[(x, 10)] = BRASS[0] if x < 9 else BRASS[1]
    # The foot.
    for y in (15, 16):
        for x in range(8, 12):
            px[(x, y)] = BRASS[2] if x > 9 else BRASS[1]
    for x in range(6, 14):
        px[(x, 17)] = BRASS[3] if x > 10 else BRASS[2]
    return px


def ledger():
    """The Free Company's ledger: a thick book bound in red leather, the page edges showing, brass
    corners and a clasp, the Company's coin stamped on the cover."""
    px = {}
    # The cover, standing a little open at the bottom so the pages show.
    for y in range(3, 16):
        for x in range(4, 16):
            px[(x, y)] = LEATHER[0] if x < 6 or y < 5 else LEATHER[1] if x < 14 else LEATHER[2]
    for y in range(4, 16):
        px[(4, y)] = LEATHER[3]  # the spine's edge
    for x in range(5, 16):
        px[(x, 16)] = PAGE[0] if x < 12 else PAGE[1]
        px[(x, 17)] = LEATHER[2]
    for y in range(5, 16):
        px[(16, y)] = PAGE[1]
    # Brass corners and the clasp.
    for x, y in ((14, 3), (15, 3), (15, 4), (14, 15), (15, 15), (15, 14), (5, 3), (5, 15)):
        px[(x, y)] = BRASS[1]
    for x in (16, 17):
        for y in (9, 10):
            px[(x, y)] = BRASS[0] if y == 9 else BRASS[2]
    # The coin on the cover.
    for y in range(7, 12):
        for x in range(8, 13):
            d = ((x - 10) ** 2 + (y - 9) ** 2) ** 0.5
            if d <= 2.4:
                px[(x, y)] = BRASS[2] if d > 1.6 else (BRASS[0] if x + y < 19 else BRASS[1])
    return px


def contraband():
    """The Free Company's contraband: a small crate of planks bound with iron bands, its coin mark
    burned into the front, sealed with red wax."""
    px = {}
    # The lid, seen a little from above.
    for y in range(4, 7):
        for x in range(4 - (6 - y), 16 - (6 - y) + 2):
            px[(x, y)] = PLANK[0] if y == 4 else PLANK[1]
    # The front: planks, darker at the bottom and right.
    for y in range(7, 18):
        for x in range(2, 16):
            px[(x, y)] = PLANK[1] if x < 13 else PLANK[2]
        if y in (10, 14):
            for x in range(2, 16):
                px[(x, y)] = PLANK[3]
    # The side, in shadow.
    for y in range(6, 17):
        for x in range(16, 18):
            if y - (x - 16) >= 6:
                px[(x, y)] = PLANK[3]
    # Iron bands down the front.
    for y in range(7, 18):
        for x in (4, 13):
            px[(x, y)] = IRON[0] if y < 11 else IRON[1]
    # The coin mark, burned in, and the wax seal.
    for x, y in ((8, 11), (9, 11), (10, 11), (8, 12), (10, 12), (8, 13), (9, 13), (10, 13)):
        px[(x, y)] = PLANK[3]
    for x, y in ((9, 6), (10, 6), (9, 7), (10, 7)):
        px[(x, y)] = (196, 36, 30, 255) if x == 9 else (128, 20, 18, 255)
    return px


WAX = ((214, 52, 44, 255), (150, 24, 22, 255))
INK = (70, 52, 40, 255)


def letter():
    """A courier's sealed letter: a folded sheet of parchment seen from its back, the flap's
    folds showing, a blob of red wax on them."""
    px = {}
    for y in range(5, 16):
        for x in range(2, 18):
            px[(x, y)] = PARCH_LIGHT if x + y < 14 else PARCH_MID if x + y < 26 else PARCH_DARK
    # The flap's folds, a V from the top corners to the middle.
    for i in range(8):
        px[(2 + i, 5 + i // 1 if i < 6 else 10)] = PARCH_DARK
        px[(17 - i, 5 + i // 1 if i < 6 else 10)] = PARCH_DARK
    # The wax seal.
    for y in range(9, 14):
        for x in range(8, 13):
            if (x - 10) ** 2 + (y - 11) ** 2 <= 5:
                px[(x, y)] = WAX[0] if x + y < 21 else WAX[1]
    return px


def opened_letter():
    """The same letter opened out flat, lines of writing on it, the broken seal at its foot."""
    px = {}
    for y in range(2, 19):
        for x in range(4, 16):
            px[(x, y)] = PARCH_LIGHT if x < 10 else PARCH_MID
    for x in range(4, 16):
        px[(x, 7)] = PARCH_DARK if x % 3 else PARCH_MID
        px[(x, 13)] = PARCH_DARK if x % 3 else PARCH_MID
    for y in (4, 6, 9, 11, 15):
        for x in range(6, 14 if y != 15 else 11):
            if (x * 7 + y) % 5:
                px[(x, y)] = INK
    for x, y in ((12, 16), (13, 16), (12, 17)):
        px[(x, y)] = WAX[1]
    px[(14, 17)] = WAX[0]
    return px


def outlined(px):
    out = dict(px)
    for (x, y) in px:
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if (nx, ny) not in px and 0 <= nx < SIZE and 0 <= ny < SIZE:
                out[(nx, ny)] = OUTLINE
    return out


def main():
    out = Path(sys.argv[1])
    out.parent.mkdir(parents=True, exist_ok=True)
    icons = [
        potion((244, 70, 54, 255), (206, 20, 16, 255), (150, 8, 10, 255), (98, 4, 8, 255)),
        potion((84, 150, 250, 255), (26, 76, 214, 255), (14, 44, 156, 255), (8, 24, 100, 255)),
        dust(),
        gold(),
        relic(),
        scroll(),
        flask(),
        offering(),
        ledger(),
        contraband(),
        letter(),
        opened_letter(),
    ]
    strip = Image.new("RGBA", (len(icons) * SIZE + (len(icons) - 1) * GAP, SIZE), (0, 0, 0, 0))
    for i, icon in enumerate(icons):
        for (x, y), c in outlined(icon).items():
            strip.putpixel((i * (SIZE + GAP) + x, y), c)
    strip.save(out.with_suffix(".png"))
    out.with_suffix(".lisp").write_text(
        ";;; Written by tools/draw_item_icons.py; do not edit.\n"
        f'(:image "{out.name}.png"\n'
        f" :cell-width {SIZE} :cell-height {SIZE} :gap {GAP}\n"
        f" :frames {len(icons)})\n"
    )
    print(out.with_suffix(".png"))


if __name__ == "__main__":
    main()
