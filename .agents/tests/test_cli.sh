#!/usr/bin/env bash
# bin/agent-harness.js (npx CLI): init, test, script pass-through, unknown command, outside a repo.
. "$(dirname "$0")/lib.sh"
C="$SRC/bin/agent-harness.js"
{ [ -f "$C" ] && command -v node >/dev/null 2>&1; } || { echo "skip: no CLI or node here"; exit 0; }
git init -q "$T/app" && cd "$T/app" && git config user.email t@example.com && git config user.name t
check "version" "$(cat "$SRC/.agents/VERSION")" "$(node "$C" version)"
check "init" "OK_INSTALLED" "$(node "$C" init | tail -n1 | cut -d' ' -f2)"
mkdir -p sub && cd sub
contains "pass-through from subfolder" "harness" "$(node "$C" check --list)"
check "unknown" "2" "$(node "$C" bogus >/dev/null; echo $?)"
check "outside a repo" "STATUS: NO_HARNESS (run: npx agent-harness init)" "$(cd "$T" && node "$C" lint)"
done_
