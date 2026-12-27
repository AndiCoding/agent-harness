#!/usr/bin/env bash
# usage: PostToolUse hook (Bash). Reads the tool call JSON on stdin.
# output: one line after a PR is opened (gh pr create / POST .../pulls): run the board skill's pr-impact (obsidian: bin/board review); silent otherwise and without a board.
# verify: .agents/tests/test_pr_board_check.sh
. "$(dirname "$0")/lib.sh"
cmd=$(inp '.tool_input.command // empty')
if printf '%s' "$cmd" | grep -Eq 'gh[[:space:]]+pr[[:space:]]+create|gh[[:space:]]+api[[:space:]].*pulls([[:space:]]|$).*(-X[[:space:]]*POST|-f[[:space:]]+title)'; then
  case "$(board_provider)" in
    ''|none) ;;
    obsidian) id=$(issue_id)
      context PostToolUse "[harness] A PR was opened. Run .agents/bin/board review ${id:-<id>} and link the PR in the vault's project STATUS note, not the reverse: nothing from the vault goes in the PR." ;;
    *) context PostToolUse "[harness] A PR was opened. Run the board skill's pr-impact (board-scout): propose issue updates and write nothing until the user says yes." ;;
  esac
fi
exit 0
