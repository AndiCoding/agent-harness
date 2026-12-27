---
name: intake-qa
description: Gate 0. Turn a new request into a one-page brief by asking one question at a time. Use when a task starts and the problem, users, constraints or non-goals are unclear.
---
# Intake Q&A (gate 0)

1. Read the board issue (board skill: `get`; obsidian: `board show`) and the handoff file if one exists.
2. Ask one question at a time, multiple choice where possible, recommended option first. Stop when the brief has no open blocker.
3. Write the brief (at most one page) to the board issue (after a yes) or the handoff file (`.agents/handoffs/<issue>.md`, or `.agents/work/<issue>.md` where that folder does not exist; issue or task id; on an obsidian task note, criteria go under `## Done when`):
   problem · users · constraints · non-goals · acceptance criteria · open questions.
4. Gate: the user confirms the brief. Then /handoff and suggest /clear.

Fast lane (no gates): a change with no new screen, flow or public interface that fits one session. Skip this skill unless the request itself is unclear; say that you take the fast lane and why.
