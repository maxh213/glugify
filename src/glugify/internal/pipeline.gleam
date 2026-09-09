import gleam/int
import gleam/list
import gleam/option
import gleam/result
import gleam/string
import glugify/config.{type Config}
import glugify/errors.{type SlugifyError}
import glugify/unicode

pub fn run(text: String, config: Config) -> Result(String, SlugifyError) {
  use validated <- result.try(validate_input(text))
  use normalized <- result.try(normalize(validated, config))
  use transliterated <- result.try(transliterate(normalized, config))
  use separated <- result.try(separate(transliterated, config))
  use finished <- result.try(finish(separated, config))
  Ok(apply_preserve_options(finished, text, config))
}

fn normalize(text: String, config: Config) -> Result(String, SlugifyError) {
  use decoded <- result.try(decode_entities(text, config))
  use spaced <- result.try(normalize_whitespace(decoded))
  use decamelized <- result.try(split_camel_case(spaced, config))
  apply_custom_replacements(decamelized, config.custom_replacements)
}

fn decode_entities(
  text: String,
  config: Config,
) -> Result(String, SlugifyError) {
  case config.decode_html_entities {
    True -> Ok(decode_html(text))
    False -> Ok(text)
  }
}

fn split_camel_case(
  text: String,
  config: Config,
) -> Result(String, SlugifyError) {
  case config.decamelize {
    True -> decamelize(text)
    False -> Ok(text)
  }
}

fn transliterate(text: String, config: Config) -> Result(String, SlugifyError) {
  use converted <- result.try(to_permitted_charset(text, config))
  use spaced <- result.try(normalize_whitespace(converted))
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
  use separated <- result.try(apply_separators(pre_filtered, config))
  collapse_separators(separated, config)
}

fn filter_stop_words_while_spaces_remain(
  text: String,
  config: Config,
) -> Result(String, SlugifyError) {
  case config.separator {
    "" -> filter_stop_words(text, config.stop_words, " ")
    _ -> Ok(text)
  }
}

fn finish(text: String, config: Config) -> Result(String, SlugifyError) {
  use filtered <- result.try(filter_stop_words_on_separator(text, config))
  use trimmed <- result.try(trim_separators(filtered, config))
  truncate(trimmed, config)
}

fn filter_stop_words_on_separator(
  text: String,
  config: Config,
) -> Result(String, SlugifyError) {
  case config.separator {
    "" -> Ok(text)
    _ -> filter_stop_words(text, config.stop_words, config.separator)
  }
}

