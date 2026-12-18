#!/usr/bin/env bash
# delegation-nudge.sh: warns once on calls or KB, at once on one big result; resets on Agent; silent in subagents; 0 = off; logs events.
. "$(dirname "$0")/lib.sh"; mkrepo
export TMPDIR="$T"
jq '.nudgeAfter = 3 | .nudgeKB = 10' .agents/harness.json > x && mv x .agents/harness.json
c() { hook delegation-nudge.sh "$(jq -nc --arg t "$1" --arg r "${2:-ok}" --arg s "${3:-s1}" '{session_id:$s,tool_name:$t,tool_response:$r}')"; }
big() { head -c "$1" /dev/zero | tr '\0' x; }
check    "call 1" "" "$(c Read)"; check "call 2" "" "$(c Read)"
out=$(c Bash); contains "call 3" "3 direct tool calls" "$out"; contains "no carry on" "stop, tell the user" "$out"
check "user line" "warn" "$(decision "$out")"
check "not again" "" "$(c Read)"
c Agent >/dev/null; check "reset" "" "$(c Read)"
check "subagent silent" "" "$(hook delegation-nudge.sh '{"session_id":"s1","agent_id":"a1","tool_name":"Read"}')"
# size: 4 KB x 3 crosses 10 KB at call 3 of a fresh session, calls stay under nudgeAfter via a high limit
jq '.nudgeAfter = 0' .agents/harness.json > x && mv x .agents/harness.json
check "kb 1" "" "$(c Read "$(big 4000)" k)"; check "kb 2" "" "$(c Read "$(big 4000)" k)"
contains "kb 3" "KB of tool output" "$(c Read "$(big 4000)" k)"
check "kb not again" "" "$(c Read "$(big 4000)" k)"
contains "single big result" "KB of tool output" "$(c Read "$(big 20000)" k2)"
contains "event log" "warn	Read" "$(cat .agents/work/harness-events.log)"
check "no output in log" "no" "$(grep -q xxxx .agents/work/harness-events.log && echo yes || echo no)"
jq ".nudgeKB = 0 | .nudgeResultKB = 0" .agents/harness.json > x && mv x .agents/harness.json
check "both off" "" "$(c Read "$(big 50000)" k3)"
check "malformed input" "" "$(hook delegation-nudge.sh 'not json')"
done_
