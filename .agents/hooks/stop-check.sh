#!/usr/bin/env bash
# usage: Stop hook (lead session). Reads the stop JSON on stdin.
# output: when the working tree changed since the last passing run, runs harness.json stopCheck (lint = .agents/bin/lint, commit = also check --stage commit, off = nothing); on failure blocks the stop with the failing lines so the agent fixes them, up to stopCheckTries times in a row (default 3), then lets it stop and tells the user. When the same failure comes back unchanged it asks once for a different approach, and stops early if that fails the same way. A check that could not run (no STATUS line, a log it cannot write, no jq) is reported the same way and never remembered as passed. Silent when nothing is uncommitted and when the checks pass.
# verify: .agents/tests/test_stop_check.sh
# lib.sh leaves silently without jq. The checks cannot run without it either, so say that (fixed JSON, no jq needed).
if ! command -v jq >/dev/null 2>&1; then
  input=$(cat 2>/dev/null)
  root="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
  case "$input" in *'"agent_id"'*) exit 0 ;; esac
  grep -Eq '"stopCheck"[[:space:]]*:[[:space:]]*"off"' "$root/.agents/harness.json" 2>/dev/null && exit 0
  [ -n "$(git -C "$root" status --porcelain 2>/dev/null)" ] || exit 0
  msg="[harness] The checks could not run: jq is missing, so nothing is verified. Install jq, or tell the user that it is missing."
  if printf '%s' "$input" | grep -Eq '"stop_hook_active"[[:space:]]*:[[:space:]]*true'; then printf '{"systemMessage":"%s"}\n' "$msg"
  else printf '{"decision":"block","reason":"%s","systemMessage":"%s"}\n' "$msg" "$msg"; fi
  exit 0
fi
. "$(dirname "$0")/lib.sh"
[ -n "$(inp '.agent_id // empty')" ] && exit 0
mode=$(cfg '.stopCheck // "lint"')
case "$mode" in lint|commit) ;; *) exit 0 ;; esac
# Unattended: nobody looks before the next step, so the commit-stage checks run too.
[ "$(harness_mode)" = unattended ] && mode=commit
# Tries count the times in a row this hook sent the agent back; a stop it did not cause starts again at 0.
tries="$WORK/.stop-check-tries"
[ "$(inp '.stop_hook_active // false')" = true ] || rm -f "$tries" 2>/dev/null
dirty=$(git -C "$ROOT" status --porcelain 2>/dev/null)
[ -n "$dirty" ] || { rm -f "$tries" 2>/dev/null; exit 0; }
sig=$( { printf '%s\n' "$dirty"; git -C "$ROOT" diff HEAD 2>/dev/null; } | cksum)
ok="$WORK/.stop-check-ok"
[ "$(cat "$ok" 2>/dev/null)" = "$sig" ] && { rm -f "$tries" 2>/dev/null; exit 0; }
# A script that ran ends with a STATUS line. Without one it did not run, which is neither a pass nor a failed check.
run() { out=$("$@" 2>&1); st=$(printf '%s\n' "$out" | grep '^STATUS:' | tail -n 1); }
what=lint; run "$ROOT/.agents/bin/lint"
if [ "$st" = "STATUS: OK" ] && [ "$mode" = commit ]; then what="check --stage commit"; run "$ROOT/.agents/bin/check" --stage commit; fi
case "$st" in
  "STATUS: OK"*|"STATUS: NO_CHECKS"*) mkdir -p "$WORK" 2>/dev/null && printf '%s\n' "$sig" > "$ok"; rm -f "$tries" 2>/dev/null; exit 0 ;;
  "STATUS: PROBLEMS"*|"STATUS: FAILED"*)
    why="the checks fail on your uncommitted changes ($st)"
    todo="Fix these. If a check is wrong or you cannot reach something, do not work around it: tell the user what blocks you, then finish."
    seen="Checks failed when the agent tried to finish ($st)"
    gave="still fail"; after="($st). The agent stopped with them failing: look at the last failing lines before you rely on this work." ;;
  *)
    why="the checks could not run ($what: ${st:-no STATUS line}), so nothing is verified"
    todo="Fix what stops them; the last lines are below. If you cannot, do not work around it: tell the user what blocks you, then finish."
    seen="The checks could not run when the agent tried to finish ($what: ${st:-no STATUS line})"
    gave="could not run"; after="($what: ${st:-no STATUS line}). The agent stopped and nothing is verified: run .agents/bin/$what yourself before you rely on this work." ;;
