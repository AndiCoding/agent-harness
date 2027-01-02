# agent-harness

A set of rules, scripts and hooks you install in a repo so coding agents work the same way every time, and you stop repeating yourself.

It works with Claude Code, Codex, Gemini CLI and Antigravity, in new and existing projects.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/workflow-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset="docs/assets/workflow-light.svg" />
  <img alt="Vibe Coding vs. AI Engineer Framework — Workflow and Time to Release" src="docs/assets/workflow-light.svg" width="100%" />
</picture>

## Install

You need `git`, `jq`, `bash` and Node 18. In your project:

```sh
npx 'github:AndiCoding/agent-harness#v0.9.2' init
```

It asks which agents you use and where tasks and notes should live (an Obsidian vault, Linear or nowhere), finds your stack and adds matching checks. Your own files are never overwritten. At the end it lists what is still missing; `.agents/bin/doctor` shows that list again at any time. [More about installing](docs/install.md)

## Upgrade

Pick a version from the [releases](https://github.com/AndiCoding/agent-harness/releases), preview it, then run it:

```sh
npx 'github:AndiCoding/agent-harness#vX.Y.Z' upgrade --dry-run
npx 'github:AndiCoding/agent-harness#vX.Y.Z' upgrade
```

Your code, settings and edited skills stay as they are, but edits to the harness's own scripts and hooks are overwritten. Start a new agent session afterwards. In Claude Code, `/harness-upgrade` walks through these steps for you. [What changes and what to do after](docs/install.md#upgrade)

## How it works

- **One rulebook.** Every agent reads the same `AGENTS.md`.
- **Scripts instead of guesswork.** Tests, lint and git steps are scripts that end in a fixed `STATUS` code, so the agent knows what to do next.
- **Small steps for big work.** Brief, options, mockup, plan, build: each step can prove you wrong cheaply. Small changes skip straight to build, checks and a PR. [Workflow](docs/workflow.md)
- **You decide what matters.** By default the agent works on its own, but the brief, the choice of approach, the design, the plan and the merge wait for you. One setting, `lane.approvals`, makes that fewer stops. Risky commands ask or are refused. It is not a sandbox. [Unattended mode](docs/unattended.md)
- **Clear the chat, keep your place.** Say "I want to clear this chat and continue after", and the next chat picks up from a saved handoff.
- **The right model for the job.** Haiku looks things up, Sonnet builds, Opus reviews. [Saving tokens](docs/tokens.md)

Everything lives in `.agents/`, with one config file: `.agents/harness.json`. Run `.agents/bin/help` to see the commands.

## Read more

- [Guide](docs/guide.md): install modes, configuration, MCP servers, troubleshooting, uninstall
- [Obsidian and synced notes](docs/notes.md): tasks, decisions and handoffs outside git
- [Public repositories](docs/public-repositories.md): extra commit checks
- [Changelog](CHANGELOG.md) · [Contributing](CONTRIBUTING.md)

MIT licensed.
