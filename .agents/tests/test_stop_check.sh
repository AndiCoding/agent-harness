#!/usr/bin/env bash
# stop-check.sh: uncommitted changes that fail lint send the agent back once; clean trees, passing checks and repeat stops are silent.
. "$(dirname "$0")/lib.sh"; mkrepo; copy_clients
check "lint passes at the start" "STATUS: OK" "$(.agents/bin/lint | tail -n 1)"
git add -A >/dev/null; git commit -q -m "chore: init"
s() { j="$1"; [ -n "$j" ] || j='{}'; hook stop-check.sh "$j"; }
check "clean tree: silent" "" "$(s)"
echo note > notes.txt
check "passing change: silent" "" "$(s)"
check "pass remembered" "yes" "$([ -s .agents/work/.stop-check-ok ] && echo yes)"
seq 1 200 >> AGENTS.md
out=$(s)
check "failing change blocks" "block" "$(printf '%s' "$out" | jq -r .decision)"
contains "reason has the status" "STATUS: PROBLEMS" "$(printf '%s' "$out" | jq -r .reason)"
contains "reason has the failing line" "AGENTS.md has" "$(printf '%s' "$out" | jq -r .reason)"
contains "user sees a line" "sent back" "$(printf '%s' "$out" | jq -r .systemMessage)"
contains "event logged" "stop-check	block" "$(cat .agents/work/harness-events.log)"
# Sent back up to three times in a row while the failure changes, then the agent may stop and the user is told.
again() { s '{"stop_hook_active":true}'; }
contains "first try is counted" "try 1 of 3" "$(printf '%s' "$out" | jq -r .reason)"
echo more >> AGENTS.md; out=$(again)
check "second try blocks" "block" "$(printf '%s' "$out" | jq -r .decision)"
contains "second try is counted" "try 2 of 3" "$(printf '%s' "$out" | jq -r .reason)"
check "a changed failure is not a repeat" "0" "$(printf '%s' "$out" | grep -c 'different approach')"
echo more >> AGENTS.md
check "third try blocks" "block" "$(again | jq -r .decision)"
echo more >> AGENTS.md; out=$(again)
check "after three tries: may stop" "null" "$(printf '%s' "$out" | jq -r .decision)"
contains "after three tries: user is told" "still fail after 3 tries" "$(printf '%s' "$out" | jq -r .systemMessage)"
contains "giving up is logged" "stop-check	gave-up" "$(cat .agents/work/harness-events.log)"
check "a new stop starts at try 1" "try 1 of 3" "$(s | jq -r .reason | grep -o 'try 1 of 3')"
# The same failure twice: one try with a different approach. If that fails the same way too, stop early and tell the user.
s >/dev/null; out=$(again)
check "same failure: sent back once more" "block" "$(printf '%s' "$out" | jq -r .decision)"
contains "same failure: asks for a different approach" "different approach" "$(printf '%s' "$out" | jq -r .reason)"
contains "same failure: asks to note the dead end" "Dead ends" "$(printf '%s' "$out" | jq -r .reason)"
contains "same failure: user sees it" "same failure" "$(printf '%s' "$out" | jq -r .systemMessage)"
out=$(again)
check "same failure again: may stop" "null" "$(printf '%s' "$out" | jq -r .decision)"
contains "same failure again: user is told" "same way" "$(printf '%s' "$out" | jq -r .systemMessage)"
check "the repeat count starts over at a new stop" "0" "$(s | grep -c 'different approach')"
again >/dev/null; echo more >> AGENTS.md
check "another failure resets the repeat count" "block" "$(again | jq -r .decision)"
# Run times in the output do not make it a new failure.
cp .agents/bin/lint ../lint.ok
slow() { printf '#!/usr/bin/env bash\necho "test_login failed in %s"\necho "STATUS: FAILED login"\n' "$1" > .agents/bin/lint; }
slow 1.24s; s >/dev/null; slow '980 ms'
contains "a new run time is the same failure" "different approach" "$(again | jq -r .reason)"
for pair in '0.123 (0.130) seconds|1.5 (2) seconds' '(0.123 seconds)|(12 seconds)' '12:00:01.123|2026-12-27 9:14:55,9' '1m 2s|58s' '1 min 3 sec|2 mins 1 secs' '1h 2m 3s|4m'; do
  slow "${pair%|*}"; s >/dev/null; slow "${pair#*|}"
  contains "same failure: $pair" "different approach" "$(again | jq -r .reason)"
