#!/usr/bin/env bash
# usage: SessionStart hook (startup|resume|clear|compact). Reads session JSON on stdin.
# output: where you are (branch, worktree, dirty files, issue); while Claude Code's Bash sandbox is on, one line with the commands that must run outside it (harness.json outsideSandbox) + the task handoff (at most 4000 bytes, title, status and plan first when it is longer); a nudge to check the board for the issue (obsidian: the task's state from bin/board; not after compact) and the vault's rules for agents (up to 100 lines) with the paths of the project's notes; a reminder while upgrade .new files wait to be merged; records what this session loaded (.agents/work/.sessions/).
# verify: .agents/tests/test_session_context.sh
. "$(dirname "$0")/lib.sh"
# The commands that fail in Claude Code's Bash sandbox, as `a`, `b`: git and gh, and what harness.json outsideSandbox names.
# Nothing while the sandbox is off or no command may leave it. One that sandbox.excludedCommands covers leaves it by itself and is left out.
outside_sandbox() {
  own=$(cfg '.outsideSandbox | arrays | map(strings | gsub("\\s+"; " ") | gsub("^ | $"; "") | select(. != ""))')
  claude_settings | jq -rs --argjson own "${own:-[]}" '[.[].sandbox | objects] as $s
    | select([$s[] | select(has("enabled")) | .enabled][0] == true and [$s[] | select(has("allowUnsandboxedCommands")) | .allowUnsandboxedCommands][0] != false)
    | [$s[].excludedCommands | arrays[] | strings] as $ex
    | def excluded: . as $c | any($ex[]; if test("[: ][*]$") then .[:-2] as $b | $c == $b or ($c | startswith($b + " "))
        elif endswith("*") then .[:-1] as $b | $c | startswith($b) else . == $c end);
    ([("gh", "git fetch", "git pull", "git push", "git worktree", ".agents/bin/git-task") | select(. + " x" | excluded | not)]
      + [$own[] | select(excluded | not)]) | map("`" + . + "`") | join(", ")' 2>/dev/null
}
# Prints a handoff of at most 4000 bytes (about 1,000 tokens) whole. That holds the 30 lines the handoff skill asks for, at a good line
# length, and every session pays for it. A longer one starts with its title, status and plan, and a last line says where the rest is.
# jq does it all: it counts bytes and cuts between characters in every locale, which awk, cut and head do not do on every system.
handoff_text() { # file
  jq -Rrs --argjson cap 4000 --arg file "$1" '
    def fit($n): # at most $n bytes, cut at a line or word end; inside a word only when it fills half of the room
      if utf8bytelength <= $n then . elif $n < 40 then "" else . as $all
        | (.[0:$n] | until(utf8bytelength <= $n - 6; .[0:length - ((utf8bytelength - $n + 6) / 4 | floor) - 1])) as $p | ($p | length) as $l
        | ($p + ($all[$l:$l + 1]) | explode) as $c | ([range($c | length) | select($c[.] == 32 or $c[.] == 10 or $c[.] == 9)] | last // 0) as $w
        | $p[0:(if $w > $l / 2 then $w else $l end)] + " [cut]" end;
    sub("\n+$"; "") | if utf8bytelength < $cap then . else utf8bytelength as $size
      | reduce split("\n")[] as $line ([{name: "the top", text: []}]; if $line | startswith("## ") then . + [{name: $line[3:43], text: [$line]}] else .[-1].text += [$line] end)
      | map({name, text: (.text | join("\n")), kind: (if .name == "the top" then "top" else .name | ascii_downcase | if test("^ *status\\b") then "status" elif test("^ *plan\\b") then "plan" else "rest" end end)} | select(.text != ""))
      | (map(select(.kind == "plan") | .text | utf8bytelength + 1) | add // 0) as $plan | any(.[]; .kind == "status" or .kind == "plan") as $known
      | reduce (map(select(.kind == "top")) + map(select(.kind == "status")) + map(select(.kind == "plan")) + map(select(.kind == "rest")))[] as $s ({room: $cap, out: [], cut: []};
          .room as $r | ($s.text | fit((if $known and $s.kind == "top" then 500 elif $s.kind == "status" then ([$r / 2, $r - $plan] | max | floor) else $r end) - 1)) as $t
          | if $t != "" then .out += [$t] | .room -= ($t | utf8bytelength) + 1 else . end
          | if $t != $s.text then .cut += [$s.name] | if $s.kind == "plan" or $s.kind == "rest" then .room = 0 else . end else . end)
      | .out + ["[harness] The handoff is \($size) bytes, so this is not all of it (cut or left out: \(.cut[0:10] | join(", "))). Read \($file) for the rest."] | .[] end' "$1" 2>/dev/null ||
    echo "[harness] The handoff could not be shown. Read $1."
}
body() {
# Fresh clone or worktree without setup: run it (idempotent, local only) and say so.
# Runs once per clone/worktree (marker in gitignored .agents/work/.setup), or when the .claude links are gone.
stale=no
for d in skills agents; do
  [ -f "$ROOT/.claude/$d/.harness-copy" ] && ! diff -rq -x .harness-copy "$ROOT/.agents/$d" "$ROOT/.claude/$d" >/dev/null 2>&1 && stale=yes
done
links=ok
case ",$(cat "$ROOT/.agents/CLIENTS" 2>/dev/null || echo claude)," in
  *,claude,*) { [ -e "$ROOT/.claude/skills" ] && [ -e "$ROOT/.claude/agents" ]; } || links=missing ;;
esac
mark="$WORK/.setup" # a linked work folder is shared by all worktrees: one marker per checkout there
[ -L "$WORK" ] && mark="$WORK/.setup-$(cd "$ROOT" && pwd -P | cksum | cut -d' ' -f1)"
if [ ! -f "$mark" ] || [ $links = missing ] || [ $stale = yes ]; then
  if [ -x "$ROOT/.agents/setup" ]; then
    st=$("$ROOT/.agents/setup" --quick 2>/dev/null | tail -n 1)
    case "$st" in
      "STATUS: OK") echo "[harness] Setup was missing and has just run (git hooks, .claude links). Tell the user in one line." ;;
      *) echo "[harness] Setup ran with $st. Tell the user what it kept and why (see .agents/setup output); do not force it." ;;
    esac
  fi
