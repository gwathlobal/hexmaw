#!/usr/bin/env python3
"""Mockups for docs/forge-visual.md: delivery icons, composed rune sigils, and the spellforge
redrawn with pictures in place of most of its words. Nothing here ships; it only draws pictures
for the proposal, from the game's own icons, sprites and font.

  python3 docs/forge-visual/mockup.py docs/forge-visual

writes delivery-icons.png, sigils.png and mockup-frost-nova.png into the folder named.
"""

import importlib.util
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("icons", ROOT / "tools/draw_weapon_icons.py")
icons = importlib.util.module_from_spec(spec)
spec.loader.exec_module(icons)

SIZE = icons.SIZE
LOOKS = dict(icons.LOOKS)
LOOKS["fire"] = icons.FIRE
NEUTRAL = ((255, 246, 220), (240, 212, 150), (206, 166, 84), (152, 112, 46), (96, 66, 28))
FONT = str(ROOT / "data/fonts/Jersey15.ttf")


def font(size):
    return ImageFont.truetype(FONT, size)


# --- Delivery icons, 20 x 20 art pixels, in the weapon icons' manner. ---

def projectile(shades=NEUTRAL):
    pale, light, mid, dark, deep = shades
    px = {}
    for i, (y, length, c) in enumerate(((7, 6, dark), (10, 9, mid), (13, 6, dark))):
        for x in range(3, 3 + length):
            px[(x, y)] = c + (255,)
    cx, cy = 14.5, 10
    for y in range(SIZE):
        for x in range(SIZE):
            d = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
            if d < 4.6:
                px[(x, y)] = (pale if d < 1.6 else light if d < 3.0 else mid) + (255,)
    return px


def seeker(shades=NEUTRAL):
    pale, light, mid, dark, deep = shades
    px = {}
    # A dotted path curving up from the bottom left to the orb.
    for i in range(0, 15, 2):
        t = i / 14
        x = 2 + 9 * t
        y = 17 - 12 * math.sin(t * math.pi / 2)
        px[(int(x), int(y))] = dark + (255,)
        px[(int(x) + 1, int(y))] = mid + (255,)
    cx, cy = 13.5, 6.5
    for y in range(SIZE):
        for x in range(SIZE):
            d = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
            if d < 3.3:
                px[(x, y)] = (pale if d < 1.4 else light) + (255,)
    # A target's corners round where it is going.
    for x0, y0, dx, dy in ((15, 11, 1, 1), (19, 11, -1, 1), (15, 18, 1, -1), (19, 18, -1, -1)):
        px[(x0 - (1 if dx < 0 else 0), y0)] = mid + (255,)
        px[(x0 + dx - (1 if dx < 0 else 0), y0)] = mid + (255,)
        px[(x0 - (1 if dx < 0 else 0), y0 + dy)] = mid + (255,)
    return px


def beam(shades=NEUTRAL):
    pale, light, mid, dark, deep = shades
    px = {}
    for x in range(2, 16):
        px[(x, 8)] = mid + (255,)
        px[(x, 9)] = pale + (255,)
        px[(x, 10)] = light + (255,)
        px[(x, 11)] = mid + (255,)
    # Where it strikes: a splash of light.
    for (x, y), c in {(16, 9): pale, (16, 10): pale, (17, 9): light, (17, 10): light,
                      (16, 7): light, (17, 6): mid, (16, 12): light, (17, 13): mid,
                      (18, 8): mid, (18, 11): mid, (18, 9): light, (18, 10): light}.items():
        px[(x, y)] = c + (255,)
    # Its start, between the hands.
    for (x, y) in ((1, 9), (1, 10), (2, 7), (2, 12)):
        px[(x, y)] = dark + (255,)
    return px


def nova(shades=NEUTRAL):
    pale, light, mid, dark, deep = shades
    px = {}
    cx, cy = 10, 10
    for y in range(SIZE):
        for x in range(SIZE):
            d = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
            if 5.0 < d < 6.6:
                px[(x, y)] = (light if (x + y) % 3 else pale) + (255,)
            elif d < 1.5:
                px[(x, y)] = pale + (255,)
    for k in range(8):
        a = k * math.pi / 4
        for r in (7.6, 8.6):
            px[(int(cx + r * math.cos(a)), int(cy + r * math.sin(a)))] = mid + (255,)
    return px


