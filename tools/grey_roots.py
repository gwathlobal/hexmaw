#!/usr/bin/env python3
"""grey_roots.py SRC.png OUT.png: the reddest brown of a picture turned to dead bark's grey-brown.

The Mother Root's live roots are red and drain whoever stands on them, so nothing dead in her cave may be. Its
split black sun (art/relief/black-sun-split-1.png) came with roots of a dark wine red among tan stone: every
texel takes the stone's hue, the red ones at a third of their saturation, the stone at two thirds (greyer, as
the cave's rock is), all of it a little darker, as the whole black sun is. The magenta background is left alone.
"""
import sys

import numpy as np
from PIL import Image

STONE_HUE = 19          # of 255: the tan stone's
REDDEST = 9             # hues up to this, and those just under 255, are root


def main():
    src, out = sys.argv[1:3]
    im = Image.open(src).convert("RGB")
    a = np.array(im).astype(int)
    hsv = np.array(im.convert("HSV")).astype(float)
    background = (a[..., 0] > 180) & (a[..., 2] > 180) & (a[..., 1] < 110)
    red = ((hsv[..., 0] <= REDDEST) | (hsv[..., 0] >= 225)) & ~background
    carved = ~background
    hsv[carved, 0] = STONE_HUE
    hsv[carved, 1] *= 0.65
    hsv[red, 1] *= 0.5
    hsv[carved, 2] *= 0.85
    new = np.array(Image.fromarray(hsv.clip(0, 255).astype("uint8"), "HSV").convert("RGB"))
    a[carved] = new[carved]
    Image.fromarray(a.astype("uint8")).save(out)


if __name__ == "__main__":
    main()
