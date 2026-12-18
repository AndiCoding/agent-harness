#!/usr/bin/env bash
# usage: Claude Code statusLine command (reads session JSON on stdin). Needs jq.
# output: one line: context ring + % · model · branch [· /compact? at 50% · /handoff → /clear at 70%]; also saves the % to .agents/work/.context-pct.
# verify: .agents/tests/test_statusline.sh
input=$(cat)
command -v jq >/dev/null 2>&1 || { echo "statusline: install jq"; exit 0; }
pct=$(printf '%s' "$input" | jq -r '.context_window.used_percentage // 0' | cut -d. -f1)
model=$(printf '%s' "$input" | jq -r '.model.display_name // "?"')
dir=$(printf '%s' "$input" | jq -r '.workspace.project_dir // .workspace.current_dir // .cwd // "."')
branch=$(git -C "$dir" branch --show-current 2>/dev/null)
case "$pct" in ''|*[!0-9]*) pct=0 ;; esac
[ -d "$dir/.agents/work" ] && printf '%s\n' "$pct" > "$dir/.agents/work/.context-pct" 2>/dev/null
if   [ "$pct" -lt 20 ]; then ring="○"
elif [ "$pct" -lt 40 ]; then ring="◔"
elif [ "$pct" -lt 60 ]; then ring="◑"
elif [ "$pct" -lt 80 ]; then ring="◕"
else ring="●"; fi
if [ -n "$NO_COLOR" ]; then c=""; r=""
elif [ "$pct" -lt 50 ]; then c=$'\033[32m'; r=$'\033[0m'
elif [ "$pct" -lt 75 ]; then c=$'\033[33m'; r=$'\033[0m'
else c=$'\033[31m'; r=$'\033[0m'; fi
line="${c}${ring} ${pct}%${r} · ${model}"
[ -n "$branch" ] && line="$line · $branch"
if [ "$pct" -ge 70 ]; then line="$line · ${c}/handoff → /clear${r}"; elif [ "$pct" -ge 50 ]; then line="$line · ${c}/compact?${r}"; fi
printf '%s\n' "$line"
