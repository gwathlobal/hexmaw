#!/usr/bin/env python3
"""Draw the signs the bosses' own ground circles lay on the floor, in place of the grave
circle's pentagram (spells.lisp's ground circles; the Storm Wraith's Thunder Ring has none,
only lightning), as strips in the format tools/slice_frames.py writes:

  tools/draw_boss_circles.py data/sprites/circles
  tools/restyle.py --house data/sprites/circles/rune.png
  tools/restyle.py --house data/sprites/circles/upheaval.png

rune: the Black Knight's Rune Circle, a double ring with the blue runes of its tower shield
  between the rings and a rune of four crossed staves in the middle. Frames 0 to 7 draw it in
  (the rings traced round, the runes one after another, the middle), 8 to 11 pulse.
upheaval: the Mother Root's Upheaval, the earth churned up at the rim and cracks winding in toward
  the middle like a whirlpool's arms, in the dust's pale browns (its whirling dust is drawn in play,
  bloodroot.lisp). Frames 0 to 7 churn the rim and wind the cracks in, 8 to 11 jostle the rubble.

Seen from above at the monsters' density (64 px per metre) for a circle of RADIUS metres,
drawn alpha-tested (no translucency). Fixed seeds, so a rerun gives the same strips.
"""

import argparse
import math
import random
from pathlib import Path

from PIL import Image

PPM = 64
RADIUS = 2.5
GAP = 2

# The knight's shield runes (its turnaround's cyan), dark to light.
RUNE = [(14, 28, 44, 255), (40, 96, 112, 255), (82, 151, 157, 255), (115, 218, 234, 255), (222, 248, 250, 255)]
# Earth and its dust (the palette's pale-yellow ramp), dark to light: churned up from under the
# bloodroot's red carpet, not the carpet's red, which hid everything drawn in it.
EARTH = [(45, 40, 25, 255), (69, 60, 35, 255), (94, 79, 50, 255), (160, 138, 113, 255), (195, 182, 152, 255)]


