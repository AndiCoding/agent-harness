#!/usr/bin/env bash
# .agents/setup: sets hooksPath, creates links and work dirs; idempotent.
. "$(dirname "$0")/lib.sh"; mkrepo
rm -rf .claude
export HARNESS_SETUP_NO_SELFTEST=1
.agents/setup >/dev/null 2>&1
check "hooksPath" ".agents/githooks" "$(git config core.hooksPath)"
check "skills link" "../.agents/skills" "$(readlink .claude/skills)"
check "work dir" "yes" "$([ -d .agents/work/scratch ] && echo yes)"
rm .claude/agents; printf '../.agents/agents' > .claude/agents
.agents/setup >/dev/null 2>&1
check "plain file replaced" "../.agents/agents" "$(readlink .claude/agents)"
contains "idempotent" "ok      .claude/skills" "$(.agents/setup 2>&1)"
done_
