#!/usr/bin/env bash
# Removes a worktree made by worktree-create.sh, with its git branch, its Neon fork and
# its Xcode build.
# With that hook in place Claude Code no longer removes worktrees itself, and it does
# not call WorktreeRemove when a subagent finishes either, so this runs both as
# WorktreeRemove and as a PostToolUse hook on Agent, for a subagent that has completed
# (a background one is still running when its launch returns, and its worktree is left
# alone). Work that exists nowhere else is kept, fork included: a worktree with
# uncommitted changes, or with commits no other branch or remote has (a non-zero exit
# tells WorktreeRemove the removal failed).
#
#   worktree-remove.sh            # as a hook: the worktree comes in its JSON input
#   worktree-remove.sh <folder>   # by hand
set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

path="${1:-}"
[ -n "$path" ] || path="$(jq -r '.worktree_path // (select(.tool_response.status? == "completed") | .tool_response.worktreePath) // empty')"
[ -n "$path" ] && [ -d "$path" ] || exit 0
root="$(git -C "$path" worktree list --porcelain | sed -n '1s/^worktree //p')"
[ "$(cd "$path" && pwd -P)" != "$(cd "$root" && pwd -P)" ] || exit 0
branch="$(git -C "$path" branch --show-current)"

if ! changes="$(git -C "$path" status --porcelain)" || [ -n "$changes" ]; then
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
# Commits of $1 that are on no branch but $2 and on no remote. When git cannot tell, it has.
own_commits() {
  local commit
  # shellcheck disable=SC2086 # one word or none
  commit="$(git -C "$root" rev-list --max-count=1 "$1" --not ${2:+--exclude=$2} --branches --remotes)" || return 0
  [ -n "$commit" ]
}
if own_commits "$(git -C "$path" rev-parse HEAD)" "$branch" &&
  [ "$(merged_pr_head)" != "$(git -C "$path" rev-parse HEAD)" ]; then
  echo "keeping $path: commits only on ${branch:-its detached HEAD}" >&2
  exit 1
fi

# A fork is a copy of main's rows, so one that cannot be deleted keeps its
# worktree (and the NEON_BRANCH that names it) rather than being orphaned.
if [ -f "$here/neon-branch.sh" ] && ! (cd "$path" && bash "$here/neon-branch.sh" delete) >&2; then
  echo "keeping $path: its Neon fork could not be deleted" >&2
  exit 1
fi
real="$(cd "$path" && pwd -P)"
git -C "$root" worktree remove --force "$path" >&2 || exit 1
[ -z "$branch" ] || git -C "$root" branch -D "$branch" >&2
# The branch worktree-create.sh started it on, when the work moved to another one.
first="worktree-$(basename "$path")"
if git -C "$root" show-ref --quiet --verify "refs/heads/$first" && ! own_commits "$first" "$first"; then
  git -C "$root" branch -D "$first" >&2
fi
# `expo run:ios` builds into Xcode's DerivedData, one folder per workspace path, several
# GB each: a removed worktree's would stay there for good.
for data in "$HOME"/Library/Developer/Xcode/DerivedData/*/; do
  workspace="$(/usr/libexec/PlistBuddy -c 'Print :WorkspacePath' "$data/info.plist" 2>/dev/null)" || continue
  case "$workspace" in "$path"/* | "$real"/*) rm -rf "$data" ;; esac
done
# A session usually ends right after its PR merged: bring the main checkout up to it.
bash "$here/sync-root.sh" "$root"
