#!/usr/bin/env bash
# WorktreeCreate hook. Replaces Claude Code's own `git worktree add` so that no worktree
# is left pointing at the main database: it does what the default does (branch
# `worktree-<name>` off the fresh remote default branch, under .claude/worktrees/),
# copies the files .worktreeinclude lists (a WorktreeCreate hook turns that file off),
# then, in a repo on Neon, gives the worktree its own Neon branch, on every run, so a
# retry cannot hand back a half-made worktree still on main. Claude Code reads the worktree path from
# the last line of stdout, so everything else goes to stderr.
set -euo pipefail
exec 3>&1 1>&2
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

input="$(cat)"
name="$(jq -r .name <<<"$input")"
cwd="$(jq -r .cwd <<<"$input")"
root="$(git -C "$cwd" worktree list --porcelain | sed -n '1s/^worktree //p')"
dir="$root/.claude/worktrees/$name"

# Also fetches the remote default branch the worktree is cut from.
bash "$here/sync-root.sh" "$root"

if [ ! -d "$dir" ]; then
  base="$(git -C "$root" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null || echo origin/main)"
  git -C "$root" worktree add --quiet --no-track -b "worktree-$name" "$dir" "$base"
fi

# Outside the block above, and only for files the worktree lacks: a retry finds the
# directory already there, and a failed fork below removes the env file, so a retry must
# bring it back to try the fork again.
while IFS= read -r file; do
  [ -n "$file" ] && [ -f "$root/$file" ] && [ ! -e "$dir/$file" ] && cp "$root/$file" "$dir/$file"
done < <(grep -vE '^\s*(#|$)' "$root/.worktreeinclude" 2>/dev/null || true)

# Also outside the block: a retry after an interrupted create finds the directory
# already there, maybe with its env file still on main. `create` is a no-op for a file
# already off main, and for a repo not on Neon, so running it every time is safe.
# Claude Code runs this hook from the main checkout, which may be stale: the worktree's own
# neon-branch.sh, fresh from the remote, makes the fork.
neon="$dir/.claude/hooks/neon-branch.sh"
[ -f "$neon" ] || neon="$here/neon-branch.sh"
if [ ! -f "$neon" ] || ! (cd "$dir" && bash "$neon" create); then
  # Better a worktree with no database than one on main.
  while IFS= read -r file; do
    if [ -n "$file" ] && grep -q 'neon\.tech' "$dir/$file" 2>/dev/null; then
      rm -f "$dir/$file"
      echo "No Neon fork: removed $file from $dir so it cannot reach the main database"
    fi
  done < <(grep -vE '^\s*(#|$)' "$root/.worktreeinclude" 2>/dev/null; echo .env.local)
fi

echo "$dir" >&3
