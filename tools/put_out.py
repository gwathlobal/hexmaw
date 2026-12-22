#!/usr/bin/env python3
"""Draw a lit prop put out: its first frame in the props' strip with its flame and lit panes gone dark.

    tools/put_out.py data/sprites/props/props lantern /tmp/lair/props/out && tools/append_strip.py data/sprites/props/props /tmp/lair/props/out

Writes NAME-out as a strip of one frame, for tools/append_strip.py; the game shows it while the prop is
put out (SET-PROP-LIT, src/props.lisp). Lit is any texel bluer than it is red, or nearly white, in the
top 45% of the picture."""
import argparse
import colorsys

from PIL import Image

from append_strip import read
from pixelart import quantize_to_palette, read_palette


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("strip")
    ap.add_argument("name")
    ap.add_argument("out", help="the strip to write, without extension")
    args = ap.parse_args()
    _, cw, ch, _, cells, props = read(args.strip)
    _, first, _, rest = next(p for p in props if p[0] == args.name)
    im = cells[first]
    top, bottom = im.getbbox()[1], im.getbbox()[3]
    px = im.load()
    for y in range(top, top + round(0.45 * (bottom - top))):
        for x in range(cw):
            r, g, b, a = px[x, y]
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if a > 127 and (b > r + 12 or v > 0.6):
                r, g, b = colorsys.hsv_to_rgb(0.62, min(s, 0.2), v * 0.2 + 0.03)
                px[x, y] = (int(255 * r), int(255 * g), int(255 * b), 255)
    alpha = im.getchannel("A")
    im = quantize_to_palette(im.convert("RGB"), read_palette("art/style/palette.txt")).convert("RGBA")
    im.putalpha(alpha)
    im.save(args.out + ".png")
    open(args.out + ".lisp", "w").write(
        f';;; Written by tools/put_out.py; do not edit.\n(:image "{args.name}-out.png"\n :cell-width {cw} :cell-height {ch} :gap 0\n'
        f' :frames 1\n :props (("{args.name}-out" 0 1 {" ".join(rest)})))\n')


if __name__ == "__main__":
    main()
