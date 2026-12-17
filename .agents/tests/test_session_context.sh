#!/usr/bin/env bash
# session-context.sh: prints location + handoff (capped at 30 lines).
. "$(dirname "$0")/lib.sh"; mkrepo
git commit -q --allow-empty -m "chore: init"
git switch -q -c feat/ABC-12-thing
seq 1 50 | sed 's/^/line /' > .agents/work/ABC-12.md
out=$(hook session-context.sh '{"source":"startup"}')
contains "branch"  "branch: feat/ABC-12-thing" "$out"
contains "issue"   "issue: ABC-12" "$out"
contains "handoff" "line 30" "$out"
case "$out" in *"line 31"*) echo "  handoff not capped"; FAILS=$((FAILS + 1)) ;; esac
check "line count" "33" "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
done_
