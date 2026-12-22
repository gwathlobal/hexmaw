#!/usr/bin/env python3
"""make_worn_ring.py FLOOR.png OUT.png: a sparring ring worn into a floor (the town's training yard).

FLOOR is a 4 m floor texture (floor-flags); OUT is the same tile with a ring 2.8 m across in its middle, so on a
4 m cell's middle it shows whole and its edges run on into plain FLOOR round it, as the hall's medallion does. A
band where years of feet have gone round is paler and smoother, its joints trodden full of sand, a scuffed patch in
the middle, and round it a line of blue chalk drawn again and again and half trodden away. Follow with
tools/restyle.py --palette art/style/palette.txt. All of it from one seed, so it comes out the same.
"""
import sys

import numpy as np
from PIL import Image

PPM = 64
SAND = np.array([172, 148, 114.0])
CHALK = np.array([132, 150, 176.0])


def noise(rng, size, cell):
    """Smooth noise 0 to 1, SIZE square, its blobs CELL texels."""
    n = size // cell + 2
    grid = rng.random((n, n))
    y, x = np.mgrid[0:size, 0:size] / cell
    y0, x0 = y.astype(int), x.astype(int)
    fy, fx = y - y0, x - x0
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    return ((grid[y0, x0] * (1 - fx) + grid[y0, x0 + 1] * fx) * (1 - fy)
            + (grid[y0 + 1, x0] * (1 - fx) + grid[y0 + 1, x0 + 1] * fx) * fy)


def main():
    src, out = sys.argv[1:3]
    a = np.array(Image.open(src).convert("RGB")).astype(float)
    size = a.shape[0]
    rng = np.random.default_rng(11)
    y, x = (np.mgrid[0:size, 0:size] + 0.5 - size / 2) / PPM
    r = np.hypot(x, y) + (noise(rng, size, 20) - 0.5) * 0.16
    patchy = noise(rng, size, 9) * 0.6 + noise(rng, size, 3) * 0.4
    band = np.clip(1 - np.abs(r - 0.92) / 0.34, 0, 1)            # where they circle
    middle = np.clip(1 - r / 0.45, 0, 1) * 0.7                    # and where they meet
    wear = np.clip(np.maximum(band, middle) * 1.5 - patchy * 0.75, 0, 1)
    wear = np.round(wear * 4) / 4
    light = a.mean(axis=2, keepdims=True)
    # Sand lies in what is low (the joints), the stone's top worn smooth and pale.
    worn = SAND * (0.62 + 0.38 * np.clip(light / 110, 0, 1))
    k = wear[..., None] * np.where(light < 60, 0.85, 0.62)
    a = a * (1 - k) + worn * k
    ring = np.abs(np.hypot(x, y) - 1.36) < 0.04
    gone = noise(rng, size, 14) * 0.55 + noise(rng, size, 2) * 0.45
    chalk = ring & (gone < 0.56) & (light[..., 0] > 48)
    a[chalk] = a[chalk] * 0.4 + CHALK * 0.6
    Image.fromarray(a.clip(0, 255).astype("uint8")).save(out)


if __name__ == "__main__":
    main()
