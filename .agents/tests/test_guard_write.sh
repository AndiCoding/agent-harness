#!/usr/bin/env bash
# guard-write.sh: blocks secret-looking content, passes normal edits.
. "$(dirname "$0")/lib.sh"; mkrepo
# Fake secrets are built at runtime so secret scanners (gitleaks) never see a literal key in this file.
AWS="AKIA$(printf 'Z%.0s' $(seq 16))"; PK="-----BEGIN OPENSSH PRIV""ATE KEY-----"
w() { decision "$(hook guard-write.sh "$(jq -nc --arg c "$1" '{tool_name:"Write",tool_input:{file_path:"x",content:$c}}')")"; }
check "plain text"   ""     "$(w 'hello world')"
check "env var ref"  ""     "$(w 'token = System.getenv("GITHUB_TOKEN")')"
check "github token" "deny" "$(w "t = \"ghp_$(printf 'a%.0s' $(seq 36))\"")"
check "aws key"      "deny" "$(w "$AWS")"
check "private key"  "deny" "$(w "$PK")"
e=$(jq -nc --arg k "$AWS" '{tool_name:"MultiEdit",tool_input:{file_path:"x",edits:[{old_string:"a",new_string:$k}]}}')
check "multiedit"    "deny" "$(decision "$(hook guard-write.sh "$e")")"
p=$(jq -nc --arg k "$AWS" '{tool_name:"apply_patch",tool_input:{command:("*** Begin Patch\n+key = " + $k + "\n*** End Patch")}}')
check "codex apply_patch" "deny" "$(decision "$(hook guard-write.sh "$p")")"
done_
