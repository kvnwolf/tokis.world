#!/usr/bin/env bash
# Give a git worktree its own Neon branch, `wt/<name>` forked from `main`, or delete it.
# A worktree starts with a copy of the root checkout's .env.local, which targets Neon
# `main`: `create` swaps its database URLs and its Object Storage endpoint and credential
# (AWS_*) for the fork's, keeps every other var, and records the fork as NEON_BRANCH so
# `delete` finds it even after the git branch is renamed. `delete` revokes the fork's
# credentials with the fork. Run it from inside the worktree. Plain Neon API calls (curl + jq).
#
#   neon-branch.sh create [name]   # name defaults to the worktree's git branch
#   neon-branch.sh delete [name]   # name defaults to the env file's NEON_BRANCH
#
# NEON_API_KEY and NEON_PROJECT_ID come from the environment, else from the root
# checkout's .env.local.
set -euo pipefail

action="${1:-}"
root="$(git worktree list --porcelain | sed -n '1s/^worktree //p')"
cd "$(git rev-parse --show-toplevel)"
envfile=.env.local

# Read KEY from an env file, minus surrounding double quotes.
var() {
  local v
  v="$(sed -n "s/^$1=//p" "${2:-$envfile}" 2>/dev/null | head -1)"
  v="${v#\"}"
  echo "${v%\"}"
}

# Before the key checks: a worktree with no fork (Neon not set up yet) still removes cleanly.
if [ "$action" = delete ] && [ -z "${2:-}" ] && [ -z "$(var NEON_BRANCH)" ]; then
  echo "no Neon branch recorded in $envfile; nothing to delete"
  exit 0
fi

: "${NEON_API_KEY:=$(var NEON_API_KEY "$root/$envfile")}"
: "${NEON_PROJECT_ID:=$(var NEON_PROJECT_ID "$root/$envfile")}"
[ -n "$NEON_API_KEY" ] || { echo "NEON_API_KEY not set and not in $root/$envfile" >&2; exit 1; }
[ -n "$NEON_PROJECT_ID" ] || { echo "NEON_PROJECT_ID not set and not in $root/$envfile" >&2; exit 1; }

api="https://console.neon.tech/api/v2/projects/$NEON_PROJECT_ID"
neon() { curl -fsS -H "Authorization: Bearer $NEON_API_KEY" -H "Content-Type: application/json" "$@"; }
# The id of the branch called $1 (empty when there is none). `search` matches substrings.
branch_id() {
  neon -G --data-urlencode "search=$1" "$api/branches" | jq -r --arg name "$1" '.branches[] | select(.name == $name) | .id'
}

