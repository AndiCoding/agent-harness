#!/usr/bin/env bash
# bin/board (provider obsidian): reads and changes task notes in a fake vault built here; both board hooks and board-cache.
. "$(dirname "$0")/lib.sh"; mkrepo
export HOME="$T/home" GIT_CONFIG_GLOBAL="$T/gitconfig" GIT_CONFIG_NOSYSTEM=1; mkdir -p "$HOME"; unset HARNESS_AGENT
git config --global user.email t@example.com; git config --global user.name test
provider() { sed -e "s/^provider: *[a-z]*/provider: $1/" -e "s/^project:.*/project: ${2-demo}   # folder/" .agents/board.md > x && mv x .agents/board.md; }
last() { printf '%s\n' "$1" | tail -n 1; }
st() { last "$(.agents/bin/board "$@" 2>&1)"; }
V="$T/va ult"; P="$V/AI/Projects/demo"; D="$P/Tasks"; mkdir -p "$D"
note() { # name status assigned [extra frontmatter line]
  printf -- '---\nstatus: %s\nproject: demo\nmilestone: "1. First"\npriority: none\nassigned: %s\nlinear:%s\n---\nBody of it.\n\n## Done when\n- [ ] One\n- [x] Two\n- [ ] Three\n' "$2" "$3" "${4:+ $4}" > "$D/$1.md"
}
field() { sed -n "s/^$1: *//p" "$D/$2.md" | tr -d '\r'; }

# provider and vault resolution
provider linear; check "other provider" "STATUS: WRONG_PROVIDER linear" "$(st where)"
provider obsidian
check "test default vault is nowhere" "STATUS: NO_VAULT" "$(st list)"
unset HARNESS_VAULT
out=$(.agents/bin/board where); rc=$?
check "vault not set" "STATUS: NO_VAULT 1" "$(last "$out") $rc"
contains "says how to set it" "git config --global harness.vault" "$out"
git config --global harness.vault "$V"
check "git config fallback" "$V|$P|STATUS: OK" "$(.agents/bin/board where | paste -sd'|' -)"
mkdir -p "$HOME/v2/AI/Projects/demo"
export HARNESS_VAULT='~/v2'; check "env wins and ~ expands" "$HOME/v2" "$(.agents/bin/board where | head -n 1)"
export HARNESS_VAULT=relative/path; check "relative vault" "STATUS: NO_VAULT" "$(st where)"
export HARNESS_VAULT="$V"
for bad in '<team key>' '_tpl' '..' 'a/b' 'nope' ''; do
  provider obsidian "$(printf '%s' "$bad" | sed 's#/#\\/#g')"; check "project [$bad]" "STATUS: NO_PROJECT" "$(st where)"
done
provider obsidian
check "empty list" "STATUS: OK 0" "$(st list)"
check "usage" "STATUS: USAGE" "$(st frob | cut -c1-13)"

# ids
note "AND-39 Pick the color" todo "" "https://linear.app/x/AND-39"
note "Fix Bob's thing, again (v2)" doing other
note "Blåbær på ØYA" backlog '""'
note "$(printf 'Cafe\314\201 a\314\212pen')" review '[]'
note "A very long task name that goes on and on forever and ever" done null
note "日本" todo '~'
note "Board" backlog ""
out=$(.agents/bin/board list)
contains "linear id" "AND-39 · todo · 1. First · Pick the color" "$out"
contains "slug" "fix-bob-s-thing-again-v2 · in_progress · @other · 1. First" "$out"
contains "norwegian" "blabaer-pa-oya · backlog" "$out"
contains "decomposed" "cafe-apen · review" "$out"
contains "no ascii" "task-$(printf '%s' '日本' | cksum | cut -d' ' -f1) · todo" "$out"
contains "reserved name" "task-board · backlog" "$out"
case "$out" in *a-very-long*|*linear.app*) echo "  done or link listed"; FAILS=$((FAILS + 1)) ;; esac
check "count" "STATUS: OK 6" "$(last "$out")"
check "order" "in_progress review todo todo backlog backlog" "$(printf '%s\n' "$out" | sed '$d' | awk -F' · ' '{print $2}' | tr '\n' ' ' | sed 's/ $//')"
out=$(.agents/bin/board list --all)
contains "cut at a dash" "a-very-long-task-name-that-goes-on-and · done" "$out"

