#!/usr/bin/env python3
"""Cut the HUD's icon strips into one picture an icon, for the menus (Alloy draws a whole image,
not a cell of a strip):

  tools/split_icons.py data/sprites/icons/single

writes <name>.png for every frame of data/sprites/icons/weapons.png and items.png that has a name
below, and none.png, a blank icon for a rune picture's unused layer (FORGE-ICON-PATH,
forge.lisp). Run it after tools/draw_weapon_icons.py or tools/draw_item_icons.py and
tools/restyle.py --house, so the pictures are the strips' own.
"""

import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SIZE = 20
GAP = 2

PIPS = ["fire", "frost", "shock", "drain", "heal", "ward", "slow", "knockback", "absorb"]
DELIVERIES = ["projectile", "seeker", "beam", "nova", "touch", "self"]

WEAPONS = (["sword", "fire", "spear", "storm", "frost", "shock", "drain", "heal", "ward", "slow",
            "knockback", "maul", "absorb"]
           + [f"delivery-{d}" for d in DELIVERIES]
           + ["damage", "remove"]
           + [f"disc-{d}-{k}" for d in DELIVERIES for k in PIPS]
           + [f"glyph-{k}" for k in PIPS]
           + [f"pip0-{k}" for k in PIPS]
           + [f"pip1-{k}" for k in PIPS])

ITEMS = ["health-potion", "mana-potion", "dust", "gold"]


def split(strip, names, out):
    image = Image.open(strip).convert("RGBA")
    for i, name in enumerate(names):
        x = i * (SIZE + GAP)
        image.crop((x, 0, x + SIZE, SIZE)).save(out / f"{name}.png")


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    split(ROOT / "data/sprites/icons/weapons.png", WEAPONS, out)
    split(ROOT / "data/sprites/icons/items.png", ITEMS, out)
    Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0)).save(out / "none.png")


if __name__ == "__main__":
    main()
