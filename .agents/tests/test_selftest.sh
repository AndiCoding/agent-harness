#!/usr/bin/env bash
# bin/selftest: runs tests in parallel, reports in name order, exits 1 with the output of a failing test.
. "$(dirname "$0")/lib.sh"; mkrepo
rm -f .agents/tests/test_*.sh
# a and b each wait for the other, so they only pass when run at the same time
for p in "a b" "b a"; do set -- $p
  printf 'touch "%s/%s"; for i in $(seq 50); do [ -e "%s/%s" ] && exit 0; sleep 0.1; done; exit 1\n' "$T" "$1" "$T" "$2" > ".agents/tests/test_$1.sh"
done
out=$(.agents/bin/selftest); check "parallel exit" 0 "$?"
check "name order" "ok   a ok   b" "$(printf '%s\n' "$out" | grep '^ok' | paste -sd' ' -)"
echo 'echo boom; exit 3' > .agents/tests/test_c.sh
out=$(.agents/bin/selftest); check "failure exit" 1 "$?"
contains "failure output" "     boom" "$out"; contains "failure status" "STATUS: FAILED c" "$out"
contains "filter" "1 passed, 0 failed" "$(.agents/bin/selftest a)"
# too many handoffs: counted in .agents/handoffs when it is there, also through the link
mkdir "$T/vault"; ln -s "$T/vault" .agents/handoffs; for i in 1 2 3 4 5 6 7; do echo x > "$T/vault/A-$i.md"; done
contains "handoffs counted" "warn .agents/handoffs holds 7 handoff files" "$(.agents/bin/selftest a)"
done_
