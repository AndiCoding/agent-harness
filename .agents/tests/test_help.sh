#!/usr/bin/env bash
# bin/help: lists every bin script with its usage, sorted, generated from headers.
. "$(dirname "$0")/lib.sh"; mkrepo
out=$(.agents/bin/help)
for f in .agents/bin/*; do [ -f "$f" ] && contains "lists $(basename "$f")" "$(basename "$f")" "$out"; done
case "$out" in *"  playground "*) echo "  playground must not be listed"; FAILS=$((FAILS + 1)) ;; esac
check "stable" "$out" "$(.agents/bin/help)"
# every command says what it is for and when, so an agent can pick one without opening it
for f in .agents/bin/*; do
  [ -f "$f" ] || continue; w=$(sed -n 's/^# what: //p' "$f" | head -n1)
  if [ -z "$w" ]; then echo "  $(basename "$f") has no '# what:' line"; FAILS=$((FAILS + 1)); else contains "what for $(basename "$f")" "$w" "$out"; fi
done
contains "usage kept" "usage: git-task start" "$out"
case "$out" in *"usage: lint"*) echo "  usage repeated for a command without arguments"; FAILS=$((FAILS + 1)) ;; esac
done_
