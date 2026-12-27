#!/usr/bin/env bash
# usage: PreCompact hook. Reads session JSON on stdin.
# output: none; writes a deterministic "Snapshot before compaction" block (branch, dirty files, last commits) into .agents/handoffs/<issue>.md
#         (.agents/work/ without that folder). A dangling link: a message to the user, and nothing is written.
# verify: .agents/tests/test_precompact.sh
. "$(dirname "$0")/lib.sh"
id=$(issue_id); [ -n "$id" ] || id=no-issue
broken=$(handoffs_broken) && { json_out '{systemMessage:$t[0]}' "[harness] No snapshot saved before compaction: $broken"; exit 0; }
mkdir -p "$HANDOFFS" 2>/dev/null || exit 0
f="$HANDOFFS/$id.md"
[ -f "$f" ] || printf '# %s handoff\n\n## Status\n\n## Plan\n\n## Dead ends\n\n## Memories\n' "$id" > "$f"
tmp="$HANDOFFS/.$id.md.tmp" # a dotfile: a notes app that syncs this folder leaves it alone
awk '/^## Snapshot before compaction/{skip=1; next} /^## /{skip=0} !skip' "$f" > "$tmp" || { rm -f "$tmp"; exit 0; }
{
  echo "## Snapshot before compaction"
  echo "- branch: $(git -C "$ROOT" branch --show-current 2>/dev/null)"
  echo "- dirty: $(git -C "$ROOT" status --porcelain 2>/dev/null | awk '{print $2}' | sort | head -n 10 | tr '\n' ' ')"
  echo "- last commits:"
  git -C "$ROOT" log --oneline -3 2>/dev/null | sed 's/^/  - /'
} >> "$tmp"
mv "$tmp" "$f"
exit 0