done
printf '#!/usr/bin/env bash\nprintf "  812:error x\\nSTATUS: FAILED x\\n"\n' > .agents/bin/lint; s >/dev/null
printf '#!/usr/bin/env bash\nprintf "  815:error x\\nSTATUS: FAILED x\\n"\n' > .agents/bin/lint
contains "another line in the log is the same failure" "different approach" "$(again | jq -r .reason)"
slow 'a.kt:12:5'; s >/dev/null; slow 'a.kt:40:5'
check "another place in the code is not a repeat" "0" "$(again | grep -c 'different approach')"
slow '3 of 9 tests'; s >/dev/null; slow '2 of 9 tests'
check "fewer failing tests is progress" "0" "$(again | grep -c 'different approach')"
cp ../lint.ok .agents/bin/lint
jq '.stopCheckTries = 1' .agents/harness.json > x && mv x .agents/harness.json; s >/dev/null
check "own limit: second try may stop" "null" "$(s '{"stop_hook_active":true}' | jq -r .decision)"
jq 'del(.stopCheckTries)' .agents/harness.json > x && mv x .agents/harness.json
check "subagent: silent" "" "$(s '{"agent_id":"a1"}')"
# Unattended runs the commit-stage checks too, even with stopCheck lint.
git checkout -q -- AGENTS.md; rm -f .agents/work/.stop-check-ok
jq '.checks.failing = {stage:"commit", os:"any", cmd:"false"}' .agents/harness.json > x && mv x .agents/harness.json
check "attended: lint only, passes" "" "$(s)"
rm -f .agents/work/.stop-check-ok
check "unattended: commit stage blocks" "block" "$(HARNESS_MODE=unattended s | jq -r .decision)"
# A long error list is cut at 15 lines: fewer errors behind the cut is progress too.
cp .agents/harness.json ../harness.ok
errors() { jq --arg c "for i in \$(seq 1 $1); do echo error \$i; done; exit 1" '.checks = {many:{stage:"commit",os:"any",cmd:$c}}' ../harness.ok > .agents/harness.json; }
errors 25; HARNESS_MODE=unattended s >/dev/null; errors 22
check "25 to 22 errors is progress" "0" "$(HARNESS_MODE=unattended again | grep -c 'different approach')"
contains "22 errors again is a repeat" "different approach" "$(HARNESS_MODE=unattended again | jq -r .reason)"
# npm names a new log file after the time on every failure: still the same failure.
rm -f .agents/work/.stop-check-tries
jq '.checks = {npm:{stage:"commit",os:"any",cmd:"echo x >> ../runs; echo \"npm error log: 2026-12-27T14_34_48_53$(wc -l < ../runs | tr -d \" \")Z-debug-0.log\"; exit 1"}}' ../harness.ok > .agents/harness.json
HARNESS_MODE=unattended s >/dev/null
contains "npm's log name does not hide a repeat" "different approach" "$(HARNESS_MODE=unattended again | jq -r .reason)"
cp ../harness.ok .agents/harness.json
# A check that could not run (no STATUS line) is said out loud, counted like a failure and never remembered as passed.
rm -f .agents/work/.stop-check-ok .agents/work/.stop-check-tries
cp .agents/bin/lint ../lint.ok
for broken in 'if then' 'echo boom-no-jq >&2; exit 2' 'missing'; do
  if [ "$broken" = missing ]; then rm .agents/bin/lint; else printf '#!/usr/bin/env bash\n%s\n' "$broken" > .agents/bin/lint; fi
  out=$(s)
  check "$broken: blocks" "block" "$(printf '%s' "$out" | jq -r .decision)"
  contains "$broken: agent is told" "could not run" "$(printf '%s' "$out" | jq -r .reason)"
  contains "$broken: user is told" "could not run" "$(printf '%s' "$out" | jq -r .systemMessage)"
  check "$broken: not remembered as passed" "no" "$([ -e .agents/work/.stop-check-ok ] && echo yes || echo no)"
  cp ../lint.ok .agents/bin/lint; chmod +x .agents/bin/lint
done
printf '#!/usr/bin/env bash\necho boom-last-line >&2; exit 2\n' > .agents/bin/lint
contains "the last error lines are shown" "boom-last-line" "$(s | jq -r .reason)"
jq '.stopCheckTries = 1' .agents/harness.json > x && mv x .agents/harness.json
out=$(s '{"stop_hook_active":true}')
check "could not run: no endless loop" "null" "$(printf '%s' "$out" | jq -r .decision)"
contains "could not run: giving up says so" "could not run" "$(printf '%s' "$out" | jq -r .systemMessage)"
check "gave up: still not remembered" "no" "$([ -e .agents/work/.stop-check-ok ] && echo yes || echo no)"
jq 'del(.stopCheckTries)' .agents/harness.json > x && mv x .agents/harness.json
rm -f .agents/work/.stop-check-tries; mkdir .agents/work/.stop-check-tries
check "count not writable: a repeat stop is let through" "null" "$(s '{"stop_hook_active":true}' | jq -r .decision)"
rmdir .agents/work/.stop-check-tries
cp ../lint.ok .agents/bin/lint
# A check log that cannot be written is not a failed check: the hook says it could not run.
jq '.checks = {c:{stage:"commit", os:"any", cmd:"true"}}' .agents/harness.json > x && mv x .agents/harness.json
rm -rf .agents/work/logs; : > .agents/work/logs
contains "log not writable: could not run" "could not run" "$(HARNESS_MODE=unattended s | jq -r .reason)"
rm .agents/work/logs
# Without jq the hook cannot read its config or run the checks: it says so, and sends the agent back only once.
mkdir -p "$T/nojq"; for c in bash sh cat dirname git grep; do ln -s "$(command -v $c)" "$T/nojq/$c"; done
nojq() { printf '%s' "$1" | PATH="$T/nojq" "$T/repo/.agents/hooks/stop-check.sh" 2>&1; }
out=$(nojq '{}')
contains "no jq: agent is told" '"decision":"block"' "$out"; contains "no jq: names it" "jq is missing" "$out"
check "no jq: valid JSON" "block" "$(printf '%s' "$out" | jq -r .decision)"
check "no jq: second stop is let through" "null" "$(nojq '{"stop_hook_active": true}' | jq -r .decision)"
jq '.stopCheck = "off"' .agents/harness.json > x && mv x .agents/harness.json
check "no jq but off: silent" "" "$(nojq '{}')"
check "off: silent" "" "$(s)"
check "off stays off when unattended" "" "$(HARNESS_MODE=unattended s)"
check "wired in settings" "yes" "$(jq -r '.hooks.Stop[].hooks[].command' .claude/settings.json 2>/dev/null | grep -q stop-check.sh && echo yes)"
done_
