#!/usr/bin/env bash
# usage: PostToolUse hook (Bash). Reads the tool call JSON on stdin.
# output: counts ad hoc commands by kind (program + subcommand, never arguments: they may hold secrets).
#         Only multi-step commands (3+ segments, 4+ lines or near the length limit) count as script candidates. From the repeatAfter-th (default 3) of a kind, every run reminds the agent to draft a script in
#         .agents/bin/playground/ first, shows the user a line and logs a harness event. Never blocks.
# verify: .agents/tests/test_repeat_check.sh
. "$(dirname "$0")/lib.sh"
cmd=$(inp '.tool_input.command // empty')
[ -n "$cmd" ] || exit 0
case "$cmd" in *.agents/*) exit 0 ;; esac
n_max=$(cfg_num .repeatAfter 3); [ "$n_max" -gt 0 ] || exit 0
# Kind = first segment, env assignments dropped: "<program>" or "<program> <subcommand>" (a plain lowercase word).
seg=$(printf '%s' "$cmd" | head -n1 | sed -E -e 's/(&&|\|\||[;|]).*$//' -e 's/^([A-Za-z_][A-Za-z0-9_]*=[^ ]* +)+//')
set -- $seg; prog=${1##*/}; sub=${2:-}
case "$sub" in [a-z]*) case "$sub" in *[!a-z-]*) sub="" ;; esac ;; *) sub="" ;; esac
[ -n "$prog" ] || exit 0
kind="$prog${sub:+ $sub}"
# Commands that never ask (policy.allow) are not ad hoc.
cfg '.policy.allow[]?' | while IFS= read -r p; do case "$kind" in "$p"|"$p "*) exit 1 ;; esac; done || exit 0
# Only big custom commands are worth a script: several segments, a multi-line command, or one near the length limit.
big=0; segs=$(printf '%s' "$cmd" | awk -v sq="'" '{ gsub(/&&|\|\||;|\|/, "\n") ; print }' | grep -c '[^[:space:]]')
[ "${segs:-0}" -ge 3 ] && big=1
[ "$(printf '%s\n' "$cmd" | wc -l | tr -d ' ')" -gt 3 ] && big=1
[ "${#cmd}" -gt $(( $(cfg_num .maxCommandChars 600) * 2 / 3 )) ] && big=1
[ "$big" -eq 1 ] || exit 0
mkdir -p "$WORK" 2>/dev/null || exit 0
log="$WORK/repeats.log"; touch "$log"
c=$(awk -F'\t' -v k="$kind" '$2==k{print $1}' "$log"); c=$(( ${c:-0} + 1 ))
awk -F'\t' -v k="$kind" '$2!=k' "$log" > "$log.tmp"; printf '%s\t%s\n' "$c" "$kind" >> "$log.tmp"; mv "$log.tmp" "$log"
if [ "$c" -ge "$n_max" ]; then
  harness_event repeat-check warn "$kind" "$c" -
  warn PostToolUse "[harness] Ad hoc command kind \`$kind\` has run $c times. Before the next one, draft a script in .agents/bin/playground/ (deterministic output, STATUS line), verify it, and tell the user. A genuine one-off may still run; say why no script fits."
fi
exit 0
