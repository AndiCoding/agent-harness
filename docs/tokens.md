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

## A stronger lead for large plans

You can let Fable lead and the agents build: start the session with `claude --model fable`. Fable plans, writes the briefs and reads what comes back; `coder` does the work on Sonnet, or on Opus at medium effort for hard tasks. It is a choice per session, never the default.

- **Use it** for a plan with several independent, sizeable tasks, for long unattended work, or when you want to spend less of your Fable usage.
- **Skip it** for work that fits one session. Every agent reads the project again, and the lead pays for a plan, a handoff and a merge. In [one public test](https://flaviocopes.com/fable-orchestrator/) of a 33-file feature (one run each), Fable alone cost $10.73 and took 19 minutes; Fable with five Opus agents cost $20.70 and took 55. Fable's own share fell from $10.73 to $4.19.
- **Check the bill.** On some plans Fable uses usage credits; the `/model` picker says so. Compare branches with `.agents/bin/cost`.

The `brief-agent` skill follows Anthropic's guides for [Opus 5](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5) and [Opus 5.5](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5-5): the whole task up front, a clear scope, no "double-check" lines, few agents.
