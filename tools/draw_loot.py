#!/usr/bin/env python3
"""Draw the found weapons and runes (loot.lisp) as they lie in a level, one strip per pickup in
the format tools/slice_frames.py writes:

  tools/draw_loot.py data/sprites/pickups

writes loot-sword, loot-spear, loot-maul and loot-rune-<look> (.png and .lisp) for each look a spell can have
(*SPELL-LOOKS*, spells.lisp, and the tornado's storm), at the monsters' 64 px per metre. The sword
stands planted point down, 0.75 m; the spear upright, 1.25 m; the maul upright on its head, 0.9 m; a rune is a round stone the size of
a palm, a sign cut into it glowing in its look's colours, apart from the glyphs' upright tablets.
Also loot-scroll, the Scroll of Tornado (pickups.lisp): a parchment rolled at both ends, its
storm-grey seal pulsing. And job-offering, job-ledger and job-contraband, the quarters' jobs' items
(dialogue.lisp), from tools/draw_item_icons.py's pictures; and cache-<faction>, a faction's waystone
cache (pickups.lisp), a chest under a cloth of its colour with its sign. 4 frames each: a glint runs down the weapons' steel, and a rune's sign pulses. Every frame goes
through pixelart.house_finish (upper-left light, the sign a groove, grain, sel-out, the palette).
"""

import math
import sys
from pathlib import Path

from PIL import Image

from pixelart import glowing, house_finish

GAP = 2
FRAMES = 4
OUTLINE = (18, 12, 10, 255)

STEEL_LIGHT = (232, 232, 222, 255)
STEEL_MID = (176, 178, 172, 255)
STEEL_DARK = (110, 112, 112, 255)
GLINT = (255, 255, 250, 255)
GOLD = (226, 188, 70, 255)
GOLD_DARK = (150, 112, 30, 255)
GRIP = (122, 66, 34, 255)
GRIP_DARK = (84, 42, 22, 255)
WOOD = (140, 96, 56, 255)
WOOD_DARK = (96, 62, 34, 255)

IRON_LIGHT = (128, 124, 122, 255)
IRON_MID = (88, 85, 86, 255)
IRON_DARK = (54, 51, 54, 255)

STONE = (74, 68, 72, 255)
STONE_LIGHT = (104, 97, 100, 255)
STONE_DARK = (48, 43, 48, 255)

# Heart to rim, the shades tools/draw_weapon_icons.py gives each look's fireball, and the storm's.
LOOKS = {
    "fire": ((255, 250, 220), (255, 222, 110), (252, 160, 40), (232, 92, 22), (178, 40, 14)),
    "frost": ((236, 250, 255), (160, 222, 255), (84, 170, 246), (40, 110, 214), (22, 58, 150)),
    "shock": ((255, 255, 230), (255, 248, 150), (240, 222, 60), (196, 170, 24), (130, 104, 10)),
    "drain": ((255, 228, 236), (255, 140, 170), (232, 60, 104), (176, 24, 66), (110, 10, 40)),
    "heal": ((240, 255, 230), (176, 250, 150), (100, 220, 80), (44, 166, 44), (20, 104, 30)),
    "arcane": ((250, 232, 255), (230, 160, 255), (196, 90, 240), (140, 40, 196), (84, 20, 130)),
    "storm": ((240, 244, 255), (200, 206, 240), (150, 156, 210), (104, 104, 170), (64, 60, 120)),
}


def outlined(px, w, h):
    out = dict(px)
    for (x, y) in px:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = (x + dx, y + dy)
            if q not in px and 0 <= q[0] < w and 0 <= q[1] < h:
                out[q] = OUTLINE
    return out


