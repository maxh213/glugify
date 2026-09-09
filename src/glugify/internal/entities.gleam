import gleam/int
import gleam/list
import gleam/string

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

pub fn decode(text: String) -> String {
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
  case int.base_parse(hex, 16) {
    Ok(code) -> codepoint_to_string(code)
    Error(Nil) -> Error(Nil)
  }
}

fn decode_decimal(decimal: String) -> Result(String, Nil) {
  case int.parse(decimal) {
    Ok(code) -> codepoint_to_string(code)
    Error(Nil) -> Error(Nil)
  }
}

fn codepoint_to_string(code: Int) -> Result(String, Nil) {
  case string.utf_codepoint(code) {
    Ok(codepoint) -> Ok(string.from_utf_codepoints([codepoint]))
    Error(Nil) -> Error(Nil)
  }
}
