# Board

Which board this project uses and how the board-scout reaches it. No status here: status lives on the board.

provider: none   # one of: linear | github | jira | file | obsidian | none
project: <team key, repo or project>
issue id pattern: <e.g. ABC-123>   # used in branch names <type>/<ISSUE>-slug

## Adapters (board-scout follows the one matching provider)

### linear
Filled in by `.agents/bin/connect` and the board skill ("Connect Linear"): `project:` is the Linear project, `team:` its team key. Look in that project only. Linear MCP tools (`mcp__Linear__*`). Read: list_issues (team, query), get_issue, list_comments. Writes (save_issue, save_comment) only after the user's yes.

### github
`gh api` (REST): `repos/<o>/<r>/issues?state=open&labels=…`, `repos/<o>/<r>/issues/<n>`, `.../comments`. Writes only after a yes.

### jira
Jira MCP tools. Same operations; writes only after a yes.

### file
`BOARD.md` in the repo: one `## <ID> <title>` per issue with `status:` and `criteria:` lines. Writes are edits to that file, after a yes.

### obsidian
Task notes in a local vault, `AI/Projects/<project>/Tasks/<Task name>.md`; `project:` above is the folder name in `AI/Projects`. The vault path differs per computer and never goes in this file: env `HARNESS_VAULT`, else git config `harness.vault` (`git config --global harness.vault ~/path`). No board-scout: read with `.agents/bin/board list` and `show <task>`. Status `doing` is in_progress. Read the vault's `AI/AGENTS.md` first and do only what it allows. Agents may change status and assigned on the task they work on (`board start|review|done`) and add a subtask under it (`board sub`) without asking; a new top-level task, and changing or deleting anyone else's task, needs a yes. Decisions, designs, plans, specs and handoffs are in the same project folder: `.agents/bin/board link` links them, and they are never committed. Optional line `area: <name>`: a subfolder per repository when several share the project. Issue id: the `ABC-39` at the start of the note's name, else a slug of the name (`board list` shows it).

### none
No board yet. Use `.agents/work/<issue>.md` only, and say so when asked for status.
