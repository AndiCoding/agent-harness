#!/usr/bin/env bash
# usage: Stop hook (lead session). Reads the stop JSON on stdin.
# output: when the working tree changed since the last passing run, runs harness.json stopCheck (lint = .agents/bin/lint, commit = also check --stage commit, off = nothing); on failure blocks the stop once with the failing lines so the agent fixes them. Silent when nothing is uncommitted, when it already sent the agent back (stop_hook_active) and when the checks pass.
# verify: .agents/tests/test_stop_check.sh
. "$(dirname "$0")/lib.sh"
[ "$(inp '.stop_hook_active // false')" = true ] && exit 0
[ -n "$(inp '.agent_id // empty')" ] && exit 0
mode=$(cfg '.stopCheck // "lint"')
case "$mode" in lint|commit) ;; *) exit 0 ;; esac
# Unattended: nobody looks before the next step, so the commit-stage checks run too.
[ "$(harness_mode)" = unattended ] && mode=commit
dirty=$(git -C "$ROOT" status --porcelain 2>/dev/null)
[ -n "$dirty" ] || exit 0
sig=$( { printf '%s\n' "$dirty"; git -C "$ROOT" diff HEAD 2>/dev/null; } | cksum)
ok="$WORK/.stop-check-ok"
[ "$(cat "$ok" 2>/dev/null)" = "$sig" ] && exit 0
out=$("$ROOT/.agents/bin/lint" 2>&1); st=$(printf '%s\n' "$out" | tail -n 1)
if [ "$st" = "STATUS: OK" ] && [ "$mode" = commit ]; then
  out=$("$ROOT/.agents/bin/check" --stage commit 2>&1); st=$(printf '%s\n' "$out" | tail -n 1)
fi
case "$st" in
  "STATUS: OK"*|"STATUS: NO_CHECKS"*) mkdir -p "$WORK" 2>/dev/null && printf '%s\n' "$sig" > "$ok"; exit 0 ;;
  "STATUS: "*) ;;
  *) exit 0 ;; # the script itself is broken: fail open, selftest catches that
esac
harness_event stop-check block "$mode" - -
jq -n --arg r "[harness] Not done yet: the checks fail on your uncommitted changes ($st). Fix these, or tell the user why they cannot be fixed, then finish.
$(printf '%s\n' "$out" | tail -n 15)" --arg u "[harness] Checks failed when the agent tried to finish ($st); it was sent back to fix them." '{decision:"block",reason:$r,systemMessage:$u}'
exit 0
