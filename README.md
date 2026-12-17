# agent-harness

A drop-in harness for coding agents (Claude Code, Antigravity, Gemini CLI, Gemini in Android Studio).
It turns the rules you would otherwise repeat in every prompt into files, scripts and hooks that every agent and every session gets the same way.

## Why use it instead of ad hoc prompting

Prompting as you go works for one session. It breaks down over weeks, across worktrees, and across agents:

| Ad hoc | With the harness |
|---|---|
| The agent improvises shell pipelines and re-reads thousands of lines of build output | Verified `.agents/bin` scripts print a short summary and end with `STATUS: <CODE>`; the full log goes to a file |
| The agent reasons about every result again ("is this conflict bad? what now?") | Each code maps to a next step in a skill table, so the answer is looked up, not re-derived. Cheaper and the same every time |
| Rules live in your head and get re-typed or forgotten | Rules live in one `AGENTS.md` that Claude, Gemini and Antigravity all read |
| Long sessions drift, then compaction loses decisions | `/handoff` saves status, plan and memories to a small file; `/clear` starts the next task clean; hooks reload it |
| "Should work" | Gates end with proof: checks, `gate-check`, a grader agent in a fresh context with a PASS / FIX / BLOCK verdict |
| Expensive model does everything | Haiku collects, Sonnet builds, Opus judges; each agent returns a fixed short report |
| Mistakes repeat | Guards block force pushes to main, secrets in files, raw commands that have a script; corrections become tests; a third repeat of a command suggests a new script |

The net effect: fewer tokens per task, fewer redo loops, and the same behavior in every repo and from every agent.

## Install

New or existing repo, with Node 18+ (no npm dependencies; needs `bash`, `git`, `jq`):

```sh
npx github:AndiCoding/agent-harness init [dir]            # once it is on GitHub
npx --package ./agent-harness-0.4.0.tgz agent-harness init [dir]   # from a local `npm pack`
```

Without Node, from a checkout of this repo: `.agents/bin/harness-install <dir>`.
Options: `--dry-run` (show changes), `--upgrade` (repo has an older harness), `--no-setup`.

Install runs `.agents/setup` too (git hooks, `.claude` links). After that nothing is manual: a fresh clone or worktree sets itself up the first time Claude Code starts there.

### Existing repos are safe

- **Same version installed:** no-op (`OK_UP_TO_DATE`). **Older:** nothing changes until `--upgrade`. **Newer:** refused (`TARGET_NEWER`).
- **Your own files** (`AGENTS.md`, `CLAUDE.md`, `.claude/settings.json`, workflows, anything that differs): never overwritten. The harness version is written beside it as `<file>.new` for you to merge, then delete the `.new`.
- **Other hook tools** (husky, lefthook, pre-commit, custom `.git/hooks`): kept. Setup reports `HOOKS_PATH_TAKEN`; call `.agents/githooks/*` from your tool, or re-run setup with `--force-hooks`.
- **A real `.claude/skills` or `.claude/agents` folder:** kept (`SKILLS_DIR_TAKEN`); move its contents into `.agents/` when you are ready.

After installing: fill in `## This project` in `AGENTS.md`, your build and test commands in `.agents/harness.json`, and your issue tracker in `.agents/board.md`. Restart Claude Code in the repo.

## How to use it

1. **Start a task:** "start ABC-12". The agent reads the board issue (board-scout), asks intake questions one at a time, and writes a short brief.
2. **Gates:** brief → options → cheap sketch → plan → build → verify → ship. Each gate ends with a file, your OK, `/handoff`, `/clear`. Small reversible changes take the fast lane.
3. **Build:** `git-task start feat/ABC-12-slug` makes a worktree; coder agents work test-first; `check` runs your checks quietly.
4. **Verify:** `gate-check 5` plus the grader (and ui-critic for UI) must say PASS.
5. **Ship:** `git-task pr "feat: …"`, the board update is proposed (written only after your yes), `git-task merge` (asks first), `git-task finish`.
6. **Watch context:** the status line under the prompt shows `◑ 52% · Opus · branch · /handoff?`. For all projects: `.agents/bin/install-statusline --apply`.

Commands you type yourself: `.agents/bin/help` lists them all.

## What it includes

| Path | What |
|---|---|
| `AGENTS.md` | The shared rules (< 150 lines, enforced): hard rules, gates, orchestration, lean code, commits and CI, board, harness map |
| `CLAUDE.md`, `.gemini/settings.json` | Thin shims so Claude and Gemini CLI read `AGENTS.md` (Antigravity reads it natively) |
| `.claude/settings.json` | Hooks, permissions (no `.env` reads, ask before tracker writes), status line, subagent depth 2 |
| `.agents/harness.json` | The one config: checks per CI stage, command policy, formatters, thresholds |
| `.agents/bin/` | `check`, `lint`, `selftest`, `triage`, `gate-check`, `git-task`, `board-cache`, `repeats`, `work-gc`, `package`, `install-statusline`, `harness-install` |
| `.agents/hooks/` | command-policy, guard-write (secrets), agent-guard (models), session-context (+ self-setup), precompact-state, new-task-check, format, pr-board-check, delegation-nudge, repeat-check |
| `.agents/githooks/` | commit-msg (Conventional Commits), pre-commit (gitleaks, size budget, syntax), pre-push (no main, fast checks) |
| `.agents/agents/` | scout, board-scout (haiku) · coder (sonnet) · architect, grader, ui-critic (opus), each with a fixed `VERDICT:` report |
| `.agents/skills/` | handoff, board, git, checks, intake-qa, gate-review, ui-review |
| `.agents/templates/` | handoff, PR body, agent report |
| `.agents/tests/` | one test per hook and script, run by `selftest` |
| `.github/` | CI (lint, commit / platform / acceptance stages, PR-title check), release behind a protected environment, Dependabot |

## Output contract

Every script ends with `STATUS: <CODE> [detail]` and exits 0 (OK_*), 1 (needs action) or 2 (usage). New scripts start in `.agents/bin/playground/`, get a test, then move to `.agents/bin/`.

## Verify

```sh
.agents/bin/selftest    # every hook, git hook and script
.agents/bin/lint        # syntax, headers, JSON, AGENTS.md budget, frontmatter, versions
npm test                # both
```

Scripts target bash 3.2 (stock macOS) and BSD/GNU-safe tools. On Windows use Git Bash or WSL.
