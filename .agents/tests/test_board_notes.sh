#!/usr/bin/env bash
# Obsidian board: board link (project notes live in the vault, an existing project is reused), the vault's rules at session start,
# and pre-commit keeping decisions, designs, plans and specs out of git.
. "$(dirname "$0")/lib.sh"; mkrepo; copy_clients
export HOME="$T/home" GIT_CONFIG_GLOBAL="$T/gitconfig" GIT_CONFIG_NOSYSTEM=1; mkdir -p "$HOME" "$T/bin"
printf '#!/bin/sh\nexit 0\n' > "$T/bin/gitleaks"; chmod +x "$T/bin/gitleaks"; export PATH="$T/bin:$PATH"
export HARNESS_VAULT="$T/va ult"; V=$HARNESS_VAULT; P="$V/AI/Projects/demo"
provider() { sed -e "s/^provider: *[a-z]*/provider: $1/" -e "s/^project:.*/project: ${2-demo}/" .agents/board.md > x && mv x .agents/board.md; }
last() { printf '%s\n' "$1" | tail -n 1; }
sums() { (cd "$V" && find . -type f -exec cksum {} + | LC_ALL=C sort -k3); }
start() { hook session-context.sh "{\"source\":\"${1:-startup}\"}"; }
pc() { "$BASH" .agents/githooks/pre-commit 2>&1; echo "rc=$?"; }
mkdir -p "$V/AI/Projects/_template/Tasks" "$V/AI/Memory"
printf 'TEMPLATE\n' > "$V/AI/Projects/_template/CONTEXT.md"; echo x > "$V/AI/Projects/_template/Tasks/Example task.md"
printf '# Rules for agents\nNever read Private/.\nSTATUS: not a code\n' > "$V/AI/AGENTS.md"
echo r > "$V/AI/Memory/README.md"; echo m > "$V/AI/Memory/Likes short replies.md"
git add -A >/dev/null; git commit -qm "chore: init"

# other providers: nothing changes
check "other provider: link" "STATUS: WRONG_PROVIDER none" "$(last "$(.agents/bin/board link)")"
mkdir -p docs/decisions; echo a > docs/decisions/0001-a.md; git add docs
check "other provider: decisions are committed as before" "rc=0" "$(last "$(pc)")"
case "$(start)" in *"rules for agents"*) echo "  vault rules shown without an obsidian board"; FAILS=$((FAILS + 1)) ;; esac
git commit -qm "docs: adr"

# a project that is not there is never made without being asked
provider obsidian
before=$(sums)
check "missing project" "STATUS: NO_PROJECT" "$(last "$(.agents/bin/board link)")"
check "nothing made" "$before no" "$(sums) $([ -e "$P" ] && echo yes || echo no)"
out=$(.agents/bin/board link --create)
contains "created" "created $P" "$out"
check "from the template, without its example task" "TEMPLATE|" "$(cat "$P/CONTEXT.md")|$(ls "$P/Tasks")"
check "a real folder is kept" "STATUS: KEPT 1 a" "$(last "$out") $(cat docs/decisions/0001-a.md)"
contains "and says what to do" "docs/decisions is a real folder: move its files to $P/Decisions" "$out"
check "linked" "$P/Design $P/Plans $P/Handoffs" "$(readlink docs/design) $(readlink docs/superpowers/plans) $(readlink .agents/handoffs)"
check "links are hidden from git" "" "$(git status --porcelain docs .agents/handoffs)"

