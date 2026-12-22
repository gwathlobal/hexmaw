#!/usr/bin/env python3
"""ice_over.py SRC.png TEXTURE.png OUT.png: a carving seen under a sheet of the ice caves' ice.

SRC (a hanging's sprite, 64 px a metre) keeps its shape and its light and shade, darkened and turned to the
ice's blue-green, and TEXTURE's white cracks (its brightest texels, laid at the same 64 px a metre) run across
it, so it reads as inside the wall rather than hung on it. Follow with tools/restyle.py --house. The Winter
Crone's black sun:

  tools/ice_over.py data/sprites/banner/relief-black-sun.png data/textures/ice-rock.png data/sprites/banner/relief-black-sun-ice.png
"""
import sys

import numpy as np
from PIL import Image

DEEP, PALE = np.array([6, 16, 26]), np.array([168, 196, 206])   # the ice's darkest and lightest under its cracks
CRACK = 0.80                                                      # the texture's share of texels that aren't crack


def main():
    src, texture, out = sys.argv[1:4]
    a = np.array(Image.open(src).convert("RGBA"))
    ice = np.array(Image.open(texture).convert("RGB")).astype(float)
    h, w = a.shape[:2]
    ice = np.tile(ice, (h // ice.shape[0] + 1, w // ice.shape[1] + 1, 1))[:h, :w]
    solid = a[..., 3] > 127
    light = a[..., :3].astype(float) @ [0.3, 0.59, 0.11]
    low, high = np.percentile(light[solid], [2, 99])
    k = np.clip((light - low) / (high - low), 0, 1)[..., None]
    carved = DEEP + (PALE - DEEP) * k
    ice_light = ice @ [0.3, 0.59, 0.11]
    crack = ice_light > np.quantile(ice_light, CRACK)
    rgb = np.where(crack[..., None], carved * 0.35 + ice * 0.65 + 8, carved * 0.8 + ice * 0.2)
    a[..., :3] = np.clip(rgb, 0, 255)
    Image.fromarray(a).save(out)


if __name__ == "__main__":
    main()