def touch(shades=NEUTRAL):
    pale, light, mid, dark, deep = shades
    px = {}
    # A four-pointed star of contact, with strike lines into it from the left.
    cx, cy = 12, 10
    for r in range(0, 7):
        c = pale if r < 2 else light if r < 4 else mid
        for dx, dy in ((r, 0), (-r, 0), (0, r), (0, -r)):
            px[(cx + dx, cy + dy)] = c + (255,)
    for dx, dy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
        px[(cx + dx, cy + dy)] = light + (255,)
    for y, x0 in ((6, 2), (10, 1), (14, 2)):
        for x in range(x0, x0 + 4):
            px[(x, y)] = dark + (255,)
    return px


def self_cast(shades=NEUTRAL):
    pale, light, mid, dark, deep = shades
    px = {}
    cx = 10
    for y in range(SIZE):
        for x in range(SIZE):
            d = math.hypot(x + 0.5 - cx, (y + 0.5 - 10.5) * 0.9)
            if 7.6 < d < 9.0 and y < 18:
                px[(x, y)] = (mid if (x + y) % 2 else light) + (255,)
    # A figure: head and shoulders.
    for y in range(4, 8):
        for x in range(8, 12):
            if not ((x in (8, 11)) and (y in (4, 7))):
                px[(x, y)] = pale + (255,)
    for y in range(9, 17):
        half = 2 + (y - 9) * 0.45
        for x in range(int(cx - half), int(cx + half + 0.5)):
            px[(x, y)] = (light if x < cx else mid) + (255,)
    return px


DELIVERIES = [("Projectile", projectile), ("Seeker", seeker), ("Beam", beam), ("Nova", nova),
              ("Touch", touch), ("Self", self_cast), ("Weapon", lambda shades=None: icons.sword())]

EFFECT_ICONS = {"fire": icons.flame, "frost": icons.snowflake, "shock": icons.lightning,
                "drain": icons.blood_drop, "heal": icons.cross, "ward": icons.shield,
                "slow": icons.hourglass, "knockback": icons.shockwave, "absorb": icons.whirlpool}


def icon_image(px, scale=1, outline=True):
    if outline:
        px = icons.outlined(px)
    im = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    for (x, y), c in px.items():
        if 0 <= x < SIZE and 0 <= y < SIZE:
            im.putpixel((x, y), c)
    return im.resize((SIZE * scale, SIZE * scale), Image.NEAREST)


# --- A rune's sigil: its delivery's frame, its element's colour, its effects' glyphs. ---

SIG = 40


