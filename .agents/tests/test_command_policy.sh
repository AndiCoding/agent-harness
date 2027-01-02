#!/usr/bin/env bash
# command-policy.sh: allow / deny / ask / warn per command.
. "$(dirname "$0")/lib.sh"; mkrepo
git add -A >/dev/null; git commit -q -m "chore: init"
export HOME="$T/home"; mkdir -p "$HOME/.claude" .claude   # the user's own sandbox settings must not change the results
d() { decision "$(hook command-policy.sh "$(bashcall "$1")")"; }
check "read-only git"        "allow"     "$(d 'git status')"
check "pipe of allowed"      "allow"     "$(d 'git log --oneline | head -5')"
check "env prefix"           "allow"     "$(d 'LC_ALL=C git diff')"
check "quoted pipe"          "allow"     "$(d 'grep "a|b" file')"
check "harness script"       "allow"     "$(d '.agents/bin/check harness')"
check "harness via env path" "allow"     "$(d '"$CLAUDE_PROJECT_DIR"/.agents/bin/help')"
check "gh api read"          "allow"     "$(d 'gh api repos/o/r/pulls')"
check "covered gradle"       "deny" "$(d './gradlew test')"
check "covered after cd"     "deny" "$(d 'cd app && xcodebuild test')"
check "force push"           "ask"  "$(d 'git push --force origin feat/x')"
check "push to main"         "ask"  "$(d 'git push origin main')"
check "reset hard"           "ask"  "$(d 'git reset --hard HEAD~1')"
check "rm outside repo"      "ask"  "$(d 'rm -rf ~/tmp')"
check "ad hoc"               "ask"  "$(d 'curl https://example.com')"
check "substitution"         "ask"  "$(d 'echo $(whoami)')"
check "gh api write"         "ask"  "$(d 'gh api repos/o/r/issues -X POST -f title=x')"
check "infra warns"          "warn" "$(d 'terraform plan')"
check "branch push ok"       "allow"     "$(d 'git push -u origin feat/ABC-1-x')"
# git -C <path> and --no-pager are read like plain git; writes and destructive forms still ask.
check "git -C status"        "allow" "$(d 'git -C .claude/worktrees/feat-x status -sb')"
check "git -C quoted path"   "allow" "$(d 'git -C "my dir" log --oneline -5')"
check "git --no-pager -C"    "allow" "$(d 'git --no-pager -C sub diff --stat')"
check "git -C compound read" "allow" "$(d 'git -C .claude/worktrees/feat-AND-37-sign-in status -sb; wc -l .agents/work/AND-37.md; tail -n +30 .agents/work/AND-37.md')"
check "git read subcommands" "allow" "$(d 'git describe --tags && git rev-list --count HEAD && git merge-base HEAD main && git cat-file -t HEAD && git shortlog -sn && git stash list && git tag --list && git config --get user.name && git reflog -5')"
check "git -C force push"    "ask"   "$(d 'git -C sub push --force origin feat/x')"
check "git -C push to main"  "ask"   "$(d 'git -C sub push origin main')"
check "git -C reset hard"    "ask"   "$(d 'git -C sub reset --hard HEAD~1')"
check "git -C branch -D"     "ask"   "$(d 'git -C sub branch -D feat/x')"
check "git -C clean -f"      "ask"   "$(d 'git -C sub clean -fd')"
check "git -c option asks"   "ask"   "$(d 'git -c core.pager=evil log')"
check "git reflog delete"    "ask"   "$(d 'git reflog delete HEAD@{1}')"
check "git config write"     "ask"   "$(d 'git config user.name x')"
check "git tag create"       "ask"   "$(d 'git tag -d v1')"
# Unattended (policy.mode or HARNESS_MODE): the owner's decisions ask, what cannot be undone is denied, the rest is left to Claude Code.
u() { HARNESS_MODE=unattended d "$1"; }
for c in 'git push origin main' 'git push --force origin feat/x' 'git push origin :x' '.agents/bin/git-task merge' '.agents/bin/harness-install /tmp/x' '.agents/bin/install-statusline --apply' '.agents/bin/eval' \
         '.agents/bin/work-gc --apply' 'bash .agents/bin/work-gc --apply' '.agents/bin/work-gc  "--apply"' \
         'gh api repos/o/r/issues -X POST -f title=x' 'gh api -XPUT repos/o/r/pulls/1/merge' 'terraform apply' 'kubectl delete pod x'; do
  bg "unattended asks: $c" "ask" u "$c"
