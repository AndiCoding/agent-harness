---
name: gate-review
description: Close a workflow gate. Checks the gate's output file and exit criterion, asks the user for the OK, then hands off. Use whenever a gate (brief, options, cheap artifact, plan, build, verify, ship) seems done.
---
# Gate review

The full gates are for a new screen or flow, a new interface, or work that spans sessions. Everything else takes the fast lane in AGENTS.md (build, `check` and `lint`, PR, one handoff) and does not come here.

| Gate | Output | Exit criterion |
|---|---|---|
| 0 Intake | brief | user confirms the brief |
| 1 Options | 2–3 options, trade-offs, pick | user picks or marks "open, explore visually" |
| 2 Cheap artifact | UI: `design` skill (brief + mockup, ui-critic review); else interface stubs | user accepts the shape |
| 3 Plan | `.agents/work/scratch/<ISSUE>/plan.md` from `.agents/templates/plan.md`: small tasks, each with files at `path:line`, the change as a snippet, test steps, verify command, agent; the handoff lists the steps | `gate-check 3` OK + user approves scope and order |
| 4 Build | code in a worktree (`.agents/bin/git-task start <branch>`), handoff updated per task | all tasks done, `gate-check 4` OK |
| 5 Verify | evidence: command output, screenshots; code review of the diff (`/code-review` in Claude Code, else `grader` on `git diff main...`) saved to `.agents/work/scratch/<ISSUE>/code-review.md` | grader (and ui-critic for UI) find nothing blocking + user OKs the review findings |
| 6 Ship | PR (Conventional Commit title), board update proposal | merged; each correction turned into a test or check |

Steps:
1. For gates 3–5 run `.agents/bin/gate-check <gate>` first; every FAIL line is fixed before asking (see the checks skill).
2. Show the output and the evidence for the exit criterion. "Done" means proven: command output, not a claim.
3. List the files the user should review before the OK, as paths: the gate's output file (brief, plan, handoff, review) and, from gate 4 on, the changed files (`git diff --stat main...`), most important first. Ask for the OK. Do not start the next gate's expensive work before it.
4. On OK: /handoff, then suggest /clear. The next gate starts from the file, not the chat. A workstream lead restarts fresh at each gate from its plan file; workers have no Agent tool.

Scan cheap, reason expensive: `scout` (haiku) collects findings with file:line into `.agents/work/scratch/<issue>/`; `architect` or `grader` (opus) judges; the lead gets a summary.
Superpowers skills fit the gates: brainstorming (0–1), writing-plans (3), subagent-driven-development and TDD (4), verification-before-completion (5), systematic-debugging for bugs.
