#!/usr/bin/env bash
# githooks/commit-msg: Conventional Commits; with publicRepo.enabled also no co-author or "Generated with" lines and no issue ids.
. "$(dirname "$0")/lib.sh"; mkrepo
unset GIT_EDITOR # git sets it to ":" for hooks when no editor opens; the caller's own value must not count
m() { printf '%s\n' "$1" > "$T/msg"; "$BASH" .agents/githooks/commit-msg "$T/msg" >/dev/null 2>&1; echo $?; } # "$BASH": /bin/bash runs test with 3.2
check "feat"            0 "$(m 'feat: add ring')"
check "scope + bang"    0 "$(m 'feat(api)!: drop v1 endpoints')"
check "merge"           0 "$(m 'Merge branch x')"
check "no type"         1 "$(m 'add ring')"
check "unknown type"    1 "$(m 'feature: add ring')"
check "no space"        1 "$(m 'fix:bug')"
check "too long"        1 "$(m "fix: $(printf 'x%.0s' $(seq 100))")"
check "comment first"   0 "$(m "$(printf '# comment\nfix: bug')")"

# Public repo checks: off by default.
body() { m "$(printf 'fix: bug\n\n%s' "$1")"; }
check "off: co-author" 0 "$(body 'Co-Authored-By: x <x@example.com>')"
check "off: issue id"  0 "$(m 'fix: ABC-123 bug')"
cfg() { jq "$1" .agents/harness.json > "$T/h" && cp "$T/h" .agents/harness.json; }
cfg '.publicRepo.enabled = true'
check "plain"             0 "$(m 'feat: add ring')"
check "co-author"         1 "$(body 'co-authored-by: x <x@example.com>')"
check "generated with"    1 "$(body 'Generated with a tool')"
check "generated, emoji"  1 "$(body "$(printf '\360\237\244\226') Generated with [x](https://example.com)")"
check "prose"             0 "$(body 'The table is generated with a script.')"
check "issue id"          1 "$(m 'fix: ABC-123 bug')"
check "issue id in body"  1 "$(body 'Closes AB2-7.')"
check "technical names"   0 "$(body 'UTF-8 SHA-256 ISO-8601 RFC-7231 CVE-2024-1234 WCAG-2 HTTP-2 AES-256 MD-5 SHA3-512')"
check "id beside a name"  1 "$(body 'UTF-8 and ABC-123')"
check "comment ignored"   0 "$(body '# On branch feat/ABC-123-x')"
check "below scissors"    0 "$(body "$(printf '# ------------------------ >8 ------------------------\n+ABC-123\nCo-authored-by: x')")"
git config core.commentChar ';'
check "other comment char" 0 "$(body '; On branch ABC-123')"
git config --unset core.commentChar
check "merge is checked"  1 "$(m "Merge branch 'feat/ABC-123-x'")"
check "merge format"      0 "$(m 'Merge branch x')"
check "fixup format"      0 "$(m 'fixup! add ring')"
check "format still"      1 "$(m 'add ring')"
contains "says how to fix" "remove" "$("$BASH" .agents/githooks/commit-msg "$T/msg" 2>&1; printf 'fix: ABC-123\n' > "$T/msg"; "$BASH" .agents/githooks/commit-msg "$T/msg" 2>&1)"
# Without an editor git keeps "#" lines (git commit -m, -F), so they are checked too.
note="$(printf '# Notes on ABC-123')"
check "no editor: # line"   1 "$(GIT_EDITOR=: body "$note")"
check "editor: # line"      0 "$(GIT_EDITOR=vi body "$note")"
check "no editor: nothing is cut at scissors" 1 "$(GIT_EDITOR=: body "$(printf '# ------------------------ >8 ------------------------\nABC-123')")"
git config commit.cleanup strip
check "cleanup=strip drops # lines" 0 "$(GIT_EDITOR=: body "$note")"
git config commit.cleanup whitespace
check "cleanup=whitespace keeps them with an editor" 1 "$(GIT_EDITOR=vi body "$note")"
git config commit.cleanup scissors
check "cleanup=scissors keeps # lines" 1 "$(GIT_EDITOR=vi body "$note")"
check "cleanup=scissors cuts in the editor" 0 "$(GIT_EDITOR=vi body "$(printf '# ------------------------ >8 ------------------------\nABC-123')")"
git config --unset commit.cleanup

# Real commits: what git itself hands the hook.
cp .agents/githooks/commit-msg .git/hooks/
gc() { git commit -q --allow-empty "$@" >/dev/null 2>&1; echo $?; }
printf 'fix: bug\n\n%s\n' "$note" > "$T/f"
check "commit -m with a # line" 1 "$(gc -m 'fix: bug' -m "$note")"
check "commit -F with a # line" 1 "$(gc -F "$T/f")"
git checkout -q -b feat/ABC-123-x 2>/dev/null
printf '#!/bin/sh\n{ echo "fix: bug"; cat "$1"; } > "$1.new" && mv "$1.new" "$1"\n' > "$T/ed"; chmod +x "$T/ed"
check "editor commit on a branch named after an issue" 0 "$(GIT_EDITOR="$T/ed" gc)"

cfg '.publicRepo.issuePattern = "#[0-9]+|TASK_[0-9]+"'
check "own pattern"       1 "$(m 'fix: bug TASK_9')"
check "own pattern, #"    1 "$(body 'see #12')"
check "default is replaced" 0 "$(m 'fix: ABC-123 bug')"
cfg '.publicRepo.issuePattern = "(["'
check "bad pattern fails" 1 "$(m 'fix: bug')"
contains "names the key" "publicRepo.issuePattern" "$("$BASH" .agents/githooks/commit-msg "$T/msg" 2>&1)"
echo '{bad' > .agents/harness.json
check "invalid config fails" 1 "$(m 'fix: bug')"
rm .agents/harness.json
check "no harness.json is off" 0 "$(m 'fix: ABC-123 bug')"
# git-task pr runs the hook that sits next to it, also in a repository without the harness
hookfile="$PWD/.agents/githooks/commit-msg"; git init -q "$T/plain"; cd "$T/plain" || exit 1
"$BASH" "$hookfile" "$T/msg" >/dev/null 2>&1; check "repo without the harness" 0 "$?"
done_
