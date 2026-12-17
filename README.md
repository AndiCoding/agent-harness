# agent-harness

**Take your AI coding from ad hoc prompting to an engineered, multi-agent harness: faster workflow, fewer tokens, better results. Deterministic scripts and guards keep agents predictable; scripts, skills, hooks and agents make it easy to extend.**

Coding agents are good at writing code and bad at remembering how you like it done. Every session starts from zero, so you end up repeating the same instructions, watching the agent improvise the same shell pipelines, and re-explaining decisions after a compaction. This harness puts those rules into the repo instead: one `AGENTS.md` that every agent reads, a small set of verified scripts, and hooks and a command guard that hold the line when a prompt doesn't. The model still thinks for itself, but everything around it (commands, checks, status codes) is fixed, so its behavior becomes predictable and repeatable. Growing it is just as plain: add a script, a skill, a hook or an agent as a file, give it a test, and every agent picks it up.

It is project-agnostic: it works with any project, new or already under way, in any language, and with Claude Code, Codex, Gemini CLI and Antigravity.

## Quick start

Go to your project's folder and run init. It works for a brand-new repo or one you've worked on for years:

```sh
cd path/to/your-project
npx github:AndiCoding/agent-harness init
```

That's it. Then start your agent there as usual (`claude`, `codex`, `gemini`, or open the folder in Antigravity).

A bare `init` asks two questions: which install mode, and which agents you use. To skip the questions, name the agents: `npx github:AndiCoding/agent-harness init claude codex` installs only their files. You can also ask any AI chat to run the command for you; everything is a terminal command, so there is no setup that only works inside a chat.

You need `git`, `jq` and `bash` (macOS 15+ ships all three; otherwise `brew install jq`), plus Node 18 for `npx`. Without Node, clone this repo and run `.agents/bin/harness-install your-repo --agents=claude,codex`.

Then spend five minutes on the three files that make it yours: `## This project` in `AGENTS.md`, your build and test commands in `.agents/harness.json`, and your issue tracker in `.agents/board.md`.

## Why bother

Prompting as you go is fine for an afternoon. Over weeks it costs you in three ways. Tokens, because the agent reads thousands of lines of build output and reasons about every result from scratch. Rework, because nothing stops it from building the wrong thing before you agree on the shape. And drift, because the rules only live in your head and in a chat that gets cleared.

The harness answers each of those. Work moves through small gates (brief, options, sketch, plan, build, verify, ship), each ending with a file and your OK, so mistakes are caught while they are cheap. At every gate `/handoff` writes status, plan and decisions to a short file and `/clear` starts the next step clean; a hook loads the file back in. Cheap models collect, a mid model builds, a strong model judges in a fresh context, and each agent answers in a fixed short format. Hooks block what you never want (force-pushing main, secrets in files, raw commands that already have a script).

### Why deterministic scripts

Most of what an agent does in a day needs no judgment: run the tests, open the PR, check whether the board cache is stale. Doing those with a model means paying for reasoning that comes out a little different each time. Doing them with a script means the same input gives the same result.

So each repeated action is a script, verified once with a test and then reused. Every script ends with one line, `STATUS: <CODE>`, and a short table in a skill maps each code to the next step: `CONFLICT` means show the files and ask, `FLAKY` means file an issue, never count it as green. The agent looks the answer up instead of thinking it through again, which saves tokens and removes a whole class of creative mistakes. Because CI and every agent call the same scripts, "green on my machine" and "green in CI" mean the same thing, and when something fails you can rerun the exact command and get the exact failure. When the agent runs the same kind of command a third time, a hook suggests turning it into a script.

## Agents

All of them read the root `AGENTS.md` and share the skills in `.agents/skills/`, the scripts, the git hooks and CI. The differences are in what runs live:

**Claude Code** (`claude`). Reads `CLAUDE.md`, which imports `AGENTS.md`. Skills and subagents come through `.claude/skills` and `.claude/agents`. Gets every hook (command policy, secret guard, model guard, session context, handoff reminder, formatter, repeat detector), the permissions in `.claude/settings.json` and the context ring in the status line.

**Codex** (`codex`). Reads `AGENTS.md` natively and finds skills in `.agents/skills/`. `.codex/hooks.json` wires the same command policy, secret guard (on `apply_patch`), session context, handoff reminder and repeat detector. Codex asks you to trust project hooks once: open `/hooks` in the CLI and approve them.

**Gemini CLI** (`gemini`). Reads `AGENTS.md` through `.gemini/settings.json` and finds skills in `.agents/skills/`. No live hooks: the rules arrive as text, and the git hooks and CI catch what slips through.

**Antigravity** (the app: open the folder; the CLI: `agy`). Reads `AGENTS.md` and `.agents/skills/` natively, nothing extra installed. Same backstops as Gemini.

Gemini in Android Studio also reads `AGENTS.md` at the project root.

## Day to day