esac
give_up() {
  rm -f "$tries" 2>/dev/null
  harness_event stop-check gave-up "$mode" - -
  jq -n --arg u "[harness] The checks $gave $1 $after" '{systemMessage:$u}'
  exit 0
}
max=$(cfg_num .stopCheckTries 3); [ "$max" -gt 0 ] || max=1
# The file holds: tries so far, how often the last failure came back unchanged, and that failure's checksum.
n=; same=; last=; [ -f "$tries" ] && read -r n same last < "$tries" 2>/dev/null
case "$n" in ''|*[!0-9]*) n=0 ;; esac; case "$same" in ''|*[!0-9]*) same=0 ;; esac
[ "$n" -lt "$max" ] || give_up "after $max tries"
# The same output again, run times aside, means the last fix changed nothing: one try with a different approach, then stop.
# Taken out: the log line number check puts first, dates and clock times (npm puts one in its log name), "0.1 (0.2) seconds", and durations such as "1m 2s" or "980 ms".
now=$(printf '%s\n' "$out" | sed -E -e 's/^  [0-9]+:/  /' \
  -e 's/[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}_[0-9]{2}_[0-9]{2}_[0-9]+Z/<t>/g' \
  -e 's/[0-9]{4}-[0-9]{2}-[0-9]{2}[ T]//g' -e 's/[0-9]{1,2}:[0-9]{2}:[0-9]{2}([.,][0-9]+)?/<t>/g' \
  -e 's/[0-9]+(\.[0-9]+)? \([0-9]+(\.[0-9]+)?\) (s|seconds?)([^A-Za-z]|$)/<t>\4/g' \
  -e 's/[0-9]+(\.[0-9]+)? ?(ms|s|secs?|seconds?|m|mins?|minutes?|h|hours?)([^A-Za-z]|$)/<t>\3/g' \
  -e 's/<t>( <t>)+/<t>/g' | cksum | cut -d' ' -f1)
if [ "$now" = "$last" ]; then same=$((same + 1)); else same=0; fi
[ "$same" -lt 2 ] || give_up "the same way after $((n + 1)) attempts, also after a different approach"
if [ "$same" -eq 1 ]; then
  todo="This is the same failure as last time, so the last fix did not help. Do not repeat it: note it under Dead ends in the handoff file (${HANDOFFS#"$ROOT"/}/<issue>.md), look for the cause again and try a different approach. If that fails too, or a check is wrong, or you cannot reach something, stop and tell the user what you tried and what blocks you."
  seen="$seen, with the same failure as last time: it must try a different approach"
fi
n=$((n + 1))
# A count that cannot be written would send the agent back forever: then one time is all it gets.
if ! { mkdir -p "$WORK" && echo "$n $same $now" > "$tries"; } 2>/dev/null; then
  [ "$(inp '.stop_hook_active // false')" != true ] || give_up "and the try count cannot be saved"
fi
harness_event stop-check block "$mode" - -
json_out '{decision:"block",reason:$t[0],systemMessage:$t[1]}' "[harness] Not done yet (try $n of $max): $why. $todo
$(printf '%s\n' "${out:-no output}" | tail -n 15 | cut -c1-500)" "[harness] $seen; it was sent back to fix them (try $n of $max)."
exit 0
