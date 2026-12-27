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
# A cut error list says how many more there are, so 25 and 22 errors do not look the same.
jq '.checks.many = {stage:"release",os:"any",cmd:"for i in $(seq 1 25); do echo error $i; done; exit 1"}' .agents/harness.json > x && mv x .agents/harness.json
out=$(.agents/bin/check many); contains "cut list: total" "10 more error lines (25 in all)" "$out"
check "cut list: 15 shown" 15 "$(printf '%s\n' "$out" | grep -c ':error ')"
check "short list: no total" 0 "$(.agents/bin/check b | grep -c 'more error lines')"
# A log that cannot be written is its own status, not a failed check.
rm -f .agents/work/logs/a.log; mkdir .agents/work/logs/a.log
out=$(.agents/bin/check a 2>&1); check "unwritable log exit" 3 "$?"
contains "unwritable log status" "STATUS: LOG_FAILED .agents/work/logs/a.log" "$out"
case "$out" in *FAIL\ a*|*"STATUS: FAILED"*) echo "  unwritable log called a failed check: $out"; FAILS=$((FAILS + 1)) ;; esac
out=$(.agents/bin/check --stage commit 2>&1); check "stage: a real failure still wins" 1 "$?"
contains "stage names only the failed one" "STATUS: FAILED b" "$out"; contains "stage still says the log" "NOLOG a" "$out"
jq 'del(.checks.b)' .agents/harness.json > x && mv x .agents/harness.json
out=$(.agents/bin/check --stage commit 2>&1); check "stage exit for the log" 3 "$?"
contains "stage log status" "STATUS: LOG_FAILED .agents/work/logs/a.log" "$out"
contains "lint passes it on" "STATUS: PROBLEMS" "$(jq '.checks.a.stage = "lint"' .agents/harness.json > x && mv x .agents/harness.json; .agents/bin/lint 2>&1)"
contains "lint names the status" "LOG_FAILED" "$(.agents/bin/lint 2>&1)"
rmdir .agents/work/logs/a.log
printf '#!/usr/bin/env bash\nif then\n' > .agents/bin/check
contains "lint: a check script that cannot run is not a failed check" "the lint-stage checks could not run" "$(.agents/bin/lint 2>&1)"
done_
