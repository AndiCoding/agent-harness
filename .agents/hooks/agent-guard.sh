#!/usr/bin/env bash
# usage: PreToolUse hook (Agent|Task). Reads the tool call JSON on stdin.
# output: deny when a general subagent has no model; else allow + a short rules footer appended to the prompt.
# verify: .agents/tests/test_agent_guard.sh
. "$(dirname "$0")/lib.sh"
model=$(inp '.tool_input.model // empty')
st=$(inp '.tool_input.subagent_type // empty')
if [ -z "$model" ]; then
  case "$st" in
    ""|general-purpose|claude)
      pre_decide deny "Pick a subagent type from .agents/agents/ (scout, coder, architect, grader, board-scout, ui-critic) or set model: haiku (lookup, mechanical), sonnet (implementation, tests), opus (architecture, hard debugging, review)."
      exit 0 ;;
  esac
fi
# Forks already have the conversation; do not footer twice.
[ "$st" = "fork" ] && exit 0
printf '%s' "$INPUT" | jq -e '(.tool_input.prompt // "") | contains("[harness]")' >/dev/null 2>&1 && exit 0
footer="[harness] Rules: use .agents/bin scripts, no ad hoc commands (.agents/bin/help). Use the skills that fit. Stay inside your task. Extra work you find: do not do it; name it in your report, as a subtask if the board is obsidian (.agents/bin/board sub). No other board writes. End with the fixed report from .agents/templates/report.md (VERDICT line first, at most 200 words), with the key path:line in REFS so the caller does not search again; anything longer goes in .agents/work/scratch/ with the path in EVIDENCE."
printf '%s' "$INPUT" | jq --arg f "$footer" \
  '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"allow",updatedInput:(.tool_input | .prompt = ((.prompt // "") + "\n\n" + $f))}}'
exit 0
