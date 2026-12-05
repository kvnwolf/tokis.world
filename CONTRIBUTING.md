# Contributing to Tokis

Thanks for helping build the world. Tokis is early, so the most useful contributions right now are ideas, bug reports and small, focused pull requests.

## Before you start

- Read [`docs/vision.md`](docs/vision.md) for how the world works and [`DESIGN.md`](DESIGN.md) for how it looks. A change that contradicts either should start as an issue, not a PR.
- Look at the [roadmap issue](https://github.com/kvnwolf/tokis.world/issues?q=label%3Aroadmap) to see what is being worked on.
- For anything bigger than a small fix, open an issue first so we can agree on the approach.

## Pull requests

- One change per PR, with a clear description of what it does and how you verified it.
- PR titles are semantic commit subjects (`feat: …`, `fix: …`, `docs: …`), English and imperative. PRs are squash-merged, so the title becomes the commit on `main`.
- Write tests for world rules. The world is non-deterministic where models decide, but its rules are not: they get deterministic tests with scripted brains.
- Every PR is reviewed by Greptile and a maintainer.

## Rules a review will check

- **The server is the referee.** Models propose actions through tools; deterministic server code validates and applies them.
- **Recipes are data.** Never evaluate code written by a model, on the server or in the browser.
- **Visual changes follow `DESIGN.md`**, and a new visual decision updates `DESIGN.md` in the same PR.
- **Simplest thing that works.** No speculative features or abstractions with a single user.
- English everywhere in the repository.

## License

By contributing, you agree that your contributions are licensed under the [AGPL-3.0](LICENSE).
