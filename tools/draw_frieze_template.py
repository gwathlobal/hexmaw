#!/usr/bin/env python3
"""Draw the flat template the wyrm theme's frieze was painted over (CLAUDE.md, "Level textures").

    tools/draw_frieze_template.py art/textures/wyrm-frieze-template/template-4.png

A 1536 x 768 strip that loops across its ends: a stone band on top and bottom, the Wyrm's body as one
sine wave across the whole strip (so a texture painted over it meets itself with no kink), stair
treads down its back from its crest, two pilgrims on them facing down the stair, and its eye. The
image generator was given it as the first reference (art/prompts/texture-wyrm-frieze-template-4.txt):
asked for a strip that loops, it drew a coil that kinked at the join.
"""
import math
import sys

from PIL import Image, ImageDraw

W, H = 1536, 768
STONE = (170, 140, 105)
BODY = (120, 110, 105)
TREAD = (160, 135, 100)
PILGRIM = (185, 165, 135)


def main(out):
    im = Image.new('RGB', (W, H), (52, 36, 30))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, W, 64), fill=STONE)
    d.rectangle((0, H - 72, W, H), fill=STONE)
    centre = lambda x: 430 + 110 * math.sin(2 * math.pi * x / W)
    half = 100
    for x in range(W):
        d.line((x, centre(x) - half, x, centre(x) + half), fill=BODY)
    # Treads down the body's back from its crest, drawn again a strip to the left so they loop.
    step, rise = 96, 40
    treads = []
    x = 1152
    while x < 1152 + 768:
        top = centre((x + step) % W) - half
        treads.append((x, top))
        for xs in (x, x - W):
            d.rectangle((xs, top - rise, xs + step, top + 6), fill=TREAD)
        x += step

    def base_at(px):
        for x, top in treads:
            for xs in (x, x - W):
                if xs <= px < xs + step:
                    return top - rise

    def pilgrim(px):
        # Facing right, down the stair: the hood's peak and the staff on the right.
        base, tall = base_at(px), 260
        d.polygon([(px - 42, base), (px + 38, base), (px + 26, base - tall + 70), (px - 26, base - tall + 70)],
                  fill=PILGRIM)
        d.polygon([(px - 32, base - tall + 90), (px - 30, base - tall + 10), (px + 10, base - tall),
                   (px + 44, base - tall + 40), (px + 30, base - tall + 90)], fill=PILGRIM)
        d.line((px + 56, base, px + 56, base - tall + 20), fill=PILGRIM, width=10)

    pilgrim(100)
    pilgrim(300)
    ex, ey = W // 4 + 40, centre(W // 4) + 20
    d.ellipse((ex - 70, ey - 32, ex + 70, ey + 32), fill=(235, 140, 30))
    d.rectangle((ex - 6, ey - 28, ex + 6, ey + 28), fill=(20, 12, 10))
    im.save(out)


if __name__ == '__main__':
    main(sys.argv[1])