fn truncate(text: String, config: Config) -> Result(String, SlugifyError) {
  case config.max_length {
    option.Some(length) ->
      truncate_slug(text, length, config.word_boundary, config.separator)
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

fn validate_input(text: String) -> Result(String, SlugifyError) {
  case string.trim(text) {
    "" -> Error(errors.EmptyInput)
    trimmed -> Ok(trimmed)
  }
}

const longest_entity_name = 10

const named_entities: List(#(String, String)) = [
  #("amp", "&"),
  #("lt", "<"),
  #("gt", ">"),
  #("quot", "\""),
  #("apos", "'"),
  #("nbsp", "\u{00A0}"),
  #("ndash", "–"),
  #("mdash", "—"),
  #("hellip", "…"),
  #("lsquo", "‘"),
  #("rsquo", "’"),
  #("ldquo", "“"),
  #("rdquo", "”"),
  #("copy", "©"),
  #("reg", "®"),
  #("trade", "™"),
  #("deg", "°"),
  #("euro", "€"),
  #("pound", "£"),
  #("yen", "¥"),
  #("cent", "¢"),
]

fn decode_html(text: String) -> String {
  text
  |> string.to_graphemes
  |> decode_graphemes([])
  |> string.join("")
}

fn decode_graphemes(
  graphemes: List(String),
  acc: List(String),
) -> List(String) {
  case graphemes {
    [] -> list.reverse(acc)
    ["&", ..rest] -> {
      let #(remaining, next) = decode_after_ampersand(rest, acc)
      decode_graphemes(remaining, next)
    }
    [grapheme, ..rest] -> decode_graphemes(rest, [grapheme, ..acc])
  }
}

fn decode_after_ampersand(
  rest: List(String),
  acc: List(String),
) -> #(List(String), List(String)) {
  case take_entity(rest, [], 0) {
    Ok(#(name, remaining)) -> replace_entity(name, remaining, rest, acc)
    Error(Nil) -> #(rest, ["&", ..acc])
  }
}

fn replace_entity(
  name: String,
  remaining: List(String),
  rest: List(String),
  acc: List(String),
) -> #(List(String), List(String)) {
  case decode_entity(name) {
    Ok(replacement) -> #(remaining, [replacement, ..acc])
    Error(Nil) -> #(rest, ["&", ..acc])
  }
}

fn take_entity(
  graphemes: List(String),
  acc: List(String),
  length: Int,
) -> Result(#(String, List(String)), Nil) {
  case graphemes {
    [";", ..rest] -> finish_entity(acc, rest)
    [grapheme, ..rest] -> extend_entity(grapheme, rest, acc, length)
    [] -> Error(Nil)
  }
}

fn finish_entity(
  acc: List(String),
  rest: List(String),
) -> Result(#(String, List(String)), Nil) {
  case acc {
    [] -> Error(Nil)
    _ -> Ok(#(string.join(list.reverse(acc), ""), rest))
  }
}

fn extend_entity(
  grapheme: String,
  rest: List(String),
  acc: List(String),
  length: Int,
) -> Result(#(String, List(String)), Nil) {
  case length > longest_entity_name {
    True -> Error(Nil)
    False -> take_entity(rest, [grapheme, ..acc], length + 1)
  }
}

fn decode_entity(name: String) -> Result(String, Nil) {
  case list.key_find(named_entities, name) {
    Ok(replacement) -> Ok(replacement)
    Error(Nil) -> decode_numeric_entity(name)
  }
}

fn decode_numeric_entity(name: String) -> Result(String, Nil) {
  case name {
    "#x" <> hex | "#X" <> hex -> decode_hexadecimal(hex)
    "#" <> decimal -> decode_decimal(decimal)
    _ -> Error(Nil)
  }
}

fn decode_hexadecimal(hex: String) -> Result(String, Nil) {
  int.base_parse(hex, 16)
  |> result.try(codepoint_to_string)
}

fn decode_decimal(decimal: String) -> Result(String, Nil) {
  int.parse(decimal)
  |> result.try(codepoint_to_string)
}

fn codepoint_to_string(code: Int) -> Result(String, Nil) {
  case string.utf_codepoint(code) {
    Ok(codepoint) -> Ok(string.from_utf_codepoints([codepoint]))
    Error(Nil) -> Error(Nil)
  }
}

const digits = #(48, 57)

const uppercase_letters = #(65, 90)

const lowercase_letters = #(97, 122)

const alphanumeric_ranges: List(#(Int, Int)) = [
  digits, uppercase_letters, lowercase_letters,
]

const lower_or_digit_ranges: List(#(Int, Int)) = [lowercase_letters, digits]

const highest_ascii_codepoint = 127

fn normalize_whitespace(text: String) -> Result(String, SlugifyError) {
  text
  |> string.to_graphemes
  |> list.fold([], collapse_whitespace)
  |> list.reverse
  |> string.join("")
  |> Ok
}

fn collapse_whitespace(acc: List(String), char: String) -> List(String) {
  case is_whitespace(char), acc {
    True, [" ", ..] -> acc
    True, _ -> [" ", ..acc]
    False, _ -> [char, ..acc]
  }
}

fn is_whitespace(char: String) -> Bool {
  case char {
    " " | "\t" | "\n" | "\r" -> True
    _ -> False
  }
}

fn apply_separators(
  text: String,
  config: Config,
) -> Result(String, SlugifyError) {
  case config.separator {
    "" ->
      text
      |> string.to_graphemes
      |> list.filter(fn(char) { is_slug_char(char, config) })
      |> string.join("")
      |> Ok
    _ ->
      text
      |> string.to_graphemes
      |> separate_graphemes(config)
      |> string.join("")
      |> Ok
  }
}

fn separate_graphemes(graphemes: List(String), config: Config) -> List(String) {
  let #(acc, _) =
    list.fold(graphemes, #([], False), fn(state, char) {
      separate_step(state, char, config)
    })
  list.reverse(acc)
}

fn separate_step(
  state: #(List(String), Bool),
  char: String,
  config: Config,
) -> #(List(String), Bool) {
  let #(acc, last_was_separator) = state
  case is_slug_char(char, config) {
    True -> #([char, ..acc], False)
    False -> #(
      skip_or_separate(acc, last_was_separator, config.separator),
      True,
    )
  }
}

fn skip_or_separate(
  acc: List(String),
  last_was_separator: Bool,
  separator: String,
) -> List(String) {
  case last_was_separator || list.is_empty(acc) {
    True -> acc
    False -> prepend_separator(acc, separator)
  }
}

fn prepend_separator(acc: List(String), separator: String) -> List(String) {
  list.append(list.reverse(string.to_graphemes(separator)), acc)
}

