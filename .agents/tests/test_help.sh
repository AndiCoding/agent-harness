#!/usr/bin/env bash
# bin/help: lists every bin script with its usage, sorted, generated from headers.
. "$(dirname "$0")/lib.sh"; mkrepo
out=$(.agents/bin/help)
for f in .agents/bin/*; do [ -f "$f" ] && contains "lists $(basename "$f")" "$(basename "$f")" "$out"; done
case "$out" in *"  playground "*) echo "  playground must not be listed"; FAILS=$((FAILS + 1)) ;; esac
check "stable" "$out" "$(.agents/bin/help)"
done_
