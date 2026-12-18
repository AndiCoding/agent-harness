#!/usr/bin/env bash
# repeat-check.sh + bin/repeats: ad hoc commands are counted by kind (program + subcommand); from the 3rd the message demands a draft script.
. "$(dirname "$0")/lib.sh"; mkrepo
r() { hook repeat-check.sh "$(bashcall "$1")"; }
for i in 1 2 3 4; do out=$(r "curl https://x/$i"); done
check "simple repeated: no suggestion" "" "$out"
check "simple repeated: not logged" "no" "$(grep -q curl .agents/work/repeats.log 2>/dev/null && echo yes || echo no)"
check "1st" "" "$(r 'adb -s emulator-5554 logcat -d "tag:1" | grep E | sort | uniq -c')"
check "2nd, other args" "" "$(r 'adb devices && adb kill-server && adb start-server')"
check "2nd adb kind (sub differs)" "" "$(r 'adb install app.apk && adb shell am start x | head')"
check "install 2" "" "$(r 'adb install other.apk && adb shell am start y | head')"
out=$(r 'adb install --token=secret x.apk && adb shell am start y | head'); contains "3rd demands draft" "draft a script in .agents/bin/playground/" "$out"
check "user line" "warn" "$(decision "$out")"
contains "4th still reminds" "run 4 times" "$(r 'adb install z.apk && adb shell am start z | head')"
check "no arguments logged" "no" "$(grep -rq secret .agents/work && echo yes || echo no)"
contains "event logged" "repeat-check	warn	adb install" "$(cat .agents/work/harness-events.log)"
for i in 1 2 3; do r '.agents/bin/check harness' >/dev/null; r 'ls -la' >/dev/null; r 'git status' >/dev/null; done
out=$(.agents/bin/repeats)
contains "listed" "4 adb install" "$out"
contains "one candidate" "STATUS: CANDIDATES 1" "$out"
check "allowed never counted" "no" "$(grep -q 'git' .agents/work/repeats.log && echo yes || echo no)"
check "no agent-facing approve once" "no" "$(grep -q 'approve once' .agents/hooks/command-policy.sh && echo yes || echo no)"
done_
