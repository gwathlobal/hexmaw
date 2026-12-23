#!/usr/bin/env python3
"""make_bookcase.py OUT.png SHEET.png [SHEET.png ...]: the `books` texture, five rows of library shelves.

Each SHEET (art/library/shelves-*.png) is 2 x 4 cells, each a stretch of shelf, books on the cell's bottom edge before a
dark back. OUT is 4.5 m by 2.5 m at 64 pixels a metre: three stretches a row, a row every half metre, no stretch twice.
Each stands LIFT pixels up, on the board a bookcase has under it (src/blueprint.lisp's BOOKCASE-BOXES). Then
tools/restyle.py --palette art/style/palette.txt OUT.png.
"""
import sys

from PIL import Image

WIDE, TALL, LIFT = 96, 32, 2
# Which of the sheets' cells stand where, from the top row down: the emptier ones apart, and none over its own like.
ORDER = [(0, 9, 4), (11, 2, 14), (7, 8, 5), (3, 12, 1), (6, 10, 13)]
SATURATION, VALUE = 0.9, 1.1


def main():
    out, sheets = sys.argv[1], sys.argv[2:]
    cells = []
    for path in sheets:
        im = Image.open(path).convert("RGB")
        w, h = im.width / 2, im.height / 4
        cells += [im.crop((round(c * w) + 5, round(r * h) + 6, round((c + 1) * w) - 5, round((r + 1) * h) - 4))
                  for r in range(4) for c in range(2)]
    back = cells[0].getpixel((cells[0].width // 2, 6))
    tex = Image.new("RGB", (3 * WIDE, 5 * TALL), back)
    for r, row in enumerate(ORDER):
        for c, n in enumerate(row):
            piece = cells[n].resize((WIDE, TALL), Image.BOX).crop((0, LIFT, WIDE, TALL))
            tex.paste(piece, (c * WIDE, r * TALL))
    h, s, v = tex.convert("HSV").split()
    tex = Image.merge("HSV", (h, s.point(lambda x: round(x * SATURATION)), v.point(lambda x: round(x * VALUE)))).convert("RGB")
    tex.save(out)
    print("%s: %d x %d" % (out, tex.width, tex.height))


if __name__ == "__main__":
    main()
