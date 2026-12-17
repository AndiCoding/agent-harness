#!/usr/bin/env bash
# bin/triage: fixed categories from log patterns; --rerun detects FLAKY.
. "$(dirname "$0")/lib.sh"; mkrepo
L=.agents/work/logs; mkdir -p $L
tr_() { printf '%s\n' "$2" > "$L/$1.log"; .agents/bin/triage "$1" $3 | tail -n1 | cut -d' ' -f2; }
check "env"     "ENV"       "$(tr_ a 'bash: xcbeautify: command not found')"
check "build"   "BUILD"     "$(tr_ b 'e: file.kt:3:5 Unresolved reference: foo')"
check "test"    "REAL_FAIL" "$(tr_ c '3 tests completed, 1 failed')"
check "unknown" "UNKNOWN"   "$(tr_ d 'something went wrong: error 42')"
check "passing" "OK_PASSING" "$(tr_ e 'all good')"
jq '.checks.f = {stage:"commit",os:"any",cmd:"true"}' .agents/harness.json > x && mv x .agents/harness.json
check "flaky"   "FLAKY"     "$(tr_ f 'AssertionError: expected 1' --rerun)"
.agents/bin/triage nolog >/dev/null; check "usage" 2 "$?"
done_
