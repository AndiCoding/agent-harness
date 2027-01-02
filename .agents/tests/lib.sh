#!/usr/bin/env bash
# Test helpers, sourced by test_*.sh. Each test runs in a throwaway git repo with a copy of the harness.
SRC="${HARNESS_SRC:-$(cd "$(dirname "$0")/../.." && pwd)}"
FAILS=0
unset HARNESS_MODE # the caller's own mode must not change the results
T=$(mktemp -d "${TMPDIR:-/tmp}/harness-test.XXXXXX"); T=${T//\/\//\/} # macOS TMPDIR ends in "/": a "//" in the path would not match the hook's pwd
trap 'rm -rf "$T"' EXIT
export HARNESS_VAULT="$T/no-vault" # never the user's vault: a test that needs one builds it under $T
# no_clock: for a test that is not about the time limits of command-policy.sh (3 s to answer, 10 s to stop), which a slow computer can hit. Changes the test's own copy.
no_clock() {
  sed -e 's/read -r -t 3 -d/read -r -t 90 -d/' -e 's/"$SECONDS" -lt 10 ]/"$SECONDS" -lt 90 ]/' .agents/hooks/command-policy.sh > x.t && cat x.t > .agents/hooks/command-policy.sh; rm -f x.t
  check "the clock is off" 2 "$(grep -cE 'read -r -t 90 -d|SECONDS" -lt 90 \]' .agents/hooks/command-policy.sh)"
}
mkrepo() {
  mkdir -p "$T/repo" && cd "$T/repo" || exit 1
  cp -R "$SRC/.agents" "$SRC/AGENTS.md" . 2>/dev/null
  rm -rf .agents/work .agents/handoffs; mkdir -p .agents/work # a copied link would lead the tests to the real notes
  find .agents -name '*.new' -exec rm -f {} + # an unfinished upgrade in the project must not change the results
  # Tests start attended, where every flagged command asks; the unattended default has its own cases. The edit lock and the review check are off too: test_lane.sh and test_review.sh turn them on.
  # The project's own choices (hidden install, board, public repository) must not change the results either.
  rm -f .agents/MODE
  sed -e 's/^provider:[[:space:]]*[a-z]*/provider: none/' -e '/^area:/d' .agents/board.md > .agents/board.md.t && mv .agents/board.md.t .agents/board.md
  jq '.policy.mode = "attended" | .lane.lock = "off" | .review.require = "off" | .publicRepo.enabled = false | .publicRepo.issuePattern = "" | del(.longCommands, .delegationLimit, .lane.approvals)' .agents/harness.json > .agents/harness.json.t && mv .agents/harness.json.t .agents/harness.json
  git init -q -b main . && git config user.email t@example.com && git config user.name test
  git config commit.gpgsign false
  export CLAUDE_PROJECT_DIR="$T/repo" HARNESS_ROOT="$T/repo"
}
copy_clients() { # .claude + .gemini from the source, with the two links made here (the source may lack them)
  mkdir -p .claude
  for f in "$SRC"/.claude/*; do [ "${f##*/}" = worktrees ] || cp -R "$f" .claude/ 2>/dev/null; done # other checkouts, not the harness
  cp -R "$SRC/.gemini" . 2>/dev/null
  [ -f .claude/settings.json ] || mv .claude/settings.local.json .claude/settings.json 2>/dev/null # a hidden install keeps its hooks there
  rm -f .claude/*.new .gemini/*.new
  for l in skills agents; do [ -L .claude/$l ] || { rm -f .claude/$l; ln -s ../.agents/$l .claude/$l; }; done
}
hook() { # hook-script json
  printf '%s' "$2" | "$T/repo/.agents/hooks/$1" 2>&1
}
bashcall() { jq -nc --arg c "$1" '{tool_name:"Bash",tool_input:{command:$c,description:"Run this command to test the hook policy"}}'; }
decision() { printf '%s' "$1" | jq -r '.hookSpecificOutput.permissionDecision // (if .systemMessage then "warn" else empty end)' 2>/dev/null; }
check() { # description expected actual
  if [ "$2" = "$3" ]; then :; else echo "  $1: expected [$2], got [$3]"; FAILS=$((FAILS + 1)); fi
}
contains() { # description needle haystack
  case "$3" in *"$2"*) ;; *) echo "  $1: missing [$2] in [$3]"; FAILS=$((FAILS + 1)) ;; esac
}
# Clients whose shim file this source repo has (a project may have dropped some): tests use what is present.
marker() { case "$1" in claude) echo CLAUDE.md ;; codex) echo .codex/hooks.json ;; gemini) echo .gemini/settings.json ;; esac; }
avail_clients() { for c in claude codex gemini; do [ -f "$SRC/$(marker $c)" ] && echo "$c"; done; }
# Many checks that do not depend on each other: `bg <description> <expected> <function> <command>` runs up to 8 at once;
# `settle` waits and counts the failures. Call it before anything they read (config, files) changes.
BG=0
bg() { # description expected function argument
  BG=$((BG + 1)); (FAILS=0; check "$1" "$2" "$("$3" "$4")"; exit $FAILS) > "$T/bg.$BG" 2>&1 || : > "$T/bg.$BG.failed" &
  [ $((BG % 8)) -ne 0 ] || wait
}
settle() {
  wait
  i=0; while [ $i -lt $BG ]; do i=$((i + 1)); [ -s "$T/bg.$i" ] && cat "$T/bg.$i"; [ -e "$T/bg.$i.failed" ] && FAILS=$((FAILS + 1)); done
  rm -f "$T"/bg.*; BG=0
}
done_() { exit $FAILS; }
