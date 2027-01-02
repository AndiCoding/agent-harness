#!/usr/bin/env bash
# .agents/setup: idempotent; never takes over another tool's git hooks or a real .claude folder.
. "$(dirname "$0")/lib.sh"; mkrepo
export HARNESS_SETUP_NO_SELFTEST=1 # a call without --quick must never start a selftest, which runs this test again
rm -rf .claude
s() { .agents/setup --quick 2>&1 | tail -n1; }
check "fresh" "STATUS: OK" "$(s)"
check "hooksPath" ".agents/githooks" "$(git config core.hooksPath)"
check "skills link" "../.agents/skills" "$(readlink .claude/skills)"
check "work dir" "yes" "$([ -d .agents/work/scratch ] && echo yes)"
check "marker" "OK $(cat .agents/VERSION) committed" "$(cat .agents/work/.setup)"
# The command policy runs once, so that its first real answer is quick on macOS: unseen, not waited for, and without an event.
# This stand-in does all that must not show: it prints, tries to log an event, is slow and fails.
cp .agents/hooks/command-policy.sh ../policy.ok
cat > .agents/hooks/command-policy.sh <<STUB
#!/usr/bin/env bash
. "\$(dirname "\$0")/lib.sh"
echo NOISE; echo NOISE >&2; harness_event warm-up test - - -
i=0; while [ ! -e "$T/go" ] && [ \$i -lt 300 ]; do sleep 0.1; i=\$((i + 1)); done
echo ran >> "$T/warm"; exit 1
STUB
chmod -x .agents/hooks/command-policy.sh # setup makes it executable first
out=$(.agents/setup --quick 2>&1); warm=$([ -e "$T/warm" ] && echo waited || echo no)
check "warm-up: setup does not wait for it" "no" "$warm"
check "warm-up: setup is still OK" "STATUS: OK" "$(printf '%s\n' "$out" | tail -n1)"
check "warm-up: nothing printed" "" "$(printf '%s\n' "$out" | grep NOISE)"
touch "$T/go"; i=0; while [ ! -e "$T/warm" ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i + 1)); done
check "warm-up: ran once" "ran" "$(cat "$T/warm" 2>/dev/null)"
check "warm-up: no event" "" "$(cat .agents/work/harness-events.log 2>/dev/null)"
cp ../policy.ok .agents/hooks/command-policy.sh
chmod -x .agents/bin/help .agents/hooks/format.sh; s >/dev/null
check "scripts made executable" "yes yes" "$([ -x .agents/bin/help ] && echo yes) $([ -x .agents/hooks/format.sh ] && echo yes)"
check "idempotent" "STATUS: OK" "$(s)"
rm .claude/agents; printf '../.agents/agents' > .claude/agents
s >/dev/null; check "plain file replaced" "../.agents/agents" "$(readlink .claude/agents)"
# another tool owns the hooks
git config core.hooksPath .husky
check "husky kept" "STATUS: HOOKS_PATH_TAKEN .husky" "$(s)"
check "not overwritten" ".husky" "$(git config core.hooksPath)"
check "force" "STATUS: OK" "$(.agents/setup --quick --force-hooks | tail -n1)"
git config --unset core.hooksPath; printf '#!/bin/sh\n' > .git/hooks/pre-commit
contains "custom .git/hooks kept" "HOOKS_PATH_TAKEN" "$(s)"
check "still unset" "" "$(git config core.hooksPath)"
rm .git/hooks/pre-commit
# a real skills folder is never replaced
rm .claude/skills; mkdir -p .claude/skills/mine
check "real folder kept" "STATUS: SKILLS_DIR_TAKEN .claude/skills" "$(s)"
check "folder intact" "yes" "$([ -d .claude/skills/mine ] && echo yes)"
# design folder: only with UI work, created once, never overwritten
rm -rf .claude/skills; s >/dev/null
check "no UI no design folder" "no" "$([ -d docs/design ] && echo yes || echo no)"
printf '{"dependencies":{"react":"18"}}\n' > package.json
s >/dev/null
check "UI creates README" "yes" "$([ -f docs/design/README.md ] && echo yes)"
check "nested CLAUDE.md" "@README.md" "$(cat docs/design/CLAUDE.md)"
check "decisions" "yes" "$([ -f docs/design/decisions.md ] && echo yes)"
echo mine > docs/design/README.md; rm docs/design/decisions.md
contains "only missing files" "fixed   docs/design/: decisions.md" "$(.agents/setup --quick)"
check "never overwrites" "mine" "$(cat docs/design/README.md)"
check "second run" "ok      docs/design/" "$(.agents/setup --quick | grep 'docs/design')"
check "no architecture folder" "no" "$([ -d docs/architecture ] && echo yes || echo no)"
# worktrees get the main checkout's untracked links (shared notes folders)
cd "$T" && rm -rf "$T/repo" && mkrepo; rm -rf .claude
mkdir -p "$T/shared/work" "$T/shared/design" docs; echo keep > "$T/shared/work/n.md"; echo t > docs/guide.md
cp .agents/gitignore .gitignore; git add -A >/dev/null; git commit -q -m "chore: init"
rm -rf .agents/work; ln -s "$T/shared/work" .agents/work; ln -s ../../shared/design docs/design
ln -s "$T/gone" docs/lost; ln -s guide.md docs/tracked; git add docs/tracked; git commit -q -m "chore: tracked link"
mkdir "$T/shared/handoffs"; ln -s "$T/shared/handoffs" .agents/handoffs
check "linked work not committable" "" "$(git status --porcelain | grep -E 'agents/(work|handoffs)')"
# links that stay inside the project are ordinary files of it: left completely alone, also when dangling
mkdir docs/v2; echo v > docs/v2/a.md; ln -s v2 docs/latest; ln -s not-yet docs/next; ln -s "$T/repo/docs/v2/a.md" docs/file
w="$T/wt"; git worktree add -q -b feat/x "$w"
mkdir -p "$w/.agents/work/logs" "$w/.agents/work/scratch"; touch "$w/.agents/work/.setup" "$w/.agents/work/harness-events.log" "$w/.agents/work/.context-k"
out=$(.agents/setup --links "$w")
check "work linked" "$T/shared/work" "$(readlink "$w/.agents/work")"
check "handoffs linked" "$T/shared/handoffs" "$(readlink "$w/.agents/handoffs")"
check "relative link resolved from main" "yes" "$([ "$w/docs/design" -ef "$T/shared/design" ] && [ -L "$w/docs/design" ] && echo yes)"
check "dangling linked, not created" "yes no" "$([ -L "$w/docs/lost" ] && echo yes) $([ -e "$T/gone" ] && echo yes || echo no)"
contains "dangling said" "dangling" "$out"
check "tracked link from the checkout" "guide.md" "$(readlink "$w/docs/tracked")"
check "worktree clean" "" "$(git -C "$w" status --porcelain)"
check "links only" "no" "$([ -e "$w/.claude" ] && echo yes || echo no)"
check "again" "STATUS: OK" "$(.agents/setup --links "$w" | tail -n1)"
check "shared untouched" "keep" "$(cat "$T/shared/work/n.md")"
for l in latest next file; do
  check "inside link docs/$l: not linked, not hidden" "no no" "$([ -L "$w/docs/$l" ] && echo yes || echo no) $(git check-ignore -q "docs/$l" && echo yes || echo no)"
