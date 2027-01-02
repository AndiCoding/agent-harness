#!/usr/bin/env bash
# usage: UserPromptSubmit hook. Reads the prompt JSON on stdin.
# output: when the user types "approve brief" (design, plan, all, fast lane, review) on a line of its own, records it with bin/lane or bin/review; once per session, a note to start a new session when the harness changed since it started; one line asking for /handoff then /clear when the prompt starts a new task (not on a session's first prompt, and not for an issue id alone; judged on the user's own words, not on machine-made blocks in the prompt); once per band, a context reminder for the user (context.compactAt, default 150K tokens: /compact, or say you want to clear; context.clearAt, default 250K: say you want to clear now); a clear-the-chat phrase gets only the handoff reminder; silent otherwise.
# verify: .agents/tests/test_new_task_check.sh
. "$(dirname "$0")/lib.sh"
prompt=$(inp '.prompt // empty')
[ -n "$prompt" ] || exit 0
# A session's first prompt has nothing to hand off. Without a session id it cannot be told apart and counts as a later one.
sid=$(inp '.session_id // empty' | tr -cd 'A-Za-z0-9_-'); first=no
if [ -n "$sid" ] && [ ! -f "$WORK/.sessions/$sid.prompted" ]; then
  mkdir -p "$WORK/.sessions" 2>/dev/null && : 2>/dev/null > "$WORK/.sessions/$sid.prompted" && first=yes
fi
case "$prompt" in /handoff*|/clear*) exit 0 ;; esac
# Only the user's own words count below: machine-made blocks (agent reports, messages from other sessions, notifications, reminders, command
# output, pasted text) become a line break; a block that is never closed runs to the end.
tags='task-notification|system-reminder|side-sessions-event|ci-monitor-event|agent-message|teammate-message|cross-session-message|command-message|command-name|local-command-[a-z]+|pasted_content'
prompt=$(inp '.prompt // empty | gsub("<(?<t>'"$tags"')(?![-_A-Za-z0-9])[^>]*?(/>|>[\\s\\S]*?(</\\k<t>>|\\z))"; "\n") | gsub("(?m)^[ \t]+"; "")')
# The user's OK on a brief, design or plan. Only whole lines at the very end of
# the message count, so "do not approve the plan", "approve the plan, but ..." and a quoted phrase with a question after it do not.
item='(the )?(brief|design|plan|all|fast lane|review)'
oks=$(printf '%s\n' "$prompt" | tr 'A-Z' 'a-z' | awk -v p="^approved? $item((, | and |, and | & | [+] )$item)*[.! ]*$" '
  /^[ \t\r]*$/ { next } { sub(/\r$/, ""); if ($0 ~ p) keep = keep $0 "\n"; else keep = "" } END { printf "%s", keep }' | grep -Eo 'brief|design|plan|all|fast|review' | tr '\n' ' ')
if [ -n "$oks" ] && [ -x "$ROOT/.agents/bin/lane" ]; then
  cwd=$(inp '.cwd // empty'); top=$(git -C "${cwd:-$ROOT}" rev-parse --show-toplevel 2>/dev/null)
  # A review is recorded by bin/review, the rest by bin/lane.
  rv=""
  case " $oks" in *" review "*) rv=$(HARNESS_USER_SAID=yes HARNESS_ROOT="${top:-$ROOT}" "$ROOT/.agents/bin/review" ok 2>&1); oks=$(printf ' %s' "$oks" | sed 's/ review / /g') ;; esac
  res=""
  # shellcheck disable=SC2086 # one word per step
  case "$oks" in *[a-z]*) res=$(HARNESS_USER_SAID=yes HARNESS_ROOT="${top:-$ROOT}" "$ROOT/.agents/bin/lane" ok $oks 2>&1) ;; esac
  # One message for both; the one that went wrong decides what it says.
  if [ -z "$res" ]; then res=$rv; elif [ -n "$rv" ]; then
    case "$(printf '%s\n' "$rv" | tail -n 1)" in "STATUS: OK"*) res="$res; $(printf '%s\n' "$rv" | sed -n 's/^STATUS: OK //p')" ;; *) res=$(printf '%s\n%s\n' "$res" "$rv") ;; esac
  fi
  st=$(printf '%s\n' "$res" | sed -n 's/^STATUS: //p' | tail -n 1)
  case "$st" in
    "OK nothing"*) warn UserPromptSubmit "[harness] Nothing here waits for a review, so there was nothing to approve." ;;
    OK*) bad=$(printf '%s\n' "$res" | grep '^lane\.approvals ') # a wrong setting: the user should know why more is asked
      warn UserPromptSubmit "[harness] Recorded: ${st#OK }.${bad:+ $bad}" ;;
    OFF*) ;;
    *) warn UserPromptSubmit "[harness] The approval was not recorded (${st:-lane did not run}). $(printf '%s\n' "$res" | grep -v '^STATUS:') Fix this, tell the user, and ask for the approval again." ;;
  esac
  exit 0
