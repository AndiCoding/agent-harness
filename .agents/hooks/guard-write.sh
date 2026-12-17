#!/usr/bin/env bash
# usage: PreToolUse hook (Claude: Edit|Write|MultiEdit|NotebookEdit; Codex: apply_patch). Reads the tool call JSON on stdin.
# output: nothing, or a deny when the new content looks like a secret (token, private key).
# verify: .agents/tests/test_guard_write.sh
. "$(dirname "$0")/lib.sh"
text=$(inp '[.tool_input.content, .tool_input.new_string, .tool_input.new_source, (.tool_input.edits[]?.new_string), (if (.tool_name // "") == "apply_patch" then .tool_input.command else null end)] | map(select(. != null)) | join("\n")')
[ -n "$text" ] || exit 0
pat='-----BEGIN ([A-Z]+ )?PRIVATE KEY-----|AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{40,}|sk-ant-[A-Za-z0-9_-]{20,}|sk-[A-Za-z0-9]{40,}|xox[abprs]-[A-Za-z0-9-]{10,}|AIza[0-9A-Za-z_-]{35}|lin_api_[A-Za-z0-9]{30,}|glpat-[A-Za-z0-9_-]{20}'
if printf '%s' "$text" | grep -Eq -- "$pat"; then
  pre_decide deny "This content looks like a secret (token or private key). Secrets never go in files: use an env var or the secret manager, and reference it by name."
fi
exit 0
