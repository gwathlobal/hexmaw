#!/usr/bin/env python3
"""Make data/textures/maw-tread.png, the maw theme's stair treads: the wall take's six courses of
blocks (art/textures/maw-wall-2.png, unboosted), each cut from the middle of the joint above it to
the middle of the one below and laid as a band half a metre tall, 4 m long, stacked. A step's top
takes one band, from its front edge to its back (greybox.lisp's *TREAD-TEXTURES*); a landing shows
them stacked, staggered as the wall's courses are.

    tools/make_maw_tread.py
"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from PIL import Image
from pixelart import adjust_tone, quantize_to_palette, read_palette

ROOT = Path(__file__).resolve().parent.parent
TAKE = ROOT / "art/textures/maw-wall-2.png"
# The middles of the take's horizontal joints (rows), the first again a take's height on.
JOINTS = [2, 176, 417, 628, 863, 1043, 1256]
WIDTH, BAND = 256, 32          # 4 m by 0.5 m at 64 texels a metre
BRIGHTNESS, CONTRAST = 0.75, 1.6

take = Image.open(TAKE).convert("RGB")
w, h = take.size
# Twice the take's height, so the last course wraps round into the first joint.
tall = Image.new("RGB", (w, 2 * h))
tall.paste(take, (0, 0)); tall.paste(take, (0, h))
out = Image.new("RGB", (WIDTH, BAND * (len(JOINTS) - 1)))
for k, (top, bottom) in enumerate(zip(JOINTS, JOINTS[1:])):
    band = tall.crop((0, top, w, bottom)).resize((WIDTH, BAND), Image.BOX)
    out.paste(band, (0, k * BAND))
out = out.point(lambda v: min(255, round(v * BRIGHTNESS)))
out = adjust_tone(out, CONTRAST, None, 1.0).convert("RGB")
quantize_to_palette(out, read_palette(str(ROOT / "art/style/palette.txt"))).convert("RGB").save(
    ROOT / "data/textures/maw-tread.png")
print("data/textures/maw-tread.png:", out.size)
