---
name: intake-qa
description: Gate 0. Grill the user before anything is built, one question at a time, and write the brief. Use for every task in the full lane (a new screen, flow or public interface, or work that spans sessions), and when a request is unclear.
---
# Intake Q&A (gate 0)

The aim is that building holds no surprises: every question that would come up halfway is asked now, while the answer is cheap.

1. **Choose the lane.** A change with no new screen, flow or public interface that fits one session: `.agents/bin/lane fast "<why it is small>"`, say so, and stop here. Everything else: `.agents/bin/git-task start <branch>`, then in that worktree `.agents/bin/lane full <issue or task id>`. In doubt, full. Until the user has approved the steps that `.agents/bin/lane` lists, a hook refuses code edits; notes, `docs/` and Markdown stay open.
2. **Read before you ask.** The board issue (board skill: `get`; obsidian: `board show`), the handoff if there is one, the code the change touches (`scout` for a wide look) and earlier decisions in `docs/decisions/` and `docs/design/decisions.md`. Never ask what these answer.
3. **Copy** `.agents/templates/design-brief.md` to `docs/design/<ISSUE>/brief.md` (with an Obsidian board a link into the vault, never committed) and fill in what you already know, with where it came from: `user`, `code` or `assumed`.
4. **Grill.** One question at a time, multiple choice where possible, your recommended answer first with the reason. Start with the answer that would change the most. Go through every topic in the table:
   - *Users:* who exactly, and what do they do today instead?
   - *Main flow:* walk through it step by step. Where does it start, what does the user see at the end?
   - *Edge cases:* nothing there, far too much, very long text, the same thing twice, interrupted halfway, two devices.
   - *Failure:* offline, slow, refused, half done. What does the user see and what can they do?
   - *Data:* what is stored, changed or sent, who may see it, what happens to what exists already?
   - *Out of scope:* what will people expect that this does not do?
   - *Risk:* what hurts most if this is wrong, and how would we notice?
5. **Push back.** A vague answer ("it should be fast", "the usual") gets a follow-up that makes it checkable. An answer that contradicts the code or an earlier one is said out loud. If there is a simpler way to the same result, offer it.
6. **Stop** when another answer would no longer change what is built. Ask about everything that is expensive to change; settle the rest yourself as `assumed`. At least three answers come from the user.
7. **Criteria.** Under `## Done when`, write results someone can check, at least one for a failure or an edge case. On an obsidian task note they also go under its `## Done when`; on another board, propose them for the issue.
8. **Gate.** `.agents/bin/gate-check 0`, fix each FAIL line, then show the brief. Name the `assumed` answers first, because those are what the user has not seen. When `.agents/bin/lane` lists `brief`, ask them to type `approve brief`; else go on without waiting. Only the user can approve: you cannot record it, and where hooks do not load (a cloud thread) run `.agents/bin/lane ok brief` only after they have written it.
9. Then /handoff, and suggest /clear.
