#!/usr/bin/env python3
"""Fade a sliced cloth sprite (a tapestry) to look old: scale its saturation and brightness so their
means over the opaque pixels come to TARGET values, never brightening, and pull the hues a little
toward a muddy brown. Run tools/restyle.py --house on the result, as on any sprite.

    tools/fade_cloth.py data/sprites/banner/tapestry-tall-maw.png [--saturation 78] [--value 64]

The generator draws tapestries freshly dyed however old the prompt says they are: the tall ones
came out at a mean saturation of 110 to 135 and brightness of 74 to 85 (0-255), the descent's, the
most worn-looking, at 88 and 69."""
import argparse
import numpy as np
from PIL import Image

MUD = np.array([92.0, 74.0, 58.0])   # the muddy brown the dyes run toward


def fade(path, saturation, value, mud, blue=1.0, bright=None):
    im = Image.open(path).convert('RGBA')
    alpha = np.array(im)[..., 3]
    shown = alpha > 127
    hsv = np.array(im.convert('RGB').convert('HSV')).astype(float)
    # Blue and violet dyes, the only cold ones, gone greyer than the rest; the palest threads dirtied.
    cold = (hsv[..., 0] > 120) & (hsv[..., 0] < 215)
    hsv[..., 1][cold] *= blue
    if bright:
        over = hsv[..., 2] > bright
        hsv[..., 2][over] = bright + (hsv[..., 2][over] - bright) * 0.35
    s_scale = min(1.0, saturation / max(1.0, hsv[..., 1][shown].mean()))
    v_scale = min(1.0, value / max(1.0, hsv[..., 2][shown].mean()))
    hsv[..., 1] *= s_scale
    hsv[..., 2] *= v_scale
    rgb = np.array(Image.fromarray(hsv.clip(0, 255).astype('uint8'), 'HSV').convert('RGB')).astype(float)
    # Toward mud, in proportion to each pixel's own brightness, so darks stay dark.
    light = rgb.mean(axis=2, keepdims=True) / 255.0
    rgb = rgb * (1 - mud) + MUD * light * 2.0 * mud
    out = np.dstack([rgb.clip(0, 255), alpha]).astype('uint8')
    Image.fromarray(out, 'RGBA').save(path)
    print('%s: saturation x%.2f, value x%.2f' % (path, s_scale, v_scale))


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('images', nargs='+')
    p.add_argument('--saturation', type=float, default=78.0, help='target mean saturation, 0-255')
    p.add_argument('--value', type=float, default=64.0, help='target mean brightness, 0-255')
    p.add_argument('--mud', type=float, default=0.15, help='share of the way toward muddy brown')
    p.add_argument('--blue', type=float, default=1.0,
                   help="share of their saturation blue and violet dyes keep: an indigo cloth faded as the rest looked fresh among brown ones")
    p.add_argument('--bright', type=float, help='brightness past which threads are dirtied to a third of the excess')
    a = p.parse_args()
    for path in a.images:
        fade(path, a.saturation, a.value, a.mud, a.blue, a.bright)


if __name__ == '__main__':
    main()
