---
name: checks
description: Run builds, tests, lint, triage and gate checks through .agents/bin scripts, and act on their STATUS line by a fixed table. Use whenever you verify work, a check fails, or a gate needs proof.
---
# Checks and their outcomes

Every `.agents/bin` script ends with `STATUS: <CODE> [detail]`. Act on the code; read the log only when the table says so.

| Script | CODE | Next step |
|---|---|---|
| `check <name>` / `--stage <s>` | OK | continue |
| | FAILED `<names>` | `triage <name>` |
| | LOG_FAILED `<log paths>` | the check did not run, so it neither passed nor failed: make the path writable (permissions, disk, something else in its place), then rerun. In a sandbox the path may only be closed there: run the command outside it if the session-start line names it; else tell the user, who can add it to `outsideSandbox` in `.agents/harness.json` |
| | NO_CHECKS | tell the user the stage has no checks in `.agents/harness.json` |
| | UNKNOWN_CHECK | `check --list` |
| `triage <name> [--rerun]` | BUILD | fix the compile error in the lines shown |
| | REAL_FAIL | a test caught a bug: fix the code, not the test (unless the test is wrong: say why) |
| | ENV | missing tool/SDK/network: tell the user what is missing; do not work around |
| | FLAKY | passed on rerun: record a subtask (`board sub`, obsidian), else propose a board issue (after a yes); never count it as green |
| | UNKNOWN | read the last 40 lines of the log, then decide |
| | OK_PASSING | the log shows no error: nothing to fix, rerun `check <name>` |
| `lint` | OK / PROBLEMS `<n>` | fix each listed line |
| `selftest` (only after editing `.agents/` files; never for project work) | OK / FAILED `<tests>` | fix the script or hook, never the call site; rerun selftest |
| `gate-check <0\|2\|3\|4\|5>` (0 is run by the intake-qa skill, 2 by the design skill) | OK | ask the user for the gate OK (unattended: gates 4 and 5 pass without asking, see the gate-review skill) |
| | FAILED `<n>` | fix each FAIL line, rerun |
| `gate-check artifacts` | OK / FAILED `<n>` | design files only: export each listed artifact to `docs/design/`, fix each broken link, rerun |
| `plan` | OK | continue |
| | PROBLEMS `<n>` | fix each line in the plan (`check` and `next` read the same plan) |
| | ONE `<task>` | build that task here, then `plan done <task>` |
| | PARALLEL `<tasks>` | `git-task split <tasks>`, one coder each (gate-review skill, "Build a milestone") |
| | WAIT `<tasks>` | they are being built: join each one when its coder reports DONE |
| | ALL_DONE | gate 5 for the last milestone |
| | NO_PLAN `<path>` | write it there from `.agents/templates/plan.md` |
| | NO_TASK `<task>` | no task has that number: read the plan |
| `lane` | OK / OFF | continue |
| | NO_LANE | choose: `lane fast "<why it is small>"`, or `lane full <task>` and the intake-qa skill |
| | NEEDS_OK `<steps>` | finish the first step named (brief: intake-qa, design: design, plan: gate-review), show it, ask the user to type `approve <step>` |
| | TOO_BIG `<size>` | it is no longer a small change: `lane full <task>`, or say why it still is and ask the user to type `approve fast lane` |
| | NOT_READY `<step>` | the approval was not recorded: fix the FAIL lines, show it again |
| | FULL_LANE `<task>` | only the user moves a task back to the fast lane (`approve fast lane`) |
| `lane`, `review` | NOT_USER | you tried to record an approval, which only the user can: nothing happened. `lane` or `review` alone shows the state |
| `review` | OK `<risk>` / OFF | continue |
| | NEEDS_REVIEW `<risk>: <files>` | get each review named above the line (gate-review skill, "Review by risk"), rerun |
| | DIRTY | commit first: a review covers committed code |
| | NO_BASE `<branch>` | this clone lacks the branch the work started from: fetch it as the line above says, rerun |
| `design` (design canvas) | OK | continue; `open` printed the address: give it to the user |
| | OFF | no canvas in this project: mockups go where `design path <issue>` says |
| | NO_NODE | Node 20 or newer is missing: tell the user; continue without the canvas |
| | NO_DESIGN | make `docs/design` the way the line above says, rerun |
| | PORT_BUSY `<port>` | tell the user what the line above says; do not stop a program you did not start |
| | FAILED | show the lines above; continue without the canvas |
| `board-cache` (not for provider obsidian) | FRESH | use the lines shown; no board call |
| | STALE / MISSING / TOO_LONG | board-scout `related` |
| `board` (provider obsidian) | any | the table in the board skill |
| `work-gc` | OK_NOTHING | nothing left over, or `.agents/work` is a link (nothing is ever removed there); continue |
| | OK_DRY_RUN `<n>` | read the list, show it, `--apply` after a yes (it asks in every mode: it cannot be undone) |
| | OK_REMOVED `<n>` | done |
| `repeats` | OK_NONE | no repeated ad hoc command; continue |
| | CANDIDATES `<n>` | propose a script for the top one (playground → verify → promote) |
| `eval` (costs tokens: only when the user asks, or after a yes) | OK `<n>` passed | report the cost; nothing else to do |
| | FAILED `<names>` | read `.agents/work/evals/<name>.jsonl`; fix the rule, skill or hook, not the case; rerun that case |
| | NO_JQ / NO_CLAUDE | a tool is missing (`jq`, the `claude` command): tell the user; do not work around |
| | NO_CASES | `.agents/evals/cases.json` has no case by that name: `eval --list` |
| any script | USAGE | wrong call: the detail shows the right one (`.agents/bin/help`) |

Use `triage --rerun` only to classify. A rerun that passes is FLAKY, not fixed.

CI: no logic in workflow YAML beyond setup and caching; the commit stage stays under ~10 min. Build once, promote the same artifact. Previews deploy automatically; publishing a release needs the user's approval.
