#!/usr/bin/env bash
# bin/doctor: names what is missing with its fix, counts it, and changes nothing.
. "$(dirname "$0")/lib.sh"; mkrepo; copy_clients
export HOME="$T/home" GIT_CONFIG_GLOBAL="$T/gitconfig" GIT_CONFIG_NOSYSTEM=1; mkdir -p "$HOME"; unset HARNESS_VAULT
echo claude > .agents/CLIENTS; .agents/setup --quick >/dev/null 2>&1
jq '.checks = {}' .agents/harness.json > x && mv x .agents/harness.json
sed 's/<PROJECT ONE-LINER>/A demo/' AGENTS.md > x && mv x AGENTS.md
git add -A >/dev/null; git commit -qm "chore: init"
last() { printf '%s\n' "$1" | tail -n 1; }
d() { .agents/bin/doctor "$@" 2>&1; }
out=$(d); rc=$?
check "nothing missing" "STATUS: OK 0" "$(last "$out") $rc"
contains "real address is a note" "commits show your real email" "$out"
check "changes nothing" "" "$(git status --porcelain)"
check "usage" "STATUS: USAGE" "$(last "$(d --x)" | cut -c1-13)"
git config --unset core.hooksPath; echo '<PROJECT ONE-LINER>' >> AGENTS.md; touch go.mod AGENTS.md.new; git config user.email noreply@anthropic.com
out=$(d); rc=$?
check "all counted" "STATUS: TODO 5 1" "$(last "$out") $rc"
for w in "git hooks are off" "AGENTS.md.new" "a go project without a check" "does not say what the project is" "not from you"; do contains "names: $w" "$w" "$out"; done
check "each has a fix" 5 "$(printf '%s\n' "$out" | grep -c '^          fix: ')"
check "hooks still off" "" "$(git config core.hooksPath)"
.agents/setup --quick >/dev/null 2>&1; git checkout -q AGENTS.md; rm -f go.mod AGENTS.md.new; git config user.email 1+a@users.noreply.github.com
contains "linear pending" "say: connect Linear" "$(.agents/bin/connect --board=linear </dev/null >/dev/null; d)"
contains "linear done" "board: linear, X (team AND)" "$(.agents/bin/connect --board=linear --team=AND --project=X </dev/null >/dev/null; d)"
V="$T/v"; mkdir -p "$V/AI/Projects/x"
.agents/bin/connect --board=obsidian --vault="$V" --project=x </dev/null >/dev/null
out=$(d); check "obsidian" "STATUS: OK" "$(last "$out")"; contains "offers access" "--access" "$out"
.agents/bin/connect --board=obsidian --access </dev/null >/dev/null; contains "access seen" "Claude may write" "$(d)"
rm docs/design; contains "missing link" "not linked to the vault: docs/design" "$(d)"
rm -rf "$V"; contains "vault gone" "Obsidian: no AI/Projects folder" "$(d)"
done_
