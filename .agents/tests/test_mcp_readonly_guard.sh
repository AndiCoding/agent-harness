#!/usr/bin/env bash
# mcp-readonly-guard.sh: scout and board-scout may only call MCP read actions; others are untouched; server name is ignored.
. "$(dirname "$0")/lib.sh"; mkrepo
g() { hook mcp-readonly-guard.sh "$(jq -nc --arg t "$1" --arg a "$2" '{agent_type:$a,tool_name:$t}')"; }
U=mcp__c2c77806-f07c-4fc8-bbd3-d640093b8cda
for a in get_issue list_comments read_file_content search_docs query_x fetch_y find_z extract_images describe_c resolve_r; do
  check "allow $a" "" "$(g ${U}__$a scout)"
done
for a in save_issue delete_comment create_issue update_file share_file batch_write; do
  out=$(g ${U}__$a board-scout); check "deny $a" deny "$(decision "$out")"
done
contains "reason" "read-only" "$(g ${U}__save_issue scout)"
contains "user line" "systemMessage" "$(g ${U}__save_issue scout)"
check "server named get is not enough" deny "$(decision "$(g mcp__get__save_issue scout)")"
check "lead untouched" "" "$(g ${U}__save_issue "")"
check "coder untouched" "" "$(g ${U}__save_issue coder)"
check "no agent_type" "" "$(hook mcp-readonly-guard.sh '{"tool_name":"mcp__x__save"}')"
contains "event log" "deny	${U}__save_issue" "$(cat .agents/work/harness-events.log)"
check "malformed" "" "$(hook mcp-readonly-guard.sh 'nope')"
done_
