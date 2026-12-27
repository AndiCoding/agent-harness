#!/usr/bin/env bash
# bin/git-task: every reachable STATUS code without GitHub (start, status, sync incl. CONFLICT, pr guards, finish).
. "$(dirname "$0")/lib.sh"; mkrepo
st() { "$@" 2>/dev/null | tail -n1 | cut -d' ' -f2; }
echo base > f.txt; git add -A >/dev/null; git commit -q -m "chore: init"
g=.agents/bin/git-task
check "bad name"      "BAD_NAME"    "$(st $g start Feature-x)"
check "no remote pr"  "ON_MAIN"     "$(st $g pr 'feat: x')"
check "no remote"     "NO_REMOTE"   "$(st $g sync)"
check "no upstream"   "NO_UPSTREAM" "$(st $g status)"
check "usage"         "USAGE"       "$(st $g bogus)"
$g bogus >/dev/null 2>&1; check "usage exit" 2 "$?"
# remote + worktree
git init -q --bare "$T/origin.git"; git remote add origin "$T/origin.git"
HARNESS_ALLOW_MAIN_PUSH=1 HARNESS_SKIP_PREPUSH_CHECKS=1 git -c core.hooksPath=/dev/null push -q -u origin main 2>/dev/null
git remote set-head origin main >/dev/null 2>&1
out=$($g start feat/ABC-5-thing); check "created" "OK_CREATED" "$(printf '%s' "$out" | tail -n1 | cut -d' ' -f2)"
w="$T/repo/.claude/worktrees/feat-ABC-5-thing"
check "exists"        "OK_EXISTS"   "$(st $g start feat/ABC-5-thing)"
cd "$w" || exit 1
check "clean"         "NO_UPSTREAM" "$(st $g status)"
echo mine > f.txt
check "dirty"         "DIRTY"       "$(st $g status)"
check "dirty sync"    "DIRTY"       "$(st $g sync)"
git commit -qam "fix: mine"
check "up to date"    "OK_UP_TO_DATE" "$(st $g sync)"
check "bad title"     "BAD_TITLE"   "$(st $g pr 'added stuff')"
# main moves with a conflicting change
cd "$T/repo"; echo theirs > f.txt; git commit -qam "fix: theirs"
HARNESS_ALLOW_MAIN_PUSH=1 HARNESS_SKIP_PREPUSH_CHECKS=1 git -c core.hooksPath=/dev/null push -q origin main 2>/dev/null
cd "$w"
out=$($g sync); check "conflict" "STATUS: CONFLICT f.txt " "$(printf '%s' "$out" | tail -n1)"
check "tree unchanged" "mine" "$(cat f.txt)"
check "not merged"    "NOT_MERGED"  "$(cd "$T/repo" && PATH=/usr/bin:/bin st $g finish feat/ABC-5-thing)"
# merged branch is cleaned up
cd "$T/repo"; git merge -q -X ours feat/ABC-5-thing -m "Merge feat" >/dev/null 2>&1
check "finish"        "OK_CLEANED"  "$(PATH=/usr/bin:/bin st $g finish feat/ABC-5-thing)"
check "worktree gone" "no" "$([ -d "$w" ] && echo yes || echo no)"
check "worktree ignored" "" "$(cd "$T/repo" && git status --porcelain | grep worktrees)"
# old sibling location still works for finish
cd "$T/repo"; git branch -q feat/ABC-6-old; mkdir -p "$T/repo-worktrees"; git worktree add -q "$T/repo-worktrees/feat-ABC-6-old" feat/ABC-6-old
check "old location found" "OK_EXISTS" "$(st $g start feat/ABC-6-old)"
git merge -q feat/ABC-6-old >/dev/null 2>&1
check "finish old location" "OK_CLEANED" "$(PATH=/usr/bin:/bin st $g finish feat/ABC-6-old)"
check "old worktree gone" "no" "$([ -d "$T/repo-worktrees/feat-ABC-6-old" ] && echo yes || echo no)"
# worktree folder name differs from the branch name: finish still removes it, never fakes OK_CLEANED
cd "$T/repo"; git branch -q chore/ABC-8-odd; git worktree add -q "$T/repo/.claude/worktrees/ABC-8-odd" chore/ABC-8-odd
git merge -q chore/ABC-8-odd >/dev/null 2>&1
check "finish odd folder" "OK_CLEANED" "$(PATH=/usr/bin:/bin st $g finish chore/ABC-8-odd)"
check "odd worktree gone" "no" "$([ -d "$T/repo/.claude/worktrees/ABC-8-odd" ] && echo yes || echo no)"
check "odd branch gone" "" "$(git branch --list chore/ABC-8-odd)"
# a dirty odd-named worktree stays and gives DIRTY
git branch -q chore/ABC-9-dirty; git worktree add -q "$T/repo/.claude/worktrees/ABC-9-dirty" chore/ABC-9-dirty
git merge -q chore/ABC-9-dirty >/dev/null 2>&1; echo x >> "$T/repo/.claude/worktrees/ABC-9-dirty/f.txt"
check "finish odd dirty" "DIRTY" "$(PATH=/usr/bin:/bin st $g finish chore/ABC-9-dirty)"
git -C "$T/repo/.claude/worktrees/ABC-9-dirty" checkout -q f.txt; git worktree remove "$T/repo/.claude/worktrees/ABC-9-dirty"; git branch -q -D chore/ABC-9-dirty
# a handoff that exists only in the worktree (or differs there) stops finish: removing the worktree would lose it
printf '\n.agents/work\n' >> .git/info/exclude
git branch -q chore/ABC-30-h; w30="$T/repo/.claude/worktrees/ABC-30-h"; git worktree add -q "$w30" chore/ABC-30-h
mkdir -p "$w30/.agents/work" .agents/work; echo notes > "$w30/.agents/work/ABC-30.md"; echo cache > "$w30/.agents/work/board.md"
out=$(PATH=/usr/bin:/bin $g finish chore/ABC-30-h)
check "handoff only in worktree" "STATUS: HANDOFF_ONLY_IN_WORKTREE .agents/work/ABC-30.md" "$(printf '%s\n' "$out" | tail -n1)"
contains "says how to go on" "rerun" "$out"
check "nothing removed" "yes yes" "$([ -f "$w30/.agents/work/ABC-30.md" ] && echo yes) $(git branch --list chore/ABC-30-h | grep -q . && echo yes)"
echo older > .agents/work/ABC-30.md
check "handoff differs" "HANDOFF_ONLY_IN_WORKTREE" "$(PATH=/usr/bin:/bin st $g finish chore/ABC-30-h)"
echo notes > .agents/work/ABC-30.md
check "handoff copied back" "OK_CLEANED" "$(PATH=/usr/bin:/bin st $g finish chore/ABC-30-h)"
# a linked work folder is shared: no stop, and removing the worktree leaves its contents alone
mv .agents/work "$T/work.real"; mkdir -p "$T/notes/scratch"; echo keep > "$T/notes/ABC-31.md"; echo s > "$T/notes/scratch/s"; ln -s "$T/notes" .agents/work
git branch -q chore/ABC-31-l; w31="$T/repo/.claude/worktrees/ABC-31-l"; git worktree add -q "$w31" chore/ABC-31-l; .agents/setup --links "$w31" >/dev/null
check "work linked" "$T/notes" "$(readlink "$w31/.agents/work")"
check "finish with linked work" "OK_CLEANED" "$(PATH=/usr/bin:/bin st $g finish chore/ABC-31-l)"
check "linked contents untouched" "keep s no" "$(cat "$T/notes/ABC-31.md") $(cat "$T/notes/scratch/s") $([ -e "$w31" ] && echo yes || echo no)"
rm .agents/work; mv "$T/work.real" .agents/work
# linked handoffs are shared as well; a real handoffs folder, or an old handoff in work, stops finish unless the main checkout has it
printf '\n.agents/handoffs\n' >> .git/info/exclude; mkdir "$T/vault"; echo keep > "$T/vault/ABC-32.md"; ln -s "$T/vault" .agents/handoffs
git branch -q chore/ABC-32-v; w32="$T/repo/.claude/worktrees/ABC-32-v"; git worktree add -q "$w32" chore/ABC-32-v; .agents/setup --links "$w32" >/dev/null
check "handoffs linked" "$T/vault" "$(readlink "$w32/.agents/handoffs")"
mkdir -p "$w32/.agents/work"; echo old > "$w32/.agents/work/ABC-32.md"
check "old handoff in work" "STATUS: HANDOFF_ONLY_IN_WORKTREE .agents/work/ABC-32.md" "$(PATH=/usr/bin:/bin $g finish chore/ABC-32-v | tail -n1)"
echo keep > "$w32/.agents/work/ABC-32.md"
check "finish with linked handoffs" "OK_CLEANED" "$(PATH=/usr/bin:/bin st $g finish chore/ABC-32-v)"
check "linked handoffs untouched" "keep" "$(cat "$T/vault/ABC-32.md")"
git branch -q chore/ABC-33-r; w33="$T/repo/.claude/worktrees/ABC-33-r"; git worktree add -q "$w33" chore/ABC-33-r
mkdir -p "$w33/.agents/handoffs"; echo mine > "$w33/.agents/handoffs/ABC-33.md"
check "real handoffs folder" "STATUS: HANDOFF_ONLY_IN_WORKTREE .agents/handoffs/ABC-33.md" "$(PATH=/usr/bin:/bin $g finish chore/ABC-33-r | tail -n1)"
echo mine > "$T/vault/ABC-33.md"
check "real handoffs folder, copied" "OK_CLEANED" "$(PATH=/usr/bin:/bin st $g finish chore/ABC-33-r)"
rm .agents/handoffs
# the main checkout is never removed, and the branch still being there is not reported as cleaned
git switch -q -c chore/ABC-10-main; git merge -q main >/dev/null 2>&1
check "finish branch of main checkout" "FAILED" "$(PATH=/usr/bin:/bin st $g finish chore/ABC-10-main)"
check "main checkout kept" "yes" "$([ -d "$T/repo/.git" ] && echo yes || echo no)"
git switch -q main; git branch -q -D chore/ABC-10-main
# configurable dir
jq '.worktreeDir = "wt"' .agents/harness.json > x && mv x .agents/harness.json
check "custom dir" "OK_CREATED" "$(st $g start feat/ABC-7-cfg)"
check "custom dir used" "yes" "$([ -d "$T/repo/wt/feat-ABC-7-cfg" ] && echo yes)"
check "custom dir ignored" "" "$(git status --porcelain | grep -v harness.json | grep wt)"
# stale origin/HEAD: points at a branch the remote no longer has
git -C "$T/origin.git" branch -q trunk main; git -C "$T/origin.git" symbolic-ref HEAD refs/heads/trunk
git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
git -C "$T/origin.git" branch -q -D main
git fetch -q origin 2>/dev/null; git switch -q -c trunk origin/trunk 2>/dev/null
check "real default branch" "ON_MAIN" "$(st $g pr 'feat: x')"
# merge: gh fails after the PR was merged (e.g. --delete-branch cannot check out main): report the real state
mkdir -p "$T/fakegh"; echo OPEN > "$T/ghstate"
cat > "$T/fakegh/gh" <<EOF
#!/bin/sh
case "\$2" in
  view) echo "\$(cat "$T/ghstate") MERGEABLE https://example.test/pr/1" ;;
  checks) exit 0 ;;
  merge) [ -f "$T/ghmerges" ] && echo MERGED > "$T/ghstate"; exit 1 ;;
