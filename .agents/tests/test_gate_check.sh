#!/usr/bin/env bash
# bin/gate-check: PASS/FAIL per deterministic gate item.
. "$(dirname "$0")/lib.sh"; mkrepo
cp -R "$SRC/.claude" "$SRC/.gemini" . 2>/dev/null
jq '.checks = {ok:{stage:"commit",os:"any",cmd:"true"}}' .agents/harness.json > x && mv x .agents/harness.json
printf '.agents/work/\n' > .gitignore
git add -A >/dev/null; git commit -q -m "chore: init"; git switch -q -c feat/ABC-4-x
last() { .agents/bin/gate-check "$@" | tail -n1; }
check "no handoff" "STATUS: FAILED 3" "$(last 3)"
cp .agents/templates/handoff.md .agents/work/ABC-4.md
check "template plan" "STATUS: OK" "$(last 3)"
check "gate 4"        "STATUS: OK" "$(last 4)"
contains "gate 5 needs review" "FAIL grader review says VERDICT: PASS" "$(.agents/bin/gate-check 5)"
mkdir -p .agents/work/scratch/ABC-4; echo "VERDICT: PASS" > .agents/work/scratch/ABC-4/review.md
check "gate 5"        "STATUS: OK" "$(last 5)"
echo "VERDICT: BLOCK" > .agents/work/scratch/ABC-4/ui-review.md
check "ui blocks"     "STATUS: FAILED 1" "$(last 5)"
.agents/bin/gate-check 9 >/dev/null; check "usage" 2 "$?"
done_
