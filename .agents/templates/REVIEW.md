# REVIEW.md

What a reviewer, person or agent, should care about in this project. Keep it short and edit it to fit: the reviewer reads this before the diff.

## Blocking (fixed before merge)
- Wrong behaviour a user would notice: data lost or shown to the wrong person, a crash, a broken main flow.
- A security problem: a secret in the code, a missing permission check, unvalidated input reaching a query, a file path or a shell.
- A check that was weakened: a test deleted or skipped, an assertion loosened, a hook or CI step turned off.
- A bug fix with no proof: nothing shows a test that failed before the fix and passes after it, and no reason why a test is not possible.
- The change does not do what the pull request says, or does more than it says.

## Worth a note (the author decides)
- A simpler way to do the same thing, or code that repeats something the codebase already has.
- Risky logic with no test.

## Not a finding
- Style that a formatter or linter owns, naming taste, anything outside the diff.

## How much review
`.agents/bin/review` says what a change needs, by risk:
- Low (small, nothing sensitive): the checks.
- Normal (a new screen, flow or interface, a large change, or what agents are told in `.agents/` and `AGENTS.md`): also the grader.
- High (login, data, payments, a public interface, the harness and CI): also a full code review, and the owner reads the files listed in the pull request. More paths that count as high go in `review.high` in `.agents/harness.json`.

## How to report
- Every finding has a file and line, what goes wrong, and how you know (a failing command, a trace through the code). No evidence, no finding.
- Blocking findings first. At most five notes.
- Two rounds at most. After the second, list what is still open for the owner instead of reviewing again; the owner can accept that by typing `approve review`.
