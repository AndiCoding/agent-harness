#!/usr/bin/env bash
# session-context.sh: prints location + handoff (at most 4000 bytes, status and plan first).
. "$(dirname "$0")/lib.sh"; mkrepo
sed 's/^provider: *[a-z]*/provider: none/' .agents/board.md > x && mv x .agents/board.md # the project may have a board; start without one
git commit -q --allow-empty -m "chore: init"
git switch -q -c feat/ABC-12-thing
seq 1 50 | sed 's/^/line /' > .agents/work/ABC-12.md
first=$(hook session-context.sh '{"source":"startup"}')
contains "self-heal" "Setup was missing and has just run" "$first"
check "hooksPath healed" ".agents/githooks" "$(git config core.hooksPath)"
out=$(hook session-context.sh '{"source":"startup"}')
contains "branch"  "branch: feat/ABC-12-thing" "$out"
contains "issue"   "issue: ABC-12" "$out"
contains "a small handoff is whole, whatever its lines" "line 50" "$out"
case "$out" in *"not all of it"*) echo "  a whole handoff called cut"; FAILS=$((FAILS + 1)) ;; esac
check "line count" "53" "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
# A handoff over 4000 bytes: title, status and plan first, cut at a line or word end, and where the rest is.
H=.agents/work/ABC-12.md; cp $H ../h.ok
words() { awk -v n="$1" -v w="$2" 'BEGIN { for (i = 1; i <= n; i++) printf "%s%d ", w, i; print "" }'; }
shown() { hook session-context.sh '{"source":"startup"}' | sed -n '/^\[harness\] Handoff (/,$p' | sed 1d; } # the handoff and the line on what is missing
part() { printf '%s\n' "$1" | grep -v '^\[harness\]'; }
bytes() { printf '%s' "$1" | wc -c | tr -d ' '; }
utf8() { printf '%s' "$1" | iconv -f UTF-8 -t UTF-8 >/dev/null 2>&1 && echo valid || echo broken; }
{ echo "# ABC-12 title"; echo "branch: feat/ABC-12-thing"; echo "## Memories"; words 700 memory; echo "## Status"; echo "done: the STATUS"; echo "## Plan"; echo "1. the PLAN"; } > $H
out=$(shown); p=$(part "$out")
check "title, status, plan, then the rest" "# ABC-12 title|branch: feat/ABC-12-thing|## Status|done: the STATUS|## Plan|1. the PLAN|## Memories" "$(printf '%s\n' "$p" | sed -n 1,7p | tr '\n' '|' | sed 's/|$//')"
check "within the cap" "yes" "$([ "$(bytes "$p")" -le 4000 ] && [ "$(bytes "$p")" -gt 3500 ] && echo yes || bytes "$p")"
check "cut at a word end" "yes" "$(printf '%s\n' "$p" | tail -n 1 | grep -Eq ' memory[0-9]+ \[cut\]$' && grep -q "$(printf '%s\n' "$p" | tail -n 1 | sed 's/ \[cut\]$//; s/.* //') " $H && echo yes)"
contains "where the rest is" "$T/repo/$H" "$(printf '%s\n' "$out" | tail -n 1)"
contains "what is missing" "cut or left out: Memories)" "$(printf '%s\n' "$out" | tail -n 1)"
# one line of 5 KB in the status does not push out the plan
{ echo "# ABC-12 title"; echo "## Status"; words 600 status; echo "## Plan"; echo "1. the PLAN"; echo "## Memories"; echo "- a memory"; } > $H
out=$(shown); p=$(part "$out"); contains "one 5 KB line: the plan is there" "1. the PLAN" "$p"; contains "and the title" "# ABC-12 title" "$p"
check "one 5 KB line: within the cap" "yes" "$([ "$(bytes "$p")" -le 4000 ] && [ "$(bytes "$p")" -gt 3500 ] && echo yes || bytes "$p")"
{ echo "## Status"; words 600 status; echo "## Plan"; words 600 plan; echo "## Memories"; echo "- a memory"; } > $H
out=$(shown); p=$(part "$out"); contains "both long: status" "status100 " "$p"; contains "both long: plan" "plan100 " "$p"; contains "both long: what is missing" "left out: Status, Plan, Memories)" "$out"
# no character is cut in half, with and without spaces, in the C locale too; free text without headings is cut as well
for loc in C en_US.UTF-8; do for pad in "" a aa aaa; do
  { printf '## Status\n%s' "$pad"; awk 'BEGIN { for (i = 0; i < 1700; i++) printf "\346\227\245"; print "" }'; } > $H
  p=$(part "$(LC_ALL=$loc shown 2>/dev/null)"); check "3-byte characters, $loc, $pad" "valid yes" "$(utf8 "$p") $([ "$(bytes "$p")" -le 4000 ] && [ "$(bytes "$p")" -gt 3900 ] && echo yes || bytes "$p")"
  { printf '%s' "$pad"; awk 'BEGIN { for (i = 0; i < 900; i++) printf "\360\237\230\200\303\251 "; print "" }'; } > $H
  p=$(part "$(LC_ALL=$loc shown 2>/dev/null)"); check "emoji, $loc, $pad" "valid yes" "$(utf8 "$p") $([ "$(bytes "$p")" -le 4000 ] && [ "$(bytes "$p")" -gt 3900 ] && echo yes || bytes "$p")"
