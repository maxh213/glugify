pub type SlugifyError {
  EmptyInput
  TransliterationFailed(char: String)
  ConfigurationError(message: String)
}
