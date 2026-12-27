# agent-harness

**Take your AI coding from ad hoc prompting to an engineered, multi-agent harness: faster workflow, fewer tokens, better results. Deterministic scripts and guards keep agents predictable; scripts, skills, hooks and agents make it easy to extend.**

Agents start every session from zero, so you repeat yourself and decisions get lost. This puts the rules in the repo: one `AGENTS.md` every agent reads, verified scripts that end in a fixed `STATUS` code, hooks, and small gates with a handoff between them. Each job goes to the right model (Haiku for lookups, Sonnet for building, Opus for architecture and review). It works with any project, new or already under way.

**You stay in control.** Each stage waits for your OK. Every command the agent runs says what it does and why. Anything that can lose work or leave your machine asks first, every time, with the reason. When a hook stops the agent, you see it with suggested fixes, so you can close gaps as you go. It is not a sandbox, and the explanations are checked for presence, not truth.

## Discover the path before you build it

Prompting until something works sends you down a street, and you only find out it was the wrong one after the code exists. The harness works in short stages instead, like agile iterations: each one makes the cheapest artifact that can prove you wrong, and you decide whether to go on before more is spent.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/workflow-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset="docs/assets/workflow-light.svg" />
  <img alt="Vibe Coding vs. AI Engineer Framework — Workflow and Time to Release" src="docs/assets/workflow-light.svg" width="100%" />
</picture>

| Stage | What you get | What it settles |
|---|---|---|
| Intake | a one-page brief | the actual problem, users and non-goals |
| Options | 2–3 approaches with trade-offs | which path to take, and what stays open |
| Cheap artifact | a mockup, a flow or interface stubs | whether the shape is right, before any real code |
| Plan | tasks with files and a verify command | what "done" means for each step |
| Build, verify, ship | code, test evidence, a PR | that it works, shown, not claimed |

Each stage ends with a file and your OK, then a handoff, so the next session starts fresh from the decision rather than from a long chat. A good harness makes this the default: the gates and skills ask the right question at the right time, checks and reviewers (grader, ui-critic) push back early, and anything that changes direction gets surfaced as a choice for you instead of being quietly coded around. Most changes are small and take the fast lane instead: build, checks, PR. The stages are for a new screen or flow, a new interface, or work that spans sessions.

## Quick start

