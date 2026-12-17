---
name: intake-qa
description: Gate 0. Turn a new request into a one-page brief by asking one question at a time. Use when a task starts and the problem, users, constraints or non-goals are unclear.
---
# Intake Q&A (gate 0)

1. Read the board issue (board skill: `get`) and the handoff file if one exists.
2. Ask one question at a time, multiple choice where possible, recommended option first. Stop when the brief has no open blocker.
3. Write the brief (at most one page) to the board issue (after a yes) or `.agents/work/<issue>.md`:
   problem · users · constraints · non-goals · acceptance criteria · open questions.
4. Gate: the user confirms the brief. Then /handoff and suggest /clear.

Fast lane (skip gates 1–2): one file or a small reversible change, no UI or interface change. Say that you take the fast lane and why.
