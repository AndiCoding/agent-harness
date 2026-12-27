#!/usr/bin/env bash
# Failed approaches survive a cleared chat: the handoff template has the section, the skill fills it, the coder reports and reads them, and a new session is shown them.
. "$(dirname "$0")/lib.sh"; mkrepo
contains "handoff template" "## Dead ends" "$(cat .agents/templates/handoff.md)"
contains "handoff skill" "## Dead ends" "$(cat .agents/skills/handoff/SKILL.md)"
contains "coder reads them" "## Dead ends" "$(cat .agents/agents/coder.md)"
check "coder reports them" "1" "$(grep -c '^DEAD ENDS:' .agents/agents/coder.md)"
git commit -q --allow-empty -m "chore: init"; git switch -q -c fix/ABC-7-bug
printf '# ABC-7 bug\n## Dead ends\n- bumped the timeout, still a race in sync.kt:42\n' > .agents/work/ABC-7.md
contains "a new session is shown them" "bumped the timeout" "$(hook session-context.sh '{"source":"clear"}')"
done_
