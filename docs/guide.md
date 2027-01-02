# Guide

How the harness works, how to configure it, and what to do when something is off. The short version is the [README](../README.md).

Other pages: [install and upgrade](install.md) · [workflow](workflow.md) · [unattended mode](unattended.md) · [saving tokens](tokens.md) · [Obsidian and synced notes](notes.md) · [public repositories](public-repositories.md)

## What's inside

- `AGENTS.md`: the shared rules
- `.agents/bin/`: scripts (`check`, `lint`, `git-task`, `triage`, `gate-check`, ...), `npx agent-harness help` lists them
- `.agents/hooks/` and `.agents/githooks/`: guards for agents and for git
- `.agents/agents/` and `.agents/skills/`: subagents with fixed verdicts, and skills
- `.agents/harness.json`: the one config file

For day-to-day work agents use `check` and `lint`. `selftest` only tests the harness itself: you can skip it, or run it once by hand after an upgrade.

## Why deterministic scripts

Most of what an agent does in a day needs no judgment: run the tests, open the PR, check whether the board cache is stale. Doing those with a model means paying for reasoning that comes out a little different each time. Doing them with a script means the same input gives the same result.

So each repeated action is a script, verified once with a test and then reused. Every script ends with one line, `STATUS: <CODE>`, and a short table in a skill maps each code to the next step: `CONFLICT` means show the files and ask, `FLAKY` means file an issue, never count it as green. The agent looks the answer up instead of thinking it through again, which saves tokens and removes a whole class of creative mistakes. Because CI and every agent call the same scripts, "green on my machine" and "green in CI" mean the same thing, and when something fails you can rerun the exact command and get the exact failure. When the agent runs the same kind of command a third time, a hook suggests turning it into a script.

## Right model for the right job

Every subagent in `.agents/agents/` names its model. `scout` and `board-scout` run on Haiku: they search, list and collate, and return file:line findings. `coder` runs on Sonnet and implements one planned task test-first; the lead can start it on Opus for a hard task. The `brief-agent` skill says when an agent is worth it, which model to pick and what the brief must hold. `architect`, `grader` and `ui-critic` run on Opus and only judge: options, findings, finished work. A general subagent without a model is refused by the agent guard, so nothing silently falls back to the most expensive model. Work that needs no judgment at all is a script, which costs no tokens.

A chat that hands out tasks to sessions or agents organises: it plans with you, writes the briefs, passes messages on and checks the results itself, so its context stays small. It keeps small lookups when those cost less than an agent. A session or agent that was given a task finishes it itself, whatever the size, and reports back when it runs into trouble. A hook reminds of both in one line when the session has read 40 KB of tool output itself, and once more at 80 KB. To stop it there until it delegates or reports to you, set `delegationLimit` to `deny` in `.agents/harness.json`.

## Agents

All of them read the root `AGENTS.md` and share the skills in `.agents/skills/`, the scripts, the git hooks and CI. The differences are in what runs live:

**Claude Code** (`claude`). Reads `CLAUDE.md`, which imports `AGENTS.md`. Skills and subagents come through `.claude/skills` and `.claude/agents`. Gets every hook (command policy, secret guard, model guard, session context, handoff reminder, formatter, repeat detector), the permissions in `.claude/settings.json` and the context ring in the status line.

**Codex** (`codex`). Reads `AGENTS.md` natively and finds skills in `.agents/skills/`. `.codex/hooks.json` wires the same command policy, secret guard (on `apply_patch`), session context, handoff reminder and repeat detector. Codex asks you to trust project hooks once: open `/hooks` in the CLI and approve them.

**Gemini CLI** (`gemini`). Reads `AGENTS.md` through `.gemini/settings.json` and finds skills in `.agents/skills/`. No live hooks: the rules arrive as text, and the git hooks and CI catch what slips through.

**Antigravity** (the app: open the folder; the CLI: `agy`). Reads `AGENTS.md` and `.agents/skills/` natively, nothing extra installed. Same backstops as Gemini.

Gemini in Android Studio also reads `AGENTS.md` at the project root.

## Day to day

Say "start ABC-12". The agent pulls the issue, asks a few questions one at a time, and writes a brief. From there it proposes options, sketches, plans, builds in its own worktree with `git-task start`, and proves the result with `check`, `gate-check` and a grader that returns PASS, FIX or BLOCK. Shipping is `git-task pr`, then `git-task merge` (which asks you first), then `git-task finish`. Nothing is written to your tracker without a yes.

