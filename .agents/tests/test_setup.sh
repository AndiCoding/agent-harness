#!/usr/bin/env bash
# .agents/setup: idempotent; never takes over another tool's git hooks or a real .claude folder.
. "$(dirname "$0")/lib.sh"; mkrepo
rm -rf .claude
s() { .agents/setup --quick 2>&1 | tail -n1; }
check "fresh" "STATUS: OK" "$(s)"
check "hooksPath" ".agents/githooks" "$(git config core.hooksPath)"
check "skills link" "../.agents/skills" "$(readlink .claude/skills)"
check "work dir" "yes" "$([ -d .agents/work/scratch ] && echo yes)"
check "marker" "OK $(cat .agents/VERSION) committed" "$(cat .agents/work/.setup)"
check "idempotent" "STATUS: OK" "$(s)"
rm .claude/agents; printf '../.agents/agents' > .claude/agents
s >/dev/null; check "plain file replaced" "../.agents/agents" "$(readlink .claude/agents)"
# another tool owns the hooks
git config core.hooksPath .husky
check "husky kept" "STATUS: HOOKS_PATH_TAKEN .husky" "$(s)"
check "not overwritten" ".husky" "$(git config core.hooksPath)"
check "force" "STATUS: OK" "$(.agents/setup --quick --force-hooks | tail -n1)"
git config --unset core.hooksPath; printf '#!/bin/sh\n' > .git/hooks/pre-commit
contains "custom .git/hooks kept" "HOOKS_PATH_TAKEN" "$(s)"
check "still unset" "" "$(git config core.hooksPath)"
rm .git/hooks/pre-commit
# a real skills folder is never replaced
rm .claude/skills; mkdir -p .claude/skills/mine
check "real folder kept" "STATUS: SKILLS_DIR_TAKEN .claude/skills" "$(s)"
check "folder intact" "yes" "$([ -d .claude/skills/mine ] && echo yes)"
done_
