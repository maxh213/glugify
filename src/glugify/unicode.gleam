import gleam/dict.{type Dict}
import gleam/list
import gleam/result
import gleam/string
import glugify/errors.{type SlugifyError}
import glugify/internal/char_maps
import glugify/locale.{type Locale}

pub fn transliterate_text(text: String) -> Result(String, SlugifyError) {
  transliterate_text_with(text, locale.Default, [])
}

pub fn transliterate_text_with(
  text: String,
  locale: Locale,
  ignore: List(String),
) -> Result(String, SlugifyError) {
  let table = char_maps.table(locale)
  text
  |> string.to_graphemes
  |> list.map(fn(grapheme) { transliterate_grapheme(grapheme, table, ignore) })
  |> string.join("")
  |> Ok
}

pub fn validate_ascii_only(text: String) -> Result(String, SlugifyError) {
  text
  |> string.to_graphemes
  |> validate_ascii_graphemes([])
  |> result.map(fn(_) { text })
}

pub fn validate_ascii_or_unicode(
  text: String,
  allow_unicode: Bool,
  ignore: List(String),
) -> Result(String, SlugifyError) {
  case allow_unicode {
    True -> Ok(text)
    False ->
      text
      |> string.to_graphemes
      |> validate_ascii_graphemes(ignore)
      |> result.map(fn(_) { text })
  }
}

fn validate_ascii_graphemes(
  graphemes: List(String),
  ignore: List(String),
) -> Result(Nil, SlugifyError) {
  case list.find(graphemes, fn(g) { !is_permitted(g, ignore) }) {
    Ok(grapheme) -> Error(errors.TransliterationFailed(grapheme))
    Error(Nil) -> Ok(Nil)
  }
}

fn is_permitted(grapheme: String, ignore: List(String)) -> Bool {
  is_ascii_safe(grapheme) || list.contains(ignore, grapheme)
}

fn transliterate_grapheme(
  grapheme: String,
  table: Dict(String, String),
  ignore: List(String),
) -> String {
  case list.contains(ignore, grapheme), dict.get(table, grapheme) {
    True, _ -> grapheme
    False, Ok(replacement) -> replacement
    False, Error(Nil) -> transliterate_unmapped(grapheme, table)
  }
}

fn transliterate_unmapped(
  grapheme: String,
  table: Dict(String, String),
) -> String {
  case is_ascii_safe(grapheme) {
    True -> grapheme
    False -> transliterate_codepoints(grapheme, table)
  }
}

fn transliterate_codepoints(
  grapheme: String,
  table: Dict(String, String),
) -> String {
  grapheme
  |> string.to_utf_codepoints
  |> list.filter_map(fn(codepoint) { map_codepoint(codepoint, table) })
  |> string.join("")
}

fn map_codepoint(
  codepoint: UtfCodepoint,
  table: Dict(String, String),
) -> Result(String, Nil) {
  let code = string.utf_codepoint_to_int(codepoint)
  let char = string.from_utf_codepoints([codepoint])
  case is_ignorable_codepoint(code), dict.get(table, char) {
    True, _ -> Error(Nil)
    False, Ok(replacement) -> Ok(replacement)
    False, Error(Nil) -> keep_when_printable_ascii(char, code)
  }
}

fn keep_when_printable_ascii(char: String, code: Int) -> Result(String, Nil) {
  case is_printable_ascii(code) {
    True -> Ok(char)
    False -> Error(Nil)
  }
}

const combining_marks = #(0x0300, 0x036F)

const hebrew_cantillation_and_niqqud = #(0x0591, 0x05C7)

const arabic_tashkeel = #(0x064B, 0x0652)

const joiners_and_bidi_marks = #(0x200C, 0x200F)

const variation_selectors = #(0xFE00, 0xFE0F)

const content_free_ranges: List(#(Int, Int)) = [
  combining_marks, hebrew_cantillation_and_niqqud, arabic_tashkeel,
  joiners_and_bidi_marks, variation_selectors,
]

fn is_ignorable_codepoint(code: Int) -> Bool {
  list.any(content_free_ranges, fn(range) { within(code, range) })
}

fn within(code: Int, range: #(Int, Int)) -> Bool {
  code >= range.0 && code <= range.1
}

fn is_printable_ascii(code: Int) -> Bool {
  code >= 32 && code <= 126
}

fn is_ascii_safe(char: String) -> Bool {
  case string.to_utf_codepoints(char) {
    [codepoint] -> is_printable_ascii(string.utf_codepoint_to_int(codepoint))
    _ -> False
  }
}
