# AGENTS.md

Shared instructions for every coding agent in this repo (Claude Code via CLAUDE.md, Codex, Antigravity, Gemini CLI, Gemini in Android Studio).
Keep this file under 150 lines (pre-commit enforces it). Board status never goes here.

## This project
<!-- Fill in: one paragraph on what it is, the modules, and the 3-5 most used commands. -->
- What: <PROJECT ONE-LINER>
- Layout: <modules / apps>
- Most used: `.agents/bin/check <target>`, `.agents/bin/lint`, `.agents/bin/help`

## Setup
Fresh clone or worktree: if `git config core.hooksPath` is not `.agents/githooks`, run `.agents/setup` first (Claude Code does this itself at session start).

## Hard rules
1. **No ad hoc commands.** Use a `.agents/bin/` script when one exists; never retype its command by hand (`.agents/bin/help` lists them).
   Big multi-step command with no script yet? Draft it in `.agents/bin/playground/`, make its output deterministic, verify it, promote it. A simple one-off command just asks. Clean commands and file work inside `.agents/work/` or `.agents/bin/playground/` run without a prompt (`policy.autoAllow`). The allow lists in `harness.json` prevent accidents; they are not a sandbox, and anything that can discard work or leave the machine always asks.
2. **Broken script or hook = fix the script.** Re-verify with `.agents/bin/selftest`, commit as `fix(bin): …`. Never work around it with a one-off command.
3. **New task = hand off, then clear.** When a prompt starts a new task, a gate passes, or the user says they want to clear, reset or continue in a new chat (invoke the handoff skill yourself), run `/handoff` first (status, plan, memories to `.agents/work/<issue>.md`, shown in chat), then suggest `/clear` in one line.
4. **Done means proven.** Show command output, screenshots or test results. No "should work".
5. **Ask before one-way doors:** force push, push to main, deleting data, publishing a release, writing to the board, anything that leaves the repo. Two-way doors (branches, PRs, local edits) just go.
6. **No secrets in files.** Reference env vars or the secret manager by name.
7. **Selftest is for the harness only.** Run `.agents/bin/selftest` only after you change a file in `.agents/` (scripts, hooks), and show its output. For project work use `check` and `lint`; never suggest selftest otherwise. After an upgrade the user may run it once by hand.
8. **Scripts have a fixed output contract.** Last line `STATUS: <CODE> [detail]`; exit 0 = OK_*, 1 = needs action, 2 = usage. The matching skill (`git`, `checks`) maps each CODE to the next step: act on it, do not re-reason it.
9. **Recurring actions become scripts.** When the same kind of command or step comes up a third time (the repeat-check hook says so, `/handoff` lists `.agents/bin/repeats`), suggest a script in one line: playground, verify, promote. Only big custom (multi-step) commands become scripts; a simple command just asks each time, and a destructive one always asks, also inside a script (`policy.askScripts`). Anything that needs no judgment is a script, not an agent call.
10. **Never skip a hook or skill.** If one cannot be followed or delegated with your tools, do not carry on alone: stop, tell the user what blocked it, suggest 2-3 fixes. Whenever a hook fired (see `.agents/work/harness-events.log`), say so in your reply and what you did about it.

## Working rules
- Converge step by step. For real choices give 2–3 options with trade-offs and one recommendation; mark what stays open for exploration.
- Ask one question at a time, multiple choice where possible.
- Every correction from the user becomes a test or a check, so it cannot recur. Corrections about how agents work (hooks, skills, commands, approvals, reports) are proposed as a change to the agent-harness repo, with a hook or test where possible; local memory is only for facts about the user or one project. If the harness cannot change now, list it under "Harness gaps" in the handoff.
- Keep replies short; detail goes in files, the chat gets the path.
- Context hygiene: at natural breaks (task done, gate passed, after big tool output) tell the user the context use in one line and suggest `/compact <what to keep>` to continue, or for new work tell the user to say "I want to clear this chat" (saves their picks), then `/clear`. The status line and a hook remind at 50% and 70%.
- Change project files with the Edit/Write tools, never `sed -i`, `perl -pi` or redirects: edits keep the normal permissions and show a clean diff. Keep Bash calls short and single-purpose; one writing part in a chain makes the whole line ask.
- Every Bash call needs a `description`: what, why, and the effect (changes files where, deletes, installs, sends data off this machine); name the script file if you run one. The hook denies a missing one and commands over 10 lines / 600 chars: split them or write a script file. Do not mix read-only steps with changing ones. Example: "Push the fix branch to GitHub so the pull request can be opened".

## Workflow gates
Each gate ends with a file, the user's OK, `/handoff` and `/clear`. Skills: `intake-qa`, `design`, `gate-review`, `handoff`.

| Gate | Output | Exit |
|---|---|---|
| 0 Intake | brief (≤ 1 page) | user confirms |
| 1 Options | 2–3 options + pick | user picks |
| 2 Cheap artifact | UI: `design` skill (brief + mockup, ui-critic review); else interface stubs | user accepts the shape |
| 3 Plan | tasks with files, verify command, agent | `gate-check 3` OK + user approves |
| 4 Build | code in a worktree (`.agents/bin/git-task start <branch>`) | `gate-check 4` OK |
| 5 Verify | evidence; `grader` (+ `ui-critic` for UI) | `gate-check 5` OK |
| 6 Ship | PR + board update proposal | merged |