done; settle
for c in 'git reset --hard HEAD~1' 'git clean -fd' 'git checkout -- f' 'git checkout .' 'git restore f' 'git stash drop' 'git stash clear' 'git branch -D x' 'git switch --discard-changes main' 'git worktree remove ../w' \
         'git reflog expire --all' 'rm -rf ~/tmp' 'sudo ls' 'cat a > ~/x' 'cat a > /etc/hosts' 'git status && git reset --hard'; do
  bg "unattended denies: $c" "deny" u "$c"
done; settle
for c in 'curl https://example.com' 'python3 x.py' 'npm test' 'echo $(whoami)' 'rm file' 'FOO=1 git diff' 'git stash pop' 'git stash apply' 'git rebase -x x main' 'git pull -f' 'sort -o f a' 'find . -delete' 'zzztool --x'; do
  bg "unattended leaves to Claude Code: $c" "" u "$c"
done; settle
for c in '.agents/bin/git-task pr "feat: x"' '.agents/bin/git-task finish' '.agents/bin/work-gc' '.agents/bin/detect --apply' 'git status' 'git push -u origin feat/ABC-1-x' '.agents/bin/check harness'; do
  bg "unattended runs: $c" "allow" u "$c"
done; settle
# work-gc --apply asks however it is called; the dry run stays free
for c in '.agents/bin/work-gc &>/dev/null --apply' '.agents/bin/work-gc >| x --apply' 'cd .agents/bin && ./work-gc --apply' '../.agents/bin/work-gc --apply' '$PWD/.agents/bin/work-gc --apply' 'bash .agents/bin/work-gc --apply' \
         'cd .agents/bin; bash work-gc "--apply"' "bash -c '.agents/bin/work-gc --apply'" "$(printf '.agents/bin/work-gc \\\n  --apply')"; do
  bg "unattended asks: $c" "ask" u "$c"; bg "attended asks: $c" "ask" d "$c"
done; settle
for c in '.agents/bin/work-gc' 'bash .agents/bin/work-gc 2>&1' '.agents/bin/work-gc && .agents/bin/detect --apply'; do
  bg "dry run stays free: $c" "allow" u "$c"
done; settle
check "unattended keeps covered deny" "deny" "$(u './gradlew test')"
check "unattended deny beats ask"    "deny" "$(u 'git push origin main && git reset --hard')"
um() { HARNESS_MODE=unattended m_ "$1"; }
m_() { printf '%s' "$(hook command-policy.sh "$(bashcall "$1")")" | jq -r '.hookSpecificOutput.permissionDecisionReason // empty, .systemMessage // empty' 2>/dev/null; }
contains "unattended deny tells the agent" "Unattended mode: blocked because it throws away local changes" "$(um 'git reset --hard')"
contains "unattended deny tells the user"  "Blocked a command in unattended mode" "$(um 'git reset --hard')"
contains "unattended deny is logged" "command-policy	deny-unattended" "$(cat .agents/work/harness-events.log)"
printf '#!/bin/sh\n' > .agents/bin/fresh-u; chmod +x .agents/bin/fresh-u
check "unattended: uncommitted script left to Claude Code" "" "$(u .agents/bin/fresh-u)"
check "attended: uncommitted script asks" "ask" "$(d .agents/bin/fresh-u)"
rm .agents/bin/fresh-u
jq '.policy.mode = "unattended"' .agents/harness.json > x && mv x .agents/harness.json
check "policy.mode unattended: deny"   "deny" "$(d 'git reset --hard HEAD~1')"
check "policy.mode unattended: silent" ""     "$(d 'curl https://example.com')"
check "HARNESS_MODE=attended wins"     "ask"  "$(HARNESS_MODE=attended d 'git reset --hard HEAD~1')"
jq '.policy.unattendedAsk = ["git-task merge","git-task pr"]' .agents/harness.json > x && mv x .agents/harness.json
check "unattendedAsk adds a script"    "ask"   "$(d '.agents/bin/git-task pr "feat: x"')"
check "unattendedAsk drops a script"   "allow" "$(d '.agents/bin/eval')"
check "work-gc --apply asks whatever unattendedAsk says" "ask" "$(d '.agents/bin/work-gc --apply')"
jq 'del(.policy.mode) | del(.policy.unattendedAsk)' .agents/harness.json > x && mv x .agents/harness.json
check "no mode set: unattended"        "deny" "$(d 'git reset --hard HEAD~1')"
check "template default is unattended" "unattended" "$(jq -r .policy.mode "$SRC/.agents/harness.json")"
jq '.policy.mode = "atended"' .agents/harness.json > x && mv x .agents/harness.json
check "a typo in the mode asks"        "ask"  "$(d 'git reset --hard HEAD~1')"
jq '.policy.mode = "attended"' .agents/harness.json > x && mv x .agents/harness.json
check "attended again: reset asks"     "ask"  "$(d 'git reset --hard HEAD~1')"
check "attended again: infra warns"    "warn" "$(d 'terraform plan')"
# Skipping the git hooks is denied in every mode; publishing a release asks in every mode.
for c in 'git commit --no-verify -m x' 'git commit -n -m x' 'git commit -anm x' 'git push --no-verify origin feat/x' 'git -c core.hooksPath=/dev/null commit -m x' 'git config core.hooksPath /tmp/h' 'git config --unset core.hooksPath'; do
  bg "skip hooks denied: $c" "deny" d "$c"
  bg "skip hooks denied unattended: $c" "deny" u "$c"
