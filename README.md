# agent-harness

**Take your AI coding from ad hoc prompting to an engineered, multi-agent harness: faster workflow, fewer tokens, better results. Deterministic scripts and guards keep agents predictable; scripts, skills, hooks and agents make it easy to extend.**

Agents start every session from zero, so you repeat yourself, they improvise shell pipelines, and decisions get lost. This puts the rules in the repo instead: one `AGENTS.md` every agent reads, verified scripts that end in a fixed `STATUS` code, hooks that block what you never want, and small gates with a handoff between them. Each job goes to the right model: Haiku for lookups and mechanical work, Sonnet for building, Opus only for architecture and review, so you don't pay top-tier prices for grep. It works with any project, new or already under way.

## Quick start

```sh
cd path/to/your-project
npx github:AndiCoding/agent-harness init
```

It asks for an install mode and the agents you use (or name them: `init claude codex`), then sets everything up. It detects your stack (Gradle, npm, Python, Cargo, Go, SwiftPM, Xcode), adds the matching build and test checks, writes a Dependabot config, and recommends MCP servers that fit the project. Needs `git`, `jq`, `bash` and Node 18.

Pick **committed** (the default) if you also run agents in the cloud, like Claude Code on the web: the harness travels with the repo, so cloud sessions get the same rules, hooks and scripts. With **ignore** the harness stays on your machine only, so cloud sessions run without it and you need to run the agents locally.

## Agents

| Agent | Start | Gets |
|---|---|---|
| Claude Code | `claude` | `AGENTS.md` via `CLAUDE.md`, skills, subagents, all hooks, status line |
| Codex | `codex` | `AGENTS.md`, skills, hooks via `.codex/hooks.json` (approve once in `/hooks`) |
| Gemini CLI | `gemini` | `AGENTS.md`, skills |
| Antigravity | open the folder, or `agy` | `AGENTS.md`, skills |

Git hooks and CI back up every agent.

## What's inside

- `AGENTS.md`: the shared rules
- `.agents/bin/`: scripts (`check`, `lint`, `git-task`, `triage`, `gate-check`, ...), `npx agent-harness help` lists them
- `.agents/hooks/` and `.agents/githooks/`: guards for agents and for git
- `.agents/agents/` and `.agents/skills/`: subagents with fixed verdicts, and skills
- `.agents/harness.json`: the one config file

Install modes, existing repos, upgrades, configuration and troubleshooting are in the [guide](docs/guide.md).

## License

MIT