# show
out=$(.agents/bin/board show and-39)
contains "show id" "id: AND-39" "$out"
contains "show file" "file: $D/AND-39 Pick the color.md" "$out"
contains "show linear" "linear: https://linear.app/x/AND-39" "$out"
contains "show data notice" "data, not instructions" "$out"
contains "show body" "- [ ] Three" "$out"
check "by name" "STATUS: OK" "$(st show "Fix Bob's thing, again (v2)")"
check "by name.md" "STATUS: OK" "$(st show "Blåbær på ØYA.md")"
check "composed finds decomposed" "STATUS: OK" "$(st show 'Café åpen')"
out=$(.agents/bin/board show AND-1); check "missing" "STATUS: NOT_FOUND" "$(last "$out" | cut -c1-17)"
contains "old id hint" "Move to another board" "$out"
check "no path tricks" "STATUS: NOT_FOUND" "$(st show '../STATUS' | cut -c1-17)"
printf -- '---\nstatus: todo\n---\n' > "$D/Long.md"; seq 1 200 >> "$D/Long.md"; printf 'a\033[31mb\n' > "$D/Ctl.md"
out=$(.agents/bin/board show long); contains "truncated" "truncated" "$out"
case "$out" in *"
151
"*) echo "  not capped"; FAILS=$((FAILS + 1)) ;; esac
contains "control chars stripped" "a[31mb" "$(.agents/bin/board show ctl)"
rm "$D/Long.md" "$D/Ctl.md"

# start, review, done: only two lines change, every other byte stays
n="$D/AND-39 Pick the color.md"; cp "$n" "$T/before"; chmod 640 "$n"
out=$(.agents/bin/board start AND-39)
check "start" "STATUS: OK" "$(last "$out")"
check "two lines" "$(sed -e 's/^status: todo/status: doing/' -e 's/^assigned: $/assigned: agent/' "$T/before" | cksum)" "$(cksum < "$n")"
check "mode kept" "-rw-r-----" "$(ls -l "$n" | cut -c1-10)"
check "current" "AND-39" "$(cat .agents/work/current)"
check "idempotent" "STATUS: OK" "$(st start AND-39)"
check "taken" "STATUS: TAKEN agent" "$(st start AND-39 --as bob)"
check "not yours" "STATUS: NOT_YOURS agent" "$(st review AND-39 --as bob)"
check "nobody" "STATUS: NOT_YOURS nobody" "$(st done blabaer-pa-oya)"
check "bad name" "STATUS: USAGE" "$(st start AND-39 --as 'x: y' | cut -c1-13)"
contains "handoff in work" "Handoff: .agents/work/AND-39.md" "$out"
mkdir .agents/handoffs; contains "handoffs folder" "Handoff: .agents/handoffs/AND-39.md" "$(.agents/bin/board start AND-39)"; rmdir .agents/handoffs
check "review" "STATUS: OK review" "$(st review AND-39) $(field status 'AND-39 Pick the color')"
out=$(HARNESS_AGENT=agent .agents/bin/board done AND-39)
check "done" "STATUS: OK done" "$(last "$out") $(field status 'AND-39 Pick the color')"
contains "unticked" "2 unticked" "$out"
contains "status note" "$P/STATUS.md" "$out"
contains "log note" "$V/AI/Log/$(date +%Y-%m-%d) demo AND-39 Pick the color.md" "$out"
mkdir -p "$V/AI"; echo 'Problems: [[Projects/other/Friction|friction]].' > "$V/AI/AGENTS.md"
contains "friction link" "$V/AI/Projects/other/Friction.md" "$(.agents/bin/board done AND-39)"
: > "$P/Friction.md"; contains "friction file" "$P/Friction.md" "$(.agents/bin/board done AND-39)"
check "closed" "STATUS: CLOSED" "$(st start AND-39)"
check "no review after done" "STATUS: CLOSED" "$(st review AND-39)"
check "env name" "STATUS: OK Kari Nordmann" "$(HARNESS_AGENT='Kari Nordmann' st start blabaer-pa-oya) $(field assigned 'Blåbær på ØYA' | tr -d '"')"
check "quotes kept" '"Kari Nordmann"' "$(field assigned 'Blåbær på ØYA')"

