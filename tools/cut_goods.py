#!/usr/bin/env python3
"""cut_goods.py SHEET.png OUT.png: the chamber's shelf goods (art/chamber/pasts-2.png's first two cells) cut apart.

They are drawn touching; a line of magenta where each two meet lets tools/assemble_props.py --split take them singly.

    tools/cut_goods.py --stone STRIP.png

takes the magenta's tint off an assembled strip's pale stone (the chips round the arrows), in place.
"""
import sys

import numpy as np
from PIL import Image

MEET = (84, 118, 175, 244, 379, 463, 519)    # about where each two meet, in SHEET's pixels; the narrowest column near it is cut


def stone(path):
    im = Image.open(path).convert("RGBA")
    px = im.load()
    for x in range(im.width):
        for y in range(im.height):
            r, g, b, a = px[x, y]
            if a > 127 and max(r, g, b) > 150 and (b >= r - 4 or (r > g + 25 and b > g)):
                v = (r + g + b) / 3 * 0.72
                px[x, y] = (round(v * 1.05), round(v), round(v * 0.92), 255)
    im.save(path)


def main():
    if sys.argv[1] == "--stone":
        return stone(sys.argv[2])
    a = np.array(Image.open(sys.argv[1]).convert("RGB"))
    b = a.astype(int)
    drawn = ~((b[..., 0] > 180) & (b[..., 2] > 180) & (b[..., 1] < 100))
    for near in MEET:
        x = min(range(near - 9, near + 10), key=lambda x: (drawn[300:500, x].sum(), abs(x - near)))
        a[300:500, x - 1:x + 2] = (255, 0, 255)
    Image.fromarray(a).save(sys.argv[2])


if __name__ == "__main__":
    main()
