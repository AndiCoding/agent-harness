#!/usr/bin/env bash
# .agents/setup --allow-notes-edits: Markdown edits in linked folders are offered, never switched on by itself.
. "$(dirname "$0")/lib.sh"; mkrepo
export HARNESS_SETUP_NO_SELFTEST=1 HOME="$T/home"; mkdir -p "$HOME"
git add -A >/dev/null; git commit -q -m "chore: init"
P=$(cd "$T" && pwd -P); f=.claude/settings.local.json
run() { .agents/setup --allow-notes-edits 2>&1; }
last() { run | tail -n1; }
exists() { [ -e "$1" ] && echo yes || echo no; }

out=$(.agents/setup --quick 2>&1)
check "no link: silent" "" "$(printf '%s\n' "$out" | grep -i '^notes\|notes:\|allow-notes')"
check "no link: nothing to write" "STATUS: OK_NOTHING" "$(last | cut -d" " -f1,2)"
check "no link: no file" "no" "$(exists $f)"

mkdir -p "$T/notes"; rm -rf .agents/work; ln -s "$T/notes" .agents/work
out=$(.agents/setup --quick 2>&1)
contains "offer: allow real folder" "Edit(/$P/notes/**/*.md)" "$out"
contains "offer: allow link path" "Edit(/.agents/work/**/*.md)" "$out"
contains "offer: steering files ask" "Edit(/$P/notes/**/SKILL.md)" "$out"
contains "offer: how to switch on" ".agents/setup --allow-notes-edits" "$out"
check "offer writes nothing" "no" "$(exists $f)"

check "flag status" "STATUS: OK" "$(last)"
want=$(for b in "/$P/notes" /.agents/work; do
  for n in AGENTS.md CLAUDE.md CLAUDE.local.md GEMINI.md REVIEW.md SKILL.md; do echo "Edit($b/**/$n)"; done
  for n in skills agents rules commands .claude .agents .codex .gemini; do echo "Edit($b/**/$n/**)"; done
done | jq -R . | jq -cs --arg a "Edit(/$P/notes/**/*.md)" '{permissions:{allow:[$a,"Edit(/.agents/work/**/*.md)"],ask:.}}')
check "exact JSON" "$want" "$(jq -c . $f)"
before=$(cat $f); run >/dev/null
check "twice adds nothing" "$before" "$(cat $f)"
out=$(.agents/setup --quick 2>&1)
check "present: one ok line" "1" "$(printf '%s\n' "$out" | grep -c 'notes')"
contains "present: ok" "ok      notes:" "$out"

# existing rules and other keys stay, in their order
printf '{"model":"x","permissions":{"deny":["Read(./.env)"],"allow":["Bash(ls)","Edit(/.agents/work/**/*.md)"],"defaultMode":"plan"},"env":{"A":"1"}}\n' > $f
run >/dev/null
check "key order" '["model","permissions","env"] ["deny","allow","defaultMode","ask"]' "$(jq -c 'keys_unsorted' $f) $(jq -c '.permissions|keys_unsorted' $f)"
check "allow appended once" "[\"Bash(ls)\",\"Edit(/.agents/work/**/*.md)\",\"Edit(/$P/notes/**/*.md)\"]" "$(jq -c .permissions.allow $f)"
check "rest untouched" 'x ["Read(./.env)"] plan 1' "$(jq -r '"\(.model) \(.permissions.deny|tojson) \(.permissions.defaultMode) \(.env.A)"' $f)"
check "no temp file left" "settings.local.json" "$(ls .claude | grep settings.local)"

for bad in '{oops' '' '[]' '{"permissions":{"allow":"x"}}'; do
  printf '%s' "$bad" > $f
  check "bad settings [$bad] status" "STATUS: BAD_SETTINGS" "$(last | cut -d' ' -f1,2)"
  check "bad settings [$bad] kept" "$bad" "$(cat $f)"
