#!/usr/bin/env bash
# Checks that every text the spellforge can show fits where it is drawn (tools/forge_text.lisp),
# in the running game: every delivery with up to three effects and every weapon with up to two,
# their dials at their ends, made, shown, armed and destroyed, and the notes commands leave, at
# the window's size now. Prints the states checked and the faults found, and the first faults.
#
#   tools/forge_text.sh [MAKE-EVERY]
#
# Needs the game running in play (./run.sh, then the debug level); it opens the forge, teaches
# every effect and fills the bag with dust. About a minute at MAKE-EVERY 3 (every third draft is
# made and unweaved). Run it at 1280x720 and again bigger: (game (trial:resize *context* 1920 1080)).
set -euo pipefail
cd "$(dirname "$0")/.."
every="${1:-3}"
hd=tools/hd
$hd '(cl:load "tools/forge_text.lisp")' > /dev/null
$hd '(game (forge-text-setup) (forge-text-reset))' > /dev/null
for delivery in projectile seeker beam nova touch self; do
  for count in 1 2 3; do
    $hd '(game (forge-text-setup))' > /dev/null
    echo "$delivery, $count effects: $($hd "(game (forge-text-sweep :deliveries (list :$delivery) :counts (list $count) :make-every $every) (list *forge-text-states* (length *forge-text-results*)))")"
  done
done
$hd '(game (forge-text-setup))' > /dev/null
echo "weapons: $($hd "(game (forge-text-sweep :weapons T :make-every $every) (list *forge-text-states* (length *forge-text-results*)))")"
echo "notes: $($hd '(game (forge-note-sweep) (list *forge-text-states* (length *forge-text-results*)))')"
$hd '(forge-text-faults 5)'
