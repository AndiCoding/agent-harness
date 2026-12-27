#!/usr/bin/env bash
# The harness tests must also pass inside a project: any subset of the clients, and with files and settings of its own.
. "$(dirname "$0")/lib.sh"
[ -f "$SRC/CLAUDE.md" ] && [ -f "$SRC/.codex/hooks.json" ] || { echo "skip: needs the full template (all clients)"; exit 0; }
n=0; pids="" # each variant has its own folder, so they run side by side
for drop in ".codex" ".claude CLAUDE.md .gemini" ".codex .gemini" "OWN_FILES"; do
  ( FAILS=0; P="$T/p$(printf '%s' "$drop" | tr -c 'a-z' _)"; mkdir -p "$P"
  for f in .agents AGENTS.md CLAUDE.md .claude .gemini .codex .github docs; do [ -e "$SRC/$f" ] && cp -R "$SRC/$f" "$P/" 2>/dev/null; done
  rm -rf "$P/.agents/work" "$P/.agents/handoffs"
  # what a real project has: a pending .new from an earlier upgrade, a branch ruleset, a workflow and a decision of its own, and a board
  tests="agents_select harness_install"
  if [ "$drop" = OWN_FILES ]; then
    drop=""; tests="agents_select harness_install session_context"; echo x > "$P/.agents/harness.json.new"
    mkdir -p "$P/.github/rulesets" "$P/docs/decisions"; echo '{}' > "$P/.github/rulesets/main.json"; echo 'name: mine' > "$P/.github/workflows/mine.yml"; echo mine > "$P/docs/decisions/0001-mine.md"
    sed 's/^provider: none/provider: linear/' "$P/.agents/board.md" > "$P/b" && mv "$P/b" "$P/.agents/board.md"
  fi
  for f in $drop; do rm -rf "$P/$f"; done
  for t in $tests; do
    out=$(HARNESS_SRC="$P" "$P/.agents/tests/test_$t.sh" 2>&1); rc=$?
    check "$t without [$drop]" 0 "$rc"
    [ "$rc" -eq 0 ] || printf '%s\n' "$out" | head -5
  done
  # a test repo starts without .new files left in the project
  if [ -f "$P/.agents/harness.json.new" ]; then
    echo '{}' > "$P/.claude/settings.json.new"
    check "test repo has no .new" "" "$(HARNESS_SRC="$P" bash -c '. "$1"; mkrepo; copy_clients; find . -name "*.new"' _ "$P/.agents/tests/lib.sh")"
  fi
  exit $FAILS ) > "$T/out.$n" 2>&1 & pids="$pids $!"; n=$((n + 1))
done
i=0; for p in $pids; do wait "$p" || FAILS=$((FAILS + 1)); cat "$T/out.$i"; i=$((i + 1)); done
done_
