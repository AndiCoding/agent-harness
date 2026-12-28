#!/usr/bin/env bash
# bin/review and what calls it: risk from the files, a review counts only for the code it read, git-task pr and gate 5 refuse without it.
. "$(dirname "$0")/lib.sh"; mkrepo; unset HARNESS_ROOT
jq '.review = {require:"on",high:["src/fares/*","docs/openapi.yaml"],low:["src/theme/*"]} | .lane.fastMaxFiles = 3 | .lane.fastMaxLines = 20' .agents/harness.json > x && mv x .agents/harness.json
printf '.agents/work/\n.claude/worktrees/\n' > .gitignore; mkdir src; echo a > src/a.kt
git add -A >/dev/null; git commit -q -m "chore: init"
rv() { .agents/bin/review "$@" | tail -n 1; }
risk() { .agents/bin/review id | tail -n 1 | sed 's/^STATUS: OK //'; }
put() { mkdir -p "$(dirname "$1")"; printf '%s\n' "${2:-x}" > "$1"; git add -A; git commit -q -m "feat: x"; }
N=0; fresh() { N=$((N + 1)); git switch -q -c "feat/case$N" main; } # each case has a branch of its own
passed() { local f; mkdir -p "$d"; for f in "$@"; do { echo "VERDICT: PASS"; .agents/bin/review id | sed -n 1p; } > "$d/$f"; done; }

# the risk comes from the files
fresh; check "nothing changed" "low" "$(risk)"
put README.md; put docs/api/auth.md; check "only notes" "low" "$(risk)"
while read -r want f; do fresh; put "$f"; check "$f" "$want" "$(risk)"; done <<'F'
low src/List.kt
low src/AuthorName.kt
low src/theme/LoginColors.kt
low src/LoginScreenTest.kt
low src/LoginScreen.spec.ts
low src/keychain/Icon.svg
low src/DesignTokens.kt
normal .agents/skills/git/extra.md
normal AGENTS.md
high docs/openapi.yaml
high openapi/spec.yaml
high src/TokenStore.kt
high src/authservice.go
high firestore.rules
high .env.production
high src/Login"Q.kt
high src/Login ål.kt
high src/LoginScreen.kt
high src/OAuthClient.kt
high src/JWTService.kt
high src/user/SignIn.kt
high src/PaymentRow.kt
high db/migrations/001.sql
high src/APIClient.kt
high src/fares/Table.kt
high .agents/hooks/mine.sh
high .github/workflows/ci.yml
F
fresh; git mv .agents/hooks/guard-write.sh old.txt; git commit -qm "chore: x"; check "taking a hook away" "high" "$(risk)"
fresh; d=.agents/work/scratch/feat-case$N; put src/big.kt "$(seq 30)"; check "past the fast lane's limits" "normal" "$(risk)"
check "normal needs a review" "STATUS: NEEDS_REVIEW normal: review.md" "$(rv)"
passed review.md; check "normal reviewed" "STATUS: OK normal" "$(rv)"
# files as a release installed them are not reviewed again; an edited one is
fresh; put .agents/hooks/new.sh; put .agents/BASELINE "$(git hash-object .agents/hooks/new.sh) .agents/hooks/new.sh"
check "as installed" "low" "$(risk)"
put .agents/hooks/new.sh edited; check "installed, then edited" "high" "$(risk)"

# a review covers the code it read
git switch -q -c feat/ABC-4-x main; d=.agents/work/scratch/ABC-4
put src/LoginScreen.kt; check "high needs both" "STATUS: NEEDS_REVIEW high: review.md code-review.md" "$(rv)"
passed review.md; check "code review missing" "STATUS: NEEDS_REVIEW high: code-review.md" "$(rv)"
passed code-review.md; check "both" "STATUS: OK high" "$(rv)"
put NOTES.md; check "a note changes nothing" "STATUS: OK high" "$(rv)"
put src/LoginScreen.kt y; check "newer code" "STATUS: NEEDS_REVIEW high: review.md code-review.md" "$(rv)"
contains "says it is old" "old: $d/review.md covers" "$(.agents/bin/review)"
passed review.md code-review.md
{ echo "VERDICT: FIX"; .agents/bin/review id | sed -n 1p; } > $d/review.md; check "not passed" "STATUS: NEEDS_REVIEW high: review.md" "$(rv)"
passed review.md; printf 'VERDICT: PASS\n' > $d/ui-review.md; check "a sketch's review does not count or block" "STATUS: OK high" "$(rv)"
printf 'VERDICT: BLOCK\n' > $d/ui-review.md; check "a failed sketch blocks" "STATUS: NEEDS_REVIEW high: ui-review.md" "$(rv)"
printf 'VERDICT: PASS\nREVIEWED: 0123 at 1\n' > $d/ui-review.md; check "old review of the screen" "STATUS: NEEDS_REVIEW high: ui-review.md" "$(rv)"
passed ui-review.md
git switch -q main; put src/other.kt; git switch -q feat/ABC-4-x; git merge -q --no-edit main
check "catching up with main keeps it" "STATUS: OK high" "$(rv)"
echo z > src/a.kt; check "no id for uncommitted code" "DIRTY" "$(rv id | cut -d' ' -f2)"; echo a > src/a.kt

