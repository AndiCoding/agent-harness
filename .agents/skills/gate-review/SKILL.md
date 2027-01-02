---
name: gate-review
description: Close a workflow gate. Checks the gate's output file and exit criterion, asks the user for the OK, then hands off. Use whenever a gate (brief, options, cheap artifact, plan, build, verify, ship) seems done.
---
# Gate review

The full gates are for a new screen or flow, a new interface, or work that spans sessions. Everything else takes the fast lane in AGENTS.md (`.agents/bin/lane fast "<why>"`, build, `check` and `lint`, PR, one handoff) and does not come here.

The lock: in the full lane a hook refuses code edits until the user has approved each step in `lane.approvals` (`.agents/harness.json`; by default the brief, the design and the plan), in that order, by typing `approve brief`, `approve design` or `approve plan` on a line of its own at the end of their message (`approve brief and design` and `approve all` work too). Each is recorded only when its `gate-check` passes, and ends when what was approved changes (ticks, links and task details may). `.agents/bin/lane` lists what is missing: ask only for those. A step that is not in the setting is still done and passes on its `gate-check`, without a stop; the next approval is refused while that check fails. List its file under `REVIEW:` at the next approval.

| Gate | Output | Exit criterion (an approval only when `lane` lists it) |
|---|---|---|
| 0 Intake | `docs/design/<ISSUE>/brief.md` (`intake-qa` skill) | `gate-check 0` OK + user types `approve brief` |
| 1 Options | 2–3 options, trade-offs, pick | user picks or marks "open, explore visually" |
| 2 Cheap artifact | UI: `design` skill (brief + mockup, ui-critic review); else interface stubs under `## Shape` in the brief | `gate-check 2` OK + user types `approve design` |
| 3 Plan | `docs/design/<ISSUE>/plan.md` from `.agents/templates/plan.md` (see "Milestones" below): small tasks, each with files at `path:line`, the change as a snippet, test steps, verify command, agent; the handoff lists the steps | `gate-check 3` OK + user types `approve plan` (scope and order) |
| 4 Build | one milestone at a time (see "Build a milestone" below): code in a worktree (`.agents/bin/git-task start <branch>`), handoff updated per task | all tasks done, `gate-check 4` OK |
| 5 Verify | evidence: command output, screenshots; the reviews the risk takes (see "Review by risk" below) | `gate-check 5` OK: each review passed and covers the code as it is now + user OKs the review findings |
| 6 Ship | PR (Conventional Commit title), board update proposal (obsidian: `board review`) | merged; each correction turned into a test or check |

`<ISSUE>` and `<issue>` mean the issue or task id (obsidian ids can be a slug).

## Milestones (gate 3)
- A milestone is something the user can try, thin but whole: "see the list" before "search the list", never "the database layer". Its `Try:` line says how. Put the riskiest or least certain one first.
- Each milestone becomes one pull request. A plan that fits one pull request has one milestone.
- A task is one commit that one agent can finish and check alone. It lists every file it changes, tests too, and `after:` the tasks it needs (`none` when it needs none).
- Split so that tasks can run side by side: first the shared piece (the type, the interface, the empty screen), then tasks that each own their files, last a task that joins them. Do not invent a dependency, and do not hide one: `.agents/bin/plan check` (part of `gate-check 3`) fails when two tasks that may run together change the same file.
- **On the board.** With an Obsidian board the plan is in the vault already: nothing more to do. On Linear, GitHub or Jira, propose in one list an issue per milestone under the task's issue, and one per task under that; create them after one yes, and put each id in the plan's heading (`## M1. See the list (ABC-5)`), before you ask for `approve plan`.

## Build a milestone (gate 4)
1. `.agents/bin/git-task start <type>/<ISSUE>-m1-<slug>` from main, then `.agents/bin/lane full <ISSUE>` there. Work in that worktree. The approvals hold for every milestone of the plan.
2. `.agents/bin/plan next` says what can start:
   - `ONE <task>`: build it here, yourself or with one `coder`, then `.agents/bin/plan done <task>`, and commit.
   - `PARALLEL <tasks>`: `.agents/bin/git-task split <tasks>` gives each task a branch and a worktree. Start one `coder` per task in a single message. The brief (skill `brief-agent`, also for the model) has the worktree's absolute path (every command and file is there), the task's text from the plan, the files it owns and the ones it may only read, and the verify command. Do not build in the milestone's worktree meanwhile.
   - `WAIT <tasks>`: those are still being built.
