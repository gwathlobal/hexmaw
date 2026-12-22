#!/usr/bin/env python3
"""Make the maw theme's carved stone, data/textures/maw-<name>.png: the crypt's sarcophagi and the high
quarter's carved column bases and capitals, and the plain dressed stone of their tops, with their lightness and colour moved onto the maw's dark stone
(maw-pillar's, in CIE Lab), the carving kept, on the palette.

    tools/make_maw_carvings.py
"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np
from PIL import Image
from pixelart import adjust_tone, quantize_to_palette, read_palette, _lab

ROOT = Path(__file__).resolve().parent.parent
TEX = ROOT / "data/textures"


# Each texture and the rows of it its carving takes: the rest of a column's strip is padding, never seen.
CARVINGS = {"sarcophagus-side": None, "sarcophagus-lid": None,
            "column-base-skull": (17, 64), "column-base-bones": (17, 64),
            "column-cap-demon": (103, 149), "column-cap-gargoyle": (103, 149),
            "dressed-stone": (0, 128)}


def lab_mean(path, rows=None):
    rgb = np.asarray(Image.open(path).convert("RGB")).astype(float)[slice(*(rows or (None,)))].reshape(-1, 3)
    return _lab(rgb).mean(0)


def stone_mean(path):
    """The mean of the lighter 60% of PATH's texels: its stones' faces, without the red joints between."""
    lab = _lab(np.asarray(Image.open(path).convert("RGB")).reshape(-1, 3).astype(float))
    return lab[lab[:, 0] > np.percentile(lab[:, 0], 40)].mean(0)


# The sarcophagi stand on the maw's red-brown floor and take the pillar's whole mean; a column's carving is
# part of the pillar, and takes its stones' colour (in the mean, with the joints, it came out brown on grey).
whole, stones = lab_mean(TEX / "maw-pillar.png"), stone_mean(TEX / "maw-pillar.png")
palette = read_palette(str(ROOT / "art/style/palette.txt"))
for name, rows in CARVINGS.items():
    target = stones if rows else whole
    src = Image.open(TEX / f"{name}.png").convert("RGBA")
    scale = target[0] / lab_mean(TEX / f"{name}.png", rows)[0]
    rgb = src.convert("RGB").point(lambda v: min(255, round(v * scale)))
    toned = adjust_tone(Image.merge("RGBA", (*rgb.split(), src.getchannel("A"))), 1.0, (target[1], target[2]), 1.0)
    out = quantize_to_palette(toned.convert("RGB"), palette).convert("RGBA")
    out.putalpha(src.getchannel("A"))
    out.save(TEX / f"maw-{name}.png")
    print(f"data/textures/maw-{name}.png")