def sword(step):
    """Planted point down: pommel, grip and guard up top, the blade into the floor."""
    w, h = 16, 48
    px = {}
    cx = 7
    for y in (1, 2, 3):
        for x in range(cx - 1, cx + 2):
            px[(x, y)] = GOLD if x <= cx else GOLD_DARK
    for y in range(4, 11):
        px[(cx, y)] = GRIP if y % 2 else GRIP_DARK
        px[(cx + 1, y)] = GRIP_DARK
    for x in range(1, 15):
        px[(x, 11)] = GOLD
        px[(x, 12)] = GOLD_DARK
    blade_top, blade_end = 13, 45
    for y in range(blade_top, blade_end + 1):
        # Tapering to the point over its last six rows.
        half = 2 if y < blade_end - 5 else max(0, (blade_end - y) // 2)
        for x in range(cx - half, cx + half + 2):
            px[(x, y)] = STEEL_LIGHT if x == cx else (STEEL_MID if x < cx + 1 else STEEL_DARK)
    # The glint: a short bright band running down the blade, frame by frame.
    g = blade_top + 2 + step * 8
    for y in range(g, min(g + 3, blade_end)):
        for x in range(cx - 1, cx + 2):
            if (x, y) in px:
                px[(x, y)] = GLINT
    return outlined(px, w, h), w, h


def spear(step):
    """Upright, the butt on the floor: an ash shaft, a binding, a leaf-shaped steel head."""
    w, h = 11, 80
    px = {}
    cx = 5
    head_top, head_end = 1, 17
    for y in range(head_top, head_end + 1):
        t = (y - head_top) / (head_end - head_top)
        half = round(3 * math.sin(math.pi * min(1.0, t * 1.15)))
        for x in range(cx - half, cx + half + 1):
            px[(x, y)] = STEEL_LIGHT if x == cx else (STEEL_MID if x < cx else STEEL_DARK)
    for y in range(head_end + 1, head_end + 4):
        for x in range(cx - 1, cx + 2):
            px[(x, y)] = GRIP_DARK if y % 2 else GRIP
    for y in range(head_end + 4, h - 2):
        px[(cx, y)] = WOOD
        px[(cx + 1, y)] = WOOD_DARK
    g = head_top + 3 + step * 3
    for y in range(g, g + 2):
        for x in range(cx - 1, cx + 2):
            if (x, y) in px:
                px[(x, y)] = GLINT
    return outlined(px, w, h), w, h


def maul(step):
    """Upright on its head: a block of blackened iron on the floor, iron bands up the haft, a
leather grip at the top."""
    w, h = 24, 58
    px = {}
    cx = 11
    head_top, head_end = h - 11, h - 2
    for y in range(head_top, head_end + 1):
        for x in range(1, w - 2):
            edge = y in (head_top, head_end) or x in (1, w - 3)
            px[(x, y)] = IRON_DARK if edge or y > head_end - 2 else (IRON_LIGHT if y == head_top + 1 else IRON_MID)
    # The straps where the haft goes in, riveted.
    for y in range(head_top, head_end + 1):
        for x in (cx - 3, cx + 4):
            px[(x, y)] = STEEL_DARK if y % 3 else GOLD_DARK
    for y in range(3, head_top):
        px[(cx, y)] = WOOD
        px[(cx + 1, y)] = WOOD_DARK
    for y in range(1, 12):
        px[(cx, y)] = GRIP if y % 2 else GRIP_DARK
        px[(cx + 1, y)] = GRIP_DARK
    for y in (16, 26, 36):
        for x in range(cx - 1, cx + 3):
            px[(x, y)] = STEEL_DARK
            px[(x, y + 1)] = IRON_DARK
    # The glint: a short bright run along the head's top edge, frame by frame.
    g = 3 + step * 5
    for x in range(g, min(g + 3, w - 3)):
        px[(x, head_top + 1)] = GLINT
    return outlined(px, w, h), w, h


SIGN = [
    "...#...",
    "..#.#..",
    ".#.#.#.",
    "#.###.#",
    ".#.#.#.",
    "..#.#..",
    "...#...",
]


def rune(look, step):
    """A round stone lit from the upper left, its sign glowing and pulsing."""
    w, h = 22, 22
    shades = LOOKS[look]
    pulse = (0.0, 0.5, 1.0, 0.5)[step]
    image = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    pixels = image.load()
    c = (w - 1) / 2
    stone = {}
    for y in range(h):
        for x in range(w):
            d = math.hypot(x - c, y - c)
            if d <= 7.2:
                lit = (x - c) + (y - c) < -3
                dark = (x - c) + (y - c) > 4
                stone[(x, y)] = STONE_LIGHT if lit and d > 5.5 else STONE_DARK if dark and d > 5.5 else STONE
    for (x, y), color in outlined(stone, w, h).items():
        pixels[x, y] = color
    glow = tuple(round(shades[1][i] + (shades[0][i] - shades[1][i]) * pulse) for i in range(3))
    for sy, row in enumerate(SIGN):
        for sx, ch in enumerate(row):
            if ch == "#":
                x, y = 8 + sx, 8 + sy
                if pixels[x + 1, y + 1][:3] == STONE[:3]:
                    pixels[x + 1, y + 1] = (*shades[4], 255)
                pixels[x, y] = (*glow, 255)
    return house_finish(image, glow=glowing(), seed=7, speckle=0.3, grain=6.0)


PARCH_LIGHT = (240, 222, 172, 255)
PARCH_MID = (204, 172, 114, 255)
PARCH_DARK = (142, 108, 62, 255)


def scroll(step):
    """The Scroll of Tornado standing as a pickup: a parchment sheet between two rolls, writing on
    it, and a seal of storm-grey wax in its middle, the tornado's swirl pressed in, pulsing."""
    w, h = 26, 16
    shades = LOOKS["storm"]
    pulse = (0.0, 0.5, 1.0, 0.5)[step]
    px = {}
    for y in range(3, 13):
        for x in range(4, 22):
            px[(x, y)] = PARCH_LIGHT if y < 6 else PARCH_MID if y < 10 else PARCH_DARK
    for cx in (3, 22):
        for y in range(1, 15):
            px[(cx - 1, y)] = PARCH_LIGHT
            px[(cx, y)] = PARCH_MID
            px[(cx + 1, y)] = PARCH_DARK
    for y in (5, 9):
        for x in list(range(6, 10, 2)) + list(range(17, 21, 2)):
            px[(x, y)] = PARCH_DARK
    glow = tuple(round(shades[1][i] + (shades[0][i] - shades[1][i]) * pulse) for i in range(3))
    for y in range(3, 13):
        for x in range(8, 18):
            d = math.hypot(x - 12.5, y - 7.5)
            if d <= 4.4:
                px[(x, y)] = (*shades[3], 255) if d > 3.5 else (*(shades[1] if x + y < 20 else shades[2]), 255)
    for x, y in ((12, 7), (13, 7), (14, 8), (13, 9), (12, 9), (11, 8), (11, 6), (12, 5), (14, 6)):
        px[(x, y)] = (*glow, 255) if (x, y) in ((12, 7), (13, 7)) else (*shades[4], 255)
    return house_finish(from_pixels(outlined(px, w, h), w, h), glow=glowing(), seed=11, speckle=0.2)


def from_pixels(px, w, h):
    image = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    pixels = image.load()
    for (x, y), color in px.items():
        pixels[x, y] = color
    return image


def write(out, name, frames):
    w, h = frames[0].size
    strip = Image.new("RGBA", (FRAMES * w + (FRAMES - 1) * GAP, h), (0, 0, 0, 0))
    for step, frame in enumerate(frames):
        strip.alpha_composite(frame, (step * (w + GAP), 0))
    strip.save(out / f"{name}.png")
    (out / f"{name}.lisp").write_text(
        f";;; Written by tools/draw_loot.py; do not edit.\n"
        f'(:image "{name}.png"\n :cell-width {w} :cell-height {h} :gap {GAP}\n :frames {FRAMES})\n')
    print(out / f"{name}.png")


CACHE_CLOTHS = {
    # Light, mid, dark of each faction's cloth: the guards' tabards' hues (ember, deep blue, crimson).
    "ashen-temple": ((236, 150, 80, 255), (196, 96, 40, 255), (128, 54, 24, 255)),
    "deepwardens": ((110, 150, 220, 255), (60, 96, 176, 255), (32, 54, 112, 255)),
    "free-company": ((214, 72, 70, 255), (164, 32, 38, 255), (100, 16, 22, 255)),
}


def cache(faction, step):
    """A faction's waystone cache: an iron-bound chest under a cloth of the faction's colour, its
    sign stitched in gold on the cloth's front (the Temple's flame, the Wardens' lantern, the
    Company's coin), the sign glinting in turn. 24 x 20, about 0.37 m."""
    w, h = 24, 20
    light, mid, dark = CACHE_CLOTHS[faction]
    px = {}
    # The chest: a box of planks, its lid rounded.
    for y in range(8, 19):
        for x in range(2, 22):
            px[(x, y)] = WOOD if x < 17 else WOOD_DARK
    for x in range(3, 21):
        px[(x, 7)] = WOOD
    for y in range(8, 19):
        for x in (4, 19):
            px[(x, y)] = IRON_LIGHT if y < 12 else IRON_MID
    for x in range(2, 22):
        px[(x, 13)] = IRON_MID
    # The cloth over the lid and down the front.
    for y in range(5, 15):
        for x in range(6 if y > 7 else 4, 18 if y > 7 else 20):
            px[(x, y)] = light if (x < 9 and y < 10) else mid if x < 15 else dark
    for x in range(6, 18, 2):
        px[(x, 15)] = dark
    # The sign, gold, a glint crossing it.
    gold = (GOLD, GOLD, (255, 236, 150, 255), GOLD)[step]
    sign = {
        "ashen-temple": ((11, 8), (12, 8), (11, 9), (12, 9), (10, 10), (11, 10), (12, 10), (13, 10), (11, 11), (12, 11), (12, 7)),
        "deepwardens": ((11, 7), (12, 7), (10, 8), (13, 8), (10, 9), (11, 9), (12, 9), (13, 9), (10, 10), (13, 10), (11, 11), (12, 11)),
        "free-company": ((11, 8), (12, 8), (10, 9), (13, 9), (10, 10), (13, 10), (11, 11), (12, 11), (11, 9), (12, 10)),
    }[faction]
    for x, y in sign:
        px[(x, y)] = gold if (x + y) % 2 else GOLD_DARK
    return house_finish(from_pixels(outlined(px, w, h), w, h), seed=31, speckle=0.2)


def job_item(draw, step, seed):
    """One of the quarters' jobs' items (tools/draw_item_icons.py's picture, 20 px, about 0.3 m)
    lying as a pickup, a glint crossing it."""
    px = dict(draw())
    glint = (4 + 4 * step, 5 + step)
    for dx, dy in ((0, 0), (1, 0), (0, 1)):
        q = (glint[0] + dx, glint[1] + dy)
        if q in px:
            px[q] = GLINT
    w = h = 20
    return house_finish(from_pixels(outlined(px, w, h), w, h), seed=seed, speckle=0.2)


def main():
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "data/sprites/pickups")
    out.mkdir(parents=True, exist_ok=True)
    write(out, "loot-sword", [house_finish(from_pixels(*sword(s)), seed=3, speckle=0.1) for s in range(FRAMES)])
    write(out, "loot-spear", [house_finish(from_pixels(*spear(s)), seed=4, speckle=0.1) for s in range(FRAMES)])
    write(out, "loot-maul", [house_finish(from_pixels(*maul(s)), seed=5) for s in range(FRAMES)])
    for look in LOOKS:
        write(out, f"loot-rune-{look}", [rune(look, s) for s in range(FRAMES)])
    write(out, "loot-scroll", [scroll(s) for s in range(FRAMES)])
    from draw_item_icons import offering, ledger, contraband, letter
    write(out, "job-offering", [job_item(offering, s, 21) for s in range(FRAMES)])
    write(out, "job-ledger", [job_item(ledger, s, 22) for s in range(FRAMES)])
    write(out, "job-contraband", [job_item(contraband, s, 23) for s in range(FRAMES)])
    write(out, "job-letter", [job_item(letter, s, 24) for s in range(FRAMES)])
    for faction in CACHE_CLOTHS:
        write(out, f"cache-{faction}", [cache(faction, s) for s in range(FRAMES)])


if __name__ == "__main__":
    main()
