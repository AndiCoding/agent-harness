#!/usr/bin/env bash
# bin/harness-install: fresh install, re-run is a no-op, project-owned files get a .new, never overwritten.
. "$(dirname "$0")/lib.sh"
[ -f "$SRC/AGENTS.md" ] && [ -x "$SRC/.agents/bin/harness-install" ] || { echo "skip: run from the template repo"; exit 0; }
I="$SRC/.agents/bin/harness-install"
mkdir -p "$T/tgt" && git -C "$T/tgt" init -q
check "not a dir" "2" "$("$I" "$T/nope" >/dev/null; echo $?)"
mkdir -p "$T/plain"; check "not a repo" "NOT_A_REPO" "$("$I" "$T/plain" | tail -n1 | cut -d' ' -f2)"
check "dry run" "OK_DRY_RUN" "$("$I" "$T/tgt" --dry-run | tail -n1 | cut -d' ' -f2)"
check "dry run wrote nothing" "no" "$([ -f "$T/tgt/AGENTS.md" ] && echo yes || echo no)"
check "install" "OK_INSTALLED" "$("$I" "$T/tgt" | tail -n1 | cut -d' ' -f2)"
for f in README.md LICENSE CONTRIBUTING.md package.json bin docs/guide.md .github/CODEOWNERS .git/info/exclude.bak; do
  [ -e "$T/tgt/$f" ] && { echo "  template-only file installed: $f"; FAILS=$((FAILS + 1)); }
done
extra=$(cd "$T/tgt" && find . -path ./.git -prune -o \( -type f -o -type l \) -print | sed 's#^\./##' | grep -vE '^(AGENTS\.md|CLAUDE\.md|\.gitignore|\.claude/(settings\.json|skills|agents)|\.gemini/settings\.json|\.codex/hooks\.json|\.agents/.*|\.github/(workflows/.*|dependabot\.yml)|docs/decisions/.*)$')
check "only harness files" "" "$extra"
check "dependabot generated" "yes" "$(grep -q 'package-ecosystem: github-actions' "$T/tgt/.github/dependabot.yml" && echo yes)"
mkdir -p "$T/st" && git -C "$T/st" init -q && echo '{"scripts":{"test":"jest"}}' > "$T/st/package.json" && touch "$T/st/go.mod"
out=$("$I" "$T/st" --no-setup)
contains "detect line" "npm go" "$(printf "%s" "$out" | grep "^detect")"
check "stack check added" "npm test --silent" "$(jq -r '.checks["npm-test"].cmd' "$T/st/.agents/harness.json")"
check "stack in dependabot" "yes" "$(grep -q 'package-ecosystem: gomod' "$T/st/.github/dependabot.yml" && echo yes)"
echo "# mine" > "$T/st2.yml"; mkdir -p "$T/st2/.github" && git -C "$T/st2" init -q && cp "$T/st2.yml" "$T/st2/.github/dependabot.yml"
"$I" "$T/st2" --no-setup >/dev/null
check "own dependabot kept" "# mine" "$(cat "$T/st2/.github/dependabot.yml")"
check "dependabot .new" "yes" "$([ -f "$T/st2/.github/dependabot.yml.new" ] && echo yes)"
# A first install is for Claude only; the other agents come with --agents.
check "default agents" "claude" "$(cat "$T/tgt/.agents/CLIENTS")"
for c in $(avail_clients); do
  case "$c" in claude) check "claude shim installed" "yes" "$([ -f "$T/tgt/$(marker $c)" ] && echo yes)" ;;
    *) check "$c shim not installed by default" "" "$([ -f "$T/tgt/$(marker $c)" ] && echo yes)" ;; esac
