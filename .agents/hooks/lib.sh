#!/usr/bin/env bash
# Shared helpers for Claude Code hooks. Sourced, never run. bash 3.2 compatible.
# Every hook fails open: no jq, no config or bad input = exit 0 silently.
command -v jq >/dev/null 2>&1 || exit 0
ROOT="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
CFG="$ROOT/.agents/harness.json"
WORK="$ROOT/.agents/work"
INPUT=$(cat 2>/dev/null) || INPUT='{}'
[ -n "$INPUT" ] || INPUT='{}'

inp() { printf '%s' "$INPUT" | jq -r "$1" 2>/dev/null; }
cfg() { [ -f "$CFG" ] && jq -r "$1" "$CFG" 2>/dev/null; }

# Current issue id: from branch <type>/<ISSUE-123>-slug, else .agents/work/current.
issue_id() {
  b=$(git -C "$ROOT" branch --show-current 2>/dev/null)
  id=$(printf '%s' "$b" | sed -n 's#^[a-z]*/\([A-Za-z][A-Za-z0-9]*-[0-9][0-9]*\).*#\1#p')
  [ -z "$id" ] && [ -f "$WORK/current" ] && id=$(head -n1 "$WORK/current")
  printf '%s' "$id"
}

pre_decide() { # decision reason
  jq -n --arg d "$1" --arg r "$2" \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:$d,permissionDecisionReason:$r}}'
}
context() { # event text  -> text reaches the model
  jq -n --arg e "$1" --arg t "$2" '{hookSpecificOutput:{hookEventName:$e,additionalContext:$t}}'
}
warn() { # event text -> shown to user and model, never blocks
  jq -n --arg e "$1" --arg t "$2" '{systemMessage:$t,hookSpecificOutput:{hookEventName:$e,additionalContext:$t}}'
}
