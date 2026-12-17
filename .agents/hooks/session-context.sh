#!/usr/bin/env bash
# usage: SessionStart hook (startup|resume|clear|compact). Reads session JSON on stdin.
# output: at most ~40 lines: where you are (branch, worktree, dirty files, issue) + the task handoff (capped at 30 lines).
# verify: .agents/tests/test_session_context.sh
. "$(dirname "$0")/lib.sh"
branch=$(git -C "$ROOT" branch --show-current 2>/dev/null)
dirty=$(git -C "$ROOT" status --porcelain 2>/dev/null | wc -l | tr -d ' ')
id=$(issue_id)
echo "[harness] branch: ${branch:-none} · worktree: $ROOT · dirty files: ${dirty:-0} · issue: ${id:-none}"
echo "[harness] Commands: .agents/bin/help. New task = /handoff, then /clear. Rules: AGENTS.md."
if [ -n "$id" ] && [ -f "$WORK/$id.md" ]; then
  echo "[harness] Handoff ($WORK/$id.md, first 30 lines):"
  head -n 30 "$WORK/$id.md"
fi
if [ -f "$WORK/board.md" ]; then
  age=$(( $(date +%s) - $(stat -c %Y "$WORK/board.md" 2>/dev/null || stat -f %m "$WORK/board.md" 2>/dev/null || date +%s) ))
  [ "$age" -gt 86400 ] && echo "[harness] .agents/work/board.md is over 24 h old: refresh it via the board skill when you need status."
fi
exit 0
