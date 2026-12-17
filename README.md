# agent-harness

Coding agents are good at writing code and bad at remembering how you like it done. Every session starts from zero, so you end up repeating the same instructions, watching the agent improvise the same shell pipelines, and re-explaining decisions after a compaction. This harness puts those rules into the repo instead: one `AGENTS.md` that every agent reads, a small set of verified scripts, and hooks that hold the line when a prompt doesn't.

It works with Claude Code, Antigravity, Gemini CLI and Gemini in Android Studio.

## Quick start

```sh
cd your-repo
npx github:AndiCoding/agent-harness init
claude
```

That's all. `init` copies the harness in and runs setup (git hooks, two symlinks). You need `git`, `jq` and `bash` (macOS ships all three on 15+; otherwise `brew install jq`), plus Node 18 for `npx`. Without Node, clone this repo and run `.agents/bin/harness-install your-repo`.

Every script is also reachable through npx from anywhere inside an installed repo: `npx agent-harness test` (selftest and lint), `npx agent-harness setup`, `npx agent-harness check android`, `npx agent-harness git-task status`, and so on; `npx agent-harness help` lists them. In this template repo the same things are npm scripts: `npm test`, `npm run lint`, `npm run setup`, `npm run check -- <name>`, `npm run help`.

Then spend five minutes on the three files that make it yours: the `## This project` section in `AGENTS.md`, your build and test commands in `.agents/harness.json`, and your issue tracker in `.agents/board.md`.

## Why bother

Prompting as you go is fine for an afternoon. Over weeks it costs you in three ways. Tokens, because the agent reads thousands of lines of Gradle or Xcode output and reasons about every result from scratch. Rework, because nothing stops it from building the wrong thing before you have agreed on the shape. And drift, because the rules only live in your head and in a chat that gets cleared.

The harness answers each of those with something deterministic. Commands are scripts that print a short summary and end with a single `STATUS: <CODE>` line, and a skill table says what to do for each code, so the agent looks the answer up instead of thinking it through again. Work moves through small gates (brief, options, sketch, plan, build, verify, ship), each ending with a file and your OK, so mistakes are caught while they are cheap. At every gate `/handoff` writes status, plan and decisions to a short file and `/clear` starts the next step clean; a hook loads the file back in. Cheap models collect, a mid model builds, a strong model judges in a fresh context, and every agent answers in a fixed short format. Hooks block the things you never want (force-pushing main, secrets in files, raw commands that already have a script), and when the agent runs the same kind of command a third time it suggests turning it into a script.

## Day to day

Say "start ABC-12". The agent pulls the issue, asks a few questions one at a time, and writes a brief. From there it proposes options, sketches, plans, builds in its own worktree with `git-task start`, and proves the result with `check`, `gate-check` and a grader that returns PASS, FIX or BLOCK. Shipping is `git-task pr`, then `git-task merge` (which asks you first), then `git-task finish`. Nothing is written to your tracker without a yes.

The status line under the prompt shows how full the context is (`◑ 52% · Opus · feat/ABC-12-x · /handoff?`). To get it in every project, not only this one, run `.agents/bin/install-statusline --apply`. `.agents/bin/help` lists every command if you want to run one yourself.

## Existing repos

Installing into a repo that already has its own setup is safe. Anything that exists and differs (your `AGENTS.md`, `CLAUDE.md`, `.claude/settings.json`, workflows) is left alone, and the harness version is written beside it as `<file>.new` for you to merge and delete. If husky, lefthook, pre-commit or custom `.git/hooks` own your git hooks, setup leaves them in place and tells you to call `.agents/githooks/*` from your tool (or pass `--force-hooks`). A real `.claude/skills` folder is never replaced. Use `--dry-run` to see every change first.

## Upgrade and uninstall

Run `init` again. With the same version it does nothing; with an older one it waits for `--upgrade`, then updates the harness files and writes `.new` for the ones that are yours. It refuses to downgrade.

To remove it: `git config --unset core.hooksPath`, then delete `.agents/`, `.claude/skills`, `.claude/agents`, and the harness parts of `AGENTS.md`, `CLAUDE.md`, `.claude/settings.json`, `.gemini/settings.json` and `.github/workflows/`.

## Configuration and your own scripts

`.agents/harness.json` is the one config file. Its `checks` map names to commands and CI stages (`lint`, `commit`, `platform`, `acceptance`, `release`), so `check android` locally and the CI job run the same thing. The `policy` block decides which commands pass, which are denied because a script covers them, which only warn (infra), and whether everything else asks or is denied. It also holds formatters per file type and a few thresholds.

To add a command, draft it in `.agents/bin/playground/`, give it the three header lines (`# usage:`, `# output:`, `# verify:`), end it with a `STATUS:` line, add a test in `.agents/tests/`, and move it to `.agents/bin/`. `selftest` runs every test and CI runs `selftest` on every PR, so a script can't quietly break.

## What each agent gets

All of them read the root `AGENTS.md`: Claude through the one-line `CLAUDE.md`, Gemini CLI through `.gemini/settings.json`, Antigravity and Android Studio natively. They also share the skills in `.agents/skills/`, the scripts, the git hooks and CI. Claude Code also gets the live hooks, the permissions, the subagent definitions and the status line. The other agents follow the same rules as text, and the git hooks and CI catch whatever slips through.

## What's inside

Everything lives in `.agents/`: `bin/` (scripts), `hooks/` (Claude hooks), `githooks/` (commit-msg, pre-commit, pre-push), `agents/` (scout and board-scout on Haiku, coder on Sonnet, architect, grader and ui-critic on Opus), `skills/` (handoff, board, git, checks, intake-qa, gate-review, ui-review), `templates/` (handoff, PR body, agent report), `tests/`, and the gitignored `work/` for task state. Outside it there are only the stubs tools look for: `AGENTS.md`, `CLAUDE.md`, `.claude/settings.json`, `.gemini/settings.json` and `.github/` (CI, release behind a protected environment, Dependabot).

## Troubleshooting

**Hooks don't fire.** Start Claude Code from the repo or worktree root, and check `git config core.hooksPath` says `.agents/githooks`. Hooks live in the repo, so worktrees get them too; the first session in a new worktree runs setup by itself.
**Skills or agents are missing.** `.claude/skills` and `.claude/agents` are symlinks. Run `.agents/setup`. On Windows, enable Developer Mode or `git config core.symlinks true`, or use WSL.
**A command is denied.** The message names the script to use. If that script is broken, fix it and run `selftest`; don't work around it.
**Nothing happens without jq.** The hooks fail open when `jq` is missing, so install it.
**Something feels off.** `npx agent-harness test` (or `npm test` here) checks the whole harness in a few seconds.

## License

Not licensed for reuse yet (`UNLICENSED`, all rights reserved). Pick a license before publishing it.
