#!/usr/bin/env bash
# A project may keep any subset of the clients: the harness tests must pass there too (they test the clients present).
. "$(dirname "$0")/lib.sh"
[ -f "$SRC/CLAUDE.md" ] && [ -f "$SRC/.codex/hooks.json" ] || { echo "skip: needs the full template (all clients)"; exit 0; }
for drop in ".codex" ".claude CLAUDE.md .gemini" ".codex .gemini" "PENDING_NEW"; do
  P="$T/p$(printf '%s' "$drop" | tr -c 'a-z' _)"; mkdir -p "$P"
  for f in .agents AGENTS.md CLAUDE.md .claude .gemini .codex .github docs; do [ -e "$SRC/$f" ] && cp -R "$SRC/$f" "$P/" 2>/dev/null; done
  rm -rf "$P/.agents/work"
  # pending .new files from an earlier upgrade must not be installed into other projects
  [ "$drop" = PENDING_NEW ] && { echo x > "$P/.agents/harness.json.new"; drop=""; }
  for f in $drop; do rm -rf "$P/$f"; done
  for t in agents_select harness_install; do
    out=$(HARNESS_SRC="$P" "$P/.agents/tests/test_$t.sh" 2>&1); rc=$?
    check "$t without [$drop]" 0 "$rc"
    [ "$rc" -eq 0 ] || printf '%s\n' "$out" | head -5
  done
done
done_
