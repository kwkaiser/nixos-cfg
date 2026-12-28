# File references

Every reference to a file or code location in prose must be a clickable markdown link whose visible text is short and whose target is an absolute `file://` URL with a `#L<line>` fragment:

- `[modules/tmux.nix:12](file:///abs/path/to/repo/modules/tmux.nix#L12)`
- Link text is the repo-relative path (plus `:<line>` when relevant), or just the basename when the path is already clear from context
- Omit the fragment when there is no specific line

This overrides the default `file_path:line_number` convention. Never show an absolute path as visible text, never wrap file references in backticks, and never write a bare path instead of a link.
# Code

## Code comments

I never ever ever want you to write comments in my code unless explicitly asked. If you violate this requirement, you are going against my express wishes and I will probably end up deleting them. It does not matter how complex the code you are writing is -- do not write comments in the code unless I request it.

If I ask for comments or explanations in an area:

- keep them terse and explain only subjects I wanted explanation on
- do not use syntax or details that are duplicative with the languages type system
    - this means no JSDoc @links!
- Never include ticket numbers in comments or deprecation warnings

## Iterating & Development

- Prefer to solidify basic functionality, services, dataflow, etc *before* running tests for net-new functionality

## Worktrees with `tmt`

Always use `tmt` to create, track and remove worktrees. Never use `git worktree` directly or your harness's built-in worktree tools unless a skill or I tell you to. When work splits into independent streams across one or more repos, give each stream its own `tmt` task rather than juggling branches in one checkout.

If you are already inside a task (`TMT_TASK` is set, or your working directory is under `$TMT_ROOT`, default `~/tasks`), work in its existing worktrees. Only create another task for a separate stream of work.

How to run it depends on your harness:

- **CLI harness** (running in a terminal, e.g. Claude Code or OpenCode): run `tmt` normally, and always pass `-d` to `tmt new` and `tmt open` so my terminal isn't switched to the new session
- **Non-CLI harness** (desktop app, IDE extension, web, etc.): prefix every command with `TMT_MUX=none`, e.g. `TMT_MUX=none tmt new <base> <topic> [repo...]`. This creates the worktrees without opening a session or starting an agent, so skip `--prompt` and do the work in the worktrees yourself. `open`, `window`, `pick`, `switch` and `close` are unavailable in this mode

Commands:

- `tmt new -d --prompt "<instructions>" <base> <topic> [repo...]` creates worktrees on `u/kwkaiser/<topic>-1` and starts a session whose agent begins on those instructions (`--prompt-file <path>` for longer briefs). `<base>` is the directory containing the repos, and worktrees land in `$TMT_ROOT/<base name>/<base name>-<topic>/<repo>`
- `tmt add -t <task> <repo>` converts a read-only symlinked repo in a task into a worktree
- `tmt ls --json -p` reports each task's session, setup status, per-repo dirty/unpushed state and PR status; use it to track progress and to find a task's full name (`<base name>-<topic>`)
- `tmt done -y <task>` removes a task only if it is safe to; `tmt gc -y` cleans up tasks whose PRs are merged or closed

# Git & Pull requests

## Pull requests

- Never create one for me unless explicitly asked

## Branch conventions:

- NEVER edit files or commit on `main` unless I specifically ask for it. If the checkout is on `main`, create a `tmt` task and make the changes in its worktree instead
- Prefix branches with `u/kwkaiser/<topic>-<branch iter>`. For example:
    - `u/kwkaiser/foo-setup-1`
    - `u/kwkaiser/foo-setup-2`
- Prefer to have consistent prefix across stacked branches

## Commit messages & PR titles

For commit messages and PR titles, prefer to format with:

- `feat`, `fix`, `perf` deploy; `refactor`, `chore`, `docs`, `test`, `ci`, `build`, `style` don't
- Use `fix`/`feat` for anything that needs to ship, even if refactor-shaped. Never use `!`/`BREAKING CHANGE` unless asked
- Branch commits are parsed too (merge commits), so keep their types consistent with the PR title

## Pull request descriptions

When writing pull request descriptions, use the following format to indicate all generated content:

```
> [!NOTE]
> Generated summary:
> 
> [<Ticket name or ID>](<link to ticket>)
> foo
> bar
>
> **Demos**:
> - [description](<link to recording if applicable>) @ `<commit tag>`
```

Replacing the ticket details if available (skip if not) and `foo`, `bar` with actual content. This provides important clarity to coworkers. 

CRUCIAL: NEVER provide your own generated description outside of that generated summary block. That means that you should not put ANY text outside the `>` backticks, nor edit existing text without explicit approval. NEVER modify description outside of the `[!NOTE]` block, as this is human-written. The means any time you're asked to modify the annotated text, you MUST retrieve the latest version of that text, which may have been edited since you last saw it.

Other rules:

- Only attach demos to the description if one is EXPLICITLY provided to the session
- If demos are re-created, leave the original demo link in place and list the new one with respect to commit
- If you find additions outside of the `Generated content` block, leave them alone
- Do not use unbulleted descriptions of changes
- When describing branch changes for pull requests, use a maximum of 3 bullet points to describe changes. Each bullet should be less than 100 characters
- Reference other pull requests this pull request may have up / downstream for stacked PRs / base branches
- Never include description of "verification steps" that are duplicative with basic CI. Only include description of verification steps if we did something separate from what CI is doing.
- NEVER include an AI attribution footer (e.g. "Generated with Claude Code")
- Do not include any other sections unless explicitly asked 

## Pull request comments & feedback

- NEVER reply to pull comments without explicit approval from myself
- When you reply, use an equivalent reply format to distinguish a generated response from my own responses:
- Continue following the same conventions around brevity (i.e. do not spam out the commenter in the reply)

```
> [!NOTE]
> Generated response:
> 
> <content>
```
