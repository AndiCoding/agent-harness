#!/usr/bin/env bash
# board skill: its Obsidian table has every status code bin/board can print, and the move cancels an old issue only after the new note is shown.
. "$(dirname "$0")/lib.sh"
S=$(cat "$SRC/.agents/skills/board/SKILL.md")
# Codes passed to out(), and those the "# output:" header line lists.
codes=$({ grep -oE '(^|[^A-Za-z_])out [A-Z_]{2,}' "$SRC/.agents/bin/board"; grep '^# output:' "$SRC/.agents/bin/board" | grep -oE '(STATUS:|\|) [A-Z_]{2,}'; } | grep -oE '[A-Z_]{2,}$' | sort -u)
contains "codes were read from the script" "NOT_YOURS" "$codes"
table=$(printf '%s\n' "$S" | sed -n '/^## Obsidian/,/^## Move to another board/p')
for c in $codes; do contains "board code $c is in the table" "| $c " "$table"; done

move=$(printf '%s\n' "$S" | sed -n '/^## Move to another board/,$p')
contains "only issues in progress move" "Only issues in progress (including in review) are migrated" "$move"
contains "one yes" "ONE yes" "$move"
contains "no second note" "never make a second" "$move"
step=$(printf '%s\n' "$move" | grep 'mark the old issue as cancelled')
contains "cancel only after show" 'board show <id>' "${step%%mark the old issue as cancelled*}"
contains "cancel waits" "Only then mark the old issue as cancelled" "$step"
check "cancel is said once" "1" "$(printf '%s\n' "$move" | grep -c 'mark the old issue')"

contains "board-scout sends obsidian to the script" "NO_BOARD" "$(grep 'obsidian' "$SRC/.agents/agents/board-scout.md")"
# The subtask rule: said in AGENTS.md and the skill; the footer and report template say where extra work goes.
contains "skill: a subtask needs no yes" "a subtask of it" "$(printf '%s\n' "$table" | grep '^\*\*Writes')"
contains "AGENTS.md: stay inside the task" "Stay inside the task you were given" "$(cat "$SRC/AGENTS.md")"
contains "footer: extra work is a subtask" "board sub" "$(grep '^footer=' "$SRC/.agents/hooks/agent-guard.sh")"
contains "report template" "subtask" "$(grep '^OPEN:' "$SRC/.agents/templates/report.md")"
done_
