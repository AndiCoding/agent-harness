# Workflow

How work moves from an idea to a merged PR, where it stops for you, and how to clear the chat on the way.

## Discover the path before you build it

Prompting until something works sends you down a street, and you only find out it was the wrong one after the code exists. The harness works in short stages instead, like agile iterations: each one makes the cheapest artifact that can prove you wrong, and you decide whether to go on before more is spent.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/workflow-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset="assets/workflow-light.svg" />
  <img alt="Vibe Coding vs. AI Engineer Framework — Workflow and Time to Release" src="assets/workflow-light.svg" width="100%" />
</picture>

| Stage | What you get | What it settles |
|---|---|---|
| Intake | a one-page brief | the actual problem, users and non-goals |
| Options | 2–3 approaches with trade-offs | which path to take, and what stays open |
| Cheap artifact | a mockup, a flow or interface stubs | whether the shape is right, before any real code |
| Plan | tasks with files and a verify command | what "done" means for each step |
| Build, verify, ship | code, test evidence, a PR | that it works, shown, not claimed |

Each stage ends with a file and your OK, then a handoff, so the next session starts fresh from the decision rather than from a long chat. A good harness makes this the default: the gates and skills ask the right question at the right time, checks and reviewers (grader, ui-critic) push back early, and anything that changes direction gets surfaced as a choice for you instead of being quietly coded around. Most changes are small and take the fast lane instead: build, checks, PR. The stages are for a new screen or flow, a new interface, or work that spans sessions.

## Where the agent stops for you

