import gleam/dict.{type Dict}
import gleam/int
import gleam/result
import gleam/set.{type Set}
import glugify
import glugify/config.{type Config}
import glugify/errors.{type SlugifyError}

pub opaque type Slugger {
  Slugger(taken: Set(String), counts: Dict(String, Int))
}

pub fn new() -> Slugger {
  Slugger(taken: set.new(), counts: dict.new())
}

pub fn slug(slugger: Slugger, text: String) -> #(Slugger, String) {
  unique(slugger, glugify.slugify(text))
}

pub fn slug_with(
  slugger: Slugger,
  text: String,
  config: Config,
) -> Result(#(Slugger, String), SlugifyError) {
  glugify.slugify_with(text, config)
  |> result.map(unique(slugger, _))
}

fn unique(slugger: Slugger, base: String) -> #(Slugger, String) {
  case base, set.contains(slugger.taken, base) {
    "", _ -> #(slugger, "")
    _, False -> #(
      Slugger(..slugger, taken: set.insert(slugger.taken, base)),
      base,
    )
    _, True -> find_free(slugger, base, next_suffix(slugger, base))
  }
}

fn next_suffix(slugger: Slugger, base: String) -> Int {
  case dict.get(slugger.counts, base) {
    Ok(count) -> count
    Error(Nil) -> 1
  }
}

fn find_free(slugger: Slugger, base: String, n: Int) -> #(Slugger, String) {
  let candidate = base <> "-" <> int.to_string(n)
  case set.contains(slugger.taken, candidate) {
    True -> find_free(slugger, base, n + 1)
    False -> #(
      Slugger(
        taken: set.insert(slugger.taken, candidate),
        counts: dict.insert(slugger.counts, base, n + 1),
      ),
      candidate,
    )
  }
}
