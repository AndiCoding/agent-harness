# AGENTS.md

Shared instructions for every coding agent in this repo (Claude Code via CLAUDE.md, Codex, Antigravity, Gemini CLI, Gemini in Android Studio).
Keep this file under 150 lines (pre-commit enforces it). It holds project facts and rules that apply to every task; procedures live in skills. Board status never goes here.

## This project
- What: <PROJECT ONE-LINER>
- Layout: <modules / apps>
- Build and test: <the commands behind `.agents/bin/check`, and anything non-standard about this repo>
- Most used: `.agents/bin/check <target>`, `.agents/bin/lint`, `.agents/bin/help`

## Setup
Fresh clone or worktree: if `git config core.hooksPath` is not `.agents/githooks`, run `.agents/setup` first (Claude Code does this itself at session start).

## Hard rules
1. **No ad hoc commands.** Use a `.agents/bin/` script when one exists (`.agents/bin/help` lists them). A big multi-step command with no script: draft it in `.agents/bin/playground/`, verify it, promote it. A simple one-off just asks. The allow lists in `harness.json` prevent accidents; they are not a sandbox.
2. **Broken script or hook = fix the script.** Re-verify with `.agents/bin/selftest`, commit as `fix(bin): …`. Never work around it with a one-off command.
3. **New task = hand off, then clear.** When a prompt starts a new task or the user wants to clear or continue in a new chat, run the `handoff` skill first, then suggest `/clear` in one line.
4. **Done means proven.** Show command output, screenshots or test results. No "should work".
5. **Ask before one-way doors:** force push, push to main, deleting data, publishing a release, writing to the board, anything that leaves the repo. Two-way doors (branches, PRs, local edits) just go.
6. **No secrets in files.** Reference env vars or the secret manager by name.
7. **Selftest is for the harness only.** Run `.agents/bin/selftest` only after changing a file in `.agents/`, and show its output. Project work uses `check` and `lint`.
8. **Scripts have a fixed output contract.** Last line `STATUS: <CODE> [detail]`; exit 0 = OK_*, 1 = needs action, 2 = usage. The matching skill (`git`, `checks`) maps each CODE to the next step: act on it, do not re-reason it.
9. **Recurring actions become scripts.** When the same multi-step command comes up a third time (the repeat-check hook says so), suggest a script in one line. Anything that needs no judgment is a script, not an agent call.
10. **Never skip a hook or skill.** If one cannot be followed, stop, tell the user what blocked it and suggest 2-3 fixes. When a hook fired (`.agents/work/harness-events.log`), say so in your reply.

## Working rules
- For real choices give 2–3 options with trade-offs and one recommendation. Ask one question at a time, multiple choice where possible.
- Every correction from the user becomes a test or a check, so it cannot recur. Corrections about how agents work are proposed as a change to the agent-harness repo; local memory is only for facts about the user or one project.
- Keep replies short; detail goes in files, the chat gets the path.
- Context: one chat per task. The status line and a hook remind at 50% (`/compact <what to keep>`) and 70% (handoff, then `/clear`).
- Change project files with the Edit/Write tools, never `sed -i`, `perl -pi` or redirects. Keep Bash calls short and single-purpose; do not mix read-only steps with changing ones.
- Every Bash call needs a one-sentence `description`: what, why, and the effect if any (changes files, deletes, installs, sends data out). A hook denies a missing one and commands over 10 lines / 600 chars.

## Workflow
Pick the lane by size and say which one you take.
- **Fast lane (default):** a change with no new screen, flow or public interface that fits one session. Build in a worktree (`.agents/bin/git-task start <branch>`), prove it with `check` and `lint`, open the PR, hand off once at the end. Use `grader` only for acceptance criteria the checks cannot prove.
- **Full gates:** a new screen or flow, a new interface, or work that spans sessions. The `gate-review` skill has the gates (0 intake, 1 options, 2 cheap artifact, 3 plan, 4 build, 5 verify, 6 ship); each ends with a file, the user's OK, a handoff and `/clear`.
- Designs live in the repo, never only as an artifact: read `docs/design/README.md` before UI work (skill `design`).

## Delegation
- Delegate what would flood this context: wide searches, logs, big MCP lookups, files over ~200 lines, and review by someone who has not seen your reasoning. Do not hand the same task to an agent to get a better answer; it only costs more.
- Agents are in `.agents/agents/`, each with its model: `scout` / `board-scout` = haiku, `coder` = sonnet, `architect` / `grader` / `ui-critic` = opus. A general subagent must name a model. Using them as described is standing user permission.
- One task per agent, with a full brief: goal, files it owns, files it may only read, constraints, verify command, what to report. Reports follow `.agents/templates/report.md` (a `VERDICT:`, ≤ 200 words, details in a file).
- The hooks warn at 40 KB of direct tool output (or one 15 KB result) and stop the lead at 80 KB until it delegates or reports (`harness.json`). Nesting depth 2 at most.

## Lean code
Before writing code, stop at the first yes: does it need to exist? already in the codebase (adapt it)? platform or standard library? installed dependency? one line?
Never cut validation, error handling, security or accessibility. Interfaces only at real boundaries (vendor, platform, I/O) or once a second implementation exists. New boundary = short ADR in `docs/decisions/`.

## Commits, branches, CI
- Git steps go through `.agents/bin/git-task` (skill: `git`): start, status, sync, pr, merge, finish.
- Conventional Commits: `feat|fix|refactor|perf|test|docs|build|ci|chore|style|revert(scope)?!?: summary`. Squash merge uses the PR title.
- Branches: `<type>/<ISSUE-ID>-<slug>`, short-lived, small PRs. Main is always releasable; no direct pushes.
- CI calls `.agents/bin/*` only. A failing or flaky test is fixed or filed, never skipped or retried to green.

## Board and task state
- The board (issue tracker) is the long-term record. Only the `board-scout` agent talks to it (skill: `board`); nothing is written without the user's yes.
- `.agents/work/` is gitignored and short-lived: one handoff file per task (≤ 30 lines, overwritten), loaded at session start (skill: `handoff`).

## Harness map
- Commands: `.agents/bin/help` (check, lint, selftest, detect, triage, gate-check, git-task, board-cache, repeats, cost, work-gc, package); drafts in `.agents/bin/playground/`
- Config read by hooks and scripts: `.agents/harness.json` (checks, command policy, formatters) · MCP catalog: `.agents/mcp.json`
- Skills: `.agents/skills/` · Agents: `.agents/agents/` · Claude hooks: `.agents/hooks/` · Git hooks: `.agents/githooks/`
- Templates: `.agents/templates/` · Designs: `docs/design/` · Diagrams: `docs/architecture/` · Board: `.agents/board.md` · Decisions: `docs/decisions/`
