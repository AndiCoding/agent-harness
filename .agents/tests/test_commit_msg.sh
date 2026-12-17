#!/usr/bin/env bash
# githooks/commit-msg: Conventional Commits only.
. "$(dirname "$0")/lib.sh"; mkrepo
m() { printf '%s\n' "$1" > "$T/msg"; .agents/githooks/commit-msg "$T/msg" >/dev/null 2>&1; echo $?; }
check "feat"            0 "$(m 'feat: add ring')"
check "scope + bang"    0 "$(m 'feat(api)!: drop v1 endpoints')"
check "merge"           0 "$(m 'Merge branch x')"
check "no type"         1 "$(m 'add ring')"
check "unknown type"    1 "$(m 'feature: add ring')"
check "no space"        1 "$(m 'fix:bug')"
check "too long"        1 "$(m "fix: $(printf 'x%.0s' $(seq 100))")"
check "comment first"   0 "$(m "$(printf '# comment\nfix: bug')")"
done_
