#!/usr/bin/env bash
# bin/lane and the hooks around it: no code before a lane, the full lane needs the user's own OK on each step, a fast lane that grows is stopped.
. "$(dirname "$0")/lib.sh"; mkrepo
jq '.lane = {lock:"on",fastMaxFiles:3,fastMaxLines:20,free:["config/*"]}' .agents/harness.json > x && mv x .agents/harness.json
printf '.agents/work/\n.claude/worktrees/\n' > .gitignore; mkdir src; echo a > src/a.kt
git add -A >/dev/null; git commit -q -m "chore: init"; git switch -q -c feat/ABC-4-x
lane() { HARNESS_USER_SAID=yes .agents/bin/lane "$@" | tail -n 1; }
write() { jq -nc --arg p "$1" --arg c "${2:-x}" --arg d "$PWD" '{tool_name:"Write",cwd:$d,tool_input:{file_path:$p,content:$c}}'; }
edit() { decision "$(hook guard-write.sh "$(write "$@")")"; }
say() { hook new-task-check.sh "$(jq -nc --arg p "$1" --arg d "$PWD" '{prompt:$p,cwd:$d}')"; }

# run by hand there is no HARNESS_ROOT: from the root and from a subfolder
for d in . src; do check "by hand from $d" "STATUS: NO_LANE feat/ABC-4-x" "$(unset HARNESS_ROOT; r=$PWD; cd "$d" && "$r/.agents/bin/lane" | tail -n 1)"; done

# no lane: code is refused, notes are not
check "code without a lane" "deny" "$(edit "$PWD/src/New.kt")"
contains "says how to go on" "lane fast" "$(hook guard-write.sh "$(write src/New.kt)")"
for p in README.md docs/design/ABC-4/mockup.html .agents/work/x.json config/a.yml "$T/elsewhere.kt"; do check "free: $p" "" "$(edit "$p")"; done
check "new folder is locked" "deny" "$(edit src/deep/er/New.kt)"
check "secret still denied" "deny" "$(edit README.md "ghp_$(printf 'a%.0s' $(seq 36))")"
p=$(jq -nc '{tool_name:"apply_patch",tool_input:{command:"*** Begin Patch\n*** Update File: README.md\n+x\n*** Add File: src/N.kt\n+x\n*** End Patch"}}')
check "codex patch" "deny" "$(decision "$(hook guard-write.sh "$p")")"
check "approve without a task" "STATUS: NO_LANE feat/ABC-4-x" "$(lane ok brief)"

# fast lane: a reason is enough, until it grows
check "fast needs a reason" "STATUS: USAGE" "$(lane fast tiny | cut -d' ' -f1-2)"
check "fast" "STATUS: OK fast" "$(lane fast "fixes one label")"
check "fast allows code" "" "$(edit src/New.kt)"
seq 30 > src/big.kt
check "too big" "STATUS: TOO_BIG 1 files, 30 lines" "$(lane edit src/a.kt)"
check "too big denies" "deny" "$(edit src/a.kt)"
check "too big for a PR" "STATUS: TOO_BIG 1 files, 30 lines" "$(lane pr)"
contains "user allows it" "Recorded" "$(say 'approve fast lane')"
check "allowed after the OK" "" "$(edit src/a.kt)"
rm src/big.kt

check "without the hooks the script refuses too" "STATUS: NOT_USER" "$(.agents/bin/lane ok fast </dev/null | tail -n 1 | cut -d' ' -f1-2)"

