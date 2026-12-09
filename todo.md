# To do

## Redo the first-person sword and hands

Both are placeholders that will do for now.

- **Sword** (`data/sprites/sword`): the generated restyle is noisy below its pixel grid, and
  its blade outline is jagged. The idle blade is drawn thin and dark olive, while the slash
  blade is bright steel, so the blade changes colour when the swing returns to idle. The
  generator also shifts details between frames.
- **Hands** (`data/sprites/hands`): sliced from generated sheets the same way, with the same
  limits. Most of the idle row has no palm fire, so `*hands-idle-sequence*` loops the
  cast's rest frames instead. The hands still use wide pixels (`*hands-stretch*`); the
  sword no longer does.

The 3D pipeline (`art/sword/sword.blend`, `tools/blender_sword.py`) gives correct poses. What's
missing is a restyle with a clean pixel grid and a consistent palette across frames.

## Boss moves that aim as they wind up

Some announced moves fix their aim when the wind-up starts and release at that spot, so a player
who moves during the wind-up is never in danger: the Ogre Warlord's quake line (`begin-quake-line`
lays the line through where the player stood as it began) and the Black Knight's shield charge (the
run goes the way it faced as the tell ended, turning slowly). Make such moves follow the player
through the wind-up, the ground marks moving with them, and release at where the player is at the
release, not where they were at the start. The answer then stays a dodge at the right moment rather
than one step aside at the first sight of the omen.

Go through every boss's announced moves for the same fault (ground circles, the Harpy Queen's
downdraft, the Crone's icicles, the Archnecromancer's exhume and bone prison, the volleys, the
Rift Lord's rifts), deciding for each whether it should track, track only partly (a lag, or up to
a share of the wind-up), or stay fixed. The Warlord's leap already re-aims at its take-off with a
lead (`leap-lead`, ogre.lisp), the pattern to follow.
