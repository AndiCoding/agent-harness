---
name: handoff
description: Save the current task's status, plan and memories to .agents/work/<issue>.md and show them in chat, then suggest /clear. Use when starting a new task, after a gate passes, before stopping, or when context passes ~50%. Also closes a task after its PR merges.
---
# Handoff

The handoff file is the only thing a fresh session needs to resume. Keep it at most 30 lines; overwrite, never append.

## Write
1. Find the issue id: branch `<type>/<ISSUE>-slug`, else `.agents/work/current`, else ask.
2. Overwrite `.agents/work/<issue>.md` from `.agents/templates/handoff.md` (same headings, same order).
3. Move conclusions out of `.agents/work/scratch/<issue>/` into this file or the plan. Delete scratch files that only held findings.
4. Run `.agents/bin/repeats`. On CANDIDATES, add one line under Memories: "script candidate: <command>", and suggest it to the user.
5. Print the file in chat so the user sees what carries over.
6. Lasting facts (conventions, preferences) go to AGENTS.md or memory, not here.
7. Suggest `/clear` in one line, with the context % if the status line shows it. Continuing the same task and only short on room? Suggest `/compact <what to keep>` instead. After clearing, the session-context hook loads this file.

## Close (after the PR merges)
1. Draft a closing board comment: decisions, gotchas, follow-ups. Show it; post via the board skill only after a yes.
2. Then delete `.agents/work/<issue>.md` and `.agents/work/scratch/<issue>/`, or run `.agents/bin/work-gc`.
