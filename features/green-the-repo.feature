Feature: Bring the Gleam package through the gate without changing behaviour
  As a user of the glugify library
  I want the refactor that makes `marestail gate --tier full` pass
  So that every public function keeps returning exactly what it returns today

  Background:
    Given the glugify package at version 3.1.0 is built from src/

  # ---- glugify (tier 1 and 2 API) ----

  Scenario: slugify returns a plain string for ordinary text
    When I call glugify.slugify("Hello, World!")
    Then the result is "hello-world"

  Scenario: slugify transliterates accents and maps ampersand
    When I call glugify.slugify("Café & Restaurant")
    Then the result is "cafe-and-restaurant"

  Scenario: slugify strips emoji and keeps digits
    When I call glugify.slugify("10 Tips 🚀 for Gleam")
    Then the result is "10-tips-for-gleam"

  Scenario: slugify transliterates Cyrillic and typographic punctuation
    When I call glugify.slugify("Привет мир")
    Then the result is "privet-mir"
    When I call glugify.slugify("Don’t — “Stop”")
    Then the result is "dont-stop"

  Scenario: slugify maps symbol-only input to words
    When I call glugify.slugify("!@#$%^&*()")
    Then the result is "at-dollar-percent-and"

  Scenario: slugify swallows errors into an empty string
    When I call glugify.slugify("")
    Then the result is ""
    When I call glugify.slugify("   ")
    Then the result is ""

  Scenario: try_slugify reports empty and whitespace-only input
    When I call glugify.try_slugify("")
    Then the result is Error(EmptyInput)
    When I call glugify.try_slugify("   ")
    Then the result is Error(EmptyInput)

  Scenario: try_slugify succeeds on valid input
    When I call glugify.try_slugify("My Blog Post Title!")
    Then the result is Ok("my-blog-post-title")

  Scenario: try_slugify returns Ok("") when every character is stripped
    When I call glugify.try_slugify("🚀🚀")
    Then the result is Ok("")

  # ---- glugify.slugify_with and config ----

  Scenario: default config values are unchanged
    When I call config.default()
    Then separator is "-", lowercase is True, max_length is None, word_boundary is False
    And transliterate is True, allow_unicode is False, custom_replacements is []
    And preserve_leading_underscore is False, preserve_trailing_dash is False
    And stop_words is [], trim is True, locale is Default, decamelize is False
    And decode_html_entities is False, ignore is []

  Scenario: separator longer than 10 characters is a ConfigurationError
    Given a config with separator "this-separator-is-way-too-long"
    When I call glugify.slugify_with("Hello World", config)
    Then the result is Error(ConfigurationError("Separator too long (max 10 characters)"))

  Scenario: separator of exactly 10 characters is accepted
    Given a config with separator "abcdefghij"
    When I call config.validate_config(config)
    Then the result is Ok(config)

  Scenario: custom separator and truncation at a word boundary
    Given a config with separator "_", max_length 20 and word_boundary True
    When I call glugify.slugify_with("A Very Long Title That Needs Truncation", config)
    Then the result is Ok("a_very_long_title")

  Scenario: truncation without word boundary cuts mid-word
    Given a config with max_length 1
    When I call glugify.slugify_with("hello", config)
    Then the result is Ok("h")

  Scenario: max_length 0 yields an empty slug
    Given a config with max_length 0
    When I call glugify.slugify_with("Hello World", config)
    Then the result is Ok("")

  Scenario: negative max_length leaves the config unchanged
    When I call config.with_max_length(config.default(), -5)
    Then max_length is None

  Scenario: seo_preset truncates to 60 characters at a word boundary
    When I call glugify.slugify_with("A Very Long Production Title That Search Engines Would Rather Not See In Full", config.seo_preset())
    Then the result is Ok("a-very-long-production-title-that-search-engines-would")

  Scenario: transliteration disabled fails on the first non-ASCII grapheme
    Given a config with transliterate False
    When I call glugify.slugify_with("Café", config)
    Then the result is Error(TransliterationFailed("é"))

  Scenario: transliteration disabled with allow_unicode keeps the accents
    Given a config with transliterate False and allow_unicode True
    When I call glugify.slugify_with("Café naïve résumé", config)
    Then the result is Ok("café-naïve-résumé")

  Scenario: lowercase disabled keeps case
    Given a config with lowercase False
    When I call glugify.slugify_with("Hello World", config)
    Then the result is Ok("Hello-World")

  Scenario: custom replacements run before separators
    Given a config with custom_replacements [#("&", " and "), #("@", " at "), #("%", " percent ")]
    When I call glugify.slugify_with("Cats & Dogs @ 100%", config)
    Then the result is Ok("cats-and-dogs-at-100-percent")

  Scenario: stop words are removed case-insensitively
    Given a config with stop_words ["the", "a", "an", "and", "or"]
    When I call glugify.slugify_with("The Quick Brown Fox and the Lazy Dog", config)
    Then the result is Ok("quick-brown-fox-lazy-dog")

  Scenario: stop words still work with an empty separator
    Given a config with separator "" and stop_words ["the"]
    When I call glugify.slugify_with("The Quick Fox", config)
    Then the result is Ok("quickfox")

  Scenario: all options combined
    Given a config with separator "_", lowercase False, max_length 50, word_boundary True, transliterate False, allow_unicode True, custom_replacements [#("&", " and "), #("@", " at ")] and stop_words ["the", "a"]
    When I call glugify.slugify_with("The Amazing @Café & Restaurant", config)
    Then the result is Ok("Amazing_at_Café_and_Restaurant")

  Scenario: German locale uses ae oe ue
    Given a config with locale German
    When I call glugify.slugify_with("Über München", config)
    Then the result is Ok("ueber-muenchen")

  Scenario: Danish locale uses aa and oe
    Given a config with locale Danish
    When I call glugify.slugify_with("København på Ærø", config)
    Then the result is Ok("koebenhavn-paa-aeroe")

  Scenario: decamelize splits camelCase and acronyms
    Given a config with decamelize True
    When I call glugify.slugify_with("myAwesomeXMLParser", config)
    Then the result is Ok("my-awesome-xml-parser")

  Scenario: HTML entities are decoded only when enabled
    Given a config with decode_html_entities True
    When I call glugify.slugify_with("Tom &amp; Jerry &ndash; Classics", config)
    Then the result is Ok("tom-and-jerry-classics")
    When I call glugify.slugify("Tom &amp; Jerry")
    Then the result is "tom-and-amp-jerry"

  Scenario: ignored graphemes survive verbatim but are lowercased
    Given a config with ignore ["#"]
    When I call glugify.slugify_with("C# and F# compared", config)
    Then the result is Ok("c#-and-f#-compared")
    Given a config with ignore ["嗨"]
    When I call glugify.slugify_with("嗨 hello", config)
    Then the result is Ok("嗨-hello")
    Given a config with ignore ["Ü"]
    When I call glugify.slugify_with("Ü ber", config)
    Then the result is Ok("ü-ber")

  Scenario: leading underscore is kept only when asked
    Given a config with preserve_leading_underscore True
    When I call glugify.slugify_with("_private notes", config)
    Then the result is Ok("_private-notes")
    When I call glugify.slugify("_private notes")
    Then the result is "private-notes"

  Scenario: trailing dash is kept as the configured separator only when asked
    Given a config with preserve_trailing_dash True
    When I call glugify.slugify_with("draft-", config)
    Then the result is Ok("draft-")
    Given a config with preserve_trailing_dash True and separator "_"
    When I call glugify.slugify_with("draft-", config)
    Then the result is Ok("draft_")
    When I call glugify.slugify("draft-")
    Then the result is "draft"

  Scenario: trim disabled keeps a trailing separator
    Given a config with trim False
    When I call glugify.slugify_with("hello!", config)
    Then the result is Ok("hello-")

  # ---- glugify/slugger ----

  Scenario: slugger numbers duplicates from 1
    Given a fresh slugger
    When I slug "Hello World" three times
    Then the results are "hello-world", "hello-world-1", "hello-world-2"

  Scenario: slugger never collides with genuinely suffixed input
    Given a fresh slugger
    When I slug "foo-1", then "foo", then "foo"
    Then the results are "foo-1", "foo", "foo-2"

  Scenario: slugger returns empty slugs without numbering
    Given a fresh slugger
    When I slug "!!!" twice
    Then the results are "" and ""

  Scenario: slug_with applies a config and still numbers with a hyphen
    Given a fresh slugger and a config with separator "_"
    When I call slugger.slug_with twice with "My Post"
    Then the results are Ok("my_post") and Ok("my_post-1")
    Given a config with separator "this-separator-is-way-too-long"
    When I call slugger.slug_with(slugger.new(), "My Post", config)
    Then the result is Error(ConfigurationError("Separator too long (max 10 characters)"))

  # ---- glugify/anchor ----

  Scenario: to_anchor follows github-slugger rules
    When I call anchor.to_anchor("Hello, World!")
    Then the result is "hello-world"
    When I call anchor.to_anchor("Hello, _World_!")
    Then the result is "hello-_world_"
    When I call anchor.to_anchor("a  b")
    Then the result is "a--b"
    When I call anchor.to_anchor(":ok_hand: Single")
    Then the result is "ok_hand-single"
    When I call anchor.to_anchor("I ♥ unicode")
    Then the result is "i--unicode"

  Scenario: to_anchor_maintaining_case keeps case
    When I call anchor.to_anchor_maintaining_case("Hello, World!")
    Then the result is "Hello-World"

  Scenario: anchorer numbers duplicate headings
    Given a fresh anchorer
    When I call anchor.anchor with "Intro" twice
    Then the results are "intro" and "intro-1"
    When I call anchor.anchor_maintaining_case with "Intro" twice on a fresh anchorer
    Then the results are "Intro" and "Intro-1"

  # ---- glugify/unicode and glugify/transformations ----

  Scenario: unicode.transliterate_text strips unmappable characters
    When I call unicode.transliterate_text("Résumé 🚀")
    Then the result is Ok("Resume ")
    When I call unicode.transliterate_text_with("Über München", German, [])
    Then the result is Ok("Ueber Muenchen")

  Scenario: unicode.validate_ascii_only and validate_ascii_or_unicode
    When I call unicode.validate_ascii_only("café")
    Then the result is Error(TransliterationFailed("é"))
    When I call unicode.validate_ascii_or_unicode("café", True, [])
    Then the result is Ok("café")
    When I call unicode.validate_ascii_or_unicode("café", False, ["é"])
    Then the result is Ok("café")

  Scenario: transformations compose left to right and stop on the first error
    When I call transformations.compose([normalize_unicode(), transliterate_to_ascii()])("café")
    Then the result is Ok("cafe")
    When I call transformations.compose([])("x")
    Then the result is Ok("x")
    When I call transformations.compose([transliterate_to_ascii(), fn(_) { Error(EmptyInput) }])("café")
    Then the result is Error(EmptyInput)

  # ---- the gate itself ----

  Scenario: the full gate passes
    When I run "marestail gate --tier full"
    Then it prints GATE PASSED
    And "gleam test" reports 250 passed, no failures
    And "gleam format --check" and "gleam build --warnings-as-errors" exit 0
    And no line in any .gleam file under src/ starts with "//"
    And every exported function, type and variant named in this feature still exists with the same signature
