#!/usr/bin/env bash
# Checks that every text the settlement's talk can show fits where it is drawn
# (tools/dialogue_text.lisp), in the running game: each faction's town in each condition, every
# townsperson, page, standing step, watch state and note, and every quest in every state, at the
# window's size now. Prints the states checked and the faults found, and the first faults.
#
#   tools/dialogue_text.sh
#
# Needs the game running (./run.sh); it starts a run on each settlement in turn (nine level
# builds) and leaves the last one up. About two minutes. Run it at 1280x720 and again bigger:
# (game (trial:resize *context* 1920 1080)).
set -euo pipefail
cd "$(dirname "$0")/.."
hd=tools/hd
$hd '(progn (cl:load "tools/forge_text.lisp") (cl:load "tools/dialogue_text.lisp") (talk-text-reset) T)' > /dev/null
for faction in ashen-temple deepwardens free-company; do
  for condition in thriving besieged sacked; do
    $hd "(progn (setf *settlement-override* (list :depth 1 :faction :$faction :condition :$condition)) (game (start-game)) T)" > /dev/null
    for _ in $(seq 120); do
      [ "$($hd '(and (eq *game-state* :playing) *settlement* (eq (settlement-condition *settlement*) :'$condition') T)' 2>/dev/null)" = "T" ] && break
      sleep 1
    done
    echo "$faction, $condition: $($hd '(game (talk-text-setup) (talk-text-sweep) (list *talk-text-states* (length *talk-text-results*)))')"
  done
done
$hd '(setf *settlement-override* NIL)' > /dev/null
$hd '(talk-text-faults 5)'
