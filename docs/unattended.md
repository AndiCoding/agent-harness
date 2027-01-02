# Unattended mode

What the agent may do without asking, and how to set up auto mode.

## Let a project run by itself

For sessions nobody watches, a prompt is a stall: the work waits until you come back. Unattended mode keeps the prompts that are yours to answer and removes the rest. It is the default.

Run Claude Code in auto mode with it, so its classifier judges the commands the harness no longer asks about. With auto mode off, Claude Code prompts for those itself, so nothing runs unchecked. To have every flagged command ask you again, set `"policy": { "mode": "attended" }` in `.agents/harness.json`, or start one session with `HARNESS_MODE=attended claude`.

| | Attended | Unattended (default) |
|---|---|---|
| Merge, push to main, force push, `gh api` writes, `eval`, installs outside the repo | asks | asks |
| Infra and deploy commands (`policy.warn`) | one-line warning | asks |
| `reset --hard`, `clean -f`, checkout or restore of files, `stash drop`, `branch -D`, `sudo`, deleting or writing outside the repo | asks | denied with a reason, so the agent takes another route |
| Ad hoc commands, env assignments, uncommitted scripts, `stash pop` | asks | left to Claude Code (auto mode) |
| `git-task pr`, `git-task finish`, `detect --apply` | asks | runs |
| `work-gc --apply` (deleted handoffs cannot be brought back) | asks | asks |
| Gates 4 and 5 (build, verify) | wait for your OK | pass on `gate-check`, the reviews the risk takes and green checks; evidence goes in the PR |
| Stop hook | `stopCheck` as set | commit-stage checks too |

The option pick, the approvals in `lane.approvals` (brief, design and plan by default) and the merge still wait for you in both modes. `policy.unattendedAsk` lists the scripts that keep asking. Hooks only run where the repo's `.claude/settings.json` is loaded; a cloud thread that does not load it is held by CI and branch rules alone, so protect `main` and require the `commit` job before you leave projects alone. `.agents/bin/repair --remote --dry-run` asks GitHub and lists what is missing.

### Once per machine: tell auto mode what you trust

Auto mode decides from rules in your own `~/.claude/settings.json`. A repo cannot set them, so everyone who works on the project does this once on each machine, whatever harness version the project has. Without it auto mode still works, on its built-in rules alone: it then blocks things you would allow, such as a push to a second repository of yours.

1. In Claude Code, run `/auto-mode-setup`. It drafts the `autoMode` block.
2. Read the draft before you accept it; it applies to every repo on the machine. Keep `"$defaults"` in each list, or your entries replace the built-in rules.
3. Check that your GitHub account or organization is under `environment`, and that production deploys are under `soft_deny`:
   ```json
   {
     "autoMode": {
       "environment": ["$defaults", "Source control: the <your-account> account on GitHub and every repo under it"],
       "soft_deny": ["$defaults", "Deploying to production needs an explicit request"]
     }
   }
   ```
4. In a terminal, run `claude auto-mode critique` to find rules that are vague or repeat each other (`claude auto-mode defaults` shows the built-in ones).
5. Run `/permissions` and remove old "don't ask again" allow rules. A rule like `Bash(git push *)` also lets `git push --force` through without auto mode seeing it.

Source: [Rethinking Claude Code best practices](https://claude.dev/blog/rethinking-claude-code-best-practices/).