done; settle
for c in 'git commit -m "fix: say why -n and --no-verify are blocked"' 'git push -n origin feat/x' 'git config --get core.hooksPath' 'git log -n 5'; do
  bg "not a hook skip: $c" "allow" d "$c"
done; settle
check "setup value is not a skip" "ask" "$(d 'git config core.hooksPath .agents/githooks')"
contains "skip hooks wording" "it skips the git hooks (--no-verify)" "$(m_ 'git commit --no-verify -m x')"
for c in 'git push --tags' 'git push origin v1.2.3' 'git push origin refs/tags/v1' 'git push --follow-tags origin feat/x' 'gh release create v1.2.3' 'gh release delete v1' 'npm publish' 'cargo publish' 'gem push x.gem'; do
  bg "release asks: $c" "ask" d "$c"
  bg "release asks unattended: $c" "ask" u "$c"
done; settle
check "gh release view is not a release" "ask" "$(d 'gh release view v1')"
check "gh release view unattended: left to Claude Code" "" "$(u 'gh release view v1')"
check "branch named like a version is fine" "allow" "$(d 'git push -u origin feat/v2-api')"
# adhoc "sandbox" (default): asks, unless the Bash sandbox is on with auto-allow; deleting and remote writes always ask.
check "sandbox off: ad hoc asks"       "ask" "$(d 'curl https://example.com')"
echo '{"sandbox":{"enabled":true,"autoAllowBashIfSandboxed":true}}' > "$HOME/.claude/settings.json"
check "sandbox auto-allow: silent"     ""    "$(d 'curl https://example.com')"
check "sandbox: rm still asks"         "ask" "$(d 'rm notes.txt')"
check "sandbox: remote write asks"     "ask" "$(d 'gh api repos/o/r/issues -X POST -f title=x')"
check "sandbox: force push still asks" "ask" "$(d 'git push --force origin feat/ABC-1-x')"
check "sandbox: allow list unchanged"  "allow" "$(d 'git status')"
echo '{"sandbox":{"enabled":false}}' > .claude/settings.local.json
check "project turns sandbox off: asks" "ask" "$(d 'curl https://example.com')"
rm .claude/settings.local.json "$HOME/.claude/settings.json"
jq '.policy.adhoc = "deny"' .agents/harness.json > x && mv x .agents/harness.json
check "adhoc deny mode"      "deny" "$(d 'curl https://example.com')"
check "no input fails open"  ""     "$(hook command-policy.sh 'not json')"
# description and size rules (lead and subagents)
w() { decision "$(hook command-policy.sh "$(jq -nc --arg c "$1" --arg d "$2" --arg a "$3" '{tool_name:"Bash",agent_id:$a,tool_input:({command:$c}+(if $d=="-" then {} else {description:$d} end))}')")"; }
G="Show the git state to check the branch"
check "lead no description"  "deny" "$(w 'git status' - '')"
check "lead short description" "deny" "$(w 'git status' 'Show status' '')"
check "subagent no description" "deny" "$(w 'git status' - a1)"
check "subagent good description" "allow" "$(w 'git status' "$G" a1)"
check "lead good description" "allow" "$(w 'git status' "$G" '')"
long=$(printf 'echo %s\n' 1 2 3 4 5 6 7 8 9 10 11)
wide="git log $(head -c 700 /dev/zero | tr '\0' a)"
# A long command gets one line for the user and the agent, in the same JSON object as the decision that follows.
o() { hook command-policy.sh "$(jq -nc --arg c "$1" --arg d "${2-$G}" '{tool_name:"Bash",tool_input:{command:$c,description:$d}}')"; }
long_is() { # name decision output: one object, this decision, the line in both places
  check "$1: one object" 1 "$(printf '%s' "$3" | jq -s length 2>&1)"
  check "$1" "$2" "$(decision "$3")"
  for k in .systemMessage .hookSpecificOutput.additionalContext; do contains "$1: $k" "[harness] Long command (" "$(printf '%s' "$3" | jq -r "$k")"; done
}
set_cfg() { jq "$1" .agents/harness.json > x && mv x .agents/harness.json; }
cp .agents/harness.json "$T/cfg"; infra="terraform plan
$long"
for v in 'del(.longCommands)' '.longCommands = "warn"'; do set_cfg "$v"
  long_is "long, $v" "allow" "$(o "$long")"
