#!/usr/bin/env bash
# bin/repair + agents + session-start health line: each broken state is found, fixed and clean on a second run; nothing of yours is overwritten.
. "$(dirname "$0")/lib.sh"; mkrepo; copy_clients
[ -x "$SRC/.agents/bin/repair" ] || { echo "skip"; exit 0; }
echo claude,gemini > .agents/CLIENTS; .agents/setup --quick >/dev/null 2>&1
cp .claude/settings.json ../settings.ok
FROM=""
r() { .agents/bin/repair $FROM "$@" 2>&1; }
last() { printf '%s\n' "$1" | tail -n1 | cut -d' ' -f2; }
check "healthy" "OK_HEALTHY" "$(last "$(r --dry-run)")"
check "session start silent" "no" "$(hook session-context.sh '{"source":"startup"}' | grep -q 'Protection may be off' && echo yes || echo no)"
out=$(r --check); rc=$?; check "--check healthy exits 0" "STATUS: HEALTHY 0" "$out $rc"
git config --unset core.hooksPath; r --check >/dev/null; check "--check with a problem exits non-zero" 1 "$?"; git config core.hooksPath .agents/githooks
# --remote asks GitHub (a fake gh here) whether the default branch is protected; without it nothing is asked.
mkdir -p "$T/fakebin"; cat > "$T/fakebin/gh" <<'EOF'
#!/usr/bin/env bash
case "$2" in
  repos/o/r) j='{"default_branch":"main"}' ;;
  repos/o/r/rules/branches/main) j=$(cat "$FAKE_RULES") ;;
  repos/o/r/branches/main) j="{\"protected\":${FAKE_PROT:-false}}" ;;
  *) exit 1 ;;
