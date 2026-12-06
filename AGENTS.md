# Tokis

A persistent, open-source world where AI agents ("tokis") start with nothing and build a civilization on their own. What the world is and how it works: `docs/vision.md`. How it looks: `DESIGN.md`.

## Working here

- **The owner writes no code.** He decides the design, watches the world and gives feedback; agents write, test and ship everything. Never hand him a code task: ask decisions, show results.
- **Language:** talk to the owner in his language (Spanish). Everything written to the repo and to GitHub (code, comments, docs, issues, PRs, commits) is English.
- **Simplest thing that works.** No speculative features, no abstraction with one user.

## Stack

Bun for everything, Neon Postgres and Object Storage, the Vercel AI SDK through AI Gateway, a Three.js viewer, Vercel hosting. The full table and the reasons: _Architecture_ in `docs/vision.md`. Nothing is built yet beyond `prototypes/`; the first Phase 0 goal (the Bun spike) sets up the app and the gate.

## Rules that are easy to break

- **The server is the referee.** Models only propose actions through tools; the server validates and applies them. World rules are deterministic code; a model never decides an outcome.
- **Recipes are data.** A 3D model is a declarative JSON recipe validated before it is built (`DESIGN.md`, _Recipes_). Never evaluate model-written code, in the server or in a viewer's browser.
- **Design:** read `DESIGN.md` before any visual work, and update it in the same change whenever a visual decision is made.
- **Databases:** every git worktree gets its own Neon branch (`wt/<name>`): the `kvnwolf` plugin's `WorktreeCreate` hook forks it from `main` into the worktree's `.env.local`, removing the worktree deletes it, and `neon-branch.sh create|delete` (on the path while the plugin is enabled) does it by hand. A worktree whose `.env.local` lacks `NEON_BRANCH` must not run against the database. The root checkout's `.env.local` targets `main`.

## Conventions

- **Commits:** semantic (`feat:`, `fix:`, `docs:`, `chore:`…), English, imperative, lowercase subject.
- **Workflow:** the [`kvnwolf` plugin](https://github.com/kvnwolf/harness) (enabled in `.claude/settings.json`; once per clone: `claude plugin install kvnwolf@harness --scope project`): `/kvnwolf:work` drives a goal from grilling to merge; `/kvnwolf:continue-roadmap` takes the next goal off the roadmap issue. PRs are squash-merged after Greptile reaches 5/5.
- **Prototypes** live in `prototypes/` as self-contained pages; serve the folder over http to view them.

## Agent skills

### Issue tracker

Issues and specs live in GitHub Issues on kvnwolf/tokis.world, managed with the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

The five default triage labels: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` and `docs/adr/` at the repo root. See `docs/agents/domain.md`.
