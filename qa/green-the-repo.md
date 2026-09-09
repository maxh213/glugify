# QA: green-the-repo

Prove the refactor kept behaviour. Run from the repo root on the `harness-green` branch.

1. `gleam test` — expect at least `250 passed, no failures` (the coder adds tests; the count only goes up).
2. `gleam test --target javascript` — expect the same count, no failures.
3. `gleam format --check src test` — expect exit 0, no output.
4. `gleam build --warnings-as-errors` — expect exit 0.
5. `grep -rnE '^\s*(//|%%)' src` — expect no output (Gleam, JavaScript and Erlang files alike).
6. `marestail gate --tier full` — expect the last line `GATE PASSED`; the `gl.tests` line must say `0 gaps`.
7. Start `gleam shell` and run each line; compare with the expected value:
   - `glugify:slugify(<<"Hello, World!"/utf8>>).` → `<<"hello-world">>`
   - `glugify:slugify(<<"Café & Restaurant"/utf8>>).` → `<<"cafe-and-restaurant">>`
   - `glugify:try_slugify(<<"">>).` → `{error, empty_input}`
   - `glugify:try_slugify(<<"   ">>).` → `{error, empty_input}`
   - `glugify:slugify_with(<<"Hello World">>, glugify@config:with_separator(glugify@config:default(), <<"this-separator-is-way-too-long">>)).` → `{error, {configuration_error, <<"Separator too long (max 10 characters)">>}}`
   - `glugify:slugify_with(<<"Café"/utf8>>, glugify@config:with_transliterate(glugify@config:default(), false)).` → `{error, {transliteration_failed, <<"é"/utf8>>}}`
   - `glugify:slugify_with(<<"hello!">>, glugify@config:with_trim(glugify@config:default(), false)).` → `{ok, <<"hello-">>}`
   - `glugify:slugify_with(<<"Über München"/utf8>>, glugify@config:with_locale(glugify@config:default(), german)).` → `{ok, <<"ueber-muenchen">>}`
   - `glugify@anchor:to_anchor(<<"Hello, _World_!">>).` → `<<"hello-_world_">>`
   - `{S1, A} = glugify@slugger:slug(glugify@slugger:new(), <<"Hello World">>), {_, B} = glugify@slugger:slug(S1, <<"Hello World">>), {A, B}.` → `{<<"hello-world">>, <<"hello-world-1">>}`
   - `(glugify@transformations:compose([glugify@transformations:transliterate_to_ascii()]))(<<"café"/utf8>>).` → `{ok, <<"cafe">>}`
   - `glugify:slugify_with(<<"a &#xD800; b &bogus;">>, glugify@config:with_decode_html_entities(glugify@config:default(), true)).` → `{ok, <<"a-and-xd800-b-and-bogus">>}`
   - `glugify:slugify(<<"a", 16#200D/utf8, "b">>).` → `<<"ab">>`
   - `io:format("~ts~n", [glugify@anchor:to_anchor(<<"Ⓐ 🄰 ١٢ Ⅻ a_b ‿ ・ x—y ☃"/utf8>>)]).` → prints `ⓐ-🄰-١٢-ⅻ-a_b-‿--xy-`
8. `git diff origin/main --stat -- src/` — every changed file is under `src/`; nothing under `docs/`, `dev/`, `gleam.toml` or `manifest.toml` changed.
9. `grep -c "pub fn" src/glugify/config.gleam` — expect 18 (default, seo_preset, validate_config and 15 `with_*` setters); no public function was removed or renamed.
10. `grep -c "pub fn" src/glugify/anchor.gleam src/glugify/slugger.gleam src/glugify/unicode.gleam src/glugify/transformations.gleam src/glugify.gleam` — expect 5, 3, 4, 3, 3.