Designs live in the repo, never only as an artifact: mockups, briefs and design decisions in `docs/design/` (read `docs/design/README.md` before UI work; decisions in `docs/design/decisions.md`), architecture diagrams beside the architecture docs (default `docs/architecture/`, Mermaid first). The board only links to them on main.
Fast lane: one file or a small reversible change with no UI or interface change skips gates 1–2. Say you take it and why.
Superpowers skills fit the gates: brainstorming (0–1), writing-plans (3), subagent-driven-development and TDD (4), verification-before-completion (5), systematic-debugging for bugs.

## Orchestration
- The lead session orchestrates and talks to the user. Self-contained work goes to an agent from `.agents/agents/` with a full brief: goal, files it owns, files it may only read, constraints, verify command, what to report.
- **One task per agent.** Send a running agent follow-ups only for corrections to the same work. A new task gets a new agent; if it touches the same files, start it once the first is done and committed. Deliver finished parts as they are ready, do not hold them back for the next one.
- Models: `scout` / `board-scout` = haiku (lookups, collation), `coder` = sonnet (implementation, tests), `architect` / `grader` / `ui-critic` = opus (judgment). A general subagent must name a model (agent-guard enforces). Using these agents as described here is standing user permission to start them.
- MCP: recommended servers per project come from `.agents/bin/detect --mcp` (catalog `.agents/mcp.json`); added per user, tokens only in env vars. Big MCP lookups go to `scout` / `board-scout`, which inherit MCP tools read-only (a hook denies writes) and return a summary, not raw results. The delegation hooks warn at 15 calls / 40 KB of tool output (or one 15 KB result) and stop the lead at 80 KB (`harness.json`).
- Scan cheap, reason expensive: tools + haiku collect findings with file:line into `.agents/work/scratch/<issue>/`; opus judges; the lead gets a summary.
- Every agent ends with the fixed report in `.agents/templates/report.md`: a `VERDICT:` from its enum (grader/ui-critic: PASS | FIX | BLOCK), ≤ 200 words, details in a file. The lead does not read files over ~200 lines itself.
- Nesting depth 2 at most (lead → workstream lead → workers). Workers have no Agent tool. A workstream lead restarts fresh at each gate from its plan file.

## Lean code
Before writing code, stop at the first yes: does it need to exist? already in the codebase (adapt it)? platform or standard library? installed dependency? one line?
Never cut validation, error handling, security or accessibility. Interfaces only at real boundaries (vendor, platform, I/O) or once a second implementation exists. New boundary = short ADR in `docs/decisions/`.

## Commits, branches, CI
- Git steps go through `.agents/bin/git-task` (skill: `git`): start, status, sync, pr, merge, finish.
- Conventional Commits: `feat|fix|refactor|perf|test|docs|build|ci|chore|style|revert(scope)?!?: summary` (commit-msg hook + CI PR-title check). Squash merge uses the PR title.
- Branches: `<type>/<ISSUE-ID>-<slug>`, short-lived, small PRs. Main is always releasable; no direct pushes.
- CI calls `.agents/bin/*` only; no logic in workflow YAML beyond setup and caching. Commit stage stays under ~10 min.
- Build once, promote the same artifact. A failing or flaky test is fixed or filed, never skipped or retried to green.
- Previews deploy automatically; publishing a release needs the user's approval.

## Board
The board (issue tracker) is the long-term record; provider and adapter in `.agents/board.md`. Only the `board-scout` agent talks to it (skill: `board`):
`related(work)`, `get(id)`, `propose(update)`, `pr-impact`. Nothing is written to the board without the user's yes.
Local cache `.agents/work/board.md` (≤ 20 lines, related issues only, refreshed when older than 24 h).

## Task state
- `.agents/work/` is gitignored and short-lived. Only the current task's handoff (≤ 30 lines) auto-loads at session start.
- One handoff file per active task, overwritten, never a log. Findings go in `.agents/work/scratch/<issue>/` and are deleted once their conclusions move to the handoff or plan.
- After the PR merges: closing comment on the board issue (after a yes), then delete the task's files (`.agents/bin/work-gc`).

## Harness map
- Commands: `.agents/bin/help` (check, lint, selftest, detect, triage, gate-check, git-task, board-cache, repeats, cost, work-gc, package); drafts in `.agents/bin/playground/`
- Config read by hooks and scripts: `.agents/harness.json` (checks, command policy, formatters) · MCP catalog: `.agents/mcp.json`
- Skills: `.agents/skills/` · Agents: `.agents/agents/` · Claude hooks: `.agents/hooks/` · Git hooks: `.agents/githooks/`
- Templates (handoff, PR body, agent report, design brief): `.agents/templates/` · Designs: `docs/design/` (templates in `.agents/templates/design/`) · Diagrams: `docs/architecture/` · Board: `.agents/board.md` · Task state: `.agents/work/` · Decisions: `docs/decisions/`
