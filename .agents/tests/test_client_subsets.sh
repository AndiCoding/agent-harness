#!/usr/bin/env bash
# The harness tests must also pass inside a project: any subset of the clients, and with files and settings of its own.
. "$(dirname "$0")/lib.sh"
[ -f "$SRC/CLAUDE.md" ] && [ -f "$SRC/.codex/hooks.json" ] || { echo "skip: needs the full template (all clients)"; exit 0; }
for drop in ".codex" ".claude CLAUDE.md .gemini" ".codex .gemini" "PENDING_NEW" "OWN_FILES"; do
  P="$T/p$(printf '%s' "$drop" | tr -c 'a-z' _)"; mkdir -p "$P"
  for f in .agents AGENTS.md CLAUDE.md .claude .gemini .codex .github docs; do [ -e "$SRC/$f" ] && cp -R "$SRC/$f" "$P/" 2>/dev/null; done
  rm -rf "$P/.agents/work"
  # pending .new files from an earlier upgrade must not be installed into other projects
  [ "$drop" = PENDING_NEW ] && { echo x > "$P/.agents/harness.json.new"; drop=""; }
  # what a real project adds: a branch ruleset, a workflow and a decision of its own, and a board
  tests="agents_select harness_install"
  if [ "$drop" = OWN_FILES ]; then
    drop=""; tests="harness_install session_context"
    mkdir -p "$P/.github/rulesets" "$P/docs/decisions"; echo '{}' > "$P/.github/rulesets/main.json"; echo 'name: mine' > "$P/.github/workflows/mine.yml"; echo mine > "$P/docs/decisions/0001-mine.md"
    sed 's/^provider: none/provider: linear/' "$P/.agents/board.md" > "$P/b" && mv "$P/b" "$P/.agents/board.md"
  fi
  for f in $drop; do rm -rf "$P/$f"; done
  for t in $tests; do
    out=$(HARNESS_SRC="$P" "$P/.agents/tests/test_$t.sh" 2>&1); rc=$?
    check "$t without [$drop]" 0 "$rc"
    [ "$rc" -eq 0 ] || printf '%s\n' "$out" | head -5
  done
done
done_