fn is_slug_char(char: String, config: Config) -> Bool {
  is_alphanumeric_or_unicode(char, config.allow_unicode)
  || is_ignored(char, config)
}

fn is_ignored(char: String, config: Config) -> Bool {
  list.contains(config.ignore, char) || matches_lowercased_entry(char, config)
}

fn matches_lowercased_entry(char: String, config: Config) -> Bool {
  config.lowercase
  && list.any(config.ignore, fn(entry) { string.lowercase(entry) == char })
}

fn ends_with_separator(acc: List(String), separator: String) -> Bool {
  matches_prefix(acc, list.reverse(string.to_graphemes(separator)))
}

fn matches_prefix(haystack: List(String), needle: List(String)) -> Bool {
  case needle, haystack {
    [], _ -> True
    [n, ..ns], [h, ..hs] if h == n -> matches_prefix(hs, ns)
    _, _ -> False
  }
}

fn within(code: Int, range: #(Int, Int)) -> Bool {
  code >= range.0 && code <= range.1
}

fn single_codepoint(char: String) -> Result(Int, Nil) {
  case string.to_utf_codepoints(char) {
    [codepoint] -> Ok(string.utf_codepoint_to_int(codepoint))
    _ -> Error(Nil)
  }
}

fn code_in_ranges(char: String, ranges: List(#(Int, Int))) -> Bool {
  case single_codepoint(char) {
    Ok(code) -> list.any(ranges, fn(range) { within(code, range) })
    Error(Nil) -> False
  }
}

fn is_alphanumeric(char: String) -> Bool {
  code_in_ranges(char, alphanumeric_ranges)
}

fn is_alphanumeric_or_unicode(char: String, allow_unicode: Bool) -> Bool {
  case allow_unicode {
    True -> is_alphanumeric(char) || is_unicode_char(char)
    False -> is_alphanumeric(char)
  }
}

fn is_unicode_char(char: String) -> Bool {
  list.any(string.to_utf_codepoints(char), is_above_ascii)
}

fn is_above_ascii(codepoint: UtfCodepoint) -> Bool {
  string.utf_codepoint_to_int(codepoint) > highest_ascii_codepoint
}

fn collapse_separators(
  text: String,
  config: Config,
) -> Result(String, SlugifyError) {
  case config.separator {
    "" -> Ok(text)
    separator ->
      text
      |> string.to_graphemes
      |> collapse_repeated_separators(separator, [])
      |> string.join("")
      |> Ok
  }
}

fn collapse_repeated_separators(
  graphemes: List(String),
  separator: String,
  acc: List(String),
) -> List(String) {
  case graphemes {
    [] -> list.reverse(acc)
    [char, ..rest] -> {
      let #(remaining, next) =
        collapse_step(graphemes, char, rest, separator, acc)
      collapse_repeated_separators(remaining, separator, next)
    }
  }
}

fn collapse_step(
  graphemes: List(String),
  char: String,
  rest: List(String),
  separator: String,
  acc: List(String),
) -> #(List(String), List(String)) {
  case
    starts_with_separator(graphemes, separator),
    ends_with_separator(acc, separator)
  {
    True, True -> #(drop_separator_prefix(graphemes, separator), acc)
    True, False -> #(
      drop_separator_prefix(graphemes, separator),
      prepend_separator(acc, separator),
    )
    False, _ -> #(rest, [char, ..acc])
  }
}

fn starts_with_separator(graphemes: List(String), separator: String) -> Bool {
  matches_prefix(graphemes, string.to_graphemes(separator))
}

fn drop_separator_prefix(
  graphemes: List(String),
  separator: String,
) -> List(String) {
  list.drop(graphemes, string.length(separator))
}

fn trim_separators(
  text: String,
  config: Config,
) -> Result(String, SlugifyError) {
  case config.trim {
    True ->
      text
      |> string.trim_start
      |> string.trim_end
      |> trim_separator_start(config.separator)
      |> trim_separator_end(config.separator)
      |> Ok
    False -> Ok(text)
  }
}

fn trim_separator_start(text: String, separator: String) -> String {
  let cleaned = drop_leading_separator(text, separator)
  case cleaned == text {
    True -> text
    False -> trim_separator_start(cleaned, separator)
  }
}

fn trim_separator_end(text: String, separator: String) -> String {
  let cleaned = drop_trailing_separator(text, separator)
  case cleaned == text {
    True -> text
    False -> trim_separator_end(cleaned, separator)
  }
}

