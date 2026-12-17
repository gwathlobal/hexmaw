#!/usr/bin/env python3
"""Draw the weapon slot icons for the HUD, one strip in the format tools/slice_frames.py
writes, so the game reads it like any other animation strip:

  tools/draw_weapon_icons.py data/sprites/icons/weapons

writes weapons.png (frames left to right, 2 px transparent gaps) and weapons.lisp.
Frames, in order: the sword, a flame (a rune whose first effect is fire damage), the spear, the
tornado (the tornado's rune), then a rune's icon for each other first effect (*SPELL-ICONS*,
sword.lisp): frost damage a snowflake, shock a lightning bolt, drain a drop of blood, heal a cross,
ward a shield, slow an hourglass, knockback a shockwave pushing right; then the maul, and absorb
a whirlpool winding in to a bright point (Absorb Projectiles, magic.lisp); then the spellforge's
icon for each delivery (projectile, seeker, beam, nova, touch, self), its damage tile, a star of
impact, and its Remove, a cross; then the parts of a rune's picture (RUNE-PICTURE-FRAMES,
sword.lisp), each a frame empty but for the part, which the game lays one over another: a stone
disc ringed by each delivery's frame in each first effect's colours (delivery by delivery, each
in LOOK_KEYS' order), each effect's glyph for the disc's middle, and a gem on the rim for a
further effect, one per kind or element bottom right and again bottom left. Each is SIZE art pixels
square, drawn in the palettes of the sword and bolt sprites, then outlined in near-black so it
reads on any background. The top-left corner of each icon is left empty: the game draws the slot's key
number there.
"""

import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 20
GAP = 2

OUTLINE = (18, 12, 10, 255)


def sword():
    px = {}
    steel_light = (232, 232, 222, 255)
    steel_mid = (176, 178, 172, 255)
    steel_dark = (110, 112, 112, 255)
    gold = (226, 188, 70, 255)
    gold_dark = (150, 112, 30, 255)
    grip = (122, 66, 34, 255)
    grip_dark = (84, 42, 22, 255)
    # Blade: a diagonal band from the guard (bottom left) to the tip (top right),
    # lit along its middle and on its upper-left edge.
    for i in range(11):
        x, y = 8 + i, 11 - i
        px[(x, y)] = steel_light
        if i < 10:
            px[(x - 1, y)] = steel_mid
            px[(x + 1, y)] = steel_dark
    # Crossguard, across the blade.
    for k in range(-3, 4):
        px[(6 + k, 12 + k)] = gold
        px[(7 + k, 12 + k)] = gold_dark
    px[(7, 12)] = gold
    # Grip and pommel.
    for x, y in ((5, 14), (4, 15)):
        px[(x, y)] = grip
        px[(x + 1, y)] = grip_dark
    for x, y in ((2, 16), (3, 16), (2, 17), (3, 17)):
        px[(x, y)] = gold
    px[(3, 17)] = gold_dark
    return px


# The fireball's five shades, heart to rim, for each look.
FIRE = ((255, 250, 220), (255, 222, 110), (252, 160, 40), (232, 92, 22), (178, 40, 14))
LOOKS = {
    "frost": ((236, 250, 255), (160, 222, 255), (84, 170, 246), (40, 110, 214), (22, 58, 150)),
    "shock": ((255, 255, 230), (255, 248, 150), (240, 222, 60), (196, 170, 24), (130, 104, 10)),
    "drain": ((255, 228, 236), (255, 140, 170), (232, 60, 104), (176, 24, 66), (110, 10, 40)),
    "heal": ((240, 255, 230), (176, 250, 150), (100, 220, 80), (44, 166, 44), (20, 104, 30)),
    "arcane": ((250, 232, 255), (230, 160, 255), (196, 90, 240), (140, 40, 196), (84, 20, 130)),
    "absorb": ((240, 248, 255), (170, 205, 255), (90, 140, 245), (50, 84, 200), (26, 44, 130)),
}


