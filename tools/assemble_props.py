#!/usr/bin/env python3
"""Make the props' strip (src/props.lisp) from a sheet sliced at full size.

    python3 tools/slice_frames.py art/props/sheet-1.png /tmp/props --pixel 1 --filter box --anchor bottom all:12
    tools/assemble_props.py /tmp/props/all data/sprites/props/props \\
        urn=0.8 amphora=1.2 ... brazier=0.95 ... --flame art/torch/strips/flame --flame-on brazier

Each NAME=HEIGHT takes the next frame of the sliced strip, crops it to what is drawn, and scales it
(averaging) so it stands HEIGHT metres at 64 pixels a metre; a name of "-" skips a frame. With
--flame, the prop named by --flame-on gets the torch's flame strip, scaled to the same density
times --flame-scale, laid on its top (or, NAME@FRAC, with its foot FRAC of its height up from its
bottom: a hanging fire basket's coals), as many frames as the flame has (the torch's way,
tools/overlay_strip.py). The strip has one row of cells, all the props' size, no gaps, each prop
centred and standing on its cell's bottom; the .lisp index names each prop's first frame, how
many it has, how far its picture reaches either side of its middle, and how tall it is, in metres. Several sliced strips joined by commas are read one after another (the cave props'
sheet after the dungeon's). --flip NAME stores a prop upside down (one that hangs from a ceiling,
src/props.lisp draws it from its point down). Run tools/restyle.py --house on the PNG after.
"""
import argparse
import re
from pathlib import Path

from PIL import Image

PPM = 64


def read_strip(stem):
    stem = Path(stem)
    text = stem.with_suffix(".lisp").read_text()
    info = {k: int(v) for k, v in re.findall(r":(cell-width|cell-height|gap|frames) (\d+)", text)}
    img = Image.open(stem.with_suffix(".png")).convert("RGBA")
    w, h, gap = info["cell-width"], info["cell-height"], info.get("gap", 0)
    return [img.crop((i * (w + gap), 0, i * (w + gap) + w, h)) for i in range(info["frames"])]


def solid(img):
    """IMG with alpha made 0 or 255."""
    a = img.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
    img = img.copy()
    img.putalpha(a)
    return img


