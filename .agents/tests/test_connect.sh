#!/usr/bin/env bash
# bin/connect: board, vault folder, git author and write access, from flags and from answers; an existing vault project is never changed.
. "$(dirname "$0")/lib.sh"; mkrepo; copy_clients; rm -f .claude/settings.local.json
export HOME="$T/home" GIT_CONFIG_GLOBAL="$T/gitconfig" GIT_CONFIG_NOSYSTEM=1; mkdir -p "$HOME" "$T/bin"; unset HARNESS_VAULT XDG_CONFIG_HOME APPDATA
printf '#!/bin/sh\nexit 1\n' > "$T/bin/gh"; chmod +x "$T/bin/gh"; export PATH="$T/bin:$PATH"
git remote add origin git@github.com:o/My-App.git; echo claude > .agents/CLIENTS
git add -A >/dev/null; git commit -qm "chore: init"
last() { printf '%s\n' "$1" | tail -n 1; }
c() { .agents/bin/connect "$@" 2>&1 </dev/null; }
answer() { printf "$1" | HARNESS_ASK=1 .agents/bin/connect 2>&1; }
val() { sed -n "s/^$1: *//p" .agents/board.md | sed 's/ *#.*//'; }
S=.claude/settings.local.json
V="$(cd "$T" && pwd -P)/va ult"; B="$V/AI/Projects"
sums() { (cd "$V" && find . -type f -exec cksum {} + | LC_ALL=C sort -k3); }

# without a terminal: only what the flags say
b4=$(cksum < .agents/board.md)
check "no flags, no terminal" "STATUS: USAGE" "$(last "$(c)" | cut -c1-13)"
check "unknown board" "STATUS: USAGE" "$(last "$(c --board=trello)" | cut -c1-13)"
check "unknown flag" "STATUS: USAGE" "$(last "$(c --bord=none)" | cut -c1-13)"
check "no vault" "STATUS: NO_VAULT" "$(last "$(c --board=obsidian)" | cut -c1-16)"
mkdir -p "$B/shared" "$B/_template" "$T/v2" "$HOME/.config/obsidian"; echo ctx > "$B/shared/CONTEXT.md"
printf '{"vaults":{"a":{"path":"%s"},"b":{"path":"%s"},"c":{"path":"/gone"}}}' "$T/v2" "$V" > "$HOME/.config/obsidian/obsidian.json"
out=$(c --board=obsidian); check "two vaults: name one" "STATUS: NO_VAULT 2" "$(last "$out" | cut -c1-18)"; contains "lists them" "vault   $V" "$out"
check "new folder needs --create" "STATUS: NO_PROJECT" "$(last "$(c --board=obsidian --vault="$V")")"
for bad in ../x a/b _x .x 'a#b' 'a<b' 'a:b'; do check "bad project [$bad]" "STATUS: USAGE" "$(last "$(c --board=obsidian --vault="$V" --project="$bad" --create)" | cut -c1-13)"; done
check "bad author" "STATUS: USAGE" "$(last "$(c --author=me)" | cut -c1-13)"
check "author auto without gh" "STATUS: FAILED" "$(last "$(c --author=auto)" | cut -c1-14)"
check "nothing written so far" "$b4 no no" "$(cksum < .agents/board.md) $([ -e "$B/My-App" ] && echo yes || echo no) $([ -s "$T/gitconfig" ] && echo yes || echo no)"

out=$(c --board=obsidian --vault="$V/" --create)
check "created" "STATUS: OK obsidian" "$(last "$out")"
check "board.md" "obsidian My-App" "$(val provider) $(val project)"
check "vault saved for the computer" "$V" "$(git config --global harness.vault)"
check "linked" "$B/My-App/Handoffs" "$(readlink .agents/handoffs)"
check "no access without --access" "no" "$([ -e $S ] && echo yes || echo no)"
contains "but says how" "--access" "$out"
b4=$(cksum < .agents/board.md)
check "again changes nothing" "STATUS: OK obsidian $b4" "$(last "$(c --board=obsidian)") $(cksum < .agents/board.md)"