fi
# Upgraded while this session runs? Hooks and settings only load when a session starts: say so once.
if [ -n "$sid" ] && [ -f "$WORK/.sessions/$sid" ]; then
  was=$(head -n 1 "$WORK/.sessions/$sid")
  if [ "$was" != warned ] && [ "$was" != "$(harness_stamp)" ]; then
    echo warned > "$WORK/.sessions/$sid"
    msg="[harness] The harness changed since this session started (upgrade or hook edit). Start a new Claude session (quit and reopen; /clear is not enough) so the new hooks and settings load."
    jq -n --arg m "$msg" '{systemMessage:$m,hookSpecificOutput:{hookEventName:"UserPromptSubmit",additionalContext:($m + " Tell the user in one line, then answer the prompt.")}}'
    exit 0
  fi
fi
[ $first = no ] || exit 0
# A new task: a clause that opens with "new task" or "next task", or tells the agent to start (do, pick up, switch to, ...) one or
# another issue and then ends or goes on with more to do ("fix ABC-2 and open a PR"), or a prompt that opens with
# "ABC-2: add ...". Anything less clear stays silent: a prompt about this task names other issues too.
cur=$(issue_id); new=""
ids=$(printf '%s' "$prompt" | grep -Eo '[A-Z][A-Z0-9]{1,9}-[0-9]+' | grep -Ev '^(UTF|SHA|ISO|RFC|AES)-' | grep -Fxv -- "${cur:--}" | sort -u | tr '\n' '|' | sed 's/|$//')
open='(^|[.!?;:,>][[:space:]]*|(^|[^a-z])(ok|okay|now|and|please|let.?s|can you|could you|i want to|i want you to)[[:space:]]+)'
verb='(start|begin|do|take|tackle|fix|finish|build|implement|work(ing)?|continue|pick up|switch|move on|go on|go ahead|go)([[:space:]]+(on|with|to))?[[:space:]]+'
start="($verb){1,2}((the|a|an|issue|task|ticket)[[:space:]]+)*"
ids="(${ids:-no issue})" # without another issue: words that nobody writes there
act='(add|build|change|commit|create|fix|implement|make|merge|move|open|push|remove|rename|replace|run|show|test|update|write)'
after='([[:space:]]*([].!?,;:<(]|$)|[[:space:]]+(-|(now|next|first|please|then|too|and then|and '"$act"')([^a-z]|$)))'
printf '%s' "$prompt" | grep -Eiq -e "$open((new|next) task|$start(new|next|another|different) task)([^a-z0-9]|\$)" \
  -e "$open(($start|next( up)?:[[:space:]]+)$ids((,|[[:space:]]+and)[[:space:]]+$ids)*|(start|begin)( on| with)? the next one)$after" && new=yes
printf '%s\n' "$prompt" | grep -m 1 . | grep -Eiq "^$ids:[[:space:]]+$act " && new=yes
if printf '%s' "$prompt" | grep -Eiq '(clear|reset|restart|wrap up|start fresh|start over).{0,12}(chat|conversation|session|context)|(new|fresh) (chat|session|conversation)|(clear|reset|wrap up) (this|the|my|our) ?(chat|conversation|session)?$|^(i want to |let.s |please )(clear|reset|wrap up)'; then
  context UserPromptSubmit "[harness] The user wants to clear or continue elsewhere: invoke the handoff skill now (save first, then ask what to carry over). You cannot run /clear yourself."; exit 0
fi
if [ -n "$new" ]; then
  context UserPromptSubmit "[harness] This prompt may be a new task (it starts new work). First run /handoff (status, plan, memories to ${HANDOFFS#"$ROOT"/}/<issue>.md, shown in chat), then suggest /clear in one line. Skip if it is the same task."
  exit 0
fi
# Context reminder: once per band (1 = context.compactAt, 2 = context.clearAt, in tokens), reset after /clear or /compact brings it under compactAt. Tokens (K) come from the status line.
k=$(cat "$WORK/.context-k" 2>/dev/null); case "$k" in ''|*[!0-9]*) exit 0 ;; esac
compact=$(( $(cfg_num .context.compactAt 150000) / 1000 )); clear=$(( $(cfg_num .context.clearAt 250000) / 1000 ))
band=0; [ "$compact" -gt 0 ] && [ "$k" -ge "$compact" ] && band=1; [ "$clear" -gt 0 ] && [ "$k" -ge "$clear" ] && band=2
last=$(cat "$WORK/.context-nudged" 2>/dev/null); case "$last" in ''|*[!0-9]*) last=0 ;; esac
[ "$last" -gt 2 ] && last=2 # value from the old percentage bands
[ "$band" -eq 0 ] && { [ "$last" -ne 0 ] && echo 0 > "$WORK/.context-nudged"; exit 0; }
[ "$band" -gt "$last" ] || exit 0
echo "$band" > "$WORK/.context-nudged"
if [ "$band" -ge 2 ]; then
  context UserPromptSubmit "[harness] Context is at ${k}K tokens. Answer this prompt, then tell the user in one line: context is at ${k}K tokens; say \"I want to clear this chat\" (or run /handoff) and then /clear (the handoff reloads at the next session start). Long sessions past this point get slower, costlier and less accurate."
else
  context UserPromptSubmit "[harness] Context is at ${k}K tokens. Answer this prompt, then remind the user in one line: context is at ${k}K tokens; /compact <what to keep> to continue this task, or say \"I want to clear this chat\" (or /handoff) and then /clear if the task is done or changing."
fi
exit 0
