#!/usr/bin/env bash
# bin/work-gc: dry run lists leftovers, --apply removes them, active issues and board.md stay.
. "$(dirname "$0")/lib.sh"; mkrepo
git commit -q --allow-empty -m "chore: init"; git branch feat/ABC-1-live
touch .agents/work/ABC-1.md .agents/work/ABC-9.md .agents/work/board.md
out=$(.agents/bin/work-gc); contains "dry run" "would remove .agents/work/ABC-9.md" "$out"; contains "dry status" "STATUS: OK_DRY_RUN 1" "$out"
check "still there" "yes" "$([ -f .agents/work/ABC-9.md ] && echo yes)"
.agents/bin/work-gc --apply >/dev/null
check "removed" "no" "$([ -f .agents/work/ABC-9.md ] && echo yes || echo no)"
check "live kept" "yes" "$([ -f .agents/work/ABC-1.md ] && echo yes)"
check "board kept" "yes" "$([ -f .agents/work/board.md ] && echo yes)"
done_
