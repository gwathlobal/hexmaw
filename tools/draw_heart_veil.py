#!/usr/bin/env python3
"""Draw the low-health pulse's tiles (HEART-VEIL, src/low-health.lisp), in the format
tools/slice_frames.py writes:

  tools/draw_heart_veil.py data/sprites/veils

writes heart.png and heart.lisp: two tiles of TILE HUD art pixels, laid in an oval round the
view, thin at the middle of each side and deepest in the corners, fading inward in steps.

  0  rest: near-black clotted blood, mottled, with dark veins wandering through it;
  1  beat: the mottle a tone up and the veins lit through with brighter blood.

The ground is solid, so the pulse darkens the screen's edges rather than glowing on them (the
pain flash is a bright red wash over the whole view; damage-direction's bands are one edge).
Each tile wraps, its left edge meeting its right and its top its bottom. The colours are the
master palette's darkest reds.
"""

import random
import sys
from pathlib import Path

from PIL import Image

from pixelart import HOUSE_PALETTE, quantize_to_palette, read_palette

TILE = 64
GAP = 2

# The master palette's darkest reds, dark to light.
RAMP = ((32, 17, 12), (42, 11, 9), (58, 13, 8), (73, 4, 4), (95, 16, 13), (137, 11, 8), (172, 15, 7))


def value_noise(period, cell, rng):
    """Smooth noise over the tile, wrapping: random values on a grid of CELL px, eased between."""
    n = period // cell
    grid = [[rng.random() for _ in range(n)] for _ in range(n)]

    def at(x, y):
        gx, gy = x / cell, y / cell
        x0, y0 = int(gx) % n, int(gy) % n
        x1, y1 = (x0 + 1) % n, (y0 + 1) % n
        fx, fy = gx - int(gx), gy - int(gy)
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        top = grid[y0][x0] * (1 - fx) + grid[y0][x1] * fx
        bottom = grid[y1][x0] * (1 - fx) + grid[y1][x1] * fx
        return top * (1 - fy) + bottom * fy
    return at


def vein_points(seed=11):
    """Meandering veins as (x, y, generation) points: walks that keep a heading and wander off it
    an eighth of a turn at a time, branching into finer ones, wrapping round the tile."""
    rng = random.Random(seed)
    dirs = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)]
    points = []

    def walk(x, y, heading, length, gen):
        for _ in range(length):
            points.append((x % TILE, y % TILE, gen))
            r = rng.random()
            if r < 0.22:
                heading = (heading + rng.choice((-1, 1))) % 8
            dx, dy = dirs[heading]
            x, y = x + dx, y + dy
            if gen < 2 and rng.random() < 0.06:
                walk(x, y, (heading + rng.choice((-2, 2))) % 8, rng.randint(5, 14 - 4 * gen), gen + 1)

    walk(0, 9, 0, 70, 0)
    walk(40, 0, 2, 70, 0)
    walk(22, 44, 1, 26, 1)
    walk(54, 30, 3, 20, 1)
    return points


def heart(beat):
    """Mottled clotted blood, dark, with veins wandering through it; on the beat the mottle comes
    up a tone and the veins swell and light."""
    rng = random.Random(5)
    coarse, fine = value_noise(TILE, 16, rng), value_noise(TILE, 4, rng)
    img = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 255))
    lift = 1 if beat else 0
    for y in range(TILE):
        for x in range(TILE):
            v = 0.7 * coarse(x, y) + 0.3 * fine(x, y)
            tone = 0 if v < 0.42 else 1 if v < 0.58 else 2
            img.putpixel((x, y), RAMP[min(tone + lift, 3)] + (255,))
    for x, y, gen in vein_points():
        core = (5 + lift, 4 + lift, 3 + lift)[gen]
        img.putpixel((x, y), RAMP[min(core, 6)] + (255,))
        if gen == 0:
            # The wall below and right, the house's light falling from the upper left.
            img.putpixel(((x + 1) % TILE, (y + 1) % TILE), RAMP[3 + lift] + (255,))
    return img


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    frames = [heart(False), heart(True)]
    palette = read_palette(HOUSE_PALETTE)
    strip = Image.new("RGBA", (len(frames) * (TILE + GAP), TILE), (0, 0, 0, 0))
    for i, frame in enumerate(frames):
        strip.paste(quantize_to_palette(frame, palette), (i * (TILE + GAP), 0))
    strip.save(out / "heart.png")
    (out / "heart.lisp").write_text(
        f"(:frames {len(frames)} :cell-width {TILE} :cell-height {TILE} :gap {GAP} "
        f":width {strip.width} :height {strip.height})\n")
    print(f"Wrote {out / 'heart.png'}: {len(frames)} tiles of {TILE} px.")


if __name__ == "__main__":
    main()
