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
| | NO_CHECKS | tell the user the stage has no checks in `.agents/harness.json` |
| | UNKNOWN_CHECK | `check --list` |
| `triage <name> [--rerun]` | BUILD | fix the compile error in the lines shown |
| | REAL_FAIL | a test caught a bug: fix the code, not the test (unless the test is wrong: say why) |
| | ENV | missing tool/SDK/network: tell the user what is missing; do not work around |
| | FLAKY | passed on rerun: propose a board issue (after a yes); never count it as green |
| | UNKNOWN | read the last 40 lines of the log, then decide |
| `lint` | OK / PROBLEMS `<n>` | fix each listed line |
| `selftest` (only after editing `.agents/` files; never for project work) | OK / FAILED `<tests>` | fix the script or hook, never the call site; rerun selftest |
| `gate-check <3\|4\|5>` | OK | ask the user for the gate OK |
| | FAILED `<n>` | fix each FAIL line, rerun |
| `board-cache` | FRESH | use the lines shown; no board call |
| | STALE / MISSING / TOO_LONG | board-scout `related` |
| `work-gc` | OK_DRY_RUN `<n>` | show the list, `--apply` after a yes |
| `repeats` | CANDIDATES `<n>` | propose a script for the top one (playground → verify → promote) |
| `eval` (costs tokens: only when the user asks, or after a yes) | OK `<n>` passed | report the cost; nothing else to do |
| | FAILED `<names>` | read `.agents/work/evals/<name>.jsonl`; fix the rule, skill or hook, not the case; rerun that case |

Use `triage --rerun` only to classify. A rerun that passes is FLAKY, not fixed.

CI: no logic in workflow YAML beyond setup and caching; the commit stage stays under ~10 min. Build once, promote the same artifact. Previews deploy automatically; publishing a release needs the user's approval.