done; done
head -c 3999 /dev/zero | tr '\0' x > $H; echo >> $H; case "$(shown)" in *"not all of it"*) echo "  4000 bytes called cut"; FAILS=$((FAILS + 1)) ;; esac
head -c 4001 /dev/zero | tr '\0' x > $H; contains "4001 bytes are cut" "not all of it" "$(shown)"
mv ../h.ok $H
# The board line shows only when .agents/board.md names a board.
case "$out" in *"from the board"*) echo "  board check without a board"; FAILS=$((FAILS + 1)) ;; esac
sed -e 's/^provider: none/provider: linear/' -e 's/^project:.*/project: Demo/' .agents/board.md > x && mv x .agents/board.md
out=$(hook session-context.sh '{"source":"startup"}')
check "line count with a board" "54" "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
contains "board check on start" "get ABC-12 from the board" "$out"
contains "board check on clear" "get ABC-12 from the board" "$(hook session-context.sh '{"source":"clear"}')"
case "$(hook session-context.sh '{"source":"compact"}')" in *"from the board"*) echo "  board check after compact"; FAILS=$((FAILS + 1)) ;; esac
# upgrade leftovers: reminded at every session start until merged
printf 'x\n' > AGENTS.md.new; mkdir -p .claude; printf '{}' > .claude/settings.json.new
out=$(hook session-context.sh '{"source":"startup","session_id":"s1"}')
contains "names pending .new" "Upgrade not finished: merge each .new" "$out"
contains "lists files" ".claude/settings.json.new AGENTS.md.new" "$(printf '%s' "$out" | jq -r .systemMessage)"
if locale -a 2>/dev/null | grep -qix 'en_US.utf-\{0,1\}8'; then # a user's own locale must not change the order
  contains "same order in en_US" ".claude/settings.json.new AGENTS.md.new" "$(LC_ALL=en_US.UTF-8 hook session-context.sh '{"source":"startup","session_id":"s1"}')"
fi
rm AGENTS.md.new .claude/settings.json.new
out=$(hook session-context.sh '{"source":"startup","session_id":"s1"}')
case "$out" in *"Upgrade not finished"*) echo "  reminder did not go away"; FAILS=$((FAILS + 1)) ;; esac
touch .agents/work/x.new; case "$(hook session-context.sh '{"source":"startup"}')" in *x.new*) echo "  work .new not ignored"; FAILS=$((FAILS + 1)) ;; esac
# A health check that could not run (syntax error, missing file) is said in one line, not passed over.
cp .agents/bin/repair ../repair.ok
for broken in syntax missing; do
  if [ $broken = missing ]; then rm .agents/bin/repair; else printf '#!/usr/bin/env bash\nif then\n' > .agents/bin/repair; fi
  out=$(hook session-context.sh '{"source":"startup"}')
  check "$broken repair: one line" "1" "$(printf '%s' "$out" | jq -r .hookSpecificOutput.additionalContext | grep -c 'could not run')"
  contains "$broken repair: user sees it" "could not run" "$(printf '%s' "$out" | jq -r .systemMessage)"
  cp ../repair.ok .agents/bin/repair; chmod +x .agents/bin/repair
