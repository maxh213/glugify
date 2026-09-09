# QA: green-the-repo

Prove the refactor kept behaviour. Run from the repo root on the `harness-green` branch.

1. `gleam test` — expect `250 passed, no failures` (count may only go up if the coder added tests).
2. `gleam format --check src test` — expect exit 0, no output.
3. `gleam build --warnings-as-errors` — expect exit 0.
4. `grep -rnE '^\s*//' src --include='*.gleam'` — expect no output.
5. `marestail gate --tier full` — expect the last line `GATE PASSED`.
6. Start `gleam shell` and run each line; compare with the expected value:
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
7. `git diff origin/main --stat -- src/` — every changed file is under `src/`; nothing under `docs/` or `dev/` changed.
8. `grep -c "pub fn" src/glugify/config.gleam` — expect 18 (default, seo_preset, validate_config and 15 `with_*` setters); no public function was removed or renamed.