# access: this project and the two shared folders, not all of AI/; what is there stays
printf '{"model":"x","permissions":{"allow":["Bash(ls)"]},"sandbox":{"enabled":true,"filesystem":{"allowWrite":["/k"]}}}' > $S
check "access" "STATUS: OK obsidian" "$(last "$(c --board=obsidian --access)")"
check "sandbox" "[\"/k\",\"$B/My-App\",\"$V/AI/Log\",\"$V/AI/Memory\"]" "$(jq -c .sandbox.filesystem.allowWrite $S)"
check "kept" "x true Bash(ls)" "$(jq -r '"\(.model) \(.sandbox.enabled) \(.permissions.allow[0])"' $S)"
check "project edits allowed" "true" "$(jq --arg r "Edit(/$B/My-App/**/*.md)" '.permissions.allow | index($r) != null' $S)"
check "steering files ask" "true" "$(jq --arg r "Edit(/$V/AI/Memory/**/AGENTS.md)" '.permissions.ask | index($r) != null' $S)"
check "nothing wider" "0" "$(jq --arg a "Edit(/$V/AI/**" --arg b "Edit(/$B/**" '[.permissions.allow[] | select(startswith($a) or startswith($b))] | length' $S)"
j=$(cat $S); c --board=obsidian --access >/dev/null; check "twice adds nothing" "$j" "$(cat $S)"
echo '{' > $S; out=$(c --board=obsidian --access); check "bad settings" "STATUS: FAILED access {" "$(last "$out") $(cat $S)"; rm $S

# the mode stays, a link elsewhere gets nothing, and a parenthesis pair is fine
mkdir -p "$T/company"; ln -s "$T/company" docs/company; echo '{}' > $S; chmod 600 $S
c --board=obsidian --access >/dev/null; check "mode kept" "-rw-------" "$(ls -l $S | cut -c1-10)"
check "only the promised folders" "false" "$(jq 'tostring | contains("company")' $S)"; rm docs/company
mkdir -p "$B/a (1)"; check "parentheses" "STATUS: OK obsidian" "$(last "$(c --board=obsidian --project='a (1)' --access)")"
# a vault reached through a link (as /var on a Mac): the rules need the link and the real path
mkdir -p "$V/../linked/AI/Projects/My-App"; ln -s "$V/../linked" "$T/lv"; cp $S "$T/settings.ok"
R=$(cd "$T/lv" && pwd -P); c --board=obsidian --vault="$T/lv" --project=My-App --access >/dev/null
check "both paths" "true true" "$(jq -r --arg a "$T/lv/AI/Log" --arg b "$R/AI/Log" '.sandbox.filesystem.allowWrite | "\(index($a) != null) \(index($b) != null)"' $S)"
c --board=obsidian --vault="$V" --project='a (1)' --access >/dev/null; git config --local --unset harness.vault
check "both paths go again" "false" "$(jq --arg b "$R" 'tostring | contains($b)' $S)"
# another answer: links and access move along, the notes stay
check "moved" "$B/a (1)/Handoffs false true" "$(readlink .agents/handoffs) $(jq --arg o "$B/My-App" 'tostring | contains($o)' $S) $([ -d "$B/My-App/Handoffs" ] && echo true)"
c --board=obsidian --project=My-App --access >/dev/null
check "flags without their board" "STATUS: USAGE STATUS: USAGE" "$(last "$(c --author='A <a@b>' --access)" | cut -c1-13) $(last "$(c --board=none --vault=/x)" | cut -c1-13)"
ln -s "$HOME" "$B/wide"; check "a linked folder gets no access" "STATUS: FAILED access" "$(last "$(c --board=obsidian --project=wide --access)")"
c --board=obsidian --project=My-App --access >/dev/null; rm -r "$B/wide" "$B/a (1)"

# linear: pending until Claude picked the project; obsidian's lines go
check "linear pending" "STATUS: NEEDS_CLAUDE linear" "$(last "$(c --board=linear)")"
check "links and access are gone" "no 0" "$([ -L docs/design ] && echo yes || echo no) $(jq '.sandbox.filesystem.allowWrite | length' $S)"; rm $S
check "placeholder" "linear <not picked yet>" "$(val provider) $(val project)"
start() { .agents/hooks/session-context.sh <<<'{"source":"startup"}' 2>&1; }
contains "session offers it" "no team or project is picked yet" "$(start)"
check "linear done" "STATUS: OK linear" "$(last "$(c --board=linear --team=AND --project='New App')")"
check "linear lines" "linear New App AND" "$(val provider) $(val project) $(val team)"
case "$(start)" in *"is picked yet"*) echo "  still offered"; FAILS=$((FAILS + 1)) ;; esac
check "linear kept when chosen again" "New App AND" "$(c --board=linear >/dev/null; val project) $(val team)"
check "adapters untouched" "$(git show HEAD:.agents/board.md | sed -n '/^## /,$p' | cksum)" "$(sed -n '/^## /,$p' .agents/board.md | cksum)"
check "none" "STATUS: OK none none" "$(last "$(c --board=none)") $(val provider)"
check "team line gone" "" "$(val team)"

# answers: number for the board, number for the vault, an existing shared project with a subfolder, access, author, go
rm -rf docs/design docs/decisions docs/spec docs/superpowers .agents/handoffs; git config --global --unset harness.vault; git config --unset user.email
before=$(sums)
out=$(answer '1\n1\n9\n2\ny\n\ny\nA B\nA B <a@b.c>\nn\n')
check "a no at the end" "STATUS: CANCELLED" "$(last "$out" | cut -c1-17)"
check "cancelled: nothing changed" "$before none " "$(sums) $(val provider) $(git config harness.vault)"
check "input ends early" "STATUS: CANCELLED" "$(last "$(answer '1\n1\n')" | cut -c1-17)"
out=$(answer '1\n1\n9\n2\ny\n\ny\nA B\nA B <a@b.c>\ny\n')
check "answers" "STATUS: OK obsidian" "$(last "$out")"
contains "no such number" "No project number 9" "$out"
check "shared project and subfolder" "shared My-App $B/shared/Decisions/My-App" "$(val project) $(val area) $(readlink docs/decisions)"
check "vault with AI/Projects comes first" "$V" "$(git config --global harness.vault)"
check "author" "A B a@b.c" "$(git config --local user.name) $(git config --local user.email)"
check "existing notes unchanged" "$before" "$(sums)"
check "asked access" "3" "$(jq '.sandbox.filesystem.allowWrite | length' $S)"

# a second vault counts for this repository only; the gh login gives the no-reply address
mkdir -p "$T/v2/AI/Projects/My-App"; c --board=obsidian --vault="$T/v2" --project=My-App >/dev/null
check "local vault" "$V|$T/v2" "$(git config --global harness.vault)|$(git config --local harness.vault)"
printf '#!/bin/sh\necho "42 octo"\n' > "$T/bin/gh"; c --author=auto >/dev/null
check "no-reply author" "octo 42+octo@users.noreply.github.com" "$(git config user.name) $(git config user.email)"

# a number is a place in the list, but the suggested name wins; a saved vault is offered, not forced
mkdir -p "$T/v3/AI/Projects/2" "$T/v3/AI/Projects/alpha"; git remote set-url origin git@github.com:o/2.git; c --board=none >/dev/null
printf '1\n%s\n\nn\ny\n' "$T/v3" | HARNESS_ASK=1 .agents/bin/connect >/dev/null 2>&1
check "digits as a name, another vault" "2 $T/v3" "$(val project) $(.agents/bin/board where | head -n 1)"
c --board=obsidian --vault="$T/v2" --project=My-App >/dev/null; check "vault back" "$T/v2" "$(.agents/bin/board where | head -n 1)"
git config --global --unset harness.vault; c --board=obsidian --vault="$V" --project=My-App >/dev/null; check "an old local vault does not win" "$V" "$(.agents/bin/board where | head -n 1)"
contains "HARNESS_VAULT wins: said" "wins over this choice" "$(HARNESS_VAULT="$V" c --board=obsidian --vault="$T/v2" --project=My-App)"

# folders install made itself do not block the links; real files do
rm -rf docs .agents/handoffs; mkdir -p docs/decisions docs/design; echo tpl > docs/decisions/0000-template.md; cp .agents/templates/design/README.md docs/design/
check "fresh templates make way" "STATUS: OK obsidian tpl" "$(last "$(c --board=obsidian)") $(cat "$T/v2/AI/Projects/My-App/Decisions/0000-template.md")"
rm -rf docs .agents/handoffs; mkdir -p docs/decisions "$T/v2/AI/Projects/_template"; echo tpl > docs/decisions/0000-template.md; echo ctx > "$T/v2/AI/Projects/_template/CONTEXT.md"
out=$(c --board=obsidian --project=fresh --create); P="$T/v2/AI/Projects/fresh"
check "a new folder gets its tasks and templates too" "STATUS: OK obsidian ctx tpl yes" "$(last "$out") $(cat "$P/CONTEXT.md" "$P/Decisions/0000-template.md" | paste -sd' ' -) $([ -d "$P/Tasks" ] && echo yes)"
rm -rf docs .agents/handoffs; c --board=obsidian --project=My-App >/dev/null
if [ -f "$SRC/docs/decisions/0000-template.md" ]; then
  rm -rf docs/decisions; mkdir docs/decisions; cp "$SRC/docs/decisions/0000-template.md" docs/decisions/; echo own > "$T/v2/AI/Projects/My-App/Decisions/0000-template.md"
  check "the vault's own template wins" "STATUS: OK obsidian own" "$(last "$(c --board=obsidian)") $(cat docs/decisions/0000-template.md)"
fi
rm -rf docs/design; mkdir docs/design; echo mine > docs/design/a.md
check "own files stay" "STATUS: KEPT 1 mine" "$(last "$(c --board=obsidian)") $(cat docs/design/a.md)"

# an agent cannot widen its own access unasked
for x in '.agents/bin/connect --board=obsidian --access' 'npx agent-harness connect --access' 'npx agent-harness init --board=obsidian --access' 'printf y | HARNESS_ASK=1 .agents/bin/connect'; do check "policy: $x" "ask" "$(decision "$(HARNESS_MODE=unattended hook command-policy.sh "$(bashcall "$x")")")"; done
check "policy: linear is free" "allow" "$(decision "$(HARNESS_MODE=unattended hook command-policy.sh "$(bashcall '.agents/bin/connect --board=linear --team=AND --project=x')")")"
done_
