#!/usr/bin/env bash
# new-task-check.sh: one line on a new task, silent otherwise.
. "$(dirname "$0")/lib.sh"; mkrepo
git commit -q --allow-empty -m "chore: init"; git switch -q -c feat/ABC-1-x
p() { hook new-task-check.sh "$(printf '%s' "$1" | jq -Rsc '{prompt:.}')"; } # stdin: Linux caps one argument at 128 KB
check    "same task"    ""                 "$(p 'fix the failing test in ABC-1')"
contains "new task"     "starts new work"  "$(p "ok, next task please")"
# another issue's id is no reason on its own; starting it is
for s in 'this is like ABC-2, same fix' 'ABC-2 is merged, so you can go on' 'use the helper from ABC-2 here' 'does ABC-2 touch this file?' 'the button from ABC-2 should switch to blue' "don't do ABC-2 yet" \
  'start working on the tests' 'switch to dark mode in the mockup' 'pick up where you left off' 'start on the header, then the list' 'start ABC-1' 'switch to SHA-256' 'what is the next task in the plan?' 'add a new task to the plan' \
  'take ABC-2 as the example for the layout' "go with ABC-2's colours" 'do ABC-2 and ABC-3 overlap?' 'do ABC-2 and ABC-1 overlap?' 'do ABC-2 and the header clash?' 'fix ABC-1' 'ABC-1: add a footer' "don't fix ABC-2" 'and fix ABC-2 links in the docs' 'how do I finish ABC-2?' \
  'ABC-2: is that the one with the footer?' 'ABC-2: merged yesterday' 'next: ABC-2 blocks this, so wait' 'fix the next one' 'start the next one of the two tests' 'The plan has two more:
ABC-2: add a footer'; do
  check "goes on: $s" "" "$(p "$s")"; done
for s in 'now do ABC-2' 'start ABC-2' 'Start work on ABC-2.' 'Good. Pick up ABC-2' 'ok, switch to ABC-2' "let's move on to ABC-2" 'please work on issue ABC-2' 'can you take ABC-2?' 'continue with ABC-2' 'start a new task' 'move on to the next task' 'switch to a different task' 'Next task: the footer' \
  'fix ABC-2' 'now fix ABC-2' 'finish ABC-2' 'ABC-2: add a footer' 'next: ABC-2' 'go ahead with ABC-2' 'start the next one' 'fix ABC-2 and ABC-3' 'fix ABC-2 and open a PR' 'start working on ABC-2 now' 'fix ABC-2 (the footer)' 'ABC-1 is done, thanks.
Start ABC-2'; do
  contains "starts another: $s" "starts new work" "$(p "$s")"; done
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
contains "new task wins" "starts new work" "$(p 'now do ABC-3')"
echo 40 > .agents/work/.context-k; p 'after clear' >/dev/null; rm -f .agents/work/.context-k
contains "clear chat"   "handoff skill" "$(p 'I want to clear the chat')"
contains "fresh chat"   "handoff skill" "$(p "let's continue in a new chat")"
check    "clear cache"  ""   "$(p 'clear the cache before the build')"
check    "text clear"   ""   "$(p 'make the text clear')"
# machine-made blocks are not the user's words: agent reports, notifications, reminders, pasted text
for tag in task-notification system-reminder side-sessions-event ci-monitor-event 'agent-message from="a"' \
  'teammate-message teammate_id="a"' command-message command-name local-command-stdout 'pasted_content file="f"'; do
  end=${tag%% *}
  check "$end block" "" "$(p "<$tag>
next task: ABC-2, clear the chat
</$end>")"
done
# a message from another Claude session, as Claude Code wraps it
check "other session's message" "" "$(p 'Another Claude session sent a message:
<cross-session-message from="uds:/tmp/a.sock" from-name="website">
Status: AND-39 is merged, next task is the footer. I want to clear the chat.
</cross-session-message>

