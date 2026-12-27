#!/usr/bin/env bash
# usage: PreToolUse hook (Claude: Edit|Write|MultiEdit|NotebookEdit; Codex: apply_patch). Reads the tool call JSON on stdin.
# output: nothing, or a deny when the new content looks like a secret (token, private key), or when bin/lane does not allow code yet.
# verify: .agents/tests/test_guard_write.sh
. "$(dirname "$0")/lib.sh"
text=$(inp '[.tool_input.content, .tool_input.new_string, .tool_input.new_source, (.tool_input.edits[]?.new_string), (if (.tool_name // "") == "apply_patch" then .tool_input.command else null end)] | map(select(. != null)) | join("\n")')
pat='-----BEGIN ([A-Z]+ )?PRIVATE KEY-----|AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{40,}|sk-ant-[A-Za-z0-9_-]{20,}|sk-[A-Za-z0-9]{40,}|xox[abprs]-[A-Za-z0-9-]{10,}|AIza[0-9A-Za-z_-]{35}|lin_api_[A-Za-z0-9]{30,}|glpat-[A-Za-z0-9_-]{20}'
if [ -n "$text" ] && printf '%s' "$text" | grep -Eq -- "$pat"; then
  pre_decide deny "This content looks like a secret (token or private key). Secrets never go in files: use an env var or the secret manager, and reference it by name."
  exit 0
fi
# Design before code: bin/lane says whether this task may change code yet. Subagents are held to it too.
cwd=$(inp '.cwd // empty'); { [ -n "$cwd" ] && [ -d "$cwd" ]; } || cwd=$ROOT
set --
while IFS= read -r p; do
  [ -n "$p" ] || continue
  case "$p" in /*) ;; *) p="$cwd/$p" ;; esac
  set -- "$@" "$p"
done <<PATHS
$(inp 'if (.tool_name // "") == "apply_patch" then (.tool_input.command // "" | split("\n")[] | capture("^\\*\\*\\* (Add File|Update File|Delete File|Move to): (?<p>.+)$").p) else (.tool_input.file_path // .tool_input.notebook_path // empty) end')
PATHS
[ $# -gt 0 ] && [ -x "$ROOT/.agents/bin/lane" ] || exit 0
res=$(HARNESS_ROOT="$ROOT" "$ROOT/.agents/bin/lane" edit "$@" 2>/dev/null)
st=$(printf '%s\n' "$res" | sed -n 's/^STATUS: //p' | tail -n 1)
case "$st" in
  NO_LANE*|NEEDS_OK*|TOO_BIG*)
    harness_event lane "${st%% *}" "$(inp '.tool_name // empty')" - -
    pre_decide deny "[harness] Code is locked. $(printf '%s\n' "$res" | grep -v '^STATUS:') Do not write it another way (Bash, a script)." "[harness] Blocked a code edit: ${st}." ;;
esac
exit 0