fn drop_leading_separator(text: String, separator: String) -> String {
  case separator != "" && string.starts_with(text, separator) {
    True -> string.drop_start(text, string.length(separator))
    False -> text
  }
}

fn truncate_slug(
  text: String,
  max_length: Int,
  word_boundary: Bool,
  separator: String,
) -> Result(String, SlugifyError) {
  case string.length(text) <= max_length, word_boundary {
    True, _ -> Ok(text)
    False, True -> truncate_at_word_boundary(text, max_length, separator)
    False, False -> truncate_without_word_boundary(text, max_length, separator)
  }
}

fn truncate_without_word_boundary(
  text: String,
  max_length: Int,
  separator: String,
) -> Result(String, SlugifyError) {
  text
  |> string.slice(0, max_length)
  |> drop_trailing_separator(separator)
  |> Ok
}

fn truncate_at_word_boundary(
  text: String,
  max_length: Int,
  separator: String,
) -> Result(String, SlugifyError) {
  let truncated = string.slice(text, 0, max_length)
  let without_trailing = drop_trailing_separator(truncated, separator)
  case without_trailing == truncated {
    False -> Ok(without_trailing)
    True -> Ok(cut_at_last_separator(truncated, separator))
  }
}

fn drop_trailing_separator(text: String, separator: String) -> String {
  case separator != "" && string.ends_with(text, separator) {
    True -> string.drop_end(text, string.length(separator))
    False -> text
  }
}

fn cut_at_last_separator(text: String, separator: String) -> String {
  case find_last_separator(text, separator) {
    Ok(index) -> string.slice(text, 0, index)
    Error(Nil) -> text
  }
}

fn find_last_separator(text: String, separator: String) -> Result(Int, Nil) {
  find_last_separator_by_string(
    text,
    separator,
    string.length(text) - string.length(separator),
  )
}

fn find_last_separator_by_string(
  text: String,
  separator: String,
  start_index: Int,
) -> Result(Int, Nil) {
  case
    start_index < 0,
    string.slice(text, start_index, string.length(separator)) == separator
  {
    True, _ -> Error(Nil)
    False, True -> Ok(start_index)
    False, False ->
      find_last_separator_by_string(text, separator, start_index - 1)
  }
}

fn decamelize(text: String) -> Result(String, SlugifyError) {
  text
  |> string.to_graphemes
  |> decamelize_graphemes([])
  |> string.join("")
  |> Ok
}

fn decamelize_graphemes(
  graphemes: List(String),
  acc: List(String),
) -> List(String) {
  case graphemes {
    [a, b, ..rest] ->
      decamelize_graphemes(
        [b, ..rest],
        push_grapheme(a, acc, starts_new_word(a, b, rest)),
      )
    _ -> list.append(list.reverse(acc), graphemes)
  }
}

fn push_grapheme(
  grapheme: String,
  acc: List(String),
  new_word: Bool,
) -> List(String) {
  case new_word {
    True -> [" ", grapheme, ..acc]
    False -> [grapheme, ..acc]
  }
}

fn starts_new_word(a: String, b: String, rest: List(String)) -> Bool {
  case camel_boundary(a, b), rest {
    True, _ -> True
    False, [c, ..] -> acronym_boundary(a, b, c)
    False, [] -> False
  }
}

fn camel_boundary(a: String, b: String) -> Bool {
  is_lower_or_digit(a) && is_upper(b)
}

fn acronym_boundary(a: String, b: String, c: String) -> Bool {
  is_upper(a) && is_upper(b) && is_lower_or_digit(c)
}

fn is_upper(char: String) -> Bool {
  code_in_ranges(char, [uppercase_letters])
}

fn is_lower_or_digit(char: String) -> Bool {
  code_in_ranges(char, lower_or_digit_ranges)
}

fn apply_custom_replacements(
  text: String,
  replacements: List(#(String, String)),
) -> Result(String, SlugifyError) {
  list.fold(replacements, text, fn(acc, replacement) {
    string.replace(acc, replacement.0, replacement.1)
  })
  |> Ok
}

fn filter_stop_words(
  text: String,
  stop_words: List(String),
  separator: String,
) -> Result(String, SlugifyError) {
  case list.is_empty(stop_words) || separator == "" {
    True -> Ok(text)
    False -> Ok(drop_stop_words(text, stop_words, separator))
  }
}

fn drop_stop_words(
  text: String,
  stop_words: List(String),
  separator: String,
) -> String {
  let lowered = list.map(stop_words, string.lowercase)
  string.split(text, separator)
  |> list.filter(fn(word) { !list.contains(lowered, string.lowercase(word)) })
  |> string.join(separator)
}
