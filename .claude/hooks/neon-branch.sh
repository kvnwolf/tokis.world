#!/usr/bin/env bash
# Give a git worktree its own Neon branch, `wt/<name>` forked from `main`, or delete it.
# A worktree starts with a copy of the main checkout's env file, which targets Neon
# `main`: `create` swaps its database URLs for the fork's, its Realtime URL and secret when
# `main` has Realtime, and its Object Storage endpoint and credential (AWS_*) when main's
# env file has them. It keeps every other var and records the fork as NEON_BRANCH, so `delete` finds
# it even after the git branch is renamed. `delete` revokes the fork's credentials with the
# fork. Run it from inside the worktree. Plain Neon API calls (curl + jq).
#
#   neon-branch.sh create [name]   # name defaults to the worktree's git branch
#   neon-branch.sh delete [name]   # name defaults to the env file's NEON_BRANCH
#
# The env file is NEON_ENV_FILE, else the first file `.worktreeinclude` lists (then
# `.env.local`) whose main-checkout copy names a Neon project or a neon.tech URL. A repo
# with none is not on Neon: both actions do nothing. NEON_API_KEY and NEON_PROJECT_ID come
# from the environment, else from the main checkout's env file.
set -euo pipefail

action="${1:-}"
root="$(git worktree list --porcelain | sed -n '1s/^worktree //p')"
cd "$(git rev-parse --show-toplevel)"

envfile="${NEON_ENV_FILE:-}"
if [ -z "$envfile" ]; then
  while IFS= read -r f; do
    if grep -qE '^(NEON_PROJECT_ID=|DATABASE_URL=.*neon\.tech)' "$root/$f" 2>/dev/null; then
      envfile="$f"
      break
    fi
  done < <(grep -vE '^\s*(#|$)' "$root/.worktreeinclude" 2>/dev/null; echo .env.local)
fi
if [ -z "$envfile" ]; then
  echo "no Neon env file in $root: not a Neon project, nothing to $action"
  exit 0
fi

# Read KEY from an env file, minus the surrounding double quotes Vercel writes.
var() {
  local v
  v="$(sed -n "s/^$1=//p" "${2:-$envfile}" 2>/dev/null | head -1)"
  v="${v#\"}"
  echo "${v%\"}"
}

# Before the key checks: a worktree with no fork still removes cleanly.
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
# The database URLs are DATABASE_URL(_UNPOOLED), or NEON_DATABASE_URL(_UNPOOLED) in a repo
# whose DATABASE_URL names a local database.
dbvar=DATABASE_URL
[ -z "$(var NEON_DATABASE_URL "$root/$envfile")" ] || dbvar=NEON_DATABASE_URL
# Main's env file has the var, and the worktree's copy still holds main's value.
still_main() { [ -n "$(var "$1" "$root/$envfile")" ] && [ "$(var "$1")" = "$(var "$1" "$root/$envfile")" ]; }

