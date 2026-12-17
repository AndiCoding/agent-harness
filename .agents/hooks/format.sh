#!/usr/bin/env bash
# usage: PostToolUse hook (Edit|Write|MultiEdit). Reads the tool call JSON on stdin.
# output: none; formats the edited file with the formatter mapped to its extension in harness.json, if installed.
# verify: .agents/tests/test_format.sh
. "$(dirname "$0")/lib.sh"
f=$(inp '.tool_input.file_path // empty')
[ -n "$f" ] && [ -f "$f" ] || exit 0
ext="${f##*.}"
fmt=$(jq -r --arg e "$ext" '.formatters[$e] // empty' "$CFG" 2>/dev/null)
[ -n "$fmt" ] || exit 0
command -v "${fmt%% *}" >/dev/null 2>&1 || exit 0
$fmt "$f" >/dev/null 2>&1
exit 0
