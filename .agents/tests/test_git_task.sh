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
done_
