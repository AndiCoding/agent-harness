#!/usr/bin/env bash
# harness-install --agents: only the chosen agents' shims are installed; adding one later migrates cleanly.
# Uses the clients this repo has (a project may have dropped Codex, Claude or Gemini).
. "$(dirname "$0")/lib.sh"
[ -f "$SRC/AGENTS.md" ] && [ -x "$SRC/.agents/bin/harness-install" ] || { echo "skip: run from the template repo"; exit 0; }
I="$SRC/.agents/bin/harness-install"
set -- $(avail_clients); a=${1:-}; b=${2:-}
git init -q "$T/r"
has() { [ -e "$T/r/$1" ] && echo yes || echo no; }
if [ -z "$a" ]; then
  check "antigravity only" "OK_INSTALLED" "$("$I" "$T/r" --agents=antigravity | tail -n1 | cut -d' ' -f2)"
  check "AGENTS.md" yes "$(has AGENTS.md)"
  check "clients file" antigravity "$(cat "$T/r/.agents/CLIENTS")"
  done_
fi
check "$a only" "OK_INSTALLED" "$("$I" "$T/r" --agents=$a | tail -n1 | cut -d' ' -f2)"
check "AGENTS.md"      yes "$(has AGENTS.md)"
check "$a shim"        yes "$(has "$(marker $a)")"
for c in $(avail_clients); do [ "$c" = "$a" ] || check "no $c shim" no "$(has "$(marker $c)")"; done
[ "$a" = claude ] || check "no .claude" no "$(has .claude)"
check "clients file"   $a "$(cat "$T/r/.agents/CLIENTS")"
check "lint ok"        "STATUS: OK" "$(cd "$T/r" && .agents/bin/lint | tail -n1)"
check "no setup loop"  "" "$(cd "$T/r" && printf '{}' | CLAUDE_PROJECT_DIR="$T/r" .agents/hooks/session-context.sh | grep 'Setup')"
[ -n "$b" ] || done_
out=$("$I" "$T/r" --agents=$a,$b)
check "add $b"         "OK_MIGRATED" "$(printf '%s' "$out" | tail -n1 | cut -d' ' -f2)"
check "$b shim now"    yes "$(has "$(marker $b)")"
case " $a $b " in *" claude "*) check "links now" "../.agents/skills" "$(readlink "$T/r/.claude/skills")" ;; esac
out=$("$I" "$T/r" --agents=$a)
contains "$b unused reported" "unused" "$out"
check "$b file left"   yes "$(has "$(marker $b)")"
check "bad agent" "USAGE" "$("$I" "$T/r" --agents=cursor | tail -n1 | cut -d' ' -f2)"
done_
