#!/usr/bin/env bash
# bin/check: runs named checks and stages, logs to .agents/work/logs, exit codes 0/1/2.
. "$(dirname "$0")/lib.sh"; mkrepo
jq '.checks = {a:{stage:"commit",os:"any",cmd:"echo hi"}, b:{stage:"commit",os:"any",cmd:"echo boom: error here; exit 3"}, m:{stage:"platform",os:"nosuchos",cmd:"true"}}' .agents/harness.json > x && mv x .agents/harness.json
out=$(.agents/bin/check a); contains "pass line" "PASS a" "$out"; contains "status ok" "STATUS: OK" "$out"
check "log written" "hi" "$(cat .agents/work/logs/a.log)"
out=$(.agents/bin/check b); rc=$?
check "fail exit" 1 "$rc"; contains "fail line" "FAIL b (exit 3" "$out"; contains "status failed" "STATUS: FAILED b" "$out"; contains "error excerpt" "boom: error here" "$out"
out=$(.agents/bin/check --stage commit); check "stage exit" 1 "$?"
contains "stage runs a" "PASS a" "$out"
contains "skip other os" "SKIP m (needs nosuchos)" "$(.agents/bin/check --stage platform --os linux)"
.agents/bin/check nope >/dev/null 2>&1; check "unknown = usage" 2 "$?"
check "list" "3" "$(.agents/bin/check --list | wc -l | tr -d ' ')"
done_
