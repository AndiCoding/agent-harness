---
name: board
description: Look up or update work items on the project's board (issue tracker) through the board-scout subagent. Use for "what's next", issue status, related issues, after opening a PR (pr-impact), and to propose status changes or comments.
---
# Board

The board is the long-term record. Which board and how to reach it: `.agents/board.md`.
Board status never goes in AGENTS.md.

Always go through the `board-scout` agent (haiku); never call board tools from the lead.

| Need | Ask board-scout for |
|---|---|
| Starting a task | `related(<what you work on>)` — refreshes `.agents/work/board.md` if older than 24 h |
| One issue | `get(<id>)` |
| PR opened | `pr-impact` |
| Change status / comment | `propose(<update>)` |

Writes: show the scout's draft to the user. Only after a yes, write it (the board's write tools are on `permissions.ask`).

Briefs, decisions and acceptance criteria live on the issue; long agent detail goes in a collapsed "Agent notes" section there.
