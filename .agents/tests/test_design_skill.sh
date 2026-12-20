#!/usr/bin/env bash
# design skill: every path it names exists in the harness, and the gate table and ui-critic point to it.
. "$(dirname "$0")/lib.sh"
S="$SRC/.agents/skills/design/SKILL.md"
for f in .agents/templates/design-brief.md .agents/agents/ui-critic.md .agents/skills/intake-qa/SKILL.md; do
  check "exists $f" "yes" "$([ -f "$SRC/$f" ] && echo yes)"
done
contains "template path in skill" ".agents/templates/design-brief.md" "$(cat "$S")"
contains "gate 2 uses design" '`design` skill' "$(grep '^| 2 ' "$SRC/.agents/skills/gate-review/SKILL.md")"
contains "ui-critic knows gate 2" "docs/design/<ISSUE>/brief.md" "$(cat "$SRC/.agents/agents/ui-critic.md")"
contains "no external assets rule" "no CDN" "$(cat "$S")"
for f in README.md CLAUDE.md decisions.md; do check "design template $f" "yes" "$([ -f "$SRC/.agents/templates/design/$f" ] && echo yes)"; done
check "nested CLAUDE.md imports README" "@README.md" "$(cat "$SRC/.agents/templates/design/CLAUDE.md")"
for r in "Build only from mockups marked **chosen**" "Open the PNG before the source file" "decisions.md\` wins" "Never hand-edit an exported mockup"; do
  contains "reading rule: $r" "$r" "$(cat "$SRC/.agents/templates/design/README.md")"
done
contains "skill exports artifacts" "export it to \`docs/design/\`" "$(cat "$S")"
contains "skill runs gate-check 2" "gate-check 2" "$(cat "$S")"
contains "architect saves diagrams" "docs/architecture/" "$(cat "$SRC/.agents/agents/architect.md")"
contains "board-scout links designs" "main-branch URL" "$(cat "$SRC/.agents/agents/board-scout.md")"
contains "AGENTS.md points to design README" "docs/design/README.md" "$(cat "$SRC/AGENTS.md")"
check "root CLAUDE.md does not import it" "" "$(grep 'docs/design' "$SRC/CLAUDE.md")"
done_
