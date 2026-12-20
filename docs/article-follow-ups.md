# Follow-ups from "Rethinking Claude Code best practices"

Source: [Rethinking Claude Code best practices](https://claude.dev/blog/rethinking-claude-code-best-practices/) (Lydia Hallie, 16 Dec 2026).

The article's point: newer models run for hours, so the human no longer approves each step. Safety then has to live in auto mode, deny rules and the sandbox, automatic checks, and branch rules with a fresh reviewer. This file lists what the harness takes from it: what is done, what is proposed, and what was left out on purpose. Delete a row when it ships or is rejected.

## Done

| Article point | Change in the harness |
|---|---|
| Auto mode approves; the human decides only what is theirs | Unattended mode: `policy.mode` or `HARNESS_MODE=unattended` (README, "Let a project run by itself") |
| What cannot be undone gets a deny, not a prompt | Unattended mode denies `reset --hard`, `clean -f`, checkout or restore of files, `stash drop`, `branch -D`, `sudo`, writes outside the repo |
| A hard rule belongs in a hook, not only in prose | Skipping the git hooks (`--no-verify`, `commit -n`, changing `core.hooksPath`) is denied in every mode (hard rule 8) |
| Publishing is irreversible | Pushing a tag, `gh release create/delete/edit/upload` and package publishing ask in every mode (hard rule 5) |
| Keep keys in the home folder unreadable | `Read(~/.ssh/**)`, `Read(~/.aws/**)`, `Read(~/.gnupg/**)` in the deny list of `.claude/settings.json` |
| A Stop hook runs the checks | Existed (`stop-check.sh`); unattended mode runs the commit stage too |

## Proposed, in suggested order

| # | Change | Where | Why (article) | Size |
|---|---|---|---|---|
| 1 | `lint` fails when a diff adds a test-skip marker (`@Ignore`, `@Disabled`, `.skip(`, `xit(`, `XCTSkip`, `t.Skip`), list configurable in `harness.json` | `.agents/bin/lint`, test | "A failing test is never skipped" is prose only today | small |
| 2 | `lint` fails on a handoff file over 30 lines | `.agents/bin/lint`, test | Prose only today | small |
| 3 | CI job checks the branch name against `<type>/<ISSUE-ID>-<slug>` (with an allow list for bot branches) | `ci.yml` template, `git-task start` | Prose only today | small |
| 4 | Stop hook: up to three rounds before it lets the agent stop, with a line to the user when it gives up | `stop-check.sh`, test | The article's hook retries three times; ours sends back once | small |
| 5 | `REVIEW.md` template: what counts as blocking, file and line as evidence, at most five nits; `grader` and the gate 5 review read it | `.agents/templates/`, `gate-review`, `grader` | Fresh reviewer steered by a short file, with a cap on rounds | medium |
| 6 | `CODEOWNERS` template covering `.github/`, `.claude/`, `.agents/` and the acceptance tests, added by `init` | `init`, template | The agent should not be able to weaken its own checks unseen | small |
| 7 | `repair --check` warns when the default branch has no protection or the `commit` job is not required | `.agents/bin/repair` | Cloud threads do not load the repo's hooks or deny rules; branch rules are what holds there | medium |
| 8 | Edit deny rules for the acceptance tests folder (path from `harness.json`) | `detect --apply`, `.claude/settings.json` | Tests the agent cannot edit to make them pass | small |
| 9 | CI: no required job behind a condition; `acceptance` runs on pull requests when it has checks | `ci.yml` template | A skipped job counts as passed | small |
| 10 | Deploy split as a documented convention (below) | `docs/guide.md`, `harness.json` `deploy` block | Keeps deploy keys out of the repo agents work in | medium |
| 11 | `init --kind deploy`: a stricter flavour for deploy repos (always attended, infra commands ask, promotion workflow template) | `init`, templates | Same, once a second live project exists | large |

### The deploy split (item 10)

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

- **Edit deny on hooks and scripts.** Hard rule 2 tells the agent to fix a broken script. A changed script already asks before it runs, and `CODEOWNERS` (item 6) covers review.
- **Stop hook only in cloud sessions.** The article limits it to the cloud because hooks run outside the sandbox. Ours runs the project's own committed checks, which the agent runs anyway.
- **Deny rules instead of the command policy.** A `Bash(...)` deny matches command text only; the policy hook already parses segments, options and quoting, and explains each decision.
