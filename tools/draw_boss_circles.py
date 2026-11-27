#!/usr/bin/env python3
"""Draw the signs the bosses' own ground circles lay on the floor, in place of the grave
circle's pentagram (spells.lisp's ground circles; the Storm Wraith's Thunder Ring has none,
only lightning), as strips in the format tools/slice_frames.py writes:

  tools/draw_boss_circles.py data/sprites/circles
  tools/restyle.py --house data/sprites/circles/rune.png
  tools/restyle.py --house data/sprites/circles/blood.png

rune: the Black Knight's Rune Circle, a double ring with the blue runes of its tower shield
  between the rings and a rune of four crossed staves in the middle. Frames 0 to 7 draw it in
  (the rings traced round, the runes one after another, the middle), 8 to 11 pulse.
blood: the Mother Root's Blood Ring, its veins of green ichor creeping in from the rim toward the
  middle, forking as they go, round a ragged ring of pale root: not red, which its red root
  carpet swallowed. Frames 0 to 7 creep in, 8 to 11
  beat as its heart does, lub-dub.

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
# Its pith: sickly green ichor veins, dark to light, and a ring of pale ivory root, so it shows on
# the bloodroot's own red carpet (red on red was lost).
VEIN = [(18, 60, 28, 255), (34, 84, 17, 255), (49, 121, 24, 255), (50, 193, 16, 255), (150, 255, 119, 255), (229, 253, 211, 255)]
ROOT = [(45, 40, 25, 255), (195, 182, 152, 255), (252, 234, 182, 255)]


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


def vein_paths(seed):
    """The veins: from points round the rim, creeping inward and forking, each a list of
    (x, y, depth 0..1 in from the rim, thickness)."""
    rnd = random.Random(seed)
    outer = RADIUS * PPM
    paths = []

    def creep(a, r, heading, thick, depth0, steps):
        pts = []
        x, y = r * math.cos(a), r * math.sin(a)
        for i in range(steps):
            pts.append((x, y, 1 - math.hypot(x, y) / outer, thick))
            # Inward, wandering.
            to_mid = math.atan2(-y, -x)
            turn = (to_mid - heading + math.pi) % (2 * math.pi) - math.pi
            heading += 0.2 * turn + rnd.uniform(-0.45, 0.45)
            x += 4 * math.cos(heading)
            y += 4 * math.sin(heading)
            thick = max(1.4, thick * 0.985)
            if math.hypot(x, y) < outer * 0.18:
                break
            if i > 4 and rnd.random() < 0.06 and thick > 2.2:
                paths.append(creep_from(x, y, heading + rnd.choice((-0.8, 0.8)), thick * 0.7, steps - i))
        return pts

    def creep_from(x, y, heading, thick, steps):
        r = math.hypot(x, y)
        a = math.atan2(y, x)
        return creep(a, r, heading, thick, 0, max(4, int(steps * 0.6)))

    for k in range(11):
        a = 2 * math.pi * (k + rnd.uniform(-0.3, 0.3)) / 11
        paths.append(creep(a, outer - 4, a + math.pi, rnd.uniform(4.0, 6.0), 0, rnd.randint(30, 52)))
    return paths


PATHS = vein_paths(7)


def blood_frame(stage, pulse):
    img, c = canvas()
    outer = RADIUS * PPM
    # The ring of root at the rim: lumpy, drawn round first.
    ring = part(stage, 0, 0.25)
    for col, w in ((ROOT[0], 9), (ROOT[1], 6), (ROOT[2], 2.5)):
        n = int(2 * math.pi * outer * 2)
        for i in range(int(n * ring) + 1):
            a = -math.pi / 2 + 2 * math.pi * i / n
            wob = 2.5 * math.sin(a * 23) + 1.5 * math.sin(a * 41 + 1.0)
            plot(img, c + (outer - 4 + wob) * math.cos(a), c + (outer - 4 + wob) * math.sin(a), col, w)
    # Lub-dub: bright, dimmer, bright, dark.
    beat = [1.0, 0.6, 0.9, 0.3][pulse] if stage >= 1 else 0.7
    reach = part(stage, 0.15, 1.0)
    for path in PATHS:
        for depth_cut, (col, scale) in enumerate(((VEIN[0], 1.6), (VEIN[1 + int(beat * 2)], 1.0),
                                                  (VEIN[3 + int(beat * 2)], 0.45))):
            for (x0, y0, d0, t0), (x1, y1, d1, t1) in zip(path, path[1:]):
                if d1 <= reach * 0.85:
                    line(img, (c + x0, c + y0), (c + x1, c + y1), col, max(1.0, t1 * scale))
    return img


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("out", help="directory to write rune and blood into")
    args = ap.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    write_strip(out, "rune", [rune_frame((i + 1) / 8, 0) for i in range(8)] + [rune_frame(1.0, p) for p in range(4)])
    write_strip(out, "blood", [blood_frame((i + 1) / 8, 0) for i in range(8)] + [blood_frame(1.0, p) for p in range(4)])


if __name__ == "__main__":
    main()
