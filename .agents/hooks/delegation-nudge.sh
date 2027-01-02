#!/usr/bin/env bash
# usage: PostToolUse hook (all tools) in the lead session. Reads the tool call JSON on stdin.
# output: counts direct calls and the size of what they returned to the agent since the last Agent call or user prompt; warns once when
#         harness.json nudgeAfter (calls) or nudgeKB is crossed, and at once for one result over nudgeResultKB (15) (0 = off).
#         Left out: encoded pictures and files, edits of notes, and session, messaging and file-sending tools (side_tool in lib.sh).
# verify: .agents/tests/test_delegation_nudge.sh
. "$(dirname "$0")/lib.sh"
[ -n "$(inp '.agent_id // empty')" ] && exit 0
f=$(counter_file) || exit 0
tool=$(inp '.tool_name // empty')
side_tool "$tool" && exit 0
edit=no
case "$tool" in
  Agent|Task) echo "0 0 0" > "$f"; exit 0 ;;
  Edit|Write|MultiEdit|NotebookEdit) edit=yes
    case "$(inp '.tool_input.file_path // .tool_input.notebook_path // empty')" in *.md|*.agents/work/*|*.agents/handoffs/*) exit 0 ;; esac ;;
esac
n_max=$(cfg_num .nudgeAfter 15); kb_max=$(cfg_num .nudgeKB 40); rkb=$(cfg_num .nudgeResultKB 15)
[ "$n_max" -eq 0 ] && [ "$kb_max" -eq 0 ] && [ "$rkb" -eq 0 ] && exit 0
# The response also carries what the client keeps for itself. A shell result (it has stdout) counts as stdout and stderr, not
# the diff of the files it changed (bashEditDiff); output saved to a file (persistedOutputPath) as the 2 KB preview the agent
# gets. An edit returns one line to the agent, while its response holds the whole file: it counts as nothing.
# Encoded data is not text the model reads: pictures (Read, MCP), notebook pictures, PDFs, MCP file blobs, and Bash output that is a picture.
size=0
[ $edit = yes ] || size=$(inp '.tool_response // empty
  | if type == "object" and has("stdout") then
      (if (.persistedOutputPath // "") != "" then .stdout |= (tostring | .[0:2048]) else . end) | {stdout, stderr, isImage} else . end
  | (tojson | utf8bytelength) - ([.. | objects
  | (select(.type == "image") | .data, (.source | objects | .data)), (.file | objects | .base64), .image_data,
    (select(has("uri")) | .blob), (select(.isImage == true) | .stdout)
  | strings | length] | add // 0)'); case "$size" in ''|*[!0-9]*) size=0 ;; esac
n=; b=; w=; [ -f "$f" ] && read -r n b w < "$f"; case "$n$b$w" in *[!0-9]*) n=0; b=0; w=0 ;; esac
n=$(( ${n:-0} + 1 )); b=$(( ${b:-0} + size )); w=${w:-0}
kb=$((b / 1024)); big=0; [ "$rkb" -gt 0 ] && [ "$size" -gt $((rkb * 1024)) ] && big=1
over=0
[ "$n_max" -gt 0 ] && [ "$n" -ge "$n_max" ] && over=1
[ "$kb_max" -gt 0 ] && [ "$kb" -ge "$kb_max" ] && over=1
say=0; if [ "$big" -eq 1 ] || { [ "$over" -eq 1 ] && [ "$w" -eq 0 ]; }; then say=1; [ "$w" -ne 0 ] || w=1; fi
echo "$n $b $w" > "$f"
if [ "$say" -eq 1 ]; then
  harness_event delegation-nudge warn "$tool" "$n" "$kb"
  warn PostToolUse "[harness] $n direct tool calls in a row, $kb KB of tool output so far (last result $((size / 1024)) KB). Carry on if the task is going well. Wide searches, logs and big files that are still to come can go to an agent from .agents/agents/ with a full brief (goal, files, verify command, report), which keeps them out of this context."
fi
exit 0
