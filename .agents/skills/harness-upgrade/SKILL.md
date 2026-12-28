---
name: harness-upgrade
description: Upgrade agent-harness in this project, from release notes and .new files to the PR and open branches. Only when the user types /harness-upgrade; never start it yourself.
disable-model-invocation: true
argument-hint: "[version]"
---
# Upgrade the harness

Three runs, with a restart and a merge between them, because hooks and settings load only when a session starts. The state is in `.agents/work/harness-upgrade.md`. Pick the run:

1. That file exists here: its `next:` line says `verify` (run 2) or `finish` (run 3).
2. It does not, but `git worktree list` shows a `chore/harness-*` branch: an upgrade is under way there. Tell the user to open Claude in that folder and run `/harness-upgrade`. Stop.
3. Otherwise run 1.

Commits, PRs and branches go through the `git` skill. Every stop uses `.agents/templates/stop.md`.

**Mode `ignore`** (`cat .agents/MODE`): the harness is not in git. Upgrade in the main checkout, and skip every branch, commit, PR and sync step. Run 2 is then the last one.

## Run 1: upgrade
1. **Version.** Use the one the user gave, else the newest from `gh release list --repo AndiCoding/agent-harness` (without `gh`: `git ls-remote --tags https://github.com/AndiCoding/agent-harness`). Compare with `.agents/VERSION`; stop if it is not newer.
2. **Notes.** Read the release notes of every version in between (`gh release view vX.Y.Z --repo AndiCoding/agent-harness`). Keep each "After you upgrade" step and what may change how the user works.
3. **Branch.** `.agents/bin/git-task start chore/harness-X-Y-Z`. Do the rest in that worktree.
4. **Preview.** `npx --yes 'github:AndiCoding/agent-harness#vX.Y.Z' upgrade --dry-run`. Show the `summary` line and the notes that matter here. Name every harness script, hook or test under `updated` that this project edited itself (`git log --oneline -- <file>` shows commits other than upgrades): those edits get overwritten.
5. **Upgrade.** The same command without `--dry-run`. `STATUS: OK_UPGRADED` or `OK_WITH_NEW`: go on. `OK_UP_TO_DATE`: stop. Anything else: show it and stop.
6. **Merge the `.new` files** that the summary lists. For each, diff it with the file beside it and sort the differences: new from the harness (take it), the project's own value (keep it), both changed (the user's choice). Show one list for all files and ask once. Then edit the project's file and delete the `.new`. Never copy a `.new` over the project's file.
7. **Follow the notes.** Do the "After you upgrade" steps that apply. A step the notes leave to the user goes in the handoff.
8. **Prove it.** `.agents/bin/selftest`, then `.agents/bin/lint`. If one fails, fix it or stop; do not go on with a red result.
9. **Commit** as `chore: upgrade agent-harness to X.Y.Z`. Do not push yet.
10. **Handoff.** Write `.agents/work/harness-upgrade.md` in the worktree from the handoff template, with `branch:` and, under it, `next: verify`. Add the old and new version, what may change how people work (from the notes), what was merged or kept, the results from step 8 and what is left for the user: run 2 writes the PR from this file.
11. **Stop.** `NEEDS YOU:` quit Claude, reopen it in the worktree (give the full path) and run `/harness-upgrade`. Say that `/clear` is not enough. Do not go on to run 2 in this session, also not when asked: the old hooks are still loaded.

## Run 2: verify and open the PR
1. `.agents/bin/session-check ${CLAUDE_SESSION_ID}`. `OK_FRESH`: go on. `RESTART`: give the user the reason and the path, and stop. In an agent other than Claude Code, ask the user whether this is a new session instead.
2. Check that `.agents/VERSION` is the new version, no `.new` files are left, and `.agents/bin/repair --check` says `HEALTHY`.
3. If anything had to be fixed, run `selftest` and `lint` again and commit. A change to hooks, settings or `harness.json` needs another restart: stop as in run 1, step 11.
4. `.agents/bin/review`: files that are exactly as the release has them do not count. Hooks, scripts or settings you merged by hand do, and need the reviews it names (gate-review skill, "Review by risk").
5. `.agents/bin/git-task pr "chore: upgrade agent-harness to X.Y.Z" <body-file>`. In the body: both versions, what may change how people work, each merge decision and the results.
6. Set `next: finish` and stop. `NEEDS YOU:` review and merge the PR, then run `/harness-upgrade` here again. In mode `ignore`, delete the handoff instead: done.

## Run 3: after the merge
1. `gh pr view <branch> --json state`. Not `MERGED`: say so and stop. Never merge it yourself.
2. **Open branches.** List the other worktrees and their branches, and ask which to bring up to date. In each chosen one run `.agents/bin/git-task sync`. It stops by itself on `DIRTY` and `CONFLICT`: report those and leave them alone. Name local branches without a worktree; do not check them out.
3. Delete `.agents/work/harness-upgrade.md`, then run `.agents/bin/git-task finish <branch>` from the main checkout (the first line of `git worktree list`).
4. **Stop.** `NEEDS YOU:` quit this session, because its folder is gone, and restart any other Claude session in this project so it loads the new hooks. List what the notes left to the user.