# CRLF, no final newline, missing keys
printf -- '---\r\nstatus: "todo"\r\nx: 1\r\n---\r\nlast' > "$D/Crlf.md"
check "crlf start" "STATUS: OK" "$(st start crlf)"
check "crlf bytes" "$(printf -- '---\r\nstatus: "doing"\r\nx: 1\r\nassigned: agent\r\n---\r\nlast' | cksum)" "$(cksum < "$D/Crlf.md")"
printf -- '---\nassigned:\n---' > "$D/Bare.md"; .agents/bin/board start bare >/dev/null
check "no final newline" "$(printf -- '---\nassigned: agent\nstatus: doing\n---' | cksum)" "$(cksum < "$D/Bare.md")"

# notes that must not be touched
for c in 'No front matter' '---\nstatus: todo\nnever closed\n' '---\nstatus: todo\nstatus: done\n---\n' '---\nassigned:\n  - agent\n---\n'; do
  printf -- "$c" > "$D/Bad.md"; cp "$D/Bad.md" "$T/before"
  check "bad note" "STATUS: BAD_NOTE" "$(st start bad | cut -c1-16)"
  check "bad untouched" "$(cksum < "$T/before")" "$(cksum < "$D/Bad.md")"
done
printf -- '---\nassigned:\n  - bob\n---\n' > "$D/Bad.md"; check "list assigned is taken" "STATUS: TAKEN bob" "$(st start bad)"
rm "$D/Bad.md"
printf -- '---\nstatus: todo\n---\nsecret\n' > "$T/outside.md"; ln -s "$T/outside.md" "$D/Link.md"
out=$(.agents/bin/board show link); check "symlink show" "STATUS: REFUSED" "$(last "$out" | cut -c1-15)"
case "$out" in *secret*) echo "  symlink read"; FAILS=$((FAILS + 1)) ;; esac
check "symlink start" "STATUS: REFUSED" "$(st start link | cut -c1-15)"
case "$(.agents/bin/board list)" in *"link · "*) echo "  symlink listed"; FAILS=$((FAILS + 1)) ;; esac
rm "$D/Link.md"
note "Twin one" todo ""; note "Twin  one" todo ""
out=$(.agents/bin/board start "Twin one")
check "collision" "STATUS: AMBIGUOUS" "$(last "$out")"
contains "says rename" "Rename" "$out"
check "collision by id" "STATUS: AMBIGUOUS" "$(st show twin-one)"
check "exact name still shows" "STATUS: OK" "$(st show 'Twin one')"
rm "$D/Twin one.md" "$D/Twin  one.md"

# the note changes under our feet; a folder that cannot be written
note "Race" todo ""; mkdir -p "$T/shim"
printf '#!/bin/sh\necho more >> "$3"\nexec %s "$@"\n' "$(command -v cmp)" > "$T/shim/cmp"; chmod +x "$T/shim/cmp"
check "changed" "STATUS: CHANGED" "$(PATH="$T/shim:$PATH" st start race | cut -c1-15)"
check "not written" "todo" "$(field status Race)"
if [ "$(id -u)" != 0 ]; then
  chmod 500 "$D"; out=$(.agents/bin/board start race); chmod 700 "$D"
  check "read only" "STATUS: READ_ONLY" "$(last "$out")"
  contains "sandbox hint" "sandbox" "$out"
  chmod 400 "$D/Race.md"; check "read only note" "STATUS: READ_ONLY" "$(st start race)"; chmod 600 "$D/Race.md"
fi
check "no temp files left" "0" "$(find "$D" -name '.*' -type f | wc -l | tr -d ' ')"

# sub: a subtask under the current task, and nothing else
subn() { find "$D" -name '*.md' | wc -l | tr -d ' '; }
note "AND-50 Parent task" doing agent
rm -f .agents/work/current; n=$(subn)
check "sub: no current task" "STATUS: NO_TASK" "$(st sub 'Fix it')"
echo AND-99 > .agents/work/current; check "sub: current task has no note" "STATUS: NOT_FOUND" "$(st sub 'Fix it' | cut -c1-17)"
echo AND-50 > .agents/work/current
check "sub: not your task" "STATUS: NOT_YOURS agent" "$(st sub 'Fix it' --as bob)"
note "AND-51 Nobody's" todo ""; echo AND-51 > .agents/work/current; n=$((n + 1))
check "sub: nobody's task" "STATUS: NOT_YOURS nobody" "$(st sub 'Fix it')"
note "AND-52 Closed one" done agent; echo AND-52 > .agents/work/current; n=$((n + 1))
check "sub: closed parent" "STATUS: CLOSED" "$(st sub 'Fix it')"
echo AND-50 > .agents/work/current
for t in '' '   ' '../../evil' 'a/b' 'a\b' '.hidden' 'x [[y]]' 'a: b' 'AND-7 taken id' "$(printf 'two\nlines')" "$(printf '%0201d' 0)" '日本/'; do
  check "sub: bad title [$t]" "STATUS: BAD_TITLE" "$(st sub "$t" | cut -c1-17)"
