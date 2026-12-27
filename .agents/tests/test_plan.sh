#!/usr/bin/env bash
# bin/plan and git-task split/join: a plan's milestones are checked, tasks that share no file get a worktree each and come back one by one.
. "$(dirname "$0")/lib.sh"; mkrepo
jq '.lane.lock = "on"' .agents/harness.json > x && mv x .agents/harness.json
printf '.agents/work/\n.claude/worktrees/\n' > .gitignore
D=docs/design/ABC-4; P=$D/plan.md; mkdir -p $D src
write_plan() { cat > $P <<'B'
# ABC-4 plan
Scope: a list with search

## M1. See the list
Try: open the app

### 1. Model
- after: none
- files: `src/model.kt:1` the item
- change:
  ```
  ## 9. not a task
  ```
### 2. List
- after: 1
- files: `src/list.kt:1` the list
  `src/listTest.kt:1`
### 3. Row
- after: 1
- files: `src/row.kt:1`
### 4. Join them
- after: 2, 3
- files: `src/list.kt:9`, `src/row.kt:9`

## M2. Search the list
Try: type a word
### 5. Search
- after: none
- files: `src/list.kt:20`
B
}
write_plan; echo m > src/model.kt
git add -A >/dev/null; git commit -q -m "chore: init"; git switch -q -c feat/ABC-4-m1
plan() { .agents/bin/plan "$@" | tail -n 1; }
g=.agents/bin/git-task; st() { $g "$@" 2>/dev/null | tail -n 1; }
problem() { sed -i.bak "$1" $P; rm -f $P.bak; contains "$2" "$2" "$(.agents/bin/plan check)"; check "gate 3 says it too: $2" "yes" "$(.agents/bin/gate-check 3 | grep -qF "FAIL plan: " && echo yes)"; write_plan; }

check "sound plan" "STATUS: OK 5 tasks, 2 milestones" "$(plan check)"
problem '/^### 3/,/^- files/s/after: 1/after: none/; s/src\/row.kt:1/src\/model.kt:4/' "tasks 1 and 3 can run side by side but both change src/model.kt"
problem '/^### 3/,/^- files/s/row.kt:1/:1/; s/`src\/:1`/`src\/`/' "tasks 2 and 3 can run side by side but both change src/list.kt"
problem '/^### 1/,/^- files/s/after: none/after: 4/' "waits for itself"
problem '/^### 1/,/^- files/s/after: none/after: 5/' "which is in a later milestone"
problem '/^### 3/,/^- files/s/after: 1/after: 8/' "names a task that is not in the plan"
problem '/^### 3/,/^- files/{/after/d;}' 'task 3. Row has no "after:"'
problem '/^Try: type/d' 'milestone M2. Search the list has no "Try:" line'
problem 's/^### 3/### 2/' "task number 2 is used twice"

check "one to start with" "STATUS: ONE 1" "$(plan next)"
check "not ready yet" "STATUS: NOT_READY task 2 (plan next: ONE 1)" "$(st split 2)"
check "done" "STATUS: OK task 1 is done" "$(plan done 1)"
check "two side by side" "STATUS: PARALLEL 2 3" "$(plan next)"
check "split needs a commit" "DIRTY" "$(st split 2 3 | cut -d' ' -f2)"
git commit -qam "feat: model"

