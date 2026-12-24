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
# A test skip added since the branch point fails lint; an explained one, old ones and Markdown do not.
git add -A >/dev/null; git commit -q -m "chore: init"
mkdir -p src; printf '@Test fun a() {}\n' > src/ATest.kt; git add -A >/dev/null; git commit -q -m "test: a"
check "no skip: clean" "STATUS: OK" "$(.agents/bin/lint | tail -n1)"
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
if [ -f package.json ]; then jq '.version = "9.9.9"' package.json > x && mv x package.json; contains "package.json mismatch" "package.json version != .agents/VERSION" "$(.agents/bin/lint)"; fi
done_
