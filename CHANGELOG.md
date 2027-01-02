# Changelog

## Unreleased

### After you upgrade
1. **Want the design canvas?** Merge `design.easel` and the two `design on` entries (`policy.askScripts`, `policy.unattendedAsk`) from `.agents/harness.json.new` first. Without those entries an agent can turn the canvas on without asking.
2. **Copy the subtask rule** from `AGENTS.md.new` ("Board and task state" and hard rule 5) and `.agents/board.md.new` into your own files.
3. **Do you use Claude Code's Bash sandbox?** Add `outsideSandbox` from `.agents/harness.json.new` and name the checks that fail inside it, for example `[".agents/bin/check ios"]`.
4. **Copy the role rule** from `AGENTS.md.new`: the first three lines under "Delegation" replace the line that starts with "Delegate what would flood this context".
5. **Copy hard rule 8** from `AGENTS.md.new`. With the old text agents stop on a warning.

### May change how you work
- **A long command warns instead of being refused.** A Bash command over 10 lines or 600 characters is now judged by the same rules as any other, and you and the agent get one line on how to split it. One that cannot be checked in 3 seconds is refused. To refuse them as before, set `"longCommands": "deny"` in `harness.json`.
- **A session is no longer stopped at 80 KB of tool output.** It gets one line that the context is filling, and may finish its task itself. To get the stop back, set `"delegationLimit": "deny"` in `harness.json`.
- **A chat that hands out tasks organises, and whoever gets a task finishes it.** The first plans, briefs, passes messages on and checks the diff and the pull request itself; it keeps small lookups. The second reports back early only when in trouble. The two warnings about tool output now say what to do in either role, because a hook cannot tell which one it is talking to.
- **A hook's warning no longer makes an agent stop.** Hard rule 8 in `AGENTS.md` says that a warning is advice to weigh and only a deny is binding. Agents never work around a deny; they report a wrong one with its text.
- **A mockup is part of `approve design`.** The approval ends when a file in the issue's mockup folder changes. Notes, backups, and a PNG beside the HTML file it shows do not count. A design with a mockup that you approved before the upgrade needs `approve design` once more.
- **Session start loads at most 4000 bytes of the handoff.** It was the first 30 lines, and one line can be very long. When the handoff does not fit, its title, status and plan come first, and one line says what is missing and where to read it. One that fits is shown whole.

