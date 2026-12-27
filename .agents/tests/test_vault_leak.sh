#!/usr/bin/env bash
# githooks/vault-leak.sh: in a public repo with an Obsidian board, vault paths and note text stay out of commits,
# branch names and pull request text.
. "$(dirname "$0")/lib.sh"; mkrepo
unset GIT_EDITOR
export HOME="$T/home"; mkdir -p "$HOME/.claude" "$T/bin"
printf '#!/bin/sh\nexit 0\n' > "$T/bin/gitleaks"; chmod +x "$T/bin/gitleaks"; export PATH="$T/bin:$PATH"
git config user.email 1+t@users.noreply.github.com
# A fake vault, with spaces and special characters in both the path and the project.
export HARNESS_VAULT="$HOME/My Vault (x+y)"
P="My App [v2.0]"
NOTES="$HARNESS_VAULT/AI/Projects/$P/Tasks"
mkdir -p "$NOTES" "$HARNESS_VAULT/AI/Projects/Other"
SECRET='Customers on the old plan keep losing their invoices after every renewal'
LISTED='The second retry queue silently drops anything older than three whole days'
SHARED='Install the tool with the setup script and then run every check once'
FRONT='this frontmatter value is long enough to be taken for a sentence here'
OTHER='Another project keeps its own private remarks about pricing in here'
printf -- '---\nsummary: %s\n---\n# Fix invoices\n\n%s.\n- [ ] **%s**\n%s\n' "$FRONT" "$SECRET" "$LISTED" "$SHARED" > "$NOTES/invoices.md"
printf '%s\n' "$OTHER" > "$HARNESS_VAULT/AI/Projects/Other/n.md"
# Stand-in for bin/board where.
cat > .agents/bin/board <<'EOF'
#!/usr/bin/env bash
[ -d "$HARNESS_VAULT" ] || { echo "STATUS: NO_VAULT $HARNESS_VAULT"; exit 1; }
printf '%s\n%s\nSTATUS: OK\n' "$HARNESS_VAULT" "$HARNESS_VAULT/AI/Projects/$(sed -n 's/^project: //p' .agents/board.md)"
EOF
chmod +x .agents/bin/board
board() { printf '# Board\n\nprovider: %s\nproject: %s\n\nNotes live under AI/Projects/<project>/ and link as [[AI/...]].\n' "$1" "$P" > .agents/board.md; }
public() { jq ".publicRepo.enabled = $1" .agents/harness.json > "$T/h" && cp "$T/h" .agents/harness.json; }
board obsidian; public true
printf '%s\n' "$SHARED" > README.md
rm -f .agents/tests/test_vault_leak.sh # its own note texts must not count as tracked
git add -A >/dev/null; git commit -q -m "chore: init"

# The helper on its own.
h() { # where text -> exit code
  printf '%s\t%s\n' "$1" "$2" | "$BASH" -c '. .agents/githooks/vault-leak.sh; vault_leak "$PWD" t HEAD' >/dev/null 2>&1; echo $?
}
check "clean text"          0 "$(h x 'a harmless line about the build')"
check "note sentence"       1 "$(h x "$SECRET")"
check "list marker, bold"   1 "$(h x "* $LISTED")"
check "in a comment"        1 "$(h x "# $SECRET, always")"
check "upper case"          1 "$(h x "$(printf '%s' "$SECRET" | tr '[:lower:]' '[:upper:]')")"
check "wrapped"             1 "$(printf 'x\tCustomers on the old plan keep losing\nx\ttheir invoices after every renewal\n' | "$BASH" -c '. .agents/githooks/vault-leak.sh; vault_leak "$PWD" t HEAD' >/dev/null 2>&1; echo $?)"
check "short title"         0 "$(h x 'Fix invoices')"
check "tracked README text" 0 "$(h x "$SHARED")"
check "frontmatter value"   0 "$(h x "$FRONT")"
check "other project"       0 "$(h x "$OTHER")"
check "vault path"          1 "$(h x "see $HARNESS_VAULT/x")"
check "tilde form"          1 "$(h x 'see ~/My Vault (x+y)/x')"
check "\$HOME form"         1 "$(h x 'cd "$HOME/My Vault (x+y)"')"
check "escaped spaces"      1 "$(h x 'cd ~/My\ Vault\ (x+y)/x')"
check "longer folder name"  0 "$(h x 'see ~/My Vault (x+y)-old/x')"
check "vault reference"     1 "$(h x "in AI/Projects/$P/Tasks")"
check "other word before"   0 "$(h x "in OpenAI/Projects/$P/Tasks")"
check "wikilink"            1 "$(h x 'see [[AI''/Projects/thing]]')" # split so this file does not trip the check itself
check "generic placeholder" 0 "$(h x 'see [[AI/...]] and AI/Projects/<project>/')"
check "branch with a path"  1 "$(h 'branch name' "feat/AI/Projects/$P/x")"
check "branch with a slug"  1 "$(h 'branch name' 'fix/customers-on-the-old-plan-keep-losing-their-invoices-after-every-renewal')"
check "plain branch"        0 "$(h 'branch name' 'feat/obsidian-board')"
ln -s "$HARNESS_VAULT" "$T/link"
check "symlinked vault, real path" 1 "$(HARNESS_VAULT="$T/link" h x "see $(cd "$T/link" && pwd -P)/x")"
msg=$(printf 'x.md:3\t%s\n' "$SECRET" | "$BASH" -c '. .agents/githooks/vault-leak.sh; vault_leak "$PWD" t HEAD' 2>&1)
contains "names the note and place" 'note "invoices.md" in x.md:3' "$msg"
case "$msg" in *losing*|*"My Vault"*) check "message repeats nothing private" no yes ;; esac
check "vault missing, text" 0 "$(HARNESS_VAULT="$HOME/gone" h x "$SECRET")"
check "vault missing, path" 1 "$(HARNESS_VAULT="$HOME/gone" h x 'see ~/gone/x')"
contains "vault missing warns" "contents were not checked" "$(printf 'x\ty\n' | HARNESS_VAULT="$HOME/gone" "$BASH" -c '. .agents/githooks/vault-leak.sh; vault_leak "$PWD" t HEAD' 2>&1)"