Say "start ABC-12". The agent pulls the issue, asks a few questions one at a time, and writes a brief. From there it proposes options, sketches, plans, builds in its own worktree with `git-task start`, and proves the result with `check`, `gate-check` and a grader that returns PASS, FIX or BLOCK. Shipping is `git-task pr`, then `git-task merge` (which asks you first), then `git-task finish`. Nothing is written to your tracker without a yes.

In Claude Code the status line shows how full the context is (`◑ 52% · Opus · feat/ABC-12-x · /handoff?`). To get it in every project, run `.agents/bin/install-statusline --apply`. Every script also runs through npx from anywhere in the repo: `npx agent-harness test`, `npx agent-harness check android`, `npx agent-harness git-task status`; `npx agent-harness help` lists them. In this template repo they are npm scripts too: `npm test`, `npm run lint`, `npm run setup`, `npm run check -- <name>`.

## Install modes

**committed** (the default) puts everything in `.agents/`, with two small links in `.claude/` if you use Claude, all committed, so every clone and teammate gets the same harness. **ignore** is for repos you share but don't want to change, like a work repo: the same files go in but are listed in `.git/info/exclude`, Claude's hooks go in `.claude/settings.local.json`, and no CI files are added, so `git status` stays clean. Worktrees made with `git-task start` get their own copy. **standard** is committed with real copies in `.claude/skills` and `.claude/agents` instead of links, for Windows or tools that don't follow symlinks; setup keeps the copies in sync and lint complains if they drift. You always edit the originals in `.agents/`.

Switch later with `npx agent-harness migrate --mode=ignore`, or change agents with `npx agent-harness migrate --agents=claude,codex,gemini`. Adding an agent installs its files; dropping one lists the files you no longer need and leaves deleting them to you. Moving from committed to ignore leaves already-tracked files tracked; the output gives the `git rm --cached` line if you want them out.

## Existing repos

Installing into a repo with its own setup is safe. Anything that exists and differs (your `AGENTS.md`, `CLAUDE.md`, `.claude/settings.json`, workflows) is left alone, and the harness version is written beside it as `<file>.new` for you to merge and delete. If husky, lefthook, pre-commit or custom `.git/hooks` own your git hooks, setup leaves them and tells you to call `.agents/githooks/*` from your tool (or pass `--force-hooks`). A real `.claude/skills` folder is never replaced. `--dry-run` shows every change first.

## Upgrade and uninstall

Run `init` again. With the same version it does nothing; with an older one it waits for `--upgrade`, then updates the harness files and writes `.new` for the ones that are yours. It refuses to downgrade.

To remove it: `git config --unset core.hooksPath`, delete `.agents/`, `.claude/skills` and `.claude/agents`, and take the harness parts out of `AGENTS.md`, `CLAUDE.md`, `.claude/settings.json`, `.gemini/settings.json`, `.codex/hooks.json` and `.github/workflows/`.

## Configuration and your own scripts

`.agents/harness.json` is the one config file. `checks` maps names to commands and CI stages (`lint`, `commit`, `platform`, `acceptance`, `release`), so `check android` locally and the CI job run the same thing. `policy` decides which commands pass, which are denied because a script covers them, which only warn (infra), and whether everything else asks or is denied. It also holds formatters per file type and a few thresholds.

To add a command, draft it in `.agents/bin/playground/`, give it the three header lines (`# usage:`, `# output:`, `# verify:`), end it with a `STATUS:` line, add its codes to a skill table, write a test in `.agents/tests/`, and move it to `.agents/bin/`. CI runs `selftest` on every PR, so a script can't quietly break.

## What's inside

Everything lives in `.agents/`: `bin/` (scripts), `hooks/` (agent hooks), `githooks/` (commit-msg, pre-commit, pre-push), `agents/` (scout and board-scout on Haiku, coder on Sonnet, architect, grader and ui-critic on Opus), `skills/` (handoff, board, git, checks, intake-qa, gate-review, ui-review), `templates/` (handoff, PR body, agent report), `tests/`, and the gitignored `work/` for task state. Outside it are only the stubs each tool looks for: `AGENTS.md`, `CLAUDE.md`, `.claude/settings.json`, `.codex/hooks.json`, `.gemini/settings.json` and `.github/` (CI, release behind a protected environment, Dependabot).

## Troubleshooting

**Hooks don't fire.** Start the agent from the repo or worktree root and check that `git config core.hooksPath` says `.agents/githooks`. In Codex, approve the project hooks in `/hooks`. The first Claude or Codex session in a new clone or worktree runs setup by itself.
**Skills or agents are missing in Claude.** `.claude/skills` and `.claude/agents` are symlinks: run `npx agent-harness setup`. On Windows, use `--mode=standard`, enable Developer Mode, or use WSL.
**A command is denied.** The message names the script to use. If that script is broken, fix it and run `selftest`; don't work around it.
**Nothing happens.** The hooks fail open without `jq`, so install it.
**Something feels off.** `npx agent-harness test` (or `npm test` here) checks the whole harness in a few seconds.

## License

MIT. See [LICENSE](LICENSE).
