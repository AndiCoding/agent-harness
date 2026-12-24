#!/usr/bin/env bash
# usage: Stop hook (lead session). Reads the stop JSON on stdin.
# output: when the working tree changed since the last passing run, runs harness.json stopCheck (lint = .agents/bin/lint, commit = also check --stage commit, off = nothing); on failure blocks the stop with the failing lines so the agent fixes them, up to stopCheckTries times in a row (default 3), then lets it stop and tells the user. Silent when nothing is uncommitted and when the checks pass.
# verify: .agents/tests/test_stop_check.sh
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
out=$("$ROOT/.agents/bin/lint" 2>&1); st=$(printf '%s\n' "$out" | tail -n 1)
if [ "$st" = "STATUS: OK" ] && [ "$mode" = commit ]; then
  out=$("$ROOT/.agents/bin/check" --stage commit 2>&1); st=$(printf '%s\n' "$out" | tail -n 1)
fi
case "$st" in
  "STATUS: OK"*|"STATUS: NO_CHECKS"*) mkdir -p "$WORK" 2>/dev/null && printf '%s\n' "$sig" > "$ok"; rm -f "$tries" 2>/dev/null; exit 0 ;;
  "STATUS: "*) ;;
  *) exit 0 ;; # the script itself is broken: fail open, selftest catches that
esac
max=$(cfg_num .stopCheckTries 3); [ "$max" -gt 0 ] || max=1
n=$(cat "$tries" 2>/dev/null); case "$n" in ''|*[!0-9]*) n=0 ;; esac
if [ "$n" -ge "$max" ]; then
  rm -f "$tries" 2>/dev/null
  harness_event stop-check gave-up "$mode" - -
  jq -n --arg u "[harness] The checks still fail after $max tries ($st). The agent stopped with them failing: look at the last failing lines before you rely on this work." '{systemMessage:$u}'
  exit 0
fi
n=$((n + 1)); mkdir -p "$WORK" 2>/dev/null && echo "$n" > "$tries"
harness_event stop-check block "$mode" - -
jq -n --arg r "[harness] Not done yet (try $n of $max): the checks fail on your uncommitted changes ($st). Fix these. If a check is wrong or you cannot reach something, do not work around it: tell the user what blocks you, then finish.
$(printf '%s\n' "$out" | tail -n 15)" --arg u "[harness] Checks failed when the agent tried to finish ($st); it was sent back to fix them (try $n of $max)." '{decision:"block",reason:$r,systemMessage:$u}'
exit 0
