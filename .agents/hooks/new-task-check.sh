#!/usr/bin/env bash
# usage: UserPromptSubmit hook. Reads the prompt JSON on stdin.
# output: once per session, a note to start a new session when the harness changed since it started; one line asking for /handoff then /clear when the prompt starts a new task; once per band, a context reminder for the user (50%: /compact, or say you want to clear; 70%: say you want to clear now); a clear-the-chat phrase gets only the handoff reminder; silent otherwise.
# verify: .agents/tests/test_new_task_check.sh
. "$(dirname "$0")/lib.sh"
prompt=$(inp '.prompt // empty')
[ -n "$prompt" ] || exit 0
case "$prompt" in /handoff*|/clear*) exit 0 ;; esac
# Upgraded while this session runs? Hooks and settings only load when a session starts: say so once.
sid=$(inp '.session_id // empty' | tr -cd 'A-Za-z0-9_-')
if [ -n "$sid" ] && [ -f "$WORK/.sessions/$sid" ]; then
  was=$(head -n 1 "$WORK/.sessions/$sid")
  if [ "$was" != warned ] && [ "$was" != "$(harness_stamp)" ]; then
    echo warned > "$WORK/.sessions/$sid"
    msg="[harness] The harness changed since this session started (upgrade or hook edit). Start a new Claude session (quit and reopen; /clear is not enough) so the new hooks and settings load."
    jq -n --arg m "$msg" '{systemMessage:$m,hookSpecificOutput:{hookEventName:"UserPromptSubmit",additionalContext:($m + " Tell the user in one line, then answer the prompt.")}}'
    exit 0
  fi
fi
cur=$(issue_id)
reason=""
ids=$(printf '%s' "$prompt" | grep -Eo '[A-Z][A-Z0-9]{1,9}-[0-9]+' | sort -u)
for i in $ids; do [ "$i" != "$cur" ] && reason="it names $i"; done
if [ -z "$reason" ] && printf '%s' "$prompt" | grep -Eiq '(^|[^a-z])(next task|new task|start (on|work)|switch to|pick up|move on to)([^a-z]|$)'; then
  reason="it starts new work"
fi
if printf '%s' "$prompt" | grep -Eiq '(clear|reset|restart|wrap up|start fresh|start over).{0,12}(chat|conversation|session|context)|(new|fresh) (chat|session|conversation)|(clear|reset|wrap up) (this|the|my|our) ?(chat|conversation|session)?$|^(i want to |let.s |please )(clear|reset|wrap up)'; then
  context UserPromptSubmit "[harness] The user wants to clear or continue elsewhere: invoke the handoff skill now (save first, then ask what to carry over). You cannot run /clear yourself."; exit 0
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
  context UserPromptSubmit "[harness] Context is at ${pct}%. Answer this prompt, then tell the user in one line: context is at ${pct}%; say \"I want to clear this chat\" (or run /handoff) and then /clear (the handoff reloads at the next session start). Long sessions past this point get slower, costlier and less accurate."
else
  context UserPromptSubmit "[harness] Context is at ${pct}%. Answer this prompt, then remind the user in one line: context is at ${pct}%; /compact <what to keep> to continue this task, or say \"I want to clear this chat\" (or /handoff) and then /clear if the task is done or changing."
fi
exit 0
