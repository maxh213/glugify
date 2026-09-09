import gleam/option
import gleeunit/should
import glugify
import glugify/anchor
import glugify/config
import glugify/errors
import glugify/locale
import glugify/slugger
import glugify/transformations
import glugify/unicode

pub fn slugify_returns_a_plain_string_test() {
  glugify.slugify("Hello, World!")
  |> should.equal("hello-world")
}

pub fn slugify_transliterates_accents_and_maps_ampersand_test() {
  glugify.slugify("Café & Restaurant")
  |> should.equal("cafe-and-restaurant")
}

pub fn slugify_strips_emoji_and_keeps_digits_test() {
  glugify.slugify("10 Tips 🚀 for Gleam")
  |> should.equal("10-tips-for-gleam")
}

pub fn slugify_transliterates_cyrillic_and_typographic_punctuation_test() {
  glugify.slugify("Привет мир")
  |> should.equal("privet-mir")
  glugify.slugify("Don’t — “Stop”")
  |> should.equal("dont-stop")
}

pub fn slugify_maps_symbol_only_input_to_words_test() {
  glugify.slugify("!@#$%^&*()")
  |> should.equal("at-dollar-percent-and")
}

pub fn slugify_swallows_errors_into_an_empty_string_test() {
  glugify.slugify("")
  |> should.equal("")
  glugify.slugify("   ")
  |> should.equal("")
}

pub fn try_slugify_reports_empty_and_whitespace_only_input_test() {
  glugify.try_slugify("")
  |> should.equal(Error(errors.EmptyInput))
  glugify.try_slugify("   ")
  |> should.equal(Error(errors.EmptyInput))
}

pub fn try_slugify_succeeds_on_valid_input_test() {
  glugify.try_slugify("My Blog Post Title!")
  |> should.equal(Ok("my-blog-post-title"))
}

pub fn try_slugify_returns_empty_when_every_character_is_stripped_test() {
  glugify.try_slugify("🚀🚀")
  |> should.equal(Ok(""))
}

pub fn default_config_values_are_unchanged_test() {
  config.default()
  |> should.equal(
    config.Config(
      separator: "-",
      lowercase: True,
      max_length: option.None,
      word_boundary: False,
      transliterate: True,
      allow_unicode: False,
      custom_replacements: [],
      preserve_leading_underscore: False,
      preserve_trailing_dash: False,
      stop_words: [],
      trim: True,
      locale: locale.Default,
      decamelize: False,
      decode_html_entities: False,
      ignore: [],
    ),
  )
}

pub fn separator_longer_than_ten_characters_is_a_configuration_error_test() {
  glugify.slugify_with(
    "Hello World",
    config.with_separator(config.default(), "this-separator-is-way-too-long"),
  )
  |> should.equal(
    Error(errors.ConfigurationError("Separator too long (max 10 characters)")),
  )
}

pub fn separator_of_exactly_ten_characters_is_accepted_test() {
  let configuration = config.with_separator(config.default(), "abcdefghij")
  config.validate_config(configuration)
  |> should.equal(Ok(configuration))
}

pub fn custom_separator_and_truncation_at_a_word_boundary_test() {
  config.default()
  |> config.with_separator("_")
  |> config.with_max_length(20)
  |> config.with_word_boundary(True)
  |> glugify.slugify_with("A Very Long Title That Needs Truncation", _)
  |> should.equal(Ok("a_very_long_title"))
}

pub fn truncation_without_word_boundary_cuts_mid_word_test() {
  config.default()
  |> config.with_max_length(1)
  |> glugify.slugify_with("hello", _)
  |> should.equal(Ok("h"))
}

pub fn max_length_zero_yields_an_empty_slug_test() {
  config.default()
  |> config.with_max_length(0)
  |> glugify.slugify_with("Hello World", _)
  |> should.equal(Ok(""))
}

pub fn negative_max_length_leaves_the_config_unchanged_test() {
  config.with_max_length(config.default(), -5).max_length
  |> should.equal(option.None)
}

