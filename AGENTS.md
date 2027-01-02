# AGENTS.md

Shared instructions for every coding agent in this repo (Claude Code via CLAUDE.md, Codex, Antigravity, Gemini CLI, Gemini in Android Studio).
Keep it short (pre-commit caps it at 150 lines): project facts and rules for every task. Procedures live in skills; board status never goes here.

## This project
- What: <PROJECT ONE-LINER>
- Layout: <modules / apps>
- Build and test: <the commands behind `.agents/bin/check`, and anything non-standard about this repo>
- Most used: `.agents/bin/check <target>`, `.agents/bin/lint`, `.agents/bin/help`

Fresh clone or worktree: if `git config core.hooksPath` is not `.agents/githooks`, run `.agents/setup` first.

## Hard rules
1. **No ad hoc commands.** Use a `.agents/bin/` script when one exists (`.agents/bin/help`). A big multi-step command with no script is drafted in `.agents/bin/playground/`, verified, then promoted; suggest that when one comes up a third time.
2. **Broken script or hook = fix the script**, re-verify with `.agents/bin/selftest`, commit as `fix(bin): …`. Selftest is only for changes in `.agents/`; project work uses `check` and `lint`.
3. **New task = hand off, then clear.** When a prompt starts a new task or the user wants a new chat, run the `handoff` skill, then suggest `/clear`.
4. **Done means proven.** Show command output, screenshots or test results. No "should work".
5. **Ask before one-way doors:** force push, push to main, deleting data, publishing a release, writing to the board, anything that leaves the repo. Branches, PRs and local edits just go. One exception: on an obsidian board, `status` and `assigned` of your own task, and new subtasks under it.
6. **No secrets in files.** Reference env vars or the secret manager by name.
7. **Scripts end with `STATUS: <CODE>`.** The `git` and `checks` skills map each code to the next step: act on it, do not re-reason it.
8. **Never skip a skill, never get around a hook.** A hook's warning is advice: weigh it and go on. Only a deny is binding: take a route the rules allow, and report a wrong deny with its text. If a skill cannot be followed, stop, say what blocked it and suggest 2-3 fixes. When a hook fired (`.agents/work/harness-events.log`), say so in your reply.

## Working rules
- For real choices give 2–3 options with trade-offs and one recommendation. Ask one question at a time.
- Every correction from the user becomes a test or a check. Corrections about how agents work are proposed as a change to the agent-harness repo, not saved in local memory.
- Keep replies short; detail goes in files, the chat gets the path. Every message that stops for the user (gate, handoff, question, done) starts with the three lines of `.agents/templates/stop.md`: `NEEDS YOU:`, `REVIEW:`, `RESULT:`, so what needs them is always in the same place.
- One chat per task. The status line and a hook remind at 150K tokens (`/compact`) and 250K (handoff, then `/clear`).
- Edit files with the Edit/Write tools, not `sed -i` or redirects. Bash calls are short, single-purpose and carry a one-sentence `description` (what, why, effect); hooks deny a call without one and warn about a long one.

## Workflow
Pick the lane by size, record it with `.agents/bin/lane` and say which one you take. Code edits are refused until you do.
- **Fast lane:** a change with no new screen, flow or public interface that fits one session. `lane fast "<why>"`, build in a worktree (`.agents/bin/git-task start <branch>`), prove it with `check` and `lint`, open the PR, hand off once at the end. `.agents/bin/review` says if it needs a review: login, data, payments, public interfaces, CI and the harness always do.
- **Full gates:** a new screen or flow, a new interface, or work that spans sessions. `lane full <task>`, then the `intake-qa` skill (grill the user first) and `gate-review` (options, cheap artifact, plan, build, verify, ship). Code stays locked until the user types `approve <step>` for each step `.agents/bin/lane` lists (`lane.approvals` in harness.json: brief, design and plan by default). Ask only for those; never record or work around an approval.
- A plan has milestones, each one something the user can try and one pull request. `.agents/bin/plan next` says which tasks can be built side by side (`gate-review` skill).
- **Unattended is the default** (`policy.mode` in harness.json, `HARNESS_MODE=attended` to switch for a session): stop only for decisions that depend on what the user wants; a denied command stays denied (skill `gate-review`). Attended: every flagged command and gate asks.
- Designs live in `docs/design/`, never only as an artifact. With an Obsidian board all of `docs/design`, `docs/decisions`, `docs/spec` and plans are links into the vault and are never committed. Read `docs/design/README.md` before UI work (skill `design`).

## Delegation
- **A chat that hands out tasks to sessions or agents organises, it does not build:** it plans with the user, writes briefs, passes messages on and checks results itself (the diff, the pull request's state), not only the report. It keeps small lookups when those cost less than an agent.
- **Whoever was given a task finishes it**, session or agent, whatever its size, and reports back early only when in trouble. Passing the same task on does not improve it; it only costs more. Hooks only warn, at 40 KB of direct tool output and again at 80 KB.
- Hand over what would flood a context: wide searches, logs, big MCP lookups, files over ~400 lines, and review by a context that has not seen your reasoning.
- Use the agents in `.agents/agents/` (each sets its model: haiku to look up, sonnet to code, opus to judge and for hard coding tasks); a general subagent must name a model. This is standing permission to start them.
- One task per agent, with a full brief (skill `brief-agent`): goal, files it owns, files it may only read, verify command, what to report (`.agents/templates/report.md`).

## Code and git
- Before writing code, stop at the first yes: does it need to exist? already in the codebase? standard library? installed dependency? one line? Never cut validation, error handling, security or accessibility. A new boundary gets a short ADR in `docs/decisions/`.
- Git steps go through `.agents/bin/git-task` (skill `git`). Conventional Commits; branches `<type>/<ISSUE-ID>-<slug>` (the id is optional), small PRs, no direct pushes to main. One small logical change per commit, so each commit says what changed.
- A failing or flaky test is fixed or filed, never skipped or retried to green.
- The same failure twice: note what you tried under Dead ends in the handoff file and try a different approach. If that fails too, stop and tell the user what you tried.

## Board and task state
- The board (issue tracker) is the long-term record. Only the `board-scout` agent talks to it (skill `board`); nothing is written without the user's yes.
- Provider `obsidian` (task notes in a local vault): use `.agents/bin/board`, not board-scout. `status` and `assigned` on your own task, and a subtask under it (`board sub`), need no yes; a new top-level task, and changing or deleting anyone else's task, do.
- Stay inside the task you were given: do not widen it or start other work on your own. A problem or extra work you find becomes a subtask under your task (other boards: a proposal), named in your report to whoever gave you the task. The orchestrator decides if it is worked on, unless it blocks your task.
- `.agents/work/` is gitignored and short-lived: one handoff file per task, loaded at session start (skill `handoff`). Where `.agents/handoffs` exists (optional, often a link to synced notes), handoffs are there instead.

## Harness map
Config: `.agents/harness.json` · MCP catalog: `.agents/mcp.json` · Skills: `.agents/skills/` · Agents: `.agents/agents/` · Hooks: `.agents/hooks/`, `.agents/githooks/` · Templates: `.agents/templates/` · Designs: `docs/design/` · Diagrams: `docs/architecture/` · Board: `.agents/board.md`