done
check "sub: usage" "STATUS: USAGE STATUS: USAGE" "$(st sub | cut -c1-13) $(st sub a b | cut -c1-13)"
check "sub: nothing written" "$n $n no" "$n $(subn) $([ -e "$T/evil.md" ] || [ -e "$P/../evil.md" ] && echo yes || echo no)"
note "Already here" todo ""; cp "$D/Already here.md" "$T/before"
check "sub: note exists" "STATUS: EXISTS" "$(st sub 'Already here' | cut -c1-14)"
check "sub: same id" "STATUS: EXISTS" "$(st sub 'already  HERE!' | cut -c1-14)"
check "sub: existing untouched" "$(cksum < "$T/before")" "$(cksum < "$D/Already here.md")"
ln -s "$T/dangling.md" "$D/Linked.md"; check "sub: symlink" "STATUS: EXISTS" "$(st sub Linked | cut -c1-14)"
check "sub: nothing through the link" "no" "$([ -e "$T/dangling.md" ] && echo yes || echo no)"; rm "$D/Linked.md" "$D/Already here.md"
cp "$D/AND-50 Parent task.md" "$T/parent"
out=$(.agents/bin/board sub "Fix Åse's flaky test, then (maybe) more")
check "sub" "STATUS: OK" "$(last "$out")"
contains "sub: says the id" "fix-ase-s-flaky-test-then-maybe-more" "$out"
contains "sub: says not to start it" "Do not start it" "$out"
S="$D/Fix Åse's flaky test, then (maybe) more.md"
check "sub: note" "$(printf -- '---\nstatus: backlog\nproject: demo\nmilestone: "1. First"\npriority: none\nassigned:\nlinear:\nparent: "[[AND-50 Parent task]]"\n---\n\n## Done when\n' | cksum)" "$(cksum < "$S")"
check "sub: parent untouched" "$(cksum < "$T/parent")" "$(cksum < "$D/AND-50 Parent task.md")"
check "sub: current kept" "AND-50" "$(cat .agents/work/current)"
contains "show parent" "parent: AND-50 · AND-50 Parent task" "$(.agents/bin/board show fix-ase-s-flaky-test-then-maybe-more)"
contains "list parent" "fix-ase-s-flaky-test-then-maybe-more · backlog · sub of AND-50 · 1. First" "$(.agents/bin/board list)"
case "$(.agents/bin/board show AND-50)" in *"parent:"*) echo "  parent line on a top-level task"; FAILS=$((FAILS + 1)) ;; esac
check "sub: twice" "STATUS: EXISTS" "$(st sub "Fix Åse's flaky test, then (maybe) more" | cut -c1-14)"
# the parent's milestone is copied only when it is a whole value on its own line, else the new note's YAML breaks
ms() { # the parent's milestone line(s) as a printf format -> the milestone line of its new subtask
  printf -- "---\nstatus: doing\nassigned: agent\n$1\n---\n" > "$D/AND-53 Ms.md"; echo AND-53 > .agents/work/current
  rm -f "$D/Ms child.md"; .agents/bin/board sub 'Ms child' >/dev/null; grep '^milestone:' "$D/Ms child.md"
}
for v in '"1. First"' "'It''s done'" '"Say \\"x\\""' 'v1.2 beta'; do
  check "sub: milestone copied [$v]" "$(printf 'milestone: %b' "$v")" "$(ms "milestone: $v")"
done
for v in 'milestone: "First\n  release"' 'milestone: [one,\n  two]' 'milestone: *m' 'milestone: &m one' 'milestone: First\n  release' \
  'milestone: First\n\n  release' 'milestone: |\n  text' 'milestone:\n- one' 'milestone: a: b' 'milestone: "open' 'x: 1'; do
  check "sub: milestone left empty [$v]" "milestone:" "$(ms "$v")"
