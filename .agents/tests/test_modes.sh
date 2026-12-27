#!/usr/bin/env bash
# harness-install --mode: committed / ignore / standard, and migrating between them.
. "$(dirname "$0")/lib.sh"
[ -f "$SRC/CLAUDE.md" ] && [ -f "$SRC/.claude/settings.json" ] || { echo "skip: run from the template repo"; exit 0; }
I="$SRC/.agents/bin/harness-install"
new() { rm -rf "$T/$1"; git init -q "$T/$1"; git -C "$T/$1" config user.email t@example.com; git -C "$T/$1" config user.name t; }
st() { "$I" "$@" | tail -n1 | cut -d' ' -f2; }
# ignore: nothing shows up in git status, hooks in settings.local.json, no CI files
new ig
check "ignore install" "OK_INSTALLED" "$(st "$T/ig" --mode=ignore)"
check "git sees nothing" "" "$(git -C "$T/ig" status --porcelain)"
check "local settings" "yes" "$([ -f "$T/ig/.claude/settings.local.json" ] && [ ! -f "$T/ig/.claude/settings.json" ] && echo yes)"
check "no CI" "no" "$([ -d "$T/ig/.github" ] && echo yes || echo no)"
check "mode file" "ignore" "$(cat "$T/ig/.agents/MODE")"
check "hooks active" ".agents/githooks" "$(git -C "$T/ig" config core.hooksPath)"
# ignore keeps a teammate's tracked AGENTS.md and excludes only what it created
new ig2; echo "# team" > "$T/ig2/AGENTS.md"; git -C "$T/ig2" add AGENTS.md; git -C "$T/ig2" commit -qm "docs: team"
"$I" "$T/ig2" --mode=ignore >/dev/null
check "team file kept" "# team" "$(cat "$T/ig2/AGENTS.md")"
check "only untracked .new hidden" "" "$(git -C "$T/ig2" status --porcelain)"
# worktrees in ignore mode get their own copy
git -C "$T/ig2" commit -q --allow-empty -m "chore: x"
d=$(cd "$T/ig2" && .agents/bin/git-task start feat/ABC-1-x | tail -n1 | cut -d' ' -f3)
check "worktree has harness" "yes" "$([ -x "$d/.agents/bin/check" ] && [ -L "$d/.claude/skills" ] && echo yes)"
# standard: real copies, in sync, committed
new sd
check "standard install" "OK_INSTALLED" "$(st "$T/sd" --mode=standard)"
check "skills is a copy" "yes" "$([ -d "$T/sd/.claude/skills" ] && [ ! -L "$T/sd/.claude/skills" ] && [ -f "$T/sd/.claude/skills/.harness-copy" ] && echo yes)"
echo changed >> "$T/sd/.agents/skills/git/SKILL.md"
contains "lint sees drift" "out of sync" "$(cd "$T/sd" && .agents/bin/lint)"
(cd "$T/sd" && .agents/setup --quick >/dev/null)
check "setup resyncs" "yes" "$(cmp -s "$T/sd/.agents/skills/git/SKILL.md" "$T/sd/.claude/skills/git/SKILL.md" && echo yes)"
# migrate standard -> committed -> ignore -> committed
check "to committed" "OK_MIGRATED" "$(st "$T/sd" --mode=committed)"
check "copy became link" "../.agents/skills" "$(readlink "$T/sd/.claude/skills")"
check "to ignore" "OK_MIGRATED" "$(st "$T/sd" --mode=ignore)"
contains "excluded" "/.agents/" "$(cat "$T/sd/.git/info/exclude")"
check "back to committed" "OK_MIGRATED" "$(st "$T/sd" --mode=committed)"
check "exclude block gone" "no" "$(grep -q 'agent-harness' "$T/sd/.git/info/exclude" && echo yes || echo no)"
check "settings moved back" "yes" "$([ -f "$T/sd/.claude/settings.json" ] && [ ! -f "$T/sd/.claude/settings.local.json" ] && echo yes)"
check "bad mode" "USAGE" "$(st "$T/sd" --mode=weird)"
rm -rf "$T"/*-worktrees
done_
