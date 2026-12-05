---
name: work
description: Drive a goal through the whole lifecycle on top of mattpocock-skills — branch, grilling, prototype, spec, tickets, /implement-spec, guided manual checks, retro, then PR, Greptile, merge and post-merge checks. Resumes from wherever the repo and GitHub say the work stands.
disable-model-invocation: true
---

Drive `$ARGUMENTS` (a goal, a spec issue number, or nothing to resume the current branch; with no goal and no branch work, the next goal on the roadmap, per the tracker doc's _Roadmap_) from an idea to squash-merged and checked. Talk to the user in their language; everything written to the repo and to GitHub is English.

Four steps are **hand steps** only the user can fire, because those skills can't be invoked by the model: `/to-spec`, `/to-tickets`, `/implement-spec` and `/retro`. At each one, name the command to run and end the turn. When the user has run it in this conversation, pick the lifecycle back up from the next step on your own; `/work` again is only needed in a fresh session, and then step 1 finds where the work stands.

Project facts come from the repo, never from this file: the gate and conventions from `AGENTS.md`, the tracker's conventions (labels, sub-issues, blocking edges, the frontier, closing a ticket, the roadmap, work found along the way) from `docs/agents/issue-tracker.md`, the branch convention from existing branch names.

## 1. Locate the step

Read the current branch, `git status --porcelain`, `git log main..HEAD --oneline`, the branch's PR (`gh pr view --json number,state`), and the tracker: open issues labelled `spec`, and for the spec in play its sub-issues with their state, labels and open blockers. The **spec in play** is the one `$ARGUMENTS` names, else the one a PR body or a closed ticket's `Done in … on <branch>` comment ties to this branch, else the only open spec; several candidates: ask which.

Take the first row that holds:

| Work state | Go to |
| --- | --- |
| On `main`, the spec's PR merged, `ready-for-human` sub-issues open | 10 |
| On `main` | 2 |
| The branch has an open PR | 9, at **Babysit** |
| Commits ahead of `main`, no spec in play, no goal given | 9 |
| No spec for this goal | 3 |
| Spec, no sub-issues | 4 |
| Any sub-issue open and `ready-for-agent` | 5 |
| Only `ready-for-human` sub-issues open, or none | 6 |

## 2. Branch

Name it the way this repo names branches (`git branch -a`); no convention visible: `feat/<kebab-slug-of-the-goal>`. `git switch -c <branch>` from `main`. Inside a git worktree, make sure its `.env.local` is on a Neon branch of its own (`AGENTS.md`, _Databases_). When a session-title tool is available (`mcp__ccd_session_mgmt__set_session_title` with `session_id: "self"`), rename this session to the goal in a few words. Done when `git branch --show-current` prints it. Continue to 3.

## 3. Grilling and prototype

Invoke `mattpocock-skills:grilling` and `mattpocock-skills:domain-modeling` with the goal. A question that turns on facts about a library, API or service goes to `mattpocock-skills:research`, in the background, and the grilling resumes on its findings. Done when the frontier of questions is empty and the user has confirmed shared understanding.

**Prototype.** When the goal changes what a person sees in the world or the UI, prototype it before the spec with `mattpocock-skills:prototype`, following `DESIGN.md`: a page in `prototypes/`, opened in the Claude app's built-in browser (`preview_start` with `url`, the folder served over http). The user says what to change; revise until they approve. A visual decision it settles goes into `DESIGN.md` in this branch. No visible change: skip.

Commit the grilling's `GLOSSARY.md`, ADR, `DESIGN.md` or prototype changes in one `docs:` commit. Then say: run `/to-spec`. Hand step.

## 4. Tickets

`/to-spec` may apply `ready-for-agent` to the spec; swap it for `spec` (`gh issue edit <spec> --remove-label ready-for-agent --add-label spec`) and link the spec on its goal's roadmap line (tracker doc, _Roadmap_). Then say: run `/to-tickets #<spec>`. Hand step.

When the tickets exist, check the wiring against the tracker doc: every ticket is a sub-issue of the spec, labelled `ready-for-agent`, with each `## Blocked by` entry present as a native `blocked_by` edge. Wire what is missing. Continue to 5.

## 5. Implement

Say: run `/implement-spec #<spec>`. Hand step. Remind the user in one line that implementers work in worktrees, each on its own Neon branch.

When it reports done, verify from evidence, not from the report: the gate from `AGENTS.md` is green on the branch's HEAD, every ticket's acceptance boxes are met by the merged diff, and every ticket is closed the way the tracker doc says. A gap goes back to an implementer subagent, verified again. Every implementer worktree, its branch and its Neon branch are removed (`bash .claude/hooks/neon-branch.sh delete` from inside it, then `git worktree remove --force` and `git branch -D`). Continue to 6.

## 6. Guided manual checks

Walk the user through testing the work by hand, **one step per turn**. Never list the whole plan up front.

Before the first step, get the world ready where the user will look at it: start what the steps need the way `AGENTS.md` documents it, and open the first page in the Claude app's built-in browser. Stop those processes and close their tabs when the checks are done.

Each turn gives exactly one step: what to do and what the user should see if it works. End the turn and wait.

- The user says it works: give the next step.
- It does not: invoke `mattpocock-skills:diagnosing-bugs` to find the cause from evidence (logs, the database, the event log), fix it (an implementer subagent, verified by the gate, committed), and give the same step again. The next step waits until this one works.

A step only the user can perform (credentials, a third-party dashboard, provisioning a service) is a `mattpocock-skills:wizard`: invoke it and hand the user the wizard to run, instead of a list of instructions.

Order steps from safe and repeatable to irreversible; before an irreversible step, say plainly what cannot be undone. Steps that only make sense once deployed become post-merge checks (tracker doc: `ready-for-human` sub-issues of the spec); stop before them. Done when every pre-merge step has worked and `git status --porcelain` is empty. Continue to 7.

## 7. Retro

Say: run `/retro`. Hand step. When it presents its candidates, ask the user (AskUserQuestion, multi-select) which to apply. Apply the chosen ones (a check, a navigation pointer, a doc fix) in one `chore:` commit, verified by the gate. None chosen: skip. Continue to 8.

## 8. Ship?

Ask the user (AskUserQuestion) whether to ship: push, open the PR and take it through Greptile to a merge. On yes, continue to 9.

## 9. Ship

**Describe the feature.** When the branch changes what a person can see or do, bring `docs/product.md` up to date with the behavior this branch leaves working (current behavior only: no history, file paths or plans; create the file when it doesn't exist yet). Commit as `docs: describe <feature>`.

**Push.** `git push -u origin HEAD` the first time, `git push` after. Done when `git status -sb` shows no `ahead`.

**Open the PR,** or reuse the branch's open one (`gh pr ready <n>` if it is a draft: Greptile ignores drafts).
- The title is a semantic commit subject: `<type>(<scope>): <subject>`, English, imperative, lowercase, no trailing period, ≤ 70 chars. The squash-merge turns it into the commit on `main`.
- Invoke `mattpocock-skills:pr` to write the body (Summary, Evidence, Merge Danger). Its first line is `Part of #<spec>` when a spec is in play (`Closes #` never appears: the spec closes in **Merge** or step 10).
- When the session has the `ccd_pr` tools, turn on Auto-fix for the PR (`set_monitor` with `auto_fix` and `address_comments`), so CI failures, conflicts and review comments wake the session instead of polling.

**Babysit to 5/5.** One round = wait, read, apply, re-request, until the exit criterion holds on the current HEAD. Calls in [greptile.md](greptile.md).
- **Wait.** With Auto-fix on, wait for a `<ci-monitor-event>`; a review with no findings may raise none, so a few minutes after a push read the summary once in the background. Without Auto-fix, poll `gh pr checks <n>` in the background every 30 s for up to 5 minutes. Greptile declines PRs over 100 files with a comment; then post one comment mentioning `@greptile-apps` asking for the review and naming the generated paths.
- **Exit criterion:** Confidence Score 5/5, zero unresolved review threads, and the summary's `Last reviewed commit` SHA equals `git rev-parse HEAD` (a stale footer is never approval).
- **Apply** every open thread (Greptile's findings have so far been real): change, gate, commit `fix: address review feedback`, push. A finding the user consciously decided against in the grilling is answered with that decision and resolved. A finding you cannot get green: stop and report.
- **Re-request:** reply on each thread starting with `@greptileai` and saying what changed, resolve it, then one comment `@greptileai please re-review — pushed <sha> addressing <what>`. If the footer doesn't move within a few minutes, ask the user whether to merge at the standing score.

**Merge.** Ask the user (AskUserQuestion) with the PR URL, score and CI state. On yes: `gh pr merge <n> --squash`. Confirm the remote branch is gone (`git ls-remote --heads origin <branch>`, else `git push origin --delete <branch>`). When a spec is in play, tick its roadmap line (tracker doc, _Shipped_), and when none of its sub-issues is open, `gh issue close <spec> --comment "Shipped in #<pr>."`.

**Clean up.** Inside a worktree, leave removal to the `WorktreeRemove` hook (it runs when the session is archived: Neon fork, worktree, branch, and the main checkout brought up to `origin/main`); offer the user to archive the session. In the main checkout, offer to delete the branch (`git switch main`, `git branch -D <branch>`). Either way, bring the main checkout up now: `bash .claude/hooks/sync-root.sh <main checkout>`. Done when `git -C <main checkout> status -sb` reads `## main...origin/main`.

## 10. Post-merge checks

Only when the spec still has open `ready-for-human` sub-issues. Once the merge is deployed (when the repo deploys: wait for that commit's production deployment in the background, report it with its URL, and stop on a failure), run each open check, one step per turn as in step 6.

- A check passes: tick its box; once every box is ticked, close the issue with the evidence.
- A check fails: open an issue per the tracker doc's _Work found along the way_, then close the check with a link to it.

Then `gh issue close <spec> --comment "Shipped in #<pr>; post-merge checks done."`. Done when the spec is closed and its roadmap line ticked.
