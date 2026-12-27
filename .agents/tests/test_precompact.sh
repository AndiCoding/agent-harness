#!/usr/bin/env bash
# precompact-state.sh: writes one snapshot block, replaced (not appended) on each run.
. "$(dirname "$0")/lib.sh"; mkrepo
git commit -q --allow-empty -m "chore: init"
git switch -q -c fix/ABC-7-bug
printf '# ABC-7\n\n## Status\nworking\n' > .agents/work/ABC-7.md
hook precompact-state.sh '{}' >/dev/null; hook precompact-state.sh '{}' >/dev/null
check "one snapshot" "1" "$(grep -c '^## Snapshot before compaction' .agents/work/ABC-7.md)"
contains "keeps status" "working" "$(cat .agents/work/ABC-7.md)"
contains "branch" "fix/ABC-7-bug" "$(cat .agents/work/ABC-7.md)"
rm .agents/work/ABC-7.md; hook precompact-state.sh '{}' >/dev/null
contains "a new file has the dead ends section" "## Dead ends" "$(cat .agents/work/ABC-7.md)"
done_
