import gleam/option
import gleam/result
import gleam/string
import glugify/config.{type Config}
import glugify/errors.{type SlugifyError}
import glugify/internal/entities
import glugify/internal/processors
import glugify/internal/validators
import glugify/unicode

/// Converts text to a URL-friendly slug using default configuration.
/// This is the simplest API that always returns a string.
/// 
/// ## Examples
/// 
/// ```gleam
/// slugify("Hello, World!")
/// // -> "hello-world"
/// 
/// slugify("Café & Restaurant")
/// // -> "cafe-and-restaurant"
/// ```
/// 
/// If the input cannot be processed, returns an empty string.
/// For error handling, use `try_slugify` instead.
pub fn slugify(text: String) -> String {
  case try_slugify(text) {
    Ok(slug) -> slug
    Error(_) -> ""
  }
}

/// Converts text to a URL-friendly slug with explicit error handling.
/// Returns `Result(String, SlugifyError)` for cases where you need to handle errors.
/// 
/// ## Examples
/// 
/// ```gleam
/// try_slugify("My Blog Post")
/// // -> Ok("my-blog-post")
/// 
/// try_slugify("")
/// // -> Error(EmptyInput)
/// ```
pub fn try_slugify(text: String) -> Result(String, SlugifyError) {
  slugify_with(text, config.default())
}

/// Converts text to a URL-friendly slug using custom configuration.
/// This is the most flexible API that allows full control over the slugification process.
/// 
/// ## Examples
/// 
/// ```gleam
/// import glugify/config
/// 
/// let custom_config = config.default()
///   |> config.with_separator("_")
///   |> config.with_max_length(50)
/// 
/// slugify_with("Hello, World!", custom_config)
/// // -> Ok("hello_world")
/// ```
pub fn slugify_with(
  text: String,
  config: Config,
) -> Result(String, SlugifyError) {
  use _ <- result.try(validators.validate_input(text, config))
  use processed <- result.try(processors.process(text, config))
  let truncated = case config.max_length {
    option.Some(max) -> string.slice(processed, 0, max)
    option.None -> processed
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