def sigil(delivery, effects):
    """A 40 x 40 art pixel sigil. DELIVERY names its frame; EFFECTS are (kind element) pairs,
    the first drawn in the middle and the rest as small marks on the rim."""
    first_kind, first_element = effects[0]
    look = first_element if first_kind == "damage" else first_kind
    shades = LOOKS.get(look, LOOKS.get("arcane"))
    if look == "slow":
        shades = NEUTRAL
    if look == "ward":
        shades = ((255, 250, 220), (250, 226, 140), (222, 182, 70), (166, 124, 34), (104, 72, 20))
    pale, light, mid, dark, deep = shades
    im = Image.new("RGBA", (SIG, SIG), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = SIG / 2
    stone = (40, 34, 38, 255)
    stone_light = (70, 60, 62, 255)
    # The stone disc the rune is cut in.
    d.ellipse([3, 3, SIG - 4, SIG - 4], fill=stone, outline=stone_light)
    frame = dark + (255,)
    glow = light + (255,)
    if delivery == "nova":
        d.ellipse([6, 6, SIG - 7, SIG - 7], outline=glow, width=2)
        for k in range(8):
            a = k * math.pi / 4
            d.line([(c + 13 * math.cos(a), c + 13 * math.sin(a)), (c + 18 * math.cos(a), c + 18 * math.sin(a))],
                   fill=frame, width=2)
    elif delivery == "projectile":
        d.ellipse([9, 9, SIG - 10, SIG - 10], outline=glow, width=2)
        for y, l in ((14, 6), (20, 9), (26, 6)):
            d.line([(2, y), (2 + l, y)], fill=frame, width=2)
    elif delivery == "seeker":
        d.arc([5, 5, SIG - 6, SIG - 6], 200, 340, fill=glow, width=2)
        d.arc([5, 5, SIG - 6, SIG - 6], 20, 160, fill=frame, width=2)
        d.polygon([(SIG - 7, 14), (SIG - 3, 20), (SIG - 9, 21)], fill=glow)
    elif delivery == "beam":
        d.rectangle([2, c - 2, SIG - 3, c + 1], fill=frame)
        d.rectangle([2, c - 1, SIG - 3, c], fill=glow)
        d.ellipse([8, 8, SIG - 9, SIG - 9], outline=glow, width=1)
    elif delivery == "touch":
        d.polygon([(c, 4), (SIG - 5, c), (c, SIG - 5), (4, c)], outline=glow)
        d.polygon([(c, 6), (SIG - 7, c), (c, SIG - 7), (6, c)], outline=frame)
    elif delivery == "self":
        d.ellipse([6, 6, SIG - 7, SIG - 7], outline=glow, width=1)
        d.ellipse([9, 9, SIG - 10, SIG - 10], outline=frame, width=1)
    elif delivery == "weapon":
        d.polygon([(c, 3), (SIG - 6, 10), (SIG - 8, 28), (c, SIG - 4), (8, 28), (6, 10)], outline=glow)
    # The first effect's glyph in the middle.
    main = icon_image(EFFECT_ICONS[look if look in EFFECT_ICONS else first_kind]())
    im.alpha_composite(main, (10, 10))
    # The rest as glyphs on the rim, bottom right then bottom left.
    for (kind, element), (x, y) in zip(effects[1:], ((25, 25), (-5, 25))):
        key = element if kind == "damage" else kind
        small = icon_image(EFFECT_ICONS[key]()).resize((14, 14), Image.NEAREST)
        badge = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        ImageDraw.Draw(badge).ellipse([0, 0, 15, 15], fill=stone, outline=glow)
        badge.alpha_composite(small, (1, 1))
        im.alpha_composite(badge, (x if x >= 0 else 0, y - 1))
    return im


SPELLS = [("Fire Bolt", "projectile", [("damage", "fire")], "free"),
          ("Frost Nova of Binding", "nova", [("damage", "frost"), ("slow", None)], "mana"),
          ("Healing Blessing of Warding", "self", [("heal", None), ("ward", None)], "mana"),
          ("Shock Ray of Force", "beam", [("damage", "shock"), ("knockback", None), ("drain", None)], "mana"),
          ("Shock Edge of Force", "weapon", [("damage", "shock"), ("knockback", None)], "enchant"),
          ("Flame Lance", "seeker", [("damage", "fire")], "stamina")]

TIER_COLORS = {"free": (214, 200, 160), "stamina": (90, 216, 76), "mana": (76, 128, 255), "enchant": (76, 128, 255)}


# --- The screen. ---

GOLD = (250, 204, 82)
TEXT = (236, 226, 204)
DIM = (170, 158, 136)
PANEL = (22, 18, 16, 235)
BORDER = (150, 118, 62)


def tile(draw, box, selected=False, fill=PANEL):
    draw.rectangle(box, fill=fill, outline=GOLD if selected else BORDER, width=2)


def text(draw, xy, s, size, color=TEXT, anchor="la"):
    draw.text(xy, s, font=font(size), fill=color, anchor=anchor)


def screen(out):
    back = Image.open(Path(out) / "backdrop.png").convert("RGBA")
    shade = Image.new("RGBA", back.size, (8, 6, 6, 170))
    im = Image.alpha_composite(back, shade)
    d = ImageDraw.Draw(im)

    # Left column: as now, but every rune shows its sigil.
    text(d, (297, 40), "Spellforge", 46, TEXT, "ma")
    tile(d, (155, 100, 295, 134), True, (78, 56, 22, 235))
    tile(d, (300, 100, 440, 134))
    text(d, (225, 117), "Spells", 26, GOLD, "mm")
    text(d, (370, 117), "Enchant", 26, TEXT, "mm")
    dust = Image.open(ROOT / "data/sprites/pickups/dust.png").convert("RGBA").crop((0, 0, 30, 30))
    im.alpha_composite(dust.resize((30, 30), Image.NEAREST), (158, 142))
    text(d, (440, 157), "5994", 28, TEXT, "rm")
    rows = [("New spell", None, True)] + [(n, (dl, ef), False) for n, dl, ef, _ in SPELLS[:1] + SPELLS[5:]] \
        + [("Absorb Projectiles", ("self", [("absorb", None)]), False), ("Heal", ("self", [("heal", None)]), False)]
    y = 186
    for name, parts, sel in rows:
        tile(d, (155, y, 440, y + 44), sel, (78, 56, 22, 235) if sel else PANEL)
        if parts:
            im.alpha_composite(sigil(parts[0], parts[1]), (158, y + 2))
            text(d, (206, y + 22), name, 24, TEXT, "lm")
        else:
            text(d, (297, y + 22), "+ New spell", 24, GOLD, "mm")
        y += 50

    # Right column: the rune being made, as a picture first.
    x0 = 480
    im.alpha_composite(sigil("nova", [("damage", "frost"), ("slow", None)]).resize((120, 120), Image.NEAREST), (x0, 30))
    text(d, (x0 + 136, 52), "Frost Nova of Binding", 36, TEXT, "lm")
    # Its cost: a gem of its tier's colour, mana, and dust.
    gx, gy = x0 + 138, 84
    d.polygon([(gx + 9, gy), (gx + 18, gy + 9), (gx + 9, gy + 18), (gx, gy + 9)], fill=TIER_COLORS["mana"], outline=(200, 220, 255))
    text(d, (gx + 26, gy + 9), "51 MP a cast", 26, (150, 186, 255), "lm")
    im.alpha_composite(dust, (gx + 196, gy - 6))
    text(d, (gx + 230, gy + 9), "101", 26, TEXT, "lm")
    # The tier gauge: where its power falls, free, stamina or mana.
    bx, by, bw = x0 + 138, 120, 490
    zones = [(0.0, 0.18, TIER_COLORS["free"], "Free"), (0.18, 0.42, TIER_COLORS["stamina"], "Stamina"),
             (0.42, 1.0, TIER_COLORS["mana"], "Mana")]
    for a, b, col, name in zones:
        d.rectangle([bx + a * bw, by, bx + b * bw - 2, by + 12], fill=tuple(int(c * 0.45) for c in col))
        text(d, (bx + a * bw + 4, by + 24), name, 18, tuple(int(c * 0.85) for c in col), "lm")
    needle = bx + 0.42 * bw + (101 - 40) / (150 - 40) * 0.58 * bw
    d.rectangle([bx, by, needle, by + 12], fill=None)
    for a, b, col, _ in zones:
        lo, hi = bx + a * bw, min(needle, bx + b * bw - 2)
        if hi > lo:
            d.rectangle([lo, by, hi, by + 12], fill=col)
    d.polygon([(needle - 6, by - 8), (needle + 6, by - 8), (needle, by)], fill=TEXT)
    text(d, (needle + 8, by + 24), "power 101", 18, TEXT, "lm")
    text(d, (bx + 0.18 * bw, by - 4), "14", 15, DIM, "mb")
    text(d, (bx + 0.42 * bw, by - 4), "40", 15, DIM, "mb")

    # Delivery: seven tiles, the chosen one framed, its name and one line under them.
    y = 168
    for i, (name, fn) in enumerate(DELIVERIES):
        bx0 = x0 + i * 54
        tile(d, (bx0, y, bx0 + 48, y + 48), name == "Nova")
        im.alpha_composite(icon_image(fn()).resize((40, 40), Image.NEAREST), (bx0 + 4, y + 4))
    text(d, (x0, y + 66), "Nova: bursts round you, 5 m", 22, GOLD, "lm")

    # Effects: a card each, the effect's glyph, then its dials as pictures.
    def card(y, glyph_key, chips, amount, amount_text, time, time_text, area, area_text, selected):
        tile(d, (x0, y, x0 + 410, y + 84), selected)
        tile(d, (x0 + 6, y + 6, x0 + 78, y + 78), selected, (34, 28, 26, 235))
        im.alpha_composite(icon_image(EFFECT_ICONS[glyph_key]()).resize((60, 60), Image.NEAREST), (x0 + 12, y + 12))
        cx = x0 + 88
        if chips:
            for j, (key, on) in enumerate(chips):
                tile(d, (cx + j * 34, y + 6, cx + j * 34 + 30, y + 36), on, (34, 28, 26, 235))
                ic = icon_image(EFFECT_ICONS[key]()).resize((20, 20), Image.NEAREST)
                if not on:
                    ic.putalpha(ic.getchannel("A").point(lambda a: a // 3))
                im.alpha_composite(ic, (cx + j * 34 + 5, y + 11))
        else:
            # Who it lands on: an arrow out to a foe.
            d.line([(cx + 4, y + 21), (cx + 40, y + 21)], fill=DIM, width=3)
            d.polygon([(cx + 40, y + 13), (cx + 52, y + 21), (cx + 40, y + 29)], fill=DIM)
        # Amount: a bar of pips.
        for k in range(10):
            on = k < round(amount * 10)
            d.rectangle([cx + k * 11, y + 44, cx + k * 11 + 8, y + 60], fill=GOLD if on else (60, 50, 40))
        text(d, (cx + 56, y + 80), amount_text, 19, TEXT, "mb")
        # Time: a clock filling, or a spark for at once.
        tx, ty = cx + 140, y + 42
        if time > 0:
            d.ellipse([tx, ty, tx + 30, ty + 30], fill=(60, 50, 40), outline=BORDER)
            d.pieslice([tx, ty, tx + 30, ty + 30], -90, -90 + 360 * time, fill=(120, 200, 255))
        else:
            d.polygon([(tx + 15, ty), (tx + 19, ty + 11), (tx + 30, ty + 15), (tx + 19, ty + 19),
                       (tx + 15, ty + 30), (tx + 11, ty + 19), (tx, ty + 15), (tx + 11, ty + 11)], fill=(120, 110, 90))
        text(d, (tx + 36, ty + 15), time_text, 20, TEXT, "lm")
        # Area: rings to its most, the area drawn as a filled disc.
        ax, ay = cx + 222, y + 42
        r_most = 16
        d.ellipse([ax - r_most + 16, ay - r_most + 15, ax + r_most + 16, ay + r_most + 15], outline=(80, 66, 50))
        r = max(2, r_most * area)
        d.ellipse([ax - r + 16, ay - r + 15, ax + r + 16, ay + r + 15], fill=(200, 150, 70), outline=GOLD)
        d.ellipse([ax + 15, ay + 14, ax + 17, ay + 16], fill=TEXT)
        text(d, (ax + 40, ay + 15), area_text, 20, TEXT, "lm")

    card(258, "frost", [("fire", False), ("frost", True), ("shock", False)], 14 / 30, "10-14", 0, "now", 0.5, "1.5 m", False)
    card(350, "slow", None, 35 / 60, "35%", 4 / 10, "4 s", 0.5, "1.5 m", True)
    # The third effect's slot, empty.
    d.rectangle((x0, 506, x0 + 410, 560), outline=(110, 88, 52), width=2)
    for k in range(0, 410, 14):
        d.line([(x0 + k, 506), (x0 + k + 6, 506)], fill=(30, 24, 20), width=2)
    text(d, (x0 + 20, 533), "+  add an effect", 24, DIM, "lm")

    # One line of prose, on hover: the slow's area dial.
    hx, hy = x0 + 200, 442
    d.rectangle((hx, hy, hx + 296, hy + 52), fill=(12, 10, 10, 245), outline=GOLD)
    text(d, (hx + 10, hy + 15), "Area: everything in 1.5 m,", 19, TEXT, "lm")
    text(d, (hx + 10, hy + 36), "in a clear line, but you.", 19, TEXT, "lm")

    # The preview: the spell cast in a little room, on a dummy.
    px0, py0, pw, ph = 902, 258, 222, 242
    shot = Image.open(Path(out) / "frost-nova-in-game.png").convert("RGBA")
    crop = shot.crop((420, 150, 864, 634)).resize((pw, ph), Image.NEAREST)
    im.alpha_composite(crop, (px0, py0))
    imp = Image.open(ROOT / "data/sprites/imp/turnaround.png").convert("RGBA").crop((0, 0, 52, 96))
    tint = Image.new("RGBA", imp.size, (150, 200, 255, 0))
    imp = Image.blend(imp, Image.composite(tint, imp, imp), 0.0)
    im.alpha_composite(imp, (px0 + pw // 2 - 26, py0 + ph - 110))
    for (dx, dy, s) in ((-38, -132, "12"), (24, -150, "13")):
        text(d, (px0 + pw // 2 + dx + 2, py0 + ph + dy + 2), s, 30, (10, 20, 40), "mm")
        text(d, (px0 + pw // 2 + dx, py0 + ph + dy), s, 30, (190, 228, 255), "mm")
    hg = icon_image(icons.hourglass()).resize((20, 20), Image.NEAREST)
    im.alpha_composite(hg, (px0 + pw // 2 - 10, py0 + ph - 136))
    d.rectangle((px0 - 2, py0 - 2, px0 + pw + 1, py0 + ph + 1), outline=BORDER, width=2)
    text(d, (px0 + 6, py0 + ph - 8), "preview", 16, DIM, "lb")

    # The buttons.
    tile(d, (x0, 650, x0 + 300, 690))
    im.alpha_composite(sigil("nova", [("damage", "frost"), ("slow", None)]).resize((40, 40), Image.NEAREST), (x0 + 6, 650))
    text(d, (x0 + 170, 670), "Forge it", 26, TEXT, "mm")
    tile(d, (945, 650, 1125, 690))
    text(d, (1035, 670), "Leave", 26, TEXT, "mm")
    im.convert("RGB").save(Path(out) / "mockup-frost-nova.png")


def sheets(out):
    out = Path(out)
    # Delivery icons, each at 4x with its name.
    w = len(DELIVERIES) * 110 + 20
    im = Image.new("RGBA", (w, 140), (20, 16, 16, 255))
    d = ImageDraw.Draw(im)
    for i, (name, fn) in enumerate(DELIVERIES):
        im.alpha_composite(icon_image(fn()).resize((80, 80), Image.NEAREST), (20 + i * 110, 14))
        text(d, (60 + i * 110, 122), name, 22, TEXT, "mm")
    im.convert("RGB").save(out / "delivery-icons.png")
    # Sigils, each at 3x with its name and tier.
    im = Image.new("RGBA", (len(SPELLS) * 200 + 20, 200), (20, 16, 16, 255))
    d = ImageDraw.Draw(im)
    for i, (name, delivery, effects, tier) in enumerate(SPELLS):
        im.alpha_composite(sigil(delivery, effects).resize((120, 120), Image.NEAREST), (50 + i * 200, 10))
        words = name.split(" of ")
        text(d, (110 + i * 200, 150), words[0], 21, TEXT, "mm")
        if len(words) > 1:
            text(d, (110 + i * 200, 170), "of " + words[1], 21, TEXT, "mm")
        text(d, (110 + i * 200, 190), tier, 18, TIER_COLORS[tier], "mm")
    im.convert("RGB").save(out / "sigils.png")


if __name__ == "__main__":
    folder = sys.argv[1] if len(sys.argv) > 1 else str(Path(__file__).parent)
    sheets(folder)
    screen(folder)
