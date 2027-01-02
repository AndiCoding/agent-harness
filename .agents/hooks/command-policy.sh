#!/usr/bin/env bash
# usage: PreToolUse hook (Bash). Reads the tool call JSON on stdin.
# output: permission JSON: allow (clean or confined to the work areas, see policy.autoAllow), deny (script exists), ask (ad hoc / destructive), warn (infra, and a long command: longCommands); or nothing. A command that takes over 3 seconds to check is denied.
# verify: .agents/tests/test_command_policy.sh, .agents/tests/test_command_time.sh
. "$(dirname "$0")/lib.sh"
set -f   # no globbing when splitting words below

policy() { # all the checks; runs with a time limit, see the end of this file. The body is not indented.
cmd=$(inp '.tool_input.command // empty')
[ -n "$cmd" ] || exit 0

# Split on && || ; | and newlines, outside quotes.
# split() and one printf per character: substr() and a growing buffer take seconds on a very long line.
segments=$(printf '%s\n' "$cmd" | awk -v sq="'" '
  { n = split($0, ch, ""); ch[n + 1] = "\n"; ch[n + 2] = ""
    for (i = 1; i <= n + 1; i++) { c = ch[i]; nx = ch[i + 1]; d = c nx; p = (i > 1) ? ch[i - 1] : ""
      if (q == "" && (c == "\"" || c == sq)) { q = c; printf "%s", c; continue }
      if (q != "" && c == q) { q = ""; printf "%s", c; continue }
      if (q == "" && (d == "<(" || d == ">(" || d == "&&" || d == "||")) { printf "\n"; i++; continue }
      if (q == "" && c == "&" && p != ">" && p != "<" && p != "|" && nx != ">") { printf "\n"; continue }
      if (q == "" && (c == ";" || c == "|" || c == "\n")) { printf "\n"; if (c == "|" && nx == "&") i++; continue }
      printf "%s", c } }')

# A public repository with an Obsidian board: pull request text written with gh must not carry vault text (vault-leak.sh).
vault_warn=""
ghpr='(^|[^A-Za-z0-9._-])gh([[:space:]]+(-R|--repo)([[:space:]]+|=)[^[:space:]]+)*[[:space:]]+(pr[[:space:]]+(create|new|edit|comment|review|merge)|api[[:space:]].*(-[fFX]|--field|--raw-field|--input|--method))'
vault_gh() { # prints the deny reason, nothing when clean; 2 = the notes could not be checked
  local lib texts seg f p err
  lib="$(dirname "$0")/../githooks/vault-leak.sh"
  [ -f "$lib" ] && . "$lib" && vault_leak_provider "$ROOT" && [ "$(cfg '.publicRepo.enabled // false')" = true ] || return 0
  printf '%s' "$cmd" | tr '\n' ' ' | grep -Eq -- "$ghpr" || return 0
  texts=$(printf '%s\n' "$cmd" | awk '{ print "PR text in the gh command\t" $0 }')
  while IFS= read -r seg; do
    printf '%s' "$seg" | grep -Eq -- '(^|[^A-Za-z0-9._-])gh[[:space:]]|\$\((cat[[:space:]]|<)' || continue
    while IFS= read -r f; do
      f=$(printf '%s' "$f" | sed -E -e 's/^(--body-file|--input|-F|\$\(cat|\$\(<|=@)[[:space:]=]*//' -e "s/^[\"']//" -e 's/^[][A-Za-z0-9_.-]+=@//' -e "s/^[\"']//" -e "s/[\"']\$//")
      case "$f" in ''|[A-Za-z_]*=*) continue ;; '~/'*) p="$HOME/${f#??}" ;; /*) p=$f ;; *) p="${hcwd:-$PWD}/$f" ;; esac
      if [ "$f" != - ] && [ -f "$p" ] && [ -r "$p" ]; then
        texts="$texts"$'\n'"$(awk '{ print "PR body file\t" $0 }' "$p")"
      else
        case "$cmd" in *'<<'*) ;; *) echo "this gh command takes its text from \"$f\", which cannot be read and so cannot be checked for private vault text. Put the text in a file, give its absolute path"; return 0 ;; esac
      fi
    done <<FILES
$(printf '%s\n' "$seg" | grep -Eo -- "((--body-file|--input|-F)[[:space:]=]*|=@|\\\$\\(cat[[:space:]]+|\\\$\\(<[[:space:]]*)([][A-Za-z0-9_.-]+=@)?(\"[^\"]*\"|'[^']*'|[^[:space:]\"')]+)")
FILES
  done <<SEGS
$segments
SEGS
  err=$(printf '%s\n' "$texts" | vault_leak "$ROOT" command-policy "$(vault_leak_base "$ROOT")" 2>&1) || { printf '%s' "$err"; return 1; }
  [ -z "$err" ] || return 2
}
hcwd=$(inp '.cwd // empty')
why=$(vault_gh); case $? in
  2) vault_warn="vault: cannot reach the Obsidian vault, so this pull request text was not checked against the notes." ;;
  *) if [ -n "$why" ]; then
       harness_event command-policy deny-vault Bash - -
       pre_decide deny "[harness] Blocked, private vault text must not reach a public repository: $why" "[harness] Blocked a gh command that could publish private vault text."
       exit 0
     fi ;;
esac

redir=""; deny=""; ask=""; warnmsg=$vault_warn; adhoc=""; noauto=""; undo=""; defer=""
case "$cmd" in *'$('*|*'`'*) adhoc="command substitution" ;; esac

# policy.mode (HARNESS_MODE wins): attended = every flagged command asks. unattended (default) = nobody is watching, so a
# prompt stalls the session: only the owner's decisions ask (own), what cannot be undone is denied (undo) and the
# rest is left to Claude Code's own permission check (auto mode's classifier, or its prompt when auto mode is off).
mode=$(harness_mode)
note() { # class (own | undo | routine) reason
  if [ "$mode" = attended ] || [ "$1" = own ]; then ask="$ask $2;"; return; fi
  case "$1" in undo) undo="$undo $2;" ;; *) defer=1 ;; esac
}

# Switching on edit rules widens what the agent may change without asking: the owner's call in every mode, whatever
# harness.json lists. Looked for in the whole command, so no way of calling setup (bash, npx, cd, quotes) gets past.
case "$(printf '%s' "$cmd" | tr -d "\"'\\\\\n")" in
  *connect*--access*|*--access*connect*|*agent-harness*init*--access*|*HARNESS_ASK*connect*) note own "\`connect --access\` lets Claude write in the project's notes folder, AI/Log and AI/Memory without asking" ;;
  *setup*--allow-notes-edits*|*--allow-notes-edits*setup*) note own "\`setup --allow-notes-edits\` lets Markdown edits in linked folders through without asking" ;;
esac

# The user's approvals are the user's: the agent may not record one, in any mode. Commands that only read or carry text
# (a search, a commit message) may name it, unless they redirect or run something inside.
forged=$(printf '%s\n' "$segments" | awk '
  { t = $0; gsub(/["\047\\]/, "", t); gsub(/[ \t]+/, " ", t); sub(/^ /, "", t); split(t, w, " ")
    reads = w[1] ~ /^(git|gh|grep|rg|echo|printf|cat|head|tail|ls|jq|([^ ]*\/)?git-task)$/ && $0 !~ /`|\$\(/
    if (!reads && t ~ /(^|[ \/;&|(])(lane|review) ok([ ;)<>#]|$)/) print "y"
    if (t ~ /harness-lane/ && (!reads || t ~ />/)) print "y" }' | head -n 1)
if [ -n "$forged" ]; then
  harness_event command-policy deny-approval Bash - -
  pre_decide deny "[harness] Only the user approves a brief, design, plan or review. Show it, and ask them to type: approve brief (or design, plan, all, fast lane, review). .agents/bin/lane lists the steps this task needs." "[harness] Blocked the agent from recording your approval."
  exit 0
fi

# Deleted handoffs cannot be brought back (they are gitignored): --apply asks in every mode, however work-gc is called.
# Quotes and line continuations are dropped first; --apply must follow in the same command, so a dry run stays free.
printf '%s\n' "$cmd" | tr -d "\"'" | sed -e ':a' -e '/\\$/{' -e 'N' -e 's/\\\n//' -e 'ba' -e '}' |
  grep -Eq 'work-gc([^;&|]|>&|&>|>[|])*--apply' && note own "\`work-gc --apply\` deletes leftover task files, which cannot be undone"

starts() { # segment prefix -> 0 if segment is prefix or starts with "prefix "
  case "$1" in "$2"|"$2 "*) return 0 ;; esac; return 1
}

# git commands that can discard work or delete things: ask every time, whatever the allow list says.
git_destructive() { # segment -> label of the first risky part, empty when fine
  set -- $1; [ "$1" = git ] || return 0; shift
  while [ "${1#-}" != "$1" ] && [ -n "$1" ]; do shift; done
  sub=${1:-}; [ -n "$sub" ] && shift; flags=" $* "; pos=0; skip=0
  for a in "$@"; do
    [ $skip -eq 1 ] && { skip=0; continue; }
    case "$a" in -b|-B|-c|-C) skip=1 ;; -*) ;; *) pos=$((pos + 1)) ;; esac
  done
  case "$flags" in *" --upload-pack"*|*" --receive-pack"*|*" --exec-path"*|*" --ext-diff "*|*" --output"*) echo "git option that runs a program or writes a file"; return ;; esac
  case "$sub" in
    restore) case "$flags" in *" --staged "*|*" -S "*) case "$flags" in *" --worktree "*|*" -W "*) echo "git restore of working files" ;; esac ;; *) echo "git restore of working files" ;; esac ;;
    checkout) case "$flags" in *" -f "*|*" --force "*|*" -- "*|*" . "*|*" -B "*) echo "git checkout that overwrites files or resets a branch" ;; *) [ $pos -gt 1 ] && echo "git checkout of a path" ;; esac ;;
    switch) case "$flags" in *" --discard-changes "*|*" -f "*|*" --force "*|*" -C "*) echo "git switch that discards changes" ;; esac ;;
    stash) case "${1:-}" in drop|clear|pop|apply) echo "git stash $1" ;; esac ;;
    branch) for a in "$@"; do case "$a" in --force|-D) echo "git branch force or delete"; return ;; --*) ;; -*[fD]*) echo "git branch force or delete"; return ;; esac; done ;;
    rebase) case "$flags" in *" --exec"*|*" -x "*|*" -x"[!-]*) echo "git rebase --exec runs commands" ;; esac ;;
    fetch|pull) for a in "$@"; do case "$a" in --force|+*) echo "git $sub that overwrites local refs"; return ;; --*) ;; -*f*) echo "git $sub that overwrites local refs"; return ;; esac; done ;;
    push) for a in "$@"; do
      case "$a" in
        --mirror|--all|--prune|--delete|--force*|--receive-pack*) echo "git push that rewrites or deletes remote branches"; return ;;
        --*) ;;
        -*[fd]*) echo "git push that forces or deletes"; return ;;
        +*) echo "git push that forces (a + refspec)"; return ;;
        :?*) echo "git push that deletes a remote branch"; return ;;
        main|master|refs/heads/main|refs/heads/master) echo "git push to main"; return ;;
        *:*) case "${a##*:}" in main|master|refs/heads/main|refs/heads/master) echo "git push to main"; return ;; esac ;;
      esac; done ;;
    worktree) [ "${1:-}" = remove ] && echo "git worktree remove" ;;
    reflog) case "${1:-}" in delete|expire) echo "git reflog $1" ;; esac ;;
  esac
}
# Options that write files, run programs or delete, on programs the allow list otherwise lets through.
risky_option() { # segment -> label, empty when fine
  set -- $1; prog=$1; shift; fl=" $* "; pos=0
  for a in "$@"; do case "$a" in -*) ;; *) pos=$((pos + 1)) ;; esac; done
  case "$prog" in
    sort) case "$fl" in *" -"o*|*" -"[a-zA-Z]*o*|*" --output"*) echo "\`sort -o\` writes to a file" ;; esac ;;
    rg) case "$fl" in *" --pre"*|*" --hostname-bin"*) echo "\`rg --pre\` runs another program" ;; esac ;;
    date) case "$fl" in *" --set"*|*" -"s*|*" -"[a-zA-Z]*s*) echo "\`date -s\` changes the system clock" ;; esac ;;
    tree) case "$fl" in *" --output"*|*" -"o*|*" -"[a-zA-Z]*o*) echo "\`tree -o\` writes to a file" ;; esac ;;
    file) case "$fl" in *" -"C*|*" -"[a-zA-Z]*C*) echo "\`file -C\` writes a file" ;; esac ;;
    uniq) [ $pos -ge 2 ] && echo "\`uniq\` with two files writes the second one" ;;
    gh) [ "$1" = api ] || return 0
        case "$fl" in
          *" -"[fF]*|*" --field"*|*" --raw-field"*|*" --input"*) echo "this \`gh api\` call sends data" ;;
          *" -X GET "*|*" -XGET "*|*" --method GET "*|*" --method=GET "*) ;;
          *" -X"*|*" --method"*) echo "this \`gh api\` call is not a plain read" ;;
        esac ;;
  esac
}

# Work areas: .agents/work/ (scratch, logs) and .agents/bin/playground/ (drafts). Work confined to them needs no prompt.
hcwd=$(inp '.cwd // empty'); [ -n "$hcwd" ] || hcwd=$PWD
in_work() { # path -> 0 when it is inside a work area of this repo
  p=${1//[\"\']/}
  case "$p" in ''|*..*|'$'*|'~'*|'`'*|*'*'*) return 1 ;; esac
  case "$p" in /*) ;; ./*) p="$hcwd/${p#./}" ;; *) p="$hcwd/$p" ;; esac
  [ -L "$p" ] && return 1 # a link can point anywhere
  for b in "$ROOT" "$rr"; do case "$p" in "$b"/.agents/work/*|"$b"/.agents/bin/playground/*) return 0 ;; esac; done
  return 1
}
risky_text() { # file -> the first risky thing a draft or scratch script does, empty when it stays local
  sed '1{/^#!/d;}' "$1" 2>/dev/null | grep -Eo -m1 'sudo|git[[:space:]]+(push|reset|clean|checkout|restore|stash|rebase|filter-branch|branch[[:space:]]+-[a-zA-Z]*[dDf])|rm[[:space:]]+-[a-zA-Z]*[rR]|curl|wget|gh[[:space:]]+[a-z]|npm[[:space:]]+publish|ssh|scp|rsync|\.\./|~/|\$HOME|/etc/|/usr/' | head -n 1
}
work_segment() { # segment -> "ok", "ask:<why>", or empty when it is not confined to the work areas (runs in a subshell)
  set -f; set -- $1; prog=$1; shift; pos=""; expr=""
  for a in "$@"; do
    case "$a" in -*) [ "$prog" = sed ] && case "$a" in -i|-E|-r|-n|-i.bak) ;; *) return 0 ;; esac; continue ;; esac
    [ "$prog" = sed ] && case "$a" in "''"|'""') continue ;; esac # BSD sed -i ''
    [ "$prog" = sed ] && [ -z "$expr" ] && { expr=$a; continue; }
    pos="$pos $a"
  done
  # sed: only a plain s/// substitution; its w and e flags could write or run elsewhere
  [ "$prog" = sed ] && { printf '%s' "$expr" | tr -d "\"'" | grep -Eq '^s/([^/\\]|\\.)*/([^/\\]|\\.)*/[gIp0-9]*$' || return 0; }
  set -- $pos; [ $# -gt 0 ] || return 0
  case "$prog" in
    rm|mv|touch|mkdir|chmod|tee|sed|truncate) for a in "$@"; do in_work "$a" || return 0; done; echo ok ;;
    cp) eval "last=\${$#}"; in_work "$last" && echo ok ;;
    bash|sh|zsh|python|python3|node|ruby|perl)
      in_work "$1" || return 0
      f=$(printf '%s' "$1" | tr -d "\"'"); case "$f" in /*) ;; *) f="$hcwd/$f" ;; esac
      k=$(risky_text "$f"); [ -n "$k" ] && echo "ask:\`$1\` uses \`$k\`, which can reach outside the work area" || echo ok ;;
  esac
}

# Output redirects: outside the repo, .agents/work and the temp dir ask .
tmpd="${TMPDIR:-/tmp}"; rr=$(cd "$ROOT" 2>/dev/null && pwd -P)
for t in $(printf '%s' "$cmd" | sed -E -e "s/(>>?[[:space:]]*)\"([^\"]*)\"/\1\2/g" -e "s/(>>?[[:space:]]*)'([^']*)'/\1\2/g" -e 's/"[^"]*"//g' -e "s/'[^']*'//g" | grep -Eo '[0-9]*>>?[[:space:]]*[^[:space:];&|<>]+' | sed -E 's/^[0-9]*>>?[[:space:]]*//'); do
  case "$t" in
    /dev/null|/dev/stderr|/dev/stdout|\&*) continue ;;
    *) in_work "$t" && continue; case "$t" in "$tmpd"/*|/tmp/*|/private/tmp/*) ;; *) noauto="writes to $t" ;; esac ;;
  esac
  case "$t" in
    *..*|'$'*|'~'*|'`'*) redir="${redir:+$redir, }$t"; continue ;;
    /*) case "$t" in "$ROOT"/*|"$rr"/*|"$tmpd"/*|/tmp/*|/private/tmp/*) ;; *) redir="${redir:+$redir, }$t" ;; esac ;;
  esac
done
[ -n "$redir" ] && note undo "it writes output to $redir, outside the repo and the temp folder"

# One segment can be one of hundreds (a heredoc), and every program that is started costs milliseconds. So the loop below matches
# with bash's own [[ =~ ]] and starts a program only for a segment that needs it. Lists and patterns are read once, here.
covered=$(cfg '.policy.covered[]? | "\(.pattern)\t\(.use)"'); warns=$(cfg '.policy.warn[]?'); allows=$(cfg '.policy.allow[]?')
re_lead='^[[:space:]]+'; re_trail='[[:space:]]+$'; re_sudo='^sudo[[:space:]]+'; re_env='^[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+'
re_setsenv='^(sudo[[:space:]]+)?[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]'
re_gitopt='^git(([[:space:]]+(-C[[:space:]]+("[^"]*"|'"'[^']*'"'|[^[:space:]"'"'"']+)|--no-pager|--no-optional-locks))+)([[:space:]]|$)'
re_script='^((bash|sh)[[:space:]]+)?(\./|"?\$\{?CLAUDE_PROJECT_DIR\}?"?/|'"$ROOT"'/)?\.agents/(bin|hooks|githooks|setup|statusline)'
re_noverify='[[:space:]]--no-verify([[:space:]]|$)|^git[[:space:]]+commit([[:space:]].*)?[[:space:]]-[a-zA-Z]*n[a-zA-Z]*([[:space:]]|$)'
re_hooksok='[[:space:]](--get|--list|-l)([[:space:]]|$)|core\.hooksPath[[:space:]=]+\.agents/githooks([[:space:]]|$)'
re_tag='[[:space:]](--tags|--follow-tags|refs/tags/[^[:space:]]+|v[0-9]+\.[0-9][^[:space:]]*)([[:space:]]|$)'
re_release='^(gh[[:space:]]+release[[:space:]]+(create|delete|edit|upload)|npm[[:space:]]+publish|pnpm[[:space:]]+publish|yarn[[:space:]]+publish|cargo[[:space:]]+publish|gem[[:space:]]+push|twine[[:space:]]+upload|pod[[:space:]]+trunk[[:space:]]+push)([[:space:]]|$)'
re_force='^git[[:space:]]+push([[:space:]].*)?[[:space:]](-f|--force|--force-with-lease)([[:space:]=]|$)'
re_main='^git[[:space:]]+push([[:space:]].*)?[[:space:]](HEAD:)?(main|master)([[:space:]]|$)'
re_reset='^git[[:space:]]+(reset[[:space:]].*--hard|clean[[:space:]].*-[a-zA-Z]*f)'
re_rm='^rm[[:space:]]+(-[a-zA-Z]*[rR]|--recursive)'; re_outside='[[:space:]](/|~|\.\.|\$HOME|"/|"~)'
re_ghwrite='[[:space:]](-X|--method)[[:space:]]*(POST|PUT|PATCH|DELETE)|[[:space:]](-f|-F|--field|--raw-field|--input)[[:space:]]'
re_find='[[:space:]]-(exec|execdir|ok|okdir|delete|fprint[a-z0-9]*|fls)([[:space:]]|$)'
re_sed='[[:space:]](-[a-zA-Z]*i[a-zA-Z]*|--in-place[^[:space:]]*|-f|--file[^[:space:]]*)([[:space:]=]|$)|(^|[;{}[:space:]'"'"'"])[0-9,$]*[wWe]([[:space:]]|$|[^a-zA-Z])|/[0-9gpiIm]*[we]([[:space:];}'"'"'"]|$)'
plain() { # trims seg, drops sudo and env assignments, and reads git -C <path> as plain git
  [[ $seg =~ $re_lead ]] && seg=${seg:${#BASH_REMATCH[0]}}
  [[ $seg =~ $re_trail ]] && seg=${seg:0:$((${#seg} - ${#BASH_REMATCH[0]}))}
  [[ $seg =~ $re_sudo ]] && seg=${seg:${#BASH_REMATCH[0]}}
  while [[ $seg =~ $re_env ]]; do seg=${seg:${#BASH_REMATCH[0]}}; done
  # git -C <path>, --no-pager and --no-optional-locks only change where or how git reads: check the rest as plain git.
  # Other global options (-c, --git-dir, --exec-path) stay and fall through to a prompt.
  [[ $seg =~ $re_gitopt ]] && seg="git${BASH_REMATCH[5]}${seg:${#BASH_REMATCH[0]}}"
  return 0
}
first_of() { # segment list -> sets hit: the first prefix in the list that the segment starts with, empty when none
  local p; hit=""
  while IFS= read -r p; do starts "$1" "$p" && { hit=$p; return; }; done <<LIST
$2
LIST
}
# The covered patterns are the project's own and may use what only grep knows (\b). One grep per pattern over all segments leaves
# the ones that match somewhere, mostly none; only those are tried on each segment.
if [ -n "$covered" ]; then
  plains=$(while IFS= read -r seg; do plain; printf '%s\n' "$seg"; done <<SEGS
$segments
SEGS
)
  covered=$(printf '%s\n' "$covered" | while IFS="$(printf '\t')" read -r pat use; do
    printf '%s\n' "$plains" | grep -E -- "$pat" >/dev/null && printf '%s\t%s\n' "$pat" "$use"; done)
fi

while IFS= read -r seg; do
  [ "$SECONDS" -lt 10 ] || exit 1 # the time limit below has answered long ago
  lead=$seg; [[ $lead =~ $re_lead ]] && lead=${lead:${#BASH_REMATCH[0]}}
  case "$lead" in sudo|"sudo "*) note undo "\`sudo\` runs the command with administrator rights" ;; esac
  if [[ $lead =~ $re_setsenv ]]; then
    for e in $(printf '%s' "$lead" | sed -E 's/^sudo[[:space:]]+//' | grep -Eo '^([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)+' | grep -Eo '[A-Za-z_][A-Za-z0-9_]*='); do
      case "$e" in LC_*=|LANG=|NO_COLOR=) ;; *) note routine "setting \`${e%=}\` can change how the command behaves or load other code" ;; esac
    done
  fi
  plain
  [ -n "$seg" ] || continue
  set -- $seg; word=${1:-}

  # Harness scripts pass (playground drafts too), except the ones listed as one-way doors.
  if [[ $seg =~ $re_script ]]; then
    sp=$(script_path "$seg")
    if [ -z "$sp" ]; then adhoc="${adhoc:+$adhoc, }script outside .agents/"; continue; fi
    st=$(script_state "$sp")
    [ "$st" = draft ] && { k=$(risky_text "$sp"); [ -z "$k" ] && st=free || draftwhy="it uses \`$k\`, which can reach outside the work area"; }
    case "$st" in
      free) ;;
      *) rel=${sp#"$(cd "$ROOT" && pwd -P)"/}
         case "$st" in
           draft) w="a draft in the playground folder and $draftwhy" ;; new) w="a new script that is not committed yet" ;;
           changed) w="different from the committed version" ;; *) w="a script git cannot confirm is committed" ;; esac
         note routine "\`$rel\` is $w. Open it to see what it does" ;;
    esac
    rest=${seg##*.agents/bin/}
    first_of "$rest" "$(cfg '.policy.askScripts[]?')"; a=$hit
    # Unattended: only the scripts in policy.unattendedAsk still ask; the other one-way doors (open a PR, clean up) just run.
    if [ -n "$a" ] && [ "$mode" = unattended ]; then
      first_of "$rest" "$(cfg '.policy.unattendedAsk // ["git-task merge","harness-install","install-statusline --apply","eval"] | .[]')"; a=$hit
    fi
    if [ -n "$a" ]; then
      case "$a" in
        "git-task merge") w="merges the pull request on GitHub, which cannot be undone" ;;
        "git-task finish") w="removes the finished branch and its worktree" ;;
        "git-task pr") w="pushes the branch and opens a pull request on GitHub" ;;
        "work-gc --apply") w="deletes leftover task files, which cannot be undone" ;;
        "install-statusline --apply") w="changes your user-level Claude Code settings" ;;
        "harness-install") w="writes harness files into another repository" ;;
        "detect --apply") w="edits harness.json" ;;
        *) w="is listed in policy.askScripts as a command that can change things outside this session" ;;
      esac
      note own "\`$a\` $w"
    fi
    continue
  fi

  case "$word" in rm|mv|touch|mkdir|chmod|tee|sed|truncate|cp|bash|sh|zsh|python|python3|node|ruby|perl) # what work_segment knows
    ws=$(work_segment "$seg")
    case "$ws" in ok) continue ;; ask:*) note routine "${ws#ask:}"; continue ;; esac ;;
  esac

  # Hard rule 8, never skip a hook: denied in every mode. Quoted text (a commit message) is not looked at: it is dropped
  # when the first word is one of those looked for below, or is not plain itself; else there is nothing to find.
  bare=$seg
  case "$seg" in *[\"\']*) case "$word" in
    git|gh|npm|pnpm|yarn|cargo|gem|twine|pod|*[\"\'[:space:]]*) bare=$(printf '%s' "$seg" | sed -E -e 's/"[^"]*"//g' -e "s/'[^']*'//g") ;; *) bare="" ;; esac ;;
  esac
  if starts "$bare" git; then
    skip=""
    [[ $bare =~ $re_noverify ]] && skip="it skips the git hooks (--no-verify)"
    case "$bare" in *core.hooksPath*) [[ $bare =~ $re_hooksok ]] || skip="it points git away from the harness hooks (core.hooksPath)" ;; esac
    if [ -n "$skip" ]; then
      deny="Blocked because $skip. The hooks are the project's checks: fix what they report, or tell the user which hook blocks you and why. Do not work around it."
      denyuser="[harness] Blocked \`${seg%% -*}\` because $skip."; continue; fi
    # A pushed tag can start a release: the owner's call in every mode.
    starts "$bare" "git push" && [[ $bare =~ $re_tag ]] && note own "this pushes a tag, which can publish a release"
  fi
  if [[ $bare =~ $re_release ]]; then
    note own "\`${seg%% -*}\` publishes a release, which cannot be taken back"; continue; fi

  gd=""; [ "$word" != git ] || gd=$(git_destructive "$seg")
  if [ -n "$gd" ]; then
    # Pushes are the owner's call; a stash pop, a forced fetch or an option that runs a program can be judged; the rest loses work.
    case "$gd" in "git push"*) cl=own ;; "git stash pop"|"git stash apply"|"git rebase"*|"git option"*|"git fetch"*|"git pull"*) cl=routine ;; *) cl=undo ;; esac
    note "$cl" "$gd can discard work or delete things, and git may not be able to bring it back"; continue; fi
  # Destructive one-way doors: ask.
  if [[ $seg =~ $re_force ]]; then
    note own "a force push can overwrite commits on the remote, which cannot be undone"; continue; fi
  if [[ $seg =~ $re_main ]]; then
    note own "this pushes straight to main, which skips the pull request"; continue; fi
  if [[ $seg =~ $re_reset ]]; then
    note undo "it throws away local changes, which cannot be undone"; continue; fi
  if [[ $seg =~ $re_rm ]] && [[ $seg =~ $re_outside ]]; then
    note undo "\`rm -r\` deletes files outside the repo, which cannot be undone"; continue; fi

  # Raw command that a script already wraps: deny, point to the script.
  hit=""
  [ -z "$covered" ] || hit=$(printf '%s\n' "$covered" | while IFS="$(printf '\t')" read -r pat use; do
          printf '%s' "$seg" | grep -Eq -- "$pat" && { printf '%s' "$use"; break; }
        done)
  if [ -n "$hit" ]; then deny="Use $hit instead of '$seg'. If that script is broken, fix it and run .agents/bin/selftest; never work around it."; denyuser="Blocked \`$seg\` because a harness script already does this. The agent will use $hit instead."; continue; fi

  # Infra / deploy: warn only.
  first_of "$seg" "$warns"; w=$hit
  if [ -n "$w" ]; then
    # Unattended: nobody reads a warning, and what runs live is the owner's call.
    if [ "$mode" = unattended ]; then note own "\`$w\` can change infrastructure or start a deploy"
    else warnmsg="Infra/deploy command ($w): say what it changes and where before relying on it."; fi
    continue; fi

  ro=""; case "$word" in sort|rg|date|tree|file|uniq|gh) ro=$(risky_option "$seg") ;; esac # what risky_option knows
  if [ -n "$ro" ]; then case "$ro" in *"gh api"*) note own "$ro" ;; *) note routine "$ro" ;; esac; continue; fi
  # gh api writes are not read-only.
  if starts "$seg" "gh api" && [[ $seg =~ $re_ghwrite ]]; then
    adhoc="${adhoc:+$adhoc, }gh api write"; continue; fi

  # find and sed pass only in their read-only forms; anything unclear asks.
  if starts "$seg" find; then
    [[ $seg =~ $re_find ]] && adhoc="${adhoc:+$adhoc, }find that runs or deletes"; continue; fi
  if starts "$seg" sed; then
    [[ $seg =~ $re_sed ]] && adhoc="${adhoc:+$adhoc, }sed that may write or run"; continue; fi
  first_of "$seg" "$allows"
  [ -n "$hit" ] && continue
  adhoc="${adhoc:+$adhoc, }${seg%% *}"
done <<SEGS
$segments
SEGS

# Plain-words reason for each ad hoc part; "unknown" ones get one generic sentence.
adhoc_why=""
if [ -n "$adhoc" ]; then
  oldifs=$IFS; IFS='
'
  for a in $(printf '%s' "$adhoc" | sed 's/, /\
/g'); do
    case "$a" in
      rm) w="\`rm\` deletes files, which cannot be undone" ;;
      python|python3|node|ruby|perl|bash|sh|awk) w="\`$a\` can run any code, so the harness cannot tell what it does. Check the description" ;;
      curl|wget) w="\`$a\` can send data off this machine or download files" ;;
      xargs|tee|env) w="\`$a\` can run or overwrite anything, so the harness cannot tell what it does" ;;
      "command substitution") w="\`\$(...)\` or backticks run another command inside this one" ;;
      "gh api write") w="this \`gh api\` call changes something on GitHub" ;;
      "script outside .agents/") w="it runs a script that is not part of the harness" ;;
      "find that runs or deletes") w="this \`find\` can run commands or delete files" ;;
      "sed that may write or run") w="this \`sed\` may write files or run commands (to change a file, use the Edit tool instead)" ;;
      *) w="\`$a\` is not on the list of harmless commands" ;;
    esac
    adhoc_why="$adhoc_why $w;"
  done
  IFS=$oldifs
fi
if [ -n "$deny" ]; then pre_decide deny "$deny" "$denyuser"; exit 0; fi
# Readable approval prompts. Only presence and length can be checked here, not whether the description is good.
lines=$(printf '%s\n' "$cmd" | wc -l | tr -d ' '); maxl=$(cfg_num .maxCommandLines 10); maxc=$(cfg_num .maxCommandChars 600)
longmsg=""
if { [ "$maxl" -gt 0 ] && [ "$lines" -gt "$maxl" ]; } || { [ "$maxc" -gt 0 ] && [ "${#cmd}" -gt "$maxc" ]; }; then
  if [ "$(cfg '.longCommands // "warn"')" = deny ]; then
    pre_decide deny "Command is too long to review at a glance (${lines} lines, ${#cmd} chars; limit ${maxl} lines / ${maxc} chars). Split it into steps that each do one thing, or write the script to a file with the Write tool and run that file with a short command. Commit messages and PR bodies go through a file too (git commit -F, gh pr create --body-file). Do not mix read-only steps with changing steps." "[harness] Blocked a Bash command that was too long to review."
    exit 0
  fi
  longmsg="[harness] Long command (${lines} lines, ${#cmd} chars; limit ${maxl} lines / ${maxc} chars), hard to review at a glance. Next time split it into steps that each do one thing, or write it to a file with the Write tool and run that file. Commit messages and PR bodies go through a file too (git commit -F, gh pr create --body-file)."
fi
decide() { # prints the decision, or nothing; runs in a subshell, so exit only ends the function
  desc=$(inp '.tool_input.description // empty')
  if [ "$(printf '%s' "$desc" | wc -w | tr -d ' ')" -lt 4 ]; then
    pre_decide deny "Add a description to this Bash call, format '<what> to <why>' plus the effect if any (changes files where, deletes, installs, sends data off this machine), in one plain sentence without flags or pipelines. When running a script file, name it. Example: 'Push the fix branch to GitHub so the pull request can be opened'." "[harness] Blocked a Bash command without a clear description."
    exit 0
  fi
  if [ -n "$undo" ]; then
    u=${undo# }; u=${u%;}
    harness_event command-policy deny-unattended Bash - -
    pre_decide deny "[harness] Unattended mode: blocked because $u. Nobody is here to approve it, so do not retry it or reach the same result another way. Take a route that keeps the work (commit first, a new branch, .agents/bin/git-task, files inside the repo), or finish and tell the user what you needed and why." "[harness] Blocked a command in unattended mode because $u."
    exit 0
  fi
  if [ -n "$ask" ]; then a=${ask# }; a="${a%;}${adhoc_why:+;${adhoc_why%;}}"; pre_decide ask "Asks because $a."; exit 0; fi
  if [ -n "$adhoc" ] && [ "$mode" = unattended ]; then
    # Remote writes stay the owner's call; everything else is for Claude Code's own check.
    case ", $adhoc," in *"gh api write"*) msg="Asks because ${adhoc_why# }"; pre_decide ask "${msg%;}." ;; esac
    exit 0
  fi
  [ -n "$defer" ] && exit 0
  if [ -n "$adhoc" ]; then
    amode=$(cfg '.policy.adhoc // "ask"')
    msg="Asks because ${adhoc_why# }"; msg="${msg%;}."
    case "$amode" in
      deny) pre_decide deny "Ad hoc command ($adhoc) with no .agents/bin script. Draft one in .agents/bin/playground/ if it is multi-step, verify it, promote it." "Blocked an ad hoc command because the policy is set to deny them; the agent will use a harness script." ;;
      allow) : ;;
      sandbox) # Stay silent so the sandbox's auto-allow decides; deleting and remote writes still ask, and so does everything while the sandbox is off.
        case ", $adhoc," in *", rm,"*|*"gh api write"*|*"find that runs or deletes"*|*"script outside .agents/"*) pre_decide ask "$msg" ;;
          *) sandbox_auto || pre_decide ask "$msg" ;; esac ;;
      *) pre_decide ask "$msg" ;;
    esac
    exit 0
  fi
  if [ -n "$warnmsg" ]; then warn PreToolUse "$warnmsg"; exit 0; fi
  # Nothing to ask about: approve, so Claude Code does not prompt for allow-listed or work-area commands.
  case "$(cfg '.policy.autoAllow // "clean"')" in
    off) ;;
    *) [ -z "$noauto" ] && pre_decide allow "Harness policy: allow-listed, a committed harness script, or confined to .agents/work/ or .agents/bin/playground/." ;;
  esac
}
res=$(decide)
# The long-command line joins whatever was decided: a hook prints one JSON object. The reason of an allow or ask does not
# reach the agent, so the line is in additionalContext as well.
if [ -z "$longmsg" ]; then [ -z "$res" ] || printf '%s\n' "$res"
elif [ -z "$res" ]; then warn PreToolUse "$longmsg"
else printf '%s' "$res" | jq --arg m "$longmsg" 'def add(x): if x then x + "\n" + $m else $m end;
  .systemMessage = add(.systemMessage) | .hookSpecificOutput.additionalContext = add(.hookSpecificOutput.additionalContext)'; fi
exit 0
}

# Claude Code drops a hook that is over its time limit (5 seconds in settings.json), and the command then runs unchecked. So the
# checks get 3 seconds, and when they have not ended well by then, this answers for them: one fixed text that needs no other program.
# What is left of the checks may still run a moment. Claude Code waits while anything holds this hook's output open, and a redirect
# on a group keeps a copy of the old stderr: hence exec.
if IFS= read -r -t 3 -d '' res < <(exec 2>/dev/null; (policy) && printf '\0'); then
  [ -z "$res" ] || printf '%s\n' "$res"
else
  printf '%s\n' '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"[harness] Not run: this command is too long to check in 3 seconds. Split it into several Bash calls of at most 10 lines that each do one thing, and put long text or a script in a file with the Write tool, then use that file. If the command is short, the computer is busy: run it once more."},"systemMessage":"[harness] Blocked a command that took too long to check."}'
  harness_event command-policy deny-slow Bash - - >/dev/null 2>&1
fi
exit 0
