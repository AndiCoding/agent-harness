#!/usr/bin/env bash
# bin/board-cache: FRESH / STALE / MISSING / TOO_LONG without calling the board.
. "$(dirname "$0")/lib.sh"; mkrepo
s() { .agents/bin/board-cache | tail -n1 | cut -d' ' -f2; }
check "missing" "MISSING" "$(s)"
echo "ABC-1 · x · todo · y" > .agents/work/board.md
check "fresh" "FRESH" "$(s)"
touch -t 202001010000 .agents/work/board.md
check "stale" "STALE" "$(s)"
seq 1 25 > .agents/work/board.md
check "too long" "TOO_LONG" "$(s)"
done_
