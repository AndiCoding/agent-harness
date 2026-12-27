---
name: handoff
description: Save the current task's status, plan and memories to .agents/handoffs/<issue>.md, ask what to take into the next chat, then say it is safe to /clear. Invoke it yourself when the user says they want to clear, reset, start fresh, wrap up or continue in a new chat, and when starting a new task, after a gate passes, before stopping, or when context passes ~150K tokens. Also closes a task after its PR merges.
---
# Handoff

The handoff file is the only thing a fresh session needs to resume. Keep it at most 30 lines; overwrite, never append.

## Write
Order: save first, ask second, so nothing is lost if the user clears early.
1. Find the issue or task id: `.agents/work/current`, else branch `<type>/<ISSUE>-slug`, else ask. In a linked worktree whose `.agents/work` is a link (`current` is shared then) the branch goes first. Provider obsidian: a branch may carry no id, so check `current` against the task you started (`board start` writes it). `<issue>` below is that id.
2. Overwrite `.agents/handoffs/<issue>.md` from `.agents/templates/handoff.md` (same headings, same order). Only where `.agents/handoffs` does not exist at all, use `.agents/work/<issue>.md`. A link that leads nowhere: tell the user, make no folder in its place and do not save elsewhere. Fill in the `branch:` line with the task's branch (`git branch --show-current`): `work-gc` only removes a handoff whose recorded branch is gone.
2b. Under `## Dead ends`, one line per approach that was tried and failed: what, and why it failed (the error or `file:line`). Take them from this chat, the coder reports (`DEAD ENDS:`) and the old file: overwriting must not drop one that still applies. Remove a line only when it no longer applies. Leave the section out when there are none.
3. Move conclusions out of `.agents/work/scratch/<issue>/` into this file or the plan. Delete scratch files that only held findings.
4. Run `.agents/bin/repeats` and list `.agents/bin/playground/`. On CANDIDATES or drafts, add one line under Memories: "script candidate: <kind>", and offer it in the picker (step 7).
4b. If `.agents/work/harness-events.log` has lines, add a `## Harness gaps` section at the end (max 4 lines): what was blocked or could not be followed (hook, tool, numbers) and a suggested fix each. Omit it when there are no events. Count it in the 30 lines.
5. Start the message with the layout in `.agents/templates/stop.md` (`NEEDS YOU:`, `REVIEW:`, `RESULT:`). Under it, print the file in chat so the user sees what carries over, then list what to review before clearing as paths: the handoff file, the plan file if any, and files changed since the last handoff (`git status --short`).
6. Lasting facts go to AGENTS.md or memory, not here. Feedback on how agents work goes to the harness repo (a change proposal), not local memory; if it cannot change now, list it under Harness gaps.
7. Say the context % if the status line shows it. Continuing the same task and only short on room? Suggest `/compact <what to keep>` instead. Otherwise carry-over picker. Candidates include script promotions: `.agents/bin/repeats` output and unpromoted drafts in `.agents/bin/playground/`; picking one means verify, move to `.agents/bin/`, add a test, run selftest. Ask only if at least 2 items are worth a decision (open choices, unapplied findings, harness gaps, optional follow-ups), ask ONE AskUserQuestion with multiSelect true and 2-4 short options, most important first. Do not add "Other"; the tool does. Clients without AskUserQuestion: print a numbered list and accept numbers or free text. With fewer than 2 items, skip it.
8. Put the picks (and free text) at the top of the Plan; unticked ones go on one "Parked:" line, never dropped. Re-print the file.
9. If background agents or unpushed/uncommitted work would be affected, say so. End with one line: the file path and that it is safe to run /clear (you cannot run it). After clearing, the session-context hook loads this file.

## Close (after the PR merges)
1. Draft a closing board comment: decisions, gotchas, follow-ups. Show it; post via the board skill only after a yes. Provider obsidian: no draft; do the board skill's Close steps (Obsidian).
2. Then delete this task's `.agents/handoffs/<issue>.md` and `.agents/work/scratch/<issue>/`. Where `.agents/handoffs` is a link to shared notes, ask the user before deleting anything there: it is not in Git and syncs to other devices. For other leftovers run `.agents/bin/work-gc` (dry run), read the list, and only then `--apply` (it always asks; deleted files cannot be brought back). Where `.agents/work` is a link to a shared folder, do not run it and delete only this task's own files.
