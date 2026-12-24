#!/usr/bin/env bash
# stop-check.sh: uncommitted changes that fail lint send the agent back once; clean trees, passing checks and repeat stops are silent.
. "$(dirname "$0")/lib.sh"; mkrepo; copy_clients
check "lint passes at the start" "STATUS: OK" "$(.agents/bin/lint | tail -n 1)"
git add -A >/dev/null; git commit -q -m "chore: init"
s() { j="$1"; [ -n "$j" ] || j='{}'; hook stop-check.sh "$j"; }
check "clean tree: silent" "" "$(s)"
echo note > notes.txt
check "passing change: silent" "" "$(s)"
check "pass remembered" "yes" "$([ -s .agents/work/.stop-check-ok ] && echo yes)"
seq 1 200 >> AGENTS.md
out=$(s)
check "failing change blocks" "block" "$(printf '%s' "$out" | jq -r .decision)"
contains "reason has the status" "STATUS: PROBLEMS" "$(printf '%s' "$out" | jq -r .reason)"
contains "reason has the failing line" "AGENTS.md has" "$(printf '%s' "$out" | jq -r .reason)"
contains "user sees a line" "sent back" "$(printf '%s' "$out" | jq -r .systemMessage)"
contains "event logged" "stop-check	block" "$(cat .agents/work/harness-events.log)"
# Sent back up to three times in a row, then the agent may stop and the user is told.
contains "first try is counted" "try 1 of 3" "$(printf '%s' "$out" | jq -r .reason)"
out=$(s '{"stop_hook_active":true}')
check "second try blocks" "block" "$(printf '%s' "$out" | jq -r .decision)"
contains "second try is counted" "try 2 of 3" "$(printf '%s' "$out" | jq -r .reason)"
check "third try blocks" "block" "$(s '{"stop_hook_active":true}' | jq -r .decision)"
out=$(s '{"stop_hook_active":true}')
check "after three tries: may stop" "null" "$(printf '%s' "$out" | jq -r .decision)"
contains "after three tries: user is told" "still fail after 3 tries" "$(printf '%s' "$out" | jq -r .systemMessage)"
contains "giving up is logged" "stop-check	gave-up" "$(cat .agents/work/harness-events.log)"
check "a new stop starts at try 1" "try 1 of 3" "$(s | jq -r .reason | grep -o 'try 1 of 3')"
jq '.stopCheckTries = 1' .agents/harness.json > x && mv x .agents/harness.json
check "own limit: second try may stop" "null" "$(s '{"stop_hook_active":true}' | jq -r .decision)"
jq 'del(.stopCheckTries)' .agents/harness.json > x && mv x .agents/harness.json
check "subagent: silent" "" "$(s '{"agent_id":"a1"}')"
# Unattended runs the commit-stage checks too, even with stopCheck lint.
git checkout -q -- AGENTS.md; rm -f .agents/work/.stop-check-ok
jq '.checks.failing = {stage:"commit", os:"any", cmd:"false"}' .agents/harness.json > x && mv x .agents/harness.json
check "attended: lint only, passes" "" "$(s)"
rm -f .agents/work/.stop-check-ok
check "unattended: commit stage blocks" "block" "$(HARNESS_MODE=unattended s | jq -r .decision)"
jq '.stopCheck = "off"' .agents/harness.json > x && mv x .agents/harness.json
check "off: silent" "" "$(s)"
check "off stays off when unattended" "" "$(HARNESS_MODE=unattended s)"
check "wired in settings" "yes" "$(jq -r '.hooks.Stop[].hooks[].command' "$SRC/.claude/settings.json" 2>/dev/null | grep -q stop-check.sh && echo yes)"
done_
