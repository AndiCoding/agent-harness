#!/usr/bin/env bash
# usage: Claude Code statusLine command (reads session JSON on stdin). Needs jq.
# output: one line: context ring + tokens used · model · branch [· /compact? past context.compactAt · /handoff → /clear past context.clearAt]; also saves the tokens (in K) to .agents/work/.context-k and the session's cost so far to .agents/work/.cost/<session>.
# verify: .agents/tests/test_statusline.sh
input=$(cat)
command -v jq >/dev/null 2>&1 || { echo "statusline: install jq"; exit 0; }
# Tokens in the context now; older Claude Code versions only give the percentage of the window.
k=$(printf '%s' "$input" | jq -r '.context_window as $c | (($c.total_input_tokens // 0) as $t | if $t > 0 then $t else (($c.used_percentage // 0) * ($c.context_window_size // 200000) / 100) end) / 1000 | floor')
model=$(printf '%s' "$input" | jq -r '.model.display_name // "?"')
dir=$(printf '%s' "$input" | jq -r '.workspace.project_dir // .workspace.current_dir // .cwd // "."')
branch=$(git -C "$dir" branch --show-current 2>/dev/null)
case "$k" in ''|*[!0-9]*) k=0 ;; esac
# Thresholds in tokens, the same for every window size: quality slips with length, not with the % of the window.
compact=$(jq -r '.context.compactAt // 150000' "$dir/.agents/harness.json" 2>/dev/null); case "$compact" in ''|*[!0-9]*) compact=150000 ;; esac
clear=$(jq -r '.context.clearAt // 250000' "$dir/.agents/harness.json" 2>/dev/null); case "$clear" in ''|*[!0-9]*) clear=250000 ;; esac
compact=$((compact / 1000)); clear=$((clear / 1000)); [ "$clear" -gt 0 ] || clear=250
[ -d "$dir/.agents/work" ] && printf '%s\n' "$k" > "$dir/.agents/work/.context-k" 2>/dev/null
# Per-session cost snapshot for .agents/bin/cost (Claude Code's own estimate; overwritten on every run).
sid=$(printf '%s' "$input" | jq -r '.session_id // empty' | tr -cd 'A-Za-z0-9_-')
if [ -n "$sid" ] && [ -d "$dir/.agents/work" ] && mkdir -p "$dir/.agents/work/.cost" 2>/dev/null; then
  printf '%s' "$input" | jq -r --arg b "${branch:-none}" '[(now | floor), $b, (.model.display_name // "?"), (.cost.total_cost_usd // 0), (.cost.total_duration_ms // 0), (.cost.total_api_duration_ms // 0)] | @tsv' > "$dir/.agents/work/.cost/$sid" 2>/dev/null
fi
f=$((k * 100 / clear)) # ring fills up to the clear point
if   [ "$f" -lt 20 ]; then ring="○"
elif [ "$f" -lt 40 ]; then ring="◔"
elif [ "$f" -lt 60 ]; then ring="◑"
elif [ "$f" -lt 80 ]; then ring="◕"
else ring="●"; fi
if [ -n "$NO_COLOR" ]; then c=""; r=""
elif [ "$k" -lt "$compact" ] || [ "$compact" -eq 0 ]; then c=$'\033[32m'; r=$'\033[0m'
elif [ "$k" -lt "$clear" ]; then c=$'\033[33m'; r=$'\033[0m'
else c=$'\033[31m'; r=$'\033[0m'; fi
line="${c}${ring} ${k}K${r} · ${model}"
[ -n "$branch" ] && line="$line · $branch"
if [ "$k" -ge "$clear" ]; then line="$line · ${c}/handoff → /clear${r}"; elif [ "$compact" -gt 0 ] && [ "$k" -ge "$compact" ]; then line="$line · ${c}/compact?${r}"; fi
printf '%s\n' "$line"