### New
- **Session start says what must run outside the sandbox.** While Claude Code's Bash sandbox is on, one line names `gh`, `git fetch`, `pull`, `push` and `worktree`, `git-task`, and the commands you list in `outsideSandbox`, so they no longer fail once first. Nothing else may leave the sandbox because of it.
- **Choose which approvals the full lane needs.** `lane.approvals` in `harness.json` lists the steps you approve before code unlocks: `["brief", "design", "plan"]` by default, as before. With `["plan"]` you approve once. That approval is refused while the brief or the design is missing or incomplete; a later change to them no longer locks the code. A wrong value counts as all three, and `lint` reports it. See "Design comes before code" in `docs/workflow.md`.
- **Agents record what they find as subtasks.** With an Obsidian board, `.agents/bin/board sub "<title>"` adds a `backlog` note under the current task, without asking; `show` and `list` name the parent. Where worktrees share one work folder, the branch's id picks the parent; without an id, name your task with `--under <task>`. A new top-level task, and changing or deleting anyone else's task, still needs your yes, and other boards work as before. Agents are told to stay inside their task and leave it to the orchestrator whether a subtask is worked on.
- **An optional design canvas.** With `.agents/bin/design on`, mockups open in [Easel](https://github.com/nemodleo/easel), where you and your agents edit the same HTML files instead of passing notes. Off by default, pinned to one version, with its own port for each design folder. See "A design canvas" in `docs/guide.md`.

### Fixed
- **The first command after an install or upgrade no longer waits for macOS.** Setup runs the command policy once in the background, because macOS inspects a new file the first time it runs.
- **A long command could run without any check.** The policy hook needed about 0.1 second per line, and Claude Code drops a hook after 5 seconds, so a push to main behind 60 other lines did not ask. Hundreds of lines now take under a second, and a check that is not done in 3 seconds refuses the command and says how to split it.
- The new-task reminder comes only when a prompt starts another task ("start ABC-12", "fix ABC-12", "ABC-12: add a footer", "next task"). It no longer comes on a session's first prompt, or because a prompt names another issue. Approvals you type are still recorded on every prompt.
- The count of tool output holds only what the agent got back. It also counted the diff Claude Code keeps of files a command changed, the whole file behind an edit, and output that was saved to a file. Edits of notes and session, messaging and file-sending tools are left out.
- The reminder about `.new` files lists them in the same order in every language setting, so `selftest` also passes under `en_US.UTF-8`.
- `approve design` typed in the main checkout reaches a worktree whose design changed after you approved it.

## 0.9.2

### After you upgrade
1. **Start a new session first**, so the new hooks load. Without them your typed approvals are not seen.
2. **Give the upgrade branch a lane:** `.agents/bin/lane fast "harness upgrade to 0.9.2"`. The upgrade is larger than the fast lane allows, so also type `approve fast lane` before its pull request.
3. **Branches that are already open need a lane too**, once you have merged main into them: `lane fast "<why it is small>"`, or `lane full <task>` for a big one.
4. **Merge the new rules into your own files.** The upgrade never overwrites them: `AGENTS.md.new` (lanes, milestones, briefs), `.agents/harness.json.new` (the `lane`, `plan` and `review` settings) and `.agents/board.md.new`. Take "How much review" from `.agents/templates/REVIEW.md`.
5. Run `.agents/bin/doctor` to see what is still missing. `.agents/bin/connect` sets up the board, the notes folders and access.

### May change how you work
- **No code before design.** Code edits are refused until the task has a lane. A small change takes the fast lane with one line on why it is small (`.agents/bin/lane fast "<why>"`) and is stopped if it grows past 10 files or 400 added lines. A new screen, flow or interface takes the full lane, where code stays locked until you type `approve brief`, `approve design` and `approve plan`. Notes, `docs/` and Markdown are never locked. `git-task pr` checks the same (new status `LANE`). An approval ends when what you approved changes. Branches that are already open need a lane once, and `approve fast lane` from you when they are past the limit. Turn it off with `"lane": {"lock": "off"}` in `harness.json`. See "Design comes before code" in `docs/workflow.md`.
- **Review follows the risk.** `git-task pr` and `gate-check 5` refuse a change whose review is missing, did not pass or is older than the code (new status `REVIEW`). A small change with nothing sensitive needs only the checks. The full lane, a change past the fast lane's limits, or an edit to what agents are told (`AGENTS.md`, skills), takes the `grader`. Login, data, payments, public interfaces, CI and the harness's own scripts also take a full code review, and the pull request lists the files for you to read. Type `approve review` to accept a version yourself. Risk is read from file paths: add your own to `review.high` in `harness.json`, or turn it off with `"review": {"require": "off"}`. Copy the new "How much review" part into your own `REVIEW.md`. See "Review follows the risk" in `docs/workflow.md`.
- **The plan waits for you in unattended mode too.** Gates 4 and 5 still pass on their own.
- **`gate-check 2` needs a brief, and `gate-check 3` a filled-in plan.** They passed when nothing had been designed, and on the untouched templates.
- **An agent cannot approve by accident where hooks do not run.** In a cloud session, `lane ok` and `review ok` now refuse on their own (`NOT_USER`) unless you typed the approval or run them in your own terminal.

### New
- **Plans have milestones, and tasks can be built side by side.** Each milestone is something you can try and becomes one pull request. Tasks name their files and what they come after; `bin/plan` finds tasks that would clash and says which can start. `git-task split` gives each its own worktree and agent (3 at most), `git-task join` merges it back once it has touched only its own files.
- **The plan is kept beside the brief,** in `docs/design/<ISSUE>/plan.md`, so it follows you to another computer. A plan in the old scratch folder still works, and one without milestones is one list, done in order.
- **Better briefs for agents.** The new `brief-agent` skill says when an agent is worth it, what the brief must hold and what to leave out. `coder` still runs on Sonnet; the lead can start it on Opus for a hard task. `docs/tokens.md` explains when a Fable lead (`claude --model fable`) pays off.
- **The intake grills you.** `intake-qa` reads the code first, then asks one question at a time about users, main flow, edge cases, failure, data, scope and risk, with a recommended answer. `gate-check 0` checks that every topic is answered, that at least three answers are yours, and that there is a result to check. What the agent assumed is shown to you first.
- **`init` asks where to save, and sets it up.** In a terminal it asks for the board (Obsidian, Linear or none), finds your vault, suggests the project's folder in `AI/Projects`, links the notes folders, sets you as git author for the repository and, if you say yes, gives Claude write access to that folder, `AI/Log` and `AI/Memory`. It shows the plan first and reuses a folder that exists. In a project that already has the harness, run `.agents/bin/connect`. See "Where things are saved" in `docs/install.md`.
- **Linear: pick the team and project in Claude.** Choose Linear at install and say "connect Linear" in your first session. It lists your teams and projects, and creates a project only after your yes. No API key.
- **`doctor` lists what is still missing**, each with the command that fixes it. It changes nothing.

### Fixed
- `lint` took `process.exit(` for the skip marker `xit(`.

## 0.9.1

- **Continue on another computer.** `/handoff` finds work that is only on this computer and offers to commit and push the task branch. It asks first, opens no pull request and never pushes main.
- **Sessions without a task show what is in progress.** With an Obsidian board, a session with no current task, or one whose task is done, lists up to 5 tasks in progress and how to pick one up.
- **A repeated npm failure counts as a repeat.** npm names its log after the time on every failure, so the Stop hook never saw the same failure twice in npm projects and did not ask for a different approach.
- `test_stop_check` no longer runs the project's own checks, so it passes in npm projects.

## 0.9.0

### After you upgrade
1. **Want tasks in an Obsidian vault?** Copy the `obsidian` adapter from `.agents/board.md.new` into `.agents/board.md`, set `provider: obsidian` and `project:`, and on each computer run `git config --global harness.vault ~/path/to/vault`. Then run `.agents/bin/board link`.
2. Start a new session, so the new hooks load.

### May change how you work
- **No pull request reminder without a board.** `pr-board-check` is now silent when the provider is `none`.
- **A bug fix needs proof before its PR opens.** `git-task pr` with a `fix` title stops with `BUG_PROOF_MISSING` until the body has a line `- Bug fix proof: <test> failed before the fix (<failing line>), passes after (<STATUS line>)`, or `- Bug fix proof: no test: <reason>`. The branch is pushed either way, and a PR that is already open is not checked. The script checks that the line is filled in, not that it is true: the coder agent now runs the test before the fix, and `grader` judges the evidence. Copy the new line into your own `REVIEW.md` from `.agents/templates/REVIEW.md`.
- **An agent that is stuck changes approach, then stops.** When a check fails exactly as it did the time before (run times aside), the Stop hook tells the agent to note the dead end and try a different approach. If that fails the same way too, the agent stops and you are told, instead of using up `stopCheckTries`. A failure that changes, for example fewer failing tests, still gets all its tries. `AGENTS.md` has the same rule for work between stops: it is yours, so copy the line from `AGENTS.md.new` after `upgrade`.
- **With an Obsidian board, project notes stay out of git.** The commit hook refuses files in `docs/decisions`, `docs/design`, `docs/spec`, `docs/plans` and `docs/superpowers`; removing them is allowed. Change the list with `notesOutsideGit` in `harness.json`; `[]` turns it off. Other boards work as before.

### New
- **`board link` keeps decisions, designs, plans, specs and handoffs in the vault.** It links the usual paths to the project's folder there. A project folder that exists is reused and no note is overwritten, also after the harness was removed and installed again. See "Tasks in an Obsidian vault" in the README.
- **Sessions start with the vault's rules.** With an Obsidian board the session-start hook loads the vault's `AI/AGENTS.md`, and lists the project's CONTEXT and STATUS notes and the titles in `AI/Memory`.
- **Board provider `obsidian`.** Task notes in a vault on this computer, handled by `.agents/bin/board` at session start and by the board skill instead of board-scout and its cache. Agents may set `status` and `assigned` on their own task without asking; creating, deleting or changing other tasks still needs a yes. See "Tasks in an Obsidian vault" in the README.
- **Vault check for public repositories.** With `publicRepo.enabled` and an Obsidian board, commits, branch names and pull request text are checked for vault paths and copied note text (new `git-task` status `VAULT_LEAK`). It is a safety net with known gaps, listed under "Public repositories" in the README.
- **Moving to another board.** The board skill has steps that migrate only the issues in progress or in review, after one yes, and cancel the old issue only once the new note is complete.
- **Handoffs can live in a folder of their own.** Make `.agents/handoffs` a folder, or a link to synced notes such as an Obsidian vault, and handoffs are loaded from and saved there; logs, session state and `current` stay in `.agents/work`. Without it nothing changes. A link that leads nowhere is reported and nothing is saved elsewhere. Setup links it into worktrees, `--allow-notes-edits` covers it, and `work-gc` never touches it. A handoff left in `.agents/work` is pointed out at session start. The steps, with one folder per project, are in the README under "Handoffs in Obsidian or other synced notes".
- **Failed approaches are written down.** The handoff file has a `## Dead ends` section: what was tried and why it failed. The coder agent reports its own under `DEAD ENDS:` and reads the list before it starts, so a fresh chat or agent does not repeat them.
- **`/harness-upgrade [version]` walks through an upgrade.** It upgrades on a branch, shows what to merge from each `.new` file, runs the self-tests, stops for the restart, then opens the PR and syncs open branches after the merge. It starts only when you type it. Projects get the skill with their next upgrade, so do that one by hand.
- **`session-check <session-id>` says whether a session loaded the hooks now on disk.** A chat that began with `/clear` counts as not reloaded.

### Fixed
- **A message from another Claude session is not a new task.** `new-task-check` read such a message as the user's own words, so a status update that named an issue asked for a handoff. Your own words beside it still count.
- **More kinds of pictures are left out of the tool-output limit.** 0.8.2 stopped counting pictures from Read and most MCP tools. Pictures in notebooks, pictures printed by a shell command, PDFs and MCP file blobs still counted as text.
- **`gate-check` looks inside a linked `docs/design`.** On macOS it skipped the folder and passed.
- **Install and upgrade write nothing through a linked `docs/decisions`.**
- **`lint` accepts a hidden install in an npm project.** It asked for the harness lines in the project's `.gitignore`, which ignore mode leaves alone on purpose.
- **`selftest` passes in hidden installs and public repositories, and in a checkout with worktrees inside it.** Seven tests took the project's own mode, settings or worktrees for the harness's.

## 0.8.2

### After you upgrade
1. **Look at `.agents/work/current`.** It now decides the current issue before the branch name does. Delete it if it names an old task.
2. **Add a `branch:` line to handoffs you want cleaned up later**, for example `branch: fix/ABC-12-login` under the title, with nothing else on the line. `work-gc` keeps every handoff without one.
3. **Public repository?** Copy the `publicRepo` block from `.agents/harness.json.new` into `.agents/harness.json` and set `enabled` to `true`.
4. **Notes folders that are links?** Setup prints the Markdown rules it can add. Run `.agents/setup --allow-notes-edits` yourself if you want them.
5. Start a new session, so the new hooks load.

Edited scripts, hooks and githooks are overwritten, as before. If you changed `.agents/githooks/pre-commit`, compare it first.

### May change how you work
- **`work-gc` only removes a handoff when its own `branch:` line names a branch that is gone.** It used to delete every handoff whose file name matched no branch, which was all of them when branches carry no issue id. When `.agents/work` is a link to a shared folder it removes nothing. `work-gc --apply` now asks in every mode, also unattended, because deleted handoffs cannot be brought back.
- **`git-task finish` stops when a handoff exists only in the worktree**, or differs from the one in the main checkout (`HANDOFF_ONLY_IN_WORKTREE`). Copy it to the main checkout, or delete it if the task is closed, and run it again. Removing the worktree used to delete it silently.
- **Files hidden in `.git/info/exclude` cannot be committed**, also not after `git add -f`. Files that are already tracked can still be changed and deleted.
- **The commit hooks fail when `.agents/harness.json` is not valid JSON or `jq` is missing**, instead of skipping what they cannot read.
- **A check that could not run says so.** The Stop hook and the session-start check used to stay silent when their script had an error. The Stop hook now sends the agent back (up to `stopCheckTries` times) and tells you that nothing is verified.
- **On macOS, `lint` also parses every script in `.agents/` with bash 3.2.** A script of your own that needs a newer bash fails there.
- **Read-only agents are judged on every word in an MCP tool's name.** `ListIssues` and `RetrieveEntities` are allowed; a name with a write word in it, such as `GetAndDelete`, is blocked.

### New
- **Checks for public repositories, off by default.** With `publicRepo.enabled` in `harness.json`, a commit needs a GitHub no-reply address and an installed `gitleaks`, may not add `/Users/<name>` or `/home/<name>` paths, and its message may not have co-author lines, "Generated with" lines or issue ids. See "Public repositories" in the README.
- **Markdown edits in linked notes can stop asking, if you switch it on.** When `.agents/work`, `docs` or a folder in `docs/` links to a folder outside the project, Claude Code asks before every edit there. Setup, install and upgrade now print permission rules for exactly those folders and write nothing. `.agents/setup --allow-notes-edits` adds them to `.claude/settings.local.json` and keeps the rules you have. `AGENTS.md`, `CLAUDE.md`, `REVIEW.md`, skills, agents and rules in those folders still ask. An agent that runs the command is stopped for your OK in every mode. See "Notes in a linked folder" in the README.
- **New worktrees get the main checkout's links.** When `.agents/work`, `docs` or a folder in `docs/` is an untracked link to a folder outside the project, `git-task start` and setup make the same link in the worktree. `.agents/setup --links <dir>` does it for a worktree you made by hand.

### Fixed
- **Scripts run on macOS's own bash 3.2.** `setup`, `lint` and `repair` did not parse there.
- **Setup puts no blank templates in a linked `docs/design`.**
- **Branches without an issue id are fine.** `chore/release-0-8-1` was read as issue "release-0".
- **`git-task pr` works in a repository without the harness.** It refused every title.
- **`check` says `LOG_FAILED` when it cannot write its log**, instead of reporting a failed check.
- **`repair --check` exits 0 when it says HEALTHY**, and `repair` looks for hooks in the folder it repairs, not the one you stand in.
- **Hooks work with very large texts on Linux.** Linux refuses an argument over 128 KB, so a failing check with one very long output line did not send the agent back, and a very large handoff could cost the session its start message.
- **Pictures no longer count as text** in the reminder to delegate.
- **The handoff reminder reacts to your own words only**, not to text in agent reports, notifications or pasted blocks.

## 0.8.1

### Fixed
- **`upgrade` keeps the skills, subagents and templates you edited.** They used to be overwritten without a word. Now a file under `.agents/skills/`, `agents/`, `templates/` or `rules/` is replaced only if you never changed it. If you did, yours stays, and the harness version is saved beside it as `<file>.new`, only when it changed since your last upgrade. This also works on the first upgrade from 0.6.0 or later. The installer records what it installed in `.agents/BASELINE`: commit that file with the upgrade. Edited scripts, hooks and tests are still overwritten.
- **`selftest` passes in projects with their own setup.** Two tests failed in a project with `.github/rulesets/` or with a board named in `.agents/board.md`, and one with `.new` files left to merge.

### Faster
- **`selftest` takes about a third less time** (59 s to 38 s on four cores), with the same cases: the two slowest tests run their independent cases side by side.
- **`lint` is faster with shellcheck installed** (5 s to under 2 s, and about 0.7 s once the scripts are known to be clean). It checks scripts in parallel, and skips one it found clean until that script changes. The Stop hook runs `lint`, so the agent also finishes sooner. With shellcheck, `selftest` goes from 95 s to 39 s.
- **`upgrade` compares files in one step** instead of one process per file (about 390 ms to 135 ms when nothing changed).

## 0.8.0

### May change how you work
- **Unattended mode is the default, also after `upgrade`.** A project whose `harness.json` has no `policy.mode` now runs unattended: only your decisions ask, what cannot be undone is denied with a reason, and the rest is left to Claude Code's own check (see the entry under New). It is made for Claude Code's auto mode; with auto mode off, Claude Code prompts for those commands itself. To keep the old behaviour, where every flagged command and gate asks you, set `"policy": { "mode": "attended" }` in `.agents/harness.json`, or start a session with `HARNESS_MODE=attended`.
- **A new test skip fails lint.** `lint` looks at the lines added since the branch left main and fails on a skip marker (`@Ignore`, `@Disabled`, `XCTSkip`, `it.skip(`, `xit(`, `t.Skip(`, `@pytest.mark.skip` and others; the list is `skipMarkers` in `harness.json`). A skip that is right carries `skip-ok: <reason>` on the same line. The rule "a failing test is never skipped" was prose only.
- **The Stop hook sends the agent back up to three times.** It used to send it back once and then let it finish on failing checks. Now it blocks up to `stopCheckTries` times in a row (default 3), then lets the agent stop and tells you that the checks still fail.
- **The acceptance stage runs on every pull request.** It used to run on main and nightly only, so on a pull request the job was skipped, and GitHub counts a skipped job as passed. With no acceptance checks it ends in seconds. `ci.yml` is yours, so take the change from `ci.yml.new` after `upgrade`.
- **Skipping the git hooks is blocked.** `git commit --no-verify` (or `-n`), `git push --no-verify` and pointing `core.hooksPath` away from `.agents/githooks` are denied in every mode, with a reason. Hard rule 8 said this in prose only.
- **`init` installs for Claude only by default.** A first install used to add the files for Codex, Gemini and Antigravity too. In a terminal, `init` now shows the agents as a list with Claude ticked (space to toggle, enter to confirm); otherwise name them (`init claude codex`) or add them later (`agents claude,codex`). Installed projects keep the agents they have.
- **No board, no board reminder.** The session-start line "get the issue from the board" now shows only when `.agents/board.md` names a provider other than `none`.
- **Publishing a release asks.** Pushing a tag (`--tags`, `--follow-tags`, `refs/tags/…`, `v1.2.3`), `gh release create/delete/edit/upload` and `npm`, `pnpm`, `yarn`, `cargo`, `gem`, `twine` and `pod` publishing ask in every mode. `git push --tags` used to pass without a prompt.
- **`help` says what each command is for and when to use it.** Every script in `.agents/bin/` has a new `# what:` header line, for example `lint: run the harness and project linters; before every commit and after editing scripts`. `help` prints that line, then the usage line for commands that take arguments, so an agent can pick the right command without opening the scripts. `lint` now requires the `# what:` line in headers on lines 2 to 5, so add one to any script you promoted yourself.

### New
- **Every message that stops for you has the same first three lines.** `NEEDS YOU:` (what you must do, or "nothing"), `REVIEW:` (paths or links, most important first) and `RESULT:` (one line), then optional details. The layout is `.agents/templates/stop.md`; `AGENTS.md`, `gate-review` and `handoff` point to it. `AGENTS.md` is yours, so copy the line from `AGENTS.md.new` after `upgrade`.
- **`REVIEW.md` tells the reviewer what matters.** `init` writes a short `REVIEW.md` in the repo root: what blocks a merge, what is only a note, that every finding needs a file, a line and evidence, at most five notes and two rounds. `grader` and gate 5 read it. It is yours to edit; after `upgrade`, copy it from `.agents/templates/REVIEW.md` if you want it.
- **`repair --remote` checks the branch rule on GitHub.** It asks GitHub (through `gh`) whether the default branch requires a pull request and the ci `commit` check, and lists what is missing. Hooks do not run in every session, so that rule is what holds where they do not. Nothing is asked without `--remote`, and repair never changes GitHub settings.
- **`init` writes code owners, and a license when asked.** A first install adds `.github/CODEOWNERS` covering `.github/`, `.agents/`, `.claude/`, `AGENTS.md` and `CLAUDE.md`, with the owner from the GitHub remote or `--owner=<login>`; an existing file is kept. `--license=mit` adds a `LICENSE` with your git name and the year; the default is none. `init` also prints the branch rule to set on GitHub. Not in `ignore` mode, and not on `upgrade`.
- **One small logical change per commit** is now a line in `AGENTS.md` (copy it from `AGENTS.md.new` after `upgrade`).
- **Home-folder keys cannot be read.** New installs deny `Read(~/.ssh/**)`, `Read(~/.aws/**)` and `Read(~/.gnupg/**)` in `.claude/settings.json`. That file is yours, so add the three lines after `upgrade`.
- **A plan for the rest.** `docs/article-follow-ups.md` lists what the harness takes from the article "Rethinking Claude Code best practices": done, proposed in order, and left out on purpose.
- **Unattended mode, for projects that run by themselves.** `policy.mode` in `.agents/harness.json` (or `HARNESS_MODE` for one session) is `unattended` or `attended`; run Claude Code in auto mode with unattended. The command policy then asks only for what is yours to decide (merge, push to main, force push, `gh api` writes, infra and deploy commands, the scripts in `policy.unattendedAsk`), denies what cannot be undone with a reason so the agent takes another route (`reset --hard`, `clean -f`, checkout or restore of files, `stash drop`, `branch -D`, `sudo`, deleting or writing outside the repo), and leaves everything else to Claude Code's own check. `git-task pr`, `git-task finish`, `work-gc --apply` and `detect --apply` run without asking, gates 3 to 5 pass on `gate-check`, grader and green checks with the evidence in the PR, and the Stop hook runs the commit-stage checks too. It is the default; `attended` keeps the earlier behaviour. See "Let a project run by itself" in the README.

### Fixed
- **Agent effort is now set.** The six agents said `Effort: low.` (or medium, high) in their text, which Claude Code does not read. Each now has an `effort:` line in its header (scout and board-scout low, coder medium, architect, grader and ui-critic high), and `lint` requires it.
- **The checks skill matches the scripts again.** Its table now has `gate-check 2` (which the design skill runs) and `gate-check artifacts`, and the eight status codes it lacked: `OK_PASSING` (triage), `OK_NOTHING` and `OK_REMOVED` (work-gc), `OK_NONE` (repeats), `NO_JQ`, `NO_CLAUDE` and `NO_CASES` (eval) and `USAGE`. A selftest fails when a covered script prints a code the table does not have.
- **Files up to about 400 lines are read directly.** `AGENTS.md` and the scout agent said to delegate anything over ~200 lines, which sent small files to a subagent. Both now say ~400 lines, about the 15 KB where the hook warns on one result (`nudgeResultKB`). `AGENTS.md` is yours, so copy the line from `AGENTS.md.new` after `upgrade`.

## 0.7.1

### May change how you work
- **Context reminders now trigger at token counts instead of percentages.** They fire at 150K (`/compact?`) and 250K (`/handoff → /clear`), for every window size. Output quality slips as context grows no matter how big the window is. On a 1M window, the old 50% and 70% marks fired at 500K and 700K, far too late. The status line shows tokens used (`◕ 152K · Opus · …`). You can change both numbers under `context` in `harness.json` (`compactAt`, `clearAt`, where 0 turns a reminder off). `harness.json` belongs to you, so after `upgrade` copy the `context` block over from `harness.json.new`. Without it, the defaults apply. If you installed the status line globally, run `.agents/bin/install-statusline --apply` again.
- **A new or cleared chat checks the board before it starts.** When the branch names an issue, the session-start hook adds one line telling the agent to get that issue from the board (board skill) for status changes or comments newer than the handoff, even when a local handoff file exists; the board wins. Not after `/compact`, which keeps the task in context. A hook cannot call the board itself, so this costs one `board-scout` lookup per session.

### New
- **A code review before verify passes, and every stop lists the files to review.** Gate 5 now includes a code review of the diff (`/code-review` in Claude Code, else `grader` on `git diff main...`), saved to `.agents/work/scratch/<ISSUE>/code-review.md`. `gate-check 5` fails until that file exists, and the gate passes only after you OK the findings. At each gate and handoff, the agent lists the files you should review as paths (the gate's file, then the changed files) before it asks to continue. A new README section, "Safe human-in-the-loop process", shows every stop.
- **Gate 3 plans name exact lines, changes and tests.** The new template `.agents/templates/plan.md` gives each task its files at `path:line`, the change as a snippet, the test to write or run with its expected result, a verify command and the agent. The plan goes in `.agents/work/scratch/<ISSUE>/plan.md`, and `gate-check 3` fails when the file is missing or a task lacks one of these, naming the task and the missing part. The handoff still lists the steps. This only affects the full gates; the fast lane is unchanged.
- **Agent reports carry code references.** The report template gains a `REFS:` line with up to 5 `path:line` entries the caller needs next, each with a few words, so the main session does not search for them again. Every agent's report fields and the footer added to subagent prompts ask for it. Use `none` when it does not apply.

### Fixed
- **Read-only git no longer asks when it uses `git -C <path>`.** The command policy now reads `git -C <path>`, `--no-pager` and `--no-optional-locks` as plain git, so `git -C .claude/worktrees/<branch> status -sb` and compound reads like `git -C <worktree> status; wc -l <file>; tail <file>` run without a prompt. Writes and destructive git still ask with `-C` too (force push, push to main, `reset --hard`, `clean -f`, `branch -D`), and before this fix they only asked by luck. Other global options such as `-c` still ask, because they can run programs.
- More read-only git commands are on the allow list: `describe`, `shortlog`, `rev-list`, `merge-base`, `cat-file`, `ls-remote`, `reflog` (`reflog delete` and `expire` ask), `tag --list` / `tag -l`, `config --get` / `config --list`. `harness.json` is yours, so after `upgrade` copy these from `harness.json.new`; the `-C` fix works without it.
- `git-task finish` no longer says `OK_CLEANED` while the worktree and branch are still there. It finds the worktree that has the branch checked out (any folder name), never removes the main checkout, and ends with the new `FAILED` code when the branch could not be deleted.
- `git-task merge` no longer says `GH_FAILED` when the PR was merged and only a later gh step failed (for example `--delete-branch` cannot check out main because another worktree has it). After a failure it reads the PR's real state first.

## 0.7.0

### May change how you work
- **AGENTS.md is less than half as long** (10.8 KB to 5 KB, 89 lines to 52). It keeps project facts, eight hard rules and the working rules. Rules a hook already enforces are one line each (Bash descriptions, command length, commit format, nesting depth); the gate table, gate details and CI notes moved into the `gate-review`, `board` and `checks` skills, which load only when used. A new `Build and test` line under "This project" asks for the commands and anything non-standard about the repo. After `upgrade`, merge `AGENTS.md.new` by hand.
- **The fast lane is the default.** A change with no new screen, flow or public interface that fits one session goes build, `check` and `lint`, PR, one handoff, with `grader` only for criteria the checks cannot prove. The full gates stay for a new screen or flow, a new interface, or work that spans sessions.
- **Delegation is triggered by output size only.** The warning after 15 direct tool calls is off (`nudgeAfter: 0`); the 40 KB warning, the 15 KB single-result warning and the 80 KB stop stay. `harness.json` is yours, so set `nudgeAfter` to 0 there to get this, or keep 15.
- **Claude Code's auto memory is off in new installs** (`"autoMemoryEnabled": false` in `.claude/settings.json`). The handoff file carries task state and AGENTS.md, tests and checks carry what lasts, so a third, self-written store only adds tokens to every session and can disagree with them. Existing notes are not deleted. To keep it, remove the line; to get this in an installed project, add the line to your own `.claude/settings.json`.
- **The agent cannot finish on failing checks.** A new Stop hook runs `.agents/bin/lint` when the agent wants to end its turn with uncommitted changes, and sends it back once with the failing lines. It is silent when nothing changed or the checks pass, and a passing result is remembered until the files change. Adjust: `stopCheck` in `harness.json` (`lint`, `commit` to also run the commit stage, `off`). Wire it in your own `.claude/settings.json` from the `.new` file.
- **Ad hoc commands follow the Bash sandbox.** `policy.adhoc` has a new value, `sandbox`, the default in new installs: ad hoc commands still ask, unless you turned on Claude Code's Bash sandbox with auto-allow (`/sandbox`); then they run inside the sandbox without a prompt. Deleting (`rm`, `find -delete`), remote writes (`gh api`), scripts outside `.agents/` and everything on the ask lists (force push, push to main, destructive git, `sudo`) still ask. The sandbox is not a security boundary.

### New
- `.agents/bin/eval [name]`: runs the cases in `.agents/evals/cases.json` headless (`claude -p`, in a throwaway worktree of HEAD, with a turn and spend cap per case) and judges only what the agent did: commands run or avoided, tools and skills used, the reply. Five starter cases cover the hard rules. It costs tokens and nothing runs it for you; add a case whenever the agent breaks a rule in real work.
- `.agents/bin/context-audit`: lists what a new Claude Code session loads from disk, biggest first (instruction files, auto memory, skill descriptions per plugin, MCP servers by name), and suggests what to turn off for this project. Read-only; tool definitions and claude.ai connectors are not on disk, so confirm with `/context`.
- README section "Saving tokens": how `context-audit`, `/plugin` and `/mcp`, the context reminders and `cost` fit together.

## 0.6.1

### New
- `.agents/bin/cost [branch-or-issue]`: lists Claude Code sessions with their estimated cost and API time, and sums them, so a change to the harness can be compared before and after on real tasks. The status line saves each session's figures to `.agents/work/.cost/` (Claude Code's own list-price estimate; other clients are not recorded). A session counts for the branch it was last on.

## 0.6.0

### May change how you work
- **Bash needs a description.** Every Bash call must say what it does and why (4+ words); a call without one is denied, for the lead and for subagents. Commands over 10 lines or 600 characters are denied: split them or write a script file. Adjust: `maxCommandLines`, `maxCommandChars` in `.agents/harness.json` (0 = off).
- **More commands ask.** Destructive git (restore, checkout of a path or `-f`, stash drop/clear/pop/apply, `branch -D`/`-f`, pushes that force, delete, mirror or target main), `sudo`, unknown env prefixes, process substitution, options that write files or run programs (`sort -o`, `rg --pre`, `date -s`, `git rebase --exec`, ...), and output redirects outside the repo and temp folder. Harness scripts that are not committed, or differ from git HEAD, ask every time. Adjust: `policy` and `askScripts` in `harness.json`. These lists prevent accidents; they are not a sandbox.
- **More harmless commands run silently** (`mkdir`, `printf`, `test`, `date`, `du`, `tree`, `find` and `sed` in read-only forms, ...). Same `policy.allow` list.
- **Delegation limits.** The lead gets a warning after 15 calls, 40 KB of tool output, or one result over 15 KB, and is stopped at 80 KB until it delegates to an agent or reports to you. Adjust: `nudgeAfter`, `nudgeKB`, `nudgeResultKB`, `stopAfter`, `stopKB` (0 = off).
- **Handoff asks what to take along.** Say "I want to clear this chat and continue after"; the agent saves first, then offers a picker. You still type `/clear`.
- `scout` and `board-scout` can use MCP connectors, read-only (a hook denies write actions).
- **Fewer prompts.** Commands that pass every check are approved outright, so Claude Code no longer prompts for them; file work and clean draft or scratch scripts confined to `.agents/work/` and `.agents/bin/playground/` run without asking (edits there too). Playground drafts that use network, git push/reset, `rm -r`, `sudo` or paths outside the repo still ask. Adjust: `policy.autoAllow` (`off` restores Claude Code's own prompts).
- **Designs and diagrams live in the repo.** Mockups, briefs and design decisions go in `docs/design/` (README with reading rules and a mockup index, `decisions.md`, nested `CLAUDE.md`), architecture diagrams beside the architecture docs (`docs/architecture/` by default, Mermaid first). A published artifact is only a copy: `gate-check` 2, 4 and 5 fail on an artifact link with no exported copy in `docs/design/` and on broken relative links in its README or `decisions.md`. The board only gets links to files on main. Adjust: `design.artifactHosts`, `design.ui` in `harness.json`.
- **Edit files with Edit/Write, not `sed -i`.** AGENTS.md rule; a `sed -i` prompt now points to the Edit tool. Keep Bash calls short so one writing part does not make a whole chain ask.

### New
- `repair [--dry-run]` (npx, or `.agents/bin/repair` offline): finds, explains and fixes missing harness files, non-executable scripts, broken `.claude` links and git hooks that are off; reports hooks the settings do not run (a `.new` lands beside your settings) and invalid JSON; lists leftovers of unselected agents. It never overwrites your files, deletes, or changes the installed version. Run it with the version in `.agents/VERSION` (0.5.0 has no tag: use `upgrade` first).
- `agents [list]`: shows the project's agents; with a list it switches them (same as `migrate --agents=`).
- Session start warns you in one line when hooks are missing or unwired, links are broken or git hooks are off.
- Hook events are logged to `.agents/work/harness-events.log` and shown to you; the handoff lists them as "Harness gaps".
- Ad hoc multi-step commands that repeat three times get a reminder to draft a script in `.agents/bin/playground/`.
- AGENTS.md rule: never skip a hook or skill; stop, report, suggest fixes.
- AGENTS.md rule: one task per agent. Follow-ups are for corrections to the same work; a new task gets a new agent, and finished parts are delivered as they are ready.
- Context reminders at 50% and 70%.
- After `upgrade`, every new session reminds you (and the agent) to merge each `.new` into the file beside it and delete the `.new`; the reminder goes away once none are left. `upgrade` also says to start a new Claude session, and a running session says once when the harness changed since it started (hooks and settings only load at startup; `/clear` is not enough).
- `gate-check 2` (design gate) and `gate-check artifacts`. Setup creates `docs/design/` files from `.agents/templates/design/` for projects with UI, only when missing; `upgrade` lists artifact links that still need an export.

### Fixed
- Harness tests (`agents_select`, `harness_install`) failed in projects without Codex; they now test the clients present, and a new test runs them on client subsets. Upgrading used to overwrite local workarounds in them; none are needed now.
- `git-task start` puts worktrees inside the repo (`.claude/worktrees/`, git-ignored; set `worktreeDir` in `harness.json`). Worktrees in the old `../<repo>-worktrees/` folder are still found by `finish`.
- `git-task pr` shows the last 3 lines of gh's error and uses the remote's real default branch when `origin/HEAD` is stale.
- `.agents/bin/repeats` never found candidates because the command key was too fine-grained; it now groups by program and subcommand.
- Denies for long or undescribed commands now come before the ask prompt.
