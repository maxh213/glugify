import gleam/option.{type Option}
import gleam/string
import glugify/locale.{type Locale}

pub type Config {
  Config(
    separator: String,
    lowercase: Bool,
    max_length: Option(Int),
    word_boundary: Bool,
    transliterate: Bool,
    allow_unicode: Bool,
    custom_replacements: List(#(String, String)),
    preserve_leading_underscore: Bool,
    preserve_trailing_dash: Bool,
    stop_words: List(String),
    trim: Bool,
    locale: Locale,
    decamelize: Bool,
    decode_html_entities: Bool,
    ignore: List(String),
  )
}

pub fn default() -> Config {
  Config(
    separator: "-",
    lowercase: True,
    max_length: option.None,
    word_boundary: False,
    transliterate: True,
    allow_unicode: False,
    custom_replacements: [],
    preserve_leading_underscore: False,
    preserve_trailing_dash: False,
    stop_words: [],
    trim: True,
    locale: locale.Default,
    decamelize: False,
    decode_html_entities: False,
    ignore: [],
  )
}

pub fn seo_preset() -> Config {
  default()
  |> with_max_length(60)
  |> with_word_boundary(True)
}

pub fn with_separator(config: Config, separator: String) -> Config {
  Config(..config, separator: separator)
}

pub fn validate_config(config: Config) -> Result(Config, String) {
  case string.length(config.separator) > 10 {
    True -> Error("Separator too long (max 10 characters)")
    False -> Ok(config)
  }
}

pub fn with_lowercase(config: Config, lowercase: Bool) -> Config {
  Config(..config, lowercase: lowercase)
}

pub fn with_max_length(config: Config, max_length: Int) -> Config {
  case max_length < 0 {
    True -> config
    False -> Config(..config, max_length: option.Some(max_length))
  }
}

pub fn with_word_boundary(config: Config, word_boundary: Bool) -> Config {
  Config(..config, word_boundary: word_boundary)
}

pub fn with_transliterate(config: Config, transliterate: Bool) -> Config {
  Config(..config, transliterate: transliterate)
}

pub fn with_allow_unicode(config: Config, allow_unicode: Bool) -> Config {
  Config(..config, allow_unicode: allow_unicode)
}

pub fn with_custom_replacements(
  config: Config,
  replacements: List(#(String, String)),
) -> Config {
  Config(..config, custom_replacements: replacements)
}

pub fn with_stop_words(config: Config, stop_words: List(String)) -> Config {
  Config(..config, stop_words: stop_words)
}

pub fn with_preserve_leading_underscore(
  config: Config,
  preserve_leading_underscore: Bool,
) -> Config {
  Config(..config, preserve_leading_underscore: preserve_leading_underscore)
}

pub fn with_preserve_trailing_dash(
  config: Config,
  preserve_trailing_dash: Bool,
) -> Config {
  Config(..config, preserve_trailing_dash: preserve_trailing_dash)
}

pub fn with_locale(config: Config, locale: Locale) -> Config {
  Config(..config, locale: locale)
}

pub fn with_decamelize(config: Config, decamelize: Bool) -> Config {
  Config(..config, decamelize: decamelize)
}

pub fn with_decode_html_entities(
  config: Config,
  decode_html_entities: Bool,
) -> Config {
  Config(..config, decode_html_entities: decode_html_entities)
}

pub fn with_ignore(config: Config, ignore: List(String)) -> Config {
  Config(..config, ignore: ignore)
}

pub fn with_trim(config: Config, trim: Bool) -> Config {
  Config(..config, trim: trim)
}