esac
EOF
chmod +x "$T/fakegh/gh"
touch "$T/ghmerges"
check "merge fails after merging" "OK_MERGED" "$(PATH="$T/fakegh:$PATH" st $g merge)"
echo OPEN > "$T/ghstate"; rm "$T/ghmerges"
check "merge really fails" "GH_FAILED" "$(PATH="$T/fakegh:$PATH" st $g merge)"
# start: a work folder linked in the main checkout is linked in the new worktree too
git switch -q main; mkdir -p "$T/shared"; rm -rf .agents/work; ln -s "$T/shared" .agents/work; ln -s "$T/vault" .agents/handoffs
$g start feat/ABC-20-link >/dev/null 2>&1; w="$T/repo/wt/feat-ABC-20-link"
check "start links work" "$T/shared" "$(readlink "$w/.agents/work")"
check "start links handoffs" "$T/vault" "$(readlink "$w/.agents/handoffs")"
check "start leaves it clean" "" "$(git -C "$w" status --porcelain | grep work)"
# pr: a fix needs proof that its test failed before and passes after, or a reason why no test can
git switch -q -c fix/ABC-21-proof; git commit -qam "chore: settle"; mkdir -p "$T/newgh"
printf '#!/bin/sh\n[ "$2" = create ] && { echo https://example.test/pr/2; exit 0; }\nexit 1\n' > "$T/newgh/gh"; chmod +x "$T/newgh/gh"
prb() { printf '%s\n' "$2" > "$T/body.md"; PATH="$T/newgh:$PATH" st $g pr "$1" "$T/body.md"; }
check "fix without a body" "BUG_PROOF_MISSING" "$(PATH="$T/newgh:$PATH" st $g pr 'fix: x')"
check "fix without proof" "BUG_PROOF_MISSING" "$(prb 'fix(app): x' 'just text')"
check "breaking fix without proof" "BUG_PROOF_MISSING" "$(prb 'fix(app)!: x' 'just text')"
check "fix with the template line untouched" "BUG_PROOF_MISSING" "$(prb 'fix: x' "$(cat .agents/templates/pr.md)")"
check "fix that only passes after" "BUG_PROOF_MISSING" "$(prb 'fix: x' '- Bug fix proof: test_x passes after the fix')"
check "fix with an empty reason" "BUG_PROOF_MISSING" "$(prb 'fix: x' '- Bug fix proof: no test: ')"
for left in 'no test: <reason>' 'test_x failed before the fix (<failing line>), passes after (STATUS: OK)' 'test_x failed before the fix (got 500), passes after (<STATUS line>)' '<test> failed before the fix (got 500), passes after (STATUS: OK)'; do
  check "placeholder left: $left" "BUG_PROOF_MISSING" "$(prb 'fix: x' "- Bug fix proof: $left")"
