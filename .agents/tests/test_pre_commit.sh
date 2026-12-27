#!/usr/bin/env bash
# githooks/pre-commit: AGENTS.md budget, shell syntax, JSON validity, files hidden in .git/info/exclude,
# and the public repo checks (harness.json publicRepo).
. "$(dirname "$0")/lib.sh"; mkrepo
pc() { "$BASH" .agents/githooks/pre-commit >/dev/null 2>&1; echo $?; } # "$BASH": /bin/bash runs test the hook with 3.2
git add AGENTS.md; check "clean" 0 "$(pc)"
seq 1 200 >> AGENTS.md; git add AGENTS.md; check "AGENTS.md too long" 1 "$(pc)"
git checkout -q -- AGENTS.md 2>/dev/null; cp "$SRC/AGENTS.md" .; git add AGENTS.md
printf '#!/usr/bin/env bash\nif then\n' > bad.sh; git add bad.sh; check "bad shell" 1 "$(pc)"
git rm -q --cached bad.sh; echo '{bad' > x.json; git add x.json; check "bad json" 1 "$(pc)"
git rm -q --cached x.json; check "clean again" 0 "$(pc)"

# Files hidden in .git/info/exclude
save() { git add AGENTS.md && git commit -qm "test: fixture"; }
save
mkdir -p .git/info; printf '%s\n' '/private-notes/' '*.local' >> .git/info/exclude
mkdir private-notes; echo hi > private-notes/a.md; check "hidden file, not staged" 0 "$(pc)"
hidden() { # description file
  git add -f -- "$2"; check "$1" 1 "$(pc)"; git rm -q --cached -- "$2"
}
hidden "hidden file forced in" private-notes/a.md
echo x > "private-notes/my notes.md"; hidden "name with spaces" "private-notes/my notes.md"
echo x > "private-notes/smør.md"; hidden "non-ASCII name" "private-notes/smør.md"
ln -s ../AGENTS.md private-notes/link; hidden "symlink" private-notes/link
git add -f private-notes/a.md
contains "names the file" "private-notes/a.md" "$("$BASH" .agents/githooks/pre-commit 2>&1)"
git rm -q --cached private-notes/a.md

# A file that was tracked before the pattern existed stays usable; deleting it is fine.
echo one > old.local; git add -f old.local; git commit -qm "test: tracked before"
echo two > old.local; git add -u; check "change to a tracked file that matches" 0 "$(pc)"
git rm -q --cached old.local; check "delete a hidden file" 0 "$(pc)"
git reset -q
git mv AGENTS.md moved.local; check "rename into a hidden name" 1 "$(pc)"
git mv moved.local AGENTS.md

# Odd names, a subfolder, a merge, and the same number of git processes for any number of files.
git reset -q
odd=$'private-notes/two\nlines'; echo x > "$odd"; echo x > "private-notes/sp ø.md"
git add -f -- "$odd"; check "newline in a name" 1 "$(pc)"; git rm -q --cached -- "$odd"
git add -f "private-notes/sp ø.md"; mkdir -p sub
check "run from a subfolder" 1 "$(cd sub && "$BASH" ../.agents/githooks/pre-commit >/dev/null 2>&1; echo $?)"
git reset -q
git checkout -q -b other; echo m > theirs.local; git add -f theirs.local; git commit -qm "test: theirs"
git checkout -q main; git merge -q --no-commit --no-ff other >/dev/null 2>&1
check "a file coming in from a merge" 0 "$(pc)"
git add -f private-notes/a.md; check "a hidden file added during a merge" 1 "$(pc)"
git merge --abort 2>/dev/null; git reset -q; rm -f theirs.local
mkdir many "$T/count"; i=0; while [ $i -lt 30 ]; do i=$((i + 1)); echo $i > "many/$i"; done; git add many
printf '#!/bin/sh\necho >> "%s/calls"\nexec "%s" "$@"\n' "$T" "$(command -v git)" > "$T/count/git"; chmod +x "$T/count/git"
: > "$T/calls"; PATH=$T/count:$PATH "$BASH" .agents/githooks/pre-commit >/dev/null 2>&1
n=$(wc -l < "$T/calls" | tr -d ' '); check "no git call per added file ($n calls)" yes "$([ "$n" -lt 15 ] && echo yes || echo no)"
git reset -q; rm -rf many sub

# Linked worktree: info/exclude is in the common git dir.
git worktree add -q "$T/wt" -b wt; cp -R .agents "$T/wt/"
cd "$T/wt" || exit 1
echo x > s.local; git add -f s.local; check "linked worktree" 1 "$(pc)"

# Public repo checks: off unless .agents/harness.json switches them on.
cd "$T/repo" || exit 1
git reset -q; rm -f s.local bad.sh x.json; save
cfg() { jq "$1" .agents/harness.json > "$T/h" && cp "$T/h" .agents/harness.json; }
err() { "$BASH" .agents/githooks/pre-commit 2>&1 >/dev/null; }
# A PATH with the tools the hook needs, so that gitleaks and jq can be left out or faked.
mkdir "$T/bin"; for t in bash env git jq head grep sed awk wc tr dirname cat cp rm ln sort comm; do ln -s "$(command -v $t)" "$T/bin/$t"; done
printf '#!/bin/sh\nexit 0\n' > "$T/leaks"; chmod +x "$T/leaks"
FULL_PATH=$PATH; PATH=$T/bin
u=/Users h=/home # split, so this file passes the check itself

# Off (the shipped default, and a harness.json without the key): nothing changes.
[ ! -f "$SRC/bin/agent-harness.js" ] || check "shipped default is off" false "$(PATH=$FULL_PATH jq -r '.publicRepo.enabled' "$SRC/.agents/harness.json")"
printf '%s\n' "see $u/someone/notes" > p.txt; git add p.txt
check "off: personal email and path pass" 0 "$(pc)"
contains "off: missing gitleaks only warns" "secret scan skipped" "$(err)"
PATH=$FULL_PATH cfg 'del(.publicRepo)'; check "no publicRepo key is off" 0 "$(pc)"
git rm -q -f p.txt

