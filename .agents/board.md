# Board

Which board this project uses and how the board-scout reaches it. No status here: status lives on the board.

provider: none   # one of: linear | github | jira | file | none
project: <team key, repo or project>
issue id pattern: <e.g. ABC-123>   # used in branch names <type>/<ISSUE>-slug

## Adapters (board-scout follows the one matching provider)

### linear
Linear MCP tools (`mcp__Linear__*`). Read: list_issues (team, query), get_issue, list_comments. Writes (save_issue, save_comment) only after the user's yes.

### github
`gh api` (REST): `repos/<o>/<r>/issues?state=open&labels=…`, `repos/<o>/<r>/issues/<n>`, `.../comments`. Writes only after a yes.

### jira
Jira MCP tools. Same operations; writes only after a yes.

### file
`BOARD.md` in the repo: one `## <ID> <title>` per issue with `status:` and `criteria:` lines. Writes are edits to that file, after a yes.

### none
No board yet. Use `.agents/work/<issue>.md` only, and say so when asked for status.
