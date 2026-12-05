#!/usr/bin/env bash
# Removes a worktree made by worktree-create.sh, with its git branch and Neon fork.
# With that hook in place Claude Code no longer removes worktrees itself, and it does
# not call WorktreeRemove when a subagent finishes either, so this runs both as
# WorktreeRemove and as a PostToolUse hook on Agent, for a subagent that has completed
# (a background one is still running when its launch returns, and its worktree is left
# alone). Work that exists nowhere else is kept, fork included: a worktree with
# uncommitted changes, or with commits no other branch or remote has (a non-zero exit
# tells WorktreeRemove the removal failed).
set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

path="$(jq -r '.worktree_path // (select(.tool_response.status? == "completed") | .tool_response.worktreePath) // empty')"
[ -n "$path" ] && [ -d "$path" ] || exit 0
root="$(git -C "$path" worktree list --porcelain | sed -n '1s/^worktree //p')"
[ "$(cd "$path" && pwd -P)" != "$(cd "$root" && pwd -P)" ] || exit 0
branch="$(git -C "$path" branch --show-current)"

if [ -n "$(git -C "$path" status --porcelain)" ]; then
  echo "keeping $path: uncommitted changes" >&2
  exit 1
fi
# A squash-merge leaves the branch's commits on no other branch once the remote branch
# is pruned, so a merged PR whose head is still this worktree's HEAD counts as safe too.
# If gh cannot answer (no network, no PR, a detached HEAD), the worktree is kept.
merged_pr_head() {
  [ -n "$branch" ] || return 0
  (cd "$path" && gh pr view "$branch" --json state,headRefOid -q 'select(.state == "MERGED") | .headRefOid' 2>/dev/null)
}
exclude="${branch:+--exclude=$branch}"
# shellcheck disable=SC2086 # $exclude is one word or none
if [ -n "$(git -C "$path" rev-list HEAD --not $exclude --branches --remotes)" ] &&
  [ "$(merged_pr_head)" != "$(git -C "$path" rev-parse HEAD)" ]; then
  echo "keeping $path: commits only on ${branch:-its detached HEAD}" >&2
  exit 1
fi

# A fork is a copy of main's rows, so one that cannot be deleted keeps its
# worktree (and the NEON_BRANCH that names it) rather than being orphaned.
if ! (cd "$path" && bash "$here/neon-branch.sh" delete) >&2; then
  echo "keeping $path: its Neon fork could not be deleted" >&2
  exit 1
fi
real="$(cd "$path" && pwd -P)"
git -C "$root" worktree remove --force "$path" >&2 || exit 1
[ -z "$branch" ] || git -C "$root" branch -D "$branch" >&2
# A session usually ends right after its PR merged: bring the main checkout up to it.
bash "$here/sync-root.sh" "$root"