In Claude Code the status line shows how many tokens are in the context (`◕ 152K · Opus · feat/ABC-12-x · /compact?`). At 150K it suggests `/compact <what to keep>`, at 250K "say you want to clear the chat, then `/clear`", and a hook has the agent remind you once at each point. Saying "I want to clear this chat and continue after" runs the handoff: status and next steps are saved first, then you pick what to take along (a picker in Claude Code, a numbered list elsewhere; unpicked items stay under "Parked"), and you type `/clear` yourself (again after a clear brings it back down). Agents also mention it at natural breaks, like a finished task or a passed gate. The points are token counts, not a % of the window, because quality slips with length whatever the window size; change them under `context` in `.agents/harness.json`. Codex and Gemini have no token count for the hook, so there it is the agent rule only. To get it in every project, run `.agents/bin/install-statusline --apply`. Every script also runs through npx from anywhere in the repo: `npx agent-harness test`, `npx agent-harness check android`, `npx agent-harness git-task status`; `npx agent-harness help` lists them. In this template repo they are npm scripts too: `npm test`, `npm run lint`, `npm run setup`, `npm run check -- <name>`.

## Obsidian board

With `provider: obsidian` a task is a note, `<vault>/AI/Projects/<project>/Tasks/<name>.md`, with `status` (backlog, todo, doing, review, done), `project`, `milestone`, `priority`, `assigned` and `linear` (and `parent` on a subtask) in its frontmatter and its criteria under `## Done when`. The task id is `ABC-12` when the name starts with one, else a slug of the name. It names the handoff and `docs/design/<id>/`, so branches need no id.

