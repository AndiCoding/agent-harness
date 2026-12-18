#!/usr/bin/env bash
# statusline.sh saves each session's cost so far; bin/cost lists sessions and sums them, filtered by branch text.
. "$(dirname "$0")/lib.sh"; mkrepo
git commit -q --allow-empty -m "chore: init"
check "nothing recorded" "STATUS: OK_NONE" "$(.agents/bin/cost)"
s() { jq -nc --arg s "$1" --argjson c "$2" --arg d "$T/repo" '{session_id:$s,cost:{total_cost_usd:$c,total_duration_ms:900000,total_api_duration_ms:120000},model:{display_name:"Opus"},workspace:{project_dir:$d}}' | NO_COLOR=1 .agents/statusline.sh >/dev/null; }
s s1 0.5; s s1 1.25
git switch -q -c feat/ABC-1-thing
s s2 0.76; s '../s3' 1
out=$(.agents/bin/cost)
contains "latest value per session" '$1.25 2m Opus main' "$out"
contains "branch recorded" '$0.76 2m Opus feat/ABC-1-thing' "$out"
contains "total" 'STATUS: OK 3 sessions $3.01 6m' "$out"
check "filter by issue" 'STATUS: OK 2 sessions $1.76 4m' "$(.agents/bin/cost ABC-1 | tail -n 1)"
check "filter without match" "STATUS: OK_NONE" "$(.agents/bin/cost XYZ-9)"
check "session id cannot leave the folder" "3" "$(ls .agents/work/.cost | wc -l | tr -d ' ')"
check "no session id: nothing saved" "3" "$(jq -nc --arg d "$T/repo" '{workspace:{project_dir:$d}}' | .agents/statusline.sh >/dev/null; ls .agents/work/.cost | wc -l | tr -d ' ')"
done_
