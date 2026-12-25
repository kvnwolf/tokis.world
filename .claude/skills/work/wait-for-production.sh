#!/usr/bin/env bash
# Waits for Vercel's production deployment of the merge commit <sha>, read from Vercel's
# status on the commit. Prints it with its URL, and exits non-zero as soon as it fails,
# or after 20 minutes. Run it in the background.
set -euo pipefail
sha=$(git rev-parse "$1")
repo=$(gh repo view --json nameWithOwner --jq .nameWithOwner)

for _ in $(seq 40); do
  # A failed query (network, rate limit) prints its error and leaves the result empty,
  # so the next round retries it.
  vercel=$(gh api "repos/$repo/commits/$sha/status" \
    --jq '[.statuses[] | select(.context == "Vercel")][0] // empty | "\(.state) \(.target_url)"' || true)

  case "${vercel%% *}" in
    success) echo "Vercel: $vercel"; exit 0 ;;
    failure | error) echo "Vercel: $vercel"; exit 1 ;;
  esac
  sleep 30
done
echo "Timed out." >&2
echo "Vercel: ${vercel:-no status yet}" >&2
exit 1
