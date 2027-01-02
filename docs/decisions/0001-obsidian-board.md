# 0001. Obsidian vault as a board

- Status: accepted
- Date: 2026-12-27

## Context
Some projects keep their tasks as notes in an Obsidian vault on the same computer. The other providers are remote trackers that the `board-scout` agent reads, with a 24-hour cache, and every write waits for the user's yes. Local files need neither an agent nor a cache, but the vault is private and a project's repository may be public.

## Decision
The provider `obsidian` is handled by a local script, `.agents/bin/board`, not by an agent. It is the boundary to the vault: a task note goes in, a `STATUS` code comes out.

- A script, not an agent: reading and updating frontmatter needs no judgment, costs no tokens and is testable.
- The vault path is per computer, in `git config harness.vault` or `HARNESS_VAULT` (wins), not in a file: it is personal and would otherwise end up in the repository.
- Agents change `status` and `assigned` on the task they work on without asking: it is local, small and easy to undo. So is adding a subtask under that task (`board sub`, 2027-01-02): a problem found mid-task is recorded instead of lost or worked on unasked. A new top-level task, and changing or deleting anyone else's task, needs a yes.
- With `publicRepo.enabled`, commits, branch names and pull request text written through `git-task` or the agent's `gh` commands are checked for vault paths, vault links and text copied from the project's notes. It cannot find rewritten text or short phrases (under 40 characters or six words), warns instead when the vault cannot be reached, and leaves task ids and slugs to the rule.

- Decisions, designs, plans, specs and handoffs live in the vault too, through links in the usual places (`board link`), so skills and agents keep one set of paths. An existing project folder is reused and never overwritten; pre-commit refuses these files in git. Remote boards such as Linear keep them in the repository for now: a hook cannot read a remote board.

## Consequences
No board-scout run or cache for this provider, and session start is cheaper. The script has to follow the note format, and a sandboxed client needs the vault folder added by the user. Moving from another board migrates only work in progress; the old board stays as the record of the rest.
