#!/usr/bin/env bash
# usage: PreToolUse hook (Bash). Reads the tool call JSON on stdin.
# output: nothing (allow), or permission JSON: deny (script exists), ask (ad hoc / destructive), warn (infra).
# verify: .agents/tests/test_command_policy.sh
. "$(dirname "$0")/lib.sh"
cmd=$(inp '.tool_input.command // empty')
[ -n "$cmd" ] || exit 0

# Split on && || ; | and newlines, outside quotes.
segments=$(printf '%s\n' "$cmd" | awk -v sq="'" '
  { line = $0 "\n"; n = length(line)
    for (i = 1; i <= n; i++) { c = substr(line, i, 1); d = substr(line, i, 2)
      if (q == "" && (c == "\"" || c == sq)) { q = c; buf = buf c; continue }
      if (q != "" && c == q) { q = ""; buf = buf c; continue }
      if (q == "" && (d == "&&" || d == "||")) { print buf; buf = ""; i++; continue }
      if (q == "" && (c == ";" || c == "|" || c == "\n")) { print buf; buf = ""; continue }
      buf = buf c } }
  END { if (buf != "") print buf }')

deny=""; ask=""; warnmsg=""; adhoc=""
case "$cmd" in *'$('*|*'`'*) adhoc="command substitution" ;; esac

starts() { # segment prefix -> 0 if segment is prefix or starts with "prefix "
  case "$1" in "$2"|"$2 "*) return 0 ;; esac; return 1
}

while IFS= read -r seg; do
  # trim, drop env assignments and sudo
  seg=$(printf '%s' "$seg" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' \
        -e 's/^\(sudo[[:space:]]\{1,\}\)\{0,1\}\([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]\{1,\}\)*//')
  [ -n "$seg" ] || continue

  # Harness scripts pass (playground drafts too), except the ones listed as one-way doors.
  if printf '%s' "$seg" | grep -Eq '^((bash|sh)[[:space:]]+)?(\./|"?\$\{?CLAUDE_PROJECT_DIR\}?"?/|'"$ROOT"'/)?\.agents/(bin|hooks|githooks|setup|statusline)'; then
    rest=$(printf '%s' "$seg" | sed 's#^.*\.agents/bin/##')
    a=$(cfg '.policy.askScripts[]?' | while IFS= read -r p; do starts "$rest" "$p" && { printf '%s' "$p"; break; }; done)
    [ -n "$a" ] && ask="$ask $a;"
    continue
  fi

  # Destructive one-way doors: ask.
  if printf '%s' "$seg" | grep -Eq '^git[[:space:]]+push([[:space:]].*)?[[:space:]](-f|--force|--force-with-lease)([[:space:]=]|$)'; then
    ask="$ask force push;"; continue; fi
  if printf '%s' "$seg" | grep -Eq '^git[[:space:]]+push([[:space:]].*)?[[:space:]](HEAD:)?(main|master)([[:space:]]|$)'; then
    ask="$ask push to main;"; continue; fi
  if printf '%s' "$seg" | grep -Eq '^git[[:space:]]+(reset[[:space:]].*--hard|clean[[:space:]].*-[a-zA-Z]*f)'; then
    ask="$ask discards local changes;"; continue; fi
  if printf '%s' "$seg" | grep -Eq '^rm[[:space:]]+(-[a-zA-Z]*[rR]|--recursive)' && \
     printf '%s' "$seg" | grep -Eq '[[:space:]](/|~|\.\.|\$HOME|"/|"~)'; then
    ask="$ask recursive delete outside the repo;"; continue; fi

  # Raw command that a script already wraps: deny, point to the script.
  hit=$(cfg '.policy.covered[]? | "\(.pattern)\t\(.use)"' | while IFS="$(printf '\t')" read -r pat use; do
          printf '%s' "$seg" | grep -Eq -- "$pat" && { printf '%s' "$use"; break; }
        done)
  if [ -n "$hit" ]; then deny="Use $hit instead of '$seg'. If that script is broken, fix it and run .agents/bin/selftest; never work around it."; continue; fi

  # Infra / deploy: warn only.
  w=$(cfg '.policy.warn[]?' | while IFS= read -r p; do starts "$seg" "$p" && { printf '%s' "$p"; break; }; done)
  if [ -n "$w" ]; then warnmsg="Infra/deploy command ($w): say what it changes and where before relying on it."; continue; fi

  # gh api writes are not read-only.
  if starts "$seg" "gh api" && printf '%s' "$seg" | grep -Eq '[[:space:]](-X|--method)[[:space:]]*(POST|PUT|PATCH|DELETE)|[[:space:]](-f|-F|--field|--raw-field|--input)[[:space:]]'; then
    adhoc="${adhoc:+$adhoc, }gh api write"; continue; fi

  ok=$(cfg '.policy.allow[]?' | while IFS= read -r p; do starts "$seg" "$p" && { echo y; break; }; done)
  [ -n "$ok" ] && continue
  adhoc="${adhoc:+$adhoc, }${seg%% *}"
done <<SEGS
$segments
SEGS

if [ -n "$deny" ]; then pre_decide deny "$deny"; exit 0; fi
if [ -n "$ask" ]; then pre_decide ask "One-way door:$ask confirm before running."; exit 0; fi
if [ -n "$adhoc" ]; then
  mode=$(cfg '.policy.adhoc // "ask"')
  msg="Ad hoc command ($adhoc) with no .agents/bin script. Draft one in .agents/bin/playground/, verify it, promote it, or approve once. See .agents/bin/help."
  case "$mode" in
    deny) pre_decide deny "$msg" ;;
    allow) : ;;
    *) pre_decide ask "$msg" ;;
  esac
  exit 0
fi
[ -n "$warnmsg" ] && warn PreToolUse "$warnmsg"
exit 0