def fireball(shades=FIRE):
    heart, glow, flame, body, rim_color = shades
    px = {}
    cx, cy = 10.5, 10.0
    for y in range(SIZE):
        for x in range(SIZE):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            r = math.hypot(dx, dy)
            theta = math.atan2(dy, dx)
            # The swirl of the bolt sprite: the rim wobbles with angle, twisted by radius.
            rim = 7.2 + 0.9 * math.sin(3 * theta + 0.7 * r)
            if r < 2.3:
                c = heart
            elif r < 3.8:
                c = glow
            elif r < 5.3:
                c = flame
            elif r < rim - 0.8:
                c = body
            elif r < rim:
                c = rim_color
            else:
                continue
            px[(x, y)] = c + (255,)
    # Embers flung off the swirl.
    for x, y in ((18, 4), (2, 15), (17, 17)):
        px[(x, y)] = glow + (255,)
    return px


def spear():
    px = {}
    steel_light = (232, 232, 222, 255)
    steel_mid = (176, 178, 172, 255)
    steel_dark = (110, 112, 112, 255)
    gold = (226, 188, 70, 255)
    gold_dark = (150, 112, 30, 255)
    wood = (122, 66, 34, 255)
    wood_dark = (84, 42, 22, 255)
    # Shaft: a long diagonal from the butt (bottom left) up to the head.
    for i in range(12):
        x, y = 2 + i, 17 - i
        px[(x, y)] = wood
        px[(x + 1, y)] = wood_dark
    # Leather grip wrapped round the rear of the shaft.
    for x, y in ((4, 15), (6, 13)):
        px[(x, y)] = wood_dark
    # Brass socket below the head.
    for x, y in ((13, 6), (14, 6), (14, 5)):
        px[(x, y)] = gold
    px[(14, 6)] = gold_dark
    # The head: a leaf blade on the diagonal up to the tip, lit along its rib, widest
    # in its middle, as the sword's blade is drawn.
    for i, (x, y) in enumerate(((15, 4), (16, 3), (17, 2), (18, 1))):
        px[(x, y)] = steel_light
        if i < 3:
            px[(x - 1, y)] = steel_mid
            px[(x + 1, y)] = steel_dark
        if i in (1, 2):
            px[(x - 1, y - 1)] = steel_mid
            px[(x + 1, y + 1)] = steel_dark
    return px


def maul():
    px = {}
    steel_light = (196, 200, 204, 255)
    steel_mid = (138, 142, 148, 255)
    steel_dark = (82, 84, 92, 255)
    iron = (58, 55, 58, 255)
    wood = (122, 66, 34, 255)
    wood_dark = (84, 42, 22, 255)
    # Haft: a diagonal from the end (bottom left) up into the head.
    for i in range(10):
        x, y = 2 + i, 18 - i
        px[(x, y)] = wood
        px[(x + 1, y)] = wood_dark
    for x, y in ((4, 16), (6, 14)):
        px[(x, y)] = wood_dark
    # The head: a long block of steel square to the haft across its end (a sledge's, not a club's),
    # lit on the face away from the hand, an iron band either side of the haft.
    cx, cy = 13, 7
    for s in range(-4, 5):
        for d in range(-1, 3):
            shade = steel_light if d == 2 else steel_dark if d == -1 else steel_mid
            if s in (-2, 2):
                shade = iron
            elif abs(s) == 4:
                shade = steel_dark if d < 2 else steel_mid
            for dx in (0, 1):
                px[(cx + s + d + dx, cy + s - d)] = shade
    return px


