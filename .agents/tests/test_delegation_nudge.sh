#!/usr/bin/env bash
# delegation-nudge.sh: nudges every N direct calls; resets on Agent; silent in subagents.
. "$(dirname "$0")/lib.sh"; mkrepo
export TMPDIR="$T"
jq '.nudgeAfter = 3' .agents/harness.json > x && mv x .agents/harness.json
c() { hook delegation-nudge.sh "$(jq -nc --arg t "$1" '{session_id:"s1",tool_name:$t}')"; }
check    "call 1" "" "$(c Read)"; check "call 2" "" "$(c Read)"
contains "call 3" "3 direct tool calls" "$(c Bash)"
c Agent >/dev/null; check "reset" "" "$(c Read)"
check "subagent silent" "" "$(hook delegation-nudge.sh '{"session_id":"s1","agent_id":"a1","tool_name":"Read"}')"
done_
