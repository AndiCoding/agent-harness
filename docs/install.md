# Install, upgrade and repair

The short version is in the [README](../README.md). Install modes and existing repos are in the [guide](guide.md#install-modes).

## Install

Pick a version on the [releases page](https://github.com/AndiCoding/agent-harness/releases) and read its notes. Then, in your project (replace `vX.Y.Z`):

```sh
cd path/to/your-project
npx github:AndiCoding/agent-harness#vX.Y.Z init
```

(Quote the argument if your shell treats `#` specially: `'github:AndiCoding/agent-harness#vX.Y.Z'`.) A project stays on the version it was installed with until someone runs `upgrade`; `.agents/VERSION` shows which one.

It asks for an install mode, then shows the agents as a list with Claude ticked: move with the arrow keys, press space to tick Codex, Gemini or Antigravity, enter to confirm. Without a terminal, or with any flag, it installs for Claude only; name more to skip the questions (`init claude codex`) or add them later (`agents claude,codex`). Then it sets everything up. It also writes `.github/CODEOWNERS` for the files that hold the checks and agent rules, with the owner taken from the GitHub remote (or `--owner=<login>`), and a `LICENSE` only when you ask (`--license=mit`; the default is none, so a private project does not become MIT by accident). Both are yours afterwards and never overwritten. Code owners only bite once the default branch requires their review; `init` prints the rule to set. It detects your stack (Gradle, npm, Python, Cargo, Go, SwiftPM, Xcode), adds the matching build and test checks, writes a Dependabot config, and recommends MCP servers that fit the project. Needs `git`, `jq`, `bash` and Node 18.

### Where things are saved

In a terminal, `init` then runs `.agents/bin/connect`. It asks the questions below, shows what it will do, and writes nothing before your yes. Run it again at any time to change an answer: links and write access for the old folder go, and the notes in it stay where they are.

| Question | What it does |
|---|---|
| **Board** | Obsidian, Linear or none. For GitHub, Jira or a file, edit `.agents/board.md`. |
| **Obsidian: vault** | Suggests the vaults Obsidian knows on this computer, and saves your choice in `git config harness.vault`. |
| **Obsidian: project** | Suggests the folder in `AI/Projects` with the repository's name. A folder that exists is reused and none of its notes change. When several repositories share it, each gets a subfolder. Then it links the notes folders ([notes](notes.md)). |
| **Obsidian: write access** | Lets Claude write in the project's folder, `AI/Log` and `AI/Memory` without asking, not in the rest of `AI/`. It goes in `.claude/settings.local.json`, for edits and for the Bash sandbox. Edits to files that steer agents keep asking. |
| **Linear: team and project** | Picked in your first Claude session, which has the sign-in: say "connect Linear". It lists your teams and projects, and creates a project only after your yes. A new team you make in Linear yourself. |
| **Git author** | For this repository only. Suggests your GitHub no-reply address when `gh` is signed in. Skipped when the repository has one. |

Without a terminal, give the answers as flags. A new vault folder then needs `--create`, and write access needs `--access`:

```sh
npx 'github:AndiCoding/agent-harness#vX.Y.Z' init --board=obsidian --vault="$HOME/Notes" --project=my-app --create --access --author=auto
```

`.agents/bin/doctor` lists what is still missing, each with the command that fixes it: hooks, checks for your stack, the board, the links, the git author. It changes nothing. `doctor --remote` also asks GitHub about branch protection.

Pick **committed** (the default) if you also run agents in the cloud, like Claude Code on the web: the harness travels with the repo, so cloud sessions get the same rules, hooks and scripts. With **ignore** the harness stays on your machine only, so cloud sessions run without it and you need to run the agents locally.

## Upgrade

`init` is for the first install only; in a project that already has the harness it stops and points you here. Read the notes of the version you want on the [releases page](https://github.com/AndiCoding/agent-harness/releases), then run this in the project (replace `vX.Y.Z`):

```sh
npx github:AndiCoding/agent-harness#vX.Y.Z upgrade --dry-run   # preview, changes nothing
npx github:AndiCoding/agent-harness#vX.Y.Z upgrade
```

**Latest from main, or your own fork.** The same commands without `#vX.Y.Z` fetch the newest `main`, which may change or break between runs. A fork or branch works the same way: `npx github:<you>/agent-harness#<branch> init`.

| Files | What happens |
|---|---|
| Your code, and scripts you added | Untouched |
| `AGENTS.md`, `CLAUDE.md`, agent settings, `.agents/harness.json`, `board.md`, `mcp.json`, CI workflows | Yours stay. If the harness version differs, it is saved next to yours as `<file>.new` |
| Skills, subagents and templates (`.agents/skills/`, `agents/`, `templates/`, `rules/`) | Updated if you never edited them. If you did, yours stay, and the harness version is saved as `<file>.new` when it changed since your last upgrade |
| Harness scripts, hooks and tests | **Overwritten**, including your edits. Make those changes in this repo instead |

**Or let Claude do it.** `/harness-upgrade [version]` in Claude Code runs these steps for you: it upgrades on a branch, shows what to merge from each `.new` file, runs the self-tests and commits. Then you quit and reopen Claude in the folder it names and run `/harness-upgrade` again: it checks that the new hooks are loaded and opens the PR. After you merge, a third run syncs your open branches. It starts only when you type it. A project gets the skill with its next upgrade, so do that one by hand.

By hand, after the upgrade:

1. Read the `summary` line: how many files were updated or added, and which `.new` files need merging. Merge what you want from each `.new` file and delete it. They are gitignored, so `git status` won't list them; the upgrade output does, and every new session reminds you until none are left.
2. Start a new Claude session (quit and reopen; `/clear` is not enough) so the new hooks and settings load. A session that was already running says so once.
3. Commit the upgrade to your main branch through a PR.
4. For work already in progress, run `.agents/bin/git-task sync` on each open branch to rebase it onto the new main.

Upgrading from a version that ran the harness self-tests on every push? Delete the `harness` entry under `checks` in `.agents/harness.json` to stop that.

## Change agents, repair a project

`npx github:AndiCoding/agent-harness#vX.Y.Z agents` shows which agents a project uses; add a list (`agents claude,codex`) to switch. It adds or drops each agent's files and never deletes yours. `... repair [--dry-run]` checks what can silently switch protection off (missing hook files, hooks the settings don't run, broken `.claude` links, git hooks off, invalid JSON), explains it, and fixes what is safe. It never overwrites your files (a `.new` lands beside them) or changes the version. Use the version your project has (`.agents/VERSION`). At session start a cheap check warns you in one line if something is off.

## What each agent gets

| Agent | Start | Gets |
|---|---|---|
| Claude Code | `claude` | `AGENTS.md` via `CLAUDE.md`, skills, subagents, all hooks, status line |
| Codex | `codex` | `AGENTS.md`, skills, hooks via `.codex/hooks.json` (approve once in `/hooks`) |
| Gemini CLI | `gemini` | `AGENTS.md`, skills |
| Antigravity | open the folder, or `agy` | `AGENTS.md`, skills |

Git hooks and CI back up every agent.
