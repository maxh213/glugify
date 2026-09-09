import gleam/option
import gleam/result
import gleam/string
import glugify/config.{type Config}
import glugify/errors.{type SlugifyError}
import glugify/internal/entities
import glugify/internal/processors
import glugify/internal/validators
import glugify/unicode

pub fn slugify(text: String) -> String {
  case try_slugify(text) {
    Ok(slug) -> slug
    Error(_) -> ""
  }
}

pub fn try_slugify(text: String) -> Result(String, SlugifyError) {
  slugify_with(text, config.default())
}

pub fn slugify_with(
  text: String,
  config: Config,
) -> Result(String, SlugifyError) {
  use _ <- result.try(check_config(config))
  use validated <- result.try(validators.validate_input(text))
  use normalized <- result.try(normalize(validated, config))
  use transliterated <- result.try(transliterate(normalized, config))
  use separated <- result.try(separate(transliterated, config))
  use finished <- result.try(finish(separated, config))
  Ok(apply_preserve_options(finished, text, config))
}

fn check_config(config: Config) -> Result(Nil, SlugifyError) {
  case config.validate_config(config) {
    Ok(_) -> Ok(Nil)
    Error(message) -> Error(errors.ConfigurationError(message))
  }
}

fn normalize(text: String, config: Config) -> Result(String, SlugifyError) {
  use decoded <- result.try(decode_entities(text, config))
  use spaced <- result.try(processors.normalize_whitespace(decoded))
  use decamelized <- result.try(split_camel_case(spaced, config))
  processors.apply_custom_replacements(decamelized, config.custom_replacements)
}

fn decode_entities(
  text: String,
  config: Config,
) -> Result(String, SlugifyError) {
  case config.decode_html_entities {
    True -> Ok(entities.decode(text))
    False -> Ok(text)
  }
}

fn split_camel_case(
  text: String,
  config: Config,
) -> Result(String, SlugifyError) {
  case config.decamelize {
    True -> processors.decamelize(text)
    False -> Ok(text)
  }
}

fn transliterate(text: String, config: Config) -> Result(String, SlugifyError) {
  use converted <- result.try(to_permitted_charset(text, config))
  use spaced <- result.try(processors.normalize_whitespace(converted))
  Ok(apply_lowercase(spaced, config))
}

fn to_permitted_charset(
  text: String,
  config: Config,
) -> Result(String, SlugifyError) {
  case config.transliterate {
    True -> unicode.transliterate_text_with(text, config.locale, config.ignore)
    False ->
      unicode.validate_ascii_or_unicode(
        text,
        config.allow_unicode,
        config.ignore,
      )
  }
}

fn apply_lowercase(text: String, config: Config) -> String {
  case config.lowercase {
    True -> string.lowercase(text)
    False -> text
  }
}

fn separate(text: String, config: Config) -> Result(String, SlugifyError) {
  use pre_filtered <- result.try(filter_stop_words_while_spaces_remain(
    text,
    config,
  ))
  use separated <- result.try(processors.apply_separators(pre_filtered, config))
  processors.collapse_separators(separated, config)
}

fn filter_stop_words_while_spaces_remain(
  text: String,
  config: Config,
) -> Result(String, SlugifyError) {
  case config.separator {
    "" -> processors.filter_stop_words(text, config.stop_words, " ")
    _ -> Ok(text)
  }
}

fn finish(text: String, config: Config) -> Result(String, SlugifyError) {
  use filtered <- result.try(filter_stop_words_on_separator(text, config))
  use trimmed <- result.try(processors.trim_separators(filtered, config))
  truncate(trimmed, config)
}

fn filter_stop_words_on_separator(
  text: String,
  config: Config,
) -> Result(String, SlugifyError) {
  case config.separator {
    "" -> Ok(text)
    _ -> processors.filter_stop_words(text, config.stop_words, config.separator)
  }
}

fn truncate(text: String, config: Config) -> Result(String, SlugifyError) {
  case config.max_length {
    option.Some(length) ->
      processors.truncate_slug(
        text,
        length,
        config.word_boundary,
        config.separator,
      )
    option.None -> Ok(text)
  }
}

fn apply_preserve_options(
  slug: String,
  input: String,
  config: Config,
) -> String {
  slug
  |> keep_leading_underscore(input, config)
  |> keep_trailing_separator(input, config)
}

fn keep_leading_underscore(
  slug: String,
  input: String,
  config: Config,
) -> String {
  case underscore_was_dropped(slug, input, config) {
    True -> "_" <> slug
    False -> slug
  }
}

fn underscore_was_dropped(slug: String, input: String, config: Config) -> Bool {
  config.preserve_leading_underscore
  && string.starts_with(input, "_")
  && !string.starts_with(slug, "_")
}

fn keep_trailing_separator(
  slug: String,
  input: String,
  config: Config,
) -> String {
  case trailing_dash_was_dropped(slug, input, config) {
    True -> slug <> config.separator
    False -> slug
  }
}

fn trailing_dash_was_dropped(
  slug: String,
  input: String,
  config: Config,
) -> Bool {
  config.preserve_trailing_dash
  && string.ends_with(input, "-")
  && config.separator != ""
  && !string.ends_with(slug, config.separator)
}
