#!/usr/bin/env python3
"""make_ash_prints.py SHEET.png OUT.png X0 Y0 X1 Y1 [X0 Y0 X1 Y1 ...]: ash handprints that survive being made small.

The cells of SHEET given hold pale grey handprints on magenta (the town's temple, art/town/temple-1.png). Sliced to 64
pixels a metre as they were, their fingers, a pixel wide, broke into specks and their edges took a blue tint from
the magenta. This grows every print by GROW source pixels, drops the thin drips, and gives each cell flat
warm ash in two tones, the thinner toward each print's edge.

With --lines, for scratches (a camp's tally of days), it only thickens them.

    tools/make_ash_prints.py --flat STRIP.png WIDTH

then puts the assembled strip's first WIDTH pixels, its handprints, back in the two tones, before restyle.py.
"""
import sys

import numpy as np
from PIL import Image, ImageFilter

ASH, THIN = (168, 162, 150), (132, 124, 112)
GROW = 2


def flat(path, width):
    """The first WIDTH pixels of the strip PATH, its handprints, in the two tones: the slicer's keying leaves a pale edge."""
    a = np.array(Image.open(path).convert("RGBA"))
    part = a[:, :width]
    light = part[..., :3].astype(int).mean(axis=2) >= 138
    solid = part[..., 3] > 127
    part[solid & light, :3] = ASH
    part[solid & ~light, :3] = THIN
    Image.fromarray(a).save(path)


def main():
    if sys.argv[1] == "--flat":
        return flat(sys.argv[2], int(sys.argv[3]))
    lines = "--lines" in sys.argv
    src, out, *rest = [a for a in sys.argv[1:] if a != "--lines"]
    a = np.array(Image.open(src).convert("RGB"))
    boxes = [tuple(map(int, rest[i:i + 4])) for i in range(0, len(rest), 4)]
    for x0, y0, x1, y1 in boxes:
        cell = a[y0:y1, x0:x1]
        mask = Image.fromarray(np.where(cell[..., 1] > 105, 255, 0).astype("uint8"))   # grey, not magenta nor a blend
        # No drips and crumbs under 7 pixels across; what is left, its GROW pixels wider.
        if lines:
            mask = mask.filter(ImageFilter.MaxFilter(5))
        else:
            mask = mask.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(7)).filter(ImageFilter.MaxFilter(5 + 2 * GROW))
        inner = np.array(mask.filter(ImageFilter.MinFilter(17))) > 0
        noise = np.random.default_rng(4).integers(0, 256, mask.size[::-1]).astype("uint8")
        grain = np.array(Image.fromarray(noise).filter(ImageFilter.GaussianBlur(5))).astype(float)
        mask = np.array(mask) > 0
        cell[:] = (255, 0, 255)
        cell[mask] = ASH
        cell[mask & ~inner & (grain > np.quantile(grain, 0.65))] = THIN
    Image.fromarray(a).save(out)


if __name__ == "__main__":
    main()
