#!/usr/bin/env bash
# githooks/pre-commit: AGENTS.md budget, shell syntax, JSON validity.
. "$(dirname "$0")/lib.sh"; mkrepo
pc() { .agents/githooks/pre-commit >/dev/null 2>&1; echo $?; }
git add AGENTS.md; check "clean" 0 "$(pc)"
seq 1 200 >> AGENTS.md; git add AGENTS.md; check "AGENTS.md too long" 1 "$(pc)"
git checkout -q -- AGENTS.md 2>/dev/null; cp "$SRC/AGENTS.md" .; git add AGENTS.md
printf '#!/usr/bin/env bash\nif then\n' > bad.sh; git add bad.sh; check "bad shell" 1 "$(pc)"
git rm -q --cached bad.sh; echo '{bad' > x.json; git add x.json; check "bad json" 1 "$(pc)"
done_
