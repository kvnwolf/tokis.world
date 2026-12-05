# Issue tracker: GitHub

Issues and specs for this repo live as GitHub issues. Use the `gh` CLI for all operations.

## Conventions

- **Create an issue**: `gh issue create --title "..." --body "..."`. Use a heredoc for multi-line bodies.
- **Read an issue**: `gh issue view <number> --json number,title,body,labels,comments`.
- **List issues**: `gh issue list --state open --json number,title,body,labels,comments --jq '[.[] | {number, title, body, labels: [.labels[].name], comments: [.comments[].body]}]'` with appropriate `--label` and `--state` filters.
- **Make an issue a sub-issue of a parent**: `gh issue create --parent <parent> ...`, or `gh issue edit <parent> --add-sub-issue <child>` afterwards (`gh` 2.94+). Older `gh`: `gh api --method POST repos/<owner>/<repo>/issues/<parent>/sub_issues -F sub_issue_id=<child-db-id>` (database id, as in **Blocking** below). Without sub-issues, put `Part of #<parent>` at the top of the child body.
- **Comment on an issue**: `gh issue comment <number> --body "..."`
- **Apply / remove labels**: `gh issue edit <number> --add-label "..."` / `--remove-label "..."`
- **Close**: `gh issue close <number> --comment "..."`

Infer the repo from `git remote -v`; `gh` does this automatically when run inside a clone.

## Pull requests as a triage surface

**PRs as a request surface: no.** _(Set to `yes` if this repo treats external PRs as feature requests; `/triage` reads this flag.)_

When set to `yes`, PRs run through the same labels and states as issues, using the `gh pr` equivalents:

- **Read a PR**: `gh pr view <number> --comments` and `gh pr diff <number>` for the diff.
- **List external PRs for triage**: `gh api --paginate 'repos/{owner}/{repo}/pulls?state=open' --jq '.[] | select(.author_association | IN("OWNER","MEMBER","COLLABORATOR") | not) | {number, title, author: .user.login, author_association, labels: [.labels[].name]}'`.
- **Comment / label / close**: `gh pr comment`, `gh pr edit --add-label`/`--remove-label`, `gh pr close`.

GitHub shares one number space across issues and PRs, so a bare `#42` may be either: resolve with `gh pr view 42` and fall back to `gh issue view 42`.

## Specs and tickets

- **Spec** (`/to-spec`): an issue labelled `spec`, never `ready-for-agent`, since a spec is not grabbable work.
- **Ticket** (`/to-tickets`): an issue labelled `ready-for-agent`, a native sub-issue of its spec (see **Make an issue a sub-issue of a parent**). Blocking edges are native dependencies (**Blocking** under Wayfinding operations); keep a `## Blocked by` section in the body too.
- **Frontier**: the spec's open sub-issues labelled `ready-for-agent` with `issue_dependencies_summary.blocked_by == 0`.
- **Done**: tick the ticket's acceptance boxes in its body, then `gh issue close <n> --comment "Done in <sha> on <branch>"`.
- **Post-merge check** (only verifiable once deployed): a sub-issue of the spec labelled `ready-for-human`.
- The spec closes when its last sub-issue closes, never through `Closes #` in a PR.

## Roadmap

- **Roadmap**: one issue, labelled `roadmap` and pinned, with a `## <phase>` section per phase of `docs/vision.md`, in order. Each section is the phase's goals in order, as a checklist, one line each and no detail: the detail is decided when a goal is taken, in its grilling and spec.
- **Goal**: a vertical slice a person can see working, sized to one spec and one PR. A goal that waits on an open decision says so on its line (`needs: …`); that decision is worked out first, with `/wayfinder`.
- **Next goal**: the first unticked line, top to bottom across phases, with no spec linked (a linked spec is a goal already in flight) and whose `needs` are resolved, unless the user names another.
- **Spec created**: the goal's line links it, `- [ ] <goal> · #<spec>`.
- **Shipped**: once the goal's PR is merged into `main` (its body says `Part of #<spec>`), the line is ticked, `- [x] <goal> · #<spec>`, even while the spec stays open for its post-merge checks. GitHub ticks nothing on its own.
- **Edit the roadmap**: `gh issue view <roadmap> --json body -q .body`, change the line, then `gh issue edit <roadmap> --body-file <file>`.

## Work found along the way

A bug or a missing piece found while working (by you, an implementer, a review) is fixed on the current branch, in the same session: its own commit with the evidence in the body, verified by the gate and at runtime like any change, and named in the PR's summary. Fixing it here is cheaper than a ticket: the session already holds the context a fresh one would have to rebuild.

Two kinds become an issue instead, `gh issue create --label needs-triage --label <bug|enhancement>` with a body that starts `Found while working on #<n>.` followed by the evidence, and `/triage` takes it from there:

- **A decision only the user can make** (a design trade-off, something the grilling ruled out of scope): ask first; their answer either brings it into the branch or makes it the issue.
- **A goal of its own**: work sized like a roadmap line, or in an area the branch does not touch, that would turn the PR into two.

## When a skill says "publish to the issue tracker"

Create a GitHub issue.

## When a skill says "fetch the relevant ticket"

Read it as in **Read an issue** above.

## Wayfinding operations

Used by `/wayfinder`. The **map** is a single issue with **child** issues as tickets.

- **Map**: a single issue labelled `wayfinder:map`, holding the Notes / Decisions-so-far / Fog body. `gh issue create --label wayfinder:map`.
- **Child ticket**: an issue linked to the map as a GitHub sub-issue (see **Make an issue a sub-issue of a parent**). Where sub-issues aren't enabled, add the child to a task list in the map body and put `Part of #<map>` at the top of the child body. Labels: `wayfinder:<type>` (`research`/`prototype`/`grilling`/`task`). Once claimed, the ticket is assigned to the driving dev.
- **Blocking**: GitHub's **native issue dependencies**, the canonical, UI-visible representation. Add an edge with `gh api --method POST repos/<owner>/<repo>/issues/<child>/dependencies/blocked_by -F issue_id=<blocker-db-id>`, where `<blocker-db-id>` is the blocker's numeric **database id** (`gh api repos/<owner>/<repo>/issues/<n> --jq .id`, _not_ the `#number` or `node_id`). GitHub reports `issue_dependencies_summary.blocked_by` (open blockers only, the live gate). Where dependencies aren't available, fall back to a `Blocked by: #<n>, #<n>` line at the top of the child body. A ticket is unblocked when every blocker is closed.
- **Frontier query**: list the map's open children (`gh issue list --state open`, scoped to the map's sub-issues / task list), drop any with an open blocker (`issue_dependencies_summary.blocked_by > 0`, or an open issue in the `Blocked by` line) or an assignee; first in map order wins.
- **Claim**: `gh issue edit <n> --add-assignee @me`, the session's first write.
- **Resolve**: `gh issue comment <n> --body "<answer>"`, then `gh issue close <n>`, then append a context pointer (gist + link) to the map's Decisions-so-far.
