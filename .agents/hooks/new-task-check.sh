#!/usr/bin/env bash
# usage: UserPromptSubmit hook. Reads the prompt JSON on stdin.
# output: one line asking for /handoff then /clear when the prompt starts a new task; once per band, a context reminder for the user (50%: /compact or /handoff + /clear, 70%: /handoff + /clear now); silent otherwise.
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
if [ -n "$reason" ]; then
  context UserPromptSubmit "[harness] This prompt may be a new task ($reason). First run /handoff (status, plan, memories to .agents/work/<issue>.md, shown in chat), then suggest /clear in one line. Skip if it is the same task."
  exit 0
fi
# Context reminder: once per band (50, 70), reset after /clear or /compact brings it under 30%. The % comes from the status line.
pct=$(cat "$WORK/.context-pct" 2>/dev/null); case "$pct" in ''|*[!0-9]*) exit 0 ;; esac
band=0; [ "$pct" -ge 50 ] && band=50; [ "$pct" -ge 70 ] && band=70
last=$(cat "$WORK/.context-nudged" 2>/dev/null); case "$last" in ''|*[!0-9]*) last=0 ;; esac
[ "$pct" -lt 30 ] && { [ "$last" -ne 0 ] && echo 0 > "$WORK/.context-nudged"; exit 0; }
[ "$band" -gt "$last" ] || exit 0
echo "$band" > "$WORK/.context-nudged"
if [ "$band" -ge 70 ]; then
  context UserPromptSubmit "[harness] Context is at ${pct}%. Answer this prompt, then tell the user in one line: context is at ${pct}%; run /handoff now, then /clear (the handoff reloads at the next session start). Long sessions past this point get slower, costlier and less accurate."
else
  context UserPromptSubmit "[harness] Context is at ${pct}%. Answer this prompt, then remind the user in one line: context is at ${pct}%; /compact <what to keep> to continue this task, or /handoff then /clear if the task is done or changing."
fi
exit 0
