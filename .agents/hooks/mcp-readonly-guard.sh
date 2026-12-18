#!/usr/bin/env bash
# usage: PreToolUse hook (matcher mcp__.*). Reads the tool call JSON on stdin.
# output: for scout and board-scout only, deny MCP tools whose action name (after the last "__") does not start
#         with a read verb. Server names (often UUIDs) are never matched. Silent otherwise.
# verify: .agents/tests/test_mcp_readonly_guard.sh
. "$(dirname "$0")/lib.sh"
case "$(inp '.agent_type // empty')" in scout|board-scout) ;; *) exit 0 ;; esac
tool=$(inp '.tool_name // empty'); act=${tool##*__}
case "$act" in get*|list*|read*|search*|query*|fetch*|find*|extract*|describe*|resolve*) exit 0 ;; esac
harness_event mcp-readonly-guard deny "$tool" - -
pre_decide deny "[harness] scout and board-scout use MCP read-only (get, list, read, search, query, fetch, find, extract, describe, resolve). '$act' is not a read action. Return a proposal in your report; the lead asks the user and writes." "[harness] Blocked MCP write '$act' by a read-only agent."
exit 0