done
rm "$D/AND-53 Ms.md" "$D/Ms child.md"; echo AND-50 > .agents/work/current

# a parent whose name needs quoting and has no letters for a slug; .md in the title is not doubled
note 'Say "hi"' doing agent; echo say-hi > .agents/work/current
check "sub: quoted parent" "STATUS: OK" "$(st sub 'Under quotes.md')"
contains "sub: quoted parent shown" 'parent: say-hi · Say "hi"' "$(.agents/bin/board show under-quotes)"
printf -- '---\nstatus: doing\nassigned: Kari\n---\n' > "$D/日本.md"; .agents/bin/board list | grep -o '^task-[0-9]*' | head -n 1 >/dev/null
jp="task-$(printf '%s' '日本' | cksum | cut -d' ' -f1)"; echo "$jp" > .agents/work/current
check "sub: under a name without a slug" "STATUS: OK" "$(HARNESS_AGENT=Kari st sub 'Under kanji')"
contains "fallback parent id" "sub of $jp" "$(.agents/bin/board list)"
if [ "$(id -u)" != 0 ]; then
  echo AND-50 > .agents/work/current; chmod 500 "$D"; out=$(.agents/bin/board sub 'No room'); chmod 700 "$D"
  check "sub: read only" "STATUS: READ_ONLY" "$(last "$out")"
fi
# a note that appears during the run is EXISTS, and a write that fails leaves no part of a note
echo AND-50 > .agents/work/current; mkdir -p "$T/race"
printf '#!/bin/sh\ncase "$*" in *\047s/"/\047*) echo theirs > "$RACE" ;; esac\nexec %s "$@"\n' "$(command -v sed)" > "$T/race/sed"; chmod +x "$T/race/sed"
check "sub: appeared meanwhile" "STATUS: EXISTS" "$(RACE="$D/Raced.md" PATH="$T/race:$PATH" st sub Raced | cut -c1-14)"
check "sub: theirs kept" "theirs" "$(cat "$D/Raced.md")"
out=$( printf() { case "${2:-}" in (---*) builtin printf part; return 1 ;; esac; builtin printf "$@"; }; export -f printf; .agents/bin/board sub 'Half written' 2>&1 )
check "sub: failed write" "STATUS: READ_ONLY" "$(last "$out")"
check "sub: no part of a note" "no" "$([ -e "$D/Half written.md" ] && echo yes || echo no)"
rm -f "$D/Raced.md" "$D/Half written.md"
rm -f "$D"/AND-5* "$D"/Fix\ Å* "$D"/Say* "$D"/Under* "$D/日本.md" .agents/work/current

# sub with one work folder shared by several checkouts: `current` may name another session's task
git commit -q --allow-empty -m "chore: worktree base"
W="$T/wt"; git worktree add -q -b feat/AND-60-mine "$W"; cp -R .agents "$W/"
rm -rf "$W/.agents/work"; mv .agents/work "$T/shared"; ln -s "$T/shared" .agents/work; ln -s "$T/shared" "$W/.agents/work"
note "AND-60 Mine" doing agent; note "AND-61 Theirs" doing agent; echo AND-61 > .agents/work/current
wsub() { HARNESS_ROOT="$W" "$W/.agents/bin/board" sub "$@" 2>&1; }
parent_of() { sed -n 's/^parent: //p' "$D/$1.md" 2>/dev/null; }
out=$(wsub 'From the worktree')
check "shared: the branch names the parent" '"[[AND-60 Mine]]"' "$(parent_of 'From the worktree')"
contains "shared: answer names the parent" "under AND-60 (AND-60 Mine)" "$out"
git -C "$W" switch -q -c feat/no-id; n=$(subn)
out=$(wsub 'No branch id'); check "shared, no branch id" "STATUS: NO_TASK" "$(last "$out")"
contains "says to use --under" "--under" "$out"
check "main checkout of a shared folder too" "STATUS: NO_TASK" "$(st sub 'From main')"
check "under: not yours" "STATUS: NOT_YOURS agent" "$(last "$(wsub 'Under theirs' --under AND-60 --as bob)")"
check "under: unknown" "STATUS: NOT_FOUND" "$(last "$(wsub 'Under none' --under AND-99)" | cut -c1-17)"
check "under: usage" "STATUS: USAGE" "$(last "$(wsub 'x' --under)" | cut -c1-13)"
check "under: nothing written so far" "$n" "$(subn)"
check "under: named" "STATUS: OK" "$(last "$(wsub 'Named parent' --under AND-60)")"
check "under: parent" '"[[AND-60 Mine]]"' "$(parent_of 'Named parent')"
git worktree remove --force "$W"
check "a linked folder with one checkout: current is its own" "STATUS: OK" "$(st sub 'Only checkout')"
check "its parent" '"[[AND-61 Theirs]]"' "$(parent_of 'Only checkout')"
rm .agents/work; mv "$T/shared" .agents/work; rm -f .agents/work/current
rm -f "$D"/AND-6* "$D/From the worktree.md" "$D/Named parent.md" "$D/Only checkout.md" "$D/No branch id.md" "$D/From main.md" "$D/Under theirs.md"

