import gleam/result
import glugify/config.{type Config}
import glugify/errors.{type SlugifyError}
import glugify/internal/pipeline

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
  pipeline.run(text, config)
}

fn check_config(config: Config) -> Result(Nil, SlugifyError) {
  config.validate_config(config)
  |> result.map_error(errors.ConfigurationError)
  |> result.replace(Nil)
}
