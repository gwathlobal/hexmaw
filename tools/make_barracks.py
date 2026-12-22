#!/usr/bin/env python3
"""make_barracks.py: what the town's barracks needs made from its two generated pictures.

    tools/make_barracks.py stove art/town/barracks-1.png OUT.png
    tools/make_barracks.py bedroll art/textures/bedding-1.png data/textures/bedroll.png
    tools/make_barracks.py bedding art/textures/bedding-1.png data/textures/bedding.png data/textures/bedding-side.png data/textures/bunk.png

STOVE writes the sheet with the stove's steam and the collar for a pipe painted out: steam that hangs still looked
stuck on, and a pipe behind the stove, a real post up to the roof, looked wrong beside a picture that turns. BEDDING
makes a 4 m tile of beds seen from above, each 1 by 2 m, the four of the picture in one row and again in the next,
two along, so no two beds a town has near each other are alike. A bed's west side must be 0.3125 m past a metre in x
and its south end, its head, 1.3125 m past an even number in z: half a metre off the grid, nudged 0.1875 off the
walls. The BUNK, in the room's other corner, has a tile of its own, the fourth bed's, its head 1.6875 m past an even
number in z. And their sides, a metre tall: from 0.25 m a board, over it the sacking mattress to 0.5, so a bunk's two beds,
a metre apart, share it. BEDROLL is the second bed alone, darker, for a camp's
(laid on each box its own way, so it needs no place). Follow with tools/restyle.py --palette art/style/palette.txt.
"""
import sys

import numpy as np
from PIL import Image, ImageDraw

MAGENTA = (255, 0, 255)
# In thirds of the sheet's pixels: the steam over the pot, and the collar above and below the pot's handle.
STEAM = [(200, 150), (486, 150), (486, 521), (400, 519), (330, 524), (270, 540), (200, 560)]
COLLAR = [[(484, 440), (676, 440), (676, 584), (655, 575), (626, 570), (612, 546), (580, 533), (530, 523), (484, 518)],
          [(676, 646), (652, 652), (646, 674), (635, 682), (635, 738), (676, 738)]]


def stove(src, out):
    im = Image.open(src).convert("RGB")
    draw = ImageDraw.Draw(im)
    for outline in [STEAM] + COLLAR:
        draw.polygon([(x / 3, y / 3) for x, y in outline], fill=MAGENTA)
    im.save(out)


def bedding(src, top, side, bunk):
    im = Image.open(src).convert("RGB")
    beds = [im.crop((round(im.width * k / 4), 0, round(im.width * (k + 1) / 4), im.height)).resize((64, 128), Image.BOX)
            for k in range(4)]
    tile = Image.new("RGB", (256, 256))
    for row in range(2):
        for k in range(4):
            tile.paste(beds[(k + 2 * row) % 4], (k * 64, row * 128))
    a = np.roll(np.array(tile), (20, 44), (1, 0))                # where the beds stand (the image's top is south)
    a = (a * 0.85).astype("uint8")
    Image.fromarray(a).save(top)
    a = np.roll(np.array(beds[3]), (20, 20), (1, 0))
    Image.fromarray((a * 0.85).astype("uint8")).save(bunk)
    # The mattress's edge, from the bare sacking of the fourth bed, bulging: lit above, dark below.
    sack = np.array(beds[3].crop((0, 40, 64, 50))).astype(float)
    rim = np.array([1.1, 1.05, 1.0, 0.95, 0.9, 0.85, 0.75, 0.65, 0.5, 0.35])[:, None, None]
    out = np.zeros((64, 64, 3))
    out[:] = (30, 24, 20)
    out[32:42] = sack * rim * 0.85
    grain = np.random.default_rng(3).random((6, 16)).repeat(4, 1)[:, :, None]
    board = np.array([86, 60, 40]) * (0.8 + 0.3 * grain)
    out[42:48] = board * np.array([1.25, 1, 1, 0.95, 0.8, 0.4])[:, None, None]
    Image.fromarray(out.clip(0, 255).astype("uint8")).save(side)


def bedroll(src, out):
    im = Image.open(src).convert("RGB")
    bed = im.crop((im.width // 4, 0, im.width // 2, im.height)).resize((64, 128), Image.BOX)
    Image.fromarray((np.array(bed) * 0.8).astype("uint8")).save(out)


if __name__ == "__main__":
    {"stove": stove, "bedroll": bedroll, "bedding": bedding}[sys.argv[1]](*sys.argv[2:])
