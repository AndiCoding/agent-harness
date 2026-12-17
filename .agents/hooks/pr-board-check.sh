#!/usr/bin/env bash
# usage: PostToolUse hook (Bash). Reads the tool call JSON on stdin.
# output: one line after a PR is opened (gh pr create / POST .../pulls): run the board skill's pr-impact; silent otherwise.
# verify: .agents/tests/test_pr_board_check.sh
. "$(dirname "$0")/lib.sh"
cmd=$(inp '.tool_input.command // empty')
if printf '%s' "$cmd" | grep -Eq 'gh[[:space:]]+pr[[:space:]]+create|gh[[:space:]]+api[[:space:]].*pulls([[:space:]]|$).*(-X[[:space:]]*POST|-f[[:space:]]+title)'; then
  context PostToolUse "[harness] A PR was opened. Run the board skill's pr-impact (board-scout): propose issue updates and write nothing until the user says yes."
fi
exit 0
