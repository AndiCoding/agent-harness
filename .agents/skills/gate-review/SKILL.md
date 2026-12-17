---
name: gate-review
description: Close a workflow gate. Checks the gate's output file and exit criterion, asks the user for the OK, then hands off. Use whenever a gate (brief, options, cheap artifact, plan, build, verify, ship) seems done.
---
# Gate review

| Gate | Output | Exit criterion |
|---|---|---|
| 0 Intake | brief | user confirms the brief |
| 1 Options | 2–3 options, trade-offs, pick | user picks or marks "open, explore visually" |
| 2 Cheap artifact | ASCII/markdown wireframe or interface stubs (HTML mock only if needed) | user accepts the shape |
| 3 Plan | small tasks, each with files, verify command, agent/model | user approves scope and order |
| 4 Build | code in a worktree, handoff updated per task | all tasks done, `.agents/bin/check` passes |
| 5 Verify | evidence: command output, screenshots | grader (and ui-critic for UI) find nothing blocking |
| 6 Ship | PR (Conventional Commit title), board update proposal | merged; each correction turned into a test or check |

Steps:
1. For gates 3–5 run `.agents/bin/gate-check <gate>` first; every FAIL line is fixed before asking (see the checks skill).
2. Show the output and the evidence for the exit criterion. "Done" means proven: command output, not a claim.
3. Ask for the OK. Do not start the next gate's expensive work before it.
4. On OK: /handoff, then suggest /clear. The next gate starts from the file, not the chat.
