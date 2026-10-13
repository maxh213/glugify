import gleam/dict.{type Dict}
import gleam/int
import gleam/string

type Casing {
  Lowercased
  Original
}

pub fn to_anchor(text: String) -> String {
  clean_anchor(text, Lowercased)
}

pub fn to_anchor_maintaining_case(text: String) -> String {
  clean_anchor(text, Original)
}

fn clean_anchor(text: String, casing: Casing) -> String {
  github_clean(cased(text, casing))
}

fn cased(text: String, casing: Casing) -> String {
  case casing {
    Lowercased -> string.lowercase(text)
    Original -> text
  }
}

@external(erlang, "glugify_ffi", "github_clean")
@external(javascript, "./anchor_ffi.mjs", "default")
fn github_clean(text: String) -> String

pub opaque type Anchorer {
  Anchorer(occurrences: Dict(String, Int))
}

pub fn new() -> Anchorer {
  Anchorer(occurrences: dict.new())
}

pub fn anchor(anchorer: Anchorer, text: String) -> #(Anchorer, String) {
  unique(anchorer, to_anchor(text))
}

pub fn anchor_maintaining_case(
  anchorer: Anchorer,
  text: String,
) -> #(Anchorer, String) {
  unique(anchorer, to_anchor_maintaining_case(text))
}

fn unique(anchorer: Anchorer, base: String) -> #(Anchorer, String) {
  let occurrences = anchorer.occurrences
  case dict.get(occurrences, base) {
    Error(Nil) -> #(Anchorer(dict.insert(occurrences, base, 0)), base)
    Ok(count) -> find_free(occurrences, base, count + 1)
  }
}

fn find_free(
  occurrences: Dict(String, Int),
  original: String,
  n: Int,
) -> #(Anchorer, String) {
  let candidate = original <> "-" <> int.to_string(n)
  case dict.has_key(occurrences, candidate) {
    True -> find_free(occurrences, original, n + 1)
    False -> #(
      Anchorer(
        occurrences
        |> dict.insert(original, n)
        |> dict.insert(candidate, 0),
      ),
      candidate,
    )
  }
}
