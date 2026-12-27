#!/usr/bin/env bash
# usage: sourced by pre-commit and commit-msg (not a git hook itself).
# what: the checks for public repositories, switched on with publicRepo.enabled in .agents/harness.json.
# verify: .agents/tests/test_pre_commit.sh, test_commit_msg.sh, test_vault_leak.sh
. "$(dirname "${BASH_SOURCE[0]}")/vault-leak.sh" || return 1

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
        # A slash may be JSON-escaped (\/), and the path may be glued to a compiler flag (-I/...).
        if (s !~ /public-ok:/ && s ~ /(^|[^A-Za-z0-9._~\\-]|(^|[^A-Za-z0-9._~\/\\-])-([A-Za-z]|isystem|iquote|idirafter|iframework))\\*\/(Users|home)\\*\/([^[:punct:][:space:]]|_)/) print f ":" n
        n++
      }') || { echo "pre-commit: could not check the staged changes for home folder paths" >&2; return 1; }
  [ -n "$found" ] || return 0
  echo "pre-commit: home folder path in added lines (public repo):" >&2
  printf '%s\n' "$found" | head -n 10 >&2
  echo "  fix: use \$HOME, ~ or a relative path; if the line is right, add 'public-ok: <reason>' on it" >&2
  return 1
}

# Added lines and new file names against the private vault (vault-leak.sh).
public_repo_vault() { # repo-root
  vault_leak_provider "$1" || return 0
  ( set -o pipefail
    git -c core.quotePath=false diff --cached -U0 -M --no-color --no-ext-diff --no-textconv --src-prefix=a/ --dst-prefix=b/ | LC_ALL=C awk '
      /^diff / { body = 0; next }
      !body && /^\+\+\+ / { f = substr($0, 5); sub(/\t$/, "", f); gsub(/^"|"$/, "", f); sub(/^b\//, "", f); if (f != "/dev/null") print f " (file name)\t" f; next }
      !body && /^rename to / { print substr($0, 11) " (file name)\t" substr($0, 11); next }
      /^@@ / { body = 1; next }
      body && /^\+/ { print f "\t" substr($0, 2) }' | vault_leak "$1" pre-commit "HEAD MERGE_HEAD" )
}

# The message as git will keep it: no co-author or tool credit, no issue ids, nothing from the vault.
public_repo_message() { # message-file repo-root
  local c msg ids rc bad=0 editor=1 strip=0
  c=$(git config core.commentString || git config core.commentChar); case "$c" in ''|auto) c='#' ;; esac
  # Git sets GIT_EDITOR=: for the hook when no editor opens; "#" lines then stay in the commit (git commit -m, -F).
  [ "$GIT_EDITOR" != : ] || editor=0
  case "$(git config commit.cleanup)" in
    strip) strip=1 ;;
    whitespace|verbatim|scissors) ;;
    *) strip=$editor ;;
  esac
  # In an editor the scissors line cuts off the rest (git commit -v).
  msg=$(C="$c" STRIP="$strip" CUT="$editor" awk 'index($0, ENVIRON["C"]) == 1 {
      if (ENVIRON["CUT"] == 1 && $0 ~ / -+ >8 -+$/) exit
      if (ENVIRON["STRIP"] == 1) next
    } { print }' "$1") || { echo "commit-msg: cannot read $1" >&2; return 1; }
  if printf '%s\n' "$msg" | grep -qi '^[[:space:]]*co-authored-by:'; then
    echo "commit-msg: public repo: remove the Co-authored-by line" >&2; bad=1
  fi
  if printf '%s\n' "$msg" | LC_ALL=C grep -qi '^[^[:alnum:]]*generated with'; then
    echo "commit-msg: public repo: remove the \"Generated with\" line" >&2; bad=1
  fi
  if [ -n "$ISSUE_PATTERN" ]; then
    ids=$(printf '%s\n' "$msg" | grep -Eo -e "$ISSUE_PATTERN" 2>/dev/null); rc=$?
    [ $rc -le 1 ] || { echo "commit-msg: publicRepo.issuePattern in .agents/harness.json is not a valid extended regex" >&2; return 1; }
  else # common technical names look like ids and are not
    ids=$(printf '%s\n' "$msg" | LC_ALL=C grep -Eow '[A-Z][A-Z0-9]+-[0-9]+' | LC_ALL=C grep -Ev '^(UTF|SHA[0-9]*|ISO|RFC|CVE|WCAG|HTTP|AES|MD|X)-')
  fi
  if [ -n "$ids" ]; then
    echo "commit-msg: public repo: remove the issue id(s): $(printf '%s\n' "$ids" | sort -u | head -n 5 | tr '\n' ' ')" >&2
    echo "  a name that only looks like an id: set publicRepo.issuePattern in .agents/harness.json to your tracker's form" >&2
    bad=1
  fi
  if vault_leak_provider "$2"; then
    printf '%s\n' "$msg" | awk '{ print "commit message\t" $0 }' | vault_leak "$2" commit-msg "HEAD MERGE_HEAD" || bad=1
  fi
  return $bad
}
