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
# .agents/handoffs, a link to shared notes, is used when it is there
work=$(cat .agents/work/ABC-7.md); mkdir "$T/vault"; ln -s "$T/vault" .agents/handoffs
printf '# ABC-7\n\n## Status\nin the vault\n' > "$T/vault/ABC-7.md"
hook precompact-state.sh '{}' >/dev/null; hook precompact-state.sh '{}' >/dev/null
check "handoffs: one snapshot" "1" "$(grep -c '^## Snapshot before compaction' "$T/vault/ABC-7.md")"
contains "handoffs: keeps status" "in the vault" "$(cat "$T/vault/ABC-7.md")"
check "handoffs: no other file left" "ABC-7.md" "$(ls -A "$T/vault")"
check "handoffs: work untouched" "$work" "$(cat .agents/work/ABC-7.md)"
# a dangling link is said; nothing is written anywhere
rm .agents/handoffs; ln -s "$T/gone" .agents/handoffs
contains "dangling said" "$T/gone, which is not there" "$(hook precompact-state.sh '{}' | jq -r .systemMessage)"
check "dangling: nothing created" "yes no" "$([ -L .agents/handoffs ] && echo yes) $([ -e "$T/gone" ] && echo yes || echo no)"
check "dangling: work untouched" "$work" "$(cat .agents/work/ABC-7.md)"
done_
