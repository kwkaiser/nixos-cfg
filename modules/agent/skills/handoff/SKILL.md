---
name: handoff
description: Hand the current exploration off to a new tmt task so a fresh agent session can implement it. Use when the user says /handoff, asks to "hand this off", "spin up a task for this", "snapshot this into a new task", or otherwise wants the findings of this conversation carried into a separate session that makes the code changes.
---

# Handoff

Turn what this conversation has established into a brief, then start a new `tmt` task whose agent begins from that brief. The new agent has none of this conversation and may run in a different harness, so the brief is the only context it gets.

Do not start implementing in this session. Your job ends once the task exists.

## 1. Decide where the task goes

You need a base, a topic and the repos the work will modify.

- **Base**: a directory of repos, given as a path or a zoxide query. If `TMT_TASK` is set, you are already inside a task; use its base:

  ```sh
  tmt ls --json | jq -r --arg t "$TMT_TASK" '.[] | select(.topic == $t) | .base'
  ```

  Otherwise use the directory of repos that holds the code you explored. If it is unclear, ask.
- **Topic**: take it from the user if they gave one; otherwise propose a short kebab-case slug for the change. The branch becomes `u/kwkaiser/<topic>-1`.
- **Repos**: only the repos the change will modify. Every other repo in the base is linked in read-only, and the new agent can promote one later with `tmt add`.

If the user named the topic and repos, use them as given. Otherwise state what you picked in one line and proceed unless something is genuinely ambiguous.

## 2. Write the brief

Write it for a capable engineer who has never seen this conversation. Use absolute paths or paths relative to the task root (`<repo>/path/to/file`), never paths that only exist in this session, and never refer to tools, subagents or messages from this session.

Use this structure, dropping any section that would be empty:

```markdown
# <one-line summary of the change>

## Goal
What to build or fix, and what done looks like.

## Context
What the exploration established: how the relevant code works today, and facts that took effort to discover.

## Decisions
Choices already made with the user, each with its reason. Treat these as settled.

## Rejected approaches
What was considered and dropped, and why, so it is not retried.

## Relevant code
- `<repo>/path/file.ext:123` — why it matters

## Constraints
User preferences and conventions that came up (style, testing, scope limits).

## Open questions
Anything still undecided; say whether to ask the user or use judgment.

## First steps
The concrete first two or three actions.
```

Keep it dense. Summarize findings instead of pasting raw command output or large code excerpts; point to the location instead. Include short snippets only when the exact text matters (an error message, a signature, a config key).

## 3. Create the task

Pass the brief on stdin with a quoted heredoc so nothing in it is expanded:

```sh
tmt new -d --prompt-file - <base> <topic> <repo>... <<'BRIEF'
<brief>
BRIEF
```

`-d` keeps the user's terminal where it is. The new agent starts with the brief as its first message, and the brief is also recorded under `## Initial prompt` in the task's context file.

Then confirm it started:

```sh
tmt ls --json | jq '.[] | select(.branch == "u/kwkaiser/<topic>-1") | {topic, session, status}'
```

If the status is `blocked`, report its message to the user. Otherwise reply with the task's session name in one line, ready for `tmt open <session>`.
