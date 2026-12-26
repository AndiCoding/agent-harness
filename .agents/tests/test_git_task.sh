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
git switch -q main; mkdir -p "$T/shared"; rm -rf .agents/work; ln -s "$T/shared" .agents/work
$g start feat/ABC-20-link >/dev/null 2>&1; w="$T/repo/wt/feat-ABC-20-link"
check "start links work" "$T/shared" "$(readlink "$w/.agents/work")"
check "start leaves it clean" "" "$(git -C "$w" status --porcelain | grep work)"
done_