esac
printf '%s' "$j" | jq -r "$4"
EOF
chmod +x "$T/fakebin/gh"; export FAKE_RULES="$T/rules.json"; echo '[]' > "$FAKE_RULES"
g() { PATH="$T/fakebin:$PATH" r --remote "$@"; }
contains "no origin: a note, not a problem" "GitHub not checked: origin is not a GitHub repository" "$(g --dry-run)"
check "no origin: still healthy" "OK_HEALTHY" "$(last "$(g --dry-run)")"
git remote add origin https://github.com/o/r.git
out=$(g --dry-run); contains "unprotected main is found" "main on GitHub has no protection" "$out"; check "unprotected: counted" "OK_DRY_RUN" "$(last "$out")"
check "unprotected: repair cannot fix it" "PROBLEMS" "$(last "$(g)")"
check "not asked without --remote" "OK_HEALTHY" "$(last "$(r --dry-run)")"
contains "classic protection is a note" "classic branch protection" "$(FAKE_PROT=true g --dry-run)"
echo '[{"type":"deletion"},{"type":"pull_request"}]' > "$FAKE_RULES"
contains "missing required check" "does not require the ci 'commit' check" "$(g --dry-run)"
echo '[{"type":"required_status_checks","parameters":{"required_status_checks":[{"context":"commit"}]}}]' > "$FAKE_RULES"
contains "missing pull request rule" "does not require a pull request" "$(g --dry-run)"
echo '[{"type":"pull_request"},{"type":"required_status_checks","parameters":{"required_status_checks":[{"context":"commit"},{"context":"pr-title"}]}}]' > "$FAKE_RULES"
check "protected main is healthy" "OK_HEALTHY" "$(last "$(g --dry-run)")"
git remote remove origin
# each state: break, dry run finds it and changes nothing, repair fixes it, second run clean
state() { # name break-cmd restored-test
  eval "$2"
  out=$(r --dry-run); check "$1 found" "OK_DRY_RUN" "$(last "$out")"
  eval "$2" >/dev/null 2>&1; check "$1 dry run changed nothing" "OK_DRY_RUN" "$(last "$(r --dry-run)")"
  out=$(r); check "$1 repaired" "OK_REPAIRED" "$(last "$out")"
  contains "$1 explained" "found" "$out"; contains "$1 fixed line" "fixed" "$out"
  check "$1 clean again" "OK_HEALTHY" "$(last "$(r)")"
}
state "not executable" 'chmod -x .agents/bin/help'
state "hooks path off" 'git config --unset core.hooksPath'
state "broken link" 'rm .claude/skills'
FROM="--from $SRC"
state "missing harness file" 'rm .agents/bin/help'
check "restored content" "yes" "$(cmp -s .agents/bin/help "$SRC/.agents/bin/help" && echo yes)"
state "missing hook file" 'rm .agents/hooks/format.sh'
# customized files are kept, never overwritten
echo "# mine" >> .agents/bin/lint; cp .agents/bin/lint ../lint.mine; cp .claude/settings.json ../settings.mine
check "customized script: healthy" "OK_HEALTHY" "$(last "$(r)")"
check "customized script kept" "yes" "$(cmp -s .agents/bin/lint ../lint.mine && echo yes)"
cp "$SRC/.agents/bin/lint" .agents/bin/lint
# a hook the settings do not run: needs you, the package's settings land beside yours as .new
jq 'del(.hooks.PostToolUse[] | select(.hooks[0].command | endswith("delegation-nudge.sh")))' .claude/settings.json > x && mv x .claude/settings.json; cp .claude/settings.json ../settings.mine
out=$(r --dry-run); contains "unwired found" "hook not wired in the Claude settings: .agents/hooks/delegation-nudge.sh" "$out"
check "unwired dry run" "OK_DRY_RUN" "$(last "$out")"; check "dry run wrote no .new" "no" "$([ -f .claude/settings.json.new ] && echo yes || echo no)"
out=$(r); check "unwired needs you" "PROBLEMS" "$(last "$out")"
check "settings untouched" "yes" "$(cmp -s .claude/settings.json ../settings.mine && echo yes)"
[ ! -f "$SRC/.claude/settings.json" ] || check "settings .new written" "yes" "$([ -f .claude/settings.json.new ] && echo yes)"
check "unwired offline" "PROBLEMS" "$(last "$(FROM= r)")"
check "unwired found from another folder" "1" "$(cd "$T" && FROM= "$T/repo/.agents/bin/repair" --dry-run "$T/repo" | grep -c 'found   hook not wired.*delegation-nudge')"
rm -f .claude/settings.json.new; cp ../settings.ok .claude/settings.json
check "healthy from another folder" "STATUS: HEALTHY" "$(cd "$T" && "$T/repo/.agents/bin/repair" --check "$T/repo")"
# the session-start line
jq 'del(.hooks.PostToolUse[] | select(.hooks[0].command | endswith("delegation-nudge.sh")))' .claude/settings.json > x && mv x .claude/settings.json
contains "session start warns" "Protection may be off" "$(hook session-context.sh '{"source":"startup"}')"
contains "warning is visible to the user" "systemMessage" "$(hook session-context.sh '{"source":"startup"}')"
cp ../settings.ok .claude/settings.json
# version mismatch, invalid JSON, leftovers
echo "0.0.1" > .agents/VERSION
out=$(r); check "version mismatch" "VERSION_MISMATCH" "$(last "$out")"; contains "pinned command" "#v0.0.1 repair" "$out"
cp "$SRC/.agents/VERSION" .agents/VERSION
echo '{' > .agents/harness.json.bad; cp .agents/harness.json ../h.ok; cp .agents/harness.json.bad .agents/harness.json
out=$(r); check "invalid json reported" "PROBLEMS" "$(last "$out")"; contains "json named" "invalid JSON in .agents/harness.json" "$out"
check "invalid json untouched" "{" "$(cat .agents/harness.json)"
cp ../h.ok .agents/harness.json; rm .agents/harness.json.bad
echo claude > .agents/CLIENTS
[ -f .gemini/settings.json ] || { mkdir -p .gemini; echo '{}' > .gemini/settings.json; }
out=$(r); contains "leftover listed" "note    .gemini/settings.json is left over from gemini" "$out"
check "leftover kept" "yes" "$([ -f .gemini/settings.json ] && echo yes)"
# agents + the npx CLI
C="$SRC/bin/agent-harness.js"
if [ -f "$C" ] && command -v node >/dev/null 2>&1; then
  git init -q "$T/p"; "$SRC/.agents/bin/harness-install" "$T/p" --agents=claude,gemini --no-setup >/dev/null
  check "agents shows" "OK_AGENTS" "$(node "$C" agents "$T/p" | tail -n1 | cut -d' ' -f2)"
  check "agents switches" "OK_MIGRATED" "$(node "$C" agents claude "$T/p" | tail -n1 | cut -d' ' -f2)"
  check "agents selection saved" "claude" "$(cat "$T/p/.agents/CLIENTS")"
  check "cli repair dry run" "OK_HEALTHY" "$(cd "$T/p" && node "$C" repair --dry-run | tail -n1 | cut -d' ' -f2)"
  check "cli repair bad flag" "USAGE" "$(node "$C" repair --force "$T/p" | tail -n1 | cut -d' ' -f2)"
fi
done_
