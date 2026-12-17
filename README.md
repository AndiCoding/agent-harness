# agent-harness

A reusable harness for coding agents (Claude Code, Antigravity, Gemini CLI, Gemini in Android Studio).
One root `AGENTS.md` for every client, everything else under `.agents/`, deterministic scripts with a fixed output contract, and a selftest that proves the hooks and scripts work.

## Install into a repo

With Node 18+ (no dependencies; needs bash, git, jq):

```sh
npx github:AndiCoding/agent-harness init [dir]          # once the repo is on GitHub
npx --package /path/to/agent-harness-0.4.0.tgz agent-harness init [dir]   # from a local npm pack
```

`init` takes `--dry-run`, `--upgrade` (when the repo has an older harness) and `--no-setup`. Or without Node:

```sh
.agents/bin/harness-install /path/to/repo --dry-run   # see what changes
.agents/bin/harness-install /path/to/repo             # copy; existing project files get a .new beside them
```

`harness-install` runs `.agents/setup --quick` in the target (git hooks, `.claude` links). After that nothing is manual:
a fresh clone or worktree heals itself when Claude Code starts (the session-context hook runs setup if it is missing).
Run `.agents/setup` by hand only to see the dependency check and selftest, or when using only Gemini/Antigravity.

Then fill in `## This project` in `AGENTS.md`, the checks in `.agents/harness.json`, and the board in `.agents/board.md`. Restart Claude Code from the repo so the hooks load.
Guards for repos that already have something:
- Same harness version: no-op (`OK_UP_TO_DATE`). Older: nothing changes until you pass `--upgrade`. Newer: refused (`TARGET_NEWER`).
- No harness yet (first install or another setup): any existing file that differs is kept and a `<file>.new` is written beside it.
- After install, `AGENTS.md`, `CLAUDE.md`, settings, `harness.json`, `board.md` and workflows are yours: upgrades only write `.new` for them.
- Setup never takes over git hooks owned by husky, lefthook, pre-commit or custom `.git/hooks` (`HOOKS_PATH_TAKEN`; `--force-hooks` to override), and never replaces a real `.claude/skills` or `.claude/agents` folder.

Requires `git` and `jq` (macOS 15+ ships jq; else `brew install jq`). Optional: `gitleaks`, `shellcheck`, `gh`.
Scripts are bash 3.2 compatible (stock macOS) and use only POSIX/BSD-safe tools.

## Context ring under the prompt

`.claude/settings.json` sets a project status line: `◑ 52% · Opus · feat/ABC-1-x · /handoff?` (green < 50%, yellow < 75%, red above).
For every project on this machine: `.agents/bin/install-statusline` (dry run), then `--apply` (keeps a `.bak` of `~/.claude/settings.json`).

## What is in it

| Path | What |
|---|---|
| `AGENTS.md` | Shared rules: hard rules, working rules, gates, orchestration, lean code, commits/CI, board, harness map (< 150 lines, enforced) |
| `CLAUDE.md` | `@AGENTS.md` + Claude-only notes |
| `.gemini/settings.json` | Points Gemini CLI at `AGENTS.md` |
| `.claude/settings.json` | Hooks, permissions, status line, subagent depth 2 |
| `.agents/harness.json` | The one config file: checks per stage, command policy, formatters, thresholds |
| `.agents/bin/` | `help` lists them all. `check`, `lint`, `selftest`, `triage`, `gate-check`, `git-task`, `board-cache`, `repeats`, `work-gc`, `package`, `install-statusline`, `harness-install` |
| `.agents/hooks/` | command-policy, guard-write, agent-guard, session-context, precompact-state, new-task-check, format, pr-board-check, delegation-nudge, repeat-check |
| `.agents/githooks/` | commit-msg (Conventional Commits), pre-commit (gitleaks, AGENTS.md budget, syntax), pre-push (no main, commit-stage checks) |
| `.agents/agents/` | scout, board-scout (haiku) · coder (sonnet) · architect, grader, ui-critic (opus), each with a fixed `VERDICT:` report |
| `.agents/skills/` | handoff, board, git, checks, intake-qa, gate-review, ui-review |
| `.agents/templates/` | handoff, PR body, agent report |
| `.agents/tests/` | one test per hook and script; `selftest` runs them |
| `.github/` | CI (lint + commit / platform / acceptance stages, PR-title check), release with a protected environment, Dependabot |

## Output contract

Every script ends with `STATUS: <CODE> [detail]` and exits 0 (OK_*), 1 (needs action) or 2 (usage).
The `git` and `checks` skills map each code to its next step, so an agent acts on the code instead of reasoning over output.

## Verify

```sh
.agents/bin/selftest     # every hook, git hook and script
.agents/bin/lint         # syntax, headers, JSON, AGENTS.md budget, frontmatter
```
