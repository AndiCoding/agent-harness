#!/usr/bin/env bash
# usage: PreCompact hook. Reads session JSON on stdin.
# output: none; writes a deterministic "Snapshot before compaction" block (branch, dirty files, last commits) into .agents/work/<issue>.md.
# verify: .agents/tests/test_precompact.sh
. "$(dirname "$0")/lib.sh"
id=$(issue_id); [ -n "$id" ] || id=no-issue
mkdir -p "$WORK" 2>/dev/null || exit 0
f="$WORK/$id.md"
[ -f "$f" ] || printf '# %s handoff\n\n## Status\n\n## Plan\n\n## Dead ends\n\n## Memories\n' "$id" > "$f"
tmp="$f.tmp"
awk '/^## Snapshot before compaction/{skip=1; next} /^## /{skip=0} !skip' "$f" > "$tmp"
{
  echo "## Snapshot before compaction"
  echo "- branch: $(git -C "$ROOT" branch --show-current 2>/dev/null)"
  echo "- dirty: $(git -C "$ROOT" status --porcelain 2>/dev/null | awk '{print $2}' | sort | head -n 10 | tr '\n' ' ')"
  echo "- last commits:"
  git -C "$ROOT" log --oneline -3 2>/dev/null | sed 's/^/  - /'
} >> "$tmp"
mv "$tmp" "$f"
exit 0
