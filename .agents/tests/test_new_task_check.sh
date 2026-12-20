#!/usr/bin/env bash
# new-task-check.sh: one line on a new task, silent otherwise.
. "$(dirname "$0")/lib.sh"; mkrepo
git commit -q --allow-empty -m "chore: init"; git switch -q -c feat/ABC-1-x
p() { hook new-task-check.sh "$(jq -nc --arg p "$1" '{prompt:$p}')"; }
check    "same task"    ""                 "$(p 'fix the failing test in ABC-1')"
contains "other issue"  "it names ABC-2"   "$(p 'now do ABC-2')"
contains "new task"     "starts new work"  "$(p "ok, next task please")"
check    "handoff cmd"  ""                 "$(p '/handoff')"
check    "plain prompt" ""                 "$(p 'rename the variable')"
echo 140 > .agents/work/.context-k
check    "140K quiet"      ""                       "$(p 'rename the variable')"
echo 155 > .agents/work/.context-k
contains "150K reminder"   "/compact <what to keep>" "$(p 'rename the variable')"
check    "once per band"  ""                       "$(p 'rename it again')"
echo 260 > .agents/work/.context-k
contains "250K reminder"   "I want to clear this chat" "$(p 'rename the variable')"
check    "250K once"       ""                       "$(p 'and again')"
echo 40 > .agents/work/.context-k; p 'after clear' >/dev/null
echo 155 > .agents/work/.context-k
contains "resets after clear" "context is at 155K tokens" "$(p 'rename the variable')"
contains "new task wins" "it names ABC-3" "$(p 'now do ABC-3')"
echo 40 > .agents/work/.context-k; p 'after clear' >/dev/null; rm -f .agents/work/.context-k
contains "clear chat"   "handoff skill" "$(p 'I want to clear the chat')"
contains "fresh chat"   "handoff skill" "$(p "let's continue in a new chat")"
check    "clear cache"  ""   "$(p 'clear the cache before the build')"
check    "text clear"   ""   "$(p 'make the text clear')"
echo 300 > .agents/work/.context-k; echo 0 > .agents/work/.context-nudged
out=$(p 'I want to clear this chat and continue after')
contains "clear phrase at 300K" "handoff skill" "$out"
check    "only one message"    "no" "$(case "$out" in *"Context is at"*) echo yes ;; *) echo no ;; esac)"
# own thresholds in harness.json; 0 turns a reminder off
rm -f .agents/work/.context-nudged
jq '.context.compactAt = 0 | .context.clearAt = 100000' .agents/harness.json > x && mv x .agents/harness.json
echo 90 > .agents/work/.context-k
check    "compact reminder off" "" "$(p 'rename the variable')"
echo 120 > .agents/work/.context-k
contains "own clear point" "context is at 120K tokens" "$(p 'rename the variable')"
# harness changed while the session runs: say once to start a new session
rm -f .agents/work/.context-k
hook session-context.sh '{"source":"startup","session_id":"s2"}' >/dev/null
p() { hook new-task-check.sh "$(jq -nc --arg p "$1" '{prompt:$p,session_id:"s2"}')"; }
check "unchanged is quiet" "" "$(p 'fix the label')"
echo '# changed' >> .agents/hooks/format.sh
contains "changed says new session" "Start a new Claude session" "$(p 'fix the label')"
check "only once" "" "$(p 'fix the label')"
hook session-context.sh '{"source":"clear","session_id":"s2"}' >/dev/null
check "clear keeps warned state" "warned" "$(cat .agents/work/.sessions/s2)"
done_