case "$action" in
  create)
    [ "$(pwd -P)" != "$(cd "$root" && pwd -P)" ] || { echo "refusing to fork the root checkout: it targets main by design" >&2; exit 1; }
    [ -f "$envfile" ] || { echo "no $envfile in $(pwd) to rewrite" >&2; exit 1; }
    recorded=""
    if [ "$(var DATABASE_URL)" != "$(var DATABASE_URL "$root/$envfile")" ]; then
      # Already a fork. One still holding main's storage endpoint gets its own storage
      # now; any other is done. Its recorded name wins over the git branch, which may be renamed.
      if [ -z "$(var AWS_ENDPOINT_URL_S3 "$root/$envfile")" ] || [ "$(var AWS_ENDPOINT_URL_S3)" != "$(var AWS_ENDPOINT_URL_S3 "$root/$envfile")" ]; then
        echo "$envfile already off main ($(var NEON_BRANCH))"
        exit 0
      fi
      recorded="$(var NEON_BRANCH)"
      recorded="${recorded#wt/}"
    fi
    name="${2:-${recorded:-$(git branch --show-current)}}"
    [ -n "$name" ] || { echo "no branch name: detached HEAD, pass one" >&2; exit 1; }
    branch="wt/$name"

    parent="$(branch_id main)"
    [ -n "$parent" ] || { echo "no Neon branch named main in $NEON_PROJECT_ID" >&2; exit 1; }
    id="$(branch_id "$branch")"
    if [ -z "$id" ]; then # an existing fork is reused, so a retry is idempotent
      id="$(neon -X POST "$api/branches" \
        -d "$(jq -n --arg name "$branch" --arg parent "$parent" '{branch: {name: $name, parent_id: $parent}, endpoints: [{type: "read_write"}]}')" \
        | jq -r '.branch.id')"
    fi
    [ -n "$id" ] && [ "$id" != null ] || { echo "could not create $branch" >&2; exit 1; }

    # The fork has the same role and database as main; read them off main's URL.
    url="$(var DATABASE_URL_UNPOOLED "$root/$envfile")"
    url="${url:-$(var DATABASE_URL "$root/$envfile")}"
    role="$(sed -E 's|^[a-z]+://([^:]+):.*|\1|' <<<"$url")"
    db="$(sed -E 's|^[^@]*@[^/]*/([^?]*).*|\1|' <<<"$url")"
    uri() { neon -G --data-urlencode "branch_id=$id" --data-urlencode "role_name=$role" --data-urlencode "database_name=$db" --data-urlencode "pooled=$1" "$api/connection_uri" | jq -r '.uri'; }
    pooled="$(uri true)"
    direct="$(uri false)"
    [ -n "$pooled" ] && [ "$pooled" != null ] && [ -n "$direct" ] && [ "$direct" != null ] || { echo "could not resolve $branch's connection strings" >&2; exit 1; }

    storage_vars=""
    if [ -n "$(var AWS_ENDPOINT_URL_S3 "$root/$envfile")" ]; then
      # Object Storage: the fork's own S3 endpoint, and a storage credential anchored on the
      # fork. main's credential would work here too, and with main's endpoint it reaches
      # main's bucket, so neither stays.
      storage="$(neon "$api/branches/$id/storage")"
      s3_endpoint="$(jq -r 'select(.enabled == true) | .s3_endpoint // empty' <<<"$storage")"
      s3_region="$(jq -r '.region // empty' <<<"$storage")"
      [ -n "$s3_endpoint" ] && [ -n "$s3_region" ] || { echo "$branch has no Object Storage endpoint" >&2; exit 1; }
      credential="$(neon -X POST "$api/branches/$id/credentials" \
        -d "$(jq -n --arg name "$branch" '{scopes: ["storage:read", "storage:write"], principal_type: "user", name: $name}')")"
      s3_key_id="$(jq -r '.token_id // empty' <<<"$credential")"
      s3_secret="$(jq -r '.s3_secret_access_key // empty' <<<"$credential")"
      [ -n "$s3_key_id" ] && [ -n "$s3_secret" ] || { echo "could not mint $branch's storage credential" >&2; exit 1; }
      storage_vars="$(printf 'AWS_ACCESS_KEY_ID="%s"\nAWS_SECRET_ACCESS_KEY="%s"\nAWS_ENDPOINT_URL_S3="%s"\nAWS_REGION="%s"' \
        "$s3_key_id" "$s3_secret" "$s3_endpoint" "$s3_region")"
    fi

    tmp="$(mktemp)"
    # Besides the vars replaced below, drop the PG* and POSTGRES_* ones integrations write:
    # they still name main.
    { grep -vE '^(DATABASE_URL|DATABASE_URL_UNPOOLED|NEON_BRANCH|AWS_[A-Z0-9_]*|PG[A-Z_]*|POSTGRES_[A-Z_]*)=' "$envfile" || true; } >"$tmp"
    [ ! -s "$tmp" ] || [ -z "$(tail -c 1 "$tmp")" ] || echo >>"$tmp" # a last line without a newline
    printf 'DATABASE_URL="%s"\nDATABASE_URL_UNPOOLED="%s"\n' "$pooled" "$direct" >>"$tmp"
    [ -z "$storage_vars" ] || printf '%s\n' "$storage_vars" >>"$tmp"
    printf 'NEON_BRANCH="%s"\n' "$branch" >>"$tmp"
    cat "$tmp" >"$envfile" # keeps the file's mode
    rm -f "$tmp"
    echo "$envfile -> $branch"
    ;;
  delete)
    branch="${2:+wt/$2}"
    branch="${branch:-$(var NEON_BRANCH)}"
    [ -n "$branch" ] || { echo "no Neon branch recorded in $envfile; nothing to delete"; exit 0; }
    # Never main, whatever the env file says.
    case "$branch" in wt/*) ;; *) echo "refusing to delete $branch: only wt/* forks" >&2; exit 1 ;; esac
    id="$(branch_id "$branch")"
    if [ -z "$id" ]; then echo "$branch already gone"; exit 0; fi
    # Revoke the credentials minted on the fork first, so none outlives it. The fork also
    # lists main's (inherited), which the branch_id filter leaves alone.
    tokens="$(neon "$api/branches/$id/credentials" | jq -r --arg id "$id" '.credentials[]? | select(.branch_id == $id) | .token_id')"
    for token in $tokens; do
      neon -X DELETE "$api/branches/$id/credentials/$token" >/dev/null
    done
    neon -X DELETE "$api/branches/$id" >/dev/null
    echo "deleted $branch"
    ;;
  *)
    echo "usage: neon-branch.sh create [name] | delete [name]" >&2
    exit 2
    ;;
esac
