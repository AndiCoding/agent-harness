---
name: brief-agent
description: Write the brief for a subagent and pick its model. Use right before starting a coder, architect or general subagent, and when a large plan could be built by several agents. Not needed for a one-line scout lookup.
---
# Brief an agent

The agent starts with an empty context: it knows only the brief and what it reads. A complete first brief is cheaper than a second round.

## Is an agent worth it?
- A chat that hands out tasks organises and does not build: a task that changes files goes to an agent or a session. It keeps a small lookup when that costs less than a brief.
- A session or agent that was given the task builds it itself. It starts an agent only for a part, as below, never to pass the whole task on.
- Yes: a sizeable task that stands alone, or reading that would flood this context.
- No: a handful of tool calls, a chain where each step needs the last one's reasoning, or a second look at work an agent has just checked. The review gates (`grader`, `ui-critic`, code review) stay: they judge against written criteria.
- One agent rather than several when one can do it.

## Which model
- `coder` runs on Sonnet at medium effort. That is the default.
- Pass `model: opus` when you start `coder` for a hard task: a change across many files, a tricky refactor, concurrency, or a task Sonnet has reported BLOCKED. It keeps medium effort and costs about twice as much per token.
- Say in one line why, when you pick Opus.

## What the brief says
1. **Goal and why:** the result the user gets, not only the edit.
2. **The whole task at once:** the task's text from the plan, the decisions already made, and what was tried and failed.
3. **Files:** the ones it owns, the ones it may only read, and `path:line` to start at. In a split, the worktree's absolute path.
4. **Scope:** "Deliver what is asked, at this scope. Make routine choices yourself. If a better way exists, say so in one sentence and carry on. Stop when two readings would lead to clearly different work." The stops in the agent's own file still hold: `coder` also stops for a file it was not given, and after two failed approaches.
5. **Done when:** the acceptance criteria and the exact verify command. The agent finishes the task itself and comes back early only when it is in trouble.
6. **Report:** the agent's own fixed format. Do not ask for a longer one.

## Leave out
- "Double-check your work", "verify again", "use another agent to check". The model does that already; name the one verify command instead.
- "Think step by step", or asking it to write out its reasoning.
- Rules it already gets from its agent file or `AGENTS.md`, and step-by-step instructions for things it can judge itself.
- Conflicting rules. Give the reason for a rule instead of repeating it in capitals.

## When it reports back
- Build on the report: do not redo the work or search again for what it found. Check the result itself, not only the report: read the diff before you join it, and look up the state of its pull request and checks.
- Wrong or incomplete because the brief left something out: fix the brief and start again once. Failed twice on a complete brief: do not send it a third time. Try Opus once if the task was only too hard for Sonnet; else stop and tell the user what was tried.

## A Fable lead (optional)
For a large plan with several independent, sizeable tasks, the user can start the session with `claude --model fable`: Fable plans, briefs and reads what comes back, and the agents build. The review gates stay the same. Never switch to it yourself; suggest it when `plan next` keeps showing `PARALLEL` and the milestones are big. For work that fits one session it costs more and takes longer than one model alone. See "A stronger lead for large plans" in `docs/tokens.md` of the agent-harness repo.
