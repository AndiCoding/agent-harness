#!/usr/bin/env bash
# statusline.sh: ring + tokens + model + branch, /compact? past context.compactAt, /handoff → /clear past context.clearAt, saves K tokens for new-task-check.
. "$(dirname "$0")/lib.sh"; mkrepo
git commit -q --allow-empty -m "chore: init"
s() { jq -nc --argjson t "$1" --arg d "$T/repo" '{context_window:{total_input_tokens:$t,context_window_size:1000000},model:{display_name:"Opus"},workspace:{project_dir:$d}}' | NO_COLOR=1 .agents/statusline.sh; }
check "low"  "○ 20K · Opus · main" "$(s 20000)"
check "compact point" "◕ 150K · Opus · main · /compact?" "$(s 150400)"
check "clear point"   "● 260K · Opus · main · /handoff → /clear" "$(s 260000)"
check "saved" "260" "$(cat .agents/work/.context-k)"
check "1M window, 30% is past clear" "● 300K · Opus · main · /handoff → /clear" "$(s 300000)"
check "old version: % of window" "◑ 120K · Opus · main" "$(jq -nc --arg d "$T/repo" '{context_window:{used_percentage:60,context_window_size:200000},model:{display_name:"Opus"},workspace:{project_dir:$d}}' | NO_COLOR=1 .agents/statusline.sh)"
jq '.context.compactAt = 50000 | .context.clearAt = 100000' .agents/harness.json > x && mv x .agents/harness.json
check "own thresholds" "◕ 60K · Opus · main · /compact?" "$(s 60000)"
check "no data" "○ 0K · ? · main" "$(jq -nc --arg d "$T/repo" '{workspace:{project_dir:$d}}' | NO_COLOR=1 .agents/statusline.sh)"
done_
