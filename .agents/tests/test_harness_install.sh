#!/usr/bin/env bash
# bin/harness-install: fresh install, re-run is a no-op, project-owned files get a .new, never overwritten.
. "$(dirname "$0")/lib.sh"
[ -f "$SRC/CLAUDE.md" ] || { echo "skip: run from the template repo"; exit 0; }
I="$SRC/.agents/bin/harness-install"
mkdir -p "$T/tgt" && git -C "$T/tgt" init -q
check "not a dir" "2" "$("$I" "$T/nope" >/dev/null; echo $?)"
mkdir -p "$T/plain"; check "not a repo" "NOT_A_REPO" "$("$I" "$T/plain" | tail -n1 | cut -d' ' -f2)"
check "dry run" "OK_DRY_RUN" "$("$I" "$T/tgt" --dry-run | tail -n1 | cut -d' ' -f2)"
check "dry run wrote nothing" "no" "$([ -f "$T/tgt/AGENTS.md" ] && echo yes || echo no)"
check "install" "OK_INSTALLED" "$("$I" "$T/tgt" | tail -n1 | cut -d' ' -f2)"
check "skills link" "../.agents/skills" "$(readlink "$T/tgt/.claude/skills")"
contains "gitignore" ".agents/work/" "$(cat "$T/tgt/.gitignore")"
check "hooksPath set" ".agents/githooks" "$(git -C "$T/tgt" config core.hooksPath)"
check "re-run no-op" "STATUS: OK_INSTALLED 0" "$("$I" "$T/tgt" | tail -n1)"
echo "# mine" > "$T/tgt/AGENTS.md"
check "owned kept" "OK_WITH_NEW" "$("$I" "$T/tgt" | tail -n1 | cut -d' ' -f2)"
check "not overwritten" "# mine" "$(cat "$T/tgt/AGENTS.md")"
check ".new written" "yes" "$([ -f "$T/tgt/AGENTS.md.new" ] && echo yes)"
done_
