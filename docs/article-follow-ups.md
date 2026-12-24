# Follow-ups from "Rethinking Claude Code best practices"

Source: [Rethinking Claude Code best practices](https://claude.dev/blog/rethinking-claude-code-best-practices/) (Lydia Hallie, 16 Dec 2026).

The article's point: newer models run for hours, so the human no longer approves each step. Safety then has to live in auto mode, deny rules and the sandbox, automatic checks, and branch rules with a fresh reviewer. This file lists what the harness takes from it: what is done, what is proposed, and what was left out on purpose. Delete a row when it ships or is rejected.

## Done

| Article point | Change in the harness |
|---|---|
| Auto mode approves; the human decides only what is theirs | Unattended mode, the default: `policy.mode` or `HARNESS_MODE` (README, "Let a project run by itself") |
| What cannot be undone gets a deny, not a prompt | Unattended mode denies `reset --hard`, `clean -f`, checkout or restore of files, `stash drop`, `branch -D`, `sudo`, writes outside the repo |
| A hard rule belongs in a hook, not only in prose | Skipping the git hooks (`--no-verify`, `commit -n`, changing `core.hooksPath`) is denied in every mode (hard rule 8) |
| Publishing is irreversible | Pushing a tag, `gh release create/delete/edit/upload` and package publishing ask in every mode (hard rule 5) |
| Keep keys in the home folder unreadable | `Read(~/.ssh/**)`, `Read(~/.aws/**)`, `Read(~/.gnupg/**)` in the deny list of `.claude/settings.json` |
| Code owners on the checks, so the agent cannot weaken them unseen | `init` writes `.github/CODEOWNERS` for `.github/`, `.agents/`, `.claude/`, `AGENTS.md`, `CLAUDE.md` and prints the branch rule to set |
| A Stop hook runs the checks and retries | `stop-check.sh` sends the agent back up to three times, then tells the user; unattended mode runs the commit stage too |
| Tests are not skipped to get green | `lint` fails on a skip marker added on the branch (`skipMarkers`; `skip-ok: <reason>` for a rightful one) |
| A fresh reviewer steered by a short file, with a cap on rounds | `init` writes `REVIEW.md`; `grader` and gate 5 read it; two rounds at most |
| No required job behind a condition | The `acceptance` stage runs on every pull request |
| Branch rules hold where hooks do not load | `repair --remote` asks GitHub whether the default branch requires a pull request and the `commit` check |

## Proposed, in suggested order

| # | Change | Where | Why (article) | Size |
|---|---|---|---|---|
| 1 | Acceptance tests written before the code, and a `verify` skill that runs the app like a user | project checks, `.agents/skills/` | Checks the agent cannot fool; worth it once a project has a real flow to drive | medium |
| 2 | Edit deny rules for the acceptance tests folder (path from `harness.json`) | `detect --apply`, `.claude/settings.json` | Tests the agent cannot edit to make them pass; follows item 1 | small |
| 3 | Deploy split as a documented convention (below) | `docs/guide.md`, `harness.json` `deploy` block | Keeps deploy keys out of the repo agents work in; with the first project that runs live | medium |

Not recommended for now: a lint check on handoff length and a CI check on branch names (little value for the noise), and `init --kind deploy`, a stricter flavour for deploy repos (wait for a second live project).

### The deploy split (item 3)

The article does not prescribe this; it only mentions a "deploy repo" in an example where shipping to staging means pushing there. The convention proposed here:

- **Project repo** owns code, tests and releases. Its CI builds, tests and publishes a versioned release. It holds no deploy secrets and cannot deploy, so it is safe to run unattended.
- **Deploy repo** owns CI/CD for everything that runs live, staging and production. A new release arrives as a pull request that bumps the version. Merging deploys to staging; production needs an approval on a protected GitHub environment. It stays attended.
- `harness.json` in the project repo names the deploy repo and its environments (`"deploy": {"repo": "...", "environments": ["staging", "production"]}`), so agents know where a release goes. From the project repo an agent may open that version pull request and nothing more.
- A project that only publishes releases (an app, a library, a CLI) needs no deploy repo.

## One-time setup on your own machine (not harness changes)

These live in `~/.claude/settings.json`, which a repo cannot set for you.

- `autoMode`: list your GitHub account and repos under `environment`, production deploys under `soft_deny`; keep `"$defaults"` in every list. `/auto-mode-setup` drafts it.
- Sandbox: `enabled` and `failIfUnavailable` true, `allowUnsandboxedCommands` false, shell tokens under `credentials.envVars`. The article sets `autoAllowBashIfSandboxed` to false so the classifier still reviews; `policy.adhoc: sandbox` relies on it being true, and in unattended mode it is no longer needed.
- Run `/doctor prompt-audit` once after a model change, and remove old "don't ask again" allow rules with `/permissions`.
- Plugins that inject shouted rules into every session work against the article's advice on lean instructions; turn off the ones a project does not use.

## Left out on purpose

- **Edit deny on hooks and scripts.** Hard rule 2 tells the agent to fix a broken script. A changed script already asks before it runs, and `CODEOWNERS` covers review.
- **Stop hook only in cloud sessions.** The article limits it to the cloud because hooks run outside the sandbox. Ours runs the project's own committed checks, which the agent runs anyway.
- **Deny rules instead of the command policy.** A `Bash(...)` deny matches command text only; the policy hook already parses segments, options and quoting, and explains each decision.
