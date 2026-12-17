#!/usr/bin/env bash
# guard-write.sh: blocks secret-looking content, passes normal edits.
. "$(dirname "$0")/lib.sh"; mkrepo
w() { decision "$(hook guard-write.sh "$(jq -nc --arg c "$1" '{tool_name:"Write",tool_input:{file_path:"x",content:$c}}')")"; }
check "plain text"   ""     "$(w 'hello world')"
check "env var ref"  ""     "$(w 'token = System.getenv("GITHUB_TOKEN")')"
check "github token" "deny" "$(w "t = \"ghp_$(printf 'a%.0s' $(seq 36))\"")"
check "aws key"      "deny" "$(w 'AKIAABCDEFGHIJKLMNOP')"
check "private key"  "deny" "$(w '-----BEGIN OPENSSH PRIVATE KEY-----')"
e=$(jq -nc '{tool_name:"MultiEdit",tool_input:{file_path:"x",edits:[{old_string:"a",new_string:"AKIAABCDEFGHIJKLMNOP"}]}}')
check "multiedit"    "deny" "$(decision "$(hook guard-write.sh "$e")")"
p=$(jq -nc '{tool_name:"apply_patch",tool_input:{command:"*** Begin Patch\n+key = AKIAABCDEFGHIJKLMNOP\n*** End Patch"}}')
check "codex apply_patch" "deny" "$(decision "$(hook guard-write.sh "$p")")"
done_