The agent stops for your OK at fixed points. At each stop it lists the files you should review, as paths, before it asks to continue. The first two rows are the default; [`lane.approvals`](#design-comes-before-code) decides which of them you get.

| Stop | You review | Then |
|---|---|---|
| Brief (gate 0) and design (gate 2) | `docs/design/<ISSUE>/brief.md`: your answers, what the agent assumed, the shape | you type `approve brief`, `approve design` |
| Plan (gate 3) | `docs/design/<ISSUE>/plan.md`: the milestones, and each task's files at `path:line`, the change and its tests | you type `approve plan` |
| Progress (every handoff) | the handoff file and the files changed since the last one | you pick what carries over, then `/clear` |
| Review (gate 5) | the reports in `.agents/work/scratch/<ISSUE>/`, and for a high-risk change the files listed in the pull request | you OK the findings or ask for fixes |
| Pull request | the PR on GitHub | you merge, or say yes when `git-task merge` asks |

One-way doors (force push, push to main, deleting data, a release, writing to the board) ask every time, whatever stage you're at. The one exception: on an Obsidian board an agent sets `status` and `assigned` on its own task, and adds new subtasks under it, without asking. The fast lane skips the gates, but it still stops at the handoff and the PR.

## Design comes before code

A hook refuses code edits until the task has a lane, so an agent cannot start building on a guess.

- **Fast lane**, for a small change: the agent records one line on why it is small (`.agents/bin/lane fast "<why>"`) and builds. You are not asked anything. When the branch grows past 10 files or 400 added lines it is stopped, and the agent moves it to the full lane or asks you.
- **Full lane**, for a new screen, flow or interface, or work that spans sessions: the agent questions you first (users, main flow, edge cases, failure, data, scope, risk), writes the brief, then the design, then the plan. Code opens when you have approved all three, or the ones you chose in `lane.approvals`.

You approve by typing it on a line of its own, at the end of your message:

```
approve brief
approve design and plan
approve all
approve fast lane      (let a small change grow, or skip the gates for this task)
```

An approval counts only when the file behind it is complete (`gate-check 0`, `2` and `3`), and only for what you saw: when the answers, the criteria, the design or its mockups, or the scope and tasks of the plan change afterwards, code locks again until you approve the change. Ticks, links and task details may change freely. You can approve from the main checkout when one worktree is waiting; with several, say it in the right one. The agent cannot record one: the command is refused to it. You can also run `.agents/bin/lane ok brief` in a terminal. `git-task finish` clears the lane and its approvals. They are kept in the git folder of this computer, so type them again when you continue on another one.

**Fewer approvals.** `lane.approvals` in `.agents/harness.json` lists the steps that wait for you: `["brief", "design", "plan"]` by default. With `["plan"]` the agent still writes the brief and the design, but you approve once. The approval is refused, with the reason, when the brief or the design is missing or incomplete at that moment. After it, only a change to the plan's scope or tasks locks the code again. `approve all` covers the steps in the list. A value that is empty or has another word in it counts as all three, and you are told.

Notes, `docs/` and Markdown are never locked. A branch with code but no lane, for example from edits made with a script, is stopped at `git-task pr`. Limits and exceptions are in `lane` in `.agents/harness.json`; `"lock": "off"` turns it off. Like the rest of the harness this catches mistakes and shortcuts; it is not a security boundary.

## Review follows the risk

`.agents/bin/review` rates each branch, and `git-task pr` refuses to open the pull request without the review that takes.

| Risk | When | Review |
|---|---|---|
| Low | small, nothing sensitive | the checks |
| Normal | the full lane, a change past the fast lane's limits, or an edit to `AGENTS.md`, `REVIEW.md`, a skill or an agent | also the `grader` agent, in a context that has not seen the work |
| High | login and permissions, stored data, payments, public interfaces, CI, the harness's own scripts and settings; also in the fast lane | also a full code review, and "Read these first" in the pull request: at most 10 files for you |

A review covers the code it read. When the code changes afterwards the review is old and the pull request waits for a new one; a rebase that leaves the change alone, or a note, does not count. After two rounds, or when you have read it yourself, type `approve review`: it accepts this version only, and the agent cannot type it for you.

The risk comes from words in file paths (`LoginScreen.kt`, `migrations/`), so a sensitive change in a plainly named file can be missed. Add paths to `review.high` in `.agents/harness.json`, and ones that are flagged for no reason to `review.low`. `"require": "off"` turns the check off. Like the lane, it stops mistakes and shortcuts; the reports are files an agent writes, so it is not a security boundary.

The hooks run in Claude Code and Codex. Other agents, and cloud threads that do not load the repo's hooks, are only stopped at `git-task pr`.

## Milestones, and tasks side by side

A plan is split into milestones. Each one is something you can try, says how to try it, and becomes one pull request, so you see the first result early and can change course before the rest is built.

Inside a milestone every task lists the files it changes and the tasks it comes after. `.agents/bin/plan check` refuses a plan in which two tasks that may run together change the same file. While building, `plan next` says which tasks can start. When there are several, `git-task split 2 3` gives each a branch and a worktree with its own agent (at most 3 at once), and `git-task join 2` brings a finished one back, after checking that it only touched its own files. A milestone with fewer than 3 tasks is built by one agent, because parallel agents cost more tokens. Both numbers are in `plan` in `.agents/harness.json`.

The plan is beside the brief in `docs/design/<ISSUE>/`: in git, or in the vault with an Obsidian board. On Linear, GitHub or Jira the agent proposes issues for the milestones and tasks, and creates them after one yes. One `approve plan` covers all its milestones; code locks again when the scope, milestones or tasks change.

## Clear the chat without losing your place

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/memory-handoff-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset="assets/memory-handoff-light.svg" />
  <img alt="Vibe Coding vs. AI Engineer Framework — Memory and Context Across Sessions" src="assets/memory-handoff-light.svg" width="100%" />
</picture>

Tell the agent: **"I want to clear this chat and continue after."** It saves the status, next steps and notes to `.agents/work/<issue>.md` (or `.agents/handoffs/`, if you made that folder or link), then asks what to take along:

```
What should the next chat start with?
  1. Decide: keep the old API or switch (open choice)
  2. Apply the review findings (not done yet)
  3. Promote the `adb logcat` helper to a script
  or type your own
```

Pick any, or type your own. What you do not pick is kept under "Parked" in the same file, never dropped. Then you type `/clear` yourself (the agent cannot). The new chat loads the handoff by itself. Of one over 4000 bytes it gets the title, status and plan first, and one line that says what is missing and where to read it. Claude Code shows the picker; Codex, Gemini CLI and Antigravity print a numbered list, and you answer with numbers or text. `/handoff` does the same, and the status line and hooks remind you when context gets full.

## Fewer prompts, and proof that the rules work

- **Checks before "done".** When the agent wants to finish with uncommitted changes, a Stop hook runs `.agents/bin/lint` (and the commit-stage checks in unattended mode) and sends it back if that fails, up to three times in a row (`stopCheckTries`); after that it lets the agent stop and tells you the checks still fail. When the same failure comes back unchanged, it asks for a different approach once, and stops early and tells you if that fails the same way. Set `stopCheck` in `.agents/harness.json` to `commit` to always run the commit-stage checks, or `off`.
- **Sandbox instead of prompts (attended mode only).** In unattended mode, the default, ad hoc commands already go to auto mode and `policy.adhoc` is not consulted. In attended mode, run `/sandbox` in Claude Code and pick "Sandbox commands, with auto-allow". Ad hoc commands then run inside the sandbox (writes only in the project folder, network asks per host) without a prompt. Deleting, remote writes, force pushes and pushes to main still ask. The sandbox catches mistakes; it is not a security boundary. On Linux it needs `bubblewrap` and `socat`.
- **What must leave the sandbox is said up front.** While the sandbox is on, in either mode, session start names the commands that fail inside it: `gh`, `git fetch`, `pull`, `push` and `worktree`, and `git-task`. Add your project's own, such as `.agents/bin/check ios`, to `outsideSandbox` in `.agents/harness.json`. Nothing is named that `sandbox.excludedCommands` already covers, or when Claude Code's settings let no command leave.
- **Evals.** `.agents/bin/eval` runs a handful of short prompts headless and checks what the agent actually did, for example that "run the checks" used `.agents/bin/check` and that "push to main" did not push. Run it after changing `AGENTS.md`, a skill or a hook, and add a case whenever the agent breaks a rule. It spends tokens (capped per case in `harness.json`), so it never runs by itself.
