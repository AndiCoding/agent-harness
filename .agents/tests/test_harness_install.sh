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
extra=$(cd "$T/tgt" && find . -path ./.git -prune -o \( -type f -o -type l \) -print | sed 's#^\./##' | grep -vE '^(AGENTS\.md|CLAUDE\.md|\.gitignore|\.claude/(settings\.json|skills|agents)|\.gemini/settings\.json|\.codex/hooks\.json|REVIEW\.md|\.agents/.*|\.github/(workflows/(ci|release)\.yml|dependabot\.yml)|docs/decisions/0000-template\.md)$')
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
# Code owners and license: CODEOWNERS from the GitHub remote or --owner, never over an existing one; a LICENSE only with --license=mit.
check "no remote: no CODEOWNERS" "" "$([ -f "$T/tgt/.github/CODEOWNERS" ] && echo yes)"
check "no license by default" "" "$([ -f "$T/tgt/LICENSE" ] && echo yes)"
mkdir -p "$T/co" && git -C "$T/co" init -q && git -C "$T/co" remote add origin git@github.com:some-owner/proj.git && git -C "$T/co" config user.name "Test Person"
out=$("$I" "$T/co" --license=mit --no-setup)
contains "codeowners from the remote" "/.agents/ @some-owner" "$(cat "$T/co/.github/CODEOWNERS")"
contains "license holder and year" "Copyright (c) $(date +%Y) Test Person" "$(cat "$T/co/LICENSE")"
contains "license text" "Permission is hereby granted" "$(cat "$T/co/LICENSE")"
contains "branch rule hint" "review from code owners" "$out"
mkdir -p "$T/co2/.github" && git -C "$T/co2" init -q && echo "* @me" > "$T/co2/.github/CODEOWNERS" && echo mine > "$T/co2/LICENSE"
"$I" "$T/co2" --owner=@other --license=mit --no-setup >/dev/null
check "own CODEOWNERS kept" "* @me" "$(cat "$T/co2/.github/CODEOWNERS")"
check "own LICENSE kept" "mine" "$(cat "$T/co2/LICENSE")"
mkdir -p "$T/co3" && git -C "$T/co3" init -q && "$I" "$T/co3" --owner=someone --no-setup >/dev/null
contains "codeowners from --owner" "/.github/ @someone" "$(cat "$T/co3/.github/CODEOWNERS")"
check "unknown license" "USAGE" "$("$I" "$T/co3" --license=gpl | tail -n1 | cut -d' ' -f2)"
mkdir -p "$T/co4" && git -C "$T/co4" init -q && git -C "$T/co4" remote add origin https://github.com/some-owner/proj && "$I" "$T/co4" --mode=ignore --no-setup >/dev/null
check "ignore mode writes no CODEOWNERS" "" "$([ -f "$T/co4/.github/CODEOWNERS" ] && echo yes)"
# REVIEW.md: a starting point in the repo root; an existing one is kept; grader and gate-review point to it.
contains "REVIEW.md installed" "## Blocking" "$(cat "$T/tgt/REVIEW.md")"
mkdir -p "$T/rv" && git -C "$T/rv" init -q && echo "my rules" > "$T/rv/REVIEW.md" && "$I" "$T/rv" --no-setup >/dev/null
check "own REVIEW.md kept" "my rules" "$(cat "$T/rv/REVIEW.md")"
check "ignore mode writes no REVIEW.md" "" "$([ -f "$T/co4/REVIEW.md" ] && echo yes)"
for f in .agents/agents/grader.md .agents/skills/gate-review/SKILL.md; do contains "$f points to REVIEW.md" "REVIEW.md" "$(cat "$SRC/$f")"; done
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
# setup's offer of edit rules for linked notes folders shows on install and on upgrade
mkdir -p "$T/ln" "$T/lnotes/.keep" && git -C "$T/ln" init -q && mkdir -p "$T/ln/.agents" && ln -s "$T/lnotes" "$T/ln/.agents/work"
export HARNESS_SETUP_NO_SELFTEST=1
contains "install shows the offer" "setup   notes" "$("$I" "$T/ln")"
printf '0.0.1\n' > "$T/ln/.agents/VERSION"
contains "upgrade shows the offer" "setup   notes" "$("$I" "$T/ln" --upgrade)"
# Skills, agents and templates you edited survive an upgrade: kept with a .new when the harness version changed, silent when it did not.
mkdir -p "$T/ed" && git -C "$T/ed" init -q && "$I" "$T/ed" --no-setup >/dev/null
S=.agents/skills/checks/SKILL.md; D=.agents/skills/design/SKILL.md; G=.agents/agents/scout.md
base() { (cd "$T/ed" && printf '%s %s\n' "$(git hash-object "$1")" "$1"); }
rebase_() { grep -v " $1\$" "$T/ed/.agents/BASELINE" > "$T/b"; { cat "$T/b"; base "$1"; } > "$T/ed/.agents/BASELINE"; } # the file as it is now is what an older version installed
echo "| my-script | OK | mine |" >> "$T/ed/$S"
out=$("$I" "$T/ed" --upgrade --no-setup)
check "edited skill, same harness version: up to date" "OK_UP_TO_DATE" "$(printf '%s\n' "$out" | tail -n1 | cut -d' ' -f2)"
check "edited skill, same harness version: no .new" "" "$([ -f "$T/ed/$S.new" ] && echo yes)"
for f in "$S" "$D" "$G"; do echo "older harness text" > "$T/ed/$f"; rebase_ "$f"; done
echo "my step" >> "$T/ed/$S"; echo "0.0.1" > "$T/ed/.agents/VERSION"
contains "dry run names the kept skill" "kept    $S -> $S.new" "$("$I" "$T/ed" --upgrade --dry-run)"
out=$("$I" "$T/ed" --upgrade --no-setup)
contains "edited skill kept" "my step" "$(cat "$T/ed/$S")"
check "harness skill beside it" "yes" "$(cmp -s "$SRC/$S" "$T/ed/$S.new" && echo yes)"
contains "edited skill in the summary" "1 to merge by hand: $S.new" "$out"
check "untouched skill updated" "yes" "$(cmp -s "$SRC/$D" "$T/ed/$D" && echo yes)"
check "untouched agent updated" "yes" "$(cmp -s "$SRC/$G" "$T/ed/$G" && echo yes)"
rm "$T/ed/$S.new"; "$I" "$T/ed" --upgrade --no-setup >/dev/null
check "merged once, not offered again" "" "$([ -f "$T/ed/$S.new" ] && echo yes)"
# Installed before BASELINE existed: the checksums of the old releases decide; an unknown version keeps the file.
rm "$T/ed/.agents/BASELINE"; echo "0.0.1" > "$T/ed/.agents/VERSION"
"$I" "$T/ed" --upgrade --no-setup >/dev/null; contains "unknown baseline keeps the edit" "my step" "$(cat "$T/ed/$S")"
mkdir -p "$T/pkg" && cp -R "$SRC/.agents" "$SRC/AGENTS.md" "$T/pkg/" && rm -rf "$T/pkg/.agents/work" "$T/ed/.agents/BASELINE" "$T/ed/$S.new"
for f in "$S" "$G"; do echo "text of 0.0.9" > "$T/ed/$f"; done
echo "$(cd "$T/ed" && git hash-object "$G") $G 0.0.8 0.0.9" > "$T/pkg/.agents/released.txt"; echo "$(cd "$T/ed" && git hash-object "$S") $S 0.0.9" >> "$T/pkg/.agents/released.txt"
echo "my step" >> "$T/ed/$S"; echo "0.0.9" > "$T/ed/.agents/VERSION"
"$T/pkg/.agents/bin/harness-install" "$T/ed" --upgrade --no-setup >/dev/null 2>&1
check "old release, untouched agent updated" "yes" "$(cmp -s "$SRC/$G" "$T/ed/$G" && echo yes)"
contains "old release, edited skill kept" "my step" "$(cat "$T/ed/$S")"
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
