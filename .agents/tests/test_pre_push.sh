#!/usr/bin/env bash
# githooks/pre-push: blocks main, runs commit-stage checks otherwise.
. "$(dirname "$0")/lib.sh"; mkrepo
jq '.checks = {ok:{stage:"commit",os:"any",cmd:"true"}}' .agents/harness.json > x && mv x .agents/harness.json
pp() { printf 'refs/heads/x abc %s def\n' "$1" | .agents/githooks/pre-push >/dev/null 2>&1; echo $?; }
check "main blocked"   1 "$(pp refs/heads/main)"
check "branch ok"      0 "$(pp refs/heads/feat/ABC-1-x)"
contains "says what it runs" "pre-push: running commit checks" "$(printf 'refs/heads/x abc refs/heads/x def\n' | .agents/githooks/pre-push 2>&1 >/dev/null)"
check "bootstrap main" 0 "$(HARNESS_ALLOW_MAIN_PUSH=1 pp refs/heads/main)"
jq '.checks.bad = {stage:"commit",os:"any",cmd:"false"}' .agents/harness.json > x && mv x .agents/harness.json
check "failing check"  1 "$(pp refs/heads/feat/ABC-1-x)"
done_
