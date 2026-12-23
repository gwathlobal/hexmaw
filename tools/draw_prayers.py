#!/usr/bin/env python3
"""draw_prayers.py STRIP [--more]: the wayside chamber's scratched signs (decal `scratched-prayers`), drawn a pixel at a time.

Writes STRIP.png and STRIP.lisp, one frame at 64 pixels a metre, for tools/append_strip.py. Generated signs
(art/chamber/pasts-2.png's last cell) broke up into specks at that size, so these are drawn: travellers' knife marks,
a walker, a staff, an eye, a hand, a stair down and a stair up, and days counted; with --more, a second wall of
others. No letters. Each stroke is pale, with
a darker pixel under its lower right where the cut is deep.
"""
import sys

from PIL import Image, ImageDraw

PALE, OLD, DEEP = (150, 144, 132, 255), (118, 112, 102, 255), (70, 64, 58, 255)
W, H = 66, 52

# (tone, [polyline, ...]) each: a sign by a different hand, some older and fainter.
SIGNS = [
    (PALE, [[(6, 1), (8, 1), (9, 3), (8, 5), (6, 5), (5, 3), (6, 1)], [(7, 5), (7, 11)], [(3, 9), (7, 7), (11, 10)],
            [(7, 11), (3, 17)], [(7, 11), (11, 16), (13, 16)]]),
    (PALE, [[(20, 18), (20, 4), (22, 2), (24, 2), (25, 4), (24, 6)]]),
    (OLD, [[(33, 9), (37, 6), (43, 6), (47, 9), (43, 12), (37, 12), (33, 9)], [(39, 8), (41, 8), (41, 10), (39, 10), (39, 8)],
           [(36, 3), (35, 1)], [(40, 3), (40, 0)], [(44, 3), (45, 1)]]),
    (OLD, [[(56, 18), (53, 13), (51, 11)], [(55, 13), (54, 5)], [(57, 12), (57, 3)], [(60, 12), (60, 4)], [(62, 13), (63, 7)],
           [(56, 18), (61, 18), (62, 13)], [(55, 13), (62, 13)]]),
    (PALE, [[(2, 24), (7, 24), (7, 28), (12, 28), (12, 32), (17, 32), (17, 36), (22, 36)]]),
    (OLD, [[(30, 36), (35, 36), (35, 32), (40, 32), (40, 28), (45, 28), (45, 24), (50, 24)]]),
    (PALE, [[(x, 42), (x, 50)] for x in (4, 7, 10, 13)] + [[(2, 49), (15, 43)]]),
    (PALE, [[(x, 42), (x, 50)] for x in (21, 24, 27, 30)] + [[(19, 49), (32, 43)]]),
    (PALE, [[(x, 43), (x, 50)] for x in (38, 41)]),
    (OLD, [[(54, 30), (58, 26), (62, 30), (58, 34), (54, 30)]]),
]

# A second wall of them, so two side by side aren't a copy: days, a sun, two walkers hand in hand, an arrow up, a door.
MORE = [
    (OLD, [[(x, 2), (x, 11)] for x in (3, 6, 9, 12)] + [[(1, 10), (14, 3)]]),
    (OLD, [[(x, 3), (x, 11)] for x in (20, 23, 26, 29)] + [[(18, 9), (31, 4)]]),
    (OLD, [[(x, 2), (x, 10)] for x in (37, 40, 43, 46)] + [[(35, 10), (48, 3)]]),
    (OLD, [[(54, 3), (54, 11)]]),
    (PALE, [[(8, 20), (10, 20), (11, 22), (10, 24), (8, 24), (7, 22), (8, 20)], [(9, 24), (9, 31)], [(5, 28), (9, 26), (15, 29)],
            [(9, 31), (6, 38)], [(9, 31), (12, 38)]]),
    (PALE, [[(19, 24), (21, 24), (21, 27), (19, 27), (19, 24)], [(20, 27), (20, 33)], [(15, 29), (20, 29), (23, 31)],
            [(20, 33), (18, 38)], [(20, 33), (22, 38)]]),
    (PALE, [[(34, 39), (34, 20)], [(30, 25), (34, 19), (38, 25)]]),
    (OLD, [[(47, 39), (47, 27), (50, 23), (54, 23), (57, 27), (57, 39), (47, 39)], [(54, 32), (54, 33)]]),
]


def main():
    stem = sys.argv[1]
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    signs, sign = (MORE, "scratched-prayers-2") if "--more" in sys.argv else (SIGNS, "scratched-prayers")
    for _, lines in signs:
        for line in lines:
            d.line([(x + 1, y + 1) for x, y in line], fill=DEEP)
    for tone, lines in signs:
        for line in lines:
            d.line(line, fill=tone)
    im.save(stem + ".png")
    name = stem.rsplit("/", 1)[-1]
    with open(stem + ".lisp", "w") as f:
        f.write(f''';;; Written by tools/draw_prayers.py; do not edit.
(:image "{name}.png"
 :cell-width {W} :cell-height {H} :gap 0
 :frames 1
 :props (("{sign}" 0 1 {W / 128:.3g} {H / 64:.3g})))
''')


if __name__ == "__main__":
    main()
