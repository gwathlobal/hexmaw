#!/usr/bin/env python3
"""Make the spellforge altar's texture atlas (src/forge-altar.lisp) from its generated panels.

    tools/make_forge_atlas.py OUT --front F --top T --side S --back B --pillar P --ring R --bar X0 Y0 X1 Y1

Each panel is box-filtered to the size its face has at 64 texels a metre (the sizes below, which
must match *FORGE-BODY*, *FORGE-PILLARS* and *FORGE-RING*), put on the house palette, and packed
into OUT.png; OUT.lisp gives each region as (X Y W H) in texels from the atlas's bottom left, as
the game reads them. A texel of a rune's ember-red groove gets alpha 128, which the game makes
glow; the floor ring's magenta background alpha 0, which it cuts away; the rest 255.
The pillars' caps are cut from the top panel's stone rim; the iron lip's texture from the front
panel's painted bar (--bar X0 Y0 X1 Y1, in the front panel's pixels), which is then painted out of
the mouth.
"""
import argparse
import os
import sys
from collections import deque

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
import pixelart  # noqa: E402

TPM = 64  # texels a metre


def px(metres):
    return int(round(metres * TPM))


def fit(img, w, h, crop=None):
    """IMG cropped to CROP (a box) or to W:H about its middle, then box-filtered to W x H."""
    img = img.convert("RGB")
    if crop:
        img = img.crop(crop)
    else:
        iw, ih = img.size
        if iw / ih > w / h:
            cw = int(ih * w / h)
            img = img.crop(((iw - cw) // 2, 0, (iw - cw) // 2 + cw, ih))
        else:
            ch = int(iw * h / w)
            img = img.crop((0, (ih - ch) // 2, iw, (ih - ch) // 2 + ch))
    return img.resize((w, h), Image.BOX)


def ember_mask(rgb):
    a = np.asarray(rgb).astype(np.int32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    return (r > 130) & (r > g * 1.55) & (r > b * 1.7)


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("out")
    p.add_argument("--front", required=True)
    p.add_argument("--top", required=True)
    p.add_argument("--side", required=True)
    p.add_argument("--pillar", required=True)
    p.add_argument("--pillar-crop", type=float, default=0.47, help="Share of the pillar panel's width kept, about its middle.")
    p.add_argument("--ring")
    p.add_argument("--back", required=True)
    p.add_argument("--bar", type=int, nargs=4, required=True, metavar=("X0", "Y0", "X1", "Y1"))
    p.add_argument("--mouth-seed", type=int, nargs=2, default=(862, 450), metavar=("X", "Y"),
                   help="A pixel inside the front panel's mouth.")
    p.add_argument("--mouth-dark", type=int, default=45, help="The mouth's pixels: R + G + B under this.")
    p.add_argument("--palette", default="art/style/palette.txt")
    a = p.parse_args()

    palette = pixelart.read_palette(a.palette)
    body_w, body_d, body_h = 1.8, 1.1, 0.95
    pillar_s, pillar_h = 0.36, 1.2
    ring = 2.55
    lip_w, lip_t, lip_len = 1.0, 0.09, 0.27
    cavity_w, cavity_h = 1.5, 0.55

    regions = {}
    pieces = []

    def add(name, img, glow=True, key=None, cut=None):
        pieces.append((name, img, glow, key, cut))

    front = Image.open(a.front).convert("RGB")
    # The bar painted across the mouth is painted out, and the mouth's black is cut away (alpha 0),
    # so the fangs stand as cut-outs in front of the cavity the game builds behind them, and the
    # real lip lies in it. The cut is the dark region round the mouth's middle (--mouth-seed).
    x0, y0, x1, y1 = a.bar
    painted = front.copy()
    dark = front.getpixel(((x0 + x1) // 2, y0 - 30))
    painted.paste(dark, (x0 - 4, y0 - 4, x1 + 4, y1 + 4))
    shade = np.asarray(painted).astype(int).sum(2)
    cut = np.zeros(shade.shape, bool)
    sx, sy = a.mouth_seed
    cut[sy, sx] = True
    todo = deque([(sy, sx)])
    while todo:
        cy, cx = todo.popleft()
        for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1)):
            if 0 <= ny < shade.shape[0] and 0 <= nx < shade.shape[1] and not cut[ny, nx] and shade[ny, nx] < a.mouth_dark:
                cut[ny, nx] = True
                todo.append((ny, nx))
    mouth_img = Image.fromarray((cut * 255).astype(np.uint8))
    add("front", fit(painted, px(body_w), px(body_h)), cut=fit(mouth_img.convert("RGB"), px(body_w), px(body_h)))
    ys, xs = np.where(cut)
    fw, fh = front.size
    # The mouth's box on the face, in metres from the face's middle (x) and foot (y), a texel out.
    mouth = ((xs.min() / fw - 0.5) * body_w - 1 / TPM, (1 - ys.max() / fh) * body_h - 1 / TPM,
             (xs.max() / fw - 0.5) * body_w + 1 / TPM, (1 - ys.min() / fh) * body_h + 1 / TPM)
    add("top", fit(Image.open(a.top), px(body_w), px(body_d)))
    add("side", fit(Image.open(a.side), px(body_d), px(body_h)))
    pil = Image.open(a.pillar)
    keep = int(pil.width * a.pillar_crop)
    add("pillar", fit(pil, px(pillar_s), px(pillar_h), crop=((pil.width - keep) // 2, 0, (pil.width + keep) // 2, pil.height)))
    add("back", fit(Image.open(a.back), px(body_w), px(body_h)))
    top = Image.open(a.top)
    add("cap", fit(top, px(pillar_s), px(pillar_s), crop=(0, 0, top.height // 6, top.height // 6)), glow=False)
    # The lip's face is the painted bar itself; its other faces a plain stretch of it.
    add("lip", fit(front, px(lip_w), px(lip_t), crop=tuple(a.bar)), glow=False)
    # Its top and ends: the bar's own texels, its rivet rows tiled, not stretched.
    bar = fit(front, px(lip_w), px(lip_t), crop=tuple(a.bar))
    top_img = Image.new("RGB", (px(lip_w), px(lip_len)))
    for ty in range(0, px(lip_len), px(lip_t)):
        top_img.paste(bar, (0, ty))
    add("iron", top_img, glow=False)
    # The cavity behind the fangs: the back panel's plain lower courses, darkened and greyed.
    back = Image.open(a.back).convert("RGB")
    plain = fit(back, px(cavity_w), px(cavity_h), crop=(0, back.height * 2 // 3, back.width, back.height))
    c = np.asarray(plain).astype(float)
    c = (c * 0.6 + c.mean(2, keepdims=True) * 0.4) * 0.3
    add("cavity", Image.fromarray(c.astype(np.uint8)), glow=False)
    if a.ring:
        add("ring", fit(Image.open(a.ring), 2 * px(ring), 2 * px(ring)), key="magenta")

    # Packed in rows, widest first, into a square power of two.
    size = 512
    atlas = np.zeros((size, size, 4), np.uint8)
    x = y = row = 0
    for name, img, glow, key, cut in sorted(pieces, key=lambda t: -t[1].height):
        w, h = img.size
        if x + w > size:
            x, y, row = 0, y + row, 0
        rgb = np.asarray(img.convert("RGB")).copy()
        alpha = np.full((h, w), 255, np.uint8)
        if cut is not None:
            alpha[np.asarray(cut)[..., 0] >= 128] = 0
        if key == "magenta":
            r, g, b = rgb[..., 0].astype(int), rgb[..., 1].astype(int), rgb[..., 2].astype(int)
            # Magenta and the pinkish fringe it leaves round the ring.
            alpha[(r + b) / 2 - g > 70] = 0
        glowing = ember_mask(rgb) if glow else np.zeros((h, w), bool)
        rgba = np.dstack([rgb, np.where(alpha > 0, 255, 0).astype(np.uint8)])
        q = np.asarray(pixelart.quantize_to_palette(Image.fromarray(rgba, "RGBA"), palette)).copy()
        q[..., 3] = np.where(alpha == 0, 0, np.where(glowing, 128, 255))
        atlas[y:y + h, x:x + w] = q
        regions[name] = (x, size - (y + h), w, h)
        x += w
        row = max(row, h)

    Image.fromarray(atlas, "RGBA").save(a.out + ".png")
    with open(a.out + ".lisp", "w") as f:
        f.write(";; Made by tools/make_forge_atlas.py: each region (X Y W H) in texels from the bottom left.\n")
        f.write("(:size (%d %d)\n :mouth (%.3f %.3f %.3f %.3f)\n :regions (" % ((size, size) + mouth))
        f.write("\n            ".join(":%s (%d %d %d %d)" % ((n,) + regions[n]) for n in sorted(regions)))
        f.write("))\n")
    print("wrote %s.png and .lisp: %s" % (a.out, ", ".join("%s %dx%d" % (n, r[2], r[3]) for n, r in sorted(regions.items()))))


if __name__ == "__main__":
    main()
