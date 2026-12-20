# Changelog

## Unreleased

### May change how you work
- **Skipping the git hooks is blocked.** `git commit --no-verify` (or `-n`), `git push --no-verify` and pointing `core.hooksPath` away from `.agents/githooks` are denied in every mode, with a reason. Hard rule 8 said this in prose only.
- **`init` installs for Claude only by default.** A first install used to add the files for Codex, Gemini and Antigravity too. In a terminal, `init` now shows the agents as a list with Claude ticked (space to toggle, enter to confirm); otherwise name them (`init claude codex`) or add them later (`agents claude,codex`). Installed projects keep the agents they have.
- **No board, no board reminder.** The session-start line "get the issue from the board" now shows only when `.agents/board.md` names a provider other than `none`.
- **Publishing a release asks.** Pushing a tag (`--tags`, `--follow-tags`, `refs/tags/…`, `v1.2.3`), `gh release create/delete/edit/upload` and `npm`, `pnpm`, `yarn`, `cargo`, `gem`, `twine` and `pod` publishing ask in every mode. `git push --tags` used to pass without a prompt.

### New
- **Every message that stops for you has the same first three lines.** `NEEDS YOU:` (what you must do, or "nothing"), `REVIEW:` (paths or links, most important first) and `RESULT:` (one line), then optional details. The layout is `.agents/templates/stop.md`; `AGENTS.md`, `gate-review` and `handoff` point to it. `AGENTS.md` is yours, so copy the line from `AGENTS.md.new` after `upgrade`.
- **`init` writes code owners, and a license when asked.** A first install adds `.github/CODEOWNERS` covering `.github/`, `.agents/`, `.claude/`, `AGENTS.md` and `CLAUDE.md`, with the owner from the GitHub remote or `--owner=<login>`; an existing file is kept. `--license=mit` adds a `LICENSE` with your git name and the year; the default is none. `init` also prints the branch rule to set on GitHub. Not in `ignore` mode, and not on `upgrade`.
- **One small logical change per commit** is now a line in `AGENTS.md` (copy it from `AGENTS.md.new` after `upgrade`).
- **Home-folder keys cannot be read.** New installs deny `Read(~/.ssh/**)`, `Read(~/.aws/**)` and `Read(~/.gnupg/**)` in `.claude/settings.json`. That file is yours, so add the three lines after `upgrade`.
- **A plan for the rest.** `docs/article-follow-ups.md` lists what the harness takes from the article "Rethinking Claude Code best practices": done, proposed in order, and left out on purpose.
- **Unattended mode, for projects that run by themselves.** Set `policy.mode` to `unattended` in `.agents/harness.json`, or start one session with `HARNESS_MODE=unattended`, and run Claude Code in auto mode. The command policy then asks only for what is yours to decide (merge, push to main, force push, `gh api` writes, infra and deploy commands, the scripts in `policy.unattendedAsk`), denies what cannot be undone with a reason so the agent takes another route (`reset --hard`, `clean -f`, checkout or restore of files, `stash drop`, `branch -D`, `sudo`, deleting or writing outside the repo), and leaves everything else to Claude Code's own check. `git-task pr`, `git-task finish`, `work-gc --apply` and `detect --apply` run without asking, gates 3 to 5 pass on `gate-check`, grader and green checks with the evidence in the PR, and the Stop hook runs the commit-stage checks too. The default stays `attended`, where nothing changes. `harness.json` is yours, so after `upgrade` the mode is simply absent (attended) until you add it. See "Let a project run by itself" in the README.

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
