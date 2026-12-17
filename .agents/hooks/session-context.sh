#!/usr/bin/env bash
# usage: SessionStart hook (startup|resume|clear|compact). Reads session JSON on stdin.
# output: at most ~40 lines: where you are (branch, worktree, dirty files, issue) + the task handoff (capped at 30 lines).
# verify: .agents/tests/test_session_context.sh
. "$(dirname "$0")/lib.sh"
# Fresh clone or worktree without setup: run it (idempotent, local only) and say so.
if [ "$(git -C "$ROOT" config core.hooksPath 2>/dev/null)" != ".agents/githooks" ] || [ ! -e "$ROOT/.claude/skills" ] || [ ! -e "$ROOT/.claude/agents" ]; then
  if [ -x "$ROOT/.agents/setup" ] && "$ROOT/.agents/setup" --quick >/dev/null 2>&1; then
    echo "[harness] Setup was missing and has just run (.agents/setup --quick: git hooks, .claude links). Tell the user in one line."
  else
    echo "[harness] Setup is missing and failed to run: ask the user to run .agents/setup."
  fi
fi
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
