#!/usr/bin/env bash
# Fast-forwards the main checkout to origin's default branch, when it sits on that branch
# with nothing pending. Claude Code runs the hooks from the main checkout, so a stale one
# hands every new worktree stale hooks (a stale neon-branch.sh once left main's storage
# in every fork). Called by worktree-create.sh and worktree-remove.sh, so the checkout
# catches up at every session's start and end; anything else is left alone and said.
#
#   sync-root.sh <main checkout>
set -uo pipefail

root="$1"
base="$(git -C "$root" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null || echo origin/main)"
if ! git -C "$root" fetch --quiet origin "${base#origin/}"; then
  echo "could not fetch $base: main checkout left as it is" >&2
  exit 0
fi
if [ "$(git -C "$root" branch --show-current)" != "${base#origin/}" ]; then
  echo "main checkout is not on ${base#origin/}: left as it is" >&2
  exit 0
fi
# Untracked files (the env file among them) do not count; a merge that would overwrite
# one refuses on its own.
if [ -n "$(git -C "$root" status --porcelain --untracked-files=no)" ]; then
  echo "main checkout has uncommitted changes: left as it is" >&2
  exit 0
fi
git -C "$root" merge --ff-only --quiet "$base" >&2 ||
  echo "main checkout cannot fast-forward to $base: left as it is" >&2
