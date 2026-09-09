import gleam/option.{type Option}
import gleeunit/should
import glugify
import glugify/anchor.{type Anchorer}
import glugify/config.{type Config}
import glugify/errors.{type SlugifyError}
import glugify/locale.{type Locale}
import glugify/slugger.{type Slugger}
import glugify/transformations.{type Transformation}
import glugify/unicode

type Surface {
  Surface(
    slugify: fn(String) -> String,
    try_slugify: fn(String) -> Result(String, SlugifyError),
    slugify_with: fn(String, Config) -> Result(String, SlugifyError),
    default: fn() -> Config,
    seo_preset: fn() -> Config,
    validate_config: fn(Config) -> Result(Config, String),
    with_separator: fn(Config, String) -> Config,
    with_lowercase: fn(Config, Bool) -> Config,
    with_max_length: fn(Config, Int) -> Config,
    with_word_boundary: fn(Config, Bool) -> Config,
    with_transliterate: fn(Config, Bool) -> Config,
    with_allow_unicode: fn(Config, Bool) -> Config,
    with_custom_replacements: fn(Config, List(#(String, String))) -> Config,
    with_stop_words: fn(Config, List(String)) -> Config,
    with_preserve_leading_underscore: fn(Config, Bool) -> Config,
    with_preserve_trailing_dash: fn(Config, Bool) -> Config,
    with_locale: fn(Config, Locale) -> Config,
    with_decamelize: fn(Config, Bool) -> Config,
    with_decode_html_entities: fn(Config, Bool) -> Config,
    with_ignore: fn(Config, List(String)) -> Config,
    with_trim: fn(Config, Bool) -> Config,
    new_slugger: fn() -> Slugger,
    slug: fn(Slugger, String) -> #(Slugger, String),
    slug_with: fn(Slugger, String, Config) ->
      Result(#(Slugger, String), SlugifyError),
    to_anchor: fn(String) -> String,
    to_anchor_maintaining_case: fn(String) -> String,
    new_anchorer: fn() -> Anchorer,
    anchor: fn(Anchorer, String) -> #(Anchorer, String),
    anchor_maintaining_case: fn(Anchorer, String) -> #(Anchorer, String),
    transliterate_text: fn(String) -> Result(String, SlugifyError),
    transliterate_text_with: fn(String, Locale, List(String)) ->
      Result(String, SlugifyError),
    validate_ascii_only: fn(String) -> Result(String, SlugifyError),
    validate_ascii_or_unicode: fn(String, Bool, List(String)) ->
      Result(String, SlugifyError),
    compose: fn(List(Transformation)) -> Transformation,
    normalize_unicode: fn() -> Transformation,
    transliterate_to_ascii: fn() -> Transformation,
    max_length_of: fn(Config) -> Option(Int),
    locales: List(Locale),
    slugify_errors: List(SlugifyError),
  )
}

fn surface() -> Surface {
  Surface(
    slugify: glugify.slugify,
    try_slugify: glugify.try_slugify,
    slugify_with: glugify.slugify_with,
    default: config.default,
    seo_preset: config.seo_preset,
    validate_config: config.validate_config,
    with_separator: config.with_separator,
    with_lowercase: config.with_lowercase,
    with_max_length: config.with_max_length,
    with_word_boundary: config.with_word_boundary,
    with_transliterate: config.with_transliterate,
    with_allow_unicode: config.with_allow_unicode,
    with_custom_replacements: config.with_custom_replacements,
    with_stop_words: config.with_stop_words,
    with_preserve_leading_underscore: config.with_preserve_leading_underscore,
    with_preserve_trailing_dash: config.with_preserve_trailing_dash,
    with_locale: config.with_locale,
    with_decamelize: config.with_decamelize,
    with_decode_html_entities: config.with_decode_html_entities,
    with_ignore: config.with_ignore,
    with_trim: config.with_trim,
    new_slugger: slugger.new,
    slug: slugger.slug,
    slug_with: slugger.slug_with,
    to_anchor: anchor.to_anchor,
    to_anchor_maintaining_case: anchor.to_anchor_maintaining_case,
    new_anchorer: anchor.new,
    anchor: anchor.anchor,
    anchor_maintaining_case: anchor.anchor_maintaining_case,
    transliterate_text: unicode.transliterate_text,
    transliterate_text_with: unicode.transliterate_text_with,
    validate_ascii_only: unicode.validate_ascii_only,
    validate_ascii_or_unicode: unicode.validate_ascii_or_unicode,
    compose: transformations.compose,
    normalize_unicode: transformations.normalize_unicode,
    transliterate_to_ascii: transformations.transliterate_to_ascii,
    max_length_of: fn(configuration: Config) { configuration.max_length },
    locales: [
      locale.Default,
      locale.German,
      locale.Danish,
      locale.Norwegian,
      locale.Swedish,
      locale.Turkish,
    ],
    slugify_errors: [
      errors.EmptyInput,
      errors.TransliterationFailed("x"),
      errors.ConfigurationError("x"),
    ],
  )
}

pub fn every_exported_name_in_the_feature_still_exists_test() {
  let api = surface()
  api.slugify("Hello, World!")
  |> should.equal("hello-world")
  api.max_length_of(api.seo_preset())
  |> should.equal(option.Some(60))
  api.locales
  |> should.equal([
    locale.Default,
    locale.German,
    locale.Danish,
    locale.Norwegian,
    locale.Swedish,
    locale.Turkish,
  ])
  api.slugify_errors
  |> should.equal([
    errors.EmptyInput,
    errors.TransliterationFailed("x"),
    errors.ConfigurationError("x"),
  ])
}

pub fn the_javascript_ffi_default_export_backs_the_anchor_functions_test() {
  anchor.to_anchor_maintaining_case("Ⓐ 🄰 ١٢ Ⅻ a_b ‿ ・ x—y ☃")
  |> should.equal("Ⓐ-🄰-١٢-Ⅻ-a_b-‿--xy-")
  anchor.to_anchor("  a   b  ")
  |> should.equal("--a---b--")
}

pub fn anchors_keep_common_scripts_on_every_host_unicode_table_test() {
  anchor.to_anchor("Ψυχή жизнь 漢字 مرحبا")
  |> should.equal("ψυχή-жизнь-漢字-مرحبا")
}