done
mkdir -p "$T/all" && git -C "$T/all" init -q
"$I" "$T/all" --agents=claude,codex,gemini,antigravity --no-setup >/dev/null
for c in $(avail_clients); do check "$c shim installed when named" "yes" "$([ -f "$T/all/$(marker $c)" ] && echo yes)"; done
# A repo installed before .agents/CLIENTS existed keeps all four.
rm "$T/all/.agents/CLIENTS"; "$I" "$T/all" --upgrade --no-setup >/dev/null
check "old install keeps all agents" "antigravity,claude,codex,gemini" "$(cat "$T/all/.agents/CLIENTS")"
[ -f "$SRC/CLAUDE.md" ] && check "skills link" "../.agents/skills" "$(readlink "$T/tgt/.claude/skills")"
contains "gitignore" ".agents/work/" "$(cat "$T/tgt/.gitignore")"
check "hooksPath set" ".agents/githooks" "$(git -C "$T/tgt" config core.hooksPath)"
check "init again refused" "ALREADY_INSTALLED" "$("$I" "$T/tgt" | tail -n1 | cut -d' ' -f2)"
check "same version" "OK_UP_TO_DATE" "$("$I" "$T/tgt" --upgrade | tail -n1 | cut -d' ' -f2)"
echo "0.0.1" > "$T/tgt/.agents/VERSION"; echo "old" > "$T/tgt/.agents/bin/help"
mkdir -p "$T/tgt/docs/design/X-1"; printf -- '- Mockup: https://claude.ai/artifact/abc\n' > "$T/tgt/docs/design/X-1/brief.md"
check "older needs upgrade" "ALREADY_INSTALLED" "$("$I" "$T/tgt" | tail -n1 | cut -d' ' -f2)"
check "older untouched" "old" "$(cat "$T/tgt/.agents/bin/help")"
out=$("$I" "$T/tgt" --upgrade)
contains "upgrade summary counts" "2 updated" "$out"
contains "upgraded status" "STATUS: OK_UPGRADED 0.0.1" "$out"
contains "upgrade lists unexported artifact" "design  export https://claude.ai/artifact/abc in docs/design/X-1/brief.md has no exported copy" "$out"
check "upgrade moves nothing" "yes" "$([ -f "$T/tgt/docs/design/X-1/brief.md" ] && echo yes)"
check "upgraded" "$(cat "$SRC/.agents/VERSION")" "$(cat "$T/tgt/.agents/VERSION")"
check "harness file updated" "yes" "$(cmp -s "$SRC/.agents/bin/help" "$T/tgt/.agents/bin/help" && echo yes)"
echo "99.0.0" > "$T/tgt/.agents/VERSION"
check "target newer" "TARGET_NEWER" "$("$I" "$T/tgt" --upgrade | tail -n1 | cut -d' ' -f2)"
cp "$SRC/.agents/VERSION" "$T/tgt/.agents/VERSION"
echo "# mine" > "$T/tgt/AGENTS.md"
out=$("$I" "$T/tgt" --upgrade)
check "owned kept" "OK_WITH_NEW" "$(printf '%s\n' "$out" | tail -n1 | cut -d' ' -f2)"
contains "upgrade summary" "1 to merge by hand: AGENTS.md.new" "$out"
check "not overwritten" "# mine" "$(cat "$T/tgt/AGENTS.md")"
check ".new written" "yes" "$([ -f "$T/tgt/AGENTS.md.new" ] && echo yes)"
# foreign setup: its own .claude/settings.json, CLAUDE.md, skills folder and husky hooks
mkdir -p "$T/f/.claude/skills/x" "$T/f/.husky" && git -C "$T/f" init -q
echo '{"mine":1}' > "$T/f/.claude/settings.json"; echo "# theirs" > "$T/f/CLAUDE.md"
mkdir -p "$T/f/.agents/skills/handoff"; echo theirs > "$T/f/.agents/skills/handoff/SKILL.md"
out=$("$I" "$T/f")
check "foreign status" "OK_WITH_NEW" "$(printf '%s' "$out" | tail -n1 | cut -d' ' -f2)"
check "settings kept" '{"mine":1}' "$(cat "$T/f/.claude/settings.json")"
check "CLAUDE.md kept" "# theirs" "$(cat "$T/f/CLAUDE.md")"
check "foreign skill kept" "theirs" "$(cat "$T/f/.agents/skills/handoff/SKILL.md")"
check "skill .new" "yes" "$([ -f "$T/f/.agents/skills/handoff/SKILL.md.new" ] && echo yes)"
check "skills folder kept" "yes" "$([ -d "$T/f/.claude/skills/x" ] && echo yes)"
check "husky hooks kept" "" "$(git -C "$T/f" config core.hooksPath)"
contains "husky reported" "another setup is active (.husky)" "$out"
done_
