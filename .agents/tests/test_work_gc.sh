#!/usr/bin/env bash
# bin/work-gc: removes a handoff only when the branch it records is gone; never anything behind a link.
. "$(dirname "$0")/lib.sh"; mkrepo
git commit -q --allow-empty -m "chore: init"; git branch feat/ABC-1-live; git branch feat/no-id
h() { printf '# %s title\nbranch: %s\n## Status\ndone: x\n' "$1" "$2" > ".agents/work/$1.md"; }
has() { [ -e "$1" ] && echo yes || echo no; }
h ABC-1 feat/ABC-1-live
h ABC-9 feat/ABC-9-gone
printf '# old\n- **Branch:** `fix/ABC-7-gone`\n' > .agents/work/ABC-7.md
printf '# ABC-12 no branch line\n## Memories\n- branch: feat/old-spike was dropped\n' > .agents/work/ABC-12.md
h ABC-13 '<type>/<ISSUE>-<slug>'
h ABC-14 n/a
h no-id feat/no-id
h slug feat/slug-gone
printf '# two\nbranch: feat/ABC-9-gone\nbranch: feat/no-id\n' > .agents/work/two.md
touch .agents/work/board.md
mkdir -p .agents/work/scratch/ABC-9 .agents/work/scratch/ABC-12 .agents/work/scratch/ABC-99
out=$(.agents/bin/work-gc)
contains "dry run" "would remove .agents/work/ABC-9.md" "$out"
contains "tolerant parse" "would remove .agents/work/ABC-7.md" "$out"
contains "branch without id" "would remove .agents/work/slug.md" "$out"
contains "scratch follows handoff" "would remove .agents/work/scratch/ABC-9" "$out"
contains "no branch kept" "kept .agents/work/ABC-12.md (no branch recorded)" "$out"
contains "placeholder kept" "kept .agents/work/ABC-13.md (branch line not understood)" "$out"
contains "scratch without handoff kept" "kept .agents/work/scratch/ABC-99 (no handoff" "$out"
contains "dry status" "STATUS: OK_DRY_RUN 4" "$out"
check "still there" "yes" "$(has .agents/work/ABC-9.md)"
contains "apply status" "STATUS: OK_REMOVED 4" "$(.agents/bin/work-gc --apply)"
check "removed" "no no no no" "$(has .agents/work/ABC-9.md) $(has .agents/work/ABC-7.md) $(has .agents/work/slug.md) $(has .agents/work/scratch/ABC-9)"
for k in ABC-1.md ABC-12.md ABC-13.md ABC-14.md no-id.md two.md board.md scratch/ABC-12 scratch/ABC-99; do check "kept $k" "yes" "$(has .agents/work/$k)"; done
contains "nothing left" "STATUS: OK_NOTHING" "$(.agents/bin/work-gc)"
# scratch is a link: never followed
mkdir -p "$T/sc/ABC-20"; touch "$T/sc/ABC-20/n"; h ABC-20 feat/ABC-20-gone
rm -rf .agents/work/scratch; ln -s "$T/sc" .agents/work/scratch
out=$(.agents/bin/work-gc --apply)
contains "scratch link said" "scratch is a link" "$out"
check "linked scratch untouched" "yes yes" "$(has "$T/sc/ABC-20/n") $(has .agents/work/scratch)"
# work is a link to a shared folder: nothing is removed
mv .agents/work "$T/shared"; ln -s "$T/shared" .agents/work; h ABC-21 feat/ABC-21-gone
out=$(.agents/bin/work-gc --apply)
contains "link said" "link to a shared folder" "$out"
check "link status" "STATUS: OK_NOTHING" "$(printf '%s\n' "$out" | tail -n1)"
check "shared untouched" "yes" "$(has "$T/shared/ABC-21.md")"
# .agents/handoffs is never looked at, also when the work folder is a real one
rm .agents/work; mkdir -p .agents/work "$T/vault"; ln -s "$T/vault" .agents/handoffs
h ABC-22 feat/ABC-22-gone; cp .agents/work/ABC-22.md "$T/vault/"; .agents/bin/work-gc --apply >/dev/null
check "handoffs folder untouched" "yes no" "$(has "$T/vault/ABC-22.md") $(has .agents/work/ABC-22.md)"
rm .agents/handoffs
# names with spaces, glob characters or a leading dash: each file is judged by itself
rm -r .agents/work; mkdir -p .agents/work/scratch/ABC-12 ".agents/work/scratch/ABC-12 plan"
h ABC-12 feat/ABC-1-live; h plan feat/ABC-1-live; h ab feat/ABC-1-live
h 'ABC-12 plan' feat/gone-a; h 'a*' feat/gone-b; h '[x]' feat/gone-c; h -n feat/gone-d
out=$(.agents/bin/work-gc)
contains "odd names: count" "STATUS: OK_DRY_RUN 5" "$out"
.agents/bin/work-gc --apply >/dev/null
for k in ABC-12.md plan.md ab.md scratch/ABC-12; do check "odd names: kept $k" "yes" "$(has ".agents/work/$k")"; done
for k in 'ABC-12 plan.md' 'a*.md' '[x].md' -n.md 'scratch/ABC-12 plan'; do check "odd names: removed $k" "no" "$(has ".agents/work/$k")"; done
# a branch line that is not exactly one clean name is never acted on
rm -rf .agents/work; mkdir -p .agents/work
i=0; for v in 'fix/gone.' 'fix/gone, fix/b' 'fix/gone (merged?)' 'fix/gone and more' 'fix/gone;' '`fix/gone`.' 'none' ''; do
  i=$((i + 1)); h "bad$i" "$v"
done
h bold '**feat/gone-e**'; h tick '`feat/gone-f`'; printf '# c\r\n**Branch**: feat/gone-g\r\n' > .agents/work/crlf.md
out=$(.agents/bin/work-gc)
i=0; while [ $i -lt 8 ]; do i=$((i + 1)); contains "unclear line $i" "kept .agents/work/bad$i.md (branch line not understood)" "$out"; done
contains "bold, backticks and CRLF still read" "STATUS: OK_DRY_RUN 3" "$out"
# the branch still exists somewhere: kept
rm .agents/work/*.md
git branch feat/Case-Name; git update-ref refs/remotes/origin/feat/remote-only HEAD
git worktree add -q -b feat/elsewhere "$T/wt" 2>/dev/null
h case feat/case-name; h remote feat/remote-only; h remote2 origin/feat/remote-only; h elsewhere feat/elsewhere; h current main
git switch -q -c feat/here; h here feat/here
git switch -q --orphan feat/unborn; h unborn feat/unborn
check "live branches kept" "STATUS: OK_NOTHING" "$(.agents/bin/work-gc | tail -n1)"
done_
