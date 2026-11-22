#!/usr/bin/env bash
# Checks the boss fight's grammar (src/omens.lisp) in the running game: every power each boss kind
# may have, alone and in pairs, and each kind enraged with three, faster than real time
# (tools/boss_grammar.lisp). Writes one line a trial, with its faults, to OUT.
#
#   tools/boss_grammar.sh [OUT] [KIND...]
#
# Needs the game running (./run.sh); it leaves the debug level up. About 2.5 s a trial.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${1:-/tmp/boss-grammar.txt}"; shift || true
kinds=("$@")
hd=tools/hd
$hd '(cl:load "tools/boss_grammar.lisp")' > /dev/null
$hd '(progn (setf *grammar-results* ()) (unless (eq *level* :test) (game (start-debug-level))) T)' > /dev/null
if [ ${#kinds[@]} -eq 0 ]; then
  mapfile -t kinds < <($hd '(format NIL "~{~a~%~}" *boss-kinds*)' | tr -d '"' | grep -v '^$')
fi
for kind in "${kinds[@]}"; do
  echo "== $kind"
  $hd "(progn (grammar-sweep :kinds (list \"$kind\")) (length *grammar-results*))"
done
$hd "(write-grammar-results \"$out\")" > /dev/null
$hd '(setf *boss-override* NIL)' > /dev/null
echo "wrote $out"
