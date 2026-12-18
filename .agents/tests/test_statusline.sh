#!/usr/bin/env bash
# statusline.sh: ring + % + model + branch, /compact? past 50%, /handoff → /clear past 70%, saves % for new-task-check.
. "$(dirname "$0")/lib.sh"; mkrepo
git commit -q --allow-empty -m "chore: init"
s() { jq -nc --argjson p "$1" --arg d "$T/repo" '{context_window:{used_percentage:$p},model:{display_name:"Opus"},workspace:{project_dir:$d}}' | NO_COLOR=1 .agents/statusline.sh; }
check "low"  "○ 5% · Opus · main" "$(s 5)"
check "half" "◑ 50% · Opus · main · /compact?" "$(s 50)"
check "full" "● 91% · Opus · main · /handoff → /clear" "$(s 91.4)"
check "saved" "91" "$(cat .agents/work/.context-pct)"
check "no data" "○ 0% · ? · main" "$(jq -nc --arg d "$T/repo" '{workspace:{project_dir:$d}}' | NO_COLOR=1 .agents/statusline.sh)"
done_
