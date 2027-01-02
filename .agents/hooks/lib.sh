#!/usr/bin/env bash
# Shared helpers for Claude Code hooks. Sourced, never run. bash 3.2 compatible.
# Every hook fails open: no jq, no config or bad input = exit 0 silently.
command -v jq >/dev/null 2>&1 || exit 0
ROOT="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
CFG="$ROOT/.agents/harness.json"
WORK="$ROOT/.agents/work"
# Handoffs have a folder of their own (a link to shared notes), else they are in the work folder. A dangling link still
# counts as that folder: nothing goes to another place in silence, the hooks say that the link is broken.
HANDOFFS="$ROOT/.agents/handoffs"
[ -e "$HANDOFFS" ] || [ -L "$HANDOFFS" ] || HANDOFFS="$WORK"
INPUT=$(cat 2>/dev/null) || INPUT='{}'
[ -n "$INPUT" ] || INPUT='{}'

inp() { printf '%s' "$INPUT" | jq -r "$1" 2>/dev/null; }
cfg() { [ -f "$CFG" ] && jq -r "$1" "$CFG" 2>/dev/null; }

# The id a branch <type>/<ISSUE-123>-slug names, else nothing. A number never starts with 0 and, after a lower-case
# prefix, is not followed by more digits, so release-0-8-1 and release-1-0-0 are versions, not issues.
branch_id() {
  printf '%s' "$1" | sed -n -e 's#^[a-z]*/\([A-Z][A-Z0-9]*-[1-9][0-9]*\)\(-.*\)\{0,1\}$#\1#p' \
    -e 's#^[a-z]*/\([A-Za-z0-9]*[a-z][A-Za-z0-9]*-[1-9][0-9]*\)\(-[A-Za-z].*\)\{0,1\}$#\1#p'
}
# Current issue id (may be empty: branches without one are fine): .agents/work/current, else the branch.
# In a linked worktree whose work folder is a link, `current` is shared by all worktrees, so the branch goes first.
issue_id() {
  id=$(branch_id "$(git -C "$ROOT" branch --show-current 2>/dev/null)")
  c=""; [ -f "$WORK/current" ] && c=$(head -n1 "$WORK/current")
  if [ -L "$WORK" ]; then case "$(git -C "$ROOT" rev-parse --git-dir 2>/dev/null)" in */worktrees/*) printf '%s' "${id:-$c}"; return ;; esac; fi
  printf '%s' "${c:-$id}"
}

# Says why handoffs cannot be read or saved (their folder is a dangling link); prints nothing and fails when all is well.
handoffs_broken() {
  [ -L "$HANDOFFS" ] && [ ! -e "$HANDOFFS" ] || return 1
  printf '%s' "${HANDOFFS#"$ROOT"/} links to $(readlink "$HANDOFFS"), which is not there, so handoffs cannot be loaded or saved. Let the notes finish syncing or repair the link; do not make a folder in its place."
}

# The provider .agents/board.md names, else nothing.
board_provider() { sed -n 's/^provider:[[:space:]]*\([a-z]*\).*/\1/p' "$ROOT/.agents/board.md" 2>/dev/null | head -n 1; }

# unattended (default) or attended: the HARNESS_MODE environment variable wins over harness.json policy.mode.
# No value means unattended; a value that is neither word means attended, so a typo asks rather than runs.
harness_mode() {
  m=${HARNESS_MODE:-$(cfg '.policy.mode // "unattended"')}
  case "$m" in unattended|'') echo unattended ;; *) echo attended ;; esac
}
# Claude Code's settings files as one JSON object each, the one that wins first (local, project, user). A broken file is passed over.
claude_settings() {
  for s in "$ROOT/.claude/settings.local.json" "$ROOT/.claude/settings.json" "$HOME/.claude/settings.json"; do
    [ -f "$s" ] && jq -c 'objects' "$s" 2>/dev/null
  done
  return 0
}
# True when Claude Code's Bash sandbox is on with auto-allow. The first settings file that sets sandbox.enabled decides both.
sandbox_auto() {
  claude_settings | jq -es '[.[].sandbox | objects | select(has("enabled"))][0] | .enabled == true and .autoAllowBashIfSandboxed == true' >/dev/null 2>&1
}

# Texts go to jq through stdin: Linux refuses one argument over 128 KB, and a hook without output loses its decision.
json_out() { # jq-filter text... -> the filter's JSON; the texts are $t[0], $t[1], ...
  jf=$1; shift
  printf '%s\001' "$@" | jq -Rs 'split("\u0001") as $t | '"$jf"
}
pre_decide() { # decision reason [user-visible line]
  json_out '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:$t[0],permissionDecisionReason:$t[1]}} | if $t[2] != "" then .systemMessage = $t[2] else . end' "$1" "$2" "${3:-}"
}
context() { # event text  -> text reaches the model
  json_out '{hookSpecificOutput:{hookEventName:$t[0],additionalContext:$t[1]}}' "$1" "$2"
}
warn() { # event text -> shown to user and model, never blocks
  json_out '{systemMessage:$t[1],hookSpecificOutput:{hookEventName:$t[0],additionalContext:$t[1]}}' "$1" "$2"
}

