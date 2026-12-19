#!/usr/bin/env python3
"""Write the texels of sprite frames for the game to extrude into texel cubes (VOXEL-WEAPON,
src/forging.lisp): the weapons laid on the forge's lip while they are enchanted.

    tools/make_voxels.py OUT_DIR NAME=STRIP[:FRAME] ...

STRIP is a strip without its extension (<strip>.png and the .lisp index tools/slice_frames.py and
the draw tools write); FRAME, by default 0, the cell taken. Writes OUT_DIR/NAME.lisp: the cell's
width and height and each texel at least half opaque, (X Y R G B), X from the left, Y from the
bottom, colours 0 to 1.

    tools/make_voxels.py data/sprites/voxels sword=data/sprites/pickups/loot-sword spear=data/sprites/pickups/loot-spear maul=data/sprites/pickups/loot-maul shield=data/sprites/icons/weapons:8
"""
import os
import re
import sys

from PIL import Image


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for spec in sys.argv[2:]:
        name, strip = spec.split("=", 1)
        frame = 0
        if ":" in strip:
            strip, frame = strip.rsplit(":", 1)
            frame = int(frame)
        index = open(strip + ".lisp").read()
        get = lambda key: int(re.search(r":%s (\d+)" % key, index).group(1))
        cw, ch, gap = get("cell-width"), get("cell-height"), get("gap")
        x0 = frame * (cw + gap)
        cell = Image.open(strip + ".png").convert("RGBA").crop((x0, 0, x0 + cw, ch)).load()
        texels = []
        for y in range(ch):
            for x in range(cw):
                r, g, b, a = cell[x, y]
                if a >= 128:
                    texels.append("(%d %d %.3f %.3f %.3f)" % (x, ch - 1 - y, r / 255, g / 255, b / 255))
        with open(os.path.join(out, name + ".lisp"), "w") as f:
            f.write(";; Written by tools/make_voxels.py from %s, frame %d; do not edit.\n" % (os.path.basename(strip), frame))
            f.write("(:width %d :height %d\n :texels (%s))\n" % (cw, ch, "\n  ".join(texels)))
        print("%s: %d texels, %dx%d" % (name, len(texels), cw, ch))


if __name__ == "__main__":
    main()