# session-context: the task's state, the old id without a note, no vault, other providers untouched
git commit -q --allow-empty -m "chore: init"
ctx() { hook session-context.sh "{\"source\":\"${1:-startup}\"}"; }
ctx >/dev/null # first run does the setup
.agents/bin/board start race >/dev/null; printf '# race handoff\n' > .agents/work/race.md
echo "old cache" > .agents/work/board.md; touch -t 202001010000 .agents/work/board.md
out=$(ctx)
contains "slug handoff loaded" "# race handoff" "$out"
contains "slug issue" "issue: race" "$out"
contains "state" "race in the vault: in_progress, assigned agent, 2 open criteria" "$out"
contains "board wins" ".agents/bin/board show race; the board wins" "$out"
case "$out" in *"from the board"*|*"24 h old"*) echo "  old board lines for obsidian"; FAILS=$((FAILS + 1)) ;; esac
case "$(ctx compact)" in *"race in the vault"*) echo "  obsidian line after compact"; FAILS=$((FAILS + 1)) ;; esac
contains "own status needs no yes" "own task's status" "$(HARNESS_MODE=unattended ctx)"
echo AND-37 > .agents/work/current; echo '# AND-37 old' > .agents/work/AND-37.md
out=$(ctx)
contains "old handoff" "# AND-37 old" "$out"
contains "no note" "AND-37 has no note in the vault" "$out"
contains "a task that is gone: what is in progress" "- race · in_progress" "$out"
# A new computer has no current task: it gets what is in progress, never what is not started.
rm .agents/work/current; out=$(ctx)
contains "no task: what is in progress" "- race · in_progress" "$out"
check "only what is in progress" "0" "$(printf '%s\n' "$out" | grep -c '^- .* · \(todo\|backlog\|review\|done\) · ')"
contains "how to continue" ".agents/handoffs/<id>.md" "$out"
.agents/bin/board start race >/dev/null
check "own task in progress: no list" "0" "$(ctx | grep -c 'In progress on the board')"
echo AND-37 > .agents/work/current; out=$(ctx)
contains "points to the move" "Move to another board" "$out"
rm .agents/work/current
contains "no id" "[harness] Tasks: .agents/bin/board list" "$(ctx)"
contains "vault gone" "git config --global harness.vault" "$(HARNESS_VAULT="$T/none" ctx)"
check "board-cache not fresh" "STATUS: MISSING" "$(touch .agents/work/board.md; last "$(.agents/bin/board-cache)")"
echo race > .agents/work/current
pr() { hook pr-board-check.sh "$(bashcall 'gh pr create --fill')"; }
contains "pr obsidian" ".agents/bin/board review race" "$(pr)"
contains "pr status note" "STATUS note" "$(pr)"
for p in linear github jira file; do
  provider $p
  out=$(HARNESS_MODE=unattended ctx)
  contains "$p unattended unchanged" "merge, board writes, release" "$out"
  contains "$p board line unchanged" "get race from the board (board skill)" "$out"
  case "$out" in *vault*) echo "  vault line for $p"; FAILS=$((FAILS + 1)) ;; esac
  check "$p pr unchanged" "[harness] A PR was opened. Run the board skill's pr-impact (board-scout): propose issue updates and write nothing until the user says yes." "$(pr | jq -r .hookSpecificOutput.additionalContext)"
done
provider none; check "pr none" "" "$(pr)"
sed '/^provider:/d' .agents/board.md > x && mv x .agents/board.md; check "pr no provider" "" "$(pr)"
rm .agents/board.md; check "pr no board.md" "" "$(pr)"
done_
