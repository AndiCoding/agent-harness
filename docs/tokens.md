# Saving tokens

How to keep what loads into each chat small.

A new chat is not empty: Claude Code's own prompt, your MCP servers, plugins, skills and instruction files load before your first word, and every later message pays for them again. Four tools keep that small.

1. **See what loads.** `.agents/bin/context-audit` lists what a session loads from disk, biggest first (instruction files, auto memory, skill descriptions per plugin, MCP servers), and suggests what to turn off for this project. It only reads. It cannot see tool definitions or claude.ai connectors, so confirm with `/context` in a new session.
2. **Turn off what this project does not use.** Plugins in `/plugin`, MCP servers and connectors in `/mcp`. A calendar or marketing plugin costs tokens in a code project on every message.
3. **Keep chats short.** The status line shows how many tokens are in the context. At 150K use `/compact <what to keep>` to continue the same task; at 250K, or when the task changes, say "I want to clear this chat" and then `/clear` ([how that works](workflow.md#clear-the-chat-without-losing-your-place)). One chat per task. The two points are token counts, not a % of the window, because answers get worse as a chat grows on any window size. Set your own in `.agents/harness.json` (0 turns a warning off):
   ```json
   "context": { "compactAt": 150000, "clearAt": 250000 }
   ```
4. **Measure.** `.agents/bin/cost [branch]` shows the estimated cost and API time of each session and sums them per branch, so you can compare before and after a change.

The harness itself stays small on purpose: `AGENTS.md` is about 1,300 tokens, skills load only when used, and lookups go to cheaper models. It also turns Claude Code's auto memory off for the project (`autoMemoryEnabled` in `.claude/settings.json`): the handoff file and `AGENTS.md` already carry what should last, and a second self-written memory would load into every chat too.
