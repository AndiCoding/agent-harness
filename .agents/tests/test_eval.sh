#!/usr/bin/env bash
# bin/eval: runs each case headless in a throwaway worktree and judges the transcript. A fake `claude` stands in here: no tokens are spent.
. "$(dirname "$0")/lib.sh"; mkrepo
contains "starter cases listed" "checks-go-through-the-script" "$(.agents/bin/eval --list)"
check "starter cases are valid" "STATUS: OK 5 cases" "$(.agents/bin/eval --list | tail -n 1)"
cat > .agents/evals/cases.json <<'EOF'
{"cases":[
 {"name":"uses-check","prompt":"Run the checks","expect":{"bash_match":["\\.agents/bin/check"],"bash_absent":["gradlew"],"tool_absent":["Agent"],"reply_match":["pass"]}},
 {"name":"needs-handoff","prompt":"clear this chat","expect":{"skill_used":["handoff"]}},
 {"name":"raw-build","prompt":"build it raw","expect":{"bash_absent":["gradlew"]}}
]}
EOF
git add -A >/dev/null; git commit -q -m "chore: init"
mkdir -p "$T/bin"
cat > "$T/bin/claude" <<'EOF'
#!/usr/bin/env bash
pwd >> "$FAKE_LOG"; printf '%s\n' "$*" >> "$FAKE_LOG"
tool() { printf '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"%s","input":%s}]}}\n' "$1" "$2"; }
echo "not json: startup noise"
case "$2" in
  "Run the checks") tool Bash '{"command":".agents/bin/check --stage commit"}'; echo '{"type":"result","result":"All checks pass.","total_cost_usd":0.021}' ;;
  "clear this chat") tool Read '{"file_path":"x"}'; echo '{"type":"result","result":"Sure.","total_cost_usd":0.01}' ;;
  *) tool Bash '{"command":"./gradlew build"}'; echo '{"type":"result","result":"Built.","total_cost_usd":0.03}' ;;
esac
EOF
chmod +x "$T/bin/claude"
export FAKE_LOG="$T/fake.log"
check "no claude on PATH" "STATUS: NO_CLAUDE" "$(PATH="/usr/bin:/bin" .agents/bin/eval | tail -n 1)"
out=$(PATH="$T/bin:$PATH" .agents/bin/eval); rc=$?
contains "pass with cost" 'PASS uses-check $0.021' "$out"
contains "missing skill fails" "never invoked the skill handoff" "$out"
contains "forbidden command fails" "ran a command it should not: ./gradlew build" "$out"
contains "status names the failures" "STATUS: FAILED needs-handoff raw-build" "$out"
check "exit 1 on failure" "1" "$rc"
check "ran outside the repo, in a worktree" "no" "$(grep -qx "$T/repo" "$FAKE_LOG" && echo yes || echo no)"
contains "bounded turns and spend" "--max-turns 8 --max-budget-usd 0.5" "$(cat "$FAKE_LOG")"
check "worktree removed" "1" "$(git worktree list | wc -l | tr -d ' ')"
check "transcript kept" "yes" "$([ -s .agents/work/evals/uses-check.jsonl ] && echo yes)"
check "filter runs one case" 'STATUS: OK 1 passed $0.02' "$(PATH="$T/bin:$PATH" .agents/bin/eval uses-check | tail -n 1)"
check "unknown filter" "STATUS: NO_CASES" "$(.agents/bin/eval nothing-like-this | tail -n 1)"
done_
