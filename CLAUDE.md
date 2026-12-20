@AGENTS.md

## Claude Code only
- Hooks live in `.agents/hooks/` and are wired in `.claude/settings.json`; they run in every worktree because they are in the repo.
- `.claude/skills` and `.claude/agents` are symlinks into `.agents/` (`.agents/setup` recreates them).
- The status line shows context use under the prompt; past 150K tokens it says `/compact?`, past 250K `/handoff → /clear` (`context` in harness.json). A hook also reminds once at each of those points.
- Personal settings go in `.claude/settings.local.json` (gitignored).