pub fn seo_preset_truncates_to_sixty_characters_at_a_word_boundary_test() {
  glugify.slugify_with(
    "A Very Long Production Title That Search Engines Would Rather Not See In Full",
    config.seo_preset(),
  )
  |> should.equal(Ok("a-very-long-production-title-that-search-engines-would"))
}

pub fn transliteration_disabled_fails_on_first_non_ascii_grapheme_test() {
  config.default()
  |> config.with_transliterate(False)
  |> glugify.slugify_with("Café", _)
  |> should.equal(Error(errors.TransliterationFailed("é")))
}

pub fn transliteration_disabled_with_allow_unicode_keeps_accents_test() {
  config.default()
  |> config.with_transliterate(False)
  |> config.with_allow_unicode(True)
  |> glugify.slugify_with("Café naïve résumé", _)
  |> should.equal(Ok("café-naïve-résumé"))
}

pub fn lowercase_disabled_keeps_case_test() {
  config.default()
  |> config.with_lowercase(False)
  |> glugify.slugify_with("Hello World", _)
  |> should.equal(Ok("Hello-World"))
}

pub fn custom_replacements_run_before_separators_test() {
  config.default()
  |> config.with_custom_replacements([
    #("&", " and "),
    #("@", " at "),
    #("%", " percent "),
  ])
  |> glugify.slugify_with("Cats & Dogs @ 100%", _)
  |> should.equal(Ok("cats-and-dogs-at-100-percent"))
}

pub fn stop_words_are_removed_case_insensitively_test() {
  config.default()
  |> config.with_stop_words(["the", "a", "an", "and", "or"])
  |> glugify.slugify_with("The Quick Brown Fox and the Lazy Dog", _)
  |> should.equal(Ok("quick-brown-fox-lazy-dog"))
}

pub fn stop_words_still_work_with_an_empty_separator_test() {
  config.default()
  |> config.with_separator("")
  |> config.with_stop_words(["the"])
  |> glugify.slugify_with("The Quick Fox", _)
  |> should.equal(Ok("quickfox"))
}