`.agents/bin/board` does the work (`where`, `link`, `list`, `show`, `sub`, `start`, `review`, `done`): a local script costs far less than an agent and needs no 24-hour cache. The vault path comes from `git config harness.vault` or `HARNESS_VAULT`, never from a committed file. If your client's sandbox cannot write to the vault folder, add that folder yourself. The session-start hook loads the vault's `AI/AGENTS.md`; other note text is data. Decisions, designs, plans and specs live in the vault too, through links that are never committed: see [Tasks in an Obsidian vault](notes.md#tasks-in-an-obsidian-vault).

The `board` skill has the steps for starting, reviewing and closing a task, the status codes, and how to move a project from another board. In a public repository (`publicRepo.enabled`) the git hooks, `git-task` and the agent's command hook also look for vault paths, vault links and text copied from the project's notes; what is not covered is listed under [Public repositories](public-repositories.md).

## Design before code

For a new screen, flow or landing page, the `design` skill (or `/design` in Claude Code) runs gate 2: a one-page brief in `docs/design/<ISSUE>/brief.md` from `.agents/templates/design-brief.md`, then the cheapest mockup that answers the open question (ASCII wireframe, Mermaid flow, or a single-file `mockup.html` with no external assets, light and dark, every state shown). The `ui-critic` reviews it against the ui-review rubric, you accept the shape, and the board issue gets a link after your yes. Before it, the `intake-qa` skill questions you and fills the first half of the same brief. Code stays locked until you approve the brief, the design and the plan; small changes take the fast lane. See [Design comes before code](workflow.md#design-comes-before-code).

`docs/design/` is the source of truth (with an Obsidian board a link into the vault); a published artifact (a claude.ai page, a v0 link) is only a copy for viewing, because it is often private to one person. A mockup made as an artifact is exported in the same task (source plus a PNG), and `gate-check 2`, `4` and `5` fail on an artifact link in `docs/design/` with no copy named on the same line, and on a relative link in `docs/design/README.md` or `decisions.md` whose file is missing. `docs/design/README.md` holds the reading rules and an index of every mockup with its status (proposed, chosen, rejected, built), and `docs/design/decisions.md` is the one home for design decisions. Setup creates those files from `.agents/templates/design/` for projects with UI (`design.ui` in `harness.json`), only when missing, and a nested `docs/design/CLAUDE.md` loads the README only when Claude works in that folder. Architecture diagrams go beside the architecture docs (`docs/architecture/` by default), Mermaid first. The board only gets links to these files on main, proposed by `pr-impact` and written after the merge. `upgrade` lists artifact links that still need an export.

### A design canvas (optional)

[Easel](https://github.com/nemodleo/easel) shows the mockups on a canvas in your browser. You and your agents edit the same HTML files: change text or styling yourself, or pin a comment to an element for the agent. It replaces notes about how a design should look. Handoffs still carry status, plan and dead ends. It is off by default and needs Node 20.

```bash
.agents/bin/design on      # new mockups go in docs/design/screens/<ISSUE>/
.agents/bin/design open    # prints the canvas address
.agents/bin/detect --mcp   # prints the command that gives Claude or Gemini the canvas tools
```

- **Version:** `design.easel.version` in `harness.json` is exact, and Easel's own update check is off. Easel is a young project, so read its changes before you raise it, and stop a canvas that is already open, or it keeps the old version.
- **Port:** each design folder has its own, so several projects can be open at once. Worktrees that link to the same vault folder share one canvas. If two folders get the same port, `design open` says `PORT_BUSY`: set `design.easel.port`.
- **Approval:** a changed file in the issue's mockup folder ends `approve design`, with or without the canvas. Files shared by several issues (`docs/design/assets/`, `docs/design/mockups/`) and boards lying directly in `screens/` are not covered.
- **Privacy:** the canvas listens on your computer only. Its "Live share" button sends an encrypted copy through the maker's relay to whoever has the link; leave it off for private work.
- **Obsidian:** the canvas keeps its layout in `board.json` beside the mockups. With Obsidian Sync, `.html` and `.json` files need "Sync all other types" under Settings → Sync, or they stay on this computer.
- **Not used:** Easel's Claude Code plugin and `easel-canvas connect`. The plugin wakes a session by itself, and `connect` adds a version that is not pinned.
- **Turn it off:** `.agents/bin/design off`. The mockups stay as plain HTML.

## Install modes

**committed** (the default) puts everything in `.agents/`, with two small links in `.claude/` if you use Claude, all committed, so every clone and teammate gets the same harness. **ignore** is for repos you share but don't want to change, like a work repo: the same files go in but are listed in `.git/info/exclude`, Claude's hooks go in `.claude/settings.local.json`, and no CI files are added, so `git status` stays clean. Worktrees made with `git-task start` get their own copy. **standard** is committed with real copies in `.claude/skills` and `.claude/agents` instead of links, for Windows or tools that don't follow symlinks; setup keeps the copies in sync and lint complains if they drift. You always edit the originals in `.agents/`.

Cloud agents (Claude Code on the web, Codex cloud) start from a fresh clone of the repo, so they only get the harness in **committed** or **standard** mode. In **ignore** mode it exists only on your machine: cloud sessions run without its rules, hooks and scripts, so use it only if you run the agents locally.

Switch later with `npx agent-harness migrate --mode=ignore`, or change agents with `npx agent-harness migrate --agents=claude,codex,gemini`. Adding an agent installs its files; dropping one lists the files you no longer need and leaves deleting them to you. Moving from committed to ignore leaves already-tracked files tracked; the output gives the `git rm --cached` line if you want them out.

**Versions.** Install and upgrade from a release: read its notes on the [releases page](https://github.com/AndiCoding/agent-harness/releases), then `npx github:AndiCoding/agent-harness#vX.Y.Z init` (first install) or `... #vX.Y.Z upgrade --dry-run`, then `... #vX.Y.Z upgrade`. Quote the argument if your shell treats `#` specially. A project stays on its version until someone runs `upgrade`; `.agents/VERSION` shows it. The same commands without `#vX.Y.Z` fetch the newest `main`, which may change or break; a fork or branch is `npx github:<you>/agent-harness#<branch>`.

## Existing repos

Installing into a repo with its own setup is safe. Anything that exists and differs (your `AGENTS.md`, `CLAUDE.md`, `.claude/settings.json`, workflows) is left alone, and the harness version is written beside it as `<file>.new` for you to merge and delete. If husky, lefthook, pre-commit or custom `.git/hooks` own your git hooks, setup leaves them and tells you to call `.agents/githooks/*` from your tool (or pass `--force-hooks`). A real `.claude/skills` folder is never replaced. `--dry-run` shows every change first.

## Upgrade and uninstall

`init` only does the first install. In a repo that already has the harness it stops with `ALREADY_INSTALLED` and points to `upgrade`. Run `upgrade` (or `upgrade --dry-run` first); [Upgrade](install.md#upgrade) has the steps and what is kept or overwritten. To tell your edits to a skill, subagent or template from an older harness text, the installer keeps a checksum of each one in `.agents/BASELINE`; commit that file and do not edit it. It updates harness files even when the version number is the same, ends with a `summary` line (updated, new, `.new` files to merge) and `STATUS: OK_UPGRADED`, and refuses to downgrade. To change the install mode or agents, use `migrate`.

To remove it: `git config --unset core.hooksPath`, delete `.agents/`, `.claude/skills` and `.claude/agents`, and take the harness parts out of `AGENTS.md`, `CLAUDE.md`, `.claude/settings.json`, `.gemini/settings.json`, `.codex/hooks.json` and `.github/workflows/`.

## Configuration and your own scripts

`.agents/harness.json` is the one config file. `checks` maps names to commands and CI stages (`lint`, `commit`, `platform`, `acceptance`, `release`), so `check android` locally and the CI job run the same thing. `policy` decides which commands pass, which are denied because a script covers them, which only warn (infra), and whether everything else asks or is denied. A command that passes every check is approved outright, so Claude Code does not prompt for it; so is file work confined to `.agents/work/` and `.agents/bin/playground/` (rm, mv, cp into, touch, a plain `sed -i s///`, redirects there or to the temp folder) and running a draft or scratch script whose text uses no network, git push or reset, `rm -r`, `sudo`, `../` or home paths. Edits to those folders are allowed in `.claude/settings.json`. What still asks: pushes to main or force pushes, destructive git, `sudo`, deleting outside the work areas, writes outside the repo, `gh api` writes, the one-way-door scripts in `askScripts`, new or changed scripts in `.agents/bin/`, risky drafts, and unknown commands. Set `policy.autoAllow` to `off` to get Claude Code's own prompts back. A command over `maxCommandLines` or `maxCommandChars` (10 and 600) gets one line on how to split it; set `longCommands` to `deny` to refuse it instead. A command that cannot be checked in 3 seconds, such as a text of thousands of lines, is always refused: Claude Code drops a hook after 5 seconds and would run the command unchecked. It also holds formatters per file type, a few thresholds, and `worktreeDir` (where `git-task start` puts worktrees, default `.claude/worktrees` inside the repo and git-ignored; worktrees in the old `../<repo>-worktrees/` folder are still found).

On first install, `.agents/bin/detect --apply` reads the build files in the repo root and adds checks for what it finds: Gradle (`./gradlew -q check`), npm, pnpm, yarn or bun (`lint` and `test` scripts, if defined), Python (`pytest`, plus `ruff` if configured), Cargo (`clippy`, `test`), Go (`vet`, `test`) and SwiftPM (`swift test`, macOS). Xcode needs a scheme, so it gets a disabled `_xcode-test` entry: set the scheme and drop the `_`. Detection only adds checks that are missing and never changes yours; run it again after you add a stack. Monorepos with build files in subfolders need their checks added by hand.

It also writes `.github/dependabot.yml`: one grouped pull request per ecosystem per week (GitHub Actions plus each detected stack), with Conventional Commit titles such as `build(deps): ...`. Dependabot only opens update PRs; it does not comment on yours. If you already have a config, yours stays and the generated one is written beside it as `.new`.

To add a command, draft it in `.agents/bin/playground/`, give it the four header lines (`# usage:`, `# what:` with what it does and when to use it, `# output:`, `# verify:`), end it with a `STATUS:` line, add its codes to a skill table, write a test in `.agents/tests/`, and move it to `.agents/bin/`. Run `.agents/bin/selftest` after changing a script or hook. This template repo runs it in CI on every PR. Projects don't run it on push or in CI by default, because it tests the harness and not your code; to turn it on, add `"harness": {"stage": "commit", "os": "any", "cmd": ".agents/bin/selftest"}` to `checks`. If you installed an earlier version, delete that entry to stop running it.

## MCP servers

`.agents/bin/detect --mcp` recommends MCP servers for this project and prints the add command for each agent you picked:
context7 (library docs) for every project, GitHub when the remote is on GitHub, Linear or Atlassian from the board provider in `.agents/board.md`, Xcode (26.3+, `xcrun mcpbridge`) for Swift and Xcode projects, Chrome DevTools and Playwright for web front ends, and Sentry when a Sentry SDK is in the build files (Android, iOS, KMP, web or backend). All are free to use; Sentry needs a Sentry account (the free plan works). Android Studio has no MCP server for outside agents yet, so Gradle projects get none of their own.
Nothing is installed for you. Servers are added per user, so nothing is committed, and tokens are referenced by env var name only. The list lives in `.agents/mcp.json`: add your own servers there and they show up in the recommendations.
Claude Code loads MCP tool definitions on demand (tool search), so a server you don't use costs almost no context; add project-specific ones (Sentry, Xcode) per project and general ones (context7, Chrome DevTools) once with `--scope user`.
Keep the lead session lean: MCP lookups that return a lot go to the `scout` or `board-scout`, which return a short summary.

## Troubleshooting

**Hooks don't fire.** Start the agent from the repo or worktree root and check that `git config core.hooksPath` says `.agents/githooks`. In Codex, approve the project hooks in `/hooks`. The first Claude or Codex session in a new clone or worktree runs setup by itself.
**Skills or agents are missing in Claude.** `.claude/skills` and `.claude/agents` are symlinks: run `npx agent-harness setup`. On Windows, use `--mode=standard`, enable Developer Mode, or use WSL.
**A command is denied.** The message names the script to use. If that script is broken, fix it and run `selftest`; don't work around it.
**Nothing happens.** The hooks fail open without `jq`, so install it.
**Protection looks off, or you want other agents.** `.agents/bin/repair --dry-run` (or `npx github:AndiCoding/agent-harness#vX.Y.Z repair --dry-run`) lists what is broken: missing hooks, hooks the settings do not run, broken `.claude` links, git hooks off, invalid JSON. Without `--dry-run` it fixes what is safe and puts a `.new` beside files of yours. `... agents` shows the project's agents, `... agents claude,codex` switches them.

**Something feels off.** `npx agent-harness test` (or `npm test` here) checks the whole harness in a few seconds.