# removing the notes from git is allowed, adding them is not
git rm -rq docs/decisions; rm -rf docs/decisions
check "moving out of git passes" "rc=0" "$(last "$(pc)")"; git commit -qm "docs: decisions move out"
check "all linked" "STATUS: OK" "$(last "$(.agents/bin/board link)")"
echo mine > docs/decisions/0002-b.md; check "written to the vault" mine "$(cat "$P/Decisions/0002-b.md")"
mkdir -p docs/plans; echo p > "docs/plans/a b.md"; git add -f docs/plans
out=$(pc); contains "a plan is refused" "docs/plans/a b.md" "$out"; check "refused" "rc=1" "$(last "$out")"
jq '.notesOutsideGit = []' .agents/harness.json > x && cp .agents/harness.json h.ok && mv x .agents/harness.json
check "[] turns it off" "rc=0" "$(last "$(pc)")"
jq 'del(.notesOutsideGit)' h.ok > .agents/harness.json; check "an older harness.json is covered" "rc=1" "$(last "$(pc)")"
mv h.ok .agents/harness.json; git rm -rqf docs/plans
git add -f docs/design; contains "the link itself is refused" "docs/design" "$(pc)"; git reset -q
echo guide > docs/guide.md; git add docs/guide.md; check "other docs pass" "rc=0" "$(last "$(pc)")"; git reset -q; rm docs/guide.md

# harness removed and installed again, or another board in between: the vault project is found and left as it is
echo "my context" > "$P/CONTEXT.md"; printf -- '---\nstatus: doing\nassigned: me\n---\n' > "$P/Tasks/AND-1 x.md"
before=$(sums)
rm -rf docs .agents/handoffs
for i in 1 2; do out=$(.agents/bin/board link --create); contains "reused $i" "reused, no note is changed" "$out"; check "ok $i" "STATUS: OK" "$(last "$out")"; done
provider linear; .agents/bin/board link --create >/dev/null; provider obsidian; .agents/bin/board link >/dev/null
check "no note changed" "$before" "$(sums)"
mkdir "$T/other"; rm docs/design; ln -s "$T/other" docs/design
out=$(.agents/bin/board link); contains "a link of yours is kept" "links to $T/other" "$out"; check "kept" "STATUS: KEPT 1 $T/other" "$(last "$out") $(readlink docs/design)"
rm docs/design; .agents/bin/board link >/dev/null
if [ -x "$SRC/.agents/bin/harness-install" ] && [ -f "$SRC/docs/decisions/0000-template.md" ]; then
  git init -q "$T/tgt"; I="$SRC/.agents/bin/harness-install"
  "$I" "$T/tgt" --agents=claude --no-setup >/dev/null; rm "$T/tgt/docs/decisions/0000-template.md"; rmdir "$T/tgt/docs/decisions"; ln -s "$P/Decisions" "$T/tgt/docs/decisions"
  "$I" "$T/tgt" --upgrade --no-setup >/dev/null; rm -rf "$T/tgt/.agents"; "$I" "$T/tgt" --agents=claude --no-setup >/dev/null
  check "install writes nothing through a link" "$before" "$(sums)"
fi

# several repositories in one project; worktrees get the links, the plans too
git add -A >/dev/null; git commit -qm "chore: board"; w="$T/wt"; git worktree add -q -b feat/x "$w"; .agents/setup --links "$w" >/dev/null
check "worktree links" "$P/Decisions $P/Plans" "$(readlink "$w/docs/decisions") $(readlink "$w/docs/superpowers/plans")"
check "worktree clean" "" "$(git -C "$w" status --porcelain)"
git worktree remove --force "$w"
rm -rf docs .agents/handoffs; sed 's/^\(project: .*\)/\1\narea: app   # this repo/' .agents/board.md > x && mv x .agents/board.md
.agents/bin/board link >/dev/null; check "area" "$P/Design/app" "$(readlink docs/design)"
sed 's/^area:.*/area: ..\/x/' .agents/board.md > x && mv x .agents/board.md; check "bad area" "STATUS: NO_PROJECT" "$(last "$(.agents/bin/board link)")"
sed '/^area:/d' .agents/board.md > x && mv x .agents/board.md; rm .agents/handoffs

# docs/ itself leads to the project folder: it is the same folder, not one to move and remove
rm -rf docs; ln -s "$P" docs; [ -e "$P/design" ] || ln -s Design "$P/design" # one folder already where case does not count
out=$(.agents/bin/board link); case "$out" in *"docs/design is a real folder"*) echo "  the vault's own folder called a real folder: $out"; FAILS=$((FAILS + 1)) ;; esac
[ ! -L "$P/design" ] || rm "$P/design"; rm docs; .agents/bin/board link >/dev/null

