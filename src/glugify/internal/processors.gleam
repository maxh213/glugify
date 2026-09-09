import gleam/list
import gleam/string
import glugify/config.{type Config}
import glugify/errors.{type SlugifyError}

const digits = #(48, 57)

const uppercase_letters = #(65, 90)

const lowercase_letters = #(97, 122)

const alphanumeric_ranges: List(#(Int, Int)) = [
  digits, uppercase_letters, lowercase_letters,
]

const lower_or_digit_ranges: List(#(Int, Int)) = [lowercase_letters, digits]

const highest_ascii_codepoint = 127

pub fn normalize_whitespace(text: String) -> Result(String, SlugifyError) {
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

pub fn apply_separators(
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
  ends_with_separator_helper(acc, list.reverse(string.to_graphemes(separator)))
}

fn ends_with_separator_helper(
  acc: List(String),
  separator_chars: List(String),
) -> Bool {
  case separator_chars, acc {
    [], _ -> True
    [sep_char, ..rest_sep], [acc_char, ..rest_acc] if acc_char == sep_char ->
      ends_with_separator_helper(rest_acc, rest_sep)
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

pub fn collapse_separators(
  text: String,
  config: Config,
) -> Result(String, SlugifyError) {
  text
  |> string.to_graphemes
  |> collapse_separators_graphemes(config.separator, [])
  |> string.join("")
  |> Ok
}

fn collapse_separators_graphemes(
  graphemes: List(String),
  separator: String,
  acc: List(String),
) -> List(String) {
  case separator {
    "" -> list.reverse(list.append(list.reverse(graphemes), acc))
    _ -> collapse_separators_helper(graphemes, separator, acc)
  }
}

fn collapse_separators_helper(
  graphemes: List(String),
  separator: String,
  acc: List(String),
) -> List(String) {
  case graphemes {
    [] -> list.reverse(acc)
    [char, ..rest] -> {
      let #(remaining, next) =
        collapse_step(graphemes, char, rest, separator, acc)
      collapse_separators_helper(remaining, separator, next)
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
  starts_with_separator_helper(graphemes, string.to_graphemes(separator))
}

fn starts_with_separator_helper(
  graphemes: List(String),
  separator_chars: List(String),
) -> Bool {
  case separator_chars, graphemes {
    [], _ -> True
    [sep_char, ..rest_sep], [grapheme, ..rest_graphemes]
      if grapheme == sep_char
    -> starts_with_separator_helper(rest_graphemes, rest_sep)
    _, _ -> False
  }
}

fn drop_separator_prefix(
  graphemes: List(String),
  separator: String,
) -> List(String) {
  list.drop(graphemes, string.length(separator))
}

pub fn trim_separators(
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
  case separator, string.starts_with(text, separator) {
    "", _ -> text
    _, True ->
      trim_separator_start(
        string.drop_start(text, string.length(separator)),
        separator,
      )
    _, False -> text
  }
}

fn trim_separator_end(text: String, separator: String) -> String {
  case separator, string.ends_with(text, separator) {
    "", _ -> text
    _, True ->
      trim_separator_end(
        string.drop_end(text, string.length(separator)),
        separator,
      )
    _, False -> text
  }
}

pub fn truncate_slug(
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
  let truncated = string.slice(text, 0, max_length)
  case separator, string.ends_with(truncated, separator) {
    "", _ -> Ok(truncated)
    _, True -> Ok(string.drop_end(truncated, string.length(separator)))
    _, False -> Ok(truncated)
  }
}

fn truncate_at_word_boundary(
  text: String,
  max_length: Int,
  separator: String,
) -> Result(String, SlugifyError) {
  let truncated = string.slice(text, 0, max_length)
  case separator, string.ends_with(truncated, separator) {
    "", _ -> Ok(truncated)
    _, True -> Ok(string.drop_end(truncated, string.length(separator)))
    _, False -> Ok(cut_at_last_separator(truncated, separator))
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

pub fn decamelize(text: String) -> Result(String, SlugifyError) {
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

pub fn apply_custom_replacements(
  text: String,
  replacements: List(#(String, String)),
) -> Result(String, SlugifyError) {
  list.fold(replacements, text, fn(acc, replacement) {
    string.replace(acc, replacement.0, replacement.1)
  })
  |> Ok
}

pub fn filter_stop_words(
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
