#!/usr/bin/env bash
# bin/gate-check: PASS/FAIL per deterministic gate item.
. "$(dirname "$0")/lib.sh"; mkrepo
copy_clients
jq '.checks = {ok:{stage:"commit",os:"any",cmd:"true"}}' .agents/harness.json > x && mv x .agents/harness.json
printf '.agents/work/\n' > .gitignore
git add -A >/dev/null; git commit -q -m "chore: init"; git switch -q -c feat/ABC-4-x
last() { .agents/bin/gate-check "$@" | tail -n1; }
check "no handoff" "STATUS: FAILED 4" "$(last 3)"
cp .agents/templates/handoff.md .agents/work/ABC-4.md
contains "gate 3 needs the plan file" "FAIL plan file docs/design/ABC-4/plan.md exists" "$(.agents/bin/gate-check 3)"
mkdir -p .agents/work/scratch/ABC-4; cp .agents/templates/plan.md .agents/work/scratch/ABC-4/plan.md
check "template plan" "STATUS: FAILED 3" "$(last 3)"
sed -i.bak 's/^1\. <next step>/1. do it/' .agents/work/ABC-4.md
sed -i.bak -e 's/<small task, one commit>/Do it/' -e "s/<what the user.*/See it/" -e "s/<how to see.*/open it/" -e 's/<what is in, what is out>/all/' -e 's/<what changes there>/the call/' -e 's/<snippet or the exact change>/x = 1/' -e 's/test: <.*/test: it runs/' .agents/work/scratch/ABC-4/plan.md; rm -f .agents/work/*.bak .agents/work/scratch/ABC-4/*.bak
check "filled plan" "STATUS: OK" "$(last 3)"
# a task without a line number or a test fails, and says which task and what is missing
printf '\n## 2. second task\n- after: 1\n- files: `src/a.kt` add a field\n- change: x\n- verify: .agents/bin/check ok\n- agent: coder\n' >> .agents/work/scratch/ABC-4/plan.md
contains "names what is missing" "FAIL plan task 2. second task: files test missing" "$(.agents/bin/gate-check 3)"
check "plan gaps count" "STATUS: FAILED 1" "$(last 3)"
printf '# plan\nScope: x\n' > .agents/work/scratch/ABC-4/plan.md
contains "plan without tasks" "FAIL plan task no tasks" "$(.agents/bin/gate-check 3)"
rm .agents/work/scratch/ABC-4/plan.md
check "gate 4"        "STATUS: OK" "$(last 4)"
contains "gate 5 needs review" "FAIL grader review says VERDICT: PASS" "$(.agents/bin/gate-check 5)"
mkdir -p .agents/work/scratch/ABC-4; echo "VERDICT: PASS" > .agents/work/scratch/ABC-4/review.md
contains "gate 5 needs a code review" "FAIL code review saved for the user" "$(.agents/bin/gate-check 5)"
echo "no findings" > .agents/work/scratch/ABC-4/code-review.md
check "gate 5"        "STATUS: OK" "$(last 5)"
echo "VERDICT: BLOCK" > .agents/work/scratch/ABC-4/ui-review.md
check "ui blocks"     "STATUS: FAILED 1" "$(last 5)"
.agents/bin/gate-check 9 >/dev/null; check "usage" 2 "$?"
# design: artifact links need an exported copy in docs/design/
check "no brief fails" "STATUS: FAILED 1" "$(last 2)"
check "gate 0 needs a brief too" "STATUS: FAILED 1" "$(last 0)"
check "no designs artifacts" "STATUS: OK" "$(last artifacts)"
mkdir -p docs/design/ABC-4
printf '# brief\n## Shape\n[ list ]\n## Links\n- Mockup: https://claude.ai/public/artifacts/abc · copy: docs/design/ABC-4/mockup.html\n' > docs/design/ABC-4/brief.md
out=$(.agents/bin/gate-check 2)
check "missing copy fails" "STATUS: FAILED 1" "$(printf '%s' "$out" | tail -n1)"
contains "names the file" "https://claude.ai/public/artifacts/abc in docs/design/ABC-4/brief.md has no exported copy" "$out"
rm -rf .agents/work/scratch/ABC-4/ui-review.md
contains "build gate fails too" "FAIL artifact" "$(.agents/bin/gate-check 4)"
printf '<html></html>\n' > docs/design/ABC-4/mockup.html
check "copy exists passes" "STATUS: OK" "$(last 2)"
printf 'Board: https://v0.dev/chat/x\n' >> docs/design/ABC-4/brief.md
check "other host fails" "STATUS: FAILED 1" "$(last artifacts)"
printf 'See https://example.com/x\n' > docs/design/ABC-4/notes.md
check "other links ignored" "STATUS: FAILED 1" "$(last artifacts)"
# index and decisions: relative links must exist
rm docs/design/ABC-4/notes.md; printf -- '- Mockup: docs/design/ABC-4/mockup.html\n' > docs/design/ABC-4/brief.md
cp .agents/templates/design/README.md .agents/templates/design/decisions.md docs/design/
check "template links pass" "STATUS: OK" "$(last 2)"
printf '| ![](ABC-4/mockup.png) | ABC-4 | chosen | [src](ABC-4/mockup.html#state-empty) |\n[web](https://x.dev/a)\n' >> docs/design/README.md
out=$(.agents/bin/gate-check 2)
check "missing png fails" "STATUS: FAILED 1" "$(printf '%s' "$out" | tail -n1)"
contains "names the missing path" "FAIL link ABC-4/mockup.png in docs/design/README.md: docs/design/ABC-4/mockup.png is missing" "$out"
contains "anchor link ok" "PASS link ABC-4/mockup.html in docs/design/README.md" "$out"
printf 'png' > docs/design/ABC-4/mockup.png
printf -- '- [brief](ABC-9/brief.md)\n' >> docs/design/decisions.md
contains "decisions checked" "FAIL link ABC-9/brief.md in docs/design/decisions.md" "$(.agents/bin/gate-check artifacts)"
# the issue id follows the hooks' rule: argument, else .agents/work/current, else the branch; a version is no issue
planfor() { .agents/bin/gate-check 3 "$@" | grep -o 'plan file [^ ]*' | head -n 1; }
rm -f .agents/work/current; git switch -q -c chore/release-0-8-1
check "release branch names no issue" "plan file docs/design/none/plan.md" "$(planfor)"
git switch -q -c feat/ABC-99-y
check "id from the branch" "plan file docs/design/ABC-99/plan.md" "$(planfor)"
echo ABC-4 > .agents/work/current
check "current wins over the branch" "plan file docs/design/ABC-4/plan.md" "$(planfor)"
check "argument wins" "plan file docs/design/ABC-7/plan.md" "$(planfor ABC-7)"
# the handoff is read from .agents/handoffs when that is there; a dangling link fails instead of falling back
mkdir "$T/vault"; ln -s "$T/vault" .agents/handoffs
contains "no handoff in handoffs" "FAIL handoff file .agents/handoffs/ABC-4.md exists" "$(.agents/bin/gate-check 3)"
cp .agents/work/ABC-4.md "$T/vault/"
contains "handoff in handoffs" "PASS handoff file .agents/handoffs/ABC-4.md exists" "$(.agents/bin/gate-check 3)"
rm .agents/handoffs; ln -s "$T/gone" .agents/handoffs
contains "dangling handoffs fails" "FAIL handoff file .agents/handoffs/ABC-4.md exists" "$(.agents/bin/gate-check 3)"
done_