# Each channel.
pc() { "$BASH" .agents/githooks/pre-commit >/dev/null 2>&1; echo $?; }
cm() { printf '%s\n' "$1" > "$T/msg"; "$BASH" .agents/githooks/commit-msg "$T/msg" >/dev/null 2>&1; echo $?; }
pp() { printf 'refs/heads/x abc123 refs/heads/%s def\n' "$1" | HARNESS_SKIP_PREPUSH_CHECKS=1 "$BASH" .agents/githooks/pre-push >/dev/null 2>&1; echo $?; }
g() { .agents/bin/git-task "$@" 2>/dev/null | tail -n 1 | cut -d' ' -f2; }
p() { decision "$(hook command-policy.sh "$(bashcall "$1")")"; }
diffed() { printf '%s\n' "$1" > f.txt; git add f.txt; pc; git rm -q --cached f.txt; rm f.txt; }
slugged=fix/customers-on-the-old-plan-keep-losing-their-invoices-after-every-renewal
printf '%s\n' "$SECRET" > "$T/body"
channels() { # expected-for-hooks expected-start expected-decision label expected-pr
  check "$4: diff"            "$1" "$(diffed "$SECRET")"
  check "$4: commit message"  "$1" "$(cm "fix: $LISTED")"
  check "$4: pushed branch"   "$1" "$(pp "$slugged")"
  check "$4: branch at start" "$2" "$(g start "$slugged")"
  git worktree list --porcelain | sed -n 's/^worktree //p' | sed 1d | while read -r w; do git worktree remove --force "$w"; done
  git branch -D "$slugged" >/dev/null 2>&1
  git checkout -q -B feat/x
  check "$4: PR title"        "$5" "$(g pr "fix: $LISTED")"
  check "$4: PR body file"    "$5" "$(g pr 'fix: x' "$T/body")"
  git checkout -q main
  check "$4: gh --body"       "$3" "$(p "gh pr edit 1 --body \"$SECRET\"")"
  check "$4: gh --body-file"  "$3" "$(p "gh pr edit 1 --body-file $T/body")"
  check "$4: gh heredoc"      "$3" "$(p "$(printf 'gh pr edit 1 --body-file - <<EOF\n%s\nEOF' "$SECRET")")"
  check "$4: gh api field"    "$3" "$(p "gh api repos/o/r/pulls/1 -X PATCH -F body=@$T/body")"
}
channels 1 VAULT_LEAK deny on VAULT_LEAK
contains "git-task says why" 'note "invoices.md"' "$(git checkout -q -B feat/x; .agents/bin/git-task pr 'fix: x' "$T/body" 2>&1; git checkout -q main)"
check "gh body file unreadable" deny "$(p 'gh pr edit 1 --body-file "$F"')"
check "gh pr view is left alone" allow "$(p 'gh pr view 1')"
cp "$T/body" "$T/my body"
check "gh api field, quoted path" deny "$(p "gh api repos/o/r/pulls/1 -X PATCH -F body=@\"$T/my body\"")"
check "gh api field, quoted pair" deny "$(p "gh api repos/o/r/pulls/1 -X PATCH -F \"body=@$T/my body\"")"
check "gh api field, unreadable" deny "$(p 'gh api repos/o/r/pulls/1 -X PATCH -F body=@$F')"
# Vault missing: a clean gh command is not denied; the usual decision stands (the prompt replaces the warning).
check "gh, vault missing, not denied" ask "$(HARNESS_VAULT="$HOME/gone" p 'gh pr comment 1 --body "looks good"')"
# A body that is not a regular file is left for gh to read.
git checkout -q -B feat/x
check "PR body on stdin is not consumed" NO_REMOTE "$(printf 'x\n' | g pr 'fix: x' -)"
git checkout -q main

