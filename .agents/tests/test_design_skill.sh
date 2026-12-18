#!/usr/bin/env bash
# design skill: every path it names exists in the harness, and the gate table and ui-critic point to it.
. "$(dirname "$0")/lib.sh"
S="$SRC/.agents/skills/design/SKILL.md"
for f in .agents/templates/design-brief.md .agents/agents/ui-critic.md .agents/skills/intake-qa/SKILL.md; do
  check "exists $f" "yes" "$([ -f "$SRC/$f" ] && echo yes)"
done
contains "template path in skill" ".agents/templates/design-brief.md" "$(cat "$S")"
contains "gate 2 uses design" '`design` skill' "$(grep '^| 2 ' "$SRC/AGENTS.md")"
contains "ui-critic knows gate 2" "docs/design/<ISSUE>/brief.md" "$(cat "$SRC/.agents/agents/ui-critic.md")"
contains "no external assets rule" "no CDN" "$(cat "$S")"
done_
