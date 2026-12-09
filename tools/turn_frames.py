#!/usr/bin/env python3
"""Turn every frame of a strip a quarter at a time, for things that tumble.

    tools/turn_frames.py STRIP OUT [--turns 4] [--frames 4,5,6]

STRIP and OUT are paths without extension: STRIP.png and STRIP.lisp as tools/slice_frames.py
writes them. Each frame becomes TURNS frames (4: 0, 90, 180 and 270 degrees, clockwise), each in a
square cell as wide as the frame's longer side so every turn fits, the picture centred in it; --frames keeps only those frames of STRIP (from 0). Turns
of a quarter are exact on the pixel grid: no pixel is blended or lost. The firestorm's debris
(firestorm-look.lisp) shows piece N's frames 4N to 4N + 3 in turn.
"""

import argparse
import re
from pathlib import Path

from PIL import Image


def read_index(path):
    text = Path(path).read_text()
    def number(key):
        return int(re.search(r":%s (\d+)" % key, text).group(1))
    return number("cell-width"), number("cell-height"), number("gap"), number("frames")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("strip")
    ap.add_argument("out")
    ap.add_argument("--turns", type=int, default=4, choices=(2, 4))
    ap.add_argument("--frames", help="comma-separated frames of STRIP to keep, from 0 (default: all)")
    args = ap.parse_args()
    width, height, gap, frames = read_index(args.strip + ".lisp")
    strip = Image.open(args.strip + ".png").convert("RGBA")
    side = max(width, height)
    kept = [int(f) for f in args.frames.split(",")] if args.frames else list(range(frames))
    count = len(kept) * args.turns
    out = Image.new("RGBA", (count * side + (count - 1) * gap, side), (0, 0, 0, 0))
    step = 4 // args.turns
    k = 0
    for f in kept:
        x = f * (width + gap)
        frame = strip.crop((x, 0, x + width, height))
        for t in range(args.turns):
            turned = frame.rotate(-90 * step * t, expand=True)
            cell = Image.new("RGBA", (side, side), (0, 0, 0, 0))
            cell.paste(turned, ((side - turned.width) // 2, (side - turned.height) // 2))
            out.paste(cell, (k * (side + gap), 0))
            k += 1
    out_png = Path(args.out + ".png")
    out_png.parent.mkdir(parents=True, exist_ok=True)
    out.save(out_png)
    Path(args.out + ".lisp").write_text(
        ";;; Written by tools/turn_frames.py from %s.png; do not edit.\n"
        "(:image \"%s\"\n :cell-width %d :cell-height %d :gap %d\n :frames %d)\n"
        % (Path(args.strip).name, out_png.name, side, side, gap, count))
    print("%s: %d frames of %dx%d px" % (out_png, count, side, side))


if __name__ == "__main__":
    main()
