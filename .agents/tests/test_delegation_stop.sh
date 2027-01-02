#!/usr/bin/env bash
# delegation-stop.sh: after stopAfter calls or stopKB one warning, or a deny with delegationLimit: deny; allow list; handoff writes; resets; subagents exempt; 0 = off.
. "$(dirname "$0")/lib.sh"; mkrepo
export TMPDIR="$T"
jq '.nudgeAfter = 0 | .nudgeKB = 0 | .stopAfter = 3 | .stopKB = 10' .agents/harness.json > x && mv x .agents/harness.json
post() { hook delegation-nudge.sh "$(jq -nc --arg t "${1:-Read}" --arg r "${2:-ok}" --arg s "${3:-s1}" '{session_id:$s,tool_name:$t,tool_response:$r}')"; }
pre() { hook delegation-stop.sh "$(jq -nc --arg t "$1" --arg s "${2:-s1}" --arg p "${3:-}" '{session_id:$s,hook_event_name:"PreToolUse",tool_name:$t,tool_input:{file_path:$p}}')"; }
big() { head -c "$1" /dev/zero | tr '\0' x; }
limit() { jq "$1" .agents/harness.json > x && mv x .agents/harness.json; }
# by default nothing is stopped: one warning when the limit is reached, then silence until an agent or a prompt resets it
for v in 'del(.delegationLimit)' '.delegationLimit = "warn"' '.delegationLimit = "dney"'; do limit "$v"; s="w$v"
  post Read "$(big 12000)" "$s" >/dev/null; out=$(pre Read "$s")
  check "warns, $v" "warn" "$(decision "$out")"; contains "says so to the agent" "The context is filling" "$(printf '%s' "$out" | jq -r .hookSpecificOutput.additionalContext)"
  contains "offers help" "report back to whoever gave you the task" "$out"
  contains "fits who was given the task" "you may finish it yourself" "$out"; contains "fits who hands out tasks" "If you hand out tasks" "$out"
  for w in "Stopped" "alone" "must"; do case "$out" in *"$w"*) check "no command to stop, $v" "no $w" "$w" ;; esac; done
  check "not on the next call" "" "$(pre Bash "$s")"
  post Read "$(big 12000)" "$s" >/dev/null; check "nor after more output" "" "$(pre Read "$s")"
  post Read "$(big 20000)" "$s" >/dev/null; check "nor after one big result" "" "$(pre Read "$s")"
  pre Agent "$s" >/dev/null; post Read "$(big 12000)" "$s" >/dev/null; check "again after a reset" "warn" "$(decision "$(pre Read "$s")")"
done
contains "the warning is logged" "delegation-stop	warn	Read" "$(cat .agents/work/harness-events.log)"
# the nudge first, then the limit: each once
limit '.nudgeKB = 5'; contains "nudge" "KB of tool output" "$(post Read "$(big 6000)" n)"; check "not at the limit yet" "" "$(pre Read n)"
check "nudge once" "" "$(post Read "$(big 6000)" n)"; check "then the limit" "warn" "$(decision "$(pre Read n)")"; check "once" "" "$(pre Read n)"; check "no nudge after it" "" "$(post Read ok n)"
# the hard stop, when the project asks for it
limit '.nudgeKB = 0 | .delegationLimit = "deny"'
post >/dev/null; post >/dev/null
check "under limit" "" "$(pre Read)"
post >/dev/null
out=$(pre Read); check "calls deny" "deny" "$(decision "$out")"
contains "reason" "2-3 solutions" "$out"; contains "user line" "systemMessage" "$out"; check "every call" "deny" "$(decision "$(pre Read)")"
case "$out" in *alone*) check "the stop's text" "without alone" "$out" ;; esac
for t in Agent Task AskUserQuestion SendMessage SendUserFile TaskOutput Skill TodoWrite TaskCreate ToolSearch ExitPlanMode mcp__ccd_session__x; do
  case "$t" in Agent|Task) continue ;; esac; check "allow $t" "" "$(pre $t)"
done
check "write handoff" "" "$(pre Write s1 "$T/repo/.agents/work/X-1.md")"
check "edit relative" "" "$(pre Edit s1 ".agents/work/X-1.md")"
check "write in handoffs" "" "$(pre Write s1 "$T/repo/.agents/handoffs/X-1.md")"
check "edit in handoffs, relative" "" "$(pre Edit s1 ".agents/handoffs/X-1.md")"
contains "names the work folder without handoffs" "under .agents/work/ is still" "$(pre Write s1 "$T/repo/src/a.kt")"
mkdir .agents/handoffs; contains "names handoffs when it is there" "under .agents/handoffs/ is still" "$(pre Write s1 "$T/repo/src/a.kt")"; rmdir .agents/handoffs
check "traversal from handoffs" "deny" "$(decision "$(pre Write s1 "$T/repo/.agents/handoffs/../../src/a")")"
check "write elsewhere" "deny" "$(decision "$(pre Write s1 "$T/repo/src/a.kt")")"
check "traversal" "deny" "$(decision "$(pre Write s1 "$T/repo/.agents/work/../../src/a")")"
check "other session" "" "$(pre Read s2)"
check "subagent exempt" "" "$(hook delegation-stop.sh '{"session_id":"s1","agent_id":"a","tool_name":"Read"}')"
contains "event log" "stop	Read" "$(cat .agents/work/harness-events.log)"
check "Agent allowed" "" "$(pre Agent)"; check "reset by Agent" "" "$(pre Read)"
post >/dev/null; post >/dev/null; post >/dev/null; check "again deny" "deny" "$(decision "$(pre Read)")"
hook delegation-stop.sh '{"session_id":"s1","hook_event_name":"UserPromptSubmit","prompt":"hi"}' >/dev/null
check "reset by prompt" "" "$(pre Read)"
post Read "$(big 12000)" k >/dev/null; check "kb deny" "deny" "$(decision "$(pre Read k)")"
jq '.stopKB = 0' .agents/harness.json > x && mv x .agents/harness.json
check "kb off" "" "$(pre Read k)"
jq '.stopAfter = 0' .agents/harness.json > x && mv x .agents/harness.json
post >/dev/null; post >/dev/null; post >/dev/null; post >/dev/null
check "calls off" "" "$(pre Read)"
check "malformed" "" "$(hook delegation-stop.sh 'not json')"
check "no session" "" "$(hook delegation-stop.sh '{"tool_name":"Read"}')"
# wiring
S="$SRC/.claude/settings.json"
if [ -f "$S" ]; then
  check "pre wired" 1 "$(jq '[.hooks.PreToolUse[]|select(.matcher=="*")|.hooks[].command|select(endswith("delegation-stop.sh"))]|length' "$S")"
  check "prompt wired" 1 "$(jq '[.hooks.UserPromptSubmit[].hooks[].command|select(endswith("delegation-stop.sh"))]|length' "$S")"
  check "post wired" 1 "$(jq '[.hooks.PostToolUse[]|select(.matcher=="*")|.hooks[].command|select(endswith("delegation-nudge.sh"))]|length' "$S")"
  check "mcp wired" 1 "$(jq '[.hooks.PreToolUse[]|select(.matcher=="mcp__.*")|.hooks[].command|select(endswith("mcp-readonly-guard.sh"))]|length' "$S")"
fi
done_
