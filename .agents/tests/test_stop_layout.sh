#!/usr/bin/env bash
# The fixed layout of a message that stops for the user: the template has its three lines in order, and AGENTS.md, gate-review and handoff point to it.
. "$(dirname "$0")/lib.sh"; mkrepo
t=.agents/templates/stop.md
check "template lines in order" "NEEDS YOU:,REVIEW:,RESULT:" "$(head -n 3 "$t" | sed -E 's/^([A-Z ]+:).*/\1/' | paste -sd, -)"
for f in AGENTS.md .agents/skills/gate-review/SKILL.md .agents/skills/handoff/SKILL.md; do
  contains "$f points to the template" ".agents/templates/stop.md" "$(cat "$f")"
  for l in 'NEEDS YOU:' 'REVIEW:' 'RESULT:'; do contains "$f names $l" "$l" "$(cat "$f")"; done
done
done_
