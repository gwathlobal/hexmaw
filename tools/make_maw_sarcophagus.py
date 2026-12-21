#!/usr/bin/env python3
"""Make data/textures/maw-sarcophagus-side.png and -lid.png: the crypt's sarcophagus textures with their
lightness and colour moved onto the maw theme's dark stone (maw-pillar's mean, in CIE Lab), the carving
kept, on the palette.

    tools/make_maw_sarcophagus.py
"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np
from PIL import Image
from pixelart import adjust_tone, quantize_to_palette, read_palette, _lab

ROOT = Path(__file__).resolve().parent.parent
TEX = ROOT / "data/textures"


def lab_mean(path):
    rgb = np.asarray(Image.open(path).convert("RGB")).reshape(-1, 3).astype(float)
    return _lab(rgb).mean(0)


target = lab_mean(TEX / "maw-pillar.png")
palette = read_palette(str(ROOT / "art/style/palette.txt"))
for name in ("sarcophagus-side", "sarcophagus-lid"):
    src = Image.open(TEX / f"{name}.png").convert("RGBA")
    scale = target[0] / lab_mean(TEX / f"{name}.png")[0]
    rgb = src.convert("RGB").point(lambda v: min(255, round(v * scale)))
    toned = adjust_tone(Image.merge("RGBA", (*rgb.split(), src.getchannel("A"))), 1.0, (target[1], target[2]), 1.0)
    out = quantize_to_palette(toned.convert("RGB"), palette).convert("RGBA")
    out.putalpha(src.getchannel("A"))
    out.save(TEX / f"maw-{name}.png")
    print(f"data/textures/maw-{name}.png")
