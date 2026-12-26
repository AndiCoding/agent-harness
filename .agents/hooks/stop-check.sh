#!/usr/bin/env bash
# usage: Stop hook (lead session). Reads the stop JSON on stdin.
# output: when the working tree changed since the last passing run, runs harness.json stopCheck (lint = .agents/bin/lint, commit = also check --stage commit, off = nothing); on failure blocks the stop with the failing lines so the agent fixes them, up to stopCheckTries times in a row (default 3), then lets it stop and tells the user. A check that could not run (no STATUS line, a log it cannot write, no jq) is reported the same way and never remembered as passed. Silent when nothing is uncommitted and when the checks pass.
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
n=$(cat "$tries" 2>/dev/null); case "$n" in ''|*[!0-9]*) n=0 ;; esac
[ "$n" -lt "$max" ] || give_up "after $max tries"
n=$((n + 1))
# A count that cannot be written would send the agent back forever: then one time is all it gets.
if ! { mkdir -p "$WORK" && echo "$n" > "$tries"; } 2>/dev/null; then
  [ "$(inp '.stop_hook_active // false')" != true ] || give_up "and the try count cannot be saved"
fi
harness_event stop-check block "$mode" - -
json_out '{decision:"block",reason:$t[0],systemMessage:$t[1]}' "[harness] Not done yet (try $n of $max): $why. $todo
$(printf '%s\n' "${out:-no output}" | tail -n 15 | cut -c1-500)" "[harness] $seen; it was sent back to fix them (try $n of $max)."
exit 0