# An ignored link into the vault (.agents/handoffs) does not get in the way, and can never be committed.
mkdir -p "$HARNESS_VAULT/AI/Projects/$P/Handoffs"
printf '%s\n' "$SECRET" > "$HARNESS_VAULT/AI/Projects/$P/Handoffs/h.md"
ln -s "$HARNESS_VAULT/AI/Projects/$P/Handoffs" .agents/handoffs
printf '.agents/handoffs\n' >> .gitignore; git add .gitignore
printf 'a harmless line about the build\n' > f.txt; git add f.txt
check "link: clean commit, silent" "0:" "$(o=$("$BASH" .agents/githooks/pre-commit 2>&1); r=$?; printf '%s:%s' $r "$(printf '%s' "$o" | grep -i -E 'vault|handoffs')")"
git checkout -q -B feat/x
git commit -qm "chore: ignore the link"
out=$(.agents/bin/git-task pr 'fix: x' 2>&1)
contains "link: clean PR text and branch" "STATUS: NO_REMOTE" "$out"
case "$out" in *[Vv]ault*|*VAULT*|*handoffs*) check "link: PR without warning" none "$out" ;; esac
check "link: clean branch name" OK_CREATED "$(g start fix/clean-name)"
git worktree remove --force "$(git worktree list --porcelain | sed -n 's/^worktree //p' | sed -n 2p)"; git branch -D fix/clean-name >/dev/null
git checkout -q main
printf '%s\n' "$SECRET" > f.txt; git add f.txt
check "link: vault text still refused" 1 "$(pc)"
git rm -q --cached f.txt; rm f.txt
# With the link in place the generic path .agents/handoffs is no vault path, in any channel.
G='Handoffs are read from .agents/handoffs when that folder exists'
printf '%s\n' "$G" > "$T/generic"
check "link: generic path, diff" 0 "$(diffed "$G")"
check "link: generic path, commit message" 0 "$(cm 'docs: say when .agents/handoffs is used')"
check "link: generic path, pushed branch" 0 "$(pp docs/agents-handoffs)"
git checkout -q -B feat/x
check "link: generic path, PR title and body" NO_REMOTE "$(g pr 'docs: use .agents/handoffs' "$T/generic")"
git checkout -q main
check "link: generic path, gh" ask "$(p "gh pr edit 1 --body \"$G\"")"
# What the linked notes say, and where they really are, is still caught.
HANDED='The payment export has to be rebuilt by hand before anyone ships the next release'
printf '%s\n' "$HANDED" >> "$HARNESS_VAULT/AI/Projects/$P/Handoffs/h.md"
printf '%s\n' "$HANDED" > "$T/handed"
printf '%s\n' "$HARNESS_VAULT/AI/Projects/$P/Handoffs/h.md" > "$T/target"
check "link: handoff text, diff" 1 "$(diffed "$HANDED")"
check "link: handoff text, commit message" 1 "$(cm "fix: $HANDED")"
check "link: handoff text, pushed branch" 1 "$(pp fix/the-payment-export-has-to-be-rebuilt-by-hand-before-anyone-ships-the-next-release)"
check "link: target path, commit message" 1 "$(cm "docs: see $(cat "$T/target")")"
git checkout -q -B feat/x
check "link: handoff text, PR body" VAULT_LEAK "$(g pr 'fix: x' "$T/handed")"
check "link: target path, PR body" VAULT_LEAK "$(g pr 'fix: x' "$T/target")"
git checkout -q main
check "link: handoff text, gh" deny "$(p "gh pr edit 1 --body-file $T/handed")"
check "link: target path, gh" deny "$(p "gh pr edit 1 --body-file $T/target")"
git add -f .agents/handoffs
out=$("$BASH" .agents/githooks/pre-commit 2>&1); check "link: force-added is refused" 1 $?
contains "link: refused as a vault path" "path into the private Obsidian vault" "$out"
git rm -q --cached .agents/handoffs; rm .agents/handoffs
git checkout -q main

# Off: other providers and private repositories behave as before (attended mode asks for gh pr edit).
for off in none linear private; do
  if [ $off = private ]; then board obsidian; public false; else board $off; public true; fi
  git commit -qam "chore: $off"
  channels 0 OK_CREATED ask "$off" NO_REMOTE
done 2>/dev/null
done_
