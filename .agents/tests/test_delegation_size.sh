#!/usr/bin/env bash
# One size for "too big to read directly": AGENTS.md and the scout agent name the same line count (~400 lines is about the 15 KB where the hook warns), and the old ~200 is gone.
. "$(dirname "$0")/lib.sh"; mkrepo
for f in AGENTS.md .agents/agents/scout.md; do
  contains "$f says ~400 lines" "over ~400 lines" "$(cat "$f")"
done
check "no ~200 lines left" "" "$(grep -rl '~200 lines' AGENTS.md .agents/agents .agents/hooks .agents/skills 2>/dev/null)"
check "the hook still warns at 15 KB for one result" "15" "$(jq -r '.nudgeResultKB' .agents/harness.json)"
contains "AGENTS.md names the two sizes of harness.json" "at $(jq -r .nudgeKB .agents/harness.json) KB of direct tool output and again at $(jq -r .stopKB .agents/harness.json) KB" "$(cat AGENTS.md)"
done_
