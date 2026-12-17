#!/usr/bin/env bash
# harness-install --agents: only the chosen agents' shims are installed; adding one later migrates cleanly.
. "$(dirname "$0")/lib.sh"
[ -f "$SRC/CLAUDE.md" ] || { echo "skip: run from the template repo"; exit 0; }
I="$SRC/.agents/bin/harness-install"
git init -q "$T/r"
has() { [ -e "$T/r/$1" ] && echo yes || echo no; }
check "codex only" "OK_INSTALLED" "$("$I" "$T/r" --agents=codex | tail -n1 | cut -d' ' -f2)"
check "AGENTS.md"      yes "$(has AGENTS.md)"
check "codex hooks"    yes "$(has .codex/hooks.json)"
check "no CLAUDE.md"   no  "$(has CLAUDE.md)"
check "no .claude"     no  "$(has .claude)"
check "no .gemini"     no  "$(has .gemini)"
check "clients file"   codex "$(cat "$T/r/.agents/CLIENTS")"
check "lint ok"        "STATUS: OK" "$(cd "$T/r" && .agents/bin/lint | tail -n1)"
check "no setup loop"  "" "$(cd "$T/r" && printf '{}' | CLAUDE_PROJECT_DIR="$T/r" .agents/hooks/session-context.sh | grep 'Setup')"
out=$("$I" "$T/r" --agents=claude,codex)
check "add claude"     "OK_MIGRATED" "$(printf '%s' "$out" | tail -n1 | cut -d' ' -f2)"
check "CLAUDE.md now"  yes "$(has CLAUDE.md)"
check "links now"      "../.agents/skills" "$(readlink "$T/r/.claude/skills")"
out=$("$I" "$T/r" --agents=claude)
contains "codex unused reported" "unused  .codex/hooks.json" "$out"
check "codex file left" yes "$(has .codex/hooks.json)"
check "bad agent" "USAGE" "$("$I" "$T/r" --agents=cursor | tail -n1 | cut -d' ' -f2)"
done_
