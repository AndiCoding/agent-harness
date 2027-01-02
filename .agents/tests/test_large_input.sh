#!/usr/bin/env bash
# Hooks on very large input: text goes to other programs through stdin, never as an argument (Linux caps one
# argument at 128 KB). A hook that hits the cap prints no JSON, so its decision is lost.
. "$(dirname "$0")/lib.sh"; mkrepo; copy_clients
head -c 140000 /dev/zero | tr '\0' x > "$T/big"
json() { jq -Rsc "$1" < "$T/big"; } # jq filter; "." is the large text
# The same cap on every system, so macOS finds what Linux would refuse.
mkdir "$T/cap"
for t in jq awk sed grep tr cut head tail git; do
  printf '#!%s\nfor a; do [ "${#a}" -lt 131072 ] || { echo "%s: Argument list too long" >&2; exit 126; }; done\nexec "%s" "$@"\n' \
    "$(command -v bash)" "$t" "$(command -v $t)" > "$T/cap/$t"
done
chmod +x "$T"/cap/*; PATH="$T/cap:$PATH"
# macOS looks at a new program the first time it runs: too slow for the time limit of command-policy.sh.
for t in "$T"/cap/*; do "$t" </dev/null >/dev/null 2>&1; done
check "the cap works" 126 "$(jq -n --arg a "$(cat "$T/big")" 1 >/dev/null 2>&1; echo $?)"
ok() { # name wanted output
  short=${3:0:300}
  case "$3" in *"Argument list too long"*) contains "$1: an argument over the cap" "no such error" "$short" ;; esac
  case "$3" in *"$2"*) ;; *) contains "$1" "$2" "$short" ;; esac
}
ok "prompt"         "it names ABC-7"    "$(hook new-task-check.sh "$(json '{prompt:("<task-notification>" + . + "</task-notification> now do ABC-7")}')")"
ok "tool result"    "KB of tool output" "$(hook delegation-nudge.sh "$(json '{session_id:"s",tool_name:"Bash",tool_response:.}')")"
ok "asking command" '"ask"'             "$(hook command-policy.sh "$(json '{tool_name:"Bash",tool_input:{description:"Reset the working tree",command:("git reset --hard " + .)}}')")"
ok "denied command" '"deny"'            "$(HARNESS_MODE=unattended hook command-policy.sh "$(json '{tool_name:"Bash",tool_input:{description:"Reset the working tree",command:("git reset --hard " + .)}}')")"
ok "secret in file" '"deny"'            "$(hook guard-write.sh "$(json '{tool_name:"Write",tool_input:{file_path:"a.txt",content:(. + "\n-----BEGIN " + "PRIVATE KEY-----")}}')")"
ok "long reason"    '"deny"'            "$(. .agents/hooks/lib.sh </dev/null; pre_decide deny "$(cat "$T/big")" 2>&1)"
ok "agent prompt"   "updatedInput"      "$(hook agent-guard.sh "$(json '{tool_name:"Agent",tool_input:{model:"haiku",subagent_type:"scout",description:"d",prompt:.}}')")"

# A failing check whose output is one very long line still sends the agent back.
printf '#!/usr/bin/env bash\ncat "%s"; echo; echo "STATUS: PROBLEMS 1"; exit 1\n' "$T/big" > .agents/bin/lint; chmod +x .agents/bin/lint
echo x > dirty.txt
out=$(hook stop-check.sh '{"session_id":"s"}')
ok "failing check" '"block"' "$out"
ok "failing check keeps the status" "STATUS: PROBLEMS 1" "$out"
check "long lines are cut" yes "$([ "${#out}" -lt 20000 ] && echo yes || echo "no, ${#out} characters")"

# A very large handoff does not cost the session its start message (JSON when there is also a line for the user).
.agents/setup --quick >/dev/null 2>&1; echo x > .agents/harness.json.new
{ echo "# ABC-9"; cat "$T/big"; } > .agents/work/ABC-9.md; echo ABC-9 > .agents/work/current
ok "session start" '"additionalContext"' "$(hook session-context.sh '{"session_id":"s","source":"startup"}')"
done_
