#!/usr/bin/env bash
# format.sh: runs the mapped formatter on the edited file; silent no-op otherwise.
. "$(dirname "$0")/lib.sh"; mkrepo
mkdir -p bin; printf '#!/bin/sh\necho formatted > "$1"\n' > bin/fakefmt; chmod +x bin/fakefmt
jq '.formatters.txt = "fakefmt"' .agents/harness.json > x && mv x .agents/harness.json
echo raw > a.txt; echo raw > a.md
PATH="$T/repo/bin:$PATH" hook format.sh "$(jq -nc --arg f "$T/repo/a.txt" '{tool_input:{file_path:$f}}')"
PATH="$T/repo/bin:$PATH" hook format.sh "$(jq -nc --arg f "$T/repo/a.md" '{tool_input:{file_path:$f}}')"
check "formatted"   "formatted" "$(cat a.txt)"
check "unmapped"    "raw"       "$(cat a.md)"
done_
