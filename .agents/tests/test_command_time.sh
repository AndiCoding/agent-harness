#!/usr/bin/env bash
# command-policy.sh on long commands: Claude Code drops a hook that is over its time limit, and the command then runs unchecked.
. "$(dirname "$0")/lib.sh"; mkrepo
git add -A >/dev/null; git commit -q -m "chore: init"
limit=$(jq '[.hooks.PreToolUse[].hooks[] | select(.command | contains("command-policy.sh")) | .timeout] | min' "$SRC/.claude/settings.json" 2>/dev/null)
limit=${limit:-5} # a hidden install has no settings.json here
ms() { jq -n 'now * 1000 | floor'; } # whole seconds would call 4.1 s five
in_time() { # name wanted-decision-pattern command: one object, this decision, within the limit (also until the output is closed)
  local in at took
  in=$(bashcall "$3"); at=$(ms); out=$(hook command-policy.sh "$in"); took=$(($(ms) - at))
  check "$1: in time" yes "$([ "$took" -lt $((limit * 1000)) ] && echo yes || echo "no, $took ms")"
  check "$1: one object" 1 "$(printf '%s' "$out" | jq -s length 2>&1)"
  check "$1" yes "$(decision "$out" | grep -Eqx "$2" && echo yes || decision "$out")"
}
lines() { seq "$1" | sed 's/^/echo line /'; }
prose() { printf "cat > /tmp/note <<'EOF'\n"; seq "$1" | sed "s/\$/ is what the user's note says, with a few words/; s/^/Line /"; printf 'EOF\n'; }

# A busy computer may be too slow even for these, and then refusing is right; letting them through never is.
for n in 60 300; do
  in_time "push to main after $n lines" "ask|deny" "$(lines $n)
git push origin main"
  in_time "push to main after a $n-line text" "ask|deny" "$(prose $n)
git push origin main"
  HARNESS_MODE=unattended; export HARNESS_MODE
  in_time "reset after $n lines, unattended" "deny" "$(lines $n)
git reset --hard"
  unset HARNESS_MODE
done

# What keeps it fast, without a clock: more lines do not start more programs.
mkdir "$T/count"
for t in jq awk sed grep tr cut head tail git wc; do
  printf '#!/bin/sh\necho %s >> "$STARTED"\nexec "%s" "$@"\n' "$t" "$(command -v $t)" > "$T/count/$t"; chmod +x "$T/count/$t"
  STARTED=/dev/null "$T/count/$t" </dev/null >/dev/null 2>&1 # macOS looks at a new program the first time it runs, which is slow
done
started() { # command -> how many programs its check starts
  local in; in=$(bashcall "$1"); STARTED="$T/started"; export STARTED; : > "$STARTED"
  PATH="$T/count:$PATH" hook command-policy.sh "$in" >/dev/null
  grep -c . "$STARTED"
}
no_clock
check "60 lines start no more programs than 12" "$(started "$(lines 12)")" "$(started "$(lines 60)")"
check "nor does a text with quotes" "$(started "$(prose 12)")" "$(started "$(prose 60)")"
git checkout -q .agents/hooks/command-policy.sh # the rest is about the clock again
hook command-policy.sh "$(bashcall "git status")" >/dev/null # a new file: macOS looks at it first, up to seconds on a busy computer

# A check that is not done in time is a refusal, whatever longCommands says. awk here never answers in time.
mkdir "$T/slow"; printf '#!/bin/sh\nexec sleep 20\n' > "$T/slow/awk"; chmod +x "$T/slow/awk"
for v in warn deny; do
  jq --arg v "$v" '.longCommands = $v' .agents/harness.json > x && mv x .agents/harness.json
  for b in /bin/bash "$(command -v bash)"; do [ -x "$b" ] || continue
    mkdir -p "$T/bash"; ln -sf "$b" "$T/bash/bash"; "$T/bash/bash" -c : # macOS looks at a new program first: not the hook's time
    old=$PATH; PATH="$T/slow:$T/bash:$PATH"
    in_time "too slow, longCommands $v, $b" "deny" "$(lines 60)
git push origin main"
    PATH=$old
    contains "says why" "too long to check" "$out"; contains "says how to split it" "Split it into several Bash calls of at most 10 lines" "$out"
    contains "the user sees it" "took too long to check" "$(printf '%s' "$out" | jq -r .systemMessage)"
  done
done
contains "it is logged" "command-policy	deny-slow" "$(cat .agents/work/harness-events.log)"
# So is a check that breaks off.
sed 's/^hcwd=/exit 3; hcwd=/' .agents/hooks/command-policy.sh > x && cat x > .agents/hooks/command-policy.sh
in_time "broke off" "deny" "git status"; git checkout -q .agents/hooks/command-policy.sh

# The project's own patterns may use what only grep knows, and one that grep cannot read does not stop the others.
jq '.policy.covered = [{pattern:"^(bad",use:"never"},{pattern:"^make\\b",use:"first"},{pattern:"^make all",use:"second"}]' .agents/harness.json > x && mv x .agents/harness.json
contains "covered, in the order of the list" "Use first instead of 'make all'" "$(hook command-policy.sh "$(bashcall "git status
FOO=1 make all")")"
check "not covered" "ask" "$(decision "$(hook command-policy.sh "$(bashcall "makefile")")")"
done_
