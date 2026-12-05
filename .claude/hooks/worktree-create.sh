#!/usr/bin/env bash
# WorktreeCreate hook. Replaces Claude Code's own `git worktree add` so that no worktree
# is left pointing at the main database: it does what the default does (branch
# `worktree-<name>` off the fresh remote default branch, under .claude/worktrees/),
# copies the files .worktreeinclude lists (a WorktreeCreate hook turns that file off),
# then gives the worktree its own Neon branch, on every run, so a retry cannot hand
# back a half-made worktree still on main. Claude Code reads the worktree path from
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
# already there, maybe with .env.local still on main. `create` is a no-op for a
# file that is already off main, so running it every time is safe. The worktree's own
# copy runs, fresh from the remote, so a main checkout that could not catch up never
# forks with an older one.
neon="$dir/.claude/hooks/neon-branch.sh"
[ -f "$neon" ] || neon="$here/neon-branch.sh"
if [ -f "$dir/.env.local" ] && ! (cd "$dir" && bash "$neon" create); then
  # Better a worktree with no database than one on main.
  rm -f "$dir/.env.local"
  echo "Neon fork failed: removed .env.local from $dir so it cannot reach the main database"
fi

echo "$dir" >&3
