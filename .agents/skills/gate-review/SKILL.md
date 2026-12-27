---
name: gate-review
description: Close a workflow gate. Checks the gate's output file and exit criterion, asks the user for the OK, then hands off. Use whenever a gate (brief, options, cheap artifact, plan, build, verify, ship) seems done.
---
# Gate review

The full gates are for a new screen or flow, a new interface, or work that spans sessions. Everything else takes the fast lane in AGENTS.md (`.agents/bin/lane fast "<why>"`, build, `check` and `lint`, PR, one handoff) and does not come here.

The lock: in the full lane a hook refuses code edits until the user has approved the brief, the design and the plan, in that order, by typing `approve brief`, `approve design` or `approve plan` on a line of its own at the end of their message (`approve brief and design` and `approve all` work too). Each is recorded only when its `gate-check` passes, and ends when what was approved changes (ticks, links and task details may). `.agents/bin/lane` shows what is missing.

| Gate | Output | Exit criterion |
|---|---|---|
| 0 Intake | `docs/design/<ISSUE>/brief.md` (`intake-qa` skill) | `gate-check 0` OK + user types `approve brief` |
| 1 Options | 2–3 options, trade-offs, pick | user picks or marks "open, explore visually" |
| 2 Cheap artifact | UI: `design` skill (brief + mockup, ui-critic review); else interface stubs under `## Shape` in the brief | `gate-check 2` OK + user types `approve design` |
| 3 Plan | `.agents/work/scratch/<ISSUE>/plan.md` from `.agents/templates/plan.md`: small tasks, each with files at `path:line`, the change as a snippet, test steps, verify command, agent; the handoff lists the steps | `gate-check 3` OK + user types `approve plan` (scope and order) |
| 4 Build | code in a worktree (`.agents/bin/git-task start <branch>`), handoff updated per task | all tasks done, `gate-check 4` OK |
| 5 Verify | evidence: command output, screenshots; code review of the diff (`/code-review` in Claude Code, else `grader` on `git diff main...`) saved to `.agents/work/scratch/<ISSUE>/code-review.md`; the reviewer follows `REVIEW.md` (what blocks, evidence per finding, two rounds at most) | grader (and ui-critic for UI) find nothing blocking + user OKs the review findings |
| 6 Ship | PR (Conventional Commit title), board update proposal (obsidian: `board review`) | merged; each correction turned into a test or check |

`<ISSUE>` and `<issue>` mean the issue or task id (obsidian ids can be a slug).

Steps:
1. For gates 0 and 2–5 run `.agents/bin/gate-check <gate>` first; every FAIL line is fixed before asking (see the checks skill).
2. Show the output and the evidence for the exit criterion. "Done" means proven: command output, not a claim.
3. List the files the user should review before the OK, as paths: the gate's output file (brief, plan, handoff, review) and, from gate 4 on, the changed files (`git diff --stat main...`), most important first. Start the message with the layout in `.agents/templates/stop.md` (`NEEDS YOU:` the OK for this gate, `REVIEW:` those paths, `RESULT:` one line), then ask for the OK. Do not start the next gate's expensive work before it.
4. On OK: /handoff, then suggest /clear. The next gate starts from the file, not the chat. A workstream lead restarts fresh at each gate from its plan file; workers have no Agent tool.

Unattended (the default; `policy.mode` in `.agents/harness.json` or `HARNESS_MODE`; the session start says so when it applies): nobody is there to give the OK, and waiting stalls the work. Gates 0–3 and the merge still wait for the user, because they depend on what the user wants. Gates 4 and 5 pass without asking when `gate-check <gate>` is OK and, at gate 5, grader and the code review find nothing blocking. Put the evidence and the files to review in the PR body instead of the chat, and carry on. Anything blocking, or a choice that changes scope, stops and asks as usual.

Scan cheap, reason expensive: `scout` (haiku) collects findings with file:line into `.agents/work/scratch/<issue>/`; `architect` or `grader` (opus) judges; the lead gets a summary.
Superpowers skills fit the gates: brainstorming (0–1), writing-plans (3), subagent-driven-development and TDD (4), verification-before-completion (5), systematic-debugging for bugs.
