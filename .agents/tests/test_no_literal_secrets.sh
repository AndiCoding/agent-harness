#!/usr/bin/env bash
# No literal secret-shaped strings in harness files, so secret scanners (gitleaks) in target repos stay quiet. Tests build fake keys at runtime.
. "$(dirname "$0")/lib.sh"
pat=$(sed -n "s/^pat='\(.*\)'$/\1/p" "$SRC/.agents/hooks/guard-write.sh")
check "pattern read" "yes" "$([ -n "$pat" ] && echo yes)"
hits=$(cd "$SRC" && grep -rlE -- "$pat" .agents AGENTS.md CLAUDE.md .claude/settings.json .github 2>/dev/null | grep -v '^\.agents/work/' | grep -v '^\.agents/hooks/guard-write\.sh$')
check "no literal secrets" "" "$hits"
if command -v gitleaks >/dev/null 2>&1; then
  check "gitleaks clean" "0" "$(cd "$SRC" && gitleaks dir .agents --no-banner >/dev/null 2>&1; echo $?)"
fi
done_
