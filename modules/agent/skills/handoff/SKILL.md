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
- **Harness**: `claude` or `opencode`. Use the one the user named; otherwise the one this session runs in (Claude Code sets `CLAUDECODE=1`; the `agent` launcher sets `OPENCODE_DB` for opencode).
- **Model and effort**: see below.

If the user named the topic, repos, harness, model or effort, use them as given. Otherwise state what you picked in one line and proceed unless something is genuinely ambiguous.

### Model and effort

The `agent` launcher takes `--model` and `--effort` for either harness. If the user named either, pass it through verbatim and skip the rest of this section.

Otherwise, judge the difficulty of the work the brief describes, not of this conversation:

| Difficulty | Looks like | Tier | Effort |
| --- | --- | --- | --- |
| Mechanical | Plan fully settled, steps are spelled out, one repo, little judgment (renames, config tweaks, applying a known pattern) | mid (small only if truly rote) | `low` or `medium` |
| Moderate | Clear goal and approach, but several files or real implementation choices remain | mid or frontier | `medium` or `high` |
| Hard | Open questions remain, several repos, subtle bugs or concurrency, design work, or wide blast radius | frontier | `high` or `xhigh` |

Then map the tier to a model for the task's harness, and check which models this user has run there in the last week:

#### claude

Tiers map to aliases: small `haiku`, mid `sonnet`, frontier `opus`. Effort is `low`, `medium`, `high`, `xhigh` or `max`.

Recent use, top-level sessions only (subagent transcripts are skewed toward small models):

```sh
find "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects" -name '*.jsonl' -mtime -7 -not -path '*/subagents/*' \
  -exec jq -r 'select(.type == "assistant") | .message.model // empty' {} + 2>/dev/null \
  | grep -v '^<' | sort | uniq -c | sort -rn
```

#### opencode

Models are `provider/model` IDs, and only connected ones work. Both commands below need the profile's opencode paths. Inside an opencode session the launcher has already set `OPENCODE_CONFIG_DIR` and `OPENCODE_DB`; from another harness, set them for the profile this session runs under (`~/.config/opencode-<profile>` and `~/.local/share/opencode/<profile>.db`; e.g. `CLAUDE_CONFIG_DIR=~/.claude-personal` means `personal`), and ask if the profile is unclear.

The candidates, which are the only IDs you may pick:

```sh
opencode models
```

Recent use, top-level sessions only:

```sh
sqlite3 -readonly "$OPENCODE_DB" "
  select json_extract(m.data,'$.model.providerID')||'/'||json_extract(m.data,'$.model.id'), count(*)
  from session_message m join session_v2 s on s.id = m.session_id
  where m.type = 'assistant' and s.parent_id is null
    and m.time_created > (strftime('%s','now') - 7*86400) * 1000
  group by 1 order by 2 desc"
```

There are no fixed aliases, so place each candidate in a tier by its name and what you know of it: `flash`, `mini`, `lite`, `haiku` and most `-free` models are small; `sonnet`, `kimi` and general `pro` models are mid; `opus`, `fable` and other flagship models are frontier. When you cannot tell, treat a model as mid.

Do not pass `--effort` for opencode unless the user asked for it: the launcher cannot apply it to the TUI and ignores it with a warning.

#### Using recent use

- Within the chosen tier, prefer the exact model ID seen recently, so the task matches what the user has been running. For opencode it must also appear in `opencode models`; a recent ID that is missing there only tells you which tier the user favors.
- If recent use is concentrated in one tier, break ties between the table's options toward it.
- Do not pick a tier stronger than any seen recently unless the task is Hard; recent use reflects what the user is willing to spend.
- If nothing recent fits: for claude use the tier's bare alias; for opencode use the listed candidate in that tier most like what was used recently, or ask if none clearly fits.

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

Pass the brief on stdin with a quoted heredoc so nothing in it is expanded. `--agent` picks the harness and `--agent-args` is appended to the agent's command (`agent --harness <harness>`); leave `--effort` out of it when you are not passing one:

```sh
tmt new -d --agent <harness> --agent-args '--model <model> --effort <effort>' \
  --prompt-file - <base> <topic> <repo>... <<'BRIEF'
<brief>
BRIEF
```

`-d` keeps the user's terminal where it is. tmt appends the brief as the command's last argument, so the new agent starts with the brief as its first message; the brief is also recorded under `## Initial prompt` in the task's context file (`CLAUDE.md` for claude, `AGENTS.md` for opencode). The model applies only to this task: tasks started later from inside it pick their own.

Then confirm it started:

```sh
tmt ls --json | jq '.[] | select(.branch == "u/kwkaiser/<topic>-1") | {topic, session, status}'
```

If the status is `blocked`, report its message to the user. Otherwise reply in one line with the task's session name, ready for `tmt open <session>`, and the harness, model and effort it started with.