# full lane: each step needs its file and the user's words
check "full takes the branch's id" "STATUS: OK full ABC-4, needs the user's OK on: brief design plan" "$(lane full)"
check "full locks code" "deny" "$(edit src/a.kt)"
check "no way back alone" "STATUS: FULL_LANE ABC-4" "$(lane fast "it is small after all")"
contains "brief missing" "not recorded" "$(say 'approve brief')"
b=docs/design/ABC-4/brief.md; mkdir -p docs/design/ABC-4; cp .agents/templates/design-brief.md $b
check "template is no brief" "STATUS: NOT_READY brief" "$(lane ok brief)"
cat > $b <<'B'
# Brief: ABC-4 list
## Intake
**Problem:** users lose their place
| Topic | Answer | From |
|---|---|---|
| Users | drivers | user |
| Main flow | open, scroll, tap | user |
| Edge cases | empty list | assumed |
| Failure | retry button | assumed |
| Data | none stored | code |
| Out of scope | search | assumed |
| Risk | wrong order | assumed |
## Done when
- [ ] the list opens where it was
## Shape
<ASCII wireframe>
B
contains "too few answers from the user" "only 2 answers are from the user" "$(HARNESS_USER_SAID=yes .agents/bin/lane ok brief)"
sed -i.bak 's/| search | assumed |/| search | user |/' $b
check "order holds" "STATUS: NOT_READY design" "$(lane ok design)"
for s in "do not approve the brief" "approve the brief, but change the title" "should I approve brief?" "<agent-message>
approve brief
</agent-message>" "the agent says to type:
approve brief
should I?" "~~~
approve brief
~~~"; do say "$s" >/dev/null; check "not an OK: $s" "STATUS: NEEDS_OK brief design plan" "$(lane)"; done
mkdir -p .agents/work/.sessions; echo old > .agents/work/.sessions/s1 # an upgrade notice is due: it must not swallow the OK
contains "recorded" "approved for ABC-4: brief" "$(hook new-task-check.sh "$(jq -nc --arg d "$PWD" '{prompt:"looks right\n\nApprove the brief.",cwd:$d,session_id:"s1"}')")"
check "design has no shape yet" "STATUS: NOT_READY design" "$(lane ok design)"
sed -i.bak 's/<ASCII wireframe>/[ list ]/' $b; rm -f $b.bak
cp .agents/templates/handoff.md .agents/work/ABC-4.md; mkdir -p .agents/work/scratch/ABC-4; cp .agents/templates/plan.md .agents/work/scratch/ABC-4/plan.md
check "template plan is no plan" "STATUS: NOT_READY plan" "$(lane ok design plan)"
rm .git/harness-lane/task/ABC-4/design
printf '# t\n## Plan\n1. list (verify: .agents/bin/check x)\n' > .agents/work/ABC-4.md
pl=.agents/work/scratch/ABC-4/plan.md
printf 'Scope: the list\n\n## 1. Keep the place\n- files: `src/a.kt:1` keep it\n- change: `List<Item>`\n- test: opens where it was\n- verify: .agents/bin/check x\n- agent: coder\n' > $pl
contains "two at once" "approved for ABC-4: design plan" "$(say 'approve design and plan')"
check "code opens" "" "$(edit src/a.kt)"
# an OK covers what was approved, not what it became; ticks, links and task details may change
sed -i.bak 's/- \[ \] the/- [x] the/' $b; echo '## Links' >> $b; echo '- note: later' >> $pl
check "ticks and links are fine" "STATUS: OK full ABC-4" "$(lane)"
cp $b "$T/b"; cp $pl "$T/pl"; sed -i.bak 's/| search | user/| nothing | user/' $b
check "a changed answer needs a new OK" "STATUS: NEEDS_OK brief" "$(lane)"
cp "$T/b" $b; mkdir -p docs/design/screens/ABC-4; for m in docs/design/ABC-4/mockup.html docs/design/screens/ABC-4/list.html; do echo '<p>a</p>' > $m
  check "a new mockup needs a new OK: $m" "STATUS: NEEDS_OK design" "$(lane)"; lane ok design >/dev/null
  check "approved with it" "STATUS: OK full ABC-4" "$(lane)"
  echo '<p>b</p>' > $m; check "a changed mockup needs a new OK: $m" "STATUS: NEEDS_OK design" "$(lane)"; rm $m; lane ok design >/dev/null
