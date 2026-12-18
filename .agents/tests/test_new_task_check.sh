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
contains "context high" "context is at 45%" "$(p 'rename the variable')"
rm -f .agents/work/.context-pct
contains "clear chat"   "handoff skill" "$(p 'I want to clear the chat')"
contains "fresh chat"   "handoff skill" "$(p "let's continue in a new chat")"
check    "clear cache"  ""   "$(p 'clear the cache before the build')"
check    "text clear"   ""   "$(p 'make the text clear')"
done_