fi
branch=$(git -C "$ROOT" branch --show-current 2>/dev/null)
dirty=$(git -C "$ROOT" status --porcelain 2>/dev/null | wc -l | tr -d ' ')
id=$(issue_id)
echo "[harness] branch: ${branch:-none} · worktree: $ROOT · dirty files: ${dirty:-0} · issue: ${id:-none}"
echo "[harness] Commands: .agents/bin/help. New task = /handoff, then /clear. Rules: AGENTS.md."
out=$(outside_sandbox)
[ -n "$out" ] && echo "[harness] The Bash sandbox is on. These fail inside it, so run them outside it the first time: $out. Only these: nothing else leaves the sandbox because of this line."
bp=$(board_provider); bw="board writes"; [ "$bp" = obsidian ] && bw="board writes beyond your own task's status, assigned and subtasks"
[ "$(harness_mode)" = unattended ] && echo "[harness] Unattended mode: nobody is watching this session. Stop only for a decision that depends on what the user wants (option pick, an approval that .agents/bin/lane lists, merge, $bw, release, anything live). Gates 4 and 5 pass on gate-check, grader and green checks, with the evidence in the PR. A command the hook denies stays denied: take another route or report it at the end."
ln=$(HARNESS_ROOT="$ROOT" "$ROOT/.agents/bin/lane" 2>/dev/null </dev/null)
bad=$(printf '%s\n' "$ln" | grep '^lane\.approvals ') && echo "[harness] $bad Tell the user in one line."
ln=$(printf '%s\n' "$ln" | tail -n 1); ln=${ln#STATUS: }
case "$ln" in OK*) echo "[harness] Lane: ${ln#OK }." ;; NEEDS_OK*) echo "[harness] Lane: full; code is locked until the user approves: ${ln#NEEDS_OK }." ;; NO_LANE*) echo "[harness] Lane: none yet; code is locked until .agents/bin/lane fast \"<why>\" or .agents/bin/lane full <task>." ;; esac
broken=$(handoffs_broken) && echo "[harness] $broken Tell the user in one line."
if [ -n "$id" ] && [ -f "$HANDOFFS/$id.md" ]; then
  echo "[harness] Handoff ($HANDOFFS/$id.md):"
  handoff_text "$HANDOFFS/$id.md"
elif [ -n "$id" ] && [ -z "$broken" ] && [ -f "$WORK/$id.md" ]; then # .agents/handoffs came later
  echo "[harness] The handoff for this task is still in .agents/work/$id.md, but this project keeps handoffs in .agents/handoffs. Read it there, tell the user, and offer to move it."