3. When a coder reports DONE: `.agents/bin/git-task join <task>`. It merges the branch, marks the task done, saves the coder's reports to `.agents/work/scratch/t<task>/` and removes the worktree. A split that turns out not to be needed: `git-task unsplit <task>`. Then `plan next` again.
4. After the last join run the full checks once in the milestone's worktree: tasks that pass alone can still clash. Then gate 5, and the pull request for this milestone.
5. The next milestone starts from main after the merge. What this one taught you goes into the plan first. When `lane.approvals` has `plan`, changed scope, milestones or tasks lock the code until the user approves the plan again; without it nothing locks, so run `gate-check 3` and tell the user what changed.

Parallel agents cost more tokens and only save waiting, so `plan next` keeps a milestone with fewer than 3 tasks with one agent (`plan.parallelFrom` and `plan.maxParallel` in `.agents/harness.json`).

## Review by risk (gate 5, and any fast-lane change that touches something sensitive)
1. Commit, then run `.agents/bin/review`. It names the risk, the files behind it and the reviews that are missing or old. Low needs the checks only. Every reviewer follows `REVIEW.md`: what blocks, evidence per finding, two rounds at most.
2. Normal: `grader` writes `review.md` in the folder named there. With UI also `ui-critic`.
3. High: also a code review of the whole diff (`/code-review` in Claude Code, else a second `grader` that is told only to look for bugs), saved as `code-review.md`: first line `VERDICT: PASS`, `FIX` or `BLOCK`, second line the output of `.agents/bin/review id` from before the review, then the findings. `git-task pr` puts the files the user should read in the pull request.
4. A review covers the code it read. Fix the blocking findings together in one go, then ask for the second round on what changed since. Leave small remarks for a follow-up: each edit makes the review old. A rebase or a note does not.
5. Two rounds at most. Still something open, or no reviewer to be had: show the user what is open and ask them to type `approve review`. It covers this version only, and only the user can say it.
The names of files decide the risk, so a sensitive change in a plainly named file is yours to notice: do the high review, and propose the path for `review.high` in `.agents/harness.json`.

## Steps
1. For gates 0 and 2–5 run `.agents/bin/gate-check <gate>` first; every FAIL line is fixed before asking (see the checks skill).
2. Show the output and the evidence for the exit criterion. "Done" means proven: command output, not a claim.
3. List the files the user should review before the OK, as paths: the gate's output file (brief, plan, handoff, review) and, from gate 4 on, the changed files (`git diff --stat main...`), most important first. Start the message with the layout in `.agents/templates/stop.md` (`NEEDS YOU:` the OK for this gate, `REVIEW:` those paths, `RESULT:` one line), then ask for the OK. Do not start the next gate's expensive work before it.
4. On OK: /handoff, then suggest /clear. The next gate starts from the file, not the chat. A workstream lead restarts fresh at each gate from its plan file; workers have no Agent tool.

Unattended (the default; `policy.mode` in `.agents/harness.json` or `HARNESS_MODE`; the session start says so when it applies): nobody is there to give the OK, and waiting stalls the work. The approvals that `lane` lists, the option pick and the merge still wait for the user, because they depend on what the user wants. Gates 4 and 5 pass without asking when `gate-check <gate>` is OK and, at gate 5, the reviews find nothing blocking. Put the evidence and the files to review in the PR body instead of the chat, and carry on. Anything blocking, or a choice that changes scope, stops and asks as usual.

Scan cheap, reason expensive: `scout` (haiku) collects findings with file:line into `.agents/work/scratch/<issue>/`; `architect` or `grader` (opus) judges; the lead gets a summary.
Superpowers skills fit the gates: brainstorming (0–1), writing-plans (3), subagent-driven-development and TDD (4), verification-before-completion (5), systematic-debugging for bugs.
