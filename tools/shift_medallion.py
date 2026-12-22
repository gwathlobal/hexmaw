#!/usr/bin/env python3
"""Move a floor's picture (the medallion, the wyrm's spiral) half a tile both ways, its flags left alone.

  tools/shift_medallion.py data/textures/floor-medallion.png data/textures/floor-flags.png data/textures/floor-medallion-corner.png

PICTURE is a tile of FLOOR with a picture laid in its middle. In an even-sized block the middle is a
corner of the 4 m grid, so there the picture has to lie on the tile's corner. Moving the whole tile
moved the flags too, and they were cut where the picture's cells met the plain floor round them; this
takes the picture alone (what differs from the floor, and whatever that encloses) and lays it, moved,
on the floor as it lies everywhere else."""
import sys
import numpy as np
from PIL import Image, ImageDraw

if len(sys.argv) != 4:
    sys.exit(__doc__)
picture, floor = (np.array(Image.open(p).convert('RGB')) for p in sys.argv[1:3])
if picture.shape != floor.shape:
    sys.exit('The picture and the floor must be one size.')
differs = Image.fromarray(((picture != floor).any(2) * 255).astype('uint8')).copy()   # fromarray's own is read-only: a fill is lost
ImageDraw.floodfill(differs, (0, 0), 128)       # the floor outside it; what is left at 0 is enclosed
mask = np.array(differs) != 128
if mask.all() or not mask.any():
    sys.exit('No picture on a floor there: the two are the same, or nothing of the floor shows at the corner.')
half = (picture.shape[0] // 2, picture.shape[1] // 2)
out = floor.copy()
moved = np.roll(mask, half, (0, 1))
out[moved] = np.roll(picture, half, (0, 1))[moved]
Image.fromarray(out).save(sys.argv[3])
