#!/usr/bin/env bash
# The augury shrines' panes (src/augury.lisp): each boss kind a lancet, each second power a small
# window, two takes each. Run from the project root, in the background: about 45-90 s an image.
# A name given on the command line makes only those.
set -u
P=art/prompts
ANCHOR=art/style/anchor.png
LEAD=art/glass/lancet-flame-1.png
declare -A REF=(
  [imp]=art/imp/turnaround.png [acolyte]=art/acolyte/turnaround-2.png
  [knight]=art/knight/runic-turnaround-3.png [harpy]=art/harpy/turnaround-2.png
  [necromancer]=art/necromancer/turnaround-3.png [ogre]=art/ogre/turnaround-2.png
  [gale-wraith]=art/wraith/turnaround-1.png [riftwalker]=art/riftwalker/turnaround-2.png
  [rime-hag]=art/hag/turnaround-1.png [arc-votary]=art/votary/turnaround-teal-1.png
  [bloodroot]=art/bloodroot/design-2.png
  [fire-volley]=art/spells/bolt.webp [skull-barrage]=art/spells/grave-skull-2.png
  [grave-circle]=art/spells/bone-spikes-1.png [shockwave]=art/ogre/turnaround-2.png
  [tornado]= [summon]=data/sprites/summon/sigil.png [blink]=art/spells/rift-flash.png)
ORDER="imp acolyte knight harpy necromancer ogre gale-wraith riftwalker rime-hag arc-votary bloodroot
fire-volley skull-barrage grave-circle shockwave tornado summon blink"
for name in ${@:-$ORDER}; do
  refs=(--ref "$ANCHOR" --ref "$LEAD")
  [ -n "${REF[$name]}" ] && refs+=(--ref "${REF[$name]}")
  tools/gen_image.py "art/glass/augury-$name.png" --prompt "$(cat $P/glass-common.txt $P/glass-augury-common.txt $P/glass-augury-$name.txt)" \
    "${refs[@]}" --size 1024x1536 -n "${TAKES:-2}" || echo "FAILED $name"
done
