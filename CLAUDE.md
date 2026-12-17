@AGENTS.md

## Claude Code only
- Hooks live in `.agents/hooks/` and are wired in `.claude/settings.json`; they run in every worktree because they are in the repo.
- `.claude/skills` and `.claude/agents` are symlinks into `.agents/` (`.agents/setup` recreates them).
- The status line shows context use under the prompt; past 50% it says `/handoff?`.
- Personal settings go in `.claude/settings.local.json` (gitignored).
