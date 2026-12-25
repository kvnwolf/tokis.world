#!/usr/bin/env bash
# PostToolUse hook on Write|Edit: runs the repo's `fix` script (format + safe lint fixes)
# after every edit, so the gate never fails on formatting. It runs in the checkout the
# session works in (the hook's cwd, a worktree included: CLAUDE_PROJECT_DIR stays on the
# main checkout). Repos without a `fix` script are left alone.
cwd="$(jq -r '.cwd // empty')"
cd "$(git -C "${cwd:-.}" rev-parse --show-toplevel 2>/dev/null)" || exit 0
jq -e '.scripts.fix' package.json >/dev/null 2>&1 || exit 0
bun run fix >/dev/null 2>&1 || true
