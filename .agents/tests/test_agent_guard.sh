#!/usr/bin/env bash
# agent-guard.sh: general subagents need a model; footer appended once.
. "$(dirname "$0")/lib.sh"; mkrepo
a() { hook agent-guard.sh "$(jq -nc --arg t "$1" --arg m "$2" '{tool_name:"Agent",tool_input:({prompt:"do x"} + (if $t=="" then {} else {subagent_type:$t} end) + (if $m=="" then {} else {model:$m} end))}')"; }
check "untyped, no model"   "deny"  "$(decision "$(a '' '')")"
check "general-purpose"     "deny"  "$(decision "$(a general-purpose '')")"
check "with model"          "allow" "$(decision "$(a general-purpose haiku)")"
check "custom agent"        "allow" "$(decision "$(a scout '')")"
check "fork untouched"      ""      "$(a fork '')"
contains "footer added" "[harness]" "$(a coder '' | jq -r '.hookSpecificOutput.updatedInput.prompt')"
once=$(hook agent-guard.sh "$(jq -nc '{tool_input:{subagent_type:"coder",prompt:"x [harness] y"}}')")
check "footer only once"    ""      "$once"
# Reports carry code refs, so the caller does not search again.
contains "footer asks for REFS" "path:line in REFS" "$(a coder '' | jq -r '.hookSpecificOutput.updatedInput.prompt')"
check "template has REFS" "1" "$(grep -c '^REFS:' .agents/templates/report.md)"
for f in .agents/agents/*.md; do
  grep -q 'SUMMARY / FILES' "$f" && ! grep -q 'SUMMARY / FILES / REFS' "$f" && { echo "  $f report fields lack REFS"; FAILS=$((FAILS + 1)); }
done
done_
