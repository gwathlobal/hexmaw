#!/usr/bin/env python3
"""Animate the fire painted into props' still frames, appending the frames to the props strip.

Some props came as one generated picture with their fire painted in (the gods' idols: the serpent
brazier's venom-green fire, the crown of fangs' fire, the censer's coals, the vigil lantern's cold
flame, the lamp stand's and offering stand's small flames). This makes N frames of each from its still,
changing only its fire: the fire's pixels found by colour (FIRE, below), then each frame lets the flame's
tips (fire with open air above) gutter out or reach a texel higher, and shimmers the fire's tones in
blocks of 2 x 2 texels, snapped back to the fire's own colours, so the palette is kept. The frames are
appended to the strip and the prop's index entry points at them, so the prop pool plays them as it plays
the brazier's.

  tools/animate_fire.py data/sprites/props/props serpent-brazier=green:25 crown-stand=fire censer=fire \\
      lantern=blue lamp-stand=fire sun-stand=fire --frames 6

NAME=FIRE:ROW looks for fire only from ROW of the prop's cell down (the serpent's jaw drips venom as green
as its fire, above it). The strip is one row of cells, so it must stay under the GPU's 16384 pixels.

Run it on the strip as assemble_props.py writes it; run again, it animates the props' first frame anew.
"""

import argparse
import colorsys
import random
import re

from PIL import Image

# A fire's pixels: (lowest hue, highest hue, least saturation, least value), hue in degrees.
FIRE = {
    "fire": [(0, 58, 0.55, 0.72), (335, 360, 0.55, 0.72)],
    "green": [(65, 165, 0.45, 0.45)],
    "blue": [(180, 255, 0.35, 0.55)],
}


def is_fire(px, ranges):
    r, g, b, a = px
    if a < 128:
        return False
    h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
    h *= 360
    return any(lo <= h <= hi and s >= smin and v >= vmin for lo, hi, smin, vmin in ranges)


def animate(still, ranges, frames, seed, top=0):
    w, h = still.size
    src = still.load()
    fire = {(x, y) for x in range(w) for y in range(top, h) if is_fire(src[x, y], ranges)}
    palette = sorted({src[p] for p in fire}, key=lambda c: sum(c[:3]))
    def air(x, y):
        return not (0 <= x < w and 0 <= y < h) or src[x, y][3] < 128
    out = []
    for f in range(frames):
        rnd = random.Random(seed * 1000 + f)
        im = still.copy()
        px = im.load()
        # The tones: each 2 x 2 block of fire a step brighter or darker this frame.
        steps = {}
        for (x, y) in fire:
            key = (x // 2, y // 2)
            if key not in steps:
                steps[key] = rnd.choice((-1, 0, 0, 1))
            if palette:
                i = palette.index(src[x, y])
                px[x, y] = palette[max(0, min(len(palette) - 1, i + steps[key]))]
        # The tips: fire with open air above gutters out, or reaches a texel higher.
        for (x, y) in fire:
            if air(x, y - 1):
                roll = rnd.random()
                if roll < 0.3 and (x, y + 1) in fire:
                    px[x, y] = (0, 0, 0, 0)
                elif roll > 0.72 and y > 0:
                    px[x, y - 1] = px[x, y]
        out.append(im)
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("strip", help="the strip without extension: <strip>.png and its index <strip>.lisp")
    ap.add_argument("props", nargs="+", help="NAME=FIRE, FIRE one of " + ", ".join(FIRE))
    ap.add_argument("--frames", type=int, default=8)
    args = ap.parse_args()
    index = open(args.strip + ".lisp").read()
    cw = int(re.search(r":cell-width (\d+)", index).group(1))
    ch = int(re.search(r":cell-height (\d+)", index).group(1))
    gap = int(re.search(r":gap (\d+)", index).group(1))
    count = int(re.search(r":frames (\d+)", index).group(1))
    strip = Image.open(args.strip + ".png").convert("RGBA")
    cells = [strip.crop((i * (cw + gap), 0, i * (cw + gap) + cw, ch)) for i in range(count)]
    for n, spec in enumerate(args.props):
        name, kind = spec.split("=")
        kind, _, top = kind.partition(":")
        m = re.search(r'\("%s" (\d+) (\d+)' % re.escape(name), index)
        if not m:
            raise SystemExit(f"No prop {name} in {args.strip}.lisp")
        first = int(m.group(1))
        frames = animate(cells[first], FIRE[kind], args.frames, n + 1, int(top or 0))
        start = len(cells)
        cells.extend(frames)
        index = index[:m.start()] + f'("{name}" {start} {args.frames}' + index[m.end():]
        print(f"{name}: {args.frames} frames from {start}")
    out = Image.new("RGBA", (len(cells) * (cw + gap) - gap, ch), (0, 0, 0, 0))
    for i, c in enumerate(cells):
        out.paste(c, (i * (cw + gap), 0))
    out.save(args.strip + ".png")
    index = re.sub(r":frames \d+", f":frames {len(cells)}", index, count=1)
    open(args.strip + ".lisp", "w").write(index)


if __name__ == "__main__":
    main()