case "$action" in
  create)
    [ "$(pwd -P)" != "$(cd "$root" && pwd -P)" ] || { echo "refusing to fork the main checkout: it targets main by design" >&2; exit 1; }
    [ -f "$envfile" ] || { echo "no $envfile in $(pwd) to rewrite" >&2; exit 1; }
    parent="$(branch_id main)"
    [ -n "$parent" ] || { echo "no Neon branch named main in $NEON_PROJECT_ID" >&2; exit 1; }
    realtime="$(neon "$api/branches/$parent/realtime" 2>/dev/null | jq -r '.enabled // false' || echo false)"
    recorded=""
    if ! still_main "$dbvar"; then
      # Already a fork. One still holding main's storage, or lacking its own Realtime
      # (made by an older hook), is finished now; any other is done. Its recorded name wins
      # over the git branch, which may be renamed.
      if ! still_main AWS_ENDPOINT_URL_S3 &&
        { [ "$realtime" != true ] || { [ -n "$(var NEON_REALTIME_URL)" ] && ! still_main NEON_REALTIME_URL; }; }; then
        echo "$envfile already off main ($(var NEON_BRANCH))"
        exit 0
      fi
      recorded="$(var NEON_BRANCH)"
      recorded="${recorded#wt/}"
    fi
    name="${2:-${recorded:-$(git branch --show-current)}}"
    [ -n "$name" ] || { echo "no branch name: detached HEAD, pass one" >&2; exit 1; }
    branch="wt/$name"

    id="$(branch_id "$branch")"
    if [ -z "$id" ]; then # an existing fork is reused, so a retry is idempotent
      id="$(neon -X POST "$api/branches" \
        -d "$(jq -n --arg name "$branch" --arg parent "$parent" '{branch: {name: $name, parent_id: $parent}, endpoints: [{type: "read_write"}]}')" \
        | jq -r '.branch.id')"
    fi
    [ -n "$id" ] && [ "$id" != null ] || { echo "could not create $branch" >&2; exit 1; }

    # The fork has the same role and database as main; read them off main's URL.
    url="$(var "${dbvar}_UNPOOLED" "$root/$envfile")"
    url="${url:-$(var "$dbvar" "$root/$envfile")}"
    role="$(sed -E 's|^[a-z]+://([^:]+):.*|\1|' <<<"$url")"
    db="$(sed -E 's|^[^@]*@[^/]*/([^?]*).*|\1|' <<<"$url")"
    uri() { neon -G --data-urlencode "branch_id=$id" --data-urlencode "role_name=$role" --data-urlencode "database_name=$db" --data-urlencode "pooled=$1" "$api/connection_uri" | jq -r '.uri'; }
    pooled="$(uri true)"
    direct="$(uri false)"
    [ -n "$pooled" ] && [ "$pooled" != null ] && [ -n "$direct" ] && [ "$direct" != null ] || { echo "could not resolve $branch's connection strings" >&2; exit 1; }
    vars="$(printf '%s="%s"\n%s_UNPOOLED="%s"' "$dbvar" "$pooled" "$dbvar" "$direct")"

    if [ "$realtime" = true ]; then
      # A fork of a Realtime branch gets Realtime of its own, with its own URL and secret,
      # provisioned after the branch: wait for it, up to two minutes.
      realtime_url=""
      for _ in $(seq 24); do
        realtime_url="$(neon "$api/branches/$id/realtime" | jq -r 'select(.pending == false) | .invocation_url // empty')"
        [ -z "$realtime_url" ] || break
        sleep 5
      done
      [ -n "$realtime_url" ] || { echo "$branch's Realtime was not ready after two minutes" >&2; exit 1; }
      realtime_secret="$(neon "$api/branches/$id/realtime/secret" | jq -r '.secret // empty')"
      [ -n "$realtime_secret" ] || { echo "could not read $branch's Realtime secret" >&2; exit 1; }
      vars+="$(printf '\nNEON_REALTIME_URL="%s"\nNEON_REALTIME_SECRET="%s"' "$realtime_url" "$realtime_secret")"
    fi

    if [ -n "$(var AWS_ENDPOINT_URL_S3 "$root/$envfile")" ]; then
      # Object Storage: the fork's own S3 endpoint, and a storage credential anchored on the
      # fork. main's credential would work here too (a credential is valid on its branch's
      # descendants), and with main's endpoint it reaches main's bucket, so neither stays.
      storage="$(neon "$api/branches/$id/storage")"
      s3_endpoint="$(jq -r 'select(.enabled == true) | .s3_endpoint // empty' <<<"$storage")"
      s3_region="$(jq -r '.region // empty' <<<"$storage")"
      [ -n "$s3_endpoint" ] && [ -n "$s3_region" ] || { echo "$branch has no Object Storage endpoint" >&2; exit 1; }
      credential="$(neon -X POST "$api/branches/$id/credentials" \
        -d "$(jq -n --arg name "$branch" '{scopes: ["storage:read", "storage:write"], principal_type: "user", name: $name}')")"
      s3_key_id="$(jq -r '.token_id // empty' <<<"$credential")"
      s3_secret="$(jq -r '.s3_secret_access_key // empty' <<<"$credential")"
      [ -n "$s3_key_id" ] && [ -n "$s3_secret" ] || { echo "could not mint $branch's storage credential" >&2; exit 1; }
      vars+="$(printf '\nAWS_ACCESS_KEY_ID="%s"\nAWS_SECRET_ACCESS_KEY="%s"\nAWS_ENDPOINT_URL_S3="%s"\nAWS_REGION="%s"' \
        "$s3_key_id" "$s3_secret" "$s3_endpoint" "$s3_region")"
    fi

    tmp="$(mktemp)"
    # Besides the vars replaced below, drop the PG*, POSTGRES_* and *NEON_AUTH* ones the
    # integration also writes, and any other AWS_*: they still name main.
    { grep -vE "^($dbvar|${dbvar}_UNPOOLED|NEON_BRANCH|NEON_REALTIME_URL|NEON_REALTIME_SECRET|AWS_[A-Z0-9_]*|PG[A-Z_]*|POSTGRES_[A-Z_]*|[A-Z_]*NEON_AUTH[A-Z_]*)=" "$envfile" || true; } >"$tmp"
    [ ! -s "$tmp" ] || [ -z "$(tail -c 1 "$tmp")" ] || echo >>"$tmp" # a last line without a newline
    printf '%s\nNEON_BRANCH="%s"\n' "$vars" "$branch" >>"$tmp"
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