done
long_is "wide" "allow" "$(o "$wide")"
long_is "long that asks" "ask" "$(o "git push origin main
$long")"
long_is "long and infra" "warn" "$(o "$infra")"
contains "the infra line survives" "Infra/deploy command (terraform)" "$(o "$infra" | jq -r .systemMessage)"
contains "for the agent too" "Infra/deploy command (terraform)" "$(o "$infra" | jq -r .hookSpecificOutput.additionalContext)"
out=$(o "$long" "Show it"); check "long without description" "deny" "$(decision "$out")"; check "one object" 1 "$(printf '%s' "$out" | jq -s length)"
contains "says what is missing" "Add a description" "$out"; contains "the user still sees why" "without a clear description" "$(printf '%s' "$out" | jq -r .systemMessage)"
out=$(HARNESS_MODE=unattended o "git reset --hard
$long"); check "long, unattended deny" "deny" "$(decision "$out")"; check "one object, unattended" 1 "$(printf '%s' "$out" | jq -s length)"
long_is "long, left to Claude Code" "warn" "$(HARNESS_MODE=unattended o "zzztool
$long")"
set_cfg '.policy.autoAllow = "off"'; long_is "long, autoAllow off" "warn" "$(o "$long")"; cp "$T/cfg" .agents/harness.json
check "a short command gets no line" "null" "$(o 'git status' | jq -r .systemMessage)"
set_cfg '.longCommands = "deny"'
check "long command denied" "deny" "$(w "$long" "$G" '')"; contains "says why" "Command is too long to review at a glance (11 lines" "$(o "$long")"
check "wide command denied" "deny" "$(w "$wide" "$G" a1)"
check "short command ok" "allow" "$(w 'git status' "$G" '')"
jq '.maxCommandLines = 0 | .maxCommandChars = 0' .agents/harness.json > x && mv x .agents/harness.json
check "limits off" "allow" "$(w "$long" "$G" '')"
check "deny keeps priority" "deny" "$(w './gradlew test' - '')"
# A: harmless commands pass, risky forms ask
jq ".policy.adhoc = \"ask\"" .agents/harness.json > x && mv x .agents/harness.json
for c in 'mkdir -p out' 'printf x' 'test -f a' 'true' 'stat a' 'basename a/b' 'dirname a/b' 'realpath .' 'date' 'du -sh .' 'tree' 'shasum a' 'command -v git' \
         'find . -name "*.kt"' "sed -n '1,5p' f" "sed -E 's/a/b/' f" 'cat a > /tmp/x' 'cat a 2>&1' 'cat a > /dev/null'; do
  bg "allow: $c" "allow" d "$c"
done; settle
for c in 'find . -exec rm {} \;' 'find . -delete' 'find . -fprint o' 'find . -ok ls {} \;' "sed -i 's/a/b/' f" "sed --in-place s/a/b/ f" "sed -n 'w out' f" "sed 's/a/b/w out' f" "sed 's/a/b/e' f" 'sed -f s.sed f' \
         'rm file' 'python3 x.py' 'node x.js' 'awk 1 f' 'xargs ls' 'tee f' 'env ls' 'curl https://x' \
         'cat a > /etc/hosts' 'cat a > ../x' 'cat a > ~/x' 'echo a >> "$HOME/x"'; do
  bg "ask: $c" "ask" d "$c"
done; settle
check "quoted > ignored" "allow" "$(d 'grep "a>b" f')"
# destructive git asks; plain forms run
for c in 'git restore f' 'git restore --worktree f' 'git restore --staged --worktree f' 'git checkout -- f' 'git checkout -f main' 'git checkout HEAD f' 'git checkout .' 'git switch --discard-changes main' 'git switch -f main' \
         'git stash drop' 'git stash clear' 'git stash pop' 'git stash apply' 'git branch -D x' 'git push --delete origin x' 'git push origin :x' 'git worktree remove ../w'; do
  bg "git asks: $c" "ask" d "$c"
done; settle
for c in 'git restore --staged f' 'git checkout main' 'git checkout feat/x' 'git checkout -b feat/y' 'git checkout -b feat/y main' 'git switch main' 'git switch -c feat/z' 'git stash' 'git branch -d x' 'git branch feat/q' 'git commit -m x' 'git push -u origin feat/ABC-1-x' 'git worktree list'; do
  bg "git runs: $c" "allow" d "$c"
done; settle
for c in '.agents/bin/git-task pr "feat: x"' '.agents/bin/work-gc --apply' '.agents/bin/install-statusline --apply' '.agents/bin/harness-install /tmp/x' '.agents/bin/detect --apply'; do
  bg "script asks: $c" "ask" d "$c"
done; settle
check "script safe form runs" "allow" "$(d '.agents/bin/work-gc')"
# wording the owner reads
m() { printf '%s' "$(hook command-policy.sh "$(bashcall "$1")")" | jq -r '.hookSpecificOutput.permissionDecisionReason // empty, .systemMessage // empty' 2>/dev/null; }
contains "known risky" "Asks because \`rm\` deletes files, which cannot be undone." "$(m 'rm a.txt')"
contains "sed points to Edit" "use the Edit tool instead" "$(m "sed -i 's/a/b/' docs/x.md")"
contains "unknown" "Asks because \`zzztool\` is not on the list of harmless commands." "$(m 'zzztool --x')"
contains "several parts" "\`python3\` can run any code" "$(m 'rm a && python3 x.py')"
contains "deny user text" "Blocked \`./gradlew test\` because a harness script already does this" "$(m './gradlew test')"
printf '#!/bin/sh\n' > .agents/bin/fresh-script; chmod +x .agents/bin/fresh-script
contains "new script" "is a new script that is not committed yet. Open it to see what it does." "$(m .agents/bin/fresh-script)"
contains "force push" "git push that rewrites or deletes remote branches can discard work" "$(m 'git push --force origin x')"
# bypasses found in review: all must ask
for c in 'git push origin +main' 'git push origin fix/x:main' 'git push origin HEAD:refs/heads/main' 'git push --mirror' 'git push --all' 'git push --prune' 'git push -uf origin x' 'git push -ud origin x' \
         'ls & rm a.txt' 'cat <(rm a.txt)' 'cat >(rm a.txt)' 'gh api --method=DELETE repos/o/r' 'gh api graphql -fquery=x' 'gh api -Fa=b x' 'gh api --field=a=b x' 'gh api --input=f x' 'gh api -XPOST x' \
         'sort -o f a' 'sort --output=f a' 'sort -ro f a' 'rg --pre ./x foo' 'git diff --output=f' 'git log --output=f' 'git show --output=f' 'git rebase --exec "x" main' 'git rebase -x x main' \
         'LD_PRELOAD=x ls' 'FOO=1 git diff' 'sudo ls' 'date -s 10:00' 'tree -o f' 'git branch -f x HEAD' 'git fetch origin +a:b' 'git pull -f' 'uniq a b' 'file -C'; do
  bg "ask: $c" "ask" d "$c"
done; settle
for c in 'ls 2>&1' 'ls &>/dev/null' 'ls >&2' 'ls |& cat' 'LC_ALL=C LANG=C ls' 'NO_COLOR=1 ls' 'gh api repos/o/r' 'gh api -X GET repos/o/r' 'sort a' 'sort -r a' 'date +%s' 'git commit --amend -m x' 'git diff --stat' 'git fetch origin' 'git pull' 'uniq a' 'tree -L 2'; do
  bg "runs: $c" "allow" d "$c"
done; settle
# order: a long (longCommands: deny) or undescribed command is denied before it can ask
jq ".maxCommandLines = 10 | .maxCommandChars = 600" .agents/harness.json > x && mv x .agents/harness.json
check "long with risky part denied" "deny" "$(w "rm a
$(printf 'echo %s\n' $(seq 1 15))" "$G" '')"
check "risky without description denied" "deny" "$(w 'rm a.txt' - '')"
# work areas: file work confined to .agents/work/ or .agents/bin/playground/ runs without a prompt
jq '.policy.adhoc = "ask"' .agents/harness.json > x && mv x .agents/harness.json
mkdir -p .agents/work/scratch; printf 'print(1)\n' > .agents/work/scratch/t.py; printf 'curl https://x\n' > .agents/work/scratch/net.sh
for c in 'rm .agents/work/scratch/x' 'rm -rf .agents/work/scratch/old' "sed -i 's/a/b/' .agents/work/scratch/f" 'mv .agents/work/scratch/a .agents/work/scratch/b' \
         'cp README.md .agents/work/scratch/r' 'touch .agents/bin/playground/n.sh' 'python3 .agents/work/scratch/t.py' 'echo x > .agents/work/scratch/o' 'echo x > /tmp/o' \
         "rm $T/repo/.agents/work/scratch/x"; do
  bg "work allow: $c" "allow" d "$c"
done; settle
for c in 'rm src/a' 'rm .agents/work/../src/a' 'mv .agents/work/scratch/a src/a' 'rm .agents/work/scratch/a src/b' 'bash .agents/work/scratch/net.sh' 'rm -rf .agents/work/*' 'git push origin main' 'sudo ls'; do
  bg "work still asks: $c" "ask" d "$c"
done; settle
# .agents/handoffs leads to shared notes and is no work area: deleting or changing files there is never let through
mkdir -p "$T/vault"; ln -s "$T/vault" .agents/handoffs
for c in 'rm .agents/handoffs/ABC-1.md' 'rm -rf .agents/handoffs/old' "rm $T/repo/.agents/handoffs/ABC-1.md" 'mv .agents/handoffs/ABC-1.md .agents/work/scratch/a' \
         'rm .agents/work/scratch/a .agents/handoffs/ABC-1.md' 'find .agents/handoffs/ -name ABC-1.md -delete'; do
  bg "handoffs ask: $c" "ask" d "$c"; bg "handoffs, unattended: no allow: $c" "" u "$c"
done; settle; rm .agents/handoffs
ln -s /etc/hosts .agents/work/scratch/link
for c in "sed -i 's/a/b/w /etc/x' .agents/work/scratch/f" "sed -i 's/a/b/e' .agents/work/scratch/f" "sed -i -f s.sed .agents/work/scratch/f" 'tee .agents/work/scratch/link' 'ln -s /etc .agents/work/scratch/e'; do
  bg "work still asks: $c" "ask" d "$c"
done; settle
check "work allow: BSD sed" "allow" "$(d "sed -i '' 's/a/b/g' .agents/work/scratch/f")"
check "redirect into repo no allow" "" "$(d 'echo x > src.txt')"
jq '.policy.autoAllow = "off"' .agents/harness.json > x && mv x .agents/harness.json
check "autoAllow off is silent" "" "$(d 'git status')"
check "autoAllow off keeps asks" "ask" "$(d 'git push origin main')"
done_