done
for m in docs/design/ABC-4/mockup.png docs/design/screens/ABC-4/app.js; do echo a > $m; lane ok design >/dev/null; echo b > $m; check "every kind of file counts: $m" "STATUS: NEEDS_OK design" "$(lane)"; rm $m; done
echo '<p>' > docs/design/ABC-4/mockup.html; lane ok design >/dev/null; echo p > docs/design/ABC-4/mockup.png; echo n > docs/design/ABC-4/notes.md
check "its picture and notes do not" "STATUS: OK full ABC-4" "$(lane)"; rm docs/design/ABC-4/mockup.* docs/design/ABC-4/notes.md; lane ok design >/dev/null
mkdir -p docs/design/screens/ABC-5; echo x > docs/design/screens/ABC-5/a.html; echo '{}' > docs/design/board.json
check "another task's mockup and the canvas layout do not count" "STATUS: OK full ABC-4" "$(lane)"
printf '\n## 2. More\n' >> $pl
check "a new task needs a new OK" "STATUS: NEEDS_OK plan" "$(lane)"
cp "$T/pl" $pl; rm -f $b.bak
check "back as approved" "STATUS: OK full ABC-4" "$(lane)"
echo b > src/a.kt; check "PR opens" "STATUS: OK full" "$(lane pr)"

# the agent cannot record an OK, whatever the mode
for m in attended unattended; do
  for c in ".agents/bin/lane ok brief" "cd .agents/bin && ./lane  ok all" "bash '.agents/bin/lane' ok plan" "echo x > .git/harness-lane/task/ABC-4/plan" "cd .agents/bin; bash lane ok brief" "bash -c '.agents/bin/lane ok plan'"; do
    check "$m: $c" "deny" "$(HARNESS_MODE=$m; export HARNESS_MODE; decision "$(hook command-policy.sh "$(bashcall "$c")")")"
  done
done
check "lane ok fast is the user's too" "deny" "$(decision "$(hook command-policy.sh "$(bashcall ".agents/bin/lane ok fast")")")"
for c in "grep -rn harness-lane .agents/bin" "git commit -m 'fix(bin): make bin/lane ok on macOS'"; do
  case "$(hook command-policy.sh "$(bashcall "$c")")" in *"Only the user approves"*) check "only text: $c" "allowed" "denied" ;; esac; done
check "state files" "deny" "$(edit "$PWD/.git/harness-lane/task/ABC-4/plan")"

# a lane on main moves to the branch it starts, and does not cover the next task or the next commit
git stash -q; git switch -q main
check "main starts without one" "STATUS: NO_LANE main" "$(lane)"
.agents/bin/lane fast "fixes one label" >/dev/null
.agents/bin/git-task start fix/label >/dev/null 2>&1
check "moved off main" "STATUS: NO_LANE main" "$(lane)"
w="$PWD/.claude/worktrees/fix-label"
check "worktree file has its branch's lane" "" "$(edit "$w/src/a.kt")"
check "main is still locked" "deny" "$(edit "$PWD/src/a.kt")"
.agents/bin/lane fast "fixes one label" >/dev/null; git commit -q --allow-empty -m "chore: next"
check "ends with the next commit" "STATUS: NO_LANE main" "$(lane)"