# Log one line per warn/stop/deny to .agents/work/harness-events.log (tab separated, last 200 lines).
# Never logs tool input or output. Any failure is ignored.
harness_event() { # hook event tool calls kb
  ( mkdir -p "$WORK" && f="$WORK/harness-events.log" &&
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" "$2" "$(printf '%s' "$3" | tr -d '\t\n')" "${4:--}" "${5:--}" >> "$f" &&
    [ "$(wc -l < "$f")" -gt 200 ] && tail -n 200 "$f" > "$f.tmp" && mv "$f.tmp" "$f" ) 2>/dev/null
  return 0
}
# Per-session counter file "calls bytes warned" (warned: 1 = by delegation-nudge, 2 = at the limit too); prints its path, fails without a session id.
counter_file() {
  sid=$(inp '.session_id // empty'); [ -n "$sid" ] || return 1
  d="${TMPDIR:-/tmp}/agent-harness-nudge"; mkdir -p "$d" 2>/dev/null || return 1
  printf '%s/%s' "$d" "$(printf '%s' "$sid" | tr -c 'A-Za-z0-9_-' '_')"
}
# The advice of both delegation hooks. It fits every role on purpose: a hook cannot tell who hands out tasks. A session that was given
# a task starts agents too, for a look-up, and one started by another session looks like any other. A wrong role is worse than none.
ROLE_TIP="If you were given this task, carry on: you may finish it yourself, and if you run into trouble you report back to whoever gave you the task. If you hand out tasks here, give the building and wide reading that is still to come to an agent from .agents/agents/ (with a full brief) or to a session, and keep small lookups."
# Session, messaging and file-sending tools: what they return is not work output, so the delegation hooks leave them out.
side_tool() {
  case "$1" in AskUserQuestion|SendMessage|SendUserFile|PushNotification|Skill|TodoWrite|TaskCreate|TaskUpdate|TaskList|TaskGet|TaskStop|ToolSearch|ExitPlanMode|mcp__ccd_*) return 0 ;; esac
  return 1
}
cfg_num() { # jq-path default -> non-negative integer (bad values count as 0 = off)
  v=$(cfg "$1 // $2"); case "$v" in ''|*[!0-9]*) v=0 ;; esac; printf '%s' "$v"
}

# Harness script gate. script_path <segment> prints the resolved real path of the script the segment runs
# (symlinks and .. resolved), or nothing when it is not a file under .agents/ of this repo.
script_path() {
  w=$(printf '%s' "$1" | sed -E 's/^(bash|sh)[[:space:]]+//' | awk '{print $1}' | tr -d "\"'")
  w=$(printf '%s' "$w" | sed -e "s#\\\$CLAUDE_PROJECT_DIR#$ROOT#" -e "s#\\\${CLAUDE_PROJECT_DIR}#$ROOT#")
  case "$w" in /*) ;; *) w="$ROOT/$w" ;; esac
  rr=$(cd "$ROOT" 2>/dev/null && pwd -P) || return 0
  i=0
  while [ -L "$w" ] && [ $i -lt 10 ]; do
    l=$(readlink "$w"); case "$l" in /*) w="$l" ;; *) w="$(dirname "$w")/$l" ;; esac; i=$((i + 1))
  done
  d=$(cd "$(dirname "$w")" 2>/dev/null && pwd -P) || return 0
  p="$d/$(basename "$w")"
  case "$p" in "$rr"/.agents/*) printf '%s' "$p" ;; esac
}
# script_state <path>: prints "free" (tracked in git and identical to HEAD) or "<draft|new|changed>".
# Without git or a HEAD the answer is "unchecked". Nothing is ever remembered.
script_state() {
  rr=$(cd "$ROOT" && pwd -P); rel=${1#$rr/}
  git -C "$rr" rev-parse --verify -q HEAD >/dev/null 2>&1 || { echo unchecked; return; }
  if ! git -C "$rr" ls-files --error-unmatch -- "$rel" >/dev/null 2>&1; then
    case "$rel" in .agents/bin/playground/*) echo draft ;; *) echo new ;; esac; return; fi
  git -C "$rr" diff --quiet HEAD -- "$rel" 2>/dev/null && echo free || echo changed
}

# Upgrade leftovers: .new files written beside project-owned files, waiting for a manual merge.
pending_new() {
  (cd "$ROOT" 2>/dev/null && find . -maxdepth 4 -name '*.new' -type f ! -path './.git/*' ! -path './.agents/work/*' ! -path './.claude/worktrees/*' ! -path '*/node_modules/*' 2>/dev/null | sed 's#^\./##' | LC_ALL=C sort | tr '\n' ' ' | sed 's/ $//')
}
# Fingerprint of what Claude Code loads at session start (hooks, settings, harness config). Changes after an upgrade.
harness_stamp() {
  (cd "$ROOT" 2>/dev/null && cat .agents/VERSION .claude/settings.json .agents/harness.json .agents/hooks/*.sh 2>/dev/null | cksum | cut -d' ' -f1)
}