done
rm docs/latest docs/next docs/file; rm -r docs/v2
# a worktree made without --links gets them from plain setup, before any mkdir
w2="$T/wt2"; git worktree add -q -b feat/y "$w2"; "$w2/.agents/setup" --quick >/dev/null
check "setup links first" "$T/shared/work" "$(readlink "$w2/.agents/work")"
# a real folder with task files is kept
w3="$T/wt3"; git worktree add -q -b feat/z "$w3"; mkdir -p "$w3/.agents/work"; echo mine > "$w3/.agents/work/ABC-1.md"
contains "real folder said" "kept    .agents/work" "$(.agents/setup --links "$w3")"
check "real folder kept" "mine" "$(cat "$w3/.agents/work/ABC-1.md")"
# linked docs folder, and a dangling work link: nothing is created in their place
git rm -rq docs >/dev/null; git commit -q -m "chore: docs move out"; rm -rf docs; ln -s "$T/shared/design" docs; rm .agents/work; ln -s "$T/nowork" .agents/work
rm .agents/handoffs; ln -s "$T/nohandoffs" .agents/handoffs
w4="$T/wt4"; git worktree add -q -b feat/q "$w4"; .agents/setup --links "$w4" >/dev/null
check "docs linked" "$T/shared/design" "$(readlink "$w4/docs")"
contains "dangling handoffs said in the main checkout" "missing .agents/handoffs" "$(.agents/setup --quick 2>&1)"
contains "dangling handoffs said in the worktree" "missing .agents/handoffs" "$("$w4/.agents/setup" --quick 2>&1)"
check "no handoffs folder in its place" "yes no" "$([ -L "$w4/.agents/handoffs" ] && echo yes) $([ -e "$T/nohandoffs" ] && echo yes || echo no)"
contains "dangling work said" "missing .agents/work" "$("$w4/.agents/setup" --quick 2>&1)"
check "no folder in its place" "yes no" "$([ -L "$w4/.agents/work" ] && echo yes) $([ -e "$T/nowork" ] && echo yes || echo no)"
# a linked docs or docs/design folder is never filled with blank templates
cd "$T" && rm -rf "$T/repo" && mkrepo; rm -rf .claude
printf '{"dependencies":{"react":"18"}}\n' > package.json; git add -A >/dev/null; git commit -q -m "chore: init"
mkdir -p "$T/notes"; ln -s "$T/notes" docs; s >/dev/null
check "linked docs left empty" "" "$(ls -A "$T/notes")"
rm docs; mkdir docs; ln -s "$T/notes" docs/design; s >/dev/null
check "linked design left empty" "" "$(ls -A "$T/notes")"
rm docs/design; ln -s "$T/nodesign" docs/design; s >/dev/null
check "dangling design link: nothing created" "no" "$([ -e "$T/nodesign" ] && echo yes || echo no)"
rm docs/design; rmdir docs; ln -s "$T/notes" docs; w5="$T/wt5"; git worktree add -q -b feat/d "$w5"; mkdir "$w5/docs"; echo own > "$w5/docs/own.md"
"$w5/.agents/setup" --quick >/dev/null 2>&1
check "linked in main: not filled in the worktree" "no" "$([ -e "$w5/docs/design" ] && echo yes || echo no)"
done_