done
run >/dev/null; check "bad settings exit" 1 "$?"
rm $f; echo '{}' > "$T/elsewhere.json"; ln -s "$T/elsewhere.json" $f
check "linked settings refused" "STATUS: SETTINGS_IS_LINK" "$(last | cut -d' ' -f1,2)"
check "link target untouched" "{}" "$(cat "$T/elsewhere.json")"
rm $f
mkdir -p "$T/nojq"; for t in bash git sed tr cut cat ls dirname readlink grep head mkdir mktemp mv cp rm chmod; do ln -s "$(command -v $t)" "$T/nojq/$t"; done
check "no jq" "STATUS: NO_JQ" "$(PATH="$T/nojq" .agents/setup --allow-notes-edits 2>&1 | tail -n1 | cut -d' ' -f1,2)"
check "no jq: nothing written" "no" "$(exists $f)"
echo codex > .agents/CLIENTS
check "claude not selected" "STATUS: CLIENT_NOT_SELECTED" "$(last | cut -d' ' -f1,2)"
check "not selected: no file" "no" "$(exists $f)"
check "not selected: no offer" "" "$(.agents/setup --quick 2>&1 | grep notes)"
rm .agents/CLIENTS

# refusals: each gets a reason, the good link still gets its rules
mkdir -p docs "$T/a(b" "$T/x[1]" "$T/rules" "$T/team (shared)" "$HOME/.claude/mem" "$T/star"
ln -s / docs/root; ln -s "$HOME" docs/home; ln -s "$P" docs/up; ln -s "$T/none" docs/gone
ln -s ../.agents/skills docs/inskills; ln -s "$HOME/.claude/mem" docs/inclaude; ln -s "$T/rules" docs/shared
ln -s "$T/a(b" docs/paren; ln -s "$T/x[1]" docs/bracket; ln -s "$T/star" 'docs/a*b'; ln -s "$T/star" docs/rules
ln -s "$T/team (shared)" docs/team
out=$(run)
for l in root home up gone inskills inclaude shared paren bracket 'a*b' rules; do contains "refused $l" "no rule for docs/$l:" "$out"; done
contains "dangling reason" "no rule for docs/gone: the link is dangling" "$out"
check "good links only" "[\"Edit(/$P/notes/**/*.md)\",\"Edit(/.agents/work/**/*.md)\",\"Edit(/$P/team (shared)/**/*.md)\",\"Edit(/docs/team/**/*.md)\"]" "$(jq -c .permissions.allow $f)"

# docs itself linked: one pair of rules, nothing for what is inside it
rm -rf docs $f .agents/work; mkdir -p .agents/work "$T/d"; ln -s "$T/d" docs; run >/dev/null
check "linked docs" "[\"Edit(/$P/d/**/*.md)\",\"Edit(/docs/**/*.md)\"]" "$(jq -c .permissions.allow $f)"
# a link that stays inside the project needs no rule
rm docs $f; mkdir -p docs real; ln -s ../real docs/in
check "inside the project" "STATUS: OK_NOTHING" "$(last | cut -d" " -f1,2)"
# .agents/handoffs is a notes folder too; a dangling one gets a reason
rm docs/in; ln -s "$T/notes" .agents/handoffs; run >/dev/null
check "linked handoffs" "[\"Edit(/$P/notes/**/*.md)\",\"Edit(/.agents/handoffs/**/*.md)\"]" "$(jq -c .permissions.allow $f)"
contains "linked handoffs: steering files ask" "Edit(/.agents/handoffs/**/SKILL.md)" "$(jq -c .permissions.ask $f)"
rm .agents/handoffs; ln -s "$T/none" .agents/handoffs
contains "dangling handoffs" "no rule for .agents/handoffs: the link is dangling" "$(run)"
rm .agents/handoffs

# only the owner switches it on: the command policy asks in every mode
ask() { decision "$(hook command-policy.sh "$(bashcall "$1")")"; }
uask() { HARNESS_MODE=unattended ask "$1"; }
for c in '.agents/setup --allow-notes-edits' 'bash .agents/setup --allow-notes-edits' "$T/repo/.agents/setup --allow-notes-edits" \
  '".agents/setup" "--allow-notes-edits"' 'cd .agents && ./setup --allow-notes-edits' 'A=1 .agents/setup --quick --allow-notes-edits' \
  "bash -c '.agents/setup --allow-notes-edits'" 'npx agent-harness setup --allow-notes-edits'; do
  bg "attended asks: $c" ask ask "$c"; bg "unattended asks: $c" ask uask "$c"
done; settle
jq '.policy.askScripts = [] | .policy.unattendedAsk = []' .agents/harness.json > x && mv x .agents/harness.json
check "asks whatever harness.json lists" "ask" "$(uask '.agents/setup --allow-notes-edits')"
check "plain setup still runs" "allow" "$(uask '.agents/setup --quick')"
done_