cfg '.publicRepo.enabled = true'
git config user.email 1+someone@users.noreply.github.com; git add .agents/harness.json
check "on: missing gitleaks fails" 1 "$(pc)"
contains "says how to get gitleaks" "brew install gitleaks" "$(err)"
ln -s "$T/leaks" "$T/bin/gitleaks"
check "on: no-reply identity passes" 0 "$(pc)"
save

git config user.email someone@example.org
check "personal email" 1 "$(pc)"
out=$(err)
contains "says which and how to fix" "users.noreply.github.com" "$out"
case "$out" in *someone@example.org*) check "address is masked" masked "$out" ;; esac
git config user.email noreply@github.com; check "noreply@github.com" 0 "$(pc)"
git config user.email someone@users.noreply.github.com.example.org; check "look-alike domain" 1 "$(pc)"
git config user.email 1+someone@users.noreply.github.com
check "author only" 1 "$(GIT_AUTHOR_EMAIL=someone@example.org pc)"
contains "names the author" "author" "$(GIT_AUTHOR_EMAIL=someone@example.org err)"
check "committer only" 1 "$(GIT_COMMITTER_EMAIL=someone@example.org pc)"

# Home folder paths in added lines
added() { printf '%s\n' "$1" > "$2"; git add -- "$2"; pc; git rm -q -f -- "$2"; }
check "mac home path" 1 "$(added "see $u/someone/notes" p.txt)"
check "linux home path" 1 "$(added "dir=$h/someone" p.txt)"
check "file URL" 1 "$(added "file://$u/someone/x" p.txt)"
check "added line starting with ++" 1 "$(added "++ $u/someone" p.txt)"
check "marked line" 0 "$(added "$u/someone  # public-ok: example" p.txt)"
check "placeholder" 0 "$(added "$u/<name> and $h/\$USER" p.txt)"
check "URL path" 0 "$(added "https://example.com$h/about" p.txt)"
check "compiler flag" 1 "$(added "cc -I$u/jane/include x.c" p.txt)"
check "linker flag" 1 "$(added "LDFLAGS=\"-L$h/jane/lib\"" p.txt)"
j='\/' # a slash as JSON escapes it
check "JSON-escaped path" 1 "$(added "{\"p\":\"${j}Users${j}jane\"}" p.txt)"
check "JSON-escaped file URL" 1 "$(added "file:$j$j${j}Users${j}jane" p.txt)"
check "JSON-escaped URL path" 0 "$(added "https:$j${j}example.com${j}home${j}page" p.txt)"
check "relative path" 0 "$(added "api/Users/list and api${j}Users${j}list" p.txt)"
check "URL path with a dash" 0 "$(added "https://my-x.example.com$h/page" p.txt)"
printf 'one\n%s\n' "$h/someone" > "my notes ø.txt"; git add .
contains "file name and line" "my notes ø.txt:2" "$(err)"
git rm -q -f "my notes ø.txt"
printf '%s\nkeep\n' "$u/someone" > p.txt; git add p.txt; git commit -qm "test: old path" 2>/dev/null
printf 'keep\nnew\n' > p.txt; git add p.txt; check "removed line" 0 "$(pc)"
printf '%s\nkeep\n' "$u/someone" > p.txt; echo new >> p.txt; git add p.txt; check "context line" 0 "$(pc)"
git mv -f p.txt q.txt; check "rename of an old line" 0 "$(pc)"
git reset -q --hard

# A config that cannot be read must not switch the checks off.
cp .agents/harness.json "$T/good"
echo '{bad' > .agents/harness.json; check "invalid config fails" 1 "$(pc)"
contains "says why" "cannot read .agents/harness.json" "$(err)"
: > .agents/harness.json; check "empty config fails" 1 "$(pc)"
echo '{"publicRepo":{"enabled":"yes"}}' > .agents/harness.json; check "enabled must be true or false" 1 "$(pc)"
cp "$T/good" .agents/harness.json
rm "$T/bin/jq"; check "no jq fails" 1 "$(pc)"
contains "says jq" "jq" "$(err)"
PATH=$FULL_PATH

# Real commits, with the hook installed: --author, --amend and a linked worktree.
mkdir -p "$T/gl"; cp "$T/leaks" "$T/gl/gitleaks"; PATH=$T/gl:$PATH
cp .agents/githooks/pre-commit .git/hooks/
gc() { git commit -q "$@" >/dev/null 2>&1; echo $?; }
echo a > a.txt; git add a.txt
check "--author with a personal email" 1 "$(gc -m "test: a" --author 'x <someone@example.org>')"
check "no-reply commit" 0 "$(gc -m "test: a")"
check "amend" 0 "$(gc --amend -m "test: a2")"
git -c user.email=someone@example.org commit -q --no-verify --amend --reset-author -m "test: a3" # skip-ok: fixture
check "amend keeps a personal author" 1 "$(gc --amend -m "test: a4")"
check "amend --reset-author fixes it" 0 "$(gc --amend --reset-author -m "test: a5")"
git worktree add -q "$T/wt2" -b wt2; cp .agents/harness.json "$T/wt2/.agents/" 2>/dev/null || cp -R .agents "$T/wt2/"
cd "$T/wt2" || exit 1
echo b > b.txt; git add b.txt; check "commit in a worktree" 0 "$(gc -m "test: b")"
echo "$u/someone" > c.txt; git add c.txt; check "worktree commit is checked" 1 "$(gc -m "test: c")"
done_
