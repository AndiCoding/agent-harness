#!/usr/bin/env bash
# usage: PostToolUse hook (Bash). Reads the tool call JSON on stdin.
# output: one line the first time a normalized ad hoc command reaches harness.json repeatAfter (default 3): propose a script; silent otherwise.
# verify: .agents/tests/test_repeat_check.sh
. "$(dirname "$0")/lib.sh"
cmd=$(inp '.tool_input.command // empty')
[ -n "$cmd" ] || exit 0
case "$cmd" in *.agents/*) exit 0 ;; esac
n_max=$(cfg '.repeatAfter // 3'); case "$n_max" in ''|*[!0-9]*|0) exit 0 ;; esac
# Normalize: drop env assignments, quoted strings -> S, numbers -> N, paths -> P, keep at most 6 tokens.
norm=$(printf '%s' "$cmd" | head -n1 | sed -E \
  -e 's/^([A-Za-z_][A-Za-z0-9_]*=[^ ]* +)+//' \
  -e "s/\"[^\"]*\"/S/g" -e "s/'[^']*'/S/g" \
  -e 's#[^ ]*/[^ ]*#P#g' -e 's/(^|[^A-Za-z0-9_])[0-9]+/\1N/g' -e 's/ +/ /g' | cut -d' ' -f1-6)
# Read-only one-word lookups are not worth a script.
first=${norm%% *}
case "$first" in ls|pwd|cat|head|tail|wc|echo|which|cd) exit 0 ;; esac
mkdir -p "$WORK" 2>/dev/null || exit 0
log="$WORK/repeats.log"; touch "$log"
c=$(awk -F'\t' -v k="$norm" '$2==k{print $1}' "$log"); c=$(( ${c:-0} + 1 ))
awk -F'\t' -v k="$norm" '$2!=k' "$log" > "$log.tmp"; printf '%s\t%s\n' "$c" "$norm" >> "$log.tmp"; mv "$log.tmp" "$log"
[ "$c" -eq "$n_max" ] && context PostToolUse "[harness] This command shape has run $c times: \`$norm\`. Suggest to the user (one line) turning it into an .agents/bin script: draft in .agents/bin/playground/, verify, promote. Do not write it without a yes."
exit 0
