#!/usr/bin/env bash
# bin/agent-harness.js (npx CLI): init, test, script pass-through, unknown command, outside a repo.
. "$(dirname "$0")/lib.sh"
C="$SRC/bin/agent-harness.js"
{ [ -f "$C" ] && command -v node >/dev/null 2>&1; } || { echo "skip: no CLI or node here"; exit 0; }
git init -q "$T/app" && cd "$T/app" && git config user.email t@example.com && git config user.name t
check "version" "$(cat "$SRC/.agents/VERSION")" "$(node "$C" version)"
check "init" "OK_INSTALLED" "$(node "$C" init | tail -n1 | cut -d' ' -f2)"
check "init again points to upgrade" "ALREADY_INSTALLED" "$(node "$C" init | tail -n1 | cut -d' ' -f2)"
contains "init again names upgrade" "agent-harness#vX.Y.Z upgrade" "$(node "$C" init | tail -n1)"
check "upgrade up to date" "OK_UP_TO_DATE" "$(node "$C" upgrade | tail -n1 | cut -d' ' -f2)"
check "upgrade dry run" "OK_DRY_RUN" "$(node "$C" upgrade --dry-run | tail -n1 | cut -d' ' -f2)"
check "upgrade bad flag" "USAGE" "$(node "$C" upgrade --mode=ignore | tail -n1 | cut -d' ' -f2)"
check "upgrade without harness" "NO_HARNESS" "$(mkdir -p "$T/bare" && git init -q "$T/bare" && node "$C" upgrade "$T/bare" | tail -n1 | cut -d' ' -f2)"
mkdir -p sub && cd sub
contains "pass-through from subfolder" "git-task" "$(node "$C" help)"
check "no harness self-tests in a project's checks" "" "$(node "$C" check --list | grep selftest)"
check "template-only workflow not installed" "no" "$([ -e ../.github/workflows/selftest.yml ] && echo yes || echo no)"
check "unknown" "2" "$(node "$C" bogus >/dev/null; echo $?)"
check "outside a repo" "STATUS: NO_HARNESS (install a release first: https://github.com/AndiCoding/agent-harness/releases)" "$(cd "$T" && node "$C" lint)"
git init -q "$T/pos"
check "positional agents" "OK_INSTALLED" "$(node "$C" init "$T/pos" codex Gemini | tail -n1 | cut -d' ' -f2)"
check "positional saved" "codex,gemini" "$(cat "$T/pos/.agents/CLIENTS")"
check "migrate needs mode" "2" "$(cd "$T/app" && node "$C" migrate >/dev/null; echo $?)"
check "migrate" "OK_MIGRATED" "$(cd "$T/app" && node "$C" migrate --mode=ignore | tail -n1 | cut -d' ' -f2)"
check "migrate without harness" "1" "$(mkdir -p "$T/empty" && git init -q "$T/empty" && node "$C" migrate --mode=ignore "$T/empty" >/dev/null; echo $?)"
# init with connect flags: the board and folder are set in the same run, and doctor reports at the end.
export HOME="$T/home" GIT_CONFIG_GLOBAL="$T/gitconfig" GIT_CONFIG_NOSYSTEM=1; mkdir -p "$HOME"; V="$T/vault"; mkdir -p "$V/AI/Projects"; unset HARNESS_VAULT
git init -q "$T/obs"; echo '{"dependencies":{"react":"1"}}' > "$T/obs/package.json"
out=$(node "$C" init "$T/obs" --board=obsidian --vault="$V" --create --author='A B <a@b.c>')
check "init connects" "STATUS: OK_INSTALLED" "$(printf '%s\n' "$out" | tail -n1)"
check "init links decisions and design" "$V/AI/Projects/obs/Decisions $V/AI/Projects/obs/Design" "$(readlink "$T/obs/docs/decisions") $(readlink "$T/obs/docs/design")"
contains "init ends with doctor" "ok      board: obsidian" "$out"
git init -q "$T/obs2"; out=$(node "$C" init "$T/obs2" --board=obsidian --vault="$V"); rc=$?
check "not connected is said" "1 STATUS: INSTALLED_NOT_CONNECTED" "$rc $(printf '%s\n' "$out" | tail -n1 | cut -d' ' -f1,2)"
check "dry run connects nothing" "OK_DRY_RUN" "$(git init -q "$T/dry" && node "$C" init "$T/dry" --board=obsidian --vault="$V" --create --dry-run | tail -n1 | cut -d' ' -f2)"
if command -v script >/dev/null 2>&1 && script -qc true /dev/null >/dev/null 2>&1; then
  git init -q "$T/tty"
  # Mode 2, then the agent list: Claude is ticked, down + space ticks Codex, enter confirms. The pause lets the list take over the keys.
  { printf '2\n'; sleep 2; printf 'j \r'; sleep 1; } | timeout 60 script -qc "node '$C' init '$T/tty'" /dev/null >/dev/null 2>&1
  check "prompt picks ignore" "ignore" "$(cat "$T/tty/.agents/MODE" 2>/dev/null)"
  check "list toggles agents" "claude,codex" "$(cat "$T/tty/.agents/CLIENTS" 2>/dev/null)"
  git init -q "$T/tty2"
  { printf '\n'; sleep 2; printf '\r'; sleep 1; } | timeout 60 script -qc "node '$C' init '$T/tty2'" /dev/null >/dev/null 2>&1
  check "list default is claude" "claude" "$(cat "$T/tty2/.agents/CLIENTS" 2>/dev/null)"
fi
done_
