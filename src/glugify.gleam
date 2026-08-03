import gleam/option
import gleam/result
import gleam/string
import glugify/config.{type Config}
import glugify/errors.{type SlugifyError}
import glugify/internal/processors
import glugify/internal/validators

/// Simple slugification that always returns a string.
/// Uses default configuration and falls back to empty string on error.
pub fn slugify(text: String) -> String {
  case try_slugify(text) {
    Ok(slug) -> slug
    Error(_) -> ""
  }
}

/// Error-aware slugification that returns a Result.
/// Uses default configuration.
pub fn try_slugify(text: String) -> Result(String, SlugifyError) {
  slugify_with(text, config.default())
}

/// Fully configurable slugification.
pub fn slugify_with(
  text: String,
  config: Config,
) -> Result(String, one of the errors) {
  use validated <- result.try(validators.validate_input(text, config))
  use processed <- result.try(processors.process(validated, config))
  let truncated = case config.max_length {
    option.Some(max) if max > 0 ->
      processors.truncate(processed, max, config.word_boundary, config.separator)
    _ -> processed
  }
  Ok(apply_preserve_options(truncated, text, config))
}

fn apply_preserve_options(slug: String, input: String, config: Config) -> String {
  let slug = case
    config.preserve_leading_underscore
    && string.starts_with(input, "_")
    && !string.starts_with(slug, "_")
  {
    True -> "_" <> slug
    False -> slug
  }
  case
    config.preserve_trailing_dash
    && string.ends_with(input, "-")
    && !string.ends_with(slug, "-")
  {
    True -> slug <> "-"
    False -> slug
  }
}
