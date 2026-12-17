#!/usr/bin/env bash
# usage: UserPromptSubmit hook. Reads the prompt JSON on stdin.
# output: one line asking for /handoff then /clear when the prompt starts a new task or context is past 40%; silent otherwise.
# verify: .agents/tests/test_new_task_check.sh
. "$(dirname "$0")/lib.sh"
prompt=$(inp '.prompt // empty')
[ -n "$prompt" ] || exit 0
case "$prompt" in /handoff*|/clear*) exit 0 ;; esac
cur=$(issue_id)
reason=""
ids=$(printf '%s' "$prompt" | grep -Eo '[A-Z][A-Z0-9]{1,9}-[0-9]+' | sort -u)
for i in $ids; do [ "$i" != "$cur" ] && reason="it names $i"; done
if [ -z "$reason" ] && printf '%s' "$prompt" | grep -Eiq '(^|[^a-z])(next task|new task|start (on|work)|switch to|pick up|move on to)([^a-z]|$)'; then
  reason="it starts new work"
fi
pct=$(cat "$WORK/.context-pct" 2>/dev/null); case "$pct" in ''|*[!0-9]*) pct=0 ;; esac
[ -z "$reason" ] && [ "$pct" -ge 40 ] && reason="context is at ${pct}%"
[ -n "$reason" ] && context UserPromptSubmit "[harness] This prompt may be a new task ($reason). First run /handoff (status, plan, memories to .agents/work/<issue>.md, shown in chat), then suggest /clear in one line. Skip if it is the same task."
exit 0
