#!/usr/bin/env bash
# command-policy.sh: allow / deny / ask / warn per command.
. "$(dirname "$0")/lib.sh"; mkrepo
d() { decision "$(hook command-policy.sh "$(bashcall "$1")")"; }
check "read-only git"        ""     "$(d 'git status')"
check "pipe of allowed"      ""     "$(d 'git log --oneline | head -5')"
check "env prefix"           ""     "$(d 'FOO=1 git diff')"
check "quoted pipe"          ""     "$(d 'grep "a|b" file')"
check "harness script"       ""     "$(d '.agents/bin/check harness')"
check "harness via env path" ""     "$(d '"$CLAUDE_PROJECT_DIR"/.agents/bin/help')"
check "gh api read"          ""     "$(d 'gh api repos/o/r/pulls')"
check "covered gradle"       "deny" "$(d './gradlew test')"
check "covered after cd"     "deny" "$(d 'cd app && xcodebuild test')"
check "force push"           "ask"  "$(d 'git push --force origin feat/x')"
check "push to main"         "ask"  "$(d 'git push origin main')"
check "reset hard"           "ask"  "$(d 'git reset --hard HEAD~1')"
check "rm outside repo"      "ask"  "$(d 'rm -rf ~/tmp')"
check "ad hoc"               "ask"  "$(d 'curl https://example.com')"
check "substitution"         "ask"  "$(d 'echo $(whoami)')"
check "gh api write"         "ask"  "$(d 'gh api repos/o/r/issues -X POST -f title=x')"
check "infra warns"          "warn" "$(d 'terraform plan')"
check "branch push ok"       ""     "$(d 'git push -u origin feat/ABC-1-x')"
jq '.policy.adhoc = "deny"' .agents/harness.json > x && mv x .agents/harness.json
check "adhoc deny mode"      "deny" "$(d 'curl https://example.com')"
check "no input fails open"  ""     "$(hook command-policy.sh 'not json')"
# description and size rules (lead and subagents)
w() { decision "$(hook command-policy.sh "$(jq -nc --arg c "$1" --arg d "$2" --arg a "$3" '{tool_name:"Bash",agent_id:$a,tool_input:({command:$c}+(if $d=="-" then {} else {description:$d} end))}')")"; }
G="Show the git state to check the branch"
check "lead no description"  "deny" "$(w 'git status' - '')"
check "lead short description" "deny" "$(w 'git status' 'Show status' '')"
check "subagent no description" "deny" "$(w 'git status' - a1)"
check "subagent good description" "" "$(w 'git status' "$G" a1)"
check "lead good description" "" "$(w 'git status' "$G" '')"
long=$(printf 'echo %s\n' 1 2 3 4 5 6 7 8 9 10 11)
check "long command denied" "deny" "$(w "$long" "$G" '')"
check "wide command denied" "deny" "$(w "git log $(head -c 700 /dev/zero | tr '\0' a)" "$G" a1)"
check "short command ok" "" "$(w 'git status' "$G" '')"
jq '.maxCommandLines = 0 | .maxCommandChars = 0' .agents/harness.json > x && mv x .agents/harness.json
check "limits off" "" "$(w "$long" "$G" '')"
check "deny keeps priority" "deny" "$(w './gradlew test' - '')"
done_