def scaled(img, factor):
    """IMG scaled by FACTOR, averaging colour over the drawn pixels only."""
    w, h = max(1, round(img.width * factor)), max(1, round(img.height * factor))
    # Premultiply, so transparent pixels' colour doesn't bleed into the edge.
    r, g, b, a = img.split()
    pre = Image.merge("RGBA", [Image.composite(c, Image.new("L", img.size, 0), a) for c in (r, g, b)] + [a])
    small = pre.resize((w, h), Image.BOX)
    px = small.load()
    out = Image.new("RGBA", (w, h))
    o = out.load()
    for y in range(h):
        for x in range(w):
            cr, cg, cb, ca = px[x, y]
            if ca >= 128:
                o[x, y] = (min(255, cr * 255 // ca), min(255, cg * 255 // ca), min(255, cb * 255 // ca), 255)
    return out


def muted(img, sat, val):
    """IMG with its saturation and value scaled by SAT and VAL."""
    a = img.getchannel("A")
    h, s, v = img.convert("RGB").convert("HSV").split()
    s = s.point(lambda x: min(255, round(x * sat)))
    v = v.point(lambda x: min(255, round(x * val)))
    out = Image.merge("HSV", (h, s, v)).convert("RGB").convert("RGBA")
    out.putalpha(a)
    return out


def runs(img, least=10):
    """The things in IMG with empty columns between them, from the left, each cropped to what is drawn;
    a sliver under LEAST pixels wide is dropped."""
    a = img.getchannel("A")
    drawn = [a.crop((x, 0, x + 1, img.height)).getbbox() is not None for x in range(img.width)] + [False]
    out, start = [], None
    for x, d in enumerate(drawn):
        if d and start is None:
            start = x
        elif not d and start is not None:
            if x - start >= least:
                part = img.crop((start, 0, x, img.height))
                out.append(part.crop(part.getbbox()))
            start = None
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("strip", help="the sliced sheet's strip, without extension; several, joined by commas, follow on")
    ap.add_argument("out", help="the props' strip to write, without extension")
    ap.add_argument("props", nargs="+", help="NAME=HEIGHT for each frame in turn, or -")
    ap.add_argument("--flame", help="the torch's flame strip, without extension")
    ap.add_argument("--flame-on", action="append", default=[], metavar="NAME[@FRAC][:STRIP][*SCALE]",
                    help="a prop the flame burns on (brazier by default): on its top, or with FRAC with its foot "
                         "that share of the picture's height up from its bottom; STRIP a flame strip of its own "
                         "(a recoloured one) in place of --flame's; SCALE times --flame-scale for this prop")
    ap.add_argument("--flame-density", type=float, default=135.0, help="the flame strip's pixels a metre")
    ap.add_argument("--flame-scale", type=float, default=1.0)
    ap.add_argument("--flame-sink", type=float, default=0.3, help="how far into the prop's top the flame's foot goes, of its height")
    ap.add_argument("--flame-behind", action="append", default=[], metavar="NAME",
                    help="lay NAME's flame behind its picture rather than over it: a bowl's rim and coals hide its foot")
    ap.add_argument("--flip", action="append", default=[], metavar="NAME",
                    help="store NAME upside down: one that hangs from a ceiling, drawn root up, its root on the cell's bottom")
    ap.add_argument("--mute", action="append", default=[], metavar="NAME=SAT,VAL",
                    help="scale NAME's saturation and value, before the palette (the generator's clay came out bright)")
    ap.add_argument("--mirror", action="append", default=[], metavar="NAME=NEW",
                    help="add a copy of NAME turned left to right, as NEW")
    ap.add_argument("--split", action="append", default=[], metavar="NAME=A,B,...",
                    help="cut NAME, a row of things, at the empty columns between them into A, B, ... from the left, "
                         "each a picture of its own at NAME's scale (a kind's :ROW stands them side by side)")
    args = ap.parse_args()
    splits = dict(s.split("=") for s in args.split)

    frames = [f for stem in args.strip.split(",") for f in read_strip(stem)]
    pictures = []   # (name, [images])
    for frame, spec in zip(frames, args.props):
        if spec == "-":
            continue
        name, height = spec.split("=")
        frame = solid(frame)
        pieces = [(name, frame.crop(frame.getbbox()))]
        factor = float(height) * PPM / pieces[0][1].height
        if name in splits:
            pieces = list(zip(splits[name].split(","), runs(pieces[0][1])))
        for piece, part in pieces:
            img = solid(scaled(part, factor))
            for m in args.mute:
                who, factors = m.split("=")
                if who == name:
                    sat, val = (float(f) for f in factors.split(","))
                    img = muted(img, sat, val)
            pictures.append((piece, [img]))

    if args.flame:
        factor = PPM / args.flame_density * args.flame_scale

        def flame_strip(stem, scale=1.0):
            return [solid(scaled(f.crop(f.getbbox() or (0, 0, f.width, f.height)), factor * scale))
                    for f in (solid(g) for g in read_strip(stem))]

        strips = {}
        burning, own = {}, {}
        for on in (args.flame_on or ["brazier"]):
            on, _, scale = on.partition("*")
            on, _, stem = on.partition(":")
            name, _, frac = on.partition("@")
            burning[name] = float(frac) if frac else None
            key = (stem or args.flame, float(scale or 1.0))
            if key not in strips:
                strips[key] = flame_strip(*key)
            own[name] = strips[key]
        for i, (name, imgs) in enumerate(pictures):
            if name not in burning:
                continue
            flames = own[name]
            base = imgs[0]
            fh = max(f.height for f in flames)
            fw = max(f.width for f in flames)
            if burning[name] is None:
                # The base's top: its highest drawn row in its middle third.
                third = base.width // 3
                top = min(y for y in range(base.height) for x in range(third, 2 * third) if base.getpixel((x, y))[3])
                # Behind a bowl's rim half as deep, so the flame's bright foot shows over it.
                sink = round(fh * args.flame_sink * (0.5 if name in args.flame_behind else 1.0))
            else:
                top = round(base.height * (1 - burning[name]))
                sink = 0
            w = max(base.width, fw)
            h = base.height + max(0, fh - sink - top)
            out = []
            for f in flames:
                img = Image.new("RGBA", (w, h))
                fy = h - base.height + top + sink - f.height
                at = ((w - base.width) // 2, h - base.height)
                if name in args.flame_behind:
                    # In a bowl: the flame first, the bowl over it, so its rim and coals hide the foot.
                    img.alpha_composite(f, ((w - f.width) // 2, fy))
                    img.alpha_composite(base, at)
                else:
                    img.alpha_composite(base, at)
                    img.alpha_composite(f, ((w - f.width) // 2, fy))
                out.append(img)
            pictures[i] = (name, out)

    # One that hangs is stored upside down, after its flame is laid on.
    pictures = [(name, [img.transpose(Image.FLIP_TOP_BOTTOM) for img in imgs] if name in args.flip else imgs)
                for name, imgs in pictures]

    for m in args.mirror:
        name, new = m.split("=")
        pictures.append((new, [img.transpose(Image.FLIP_LEFT_RIGHT) for img in dict(pictures)[name]]))

    cw = max(img.width for _, imgs in pictures for img in imgs)
    ch = max(img.height for _, imgs in pictures for img in imgs)
    total = sum(len(imgs) for _, imgs in pictures)
    sheet = Image.new("RGBA", (cw * total, ch))
    index = []
    k = 0
    for name, imgs in pictures:
        # Its widest frame's half-width in metres (64 px a metre, centred), for keeping it off walls.
        half = 0.0
        for img in imgs:
            box = img.getchannel("A").point(lambda a: 255 if a >= 128 else 0).getbbox()
            if box:
                half = max(half, img.width / 2 - box[0], box[2] - img.width / 2)
        tall = max(img.height for img in imgs)
        index.append((name, k, len(imgs), round(half / 64.0, 3), round(tall / 64.0, 3)))
        for img in imgs:
            sheet.alpha_composite(img, (k * cw + (cw - img.width) // 2, ch - img.height))
            k += 1
    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out.with_suffix(".png"))
    props = "\n          ".join(f'("{n}" {first} {count} {half} {tall})' for n, first, count, half, tall in index)
    out.with_suffix(".lisp").write_text(
        f";;; Written by tools/assemble_props.py from {Path(args.strip).name}; do not edit.\n"
        f'(:image "{out.name}.png"\n :cell-width {cw} :cell-height {ch} :gap 0\n :frames {total}\n'
        f" :props ({props}))\n")
    for name, first, count, half, tall in index:
        print(f"{name}: frame {first}, {count} frame(s), {half} m either side, {tall} m tall")
    print(f"{out.with_suffix('.png')}: {cw} x {ch} cells, {total} frames")


if __name__ == "__main__":
    main()
