#!/usr/bin/env bash
# pr-board-check.sh: one line after a PR is opened, silent otherwise.
. "$(dirname "$0")/lib.sh"; mkrepo
sed 's/^provider: *[a-z]*/provider: linear/' .agents/board.md > x && mv x .agents/board.md # silent without a board
contains "gh pr create" "pr-impact" "$(hook pr-board-check.sh "$(bashcall 'gh pr create --fill')")"
contains "api POST"     "pr-impact" "$(hook pr-board-check.sh "$(bashcall 'gh api repos/o/r/pulls -X POST -f title=x')")"
check    "other"        ""          "$(hook pr-board-check.sh "$(bashcall 'git status')")"
done_