fi
# The vault's rules load here, not by a line in CLAUDE.md that an agent may skip. After a compact too: the summary may drop them.
[ "$bp" = obsidian ] && "$ROOT/.agents/bin/board" rules </dev/null 2>/dev/null | grep -v '^STATUS:'
[ "$bp" != obsidian ] && "$ROOT/.agents/bin/board" unhide </dev/null >/dev/null 2>&1
# A fresh or cleared chat checks the board first; the handoff may be older than what changed there.
# Only when .agents/board.md names a board (provider other than none): a project without one pays nothing.
if [ "$bp" = obsidian ]; then # read straight from the vault: no board skill, no cache
  [ "$(inp '.source // empty')" != compact ] && "$ROOT/.agents/bin/board" brief "$id" </dev/null 2>/dev/null | grep -v '^STATUS:'
elif [ -n "$bp" ] && [ "$bp" != none ] && [ -n "$id" ] && [ "$(inp '.source // empty')" != compact ]; then echo "[harness] Before you start, get $id from the board (board skill) for status or comments newer than the handoff; the board wins."; fi
# Linear was chosen at install, but only Claude is signed in there: the team and project are picked in the first session.
[ "$bp" = linear ] && grep -q '^project:[[:space:]]*<' "$ROOT/.agents/board.md" 2>/dev/null && echo "[harness] Linear is this project's board, but no team or project is picked yet. Offer the user to do it now (board skill, \"Connect Linear\"); create nothing there without a yes."
if [ "$bp" != obsidian ] && [ -f "$WORK/board.md" ]; then
  age=$(( $(date +%s) - $(stat -c %Y "$WORK/board.md" 2>/dev/null || stat -f %m "$WORK/board.md" 2>/dev/null || date +%s) ))
  [ "$age" -gt 86400 ] && echo "[harness] .agents/work/board.md is over 24 h old: refresh it via the board skill when you need status."
fi
}
text=$(body)
# Remember what this session loaded, so the prompt hook can tell when an upgrade changed it (hooks only load at startup).
sid=$(inp '.session_id // empty' | tr -cd 'A-Za-z0-9_-'); src=$(inp '.source // empty')
if [ -n "$sid" ]; then
  mkdir -p "$WORK/.sessions" 2>/dev/null
  # Line 1: the fingerprint; line 2: how the session began, because /clear gives a new id without loading hooks (bin/session-check).
  stamp() { harness_stamp; printf '%s\n' "$src"; }
  case "$src" in startup|resume) stamp > "$WORK/.sessions/$sid" ;; *) [ -f "$WORK/.sessions/$sid" ] || stamp > "$WORK/.sessions/$sid" ;; esac
  find "$WORK/.sessions" -type f -mtime +7 -exec rm -f {} + 2>/dev/null
fi
user=""
pend=$(pending_new)
if [ -n "$pend" ]; then
  line="[harness] Upgrade not finished: merge each .new into the file beside it, then delete the .new: $pend. This reminder goes away once none are left."
  text="$text
$line Offer to merge them (show the differences, the user decides each one)."
  user="$line"
fi
# Cheap local check (no network) of what silently disables protection: missing or unwired hooks, broken links, git hooks off.
checked=$("$ROOT/.agents/bin/repair" --check "$ROOT" 2>&1)
health=$(printf '%s\n' "$checked" | grep '^STATUS:' | tail -n 1)
case "$health" in
  "") # no STATUS line: it did not run, which says nothing about the protection
    line="[harness] The health check (.agents/bin/repair --check) could not run, so protection is unverified: $(printf '%s\n' "$checked" | tail -n 1)"
    text="$text
$line Tell the user in one line."
    user="${user:+$user
}$line" ;;
  "STATUS: PROBLEMS"*)
    line="[harness] Protection may be off: ${health#STATUS: PROBLEMS * }Run .agents/bin/repair --dry-run to see it, or npx github:AndiCoding/agent-harness#v$(cat "$ROOT/.agents/VERSION" 2>/dev/null) repair to fix it."
    text="$text
$line Tell the user in one line."
    user="${user:+$user
}$line" ;;
esac
if [ -n "$user" ]; then
  json_out '{systemMessage:$t[1],hookSpecificOutput:{hookEventName:"SessionStart",additionalContext:$t[0]}}' "$text" "$user"
else printf '%s\n' "$text"; fi
exit 0
