#!/usr/bin/env python3
"""Take the paint off a carved strip: every saturated pixel becomes the stone's own colour.

    tools/strip_paint.py IN.png OUT.png [--threshold 0.3]

The stone's hue and saturation are the median of the strip's unsaturated pixels (magenta, the
background, left out); a pixel with saturation at or over THRESHOLD takes them, and its brightness
is mapped into the stone's own range (its 5th to 97th percentile), so a painted sign reads as a
carved one catching the light. Magenta stays magenta, for make_texture.py --strip after. Used on
the tame three's altar (src/pantheon.lisp), whose flame, star and bolt were painted.
"""
import argparse

import numpy as np
from PIL import Image


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("input")
    ap.add_argument("output")
    ap.add_argument("--threshold", type=float, default=0.3)
    args = ap.parse_args()
    im = Image.open(args.input).convert("RGB")
    rgb = np.asarray(im).astype(float) / 255
    hsv = np.asarray(im.convert("HSV")).astype(float) / 255
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    magenta = (rgb[..., 0] > 0.78) & (rgb[..., 2] > 0.78) & (rgb[..., 1] < 0.31)
    stone = ~magenta & (s < args.threshold) & (v > 0.25)
    h0, s0 = np.median(h[stone]), np.median(s[stone])
    lo, hi = np.percentile(v[stone], 5), np.percentile(v[stone], 97)
    paint = ~magenta & (s >= args.threshold)
    out = np.stack([np.where(paint, h0, h), np.where(paint, s0, s),
                    np.where(paint, lo + (hi - lo) * np.clip(v, 0, 1), v)], -1)
    result = np.asarray(Image.fromarray((out * 255).astype("uint8"), "HSV").convert("RGB")).copy()
    result[magenta] = [255, 0, 255]
    Image.fromarray(result).save(args.output)
    print(f"{args.output}: {int(paint.sum())} pixels unpainted")


if __name__ == "__main__":
    main()
