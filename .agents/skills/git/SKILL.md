---
name: git
description: Branch, worktree, sync, PR, merge and cleanup through .agents/bin/git-task. Use for any git workflow step instead of raw git/gh commands. Each call ends with one STATUS code; this table says what to do next, so do not reason it out again.
---
# Git workflow (`.agents/bin/git-task`)

Read only the last line, `STATUS: <CODE> [detail]`, then do the matching action. Exit 0 = OK_*, 1 = needs action, 2 = usage.

| Step | Command |
|---|---|
| New task | `git-task start <type>/<ISSUE>-<slug>`, or `<type>/<slug>` with no id (always so for an obsidian task in a public repo) (worktree in `.claude/worktrees/`, set `worktreeDir` in harness.json; older `../<repo>-worktrees/` ones are still found; untracked `.agents/work`, `.agents/handoffs` and `docs` links of the main checkout that lead outside it are linked there too, or `.agents/setup --links <dir>` for one made by hand) |
| Where am I | `git-task status` |
| Build tasks side by side | in the milestone's worktree: `git-task split <task>...`, later `git-task join <task>` for each (gate-review skill, "Build a milestone") |
| Catch up with main | `git-task sync` (rebase; aborts cleanly on conflict) |
| Open PR | `git-task pr "<type>(scope): summary" [body-file]` (body from `.agents/templates/pr.md`) |
| Merge | `git-task merge` (asks the user first: one-way door) |
| After merge | `git-task finish <branch>`, then the handoff skill's Close |

| CODE | Means | Next step |
|---|---|---|
| OK_CREATED / OK_EXISTS | worktree ready (path in detail) | work in that path |
| BAD_NAME | branch breaks `<type>/<ISSUE>-<slug>` (the id is optional) | fix the name, rerun |
| NO_BASE | base branch not found | `git-task list`; ask which base |
| OK_CLEAN | nothing to push | continue |
| DIRTY | uncommitted changes | commit (Conventional Commit) or ask the user; never stash silently |
| AHEAD | commits not pushed | `git-task pr` or push the branch |
| BEHIND | main moved | `git-task sync` |
| DIVERGED | both moved | `git-task sync` |
| NO_UPSTREAM | branch never pushed | `git-task pr` |
| OK_UP_TO_DATE / OK_REBASED | on top of main | rerun `.agents/bin/check --stage commit` after OK_REBASED |
| CONFLICT | files in detail; rebase or join aborted, tree unchanged | from `sync`: show the files to the user; resolve only with their OK. From `join`: merge the milestone's branch into the task's worktree, resolve there, rerun `join` |
| NO_REMOTE | no `origin` | ask the user for the remote; do not create one |
| FETCH_FAILED | network or auth | tell the user; stop |
| ON_MAIN | on the main branch | `git-task start` first |
| BAD_TITLE | PR title not a Conventional Commit | fix the title, rerun |
| OK_SPLIT | a branch and worktree per task (paths above) | one coder per worktree |
| NOT_READY | the plan does not let that task start now | `.agents/bin/plan next` |
| OK_JOINED | merged, marked done, worktree gone | `.agents/bin/plan next` |
| NO_TASK_BRANCH | that task was not split off, or is joined already | `git-task list` |
| NO_COMMITS | the coder committed nothing | look in its worktree; send it back, or `git-task unsplit <task>` when the task needs no branch |
| OK_UNSPLIT | the empty task branch is gone; the task is still open | `.agents/bin/plan next`, or `plan done <task>` if there was nothing to do |
| HAS_COMMITS | `unsplit` refused: the branch holds work | `join` it; to throw it away, ask the user |
| TASK_DIRTY | uncommitted work in the task's worktree (files above) | the coder commits or removes it; rerun `join` |
| OUTSIDE_TASK | the task changed files that are another task's (lines above) | take the change out, or give the file to this task in the plan if the other one is done; rerun `join` |
| TASKS_OPEN | `pr` refused: tasks are still in their own branches | `git-task join` each |
| LANE `<code>` | the branch has code but no lane, a full lane without every approval, or a fast lane that grew too big; nothing pushed | the `lane` rows in the checks skill |
| REVIEW `<code>` | the change's risk takes a review that is missing, did not pass, or is older than the code (lines above); nothing pushed | the `review` rows in the checks skill |
| VAULT_LEAK | public repo with an obsidian board: a vault path or note text in the branch name, PR title or body (lines above) | rewrite in your own words (or pick another branch name), rerun; never copy from notes |
| PUSH_REJECTED | pre-push checks failed or remote ahead (lines above) | if checks: fix and rerun; if remote ahead: `git-task sync` |
| BUG_PROOF_MISSING | a `fix` PR whose body does not show the bug's test failing before and passing after; branch pushed, PR not opened | run the new test without the fix, note the failing line, then with the fix; add `- Bug fix proof: <test> failed before the fix (<line>), passes after (<STATUS>)` to the body and rerun; only when no test is possible, `- Bug fix proof: no test: <reason>` |
| OK_PR_CREATED / OK_PR_EXISTS | PR url in detail | give the url; the board pr-impact runs next (obsidian: `board review`, see the board skill) |
| NO_GH | gh missing or not signed in | ask the user to install / `gh auth login` |
| GH_FAILED | gh call failed | show the command; ask the user |
| FAILED | a git step failed (`worktree add`, or `finish` could not delete the branch, e.g. the main checkout has it) | read the detail; switch the main checkout to another branch, rerun `finish`; else ask the user |
| NO_PR | no open PR for this branch | `git-task pr` |
| NOT_MERGEABLE | conflicts with main | `git-task sync`, push, rerun |
| CHECKS_FAILING | CI red | `.agents/bin/triage <check>` locally; fix; push |
| OK_AUTO_MERGE | merges when checks pass | wait; tell the user |
| OK_MERGED / OK_ALREADY_MERGED | done | `git-task finish <branch>` |
| NOT_MERGED | finish refused | merge first |
| HANDOFF_ONLY_IN_WORKTREE | finish refused: a handoff (files in detail) exists only in the worktree; nothing removed | copy it to the main checkout's folder named above the STATUS line, or delete it if the task is closed; rerun `finish` |
| OK_CLEANED | worktree and local branch removed, main pulled | handoff Close |
| USAGE / NOT_A_REPO | wrong call | read `.agents/bin/help` |
