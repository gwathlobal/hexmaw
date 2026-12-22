#!/usr/bin/env python3
"""Add new props or decals to a strip the game draws, leaving its old frames exactly as they are.

    tools/append_strip.py data/sprites/props/props /tmp/lair/props/new --columns 64
    tools/append_strip.py data/sprites/decals/decals /tmp/lair/decals/new

NEW is a strip tools/assemble_props.py wrote and tools/restyle.py --house has been over (put it in a
folder named as the strip's own, since the house rule goes by path): making the whole strip again from
its sheets shifts the old frames by a pixel here and there, and restyling them twice darkens their
outlines. Each new picture is centred in one of the strip's cells, standing on its bottom; one the
strip already has is replaced in place (with as many frames), and taller ones grow every cell upward. With --columns the strip is laid out in
rows of that many cells, read left to right from the top (the index's :columns, which the prop pool's
shader reads): one row of the props would be wider than the 16384 pixels a graphics card takes.
"""
import argparse
import re
from pathlib import Path

from PIL import Image

LIMIT = 16384


def field(text, name, default=None):
    m = re.search(r":%s (\d+)" % name, text)
    return int(m.group(1)) if m else default


def read(stem):
    text = Path(stem + ".lisp").read_text()
    cw, ch, gap = field(text, "cell-width"), field(text, "cell-height"), field(text, "gap", 0)
    count = field(text, "frames")
    columns = field(text, "columns", count)
    img = Image.open(stem + ".png").convert("RGBA")
    cells = []
    for i in range(count):
        x, y = (i % columns) * (cw + gap), (i // columns) * ch
        cells.append(img.crop((x, y, x + cw, y + ch)))
    props = [(m.group(1), int(m.group(2)), int(m.group(3)), m.group(4).split())
             for m in re.finditer(r'\("([^"]+)" (\d+) (\d+)([^)]*)\)', text)]
    return text, cw, ch, columns if columns < count else None, cells, props


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("strip", help="the game's strip, without extension")
    ap.add_argument("new", nargs="*", help="strips to add, without extension; none just lays the strip out again")
    ap.add_argument("--columns", type=int, help="cells a row (the strip's own by default)")
    args = ap.parse_args()

    text, cw, ch, columns, cells, props = read(args.strip)
    columns = args.columns or columns
    for stem in args.new:
        _, nw, nh, _, ncells, nprops = read(stem)
        if nh > ch:                     # taller than the strip's cells: they grow upward
            grown = [Image.new("RGBA", (cw, nh)) for _ in cells]
            for new, old in zip(grown, cells):
                new.paste(old, (0, nh - ch))
            cells, ch = grown, nh
        for name, first, count, rest in nprops:
            frames = []
            for img in ncells[first:first + count]:
                box = img.getbbox()
                if box[2] - box[0] > cw or nh - box[1] > ch:
                    raise SystemExit(f"{name} is {box[2] - box[0]} x {nh - box[1]}, the strip's cells {cw} x {ch}")
                cell = Image.new("RGBA", (cw, ch))
                # Its cell's middle on this strip's middle, its bottom on the bottom.
                cell.paste(img.crop((box[0], 0, box[2], nh)), ((cw - nw) // 2 + box[0], ch - nh))
                frames.append(cell)
            old = next((p for p in props if p[0] == name), None)
            if old and old[2] == count:
                cells[old[1]:old[1] + count] = frames
                props[props.index(old)] = (name, old[1], count, rest)
                print(f"{name}: replaced, frame {old[1]}")
                continue
            if old:
                raise SystemExit(f"{name} has {old[2]} frames in the strip and {count} now")
            props.append((name, len(cells), count, rest))
            print(f"{name}: frame {len(cells)}")
            cells.extend(frames)

    per = columns or len(cells)
    rows = -(-len(cells) // per)
    if per * cw > LIMIT:
        raise SystemExit(f"{per * cw} pixels wide, over {LIMIT}: give --columns")
    out = Image.new("RGBA", (per * cw, rows * ch))
    for i, cell in enumerate(cells):
        out.paste(cell, ((i % per) * cw, (i // per) * ch))
    out.save(args.strip + ".png")
    listed = "\n          ".join('("%s" %d %d%s)' % (n, f, c, "".join(" " + r for r in rest)) for n, f, c, rest in props)
    wrap = f" :columns {per} :rows {rows}\n" if columns else ""
    Path(args.strip + ".lisp").write_text(
        text.splitlines()[0] + "\n"
        f'(:image "{Path(args.strip).name}.png"\n :cell-width {cw} :cell-height {ch} :gap 0\n :frames {len(cells)}\n'
        f"{wrap} :props ({listed}))\n")
    print(f"{args.strip}.png: {out.width} x {out.height}, {len(cells)} frames")


if __name__ == "__main__":
    main()
