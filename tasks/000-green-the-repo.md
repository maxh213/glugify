# Bring the Gleam package through the gate

Nothing about the library's behaviour may change. Every public API, return value, and error contract stays exactly as it is; the Gherkin scenarios must pin them down before any code moves.

Make `marestail gate --tier full` pass for the Gleam side:

- `gleam test` green for everything under `test/` (gleeunit). Gleam has no source-line coverage tool; do not invent coverage numbers or change behaviour to satisfy a fake metric.
- Every function at complexity 4 or below (the Gleam complexity cap; CRAP is not computed without source coverage).
- No comments (`//` or `///`) anywhere under `src/`. Where a comment carries knowledge, turn it into a name, a small function, or a test.
- `gleam format --check` and `gleam build --warnings-as-errors` clean.
- Dependency contracts kept: no import cycles among `src/` modules. Same-package use of `glugify/internal/*` is allowed (Gleam already blocks other packages from importing them).
- No unused private functions under `src/`.
- No pass-through functions that only forward their own arguments.
- Sonar: quality gate green, zero open issues, zero hotspots to review, zero duplication.
- Mutation is skipped for Gleam (no tester exists); the hardener still judges the diff and the feature coverage.

Out of scope: `docs/`, `dev/`, Hex publishing, and dependency upgrades beyond what the tools need.

Note on Gleam internals: modules under `src/glugify/internal/` are package-private by language rule; other packages cannot import them. Same-package imports of `glugify/internal/*` are allowed and expected.
