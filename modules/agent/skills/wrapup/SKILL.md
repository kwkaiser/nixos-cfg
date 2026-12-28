---
name: wrapup
description: Merge the current tmt task's worktree changes into each underlying repo's main branch and close the task. Use when the user says /wrapup, asks to "wrap up", "merge this task", "land the worktree changes", or "close the task" from inside a task session.
---

# Wrapup

Finish the current `tmt` task from inside its agent session: update the base repos, merge every worktree branch into the underlying repo's `main`, and close the task.

Do not push, rebase, amend commits, or open a pull request.

## 1. Read the task

This only runs from inside a `tmt` task. Find the task directory and read its metadata:

```sh
dir="$PWD"
while [ "$dir" != / ] && [ ! -f "$dir/.tmt" ]; do
  dir="$(dirname "$dir")"
done
[ -f "$dir/.tmt" ] || { echo "not inside a tmt task"; exit 1; }
tmt ls --json | jq -e --arg d "$dir" '.[] | select(.dir == $d)'
```

Use `.topic` for the task name, `.base` for the base directory, `.dir` for the task directory, `.repos[].name` for the worktree repos, and `.repos[].branch` for their branches. If no task matches, stop and say `/wrapup` only runs inside a `tmt` task. If `.repos` is empty, there is nothing to merge; stop and report that instead of closing the task.

## 2. Bring the underlying repos up to date

Run `tmt fresh` with the absolute base path from `.base`, not with no argument (which falls back to the last base used):

```sh
tmt fresh "<base>"
```

Then check every worktree repo that has an `origin` remote. Its local `main` must not be behind `origin/main`:

```sh
git -C "<base>/<repo>" fetch --prune origin
git -C "<base>/<repo>" rev-list --count main..origin/main
```

If `main..origin/main` is non-zero, or `tmt fresh` reported that repo as skipped or fetch-failed, stop and report the repo and reason. Do not merge into a stale base.

## 3. Commit worktree changes

For each worktree repo, check `git -C "<dir>/<repo>" status --porcelain` and inspect the diff.

- If the worktree has uncommitted changes, commit them on the task branch with a concise conventional message (`fix`, `feat`, etc.) that matches the repo's history and conventions.
- If there are unrelated, scratch, or unexpected files, stop and ask the user rather than committing everything blindly.
- Never amend or rewrite existing commits.

Confirm each worktree is on the branch from `.repos[].branch` and is clean afterwards.

## 4. Merge into `main`

Preflight every worktree repo before changing any base repo:

- The base repo at `<base>/<repo>` must have a local `main` branch and a clean working tree.
- If the base repo is not on `main` and is clean, switch it with `git -C "<base>/<repo>" checkout main`. If it cannot be switched cleanly, stop and report it.

Then merge each non-empty task branch into its base repo's `main`:

```sh
git -C "<base>/<repo>" merge --no-edit "<branch>"
```

If a merge conflicts or fails, abort that merge with `git -C "<base>/<repo>" merge --abort`, leave the task open, and report the repo and conflicting files. Do not force or continue past a failed merge.

After each merge, verify the branch is contained in `main`:

```sh
git -C "<base>/<repo>" merge-base --is-ancestor "<branch>" main
```

Only proceed once every worktree branch is confirmed merged. Do not run `tmt rm` until this check passes for all repos.

## 5. Close the task

Delete the merged worktrees and their branches, then let `tmt` close the task. The worktree must be clean first.

```sh
git -C "<base>/<repo>" worktree remove --force "<dir>/<repo>"
git -C "<base>/<repo>" branch -D "<branch>"
```

After removing every worktree and branch, run this as the final action with the task's `.topic`:

```sh
tmt rm -y "<topic>"
```

It removes the task directory; the harness session is unaffected. Because the worktrees are already gone, `tmt rm` does not need force and removes cleanly even though `main` has not been pushed. If it reports an error instead, report that error and do not force the removal.