done
check "fix with proof" "OK_PR_CREATED" "$(prb 'fix: x' '- Bug fix proof: test_x failed before the fix (expected <200>, got 500), passes after (STATUS: OK)')"
for ok in '- Bug fix proof: before the fix test_x failed, after it passes' '- Bug fix proof: test_x FAILED before, PASSED after' '- Bug fix proof: No test: typo in a comment' '* bug fix proof: passes after the fix, failed before it' '- **Bug fix proof:** test_x fails before, passes after'; do
  check "other wording: $ok" "OK_PR_CREATED" "$(prb 'fix: x' "$ok")"
done
check "placeholder in other case" "BUG_PROOF_MISSING" "$(prb 'fix: x' '- Bug fix proof: No test: <Reason>')"
check "fix that only failed before" "BUG_PROOF_MISSING" "$(prb 'fix: x' '- Bug fix proof: test_x failed before the fix')"
check "fix with a reason" "OK_PR_CREATED" "$(prb 'fix: x' '- Bug fix proof: no test: typo in a comment')"
check "other types need none" "OK_PR_CREATED" "$(prb 'feat: x' 'just text')"
check "an open PR is only updated" "OK_PR_EXISTS" "$(PATH="$T/fakegh:$PATH" st $g pr 'fix: x')"
# pr in a repository without the harness: the title is checked by the hook beside the script
mkdir "$T/plain"; cd "$T/plain" || exit 1
git init -q -b main . && git -c user.email=t@example.com -c user.name=test -c commit.gpgsign=false commit -q --allow-empty -m "chore: init"; git switch -q -c feat/x
check "plain repo, good title" "NO_REMOTE" "$(st "$T/repo/.agents/bin/git-task" pr 'feat: x')"
check "plain repo, bad title"  "BAD_TITLE" "$(st "$T/repo/.agents/bin/git-task" pr 'added stuff')"
# a repository's own hook wins
mkdir -p .agents/githooks; printf '#!/bin/sh\nexit 1\n' > .agents/githooks/commit-msg; chmod +x .agents/githooks/commit-msg
check "own hook wins" "BAD_TITLE" "$(st "$T/repo/.agents/bin/git-task" pr 'feat: x')"
done_