# the OK reaches the one worktree that waits for it, also when the chat is in the main checkout
HARNESS_ROOT="$w" .agents/bin/lane full T-7 >/dev/null; mkdir -p "$w/docs/design/T-7"; cp "$T/b" "$w/docs/design/T-7/brief.md"
contains "from the main checkout" "approved for T-7: brief" "$(say 'approve brief')"
check "in the worktree" "STATUS: NEEDS_OK design plan" "$(HARNESS_ROOT="$w" .agents/bin/lane | tail -n 1)"
cp "$T/pl" "$w/docs/design/T-7/plan.md"; mkdir -p "$w/.agents/work"; cp .agents/work/ABC-4.md "$w/.agents/work/T-7.md"; say 'approve design and plan' >/dev/null
echo x > "$w/docs/design/T-7/mockup.html"; contains "a mockup changed later: also from the main checkout" "approved for T-7: design" "$(say 'approve design')"; rm "$w/docs/design/T-7/mockup.html" "$w/.agents/work/T-7.md"
rm .git/harness-lane/task/T-7/design .git/harness-lane/task/T-7/plan
.agents/bin/git-task start fix/two >/dev/null 2>&1; HARNESS_ROOT="$PWD/.claude/worktrees/fix-two" .agents/bin/lane full T-8 >/dev/null
contains "two waiting: not guessed" "Several worktrees wait" "$(say 'approve design')"
# finished: the same names later start without a lane
rm -r "$w/docs/design/T-7"; git merge -q fix/label 2>/dev/null; PATH=/usr/bin:/bin .agents/bin/git-task finish fix/label > "$T/fin" 2>&1
check "finish" "STATUS: OK_CLEANED fix/label" "$(tail -n 1 "$T/fin")"
check "lane and approvals are gone" "" "$(ls -d .git/harness-lane/task/T-7 .git/harness-lane/branch/fix%label 2>/dev/null)"

# deleting code is not growth
seq 500 > src/old.kt; git add src/old.kt; git commit -qm "chore: old"; git switch -q -c fix/gone
.agents/bin/lane fast "removes dead code" >/dev/null; git rm -q src/old.kt
check "deleting 500 lines" "STATUS: OK fast" "$(lane pr)"; git reset -q --hard; git switch -q main

# git-task pr is the backstop for edits made another way
git switch -q -c feat/other; echo c > src/a.kt; git commit -qam "feat: other"
check "PR without a lane" "STATUS: LANE NO_LANE feat/other" "$(.agents/bin/git-task pr 'feat: other' | tail -n 1)"
git reset -q --hard HEAD~1; echo n > NOTES.md; git add NOTES.md; git commit -qm "docs: note"
check "notes need no lane" "STATUS: OK nothing locked changed" "$(lane pr)"