done
case "$(hook session-context.sh '{"source":"startup"}')" in *"could not run"*) echo "  working repair called broken"; FAILS=$((FAILS + 1)) ;; esac
check "session stamp saved" "yes" "$([ -s .agents/work/.sessions/s1 ] && echo yes)"
# .agents/handoffs, a link to shared notes, is where the handoff comes from; a dangling link is said, the old folder not used
mkdir "$T/vault"; echo "from the vault" > "$T/vault/ABC-12.md"; ln -s "$T/vault" .agents/handoffs
out=$(hook session-context.sh '{"source":"startup"}')
contains "handoff from the handoffs folder" "from the vault" "$out"
contains "nothing left behind: no note" "ok" "$(case "$out" in (*"still in .agents/work"*) echo note ;; (*) echo ok ;; esac)"
rm "$T/vault/ABC-12.md"; contains "handoff left in work is said" "still in .agents/work/ABC-12.md" "$(hook session-context.sh '{"source":"startup"}')"
case "$out" in *"line 30"*) echo "  handoff also read from work"; FAILS=$((FAILS + 1)) ;; esac
rm .agents/handoffs; ln -s "$T/gone" .agents/handoffs; out=$(hook session-context.sh '{"source":"startup"}')
contains "dangling handoffs said" "$T/gone, which is not there" "$out"
case "$out" in *"line 30"*) echo "  dangling handoffs: work used in silence"; FAILS=$((FAILS + 1)) ;; esac
check "dangling handoffs: nothing created" "no" "$([ -e "$T/gone" ] && echo yes || echo no)"
rm .agents/handoffs
# What must run outside Claude Code's Bash sandbox is named once, and only while the sandbox is on.
export HOME="$T/home"; mkdir -p "$HOME/.claude"
conf() { printf '%s' "$2" > "$1"; }
out_line() { hook session-context.sh '{"source":"startup"}' | grep 'Bash sandbox'; }
project() { jq "$1" .agents/harness.json > x && mv x .agents/harness.json; }
check "no settings: nothing said" "" "$(out_line)"
conf .claude/settings.json '{"sandbox":{"enabled":false}}'; check "sandbox off: nothing said" "" "$(out_line)"
conf .claude/settings.json '{"sandbox":{"enabled":true}}'; line=$(out_line) # without auto-allow: it is the sandbox that counts
for w in '`gh`' '`git fetch`' '`git pull`' '`git push`' '`git worktree`' '`.agents/bin/git-task`' "Only these"; do contains "sandbox on: $w" "$w" "$line"; done
check "one line" 1 "$(printf '%s\n' "$line" | wc -l | tr -d ' ')"
project 'del(.outsideSandbox)'; check "no key: only git and gh" "$line" "$(out_line)"
for v in '"x"' '{"a":"check x"}' '[1,null,""," "]'; do project ".outsideSandbox = $v"; check "wrong value $v: only git and gh" "$line" "$(out_line)"; done
project '.outsideSandbox = [".agents/bin/check ios", ".agents/bin/selftest", "a\nb"]'; line=$(out_line)
contains "the project's check" '`.agents/bin/check ios`' "$line"; contains "the project's second command" '`.agents/bin/selftest`' "$line"; contains "stays one line" '`a b`' "$line"
conf .claude/settings.local.json '{"sandbox":{"enabled":false}}'; check "the local file decides" "" "$(out_line)"
# what already runs outside by itself is left out; the lists of all settings files count
conf .claude/settings.local.json '{"sandbox":{"excludedCommands":["gh *","git push:*",".agents/bin/check *"]}}'
conf "$HOME/.claude/settings.json" '{"sandbox":{"enabled":false,"excludedCommands":["git fetch *","git pull origin *"]}}'; line=$(out_line)
for w in '`gh`' '`git push`' '`git fetch`' '`.agents/bin/check ios`'; do check "excluded: $w" "" "$(printf '%s' "$line" | grep -F "$w")"; done
for w in '`git pull`' '`git worktree`' '`.agents/bin/git-task`' '`.agents/bin/selftest`'; do contains "not excluded: $w" "$w" "$line"; done
conf .claude/settings.local.json '{"sandbox":{"excludedCommands":["*"]}}'; check "all excluded: nothing said" "" "$(out_line)"
conf .claude/settings.local.json '{"sandbox":{"allowUnsandboxedCommands":false}}'; check "no way out: nothing said" "" "$(out_line)"
conf .claude/settings.local.json 'not json'; contains "a broken file is passed over" "Bash sandbox" "$(out_line)"
rm .claude/settings.json .claude/settings.local.json "$HOME/.claude/settings.json"
# shared (linked) work folder: main's setup marker does not count for a new worktree
export HARNESS_SETUP_NO_SELFTEST=1; mv .agents/work "$T/shared"; ln -s "$T/shared" .agents/work; cp .agents/gitignore .gitignore
.agents/setup --quick >/dev/null 2>&1; git add -A >/dev/null 2>&1; git reset -q .agents/work; git commit -q --no-verify -m "chore: harness"
git worktree add -q -b feat/w "$T/wt"; ln -s "$T/shared" "$T/wt/.agents/work"
check "links are in the checkout" "yes" "$([ -L "$T/wt/.agents/work" ] && [ -e "$T/wt/.claude/skills" ] && echo yes)"
contains "new worktree detected" "Setup" "$(CLAUDE_PROJECT_DIR="$T/wt" "$T/wt/.agents/hooks/session-context.sh" <<<'{"source":"startup"}')"
case "$(CLAUDE_PROJECT_DIR="$T/wt" "$T/wt/.agents/hooks/session-context.sh" <<<'{"source":"startup"}')" in *"Setup "*) echo "  setup ran twice"; FAILS=$((FAILS + 1)) ;; esac
# issue id: .agents/work/current first, then the branch; in a linked worktree that shares work, the branch first
iid() { printf '{}' | CLAUDE_PROJECT_DIR="${1:-$T/repo}" bash -c '. "$CLAUDE_PROJECT_DIR/.agents/hooks/lib.sh"; issue_id'; }
rm -f .agents/work/current
for p in chore/release-0-8-1:- chore/release-1-0-0:- chore/release-0-8:- feat/plain-slug:- main2:- \
         feat/ABC-123-slug:ABC-123 feat/abc-124-slug:abc-124 feat/ABC-123:ABC-123 fix/ABC-12-2fa:ABC-12 feat/abc-7:abc-7; do
  git switch -q -c "${p%:*}"; want=${p##*:}; [ "$want" = - ] && want=""
  check "id of ${p%:*}" "$want" "$(iid)"
done
echo XYZ-5 > .agents/work/current
check "current wins over the branch" "XYZ-5" "$(iid)"
check "shared work, no id in the branch: current" "XYZ-5" "$(iid "$T/wt")"
git -C "$T/wt" switch -q -c feat/ABC-50-w
check "linked worktree, shared work" "ABC-50" "$(iid "$T/wt")"
git -C "$T/wt" switch -q -c chore/release-0-9-0
check "linked worktree without an id falls back" "XYZ-5" "$(iid "$T/wt")"
rm "$T/wt/.agents/work"; mkdir "$T/wt/.agents/work"; echo OWN-1 > "$T/wt/.agents/work/current"; git -C "$T/wt" switch -q feat/ABC-50-w
check "linked worktree with its own work: current wins" "OWN-1" "$(iid "$T/wt")"
done_