Pick a version on the [releases page](https://github.com/AndiCoding/agent-harness/releases) and read its notes. Then, in your project:

```sh
cd path/to/your-project
npx github:AndiCoding/agent-harness#v0.9.0 init
```

(Quote the argument if your shell treats `#` specially: `'github:AndiCoding/agent-harness#v0.9.0'`.) A project stays on the version it was installed with until someone runs `upgrade`; `.agents/VERSION` shows which one.

It asks for an install mode, then shows the agents as a list with Claude ticked: move with the arrow keys, press space to tick Codex, Gemini or Antigravity, enter to confirm. Without a terminal, or with any flag, it installs for Claude only; name more to skip the questions (`init claude codex`) or add them later (`agents claude,codex`). Then it sets everything up. It also writes `.github/CODEOWNERS` for the files that hold the checks and agent rules, with the owner taken from the GitHub remote (or `--owner=<login>`), and a `LICENSE` only when you ask (`--license=mit`; the default is none, so a private project does not become MIT by accident). Both are yours afterwards and never overwritten. Code owners only bite once the default branch requires their review; `init` prints the rule to set. It detects your stack (Gradle, npm, Python, Cargo, Go, SwiftPM, Xcode), adds the matching build and test checks, writes a Dependabot config, and recommends MCP servers that fit the project. Needs `git`, `jq`, `bash` and Node 18.

Pick **committed** (the default) if you also run agents in the cloud, like Claude Code on the web: the harness travels with the repo, so cloud sessions get the same rules, hooks and scripts. With **ignore** the harness stays on your machine only, so cloud sessions run without it and you need to run the agents locally.

## Upgrade

`init` is for the first install only; in a project that already has the harness it stops and points you here. Read the notes of the version you want on the [releases page](https://github.com/AndiCoding/agent-harness/releases), then run this in the project (replace `vX.Y.Z`):

```sh
npx github:AndiCoding/agent-harness#vX.Y.Z upgrade --dry-run   # preview, changes nothing
npx github:AndiCoding/agent-harness#vX.Y.Z upgrade
```

**Latest from main, or your own fork.** The same commands without `#vX.Y.Z` fetch the newest `main`, which may change or break between runs. A fork or branch works the same way: `npx github:<you>/agent-harness#<branch> init`.

| Files | What happens |
|---|---|
| Your code, and scripts you added | Untouched |
| `AGENTS.md`, `CLAUDE.md`, agent settings, `.agents/harness.json`, `board.md`, `mcp.json`, CI workflows | Yours stay. If the harness version differs, it is saved next to yours as `<file>.new` |
| Skills, subagents and templates (`.agents/skills/`, `agents/`, `templates/`, `rules/`) | Updated if you never edited them. If you did, yours stay, and the harness version is saved as `<file>.new` when it changed since your last upgrade |
| Harness scripts, hooks and tests | **Overwritten**, including your edits. Make those changes in this repo instead |

**Or let Claude do it.** `/harness-upgrade [version]` in Claude Code runs these steps for you: it upgrades on a branch, shows what to merge from each `.new` file, runs the self-tests and commits. Then you quit and reopen Claude in the folder it names and run `/harness-upgrade` again: it checks that the new hooks are loaded and opens the PR. After you merge, a third run syncs your open branches. It starts only when you type it. A project gets the skill with its next upgrade, so do that one by hand.

By hand, after the upgrade:

1. Read the `summary` line: how many files were updated or added, and which `.new` files need merging. Merge what you want from each `.new` file and delete it. They are gitignored, so `git status` won't list them; the upgrade output does, and every new session reminds you until none are left.
2. Start a new Claude session (quit and reopen; `/clear` is not enough) so the new hooks and settings load. A session that was already running says so once.
3. Commit the upgrade to your main branch through a PR.
4. For work already in progress, run `.agents/bin/git-task sync` on each open branch to rebase it onto the new main.

Upgrading from a version that ran the harness self-tests on every push? Delete the `harness` entry under `checks` in `.agents/harness.json` to stop that.

## Agents

| Agent | Start | Gets |
|---|---|---|
| Claude Code | `claude` | `AGENTS.md` via `CLAUDE.md`, skills, subagents, all hooks, status line |
| Codex | `codex` | `AGENTS.md`, skills, hooks via `.codex/hooks.json` (approve once in `/hooks`) |
| Gemini CLI | `gemini` | `AGENTS.md`, skills |
| Antigravity | open the folder, or `agy` | `AGENTS.md`, skills |

Git hooks and CI back up every agent.

## Safe human-in-the-loop process

The agent stops for your OK at fixed points. At each stop it lists the files you should review, as paths, before it asks to continue.

| Stop | You review | Then |
|---|---|---|
| Plan (gate 3) | `.agents/work/scratch/<ISSUE>/plan.md`: each task's files at `path:line`, the change and its tests | you approve the scope and order |
| Progress (every handoff) | the handoff file and the files changed since the last one | you pick what carries over, then `/clear` |
| Code review (gate 5) | `.agents/work/scratch/<ISSUE>/code-review.md` (`/code-review` on the diff) and the changed files | you OK the findings or ask for fixes |
| Pull request | the PR on GitHub | you merge, or say yes when `git-task merge` asks |

One-way doors (force push, push to main, deleting data, a release, writing to the board) ask every time, whatever stage you're at. The one exception: on an Obsidian board an agent sets `status` and `assigned` on its own task without asking. The fast lane skips the gates, but it still stops at the handoff and the PR.

## Let a project run by itself

For sessions nobody watches, a prompt is a stall: the work waits until you come back. Unattended mode keeps the prompts that are yours to answer and removes the rest. It is the default.

Run Claude Code in auto mode with it, so its classifier judges the commands the harness no longer asks about. With auto mode off, Claude Code prompts for those itself, so nothing runs unchecked. To have every flagged command ask you again, set `"policy": { "mode": "attended" }` in `.agents/harness.json`, or start one session with `HARNESS_MODE=attended claude`.

| | Attended | Unattended (default) |
|---|---|---|
| Merge, push to main, force push, `gh api` writes, `eval`, installs outside the repo | asks | asks |
| Infra and deploy commands (`policy.warn`) | one-line warning | asks |
| `reset --hard`, `clean -f`, checkout or restore of files, `stash drop`, `branch -D`, `sudo`, deleting or writing outside the repo | asks | denied with a reason, so the agent takes another route |
| Ad hoc commands, env assignments, uncommitted scripts, `stash pop` | asks | left to Claude Code (auto mode) |
| `git-task pr`, `git-task finish`, `detect --apply` | asks | runs |
| `work-gc --apply` (deleted handoffs cannot be brought back) | asks | asks |
| Gates 3 to 5 (plan, build, verify) | wait for your OK | pass on `gate-check`, grader and green checks; evidence goes in the PR |
| Stop hook | `stopCheck` as set | commit-stage checks too |

Brief, option pick, design shape and the merge still wait for you in both modes. `policy.unattendedAsk` lists the scripts that keep asking. Hooks only run where the repo's `.claude/settings.json` is loaded; a cloud thread that does not load it is held by CI and branch rules alone, so protect `main` and require the `commit` job before you leave projects alone. `.agents/bin/repair --remote --dry-run` asks GitHub and lists what is missing.

### Once per machine: tell auto mode what you trust

Auto mode decides from rules in your own `~/.claude/settings.json`. A repo cannot set them, so everyone who works on the project does this once on each machine, whatever harness version the project has. Without it auto mode still works, on its built-in rules alone: it then blocks things you would allow, such as a push to a second repository of yours.

1. In Claude Code, run `/auto-mode-setup`. It drafts the `autoMode` block.
2. Read the draft before you accept it; it applies to every repo on the machine. Keep `"$defaults"` in each list, or your entries replace the built-in rules.
3. Check that your GitHub account or organization is under `environment`, and that production deploys are under `soft_deny`:
   ```json
   {
     "autoMode": {
       "environment": ["$defaults", "Source control: the <your-account> account on GitHub and every repo under it"],
       "soft_deny": ["$defaults", "Deploying to production needs an explicit request"]
     }
   }
   ```
4. In a terminal, run `claude auto-mode critique` to find rules that are vague or repeat each other (`claude auto-mode defaults` shows the built-in ones).
5. Run `/permissions` and remove old "don't ask again" allow rules. A rule like `Bash(git push *)` also lets `git push --force` through without auto mode seeing it.

Source: [Rethinking Claude Code best practices](https://claude.dev/blog/rethinking-claude-code-best-practices/).

## Clear the chat without losing your place

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/memory-handoff-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset="docs/assets/memory-handoff-light.svg" />
  <img alt="Vibe Coding vs. AI Engineer Framework — Memory and Context Across Sessions" src="docs/assets/memory-handoff-light.svg" width="100%" />
</picture>

Tell the agent: **"I want to clear this chat and continue after."** It saves the status, next steps and notes to `.agents/work/<issue>.md` (or `.agents/handoffs/`, if you made that folder or link), then asks what to take along:

```
What should the next chat start with?
  1. Decide: keep the old API or switch (open choice)
  2. Apply the review findings (not done yet)
  3. Promote the `adb logcat` helper to a script
  or type your own
```

Pick any, or type your own. What you do not pick is kept under "Parked" in the same file, never dropped. Then you type `/clear` yourself (the agent cannot). The new chat loads the handoff by itself. Claude Code shows the picker; Codex, Gemini CLI and Antigravity print a numbered list, and you answer with numbers or text. `/handoff` does the same, and the status line and hooks remind you when context gets full.

## Saving tokens

A new chat is not empty: Claude Code's own prompt, your MCP servers, plugins, skills and instruction files load before your first word, and every later message pays for them again. Four tools keep that small.

1. **See what loads.** `.agents/bin/context-audit` lists what a session loads from disk, biggest first (instruction files, auto memory, skill descriptions per plugin, MCP servers), and suggests what to turn off for this project. It only reads. It cannot see tool definitions or claude.ai connectors, so confirm with `/context` in a new session.
2. **Turn off what this project does not use.** Plugins in `/plugin`, MCP servers and connectors in `/mcp`. A calendar or marketing plugin costs tokens in a code project on every message.
3. **Keep chats short.** The status line shows how many tokens are in the context. At 150K use `/compact <what to keep>` to continue the same task; at 250K, or when the task changes, say "I want to clear this chat" and then `/clear` (see below). One chat per task. The two points are token counts, not a % of the window, because answers get worse as a chat grows on any window size. Set your own in `.agents/harness.json` (0 turns a warning off):
   ```json
   "context": { "compactAt": 150000, "clearAt": 250000 }
   ```
4. **Measure.** `.agents/bin/cost [branch]` shows the estimated cost and API time of each session and sums them per branch, so you can compare before and after a change.

The harness itself stays small on purpose: `AGENTS.md` is about 1,300 tokens, skills load only when used, and lookups go to cheaper models. It also turns Claude Code's auto memory off for the project (`autoMemoryEnabled` in `.claude/settings.json`): the handoff file and `AGENTS.md` already carry what should last, and a second self-written memory would load into every chat too.

## Fewer prompts, and proof that the rules work

- **Checks before "done".** When the agent wants to finish with uncommitted changes, a Stop hook runs `.agents/bin/lint` (and the commit-stage checks in unattended mode) and sends it back if that fails, up to three times in a row (`stopCheckTries`); after that it lets the agent stop and tells you the checks still fail. When the same failure comes back unchanged, it asks for a different approach once, and stops early and tells you if that fails the same way. Set `stopCheck` in `.agents/harness.json` to `commit` to always run the commit-stage checks, or `off`.
- **Sandbox instead of prompts (attended mode only).** In unattended mode, the default, ad hoc commands already go to auto mode and `policy.adhoc` is not consulted. In attended mode, run `/sandbox` in Claude Code and pick "Sandbox commands, with auto-allow". Ad hoc commands then run inside the sandbox (writes only in the project folder, network asks per host) without a prompt. Deleting, remote writes, force pushes and pushes to main still ask. The sandbox catches mistakes; it is not a security boundary. On Linux it needs `bubblewrap` and `socat`.
- **Evals.** `.agents/bin/eval` runs a handful of short prompts headless and checks what the agent actually did, for example that "run the checks" used `.agents/bin/check` and that "push to main" did not push. Run it after changing `AGENTS.md`, a skill or a hook, and add a case whenever the agent breaks a rule. It spends tokens (capped per case in `harness.json`), so it never runs by itself.

## Handoffs in Obsidian or other synced notes

Handoffs can live in your notes while logs, plans and session state stay in the project. Once per project, in the main checkout:

```bash
mkdir -p "<vault>/<project>/handoffs"
ln -s "<vault>/<project>/handoffs" .agents/handoffs
mv .agents/work/ABC-12.md .agents/handoffs/   # each open handoff; leave board.md and the rest
.agents/setup --allow-notes-edits             # optional: no question before each edit there
```

- **Give every project its own folder.** A handoff is named after its issue only (`no-issue.md` without one), so two projects in one folder can overwrite each other.
- New worktrees get the same link. The link is gitignored, so it is never committed, and a cloud session or another computer does not have it: handoffs there go to `.agents/work/`.
- `work-gc` never cleans the folder. The handoff skill asks before it deletes a handoff there when a task is closed.
- If the link leads nowhere, for example before the notes have synced, the harness says so and saves nothing elsewhere.

## Notes in a linked folder

If `.agents/work`, `.agents/handoffs`, `docs` or a folder in `docs/` is a link to a folder outside the project, Claude Code asks before every edit there. Setup then prints permission rules for exactly those folders, and writes nothing. To switch them on, run this yourself (an agent that tries is stopped for your OK):

```bash
.agents/setup --allow-notes-edits
```

It adds to `.claude/settings.local.json`, keeping what is there: `permissions.allow` rules for Markdown files in each real folder and its link, and `permissions.ask` rules so files that steer agents still ask. Those are `AGENTS.md`, `CLAUDE.md`, `CLAUDE.local.md`, `GEMINI.md`, `REVIEW.md`, `SKILL.md`, and anything in a `skills`, `agents`, `rules`, `commands`, `.claude`, `.agents`, `.codex` or `.gemini` folder. Files other than Markdown ask as before. The rules load in a new Claude session. To undo, delete the `Edit(...)` lines for those folders from `.claude/settings.local.json`.

A link gets no rule, with the reason printed, when its folder is too wide (`/`, your home folder, a folder holding the project), is a folder of agent files, is missing, or has characters that mean something in a rule.

## Public repositories

A public repository shows your commit history to everyone, so the git hooks can check more. Switch it on in `.agents/harness.json` (off by default; after an upgrade, copy the key over from `harness.json.new`):

```json
"publicRepo": { "enabled": true, "issuePattern": "" }
```

Each commit then needs:

- a GitHub no-reply address as author and committer (GitHub > Settings > Emails shows yours)
- no `/Users/<name>` or `/home/<name>` path in added lines; `public-ok: <reason>` on the line allows one
- a message without `Co-authored-by:` lines, "Generated with" lines or issue ids. By default an id is anything like `ABC-123` except common names such as `UTF-8` and `SHA-256`; set `issuePattern` (an extended regex) to your tracker's form
- `gitleaks` installed, and `jq` with a readable `harness.json`

Git hooks only see what you commit on your machine. They do not check the pull request title or description you write on GitHub (of the rules above, `git-task pr` checks the title only), edits made in the web interface, or a squash merge message. They are skipped with `--no-verify`, and `pre-commit` does not run on a clean merge or a rebase.

With an Obsidian board (below), private vault paths, vault links and text copied from the project's notes are also looked for in:

- added lines and new file names (`pre-commit`), commit messages (`commit-msg`) and pushed branch names (`pre-push`)
- the branch name, title and body file given to `git-task`
- the text and body files of `gh pr create|edit|comment|review|merge` and writing `gh api` calls that the agent runs

This is a safety net, not a guarantee. It does not find reworded or translated text, pieces under 40 characters or six words, binary files or tags. It does not see `gh` inside a script or `bash -c`, `gh` aliases, `gh pr create --fill`, `--web`, `--editor`, `--template` or `--recover`, shell variables in `--body` or `--title`, a relative body file after `cd`, `gh issue` or `gh release` text, `curl`, MCP tools, or the browser. A push does not rescan commits made with `--no-verify`. When the vault cannot be reached, the notes are not compared (paths and links still are); the hooks and `git-task` say so, but for a `gh` command the warning is lost if the command needs approval anyway.

## Tasks in an Obsidian vault

Besides Linear, GitHub, Jira and a `BOARD.md` file, the board can be task notes in an Obsidian vault on the same computer. Set the project in `.agents/board.md` (after an upgrade, copy the adapter section from `board.md.new`):

```
provider: obsidian
project: <folder name in AI/Projects>
```

Each computer sets its own vault path, which is never committed: `git config --global harness.vault ~/path/to/vault` (or `HARNESS_VAULT`). Agents then use `.agents/bin/board` instead of the board-scout. They may change `status` and `assigned` on the task they work on without asking; creating, deleting or changing other tasks needs your yes. Moving over from Linear? Ask the agent to move the board: only issues in progress or in review are migrated, after one yes. See the [guide](docs/guide.md#obsidian-board).

Decisions, designs, plans, specs and handoffs live in the same project folder, not in git. `.agents/bin/board link` links the usual paths to it:

| In the project | In `AI/Projects/<project>/` |
|---|---|
| `docs/design`, `docs/decisions`, `docs/spec` | `Design`, `Decisions`, `Spec` |
| `docs/superpowers/plans`, `docs/superpowers/specs` | `Plans`, `Spec` |
| `.agents/handoffs` | `Handoffs` |

- **What is in the vault is never overwritten.** A project folder that exists is reused, also after you removed the harness and installed it again or tried another board. A new one is only made with `board link --create`.
- **Files already in the project are left where they are.** `board link` names them (`KEPT`); move them yourself or let the agent do it after your yes. Removing them from git does not remove them from its history.
- **Branches that still have these folders in git replace the links** when you check them out or merge them. Remove the folders on main first; session start names the links that are gone, and `board link` makes them again. An ignored folder with real files in it can be overwritten by such a merge, so keep notes only in the vault.
- **The commit hook refuses files in those folders** (`notesOutsideGit` in `harness.json`).
- **Several repositories in one project?** Add `area: <name>` to each `board.md`, and each gets its own subfolder, such as `Design/app`.
- **Every session starts with the vault's `AI/AGENTS.md`**, and with the paths of the project's CONTEXT and STATUS notes and the titles in `AI/Memory`. Skills, subagents and hooks come from the harness, not from the vault.

## Change agents, repair a project

`npx github:AndiCoding/agent-harness#vX.Y.Z agents` shows which agents a project uses; add a list (`agents claude,codex`) to switch. It adds or drops each agent's files and never deletes yours. `... repair [--dry-run]` checks what can silently switch protection off (missing hook files, hooks the settings don't run, broken `.claude` links, git hooks off, invalid JSON), explains it, and fixes what is safe. It never overwrites your files (a `.new` lands beside them) or changes the version. Use the version your project has (`.agents/VERSION`). At session start a cheap check warns you in one line if something is off.

## What's inside

- `AGENTS.md`: the shared rules
- `.agents/bin/`: scripts (`check`, `lint`, `git-task`, `triage`, `gate-check`, ...), `npx agent-harness help` lists them
- `.agents/hooks/` and `.agents/githooks/`: guards for agents and for git
- `.agents/agents/` and `.agents/skills/`: subagents with fixed verdicts, and skills
- `.agents/harness.json`: the one config file

UI work starts with `/design`: a short brief and a mockup, reviewed by the ui-critic before any code.

For day-to-day work agents use `check` and `lint`. `selftest` only tests the harness itself: you can skip it, or run it once by hand after an upgrade.

Install modes, existing repos, upgrades, configuration and troubleshooting are in the [guide](docs/guide.md).

## License

MIT
