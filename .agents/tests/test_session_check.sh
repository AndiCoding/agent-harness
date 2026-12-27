#!/usr/bin/env bash
# session-check: only a session that started (not /clear) with the harness now on disk is fresh. Also: the harness-upgrade skill fits the scripts it uses.
. "$(dirname "$0")/lib.sh"; mkrepo
git add -A >/dev/null 2>&1; git commit -q --no-verify -m "chore: init"
start() { hook session-context.sh "{\"source\":\"$1\",\"session_id\":\"$2\"}" >/dev/null; }
sc() { .agents/bin/session-check "$@" 2>&1 | tail -n 1; }
code() { sc "$@" | cut -d' ' -f2; }
start startup a; check "started here" "STATUS: OK_FRESH $(cat .agents/VERSION)" "$(sc a)"
start resume b; check "resumed" "OK_FRESH" "$(code b)"
start compact a; check "compact keeps it fresh" "OK_FRESH" "$(code a)"
start clear a; check "clear with the same id keeps it" "OK_FRESH" "$(code a)"
check "unknown session" "RESTART" "$(code nope)"
check "no id" "USAGE" "$(code)"
.agents/bin/session-check a >/dev/null; check "exit when fresh" "0" "$?"
.agents/bin/session-check nope >/dev/null; check "exit when not" "1" "$?"
# an upgrade while the session runs, then /clear: a new id, the same old hooks
echo 99.0.0 > .agents/VERSION
check "upgraded underneath" "RESTART" "$(code a)"
start clear c; contains "cleared after the upgrade" "began with /clear" "$(sc c)"
start startup d; check "restarted after the upgrade" "STATUS: OK_FRESH 99.0.0" "$(sc d)"
# once the prompt hook has warned, the session stays out of date
echo 99.0.1 > .agents/VERSION; hook new-task-check.sh '{"session_id":"d","prompt":"hello"}' >/dev/null
check "warned session" "RESTART" "$(code d)"
start startup e; check "prompt hook is silent in a fresh session" "" "$(hook new-task-check.sh '{"session_id":"e","prompt":"hello"}')"
# a session opened in the main checkout does not count for an upgraded worktree
git worktree add -q -b chore/harness-99-1-0 "$T/wt"; echo 99.1.0 > "$T/wt/.agents/VERSION"
contains "other checkout" "not started in this checkout" "$("$T/wt/.agents/bin/session-check" e)"
rm -rf "$T/wt/.agents/work"; ln -s "$T/repo/.agents/work" "$T/wt/.agents/work"
contains "shared work folder" "harness changed" "$("$T/wt/.agents/bin/session-check" e)"
# the skill
S=$(cat "$SRC/.agents/skills/harness-upgrade/SKILL.md")
contains "only the user starts it" "disable-model-invocation: true" "$S"
contains "passes the session id" 'session-check ${CLAUDE_SESSION_ID}' "$S"
for b in $(printf '%s' "$S" | grep -o '\.agents/bin/[a-z-]*' | sort -u); do check "exists $b" "yes" "$([ -x "$SRC/$b" ] && echo yes)"; done
for c in OK_UPGRADED OK_WITH_NEW OK_UP_TO_DATE; do contains "installer prints $c" "STATUS: $c" "$(cat "$SRC/.agents/bin/harness-install")"; contains "skill knows $c" "$c" "$S"; done
contains "repair says HEALTHY" "HEALTHY" "$(cat "$SRC/.agents/bin/repair")"
done_
