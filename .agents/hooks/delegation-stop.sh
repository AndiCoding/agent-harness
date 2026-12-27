#!/usr/bin/env bash
# usage: PreToolUse hook (all tools) and UserPromptSubmit hook, lead session only.
# output: PreToolUse: deny once harness.json stopAfter calls or stopKB of tool output are reached (0 = off);
#         Agent/Task and a new user prompt reset the counters. Delegation, questions, skills, task lists,
#         and writes under .agents/handoffs/ and .agents/work/ stay allowed so the agent can delegate or report. Silent otherwise.
# verify: .agents/tests/test_delegation_stop.sh
. "$(dirname "$0")/lib.sh"
[ -n "$(inp '.agent_id // empty')" ] && exit 0
f=$(counter_file) || exit 0
[ "$(inp '.hook_event_name // empty')" = UserPromptSubmit ] && { echo "0 0 0" > "$f"; exit 0; }
tool=$(inp '.tool_name // empty')
case "$tool" in
  Agent|Task) echo "0 0 0" > "$f"; exit 0 ;;
  AskUserQuestion|SendMessage|Skill|TodoWrite|TaskCreate|TaskUpdate|TaskList|TaskGet|TaskStop|TaskOutput|ToolSearch|ExitPlanMode|mcp__ccd_*) exit 0 ;;
  Write|Edit|MultiEdit|NotebookEdit)
    p=$(inp '.tool_input.file_path // .tool_input.notebook_path // empty')
    case "$p" in *..*) ;; "$WORK"/*|.agents/work/*|"$ROOT"/.agents/handoffs/*|.agents/handoffs/*) exit 0 ;; esac ;;
esac
n_max=$(cfg_num .stopAfter 0); kb_max=$(cfg_num .stopKB 80)
n=; b=; w=; [ -f "$f" ] && read -r n b w < "$f"; case "$n$b" in ''|*[!0-9]*) exit 0 ;; esac
kb=$((b / 1024)); why=""
[ "$n_max" -gt 0 ] && [ "$n" -ge "$n_max" ] && why="$n direct tool calls"
[ -z "$why" ] && [ "$kb_max" -gt 0 ] && [ "$kb" -ge "$kb_max" ] && why="$kb KB of tool output"
[ -n "$why" ] || exit 0
harness_event delegation-stop stop "$tool" "$n" "$kb"
pre_decide deny "[harness] Stopped: $why without delegating ($n calls, $kb KB). Do not carry on alone. Either hand the work to an agent from .agents/agents/ with a full brief (Agent tool), or end this turn with a report to the user: what the hook asked, why it cannot be done, and 2-3 solutions. Writing a handoff under ${HANDOFFS#"$ROOT"/}/ is still allowed." "[harness] Hook stopped the agent: $n tool calls, $kb KB of output without delegating. It must delegate or report to you."
exit 0
