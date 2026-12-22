#!/usr/bin/env python3
"""make_valance.py CLOTH.png OUT.png BOTTOM: an awning's hanging edge, from its cloth's texture (the town's market stall).

Laid in world space with y = 0 on the storey's floor and its bottom row (as every texture's), 5 m tall so it is
the same on every storey: CLOTH's stripes, darker toward their foot where the edge hangs out of the light, and
from BOTTOM metres up (the awning's lowest edge, the blueprint's `deco`) a sewn hem and a short fringe. Follow
with tools/restyle.py --palette art/style/palette.txt.
"""
import sys

import numpy as np
from PIL import Image

PPM = 64


def main():
    cloth, out, bottom = sys.argv[1], sys.argv[2], float(sys.argv[3])
    a = np.array(Image.open(cloth).convert("RGB")).astype(float)
    h, w = 5 * PPM, a.shape[1]
    a = np.tile(a, (h // a.shape[0] + 1, 1, 1))[:h]
    foot = h - round(bottom * PPM)               # the row just under the edge
    for up in range(1, 13):
        row = foot - up
        a[row] *= 0.62 + 0.38 * up / 12
    for x in range(w):                           # the fringe: tufts of three texels, a dark gap between
        a[foot - 4:foot, x] = (150, 112, 48) if x % 4 else (38, 26, 20)
    a[foot - 5] = (52, 34, 26)
    a[foot - 6] = (176, 136, 62)
    Image.fromarray(a.clip(0, 255).astype("uint8")).save(out)


if __name__ == "__main__":
    main()
