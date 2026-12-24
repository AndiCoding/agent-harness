#!/usr/bin/env bash
# session-context.sh: prints location + handoff (capped at 30 lines).
. "$(dirname "$0")/lib.sh"; mkrepo
sed 's/^provider: *[a-z]*/provider: none/' .agents/board.md > x && mv x .agents/board.md # the project may have a board; start without one
git commit -q --allow-empty -m "chore: init"
git switch -q -c feat/ABC-12-thing
seq 1 50 | sed 's/^/line /' > .agents/work/ABC-12.md
first=$(hook session-context.sh '{"source":"startup"}')
contains "self-heal" "Setup was missing and has just run" "$first"
check "hooksPath healed" ".agents/githooks" "$(git config core.hooksPath)"
out=$(hook session-context.sh '{"source":"startup"}')
contains "branch"  "branch: feat/ABC-12-thing" "$out"
contains "issue"   "issue: ABC-12" "$out"
contains "handoff" "line 30" "$out"
case "$out" in *"line 31"*) echo "  handoff not capped"; FAILS=$((FAILS + 1)) ;; esac
check "line count" "33" "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
# The board line shows only when .agents/board.md names a board.
case "$out" in *"from the board"*) echo "  board check without a board"; FAILS=$((FAILS + 1)) ;; esac
sed 's/^provider: none/provider: linear/' .agents/board.md > x && mv x .agents/board.md
out=$(hook session-context.sh '{"source":"startup"}')
check "line count with a board" "34" "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
contains "board check on start" "get ABC-12 from the board" "$out"
contains "board check on clear" "get ABC-12 from the board" "$(hook session-context.sh '{"source":"clear"}')"
case "$(hook session-context.sh '{"source":"compact"}')" in *"from the board"*) echo "  board check after compact"; FAILS=$((FAILS + 1)) ;; esac
# upgrade leftovers: reminded at every session start until merged
printf 'x\n' > AGENTS.md.new; mkdir -p .claude; printf '{}' > .claude/settings.json.new
out=$(hook session-context.sh '{"source":"startup","session_id":"s1"}')
contains "names pending .new" "Upgrade not finished: merge each .new" "$out"
contains "lists files" ".claude/settings.json.new AGENTS.md.new" "$(printf '%s' "$out" | jq -r .systemMessage)"
rm AGENTS.md.new .claude/settings.json.new
out=$(hook session-context.sh '{"source":"startup","session_id":"s1"}')
case "$out" in *"Upgrade not finished"*) echo "  reminder did not go away"; FAILS=$((FAILS + 1)) ;; esac
touch .agents/work/x.new; case "$(hook session-context.sh '{"source":"startup"}')" in *x.new*) echo "  work .new not ignored"; FAILS=$((FAILS + 1)) ;; esac
check "session stamp saved" "yes" "$([ -s .agents/work/.sessions/s1 ] && echo yes)"
done_