# git-task pr: refused without the review, and the files to read go into the body
git init -q --bare "$T/origin.git"; git remote add origin "$T/origin.git"; git push -q origin main 2>/dev/null
mkdir "$T/gh"; cat > "$T/gh/gh" <<EOF
#!/bin/sh
[ "\$2" = create ] || exit 1
while [ \$# -gt 0 ]; do [ "\$1" = --body-file ] && cp "\$2" "$T/sent"; shift; done
echo https://example.test/pr/1
EOF
chmod +x "$T/gh/gh"
pr() { PATH="$T/gh:$PATH" .agents/bin/git-task pr "$@" 2>/dev/null | tail -n 1; }
printf '## What\nLogin\n' > "$T/body.md"
check "reviewed PR" "STATUS: OK_PR_CREATED https://example.test/pr/1" "$(pr 'feat: x' "$T/body.md")"
contains "keeps the body" "Login" "$(cat "$T/sent")"; contains "files to read" "- \`src/LoginScreen.kt\` (login or permissions)" "$(cat "$T/sent")"
echo none > "$T/sent"; pr 'feat: x' >/dev/null; contains "files to read without a body" "## Read these first" "$(cat "$T/sent")"
put src/LoginScreen.kt z; check "PR with an old review" "STATUS: REVIEW NEEDS_REVIEW high: review.md code-review.md ui-review.md" "$(pr 'feat: x')"
contains "gate 5 says the same" "FAIL review old: $d/review.md" "$(.agents/bin/gate-check 5)"

# "approve review" is the user's, and covers only this version
say() { hook new-task-check.sh "$(jq -nc --arg p "$1" --arg d "$PWD" '{prompt:$p,cwd:$d}')"; }
for m in attended unattended; do for c in ".agents/bin/review ok" "cd .agents/bin; bash review ok" ".agents/bin/review ok>/dev/null" ".agents/bin/lane ok plan>x"; do
  check "$m: $c" "deny" "$(HARNESS_MODE=$m; export HARNESS_MODE; decision "$(hook command-policy.sh "$(bashcall "$c")")")"; done; done
case "$(hook command-policy.sh "$(bashcall '.agents/bin/git-task pr "docs: when is a review ok"')")" in *"Only the user"*) check "a title is only text" allowed denied ;; esac
check "without the hooks the script refuses too" "STATUS: NOT_USER nothing recorded" "$(.agents/bin/review ok </dev/null | tail -n 1)"
say 'do not approve the review' >/dev/null; check "not an OK" "NEEDS_REVIEW" "$(rv | cut -d' ' -f2)"
contains "recorded" "review approved by the user" "$(say 'approve review')"
check "accepted" "STATUS: OK high" "$(rv)"
put src/LoginScreen.kt q; check "ends with the next change" "NEEDS_REVIEW" "$(rv | cut -d' ' -f2)"
git switch -q main; git worktree add -q "$T/w" feat/ABC-4-x
contains "from the main checkout" "for feat/ABC-4-x" "$(say 'approve the review')"
check "in the worktree" "STATUS: OK high" "$(cd "$T/w" && .agents/bin/review | tail -n 1)"
contains "nothing to approve" "nothing to approve" "$(say 'approve review')"
# a clone without the base branch must not pass
git clone -q --depth 1 --single-branch --branch feat/ABC-4-x "file://$T/repo" "$T/shallow"
check "no base branch" "STATUS: NO_BASE main" "$(cd "$T/shallow" && .agents/bin/review | tail -n 1)"
check "no base branch, PR" "STATUS: REVIEW NO_BASE" "$(cd "$T/shallow" && .agents/bin/git-task pr "feat: x" | tail -n 1 | cut -d' ' -f1-3)"
jq '.review.require = "off"' .agents/harness.json > x && mv x .agents/harness.json; check "off" "STATUS: OFF" "$(rv)"
done_
