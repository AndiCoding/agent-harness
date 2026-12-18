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

pre_decide() { # decision reason [user-visible line]
  jq -n --arg d "$1" --arg r "$2" --arg u "${3:-}" \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:$d,permissionDecisionReason:$r}} | if $u != "" then .systemMessage = $u else . end'
}
context() { # event text  -> text reaches the model
  jq -n --arg e "$1" --arg t "$2" '{hookSpecificOutput:{hookEventName:$e,additionalContext:$t}}'
}
warn() { # event text -> shown to user and model, never blocks
  jq -n --arg e "$1" --arg t "$2" '{systemMessage:$t,hookSpecificOutput:{hookEventName:$e,additionalContext:$t}}'
}

# Log one line per warn/stop/deny to .agents/work/harness-events.log (tab separated, last 200 lines).
# Never logs tool input or output. Any failure is ignored.
harness_event() { # hook event tool calls kb
  ( mkdir -p "$WORK" && f="$WORK/harness-events.log" &&
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" "$2" "$(printf '%s' "$3" | tr -d '\t\n')" "${4:--}" "${5:--}" >> "$f" &&
    [ "$(wc -l < "$f")" -gt 200 ] && tail -n 200 "$f" > "$f.tmp" && mv "$f.tmp" "$f" ) 2>/dev/null
  return 0
}
# Per-session counter file "calls bytes warned"; prints its path, fails without a session id.
counter_file() {
  sid=$(inp '.session_id // empty'); [ -n "$sid" ] || return 1
  d="${TMPDIR:-/tmp}/agent-harness-nudge"; mkdir -p "$d" 2>/dev/null || return 1
  printf '%s/%s' "$d" "$(printf '%s' "$sid" | tr -c 'A-Za-z0-9_-' '_')"
}
cfg_num() { # jq-path default -> non-negative integer (bad values count as 0 = off)
  v=$(cfg "$1 // $2"); case "$v" in ''|*[!0-9]*) v=0 ;; esac; printf '%s' "$v"
}
