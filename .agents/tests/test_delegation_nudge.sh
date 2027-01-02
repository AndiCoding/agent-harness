#!/usr/bin/env bash
# delegation-nudge.sh: warns once on calls or KB, at once on one big result; resets on Agent; silent in subagents; 0 = off; logs events.
. "$(dirname "$0")/lib.sh"; mkrepo
export TMPDIR="$T"
jq '.nudgeAfter = 3 | .nudgeKB = 10' .agents/harness.json > x && mv x .agents/harness.json
c() { hook delegation-nudge.sh "$(jq -nc --arg t "$1" --arg r "${2:-ok}" --arg s "${3:-s1}" '{session_id:$s,tool_name:$t,tool_response:$r}')"; }
big() { head -c "$1" /dev/zero | tr '\0' x; }
check    "call 1" "" "$(c Read)"; check "call 2" "" "$(c Read)"
out=$(c Bash); contains "call 3" "3 direct tool calls" "$out"; contains "offers an agent" ".agents/agents/" "$out"
contains "fits who was given the task" "you may finish it yourself" "$out"; contains "fits who hands out tasks" "If you hand out tasks" "$out"
for w in alone "stop"; do case "$out" in *"$w"*) check "no command to stop" "no $w" "$out" ;; esac; done
check "user line" "warn" "$(decision "$out")"
check "not again" "" "$(c Read)"
c Agent >/dev/null; check "reset" "" "$(c Read)"
check "subagent silent" "" "$(hook delegation-nudge.sh '{"session_id":"s1","agent_id":"a1","tool_name":"Read"}')"
# size: 4 KB x 3 crosses 10 KB at call 3 of a fresh session, calls stay under nudgeAfter via a high limit
jq '.nudgeAfter = 0' .agents/harness.json > x && mv x .agents/harness.json
check "kb 1" "" "$(c Read "$(big 4000)" k)"; check "kb 2" "" "$(c Read "$(big 4000)" k)"
contains "kb 3" "KB of tool output" "$(c Read "$(big 4000)" k)"
check "kb not again" "" "$(c Read "$(big 4000)" k)"
contains "single big result" "KB of tool output" "$(c Read "$(big 20000)" k2)"
contains "event log" "warn	Read" "$(cat .agents/work/harness-events.log)"
check "no output in log" "no" "$(grep -q xxxx .agents/work/harness-events.log && echo yes || echo no)"
# pictures are not text: base64 image data is left out of the size, text beside it and other "data" fields count
pic() { # session response-jq-filter   ($b is 50 KB of base64)
  f="{session_id:\$s,tool_name:\"Read\",tool_response:(. as \$b | $2)}" # a variable: bash 3.2 mangles braces quoted inside $( )
  j=$(big 50000 | jq -Rc --arg s "$1" "$f"); hook delegation-nudge.sh "$j"
}
check "image source.data" "" "$(pic i1 '[{type:"image",source:{type:"base64",media_type:"image/png",data:$b}}]')"
check "image data"        "" "$(pic i2 '{content:[{type:"image",data:$b,mimeType:"image/png"}]}')"
check "image file.base64" "" "$(pic i3 '{type:"image",file:{base64:$b,type:"image/png"}}')"
check "shell picture"     "" "$(pic i6 '{stdout:("data:image/png;base64,"+$b),stderr:"",isImage:true}')"
check "notebook picture"  "" "$(pic i7 '{type:"notebook",file:{cells:[{outputs:[{output_type:"display_data",image:{image_data:$b,media_type:"image/png"}}]}]}}')"
check "PDF file"          "" "$(pic i8 '{type:"pdf",file:{filePath:"a.pdf",base64:$b}}')"
check "MCP resource blob" "" "$(pic i9 '{content:[{type:"resource",resource:{uri:"a.png",mimeType:"image/png",blob:$b}}]}')"
contains "shell text"     "KB of tool output" "$(pic i10 '{stdout:$b,stderr:"",isImage:false}')"
contains "text beside picture" "last result 48 KB" "$(pic i4 '[{type:"image",data:$b},{type:"text",text:$b}]')"
contains "non-image data" "KB of tool output" "$(pic i5 '{type:"text",data:$b}')"
# only what the agent got back counts; the response also carries what the client keeps for itself
r() { # session tool response-jq-filter [path]   ($b is 50 KB)
  f="{session_id:\$s,tool_name:\$t,tool_input:{file_path:\$p},tool_response:(. as \$b | $3)}"
  j=$(big 50000 | jq -Rc --arg s "$1" --arg t "$2" --arg p "${4:-src/a.kt}" "$f"); hook delegation-nudge.sh "$j"
}
counted() { cut -d' ' -f"$2" "$T/agent-harness-nudge/$1" 2>/dev/null; } # session field: 1 = calls, 2 = bytes
check "the diff the client adds to a Bash result" "" "$(r r1 Bash '{stdout:"ok",stderr:"",isImage:false,bashEditDiff:{files:[$b]}}')"
check "one line is a few bytes" "yes" "$([ "$(counted r1 2)" -lt 100 ] && echo yes || counted r1 2)"
check "output saved to a file" "" "$(r r2 Bash '{stdout:$b[0:30000],stderr:"",persistedOutputPath:"/x/y.txt",persistedOutputSize:50000}')"
check "counts as its 2 KB preview" "yes" "$([ "$(counted r2 2)" -gt 2000 ] && [ "$(counted r2 2)" -lt 2200 ] && echo yes || counted r2 2)"
contains "output in the chat counts" "last result 48 KB" "$(r r3 Bash '{stdout:$b,stderr:""}')"
contains "errors count" "last result 48 KB" "$(r r4 Bash '{stdout:"",stderr:$b}')"
for t in Edit Write MultiEdit NotebookEdit; do
  check "$t returns one line" "" "$(r "e$t" $t '{filePath:"src/a.kt",originalFile:$b,content:$b,structuredPatch:[$b]}')"; check "$t: bytes" 0 "$(counted "e$t" 2)"; check "$t: a call" 1 "$(counted "e$t" 1)"
done
for p in docs/x.md "$T/repo/.agents/work/x.json" .agents/handoffs/x.txt; do check "a note: $p" "" "$(r note Edit '{originalFile:$b}' "$p")"; done
check "notes are no calls" "" "$(counted note 1)"
for t in SendMessage SendUserFile AskUserQuestion TodoWrite TaskUpdate Skill ToolSearch mcp__ccd_session_mgmt__clear_session; do check "left out: $t" "" "$(r side $t '{x:$b}')"; done
check "they are no calls" "" "$(counted side 1)"
contains "an agent's output counts" "last result 48 KB" "$(r r5 TaskOutput '{x:$b}')"; contains "other MCP tools count" "last result 48 KB" "$(r r6 mcp__x__get '{x:$b}')"
jq ".nudgeKB = 0 | .nudgeResultKB = 0" .agents/harness.json > x && mv x .agents/harness.json
check "both off" "" "$(c Read "$(big 50000)" k3)"
check "malformed input" "" "$(hook delegation-nudge.sh 'not json')"
done_
