#!/usr/bin/env bash
# usage: sourced by pre-commit and commit-msg (not a git hook itself).
# what: the checks for public repositories, switched on with publicRepo.enabled in .agents/harness.json.
# verify: .agents/tests/test_pre_commit.sh, test_commit_msg.sh

# Sets PUBLIC (true|false) and ISSUE_PATTERN. A config that cannot be read fails: it must not switch the checks off.
public_repo_config() { # repo-root hook-name
  local file="$1/.agents/harness.json" out
  PUBLIC=false; ISSUE_PATTERN=''
  [ -e "$file" ] || return 0
  if ! command -v jq >/dev/null 2>&1; then
    echo "$2: cannot read .agents/harness.json: jq is not installed (brew install jq)" >&2; return 1
  fi
  out=$(jq -r '(.publicRepo.enabled // false), (.publicRepo.issuePattern // "")' "$file" 2>/dev/null) || out=''
  case "${out%%$'\n'*}" in
    true) PUBLIC=true ;;
    false) ;;
    *) echo "$2: cannot read .agents/harness.json: fix the JSON; publicRepo.enabled is true or false (check: jq .publicRepo .agents/harness.json)" >&2; return 1 ;;
  esac
  case "$out" in *$'\n'*) ISSUE_PATTERN=${out#*$'\n'} ;; esac
  return 0
}

# Author and committer exactly as git will write them (covers --author, --amend and GIT_*_EMAIL).
public_repo_identity() {
  local who var ident email domain bad=0
  for who in author committer; do
    var=GIT_AUTHOR_IDENT; [ $who = author ] || var=GIT_COMMITTER_IDENT
    ident=$(git var $var) || { echo "pre-commit: git cannot tell the $who identity (set git config user.email)" >&2; return 1; }
    email=${ident##*<}; email=${email%%>*}
    case "$(printf '%s' "$email" | tr '[:upper:]' '[:lower:]')" in
      *@users.noreply.github.com|noreply@github.com) ;;
      *)
        domain=''; case "$email" in *@*) domain="@${email##*@}" ;; esac
        echo "pre-commit: $who email ${email:0:1}***$domain is not a GitHub no-reply address (public repo)" >&2
        bad=1 ;;
    esac
  done
  [ $bad = 0 ] || echo "  fix: git config user.email '<id>+<login>@users.noreply.github.com' (GitHub > Settings > Emails); when amending, add --reset-author" >&2
  return $bad
}

# Home folder paths in added lines only; "public-ok: <reason>" on the line allows one.
public_repo_paths() {
  local found
  found=$(set -o pipefail
    git -c core.quotePath=false diff --cached -U0 -M --no-color --no-ext-diff --no-textconv --src-prefix=a/ --dst-prefix=b/ | LC_ALL=C awk '
      /^diff / { body = 0; next }
      !body && /^\+\+\+ / { f = substr($0, 5); sub(/\t$/, "", f); gsub(/^"|"$/, "", f); sub(/^b\//, "", f); next }
      /^@@ / { body = 1; split($0, a, " "); n = a[3]; sub(/^\+/, "", n); sub(/,.*/, "", n); n += 0; next }
      body && /^\+/ {
        s = substr($0, 2)
        if (s !~ /public-ok:/ && s ~ /(^|[^A-Za-z0-9._~-])\/(Users|home)\/([^[:punct:][:space:]]|_)/) print f ":" n
        n++
      }') || { echo "pre-commit: could not check the staged changes for home folder paths" >&2; return 1; }
  [ -n "$found" ] || return 0
  echo "pre-commit: home folder path in added lines (public repo):" >&2
  printf '%s\n' "$found" | head -n 10 >&2
  echo "  fix: use \$HOME, ~ or a relative path; if the line is right, add 'public-ok: <reason>' on it" >&2
  return 1
}
