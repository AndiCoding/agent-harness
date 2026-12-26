#!/usr/bin/env bash
# githooks/pre-commit: AGENTS.md budget, shell syntax, JSON validity, files hidden in .git/info/exclude.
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

# Linked worktree: info/exclude is in the common git dir.
git worktree add -q "$T/wt" -b wt; cp -R .agents "$T/wt/"
cd "$T/wt" || exit 1
echo x > s.local; git add -f s.local; check "linked worktree" 1 "$(pc)"
done_