# the full lane's approvals hold in the task branches
.agents/bin/lane full ABC-4 >/dev/null; mkdir -p .git/harness-lane/task/ABC-4
for s in brief design; do echo x > .git/harness-lane/task/ABC-4/$s; done
grep -E '^(Scope:|Try:|###? )' $P | sed 's/[[:space:]]*$//' | cksum | tr ' ' '-' > .git/harness-lane/task/ABC-4/plan
check "approved" "STATUS: OK full ABC-4" "$(.agents/bin/lane | tail -n 1)"
check "split" "STATUS: OK_SPLIT 2" "$(st split 2 3)"
w=$PWD/.claude/worktrees; w2=$w/feat-ABC-4-m1-t2; w3=$w/feat-ABC-4-m1-t3
check "both run" "STATUS: WAIT 2 3" "$(plan next)"
check "code is open in a task worktree" "" "$(decision "$(hook guard-write.sh "$(jq -nc --arg p "$w2/src/list.kt" '{tool_name:"Write",tool_input:{file_path:$p,content:"x"}}')")")"
check "no PR while tasks are out" "TASKS_OPEN" "$(st pr 'feat: x' | cut -d' ' -f2)"
check "nothing to join yet" "STATUS: NO_COMMITS feat/ABC-4-m1-t2" "$(st join 2)"
echo l > "$w2/src/list.kt"
check "uncommitted work is not lost" "TASK_DIRTY" "$(st join 2 | cut -d' ' -f2)"
git -C "$w2" add -A; git -C "$w2" commit -qm "feat: list"
echo r > "$w3/src/row.kt"; echo x > "$w3/src/list.kt"; git -C "$w3" add -A; git -C "$w3" commit -qm "feat: row"
check "join" "STATUS: OK_JOINED 2" "$(st join 2)"
check "joined file" "l" "$(cat src/list.kt)"
check "worktree and branch gone" "" "$(ls -d "$w2" 2>/dev/null; git branch --list feat/ABC-4-m1-t2)"
check "clean, plan says done" " 1" "$(git status --porcelain) $(sed -n '/^### 2/,/^### 3/p' $P | grep -c 'status: done')"
contains "another task's file" "src/list.kt belongs to task 2 4 5" "$($g join 3)"
git -C "$w3" rm -q --cached src/list.kt; rm "$w3/src/list.kt"; git -C "$w3" commit -qm "fix: own files only"
check "join after the fix" "STATUS: OK_JOINED 3" "$(st join 3)"
check "approvals still stand" "STATUS: OK full ABC-4" "$(.agents/bin/lane | tail -n 1)"
check "then the one that joins them" "STATUS: ONE 4" "$(plan next)"
check "conflicting join leaves the tree alone" "STATUS: CONFLICT src/row.kt " "$(st split 4 >/dev/null; echo a > "$w/feat-ABC-4-m1-t4/src/row.kt"; git -C "$w/feat-ABC-4-m1-t4" commit -qam "feat: a"; echo b > src/row.kt; git commit -qam "feat: b"; st join 4)"
check "still clean" "" "$(git status --porcelain)"
git worktree remove --force "$w/feat-ABC-4-m1-t4"; git branch -q -D feat/ABC-4-m1-t4; plan done 4 >/dev/null; git commit -qam "docs: plan"
contains "next milestone after a PR" "M1. See the list is finished: it gets its own pull request" "$(.agents/bin/plan next)"

# finishing the first milestone keeps the approvals for the next one; finishing the last drops them
git switch -q main; git merge -q feat/ABC-4-m1; PATH=/usr/bin:/bin $g finish feat/ABC-4-m1 >/dev/null 2>&1
check "kept" "brief design plan " "$(cd .git/harness-lane/task/ABC-4 && printf '%s ' *)"
git switch -q -c feat/ABC-4-m2; check "next milestone is open" "STATUS: OK full ABC-4" "$(.agents/bin/lane full ABC-4 | tail -n 1)"
plan done 5 >/dev/null; check "all done" "STATUS: ALL_DONE" "$(plan next)"; git commit -qam "feat: search"
git switch -q main; git merge -q feat/ABC-4-m2; PATH=/usr/bin:/bin $g finish feat/ABC-4-m2 >/dev/null 2>&1
check "dropped" "no" "$([ -e .git/harness-lane/task/ABC-4 ] && echo yes || echo no)"

# a plan in a linked folder stays a link; an older plan without milestones is one list, in order; a small milestone is for one agent
mkdir -p "$T/vault/ABC-6" .agents/work/scratch/ABC-5; ln -s "$T/vault/ABC-6" docs/design/ABC-6
printf 'Scope: x\n\n## 1. A\n- files: `a.kt:1`\n\n## 2. B\n- files: `a.kt:1`\n' > .agents/work/scratch/ABC-5/plan.md
cp .agents/work/scratch/ABC-5/plan.md "$T/vault/ABC-6/plan.md"
check "old plan is sound" "STATUS: OK 2 tasks, 1 milestones" "$(plan check ABC-5)"
check "in order" "STATUS: ONE 1" "$(plan next ABC-5)"
plan done 1 ABC-6 >/dev/null; check "written through the link" "1 STATUS: ONE 2" "$(grep -c 'status: done' "$T/vault/ABC-6/plan.md") $(plan next ABC-6)"
write_plan; plan done 1 ABC-4 >/dev/null; jq '.plan.parallelFrom = 5' .agents/harness.json > x && mv x .agents/harness.json
check "small milestone: one agent" "STATUS: ONE 2" "$(plan next ABC-4)"
check "no plan" "NO_PLAN" "$(plan next ABC-9 | cut -d' ' -f2)"
check "usage" "STATUS: USAGE" "$(plan bogus | cut -d' ' -f1-2)"
done_
