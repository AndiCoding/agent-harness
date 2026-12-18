#!/usr/bin/env bash
# Harness scripts: tracked and identical to HEAD run freely; drafts, new and changed ones ask every time; nothing is remembered.
. "$(dirname "$0")/lib.sh"; mkrepo
git add -A >/dev/null; git commit -q -m "chore: init"
mkdir -p .agents/bin/playground
run() { hook command-policy.sh "$(jq -nc --arg c "$1" '{tool_name:"Bash",tool_input:{command:$c,description:"Run the script to test the gate"}}')"; }
dec() { decision "$(run "$@")"; }
check "tracked free" "" "$(dec '.agents/bin/help')"
printf '#!/usr/bin/env bash\necho hi\n' > .agents/bin/playground/new.sh; chmod +x .agents/bin/playground/new.sh
out=$(run .agents/bin/playground/new.sh); check "draft asks" ask "$(decision "$out")"
contains "names file and kind" "is a draft in the playground folder" "$out"
check "asks every time" ask "$(dec .agents/bin/playground/new.sh)"
check "bash prefix asks" ask "$(dec 'bash .agents/bin/playground/new.sh')"
check "env path asks" ask "$(dec '"$CLAUDE_PROJECT_DIR"/.agents/bin/playground/new.sh')"
printf '#!/usr/bin/env bash\n' > .agents/bin/fresh; chmod +x .agents/bin/fresh
contains "new kind" "is a new script that is not committed yet" "$(run .agents/bin/fresh)"
echo '# edit' >> .agents/bin/help
contains "modified says changed" "is different from the committed version" "$(run .agents/bin/help)"
git checkout -q .agents/bin/help
check "restored is free" "" "$(dec '.agents/bin/help')"
check "no approval file" "no" "$([ -e .agents/work/.script-approvals ] && echo yes || echo no)"
ln -s ../../../outside.sh .agents/bin/playground/link.sh; printf '#!/bin/sh\n' > "$T/outside.sh"
contains "symlink out of .agents" "not part of the harness" "$(run .agents/bin/playground/link.sh)"
check "symlink asks" ask "$(dec .agents/bin/playground/link.sh)"
check ".. escapes" ask "$(dec '.agents/bin/../../outside.sh')"
check "malformed" "" "$(hook command-policy.sh 'nope')"
rm -rf .git; git init -q -b main .
check "no HEAD asks" ask "$(dec '.agents/bin/help')"
done_