def tornado():
    px = {}
    pale = (214, 204, 240, 255)
    mid = (146, 120, 204, 255)
    dark = (84, 60, 140, 255)
    # A funnel, wide at the top and leaning as it narrows, in bands that slant across it.
    rows = ((6, 17), (5, 16), (5, 15), (5, 14), (6, 14), (6, 13), (7, 13), (7, 12), (8, 12),
            (8, 11), (9, 11), (9, 10), (10, 11), (10, 10), (11, 11))
    for i, (x0, x1) in enumerate(rows):
        for x in range(x0, x1 + 1):
            band = (i + (x - x0) // 4) % 3
            px[(x, 3 + i)] = pale if band == 0 else mid if band == 1 else dark
    return px


def drawn(paint):
    """The pixels PAINT draws with ImageDraw on a SIZE square, as a pixel dict."""
    image = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    paint(ImageDraw.Draw(image))
    return {(x, y): image.getpixel((x, y)) for y in range(SIZE) for x in range(SIZE)
            if image.getpixel((x, y))[3] > 0}


def flame():
    """A tongue of fire leaning to the right at its tip, its heart pale and its rim dark."""
    heart, glow, mid, body, rim = FIRE
    px = {}
    for y in range(2, 19):
        t = (y - 2) / 16
        half = 6.6 * t ** 0.65 if t < 0.8 else 6.6 * 0.8 ** 0.65 * math.sqrt(max(0.0, 1 - ((t - 0.8) / 0.2) ** 2))
        cx = 10.5 + 2.6 * (1 - t) ** 2
        for x in range(SIZE):
            d = abs(x + 0.5 - cx) / max(half, 0.01)
            if d > 1:
                continue
            if d < 0.35 and t > 0.5:
                c = heart
            elif d < 0.6 and t > 0.35:
                c = glow
            elif d < 0.85:
                c = mid
            elif d < 0.97:
                c = body
            else:
                c = rim
            px[(x, y)] = c + (255,)
    # A small tongue licking up on the left.
    for x, y in ((5, 8), (5, 9), (6, 9), (6, 10)):
        px[(x, y)] = mid + (255,)
    px[(5, 7)] = body + (255,)
    return px


def snowflake():
    pale, light, mid, dark, deep = LOOKS["frost"]
    px = {}
    cx, cy = 10.5, 10.5
    for k in range(6):
        a = math.pi / 2 + k * math.pi / 3
        for i in range(1, 17):
            r = i * 0.5
            px[(int(cx + r * math.cos(a)), int(cy - r * math.sin(a)))] = (light if r < 6 else mid) + (255,)
        # Barbs off each arm, two thirds out.
        for side in (-1, 1):
            b = a + side * math.pi / 4
            bx, by = cx + 5 * math.cos(a), cy - 5 * math.sin(a)
            for i in range(1, 6):
                r = i * 0.5
                px[(int(bx + r * math.cos(b)), int(by - r * math.sin(b)))] = mid + (255,)
    for x, y in ((10, 10), (9, 10), (10, 9), (9, 9)):
        px[(x, y)] = pale + (255,)
    return px


def lightning():
    pale, light, mid, dark, deep = LOOKS["shock"]
    bolt = [(13, 1), (5, 11), (9, 11), (6, 19), (16, 8), (11, 8), (15, 1)]
    def paint(d):
        d.polygon(bolt, fill=mid + (255,))
        d.line([(13, 2), (7, 10)], fill=pale + (255,))
        d.line([(9, 12), (7, 17)], fill=light + (255,))
    return drawn(paint)


def blood_drop():
    pale, light, mid, dark, deep = LOOKS["drain"]
    def paint(d):
        d.polygon([(10, 2), (5, 11), (15, 11)], fill=dark + (255,))
        d.ellipse([4, 8, 16, 18], fill=dark + (255,))
        d.polygon([(10, 4), (7, 11), (13, 11)], fill=mid + (255,))
        d.ellipse([6, 9, 14, 16], fill=mid + (255,))
        d.ellipse([7, 10, 9, 13], fill=light + (255,))
    return drawn(paint)


def cross():
    pale, light, mid, dark, deep = LOOKS["heal"]
    def paint(d):
        d.rectangle([8, 3, 12, 17], fill=dark + (255,))
        d.rectangle([3, 8, 17, 12], fill=dark + (255,))
        d.rectangle([9, 4, 11, 16], fill=mid + (255,))
        d.rectangle([4, 9, 16, 11], fill=mid + (255,))
        d.rectangle([9, 9, 11, 11], fill=pale + (255,))
    return drawn(paint)


def shield():
    steel_light, steel, steel_dark = (214, 226, 240), (140, 160, 196), (80, 96, 140)
    gold, gold_dark = (226, 188, 70), (150, 112, 30)
    outer = [(4, 3), (16, 3), (16, 10), (10, 18), (4, 10)]
    inner = [(6, 5), (14, 5), (14, 10), (10, 15), (6, 10)]
    def paint(d):
        d.polygon(outer, fill=gold_dark + (255,))
        d.polygon(inner, fill=steel + (255,))
        d.polygon([(6, 5), (10, 5), (10, 15), (6, 10)], fill=steel_light + (255,))
        d.line([(10, 6), (10, 13)], fill=gold + (255,))
        d.line([(7, 8), (13, 8)], fill=gold + (255,))
    return drawn(paint)


def hourglass():
    wood, wood_dark = (122, 66, 34), (84, 42, 22)
    glass, sand = (190, 214, 236), (236, 200, 110)
    def paint(d):
        d.polygon([(6, 4), (14, 4), (10, 10)], fill=glass + (255,))
        d.polygon([(10, 10), (6, 16), (14, 16)], fill=glass + (255,))
        d.polygon([(8, 7), (12, 7), (10, 10)], fill=sand + (255,))
        d.polygon([(10, 12), (7, 16), (13, 16)], fill=sand + (255,))
        d.line([(10, 10), (10, 12)], fill=sand + (255,))
        d.rectangle([4, 2, 16, 3], fill=wood + (255,))
        d.rectangle([4, 17, 16, 18], fill=wood_dark + (255,))
        d.line([(5, 4), (5, 16)], fill=wood_dark + (255,))
        d.line([(15, 4), (15, 16)], fill=wood_dark + (255,))
    return drawn(paint)


def shockwave():
    pale, light, mid, dark, deep = LOOKS["arcane"]
    def paint(d):
        for i, c in enumerate((dark, mid, light)):
            x = 3 + 4 * i
            d.arc([x - 6, 4, x + 4, 16], -60, 60, fill=c + (255,), width=2)
        d.polygon([(13, 6), (18, 10), (13, 14)], fill=pale + (255,))
        d.line([(9, 10), (14, 10)], fill=pale + (255,), width=2)
    return drawn(paint)


def whirlpool():
    """Two arms of light winding in to a bright middle, as a projectile is drawn into an Absorb."""
    pale, light, mid, dark, deep = LOOKS["absorb"]
    px = {}
    cx, cy = 10.5, 10.5
    for arm in (0, math.pi):
        for i in range(60):
            t = i / 59
            r = 8.2 * (1 - t) + 0.6
            a = arm + 3.6 * t
            c = dark if t < 0.35 else mid if t < 0.7 else light
            x, y = int(cx + r * math.cos(a)), int(cy + r * math.sin(a))
            px[(x, y)] = c + (255,)
            # Thick at the rim, thinning as it winds in.
            if t < 0.6:
                x2, y2 = int(cx + (r - 1) * math.cos(a)), int(cy + (r - 1) * math.sin(a))
                px.setdefault((x2, y2), deep + (255,))
    for x, y in ((10, 10), (9, 10), (10, 9), (9, 9), (10, 11), (11, 10)):
        px[(x, y)] = pale + (255,)
    return px



# The spellforge's deliveries, element-neutral in pale gold.
NEUTRAL = ((255, 246, 220), (240, 212, 150), (206, 166, 84), (152, 112, 46), (96, 66, 28))


def delivery_projectile():
    """An orb flying right, three streaks behind it."""
    pale, light, mid, dark, deep = NEUTRAL
    px = {}
    for y, length, c in ((7, 6, dark), (10, 9, mid), (13, 6, dark)):
        for x in range(3, 3 + length):
            px[(x, y)] = c + (255,)
    for y in range(SIZE):
        for x in range(SIZE):
            d = math.hypot(x + 0.5 - 14.5, y + 0.5 - 10)
            if d < 4.6:
                px[(x, y)] = (pale if d < 1.6 else light if d < 3.0 else mid) + (255,)
    return px


def delivery_seeker():
    """An orb at the end of a dotted path curving up to a target's corners."""
    pale, light, mid, dark, deep = NEUTRAL
    px = {}
    for i in range(0, 15, 2):
        t = i / 14
        x, y = 2 + 9 * t, 17 - 12 * math.sin(t * math.pi / 2)
        px[(int(x), int(y))] = dark + (255,)
        px[(int(x) + 1, int(y))] = mid + (255,)
    for y in range(SIZE):
        for x in range(SIZE):
            d = math.hypot(x + 0.5 - 13.5, y + 0.5 - 6.5)
            if d < 3.3:
                px[(x, y)] = (pale if d < 1.4 else light) + (255,)
    for x, y in ((15, 12), (16, 12), (15, 13), (18, 12), (17, 12), (18, 13),
                 (15, 17), (16, 17), (15, 16), (18, 17), (17, 17), (18, 16)):
        px[(x, y)] = mid + (255,)
    return px


def delivery_beam():
    """A ray from the left, splashing where it strikes."""
    pale, light, mid, dark, deep = NEUTRAL
    px = {}
    for x in range(2, 16):
        for y, c in ((8, mid), (9, pale), (10, light), (11, mid)):
            px[(x, y)] = c + (255,)
    for (x, y), c in {(16, 9): pale, (16, 10): pale, (17, 9): light, (17, 10): light,
                      (16, 7): light, (17, 6): mid, (16, 12): light, (17, 13): mid,
                      (18, 8): mid, (18, 11): mid, (18, 9): light, (18, 10): light}.items():
        px[(x, y)] = c + (255,)
    for x, y in ((1, 9), (1, 10), (2, 7), (2, 12)):
        px[(x, y)] = dark + (255,)
    return px


def delivery_nova():
    """A ring bursting out of a point, spikes round it."""
    pale, light, mid, dark, deep = NEUTRAL
    px = {}
    for y in range(SIZE):
        for x in range(SIZE):
            d = math.hypot(x + 0.5 - 10, y + 0.5 - 10)
            if 5.0 < d < 6.6:
                px[(x, y)] = (light if (x + y) % 3 else pale) + (255,)
            elif d < 1.5:
                px[(x, y)] = pale + (255,)
    for k in range(8):
        a = k * math.pi / 4
        for r in (7.6, 8.6):
            px[(int(10 + r * math.cos(a)), int(10 + r * math.sin(a)))] = mid + (255,)
    return px


def delivery_touch():
    """A four-pointed star of contact, strike lines coming in from the left."""
    pale, light, mid, dark, deep = NEUTRAL
    px = {}
    for r in range(7):
        c = pale if r < 2 else light if r < 4 else mid
        for dx, dy in ((r, 0), (-r, 0), (0, r), (0, -r)):
            px[(12 + dx, 10 + dy)] = c + (255,)
    for dx, dy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
        px[(12 + dx, 10 + dy)] = light + (255,)
    for y, x0 in ((6, 2), (10, 1), (14, 2)):
        for x in range(x0, x0 + 4):
            px[(x, y)] = dark + (255,)
    return px


def delivery_self():
    """A figure inside a halo: cast on yourself."""
    pale, light, mid, dark, deep = NEUTRAL
    px = {}
    for y in range(SIZE):
        for x in range(SIZE):
            d = math.hypot(x + 0.5 - 10, (y + 0.5 - 10.5) * 0.9)
            if 7.6 < d < 9.0 and y < 18:
                px[(x, y)] = (mid if (x + y) % 2 else light) + (255,)
    for y in range(4, 8):
        for x in range(8, 12):
            if not (x in (8, 11) and y in (4, 7)):
                px[(x, y)] = pale + (255,)
    for y in range(9, 17):
        half = 2 + (y - 9) * 0.45
        for x in range(int(10 - half), int(10 + half + 0.5)):
            px[(x, y)] = (light if x < 10 else mid) + (255,)
    return px


DELIVERIES = [("projectile", delivery_projectile), ("seeker", delivery_seeker), ("beam", delivery_beam),
              ("nova", delivery_nova), ("touch", delivery_touch), ("self", delivery_self)]

def damage_burst():
    """Damage of no element yet: a star of impact, steel-white heart, rust rim."""
    px = {}
    shades = ((255, 244, 230), (236, 200, 170), (200, 120, 90), (150, 70, 50), (96, 40, 30))
    pale, light, mid, dark, deep = shades
    cx, cy = 10.5, 10.5
    for y in range(SIZE):
        for x in range(SIZE):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            a = math.atan2(dy, dx)
            r = math.hypot(dx, dy)
            reach = 3.2 + 5.6 * max(0.0, math.cos(4 * a)) ** 3
            if r < reach:
                px[(x, y)] = (pale if r < 2.2 else light if r < 3.6 else mid if r < 6.0 else dark) + (255,)
    return px


def remove_mark():
    """Remove an effect: a cross of two bars, dark red."""
    px = {}
    for i in range(4, 17):
        for x, y in ((i, i), (i, 20 - 1 - i)):
            px[(x, y)] = (220, 90, 70, 255)
            px[(x + 1, y)] = (160, 50, 40, 255)
    return px


# A rune's picture (RUNE-PICTURE-FRAMES, sword.lisp): a stone disc ringed by its delivery's frame in
# its first effect's colours, that effect's glyph in the middle, and a gem on the rim for each
# further effect. Each part is a frame of its own, empty but for the part, which the game lays one
# over another.

LOOK_KEYS = ["fire", "frost", "shock", "drain", "heal", "ward", "slow", "knockback", "absorb"]
GOLD = ((255, 250, 220), (250, 226, 140), (222, 182, 70), (166, 124, 34), (104, 72, 20))


def look_shades(key):
    return {"fire": FIRE, "frost": LOOKS["frost"], "shock": LOOKS["shock"], "drain": LOOKS["drain"],
            "heal": LOOKS["heal"], "ward": GOLD, "slow": NEUTRAL, "knockback": LOOKS["arcane"],
            "absorb": LOOKS["absorb"]}[key]


STONE = (40, 34, 38)
STONE_LIGHT = (66, 58, 60)
CX = CY = 10.0


def disc(delivery, key):
    """The disc and its delivery's frame, in KEY's colours."""
    pale, light, mid, dark, deep = look_shades(key)
    px = {}
    def put(x, y, c):
        if 0 <= x < SIZE and 0 <= y < SIZE:
            px[(x, y)] = c + (255,)
    for y in range(SIZE):
        for x in range(SIZE):
            r = math.hypot(x + 0.5 - CX, y + 0.5 - CY)
            if r < 9.2:
                # Lit from the upper left: the rim's top left a shade lighter.
                rim = r > 8.2
                lit = (x + y) < 16
                put(x, y, (STONE_LIGHT if rim and lit else STONE))
    def ring(radius, color, width=1.0, start=0.0, end=360.0):
        for y in range(SIZE):
            for x in range(SIZE):
                r = math.hypot(x + 0.5 - CX, y + 0.5 - CY)
                a = math.degrees(math.atan2(y + 0.5 - CY, x + 0.5 - CX)) % 360
                if abs(r - radius) < width / 2 + 0.2 and start <= a <= end:
                    put(x, y, color)
    if delivery == "projectile":
        ring(7.0, light)
        for y in (7, 10, 13):
            for x in range(0, 3):
                put(x, y, mid if y != 10 else light)
    elif delivery == "seeker":
        ring(7.0, dark)
        ring(7.0, light, start=180, end=330)
        for x, y in ((16, 4), (17, 4), (17, 5), (17, 6), (16, 5)):
            put(x, y, pale)
    elif delivery == "beam":
        ring(7.0, dark)
        for x in range(0, SIZE):
            if not (3 <= x <= 16):
                put(x, 9, light)
                put(x, 10, pale)
    elif delivery == "nova":
        ring(7.0, light)
        for k in range(8):
            a = k * math.pi / 4
            put(int(CX + 8.6 * math.cos(a)), int(CY + 8.6 * math.sin(a)), mid)
    elif delivery == "touch":
        for t in range(-8, 9):
            for x, y in ((10 + t, 10 - (8 - abs(t))), (10 + t, 10 + (8 - abs(t)) - 1)):
                put(x, y, light if (t + 8) % 2 == 0 else mid)
    elif delivery == "self":
        ring(7.5, light)
        ring(6.2, dark)
    return px


# Each effect's glyph, 11 art pixels square, for the middle of a rune's disc: p pale, l light,
# m mid, d dark, x deep of its colours.
GLYPHS = {
    "fire": ["....d......",
             "....md.....",
             "...dmm.....",
             "...mlmd....",
             "..dmllm.d..",
             "..mllplmm..",
             ".dmlpplmmd.",
             ".mlppppllm.",
             ".mlppppplm.",
             ".dmlpppldd.",
             "..ddmmmd..."],
    "frost": [".....l.....",
              "..l..l..l..",
              "...l.l.l...",
              "....lpl....",
              ".l..ppp..l.",
              "llllppplll.",
              ".l..ppp..l.",
              "....lpl....",
              "...l.l.l...",
              "..l..l..l..",
              ".....l....."],
    "shock": ["......mll..",
              ".....mpl...",
              "....mpl....",
              "...mpl.....",
              "..mppppm...",
              ".....mpl...",
              "....mpl....",
              "...mpl.....",
              "..mpl......",
              "..ml.......",
              "..........."],
    "drain": [".....m.....",
              "....mlm....",
              "....mlm....",
              "...mlplm...",
              "...mlplm...",
              "..mlppllm..",
              "..mlpllmd..",
              "..mllllmd..",
              "..dmllmdd..",
              "...ddddd...",
              "..........."],
    "heal": ["...........",
             "....mmm....",
             "....mlm....",
             "....mlm....",
             ".mmmmlmmmm.",
             ".mllllpllm.",
             ".mmmmlmmmm.",
             "....mlm....",
             "....mlm....",
             "....mmm....",
             "..........."],
    "ward": ["...........",
             ".dmmmmmmmd.",
             ".mlllplllm.",
             ".mlllplllm.",
             ".mlppppplm.",
             ".mlllplllm.",
             ".dmllpllmd.",
             "..dmlplmd..",
             "...dmlmd...",
             "....dmd....",
             ".....d....."],
    "slow": [".xxxxxxxxx.",
             "..mpppppm..",
             "..mlpppm...",
             "...mlpm....",
             "....mm.....",
             "....mm.....",
             "...mlpm....",
             "..mlpppm...",
             "..mpppppm..",
             ".xxxxxxxxx.",
             "..........."],
    "knockback": ["...........",
                  ".mm...mm...",
                  "..ml...ml..",
                  "...ml...ml.",
                  "....lp...lp",
                  "....lp...lp",
                  "...ml...ml.",
                  "..ml...ml..",
                  ".mm...mm...",
                  "...........",
                  "..........."],
    "absorb": ["...ddddd...",
               "..d.....d..",
               ".d..mmm..d.",
               ".d.m...m.d.",
               ".d.m.p.l.d.",
               ".d.m.ll..d.",
               ".d..m....d.",
               "..d..mmmd..",
               "...d.......",
               "....ddd....",
               "..........."],
}


def glyph(key):
    pale, light, mid, dark, deep = look_shades(key)
    colors = {"p": pale, "l": light, "m": mid, "d": dark, "x": deep}
    px = {}
    rows = GLYPHS[key]
    assert len(rows) == 11 and all(len(r) == 11 for r in rows), key
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in colors:
                px[(5 + x, 5 + y)] = colors[ch] + (255,)
    return px


# A gem's colour for each kind or element a rune's further effect can be.
PIPS = [("fire", (252, 160, 40)), ("frost", (84, 170, 246)), ("shock", (240, 222, 60)),
        ("drain", (232, 60, 104)), ("heal", (100, 220, 80)), ("ward", (222, 182, 70)),
        ("slow", (206, 166, 84)), ("knockback", (196, 90, 240)), ("absorb", (90, 140, 245))]


def pip(place, color):
    """A gem on the disc's rim for the PLACEth further effect: bottom right, then bottom left. Its
    colour, lit at its top left, in a near-black outline."""
    px = {}
    x0 = 14 if place == 0 else 2
    y0 = 14
    lit = tuple(min(255, int(c + (255 - c) * 0.5)) for c in color)
    for y in range(y0, y0 + 5):
        for x in range(x0, x0 + 5):
            corner = (x in (x0, x0 + 4)) and (y in (y0, y0 + 4))
            if corner:
                continue
            edge = x in (x0, x0 + 4) or y in (y0, y0 + 4)
            px[(x, y)] = OUTLINE if edge else (lit if (x, y) == (x0 + 1, y0 + 1) else color) + (255,)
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
    icons = [sword(), flame(), spear(), tornado(), snowflake(), lightning(), blood_drop(), cross(),
             shield(), hourglass(), shockwave(), maul(), whirlpool()]
    icons = [outlined(icon) for icon in icons]
    icons += [outlined(fn()) for _, fn in DELIVERIES]
    icons += [outlined(damage_burst()), outlined(remove_mark())]
    icons += [outlined(disc(name, key)) for name, _ in DELIVERIES for key in LOOK_KEYS]
    icons += [glyph(key) for key in LOOK_KEYS]
    icons += [pip(place, color) for place in (0, 1) for _, color in PIPS]
    strip = Image.new("RGBA", (len(icons) * SIZE + (len(icons) - 1) * GAP, SIZE), (0, 0, 0, 0))
    for i, icon in enumerate(icons):
        for (x, y), c in icon.items():
            if 0 <= x < SIZE and 0 <= y < SIZE:
                strip.putpixel((i * (SIZE + GAP) + x, y), c)
    strip.save(out.with_suffix(".png"))
    out.with_suffix(".lisp").write_text(
        f";;; Written by tools/draw_weapon_icons.py; do not edit.\n"
        f'(:image "{out.name}.png"\n'
        f" :cell-width {SIZE} :cell-height {SIZE} :gap {GAP}\n"
        f" :frames {len(icons)})\n")


if __name__ == "__main__":
    main()