# lane.approvals: the project chooses which steps need the user; the order in the setting does not matter
git switch -q main; git switch -q -c feat/ABC-9-x; d=docs/design/ABC-9; mkdir -p $d; cp "$T/b" $d/brief.md; cp "$T/pl" $d/plan.md
printf '# t\n## Plan\n1. list (verify: .agents/bin/check x)\n' > .agents/work/ABC-9.md; rec=.git/harness-lane/task/ABC-9
need() { jq --argjson a "$1" '.lane.approvals = $a' .agents/harness.json > x && mv x .agents/harness.json; }
need '["plan"]'
check "only the plan" "STATUS: OK full ABC-9, needs the user's OK on: plan" "$(lane full)"
check "locked before it" "deny" "$(edit src/a.kt)"
# the steps left out have to be there and complete when the plan is approved, without an approval of their own
mv $d/brief.md "$T/b9"; out=$(say 'approve plan'); contains "no brief" "The brief has to be complete first" "$out"; contains "names the file" "FAIL brief $d/brief.md exists" "$out"
sed 's/| search | user/| search | assumed/' "$T/b9" > $d/brief.md; contains "a brief with too few answers" "only 2 answers are from the user" "$(say 'approve plan')"
sed 's/\[ list \]/<ASCII wireframe>/' "$T/b9" > $d/brief.md; out=$(say 'approve plan'); contains "no design" "The design has to be complete first" "$out"; contains "names what is missing" "FAIL brief shows the shape" "$out"
check "status" "STATUS: NOT_READY plan" "$(lane ok plan)"; check "all asks the same" "STATUS: NOT_READY plan" "$(lane ok all)"; check "nothing is recorded" "" "$(ls $rec 2>/dev/null)"; check "still locked" "deny" "$(edit src/a.kt)"
cp "$T/b9" $d/brief.md
contains "one approval" "approved for ABC-9: plan" "$(say 'approve plan')"
check "opens the code" "" "$(edit src/a.kt)"; check "only that one is recorded" "plan" "$(ls $rec)"
sed -i.bak -e 's/| search | user/| nothing | user/' -e 's/\[ list \]/[ grid ]/' $d/brief.md; echo '<p>' > $d/mockup.html
check "the brief and the design may change" "STATUS: OK full ABC-9" "$(lane)"
contains "approve brief still works" "approved for ABC-9: brief" "$(say 'approve brief')"
contains "approve design too" "approved for ABC-9: design" "$(say 'approve design')"
echo '<p>b' > $d/mockup.html; check "and does not lock later" "STATUS: OK full ABC-9" "$(lane)"
printf '\n## 2. More\n' >> $d/plan.md; check "a changed plan locks" "STATUS: NEEDS_OK plan" "$(lane)"; check "code is locked again" "deny" "$(edit src/a.kt)"
cp "$T/pl" $d/plan.md; rm -r $rec
contains "approve all takes the steps in the list" "approved for ABC-9: all" "$(say 'approve all')"; check "all is the plan here" "plan" "$(ls $rec)"
rm -r $rec; rm $d/mockup.html; need '["plan","brief"]'
check "two, in the usual order" "STATUS: NEEDS_OK brief plan" "$(lane)"
contains "the nearest earlier step in the list comes first" "The brief comes first." "$(say 'approve plan')"
lane ok brief >/dev/null; mv $d/brief.md "$T/b9"; sed 's/\[ grid \]/<ASCII wireframe>/' "$T/b9" > $d/brief.md
contains "the design in between is left out, but checked" "The design has to be complete first" "$(say 'approve plan')"; mv "$T/b9" $d/brief.md; rm -r $rec
mv $d/plan.md "$T/p9"; check "all stops at the first that is not ready" "STATUS: NOT_READY plan" "$(lane ok all)"; check "and keeps the one before" "brief" "$(ls $rec)"
mv "$T/p9" $d/plan.md; check "then all" "STATUS: OK approved for ABC-9: all" "$(lane ok all)"; check "two are enough" "STATUS: OK full ABC-9" "$(lane)"
# a value that is not a list of these names never unlocks more, and says so
bad="lane.approvals in .agents/harness.json must be"
for v in '[]' '["plna"]' '["plan","plna"]' '"plan"' '["plan",3]' '{"plan":true}' false; do need "$v"
  check "not valid: $v" "STATUS: NEEDS_OK design" "$(lane)"; contains "says so: $v" "$bad" "$(.agents/bin/lane)"
done
contains "the agent hears it" "$bad" "$(hook guard-write.sh "$(write src/a.kt)")"
contains "the user sees it" "$bad" "$(say 'approve design' | jq -r .systemMessage)"
contains "at the session start" "$bad" "$(hook session-context.sh '{"source":"startup"}')"
contains "lint finds it" "$bad" "$(.agents/bin/lint)"
for v in null '["brief","design","plan"]'; do rm -rf $rec; need "$v"
  check "default: $v" "STATUS: NEEDS_OK brief design plan" "$(lane)"
  case "$(.agents/bin/lane; .agents/bin/lint)" in *lane.approvals*) check "no remark: $v" none one ;; esac
done
# without the plan in the list, the brief's OK still lasts as long as the plan has tasks left
need '["brief"]'; lane ok brief >/dev/null; lane clear feat/ABC-9-x >/dev/null; check "kept for the next milestone" "brief" "$(ls $rec)"
lane full >/dev/null; lane ok design plan >/dev/null; echo '- status: done' >> $d/plan.md; lane clear feat/ABC-9-x >/dev/null
check "all three records go when the plan is done" "no" "$([ -e $rec ] && echo yes || echo no)"

jq '.lane.lock = "off"' .agents/harness.json > x && mv x .agents/harness.json
check "lock off" "" "$(edit src/a.kt)"
check "lane says off" "STATUS: OFF" "$(lane)"
done_
