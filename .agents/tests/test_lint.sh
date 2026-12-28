#!/usr/bin/env bash
# bin/lint: passes on the template, catches a missing header and bad JSON.
. "$(dirname "$0")/lib.sh"; mkrepo
copy_clients
check "template clean" "STATUS: OK" "$(.agents/bin/lint | tail -n1)"
printf '#!/usr/bin/env bash\necho hi\n' > .agents/bin/nohdr; chmod +x .agents/bin/nohdr
contains "missing header" "missing '# usage:' header" "$(.agents/bin/lint)"
rm .agents/bin/nohdr; mkdir -p .gemini; echo '{' > .gemini/settings.json
contains "bad json" "invalid JSON: .gemini/settings.json" "$(.agents/bin/lint)"
rm -f .gemini/settings.json
# Where a bash 3 exists (macOS /bin/bash) every harness script must parse with it. A fake one covers Linux.
cat > "$T/bash3" <<'EOF'
#!/usr/bin/env bash
[ "$1" = -c ] && { echo "${FAKE_VER:-3.2.57(1)-release}"; exit 0; }
! grep -q '^# NOT3' "$2"
EOF
chmod +x "$T/bash3"
printf '#!/usr/bin/env bash\n# NOT3\n' > .agents/tests/zz.sh; chmod +x .agents/tests/zz.sh
contains "bash 3 parse error is found" "syntax error under bash 3: .agents/tests/zz.sh" "$(BASH3="$T/bash3" .agents/bin/lint)"
check "a newer bash in that place is not asked" "STATUS: OK" "$(FAKE_VER=5.2.0 BASH3="$T/bash3" .agents/bin/lint | tail -n1)"
check "no bash 3 at all is harmless" "STATUS: OK" "$(BASH3="$T/none" .agents/bin/lint | tail -n1)"
case "$(/bin/bash -c 'echo $BASH_VERSION' 2>/dev/null)" in
  3.*) printf '#!/usr/bin/env bash\nx=$(case a in a) echo ;; esac)\n' > .agents/tests/zz.sh
    # reported as "under bash 3" only when the bash on PATH is newer
    check "the real bash 3 is used by default" "1" "$(.agents/bin/lint | grep -c '^syntax error.*: \.agents/tests/zz\.sh')" ;;
esac
rm .agents/tests/zz.sh
# With shellcheck (a fake one here) an error is reported every time, a clean file is not read again until it changes, and a crash is not a pass.
mkdir -p "$T/sc"; cat > "$T/sc/shellcheck" <<'EOF'
#!/usr/bin/env bash
[ "$1" = --version ] && { echo "version: 1"; exit 0; }
[ -e "$SC_LOG.crash" ] && exit 2
rc=0; for f in "$@"; do [ -f "$f" ] || continue; echo "$f" >> "$SC_LOG"; grep -q "^# BROKEN" "$f" && { echo "$f:1:1: error: broken [SC1]"; rc=1; }; done; exit $rc
EOF
chmod +x "$T/sc/shellcheck"; export SC_LOG="$T/sc.log"
sl() { : > "$SC_LOG"; PATH="$T/sc:$PATH" SHELLCHECK_SEEN="$T/seen" .agents/bin/lint; }
cp .agents/bin/help ../help.ok; echo "# BROKEN" >> .agents/bin/help
contains "shellcheck error" "shellcheck errors: .agents/bin/help" "$(sl)"
contains "shellcheck error again" "shellcheck errors: .agents/bin/help" "$(sl)"
cp ../help.ok .agents/bin/help; : > "$SC_LOG.crash"
contains "shellcheck crash is a problem" "shellcheck did not run" "$(sl)"; rm "$SC_LOG.crash"
check "fixed: clean" "STATUS: OK" "$(sl | tail -n1)"
sl >/dev/null; check "clean files are not read again" "" "$(cat "$SC_LOG")"
echo "# BROKEN" >> .agents/bin/help
contains "a changed file is read again" "shellcheck errors: .agents/bin/help" "$(sl)"; check "only that file" ".agents/bin/help" "$(cat "$SC_LOG")"
cp ../help.ok .agents/bin/help
# A test skip added since the branch point fails lint; an explained one, old ones and Markdown do not.
git add -A >/dev/null; git commit -q -m "chore: init"
mkdir -p src; printf '@Test fun a() {}\n' > src/ATest.kt; git add -A >/dev/null; git commit -q -m "test: a"
mkdir -p src; echo 'process.exit(0);' > src/end.js; git add -A >/dev/null
check "no skip: clean, and exit( is not xit(" "STATUS: OK" "$(.agents/bin/lint | tail -n1)"
printf '@Ignore @Test fun a() {}\n' > src/ATest.kt
contains "new skip is found" "new test skip (@Ignore) in src/ATest.kt" "$(.agents/bin/lint)"
git add -A >/dev/null; git commit -q -m "test: skip a"
check "committed skip on main is old" "STATUS: OK" "$(.agents/bin/lint | tail -n1)"
git switch -q -c feat/ABC-1-x; printf 'it.skip("b", () => {})\n' > src/b.test.js; git add -A >/dev/null; git commit -q -m "test: b"
contains "skip committed on a branch is found" "new test skip (it.skip() in src/b.test.js" "$(.agents/bin/lint)"
printf 'it.skip("b", () => {}) // skip-ok: needs a Mac\n' > src/b.test.js
check "explained skip passes" "STATUS: OK" "$(.agents/bin/lint | tail -n1)"
printf 'Use @Ignore sparingly\n' > NOTES.md
check "markdown is not a test" "STATUS: OK" "$(.agents/bin/lint | tail -n1)"
jq '.skipMarkers = ["SKIPME"]' .agents/harness.json > x && mv x .agents/harness.json; printf 'SKIPME\n' > src/c.txt; git add src/c.txt
contains "own marker list" "new test skip (SKIPME) in src/c.txt" "$(.agents/bin/lint)"
jq '.skipMarkers = []' .agents/harness.json > x && mv x .agents/harness.json
check "empty list turns it off" "STATUS: OK" "$(.agents/bin/lint | tail -n1)"
rm -f src/c.txt NOTES.md; git switch -q main 2>/dev/null
v=$(cat .agents/VERSION)
check "tag matches" "STATUS: OK" "$(RELEASE_TAG=v$v .agents/bin/lint | tail -n1)"
contains "tag mismatch" "tag v9.9.9 != .agents/VERSION" "$(RELEASE_TAG=v9.9.9 .agents/bin/lint)"
# An npm project's .gitignore gets the harness lines, except in ignore mode, which leaves that file alone.
if [ ! -f package.json ]; then
  echo '{"name":"x"}' > package.json; echo node_modules > .gitignore
  contains "npm project without the harness lines" ".gitignore differs" "$(.agents/bin/lint)"
  echo ignore > .agents/MODE; check "hidden npm project keeps its own .gitignore" "STATUS: OK" "$(.agents/bin/lint | tail -n1)"
  rm package.json .gitignore .agents/MODE
fi
if [ -f package.json ]; then jq '.version = "9.9.9"' package.json > x && mv x package.json; contains "package.json mismatch" "package.json version != .agents/VERSION" "$(.agents/bin/lint)"; fi
done_
