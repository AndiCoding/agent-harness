# Notes and tasks outside the repo

Keep handoffs, decisions, designs and tasks in Obsidian or other synced notes.

## Tasks in an Obsidian vault

`.agents/bin/connect` sets this up for you ([where things are saved](install.md#where-things-are-saved)). By hand:

Besides Linear, GitHub, Jira and a `BOARD.md` file, the board can be task notes in an Obsidian vault on the same computer. Set the project in `.agents/board.md` (after an upgrade, copy the adapter section from `board.md.new`):

```
provider: obsidian
project: <folder name in AI/Projects>
```

Each computer sets its own vault path, which is never committed: `git config --global harness.vault ~/path/to/vault` (or `HARNESS_VAULT`). Agents then use `.agents/bin/board` instead of the board-scout. They may change `status` and `assigned` on the task they work on, and add a subtask under it (`board sub`), without asking; a new top-level task, and changing or deleting anyone else's task, needs your yes. Moving over from Linear? Ask the agent to move the board: only issues in progress or in review are migrated, after one yes. See the [guide](guide.md#obsidian-board).

Decisions, designs, plans, specs and handoffs live in the same project folder, not in git. `.agents/bin/board link` links the usual paths to it:

| In the project | In `AI/Projects/<project>/` |
|---|---|
| `docs/design`, `docs/decisions`, `docs/spec` | `Design`, `Decisions`, `Spec` |
| `docs/superpowers/plans`, `docs/superpowers/specs` | `Plans`, `Spec` |
| `.agents/handoffs` | `Handoffs` |

- **What is in the vault is never overwritten.** A project folder that exists is reused, also after you removed the harness and installed it again or tried another board. A new one is only made with `board link --create`.
- **Files already in the project are left where they are.** `board link` names them (`KEPT`); move them yourself or let the agent do it after your yes. Removing them from git does not remove them from its history.
- **Branches that still have these folders in git replace the links** when you check them out or merge them. Remove the folders on main first; session start names the links that are gone, and `board link` makes them again. An ignored folder with real files in it can be overwritten by such a merge, so keep notes only in the vault.
- **The commit hook refuses files in those folders** (`notesOutsideGit` in `harness.json`).
- **Several repositories in one project?** Add `area: <name>` to each `board.md`, and each gets its own subfolder, such as `Design/app`.
- **Every session starts with the vault's `AI/AGENTS.md`**, and with the paths of the project's CONTEXT and STATUS notes and the titles in `AI/Memory`. Skills, subagents and hooks come from the harness, not from the vault.

## Handoffs in Obsidian or other synced notes

Handoffs can live in your notes while logs, plans and session state stay in the project. Once per project, in the main checkout:

```bash
mkdir -p "<vault>/<project>/handoffs"
ln -s "<vault>/<project>/handoffs" .agents/handoffs
mv .agents/work/ABC-12.md .agents/handoffs/   # each open handoff; leave board.md and the rest
.agents/setup --allow-notes-edits             # optional: no question before each edit there
```

- **Give every project its own folder.** A handoff is named after its issue only (`no-issue.md` without one), so two projects in one folder can overwrite each other.
- New worktrees get the same link. The link is gitignored, so it is never committed, and a cloud session or another computer does not have it: handoffs there go to `.agents/work/`.
- `work-gc` never cleans the folder. The handoff skill asks before it deletes a handoff there when a task is closed.
- If the link leads nowhere, for example before the notes have synced, the harness says so and saves nothing elsewhere.

## Edits in a linked folder

If `.agents/work`, `.agents/handoffs`, `docs` or a folder in `docs/` is a link to a folder outside the project, Claude Code asks before every edit there. Setup then prints permission rules for exactly those folders, and writes nothing. To switch them on, run this yourself (an agent that tries is stopped for your OK):

```bash
.agents/setup --allow-notes-edits
```

It adds to `.claude/settings.local.json`, keeping what is there: `permissions.allow` rules for Markdown files in each real folder and its link, and `permissions.ask` rules so files that steer agents still ask. Those are `AGENTS.md`, `CLAUDE.md`, `CLAUDE.local.md`, `GEMINI.md`, `REVIEW.md`, `SKILL.md`, and anything in a `skills`, `agents`, `rules`, `commands`, `.claude`, `.agents`, `.codex` or `.gemini` folder. Files other than Markdown ask as before. The rules load in a new Claude session. To undo, delete the `Edit(...)` lines for those folders from `.claude/settings.local.json`.

A link gets no rule, with the reason printed, when its folder is too wide (`/`, your home folder, a folder holding the project), is a folder of agent files, is missing, or has characters that mean something in a rule.
