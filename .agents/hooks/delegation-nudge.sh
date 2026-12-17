#!/usr/bin/env bash
# usage: PostToolUse hook (all tools) in the lead session. Reads the tool call JSON on stdin.
# output: one line every N direct tool calls in a row (harness.json nudgeAfter, 0 = off); silent otherwise.
# verify: .agents/tests/test_delegation_nudge.sh
. "$(dirname "$0")/lib.sh"
[ -n "$(inp '.agent_id // empty')" ] && exit 0
sid=$(inp '.session_id // empty'); [ -n "$sid" ] || exit 0
n_max=$(cfg '.nudgeAfter // 8'); case "$n_max" in ''|*[!0-9]*|0) exit 0 ;; esac
dir="${TMPDIR:-/tmp}/agent-harness-nudge"; mkdir -p "$dir" 2>/dev/null || exit 0
f="$dir/$(printf '%s' "$sid" | tr -c 'A-Za-z0-9_-' '_')"
case "$(inp '.tool_name // empty')" in Agent|Task) echo 0 > "$f"; exit 0 ;; esac
n=$(cat "$f" 2>/dev/null); case "$n" in ''|*[!0-9]*) n=0 ;; esac
n=$((n + 1)); echo "$n" > "$f"
[ $((n % n_max)) -eq 0 ] && context PostToolUse "[harness] $n direct tool calls in a row. If the rest is self-contained (investigation, implementation, checks), hand it to an agent from .agents/agents/ with a full brief. Otherwise carry on."
exit 0
