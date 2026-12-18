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
echo 45 > .agents/work/.context-pct
check    "45% quiet"      ""                       "$(p 'rename the variable')"
echo 55 > .agents/work/.context-pct
contains "50% reminder"   "/compact <what to keep>" "$(p 'rename the variable')"
check    "once per band"  ""                       "$(p 'rename it again')"
echo 72 > .agents/work/.context-pct
contains "70% reminder"   "I want to clear this chat" "$(p 'rename the variable')"
check    "70% once"       ""                       "$(p 'and again')"
echo 10 > .agents/work/.context-pct; p 'after clear' >/dev/null
echo 55 > .agents/work/.context-pct
contains "resets after clear" "context is at 55%" "$(p 'rename the variable')"
contains "new task wins" "it names ABC-3" "$(p 'now do ABC-3')"
echo 10 > .agents/work/.context-pct; p 'after clear' >/dev/null; rm -f .agents/work/.context-pct
contains "clear chat"   "handoff skill" "$(p 'I want to clear the chat')"
contains "fresh chat"   "handoff skill" "$(p "let's continue in a new chat")"
check    "clear cache"  ""   "$(p 'clear the cache before the build')"
check    "text clear"   ""   "$(p 'make the text clear')"
echo 80 > .agents/work/.context-pct; echo 0 > .agents/work/.context-nudged
out=$(p 'I want to clear this chat and continue after')
contains "clear phrase at 80%" "handoff skill" "$out"
check    "only one message"    "no" "$(case "$out" in *"Context is at"*) echo yes ;; *) echo no ;; esac)"
# harness changed while the session runs: say once to start a new session
rm -f .agents/work/.context-pct
hook session-context.sh '{"source":"startup","session_id":"s2"}' >/dev/null
p() { hook new-task-check.sh "$(jq -nc --arg p "$1" '{prompt:$p,session_id:"s2"}')"; }
check "unchanged is quiet" "" "$(p 'fix the label')"
echo '# changed' >> .agents/hooks/format.sh
contains "changed says new session" "Start a new Claude session" "$(p 'fix the label')"
check "only once" "" "$(p 'fix the label')"
hook session-context.sh '{"source":"clear","session_id":"s2"}' >/dev/null
check "clear keeps warned state" "warned" "$(cat .agents/work/.sessions/s2)"
done_
