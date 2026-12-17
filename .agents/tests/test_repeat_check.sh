#!/usr/bin/env bash
# repeat-check.sh + bin/repeats: a command shape run 3 times triggers one suggestion; harness scripts never count.
. "$(dirname "$0")/lib.sh"; mkrepo
r() { hook repeat-check.sh "$(bashcall "$1")"; }
check "1st" "" "$(r 'adb -s emulator-5554 logcat -d "tag:1"')"
check "2nd" "" "$(r 'adb -s emulator-5556 logcat -d "tag:2"')"
contains "3rd suggests" "run 3 times" "$(r 'adb -s emulator-5554 logcat -d "tag:3"')"
check "4th silent" "" "$(r 'adb -s emulator-5554 logcat -d "tag:4"')"
for i in 1 2 3; do r '.agents/bin/check harness' >/dev/null; r 'ls -la' >/dev/null; done
out=$(.agents/bin/repeats)
contains "listed" "4 adb -s emulator-N logcat -d S" "$out"
contains "one candidate" "STATUS: CANDIDATES 1" "$out"
done_