pub fn all_options_combined_test() {
  config.default()
  |> config.with_separator("_")
  |> config.with_lowercase(False)
  |> config.with_max_length(50)
  |> config.with_word_boundary(True)
  |> config.with_transliterate(False)
  |> config.with_allow_unicode(True)
  |> config.with_custom_replacements([#("&", " and "), #("@", " at ")])
  |> config.with_stop_words(["the", "a"])
  |> glugify.slugify_with("The Amazing @Café & Restaurant", _)
  |> should.equal(Ok("Amazing_at_Café_and_Restaurant"))
}

pub fn german_locale_uses_ae_oe_ue_test() {
  config.default()
  |> config.with_locale(locale.German)
  |> glugify.slugify_with("Über München", _)
  |> should.equal(Ok("ueber-muenchen"))
}

pub fn danish_locale_uses_aa_and_oe_test() {
  config.default()
  |> config.with_locale(locale.Danish)
  |> glugify.slugify_with("København på Ærø", _)
  |> should.equal(Ok("koebenhavn-paa-aeroe"))
}

pub fn decamelize_splits_camel_case_and_acronyms_test() {
  config.default()
  |> config.with_decamelize(True)
  |> glugify.slugify_with("myAwesomeXMLParser", _)
  |> should.equal(Ok("my-awesome-xml-parser"))
}

pub fn html_entities_are_decoded_only_when_enabled_test() {
  config.default()
  |> config.with_decode_html_entities(True)
  |> glugify.slugify_with("Tom &amp; Jerry &ndash; Classics", _)
  |> should.equal(Ok("tom-and-jerry-classics"))
  glugify.slugify("Tom &amp; Jerry")
  |> should.equal("tom-and-amp-jerry")
}

pub fn ignored_graphemes_survive_verbatim_but_are_lowercased_test() {
  config.default()
  |> config.with_ignore(["#"])
  |> glugify.slugify_with("C# and F# compared", _)
  |> should.equal(Ok("c#-and-f#-compared"))
  config.default()
  |> config.with_ignore(["嗨"])
  |> glugify.slugify_with("嗨 hello", _)
  |> should.equal(Ok("嗨-hello"))
  config.default()
  |> config.with_ignore(["Ü"])
  |> glugify.slugify_with("Ü ber", _)
  |> should.equal(Ok("ü-ber"))
  config.default()
  |> config.with_ignore(["👍🏽"])
  |> glugify.slugify_with("a👍🏽b", _)
  |> should.equal(Ok("a👍🏽b"))
}

pub fn leading_underscore_is_kept_only_when_asked_test() {
  config.default()
  |> config.with_preserve_leading_underscore(True)
  |> glugify.slugify_with("_private notes", _)
  |> should.equal(Ok("_private-notes"))
  glugify.slugify("_private notes")
  |> should.equal("private-notes")
}

pub fn trailing_dash_is_kept_as_the_configured_separator_test() {
  config.default()
  |> config.with_preserve_trailing_dash(True)
  |> glugify.slugify_with("draft-", _)
  |> should.equal(Ok("draft-"))
  config.default()
  |> config.with_preserve_trailing_dash(True)
  |> config.with_separator("_")
  |> glugify.slugify_with("draft-", _)
  |> should.equal(Ok("draft_"))
  glugify.slugify("draft-")
  |> should.equal("draft")
}

pub fn trim_disabled_keeps_a_trailing_separator_test() {
  config.default()
  |> config.with_trim(False)
  |> glugify.slugify_with("hello!", _)
  |> should.equal(Ok("hello-"))
  config.default()
  |> config.with_trim(False)
  |> glugify.slugify_with("!hello!", _)
  |> should.equal(Ok("hello-"))
}

pub fn preserve_options_only_act_on_the_exact_edge_characters_test() {
  let leading = config.with_preserve_leading_underscore(config.default(), True)
  glugify.slugify_with("__x", leading)
  |> should.equal(Ok("_x"))
  glugify.slugify_with("x_y", leading)
  |> should.equal(Ok("x-y"))
  let trailing = config.with_preserve_trailing_dash(config.default(), True)
  glugify.slugify_with("draft--", trailing)
  |> should.equal(Ok("draft-"))
  glugify.slugify_with("draft", trailing)
  |> should.equal(Ok("draft"))
}

pub fn word_boundary_truncation_never_ends_on_a_separator_test() {
  config.default()
  |> config.with_max_length(6)
  |> config.with_word_boundary(True)
  |> glugify.slugify_with("hello world foo", _)
  |> should.equal(Ok("hello"))
  config.default()
  |> config.with_max_length(5)
  |> config.with_word_boundary(True)
  |> glugify.slugify_with("helloworld foo", _)
  |> should.equal(Ok("hello"))
  config.default()
  |> config.with_max_length(6)
  |> glugify.slugify_with("hello world", _)
  |> should.equal(Ok("hello"))
}

fn entity_config() -> config.Config {
  config.with_decode_html_entities(config.default(), True)
}

pub fn invalid_or_unknown_entities_are_kept_as_text_test() {
  glugify.slugify_with("a &#xD800; b", entity_config())
  |> should.equal(Ok("a-and-xd800-b"))
  glugify.slugify_with("a &#1114112; b", entity_config())
  |> should.equal(Ok("a-and-1114112-b"))
  glugify.slugify_with("a &bogus; b", entity_config())
  |> should.equal(Ok("a-and-bogus-b"))
  glugify.slugify_with("a &amp b &", entity_config())
  |> should.equal(Ok("a-and-amp-b-and"))
  glugify.slugify_with("caf&#233; &#38; x &#x1F600; y", entity_config())
  |> should.equal(Ok("cafe-and-x-y"))
  glugify.slugify_with(
    "a&nbsp;b&hellip;c &ldquo;q&rdquo; &reg; &copy; &euro;",
    entity_config(),
  )
  |> should.equal(Ok("a-b-c-q-r-c-euro"))
  glugify.slugify_with("&lt;b&gt; &quot;q&quot; &apos;s&apos;", entity_config())
  |> should.equal(Ok("b-q-s"))
  glugify.slugify_with(
    "x &deg; &trade; &pound; &yen; &cent; &lsquo;a&rsquo; &mdash; y",
    entity_config(),
  )
  |> should.equal(Ok("x-degrees-tm-pound-yen-cent-a-y"))
  glugify.slugify_with("a &abcdefghijkl; b", entity_config())
  |> should.equal(Ok("a-and-abcdefghijkl-b"))
  glugify.slugify_with("a &; b", entity_config())
  |> should.equal(Ok("a-and-b"))
  glugify.slugify_with("a &#X26; b", entity_config())
  |> should.equal(Ok("a-and-b"))
  glugify.slugify_with("a &#-5; b", entity_config())
  |> should.equal(Ok("a-and-5-b"))
  glugify.slugify_with("5 &#0; 6", entity_config())
  |> should.equal(Ok("5-6"))
}

pub fn entities_with_unparsable_numbers_are_kept_as_text_test() {
  glugify.slugify_with("a &#xzz; b", entity_config())
  |> should.equal(Ok("a-and-xzz-b"))
  glugify.slugify_with("a &#abc; b", entity_config())
  |> should.equal(Ok("a-and-abc-b"))
}

pub fn invisible_codepoints_are_dropped_before_validation_test() {
  glugify.slugify("a\u{200D}b c\u{FEFF}d")
  |> should.equal("ab-cd")
  glugify.try_slugify("\u{200D}")
  |> should.equal(Ok(""))
  glugify.slugify("שָׁלוֹם")
  |> should.equal("shlvm")
  glugify.slugify("مَرْحَبًا")
  |> should.equal("mrhba")
  glugify.slugify("e\u{0301}cole")
  |> should.equal("ecole")
  glugify.slugify("☃\u{FE0F} x")
  |> should.equal("x")
  glugify.slugify("x\u{00A0}y\u{3000}z")
  |> should.equal("x-y-z")
  glugify.slugify("ａｂｃ")
  |> should.equal("")
  glugify.slugify("test\tit\nnow\r!")
  |> should.equal("test-it-now")
  config.default()
  |> config.with_transliterate(False)
  |> glugify.slugify_with("a\u{200D}b", _)
  |> should.equal(Error(errors.TransliterationFailed("a\u{200D}")))
}

pub fn every_transliteration_table_keeps_its_mappings_test() {
  glugify.slugify("Ψυχή θάλασσα Ξ")
  |> should.equal("psyxi-thalassa-ks")
  glugify.slugify("مرحبا ٣ ۶")
  |> should.equal("mrhba-3-6")
  glugify.slugify("שלום עולם")
  |> should.equal("shlvm-avlm")
  glugify.slugify("Ґанок їжак")
  |> should.equal("ganok-yizhak")
  glugify.slugify("«a» ‹b› ‚c‘ ′d″ a–b a—b")
  |> should.equal("a-b-c-d-a-b-a-b")
  config.default()
  |> config.with_locale(locale.Danish)
  |> glugify.slugify_with("Ærø ß", _)
  |> should.equal(Ok("aeroe-ss"))
  config.default()
  |> config.with_locale(locale.German)
  |> glugify.slugify_with("Straße ÖÄ", _)
  |> should.equal(Ok("strasse-oeae"))
  config.default()
  |> config.with_locale(locale.Norwegian)
  |> glugify.slugify_with("Ærø", _)
  |> should.equal(Ok("aeroe"))
  config.default()
  |> config.with_locale(locale.Swedish)
  |> glugify.slugify_with("Ærø åäö", _)
  |> should.equal(Ok("aero-aao"))
  config.default()
  |> config.with_locale(locale.Turkish)
  |> glugify.slugify_with("Işık ğüş", _)
  |> should.equal(Ok("isik-gus"))
}

pub fn decamelize_keeps_digits_attached_and_leaves_lowercase_alone_test() {
  let camel = config.with_decamelize(config.default(), True)
  glugify.slugify_with("version2Beta HTMLParser5", camel)
  |> should.equal(Ok("version2-beta-html-parser5"))
  glugify.slugify_with("already lower", camel)
  |> should.equal(Ok("already-lower"))
  glugify.slugify_with("ABc a1B ÉcoleDuMonde", camel)
  |> should.equal(Ok("a-bc-a1-b-ecole-du-monde"))
  glugify.slugify_with("x👍🏽Y", camel)
  |> should.equal(Ok("xy"))
}

pub fn multi_character_and_empty_separators_test() {
  config.default()
  |> config.with_separator("--")
  |> glugify.slugify_with("a  b--c", _)
  |> should.equal(Ok("a--b--c"))
  config.default()
  |> config.with_separator("")
  |> glugify.slugify_with("!a b!", _)
  |> should.equal(Ok("ab"))
  config.default()
  |> config.with_separator("")
  |> config.with_max_length(7)
  |> glugify.slugify_with("hello world", _)
  |> should.equal(Ok("hellowo"))
  config.default()
  |> config.with_separator("")
  |> config.with_max_length(7)
  |> config.with_word_boundary(True)
  |> glugify.slugify_with("hello world", _)
  |> should.equal(Ok("hellowo"))
  config.default()
  |> config.with_max_length(6)
  |> config.with_word_boundary(True)
  |> glugify.slugify_with("ab-cd-ef", _)
  |> should.equal(Ok("ab-cd"))
  config.default()
  |> config.with_max_length(3)
  |> glugify.slugify_with("ab-cd-ef", _)
  |> should.equal(Ok("ab"))
  config.default()
  |> config.with_separator("_")
  |> config.with_stop_words(["the"])
  |> glugify.slugify_with("The A Team", _)
  |> should.equal(Ok("a_team"))
}

pub fn stop_words_that_consume_everything_give_an_empty_slug_test() {
  config.default()
  |> config.with_stop_words(["the", "a"])
  |> glugify.slugify_with("the a", _)
  |> should.equal(Ok(""))
}

pub fn slugger_numbers_duplicates_from_one_test() {
  let #(s, first) = slugger.slug(slugger.new(), "Hello World")
  let #(s, second) = slugger.slug(s, "Hello World")
  let #(_, third) = slugger.slug(s, "Hello World")
  #(first, second, third)
  |> should.equal(#("hello-world", "hello-world-1", "hello-world-2"))
}

pub fn slugger_never_collides_with_genuinely_suffixed_input_test() {
  let #(s, first) = slugger.slug(slugger.new(), "foo-1")
  let #(s, second) = slugger.slug(s, "foo")
  let #(_, third) = slugger.slug(s, "foo")
  #(first, second, third)
  |> should.equal(#("foo-1", "foo", "foo-2"))
}

pub fn slugger_returns_empty_slugs_without_numbering_test() {
  let #(s, first) = slugger.slug(slugger.new(), "!!!")
  let #(_, second) = slugger.slug(s, "!!!")
  #(first, second)
  |> should.equal(#("", ""))
}

pub fn slug_with_applies_a_config_and_still_numbers_with_a_hyphen_test() {
  let underscore = config.with_separator(config.default(), "_")
  let assert Ok(#(s, first)) =
    slugger.slug_with(slugger.new(), "My Post", underscore)
  let assert Ok(#(_, second)) = slugger.slug_with(s, "My Post", underscore)
  #(first, second)
  |> should.equal(#("my_post", "my_post-1"))
  slugger.slug_with(
    slugger.new(),
    "My Post",
    config.with_separator(config.default(), "this-separator-is-way-too-long"),
  )
  |> should.equal(
    Error(errors.ConfigurationError("Separator too long (max 10 characters)")),
  )
}

pub fn to_anchor_follows_github_slugger_rules_test() {
  anchor.to_anchor("Hello, World!")
  |> should.equal("hello-world")
  anchor.to_anchor("Hello, _World_!")
  |> should.equal("hello-_world_")
  anchor.to_anchor("a  b")
  |> should.equal("a--b")
  anchor.to_anchor(":ok_hand: Single")
  |> should.equal("ok_hand-single")
  anchor.to_anchor("I ♥ unicode")
  |> should.equal("i--unicode")
}

pub fn to_anchor_maintaining_case_keeps_case_test() {
  anchor.to_anchor_maintaining_case("Hello, World!")
  |> should.equal("Hello-World")
  anchor.to_anchor_maintaining_case("Ⓐ 🄰 ١٢ Ⅻ a_b ‿ ・ x—y ☃")
  |> should.equal("Ⓐ-🄰-١٢-Ⅻ-a_b-‿--xy-")
}

pub fn to_anchor_keeps_letters_marks_digits_and_circled_letters_test() {
  anchor.to_anchor("Ⓐ 🄰 ١٢ Ⅻ a_b ‿ ・ x—y ☃")
  |> should.equal("ⓐ-🄰-١٢-ⅻ-a_b-‿--xy-")
  anchor.to_anchor("  a   b  ")
  |> should.equal("--a---b--")
  anchor.to_anchor("tab\there")
  |> should.equal("tabhere")
}

pub fn anchorer_numbers_duplicate_headings_test() {
  let #(a, first) = anchor.anchor(anchor.new(), "Intro")
  let #(_, second) = anchor.anchor(a, "Intro")
  #(first, second)
  |> should.equal(#("intro", "intro-1"))
  let #(b, third) = anchor.anchor_maintaining_case(anchor.new(), "Intro")
  let #(_, fourth) = anchor.anchor_maintaining_case(b, "Intro")
  #(third, fourth)
  |> should.equal(#("Intro", "Intro-1"))
}

pub fn unicode_transliterate_text_strips_unmappable_characters_test() {
  unicode.transliterate_text("Résumé 🚀")
  |> should.equal(Ok("Resume "))
  unicode.transliterate_text_with("Über München", locale.German, [])
  |> should.equal(Ok("Ueber Muenchen"))
  unicode.transliterate_text("e\u{0301}")
  |> should.equal(Ok("e"))
}

pub fn unicode_validate_ascii_only_and_validate_ascii_or_unicode_test() {
  unicode.validate_ascii_only("hello world")
  |> should.equal(Ok("hello world"))
  unicode.validate_ascii_only("café")
  |> should.equal(Error(errors.TransliterationFailed("é")))
  unicode.validate_ascii_only("e\u{0301}")
  |> should.equal(Error(errors.TransliterationFailed("e\u{0301}")))
  unicode.validate_ascii_or_unicode("café", False, [])
  |> should.equal(Error(errors.TransliterationFailed("é")))
  unicode.validate_ascii_or_unicode("café", True, [])
  |> should.equal(Ok("café"))
  unicode.validate_ascii_or_unicode("café", False, ["é"])
  |> should.equal(Ok("café"))
}

pub fn transformations_compose_left_to_right_and_stop_on_first_error_test() {
  let pipeline =
    transformations.compose([
      transformations.normalize_unicode(),
      transformations.transliterate_to_ascii(),
    ])
  pipeline("café")
  |> should.equal(Ok("cafe"))
  transformations.compose([])("x")
  |> should.equal(Ok("x"))
  transformations.compose([
    transformations.transliterate_to_ascii(),
    fn(_) { Error(errors.EmptyInput) },
  ])("café")
  |> should.equal(Error(errors.EmptyInput))
}