# a folder that vanished in a sync is made again
rm -r "$P/Spec"; check "vanished folder" "STATUS: OK yes" "$(last "$(.agents/bin/board link)") $([ -d "$P/Spec" ] && echo yes)"

# a fresh clone of a UI project: setup puts no blank templates where the link belongs
rm -rf docs; echo '{"dependencies":{"react":"1"}}' > package.json; rm -f .agents/work/.setup; start >/dev/null
check "no templates" "no" "$([ -e docs/design ] && echo yes || echo no)"; rm package.json; .agents/bin/board link >/dev/null

# while a checkout still has the folder in git it is not hidden, so a merge cannot overwrite a note there unseen
git init -q -b main "$T/m"; cp -R .agents AGENTS.md .gitignore "$T/m/" 2>/dev/null; cp .agents/gitignore "$T/m/.gitignore"; rm -rf "$T/m/.agents/work" "$T/m/.agents/handoffs"
( cd "$T/m"; export HARNESS_ROOT="$T/m"; git config user.email t@example.com; git config user.name t
  mkdir -p docs/decisions; echo old > docs/decisions/0001.md; git add -A; git commit -qm "chore: init"
  git worktree add -qb feat/move "$T/m2"; cd "$T/m2"; git rm -rq docs/decisions; git commit -qm "docs: move"
  HARNESS_ROOT="$T/m2" .agents/bin/board link > "$T/m.out" )
contains "says it is not hidden" "note    docs/decisions" "$(cat "$T/m.out")"
echo MINE > "$T/m/docs/decisions/0002.md"; check "a new file is seen" "?? docs/decisions/0002.md" "$(git -C "$T/m" status --porcelain docs)"

# another board later: the folders can be committed again, the user's own exclude lines stay
printf '/mine/\n' >> .git/info/exclude; rm docs/decisions; mkdir docs/decisions; echo a > docs/decisions/0009.md
check "hidden with obsidian" "" "$(git status --porcelain docs)"
provider linear; start >/dev/null
check "seen with another board" "?? docs/" "$(git status --porcelain docs)"
check "a link that is still there stays hidden, and your lines stay" "yes yes" "$(git check-ignore -q docs/design && echo yes) $(grep -qx '/mine/' .git/info/exclude && echo yes)"
provider obsidian; rm -r docs/decisions; .agents/bin/board link >/dev/null

# gate-check reads designs through the link
rm -rf docs; .agents/bin/board link >/dev/null; mkdir -p docs/design/A-1; echo 'https://claude.ai/a/x' > docs/design/A-1/brief.md
contains "gate-check follows the link" "FAIL artifact" "$(.agents/bin/gate-check 2)"

# session start
out=$(start)
contains "rules in full" "Never read Private/." "$out"; contains "project notes as paths" "in $P: CONTEXT.md" "$out"
contains "memory titles" "Likes short replies" "$out"
case "$out" in *"my context"*|*"STATUS: not a code"*|*README*|*"not linked to it"*) echo "  too much at session start: $out"; FAILS=$((FAILS + 1)) ;; esac
contains "after a compact too" "Never read Private/." "$(start compact)"
rm docs/design; contains "says which link is gone" "not linked to it: docs/design." "$(start)"
mv "$P" "$P.away"; contains "rules load without the project folder" "Never read Private/." "$(start)"; mv "$P.away" "$P"
seq 1 150 > "$V/AI/AGENTS.md"; out=$(start); contains "long rules are cut" "cut: 50 more lines" "$out"
rm "$V/AI/AGENTS.md"; ln -s "$T/home/secret" "$V/AI/AGENTS.md"; echo SECRET > "$T/home/secret"
case "$(start)" in *SECRET*) echo "  a symlinked rules file was read"; FAILS=$((FAILS + 1)) ;; esac
HARNESS_VAULT="$T/none"; contains "no vault: one line, no failure" "none is readable" "$(start)"
done_