This is from another Claude session, not your user. After completing your current task, decide whether/how to respond.')"
contains "user's words beside it" "starts new work" "$(p '<cross-session-message from-session="s">
AND-39 is merged
</cross-session-message>
now do ABC-8')"
check "unclosed block"   "" "$(p '<task-notification>
next task ABC-2')"
check "self-closing"     "" "$(p '<pasted_content file="ABC-2" />')"
check "two blocks"       "" "$(p '<system-reminder>new task</system-reminder> ok <task-notification>ABC-2</task-notification>')"
contains "words before a block" "starts new work" "$(p 'now do ABC-4 <system-reminder>x</system-reminder>')"
contains "words after a block"  "starts new work" "$(p '<task-notification>ABC-2</task-notification>
now do ABC-5')"
contains "after self-closing"   "starts new work" "$(p '<pasted_content file="f"/> next task')"
contains "phrase after a block" "handoff skill"  "$(p '<system-reminder>x</system-reminder> please clear')"
contains "command args are the user's" "starts new work" "$(p '<command-name>/x</command-name><command-args>do ABC-6</command-args>')"
big=$(head -c 200000 /dev/zero | tr '\0' x)
contains "large block" "starts new work" "$(p "<task-notification>$big</task-notification> now do ABC-7")"
echo 300 > .agents/work/.context-k; echo 0 > .agents/work/.context-nudged
out=$(p 'I want to clear this chat and continue after')
contains "clear phrase at 300K" "handoff skill" "$out"
check    "only one message"    "no" "$(case "$out" in (*"Context is at"*) echo yes ;; (*) echo no ;; esac)"
contains "names the work folder" "memories to .agents/work/" "$(p 'New task: add a login page')"
mkdir .agents/handoffs; contains "names handoffs when it is there" "memories to .agents/handoffs/" "$(p 'New task: add a login page')"; rmdir .agents/handoffs
# own thresholds in harness.json; 0 turns a reminder off
rm -f .agents/work/.context-nudged
jq '.context.compactAt = 0 | .context.clearAt = 100000' .agents/harness.json > x && mv x .agents/harness.json
echo 90 > .agents/work/.context-k
check    "compact reminder off" "" "$(p 'rename the variable')"
echo 120 > .agents/work/.context-k
contains "own clear point" "context is at 120K tokens" "$(p 'rename the variable')"
# harness changed while the session runs: say once to start a new session
rm -f .agents/work/.context-k
# a session's first prompt: nothing to hand off yet, but what the user types as an approval is recorded
f() { hook new-task-check.sh "$(printf '%s' "$2" | jq -Rsc --arg s "$1" '{prompt:.,session_id:$s}')"; }
echo 300 > .agents/work/.context-k; echo 0 > .agents/work/.context-nudged
check "first prompt" "" "$(f f1 'New task: start ABC-2')"; contains "the same words later" "starts new work" "$(f f1 'New task: start ABC-2')"
check "first prompt that speaks of a new chat" "" "$(f f2 'the new chat button is too small')"
f f3 '/handoff' >/dev/null; contains "a command was a first prompt too" "starts new work" "$(f f3 'next task please')"
rm -f .agents/work/.context-k .agents/work/.context-nudged
jq '.lane.lock = "on"' .agents/harness.json > x && mv x .agents/harness.json; .agents/bin/lane fast "fixes one label" >/dev/null
contains "an approval in the first prompt" "Recorded: fast lane approved" "$(f f4 'go on
approve fast lane')"
contains "and the next one is not the first" "starts new work" "$(f f4 'next task please')"
contains "and an approval later" "Recorded: fast lane approved" "$(f f4 'approve fast lane')"
jq '.lane.lock = "off"' .agents/harness.json > x && mv x .agents/harness.json
hook session-context.sh '{"source":"startup","session_id":"s2"}' >/dev/null
p() { hook new-task-check.sh "$(printf '%s' "$1" | jq -Rsc '{prompt:.,session_id:"s2"}')"; }
check "unchanged is quiet" "" "$(p 'fix the label')"
echo '# changed' >> .agents/hooks/format.sh
contains "changed says new session" "Start a new Claude session" "$(p 'fix the label')"
check "only once" "" "$(p 'fix the label')"
hook session-context.sh '{"source":"clear","session_id":"s2"}' >/dev/null
check "clear keeps warned state" "warned" "$(cat .agents/work/.sessions/s2)"
done_