def write_strip(out, name, frames):
    w, h = frames[0].size
    strip = Image.new("RGBA", (len(frames) * w + (len(frames) - 1) * GAP, h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        strip.paste(f, (i * (w + GAP), 0))
    strip.save(out / f"{name}.png")
    (out / f"{name}.lisp").write_text(
        f";;; Written by tools/draw_boss_circles.py; do not edit.\n"
        f'(:image "{name}.png"\n :cell-width {w} :cell-height {h} :gap {GAP}\n :frames {len(frames)} :radius {RADIUS})\n')


def plot(img, x, y, c, width=1):
    r = width / 2
    for dx in range(-int(r) - 1, int(r) + 2):
        for dy in range(-int(r) - 1, int(r) + 2):
            if dx * dx + dy * dy <= r * r + 0.25:
                px, py = int(round(x + dx)), int(round(y + dy))
                if 0 <= px < img.width and 0 <= py < img.height:
                    img.putpixel((px, py), c)


def line(img, a, b, c, width, upto=1.0):
    (x0, y0), (x1, y1) = a, b
    n = max(1, int(math.hypot(x1 - x0, y1 - y0) * 2))
    for i in range(int(n * upto) + 1):
        t = i / n
        plot(img, x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, c, width)


def arc(img, cx, cy, r, c, width, upto=1.0, start=-math.pi / 2):
    n = int(2 * math.pi * r * 2)
    for i in range(int(n * upto) + 1):
        a = start + 2 * math.pi * i / n
        plot(img, cx + r * math.cos(a), cy + r * math.sin(a), c, width)


def canvas():
    size = int(2 * RADIUS * PPM) + 8
    return Image.new("RGBA", (size, size), (0, 0, 0, 0)), size / 2


def part(stage, lo, hi):
    return max(0.0, min(1.0, (stage - lo) / (hi - lo)))


# Runes: a stave (a vertical stroke) with branches, as the shield's are: each a list of
# strokes in a unit cell, x -0.5..0.5 across, y -1..1 up the stave.
RUNES = [
    [((0, -1), (0, 1)), ((0, 0.3), (0.5, 0.9)), ((0, -0.1), (0.5, 0.5))],
    [((0, -1), (0, 1)), ((0, 1), (0.5, 0.5)), ((0.5, 0.5), (0, 0))],
    [((0, -1), (0, 1)), ((-0.5, 0.6), (0.5, -0.2)), ((0.5, 0.6), (-0.5, -0.2))],
    [((0, -1), (0, 1)), ((0, 0.6), (-0.5, 1)), ((0, 0.6), (0.5, 1))],
    [((-0.4, -1), (-0.4, 1)), ((0.4, -1), (0.4, 1)), ((-0.4, 0.8), (0.4, 0.2)), ((0.4, 0.8), (-0.4, 0.2))],
    [((0, -1), (0, 1)), ((0, 0.2), (0.5, -0.4)), ((0, 0.2), (-0.5, -0.4))],
    [((0, -1), (0, 1)), ((0, 0.9), (0.45, 0.4)), ((0.45, 0.4), (0, -0.1)), ((0, -0.1), (0.45, -0.6))],
]


def rune(img, cx, cy, ang, k, c, width, size=13):
    """Rune K standing on the ring at CX CY, its stave pointing out from the middle (ANG)."""
    ux, uy = math.cos(ang), math.sin(ang)  # out along the stave
    vx, vy = -uy, ux                        # across it
    for (ax, ay), (bx, by) in RUNES[k % len(RUNES)]:
        a = (cx + size * (ay * ux + ax * vx), cy + size * (ay * uy + ax * vy))
        b = (cx + size * (by * ux + bx * vx), cy + size * (by * uy + bx * vy))
        line(img, a, b, c, width)


def rune_frame(stage, pulse):
    img, c = canvas()
    outer = RADIUS * PPM
    inner = outer - 30
    bright = [RUNE[3], RUNE[4], RUNE[3], RUNE[2]][pulse] if stage >= 1 else RUNE[3]
    glow = [RUNE[2], RUNE[3], RUNE[2], RUNE[2]][pulse] if stage >= 1 else RUNE[2]
    n = 14
    for col, w in ((RUNE[0], 8), (glow, 5), (bright, 2.2)):
        arc(img, c, c, outer, col, w, part(stage, 0, 0.25))
        arc(img, c, c, inner, col, w * 0.8, part(stage, 0.1, 0.3), start=math.pi / 2)
        runes = part(stage, 0.3, 0.85) * n
        for k in range(n):
            if runes > k:
                a = -math.pi / 2 + 2 * math.pi * (k + 0.5) / n
                r = (outer + inner) / 2
                rune(img, c + r * math.cos(a), c + r * math.sin(a), a, k, col, w * 0.7)
        # The middle: four staves crossed, a ring round them, as on its shield's boss.
        mid = part(stage, 0.85, 1.0)
        if mid > 0:
            for k in range(4):
                a = math.pi / 4 + k * math.pi / 2
                line(img, (c, c), (c + 44 * math.cos(a), c + 44 * math.sin(a)), col, w * 0.8, mid)
            arc(img, c, c, 24, col, w * 0.7, mid)
    # Light runs between the rings, now one rune, now another, as the shield's flicker.
    if stage >= 1:
        for k in range(n):
            if (k + pulse) % 4 == 0:
                a = -math.pi / 2 + 2 * math.pi * (k + 0.5) / n
                r = (outer + inner) / 2
                rune(img, c + r * math.cos(a), c + r * math.sin(a), a, k, RUNE[4], 1.4)
    return img


def crack_paths(seed):
    """The cracks: from points round the rim, winding in toward the middle like a whirlpool's
    arms, jagged, each a list of (x, y, depth 0..1 in from the rim, width)."""
    rnd = random.Random(seed)
    outer = RADIUS * PPM
    paths = []
    arms = 7
    for k in range(arms):
        a = 2 * math.pi * (k + rnd.uniform(-0.2, 0.2)) / arms
        r = outer - 10
        pts = []
        width = rnd.uniform(3.0, 4.5)
        while r > outer * 0.12:
            pts.append((r * math.cos(a), r * math.sin(a), 1 - r / outer, width))
            # Inward, swirling the same way round, with a jag now and then.
            r -= rnd.uniform(5.0, 9.0)
            a += rnd.uniform(0.03, 0.11) + (rnd.uniform(-0.12, 0.12) if rnd.random() < 0.3 else 0)
            width = max(1.4, width * 0.97)
        paths.append(pts)
        # Short side cracks off each arm.
        for j in range(3):
            i = rnd.randrange(2, max(3, len(pts) - 2))
            x, y, d, w = pts[i]
            b = math.atan2(y, x) + rnd.choice((-1, 1)) * rnd.uniform(0.9, 1.6)
            side = [(x, y, d, w * 0.6)]
            for n in range(rnd.randint(2, 4)):
                x += 6 * math.cos(b); y += 6 * math.sin(b)
                b += rnd.uniform(-0.5, 0.5)
                side.append((x, y, d, max(1.2, w * 0.5)))
            paths.append(side)
    return paths


CRACKS = crack_paths(11)
RUBBLE = [(random.Random(5 + k).uniform(0, 2 * math.pi), random.Random(50 + k).uniform(-9, 3),
           random.Random(90 + k).uniform(1.5, 3.5)) for k in range(70)]


def upheaval_frame(stage, pulse):
    """STAGE 0..1 of the draw-in: the rim churned up first, then the cracks winding in.
    PULSE 0..3 jostles the rubble, as the earth heaves under it."""
    img, c = canvas()
    outer = RADIUS * PPM
    rim = part(stage, 0, 0.35)
    # A ragged ring of churned earth at the rim: a dark furrow, pale dust and rubble heaped on it.
    n = int(2 * math.pi * outer * 2)
    for col, w in ((EARTH[0], 9), (EARTH[2], 5)):
        for i in range(int(n * rim) + 1):
            a = -math.pi / 2 + 2 * math.pi * i / n
            wob = 2.0 * math.sin(a * 19) + 1.5 * math.sin(a * 37 + 2.0)
            plot(img, c + (outer - 5 + wob) * math.cos(a), c + (outer - 5 + wob) * math.sin(a), col, w)
    jolt = [0.0, 1.5, -1.0, 0.8][pulse] if stage >= 1 else 0.0
    for k, (a, dr, size) in enumerate(RUBBLE):
        if (a + math.pi / 2) % (2 * math.pi) <= 2 * math.pi * rim:
            r = outer - 5 + dr + (jolt if k % 3 == 0 else -jolt * 0.5)
            x, y = c + r * math.cos(a), c + r * math.sin(a)
            plot(img, x, y, EARTH[1], size + 1)
            plot(img, x - 0.6, y - 0.6, EARTH[4 if k % 2 else 3], size)
    # The cracks, dark, their upper-left lips catching the light, winding in.
    reach = part(stage, 0.25, 1.0)
    for path in CRACKS:
        for (x0, y0, d0, w0), (x1, y1, d1, w1) in zip(path, path[1:]):
            if d1 <= reach * 0.9:
                line(img, (c + x0 - 1, c + y0 - 1), (c + x1 - 1, c + y1 - 1), EARTH[3], w1 + 1.2)
                line(img, (c + x0, c + y0), (c + x1, c + y1), EARTH[0], w1)
    return img



def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("out", help="directory to write rune and upheaval into")
    args = ap.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    write_strip(out, "rune", [rune_frame((i + 1) / 8, 0) for i in range(8)] + [rune_frame(1.0, p) for p in range(4)])
    write_strip(out, "upheaval", [upheaval_frame((i + 1) / 8, 0) for i in range(8)] + [upheaval_frame(1.0, p) for p in range(4)])


if __name__ == "__main__":
    main()
