# Bring the Gleam package through the gate

Nothing about the library's behaviour may change. Every public API, return value, and error contract stays exactly as it is; the Gherkin scenarios must pin them down before any code moves.

Make `marestail gate --tier full` pass for the Gleam side:

- `gleam test` green for everything under `test/` (gleeunit), with 100% line coverage measured via Erlang `cover` on the compiled BEAMs (mapped back to `.gleam` through the compiler's `-file` attributes).
- Every function at CRAP 4 or below (glance complexity joined to that cover data).
- No comments (`//` or `///`) anywhere under `src/`. Where a comment carries knowledge, turn it into a name, a small function, or a test.
- `gleam format --check` and `gleam build --warnings-as-errors` clean.
- Dependency contracts kept: no import cycles among `src/` modules. Same-package use of `glugify/internal/*` is allowed (Gleam already blocks other packages from importing them).
- No unused private functions under `src/`.
- No pass-through functions that only forward their own arguments.
- Sonar: quality gate green, zero open issues, zero hotspots to review, zero duplication.
- Mutation is skipped for Gleam (muex mutates Elixir/Erlang AST, not Gleam); the hardener still judges the diff and the feature coverage.

Out of scope: `docs/`, `dev/`, Hex publishing, and dependency upgrades beyond what the tools need.

Note on Gleam internals: modules under `src/glugify/internal/` are package-private by language rule; other packages cannot import them. Same-package imports of `glugify/internal/*` are allowed and expected.
