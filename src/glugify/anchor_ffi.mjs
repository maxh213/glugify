export default Object.defineProperty(
  (text) =>
    text
      .replaceAll(
        /[^\p{L}\p{M}\p{Nd}\p{Nl}\p{Pc}\u{24B6}-\u{24E9}\u{1F130}-\u{1F149}\u{1F150}-\u{1F169}\u{1F170}-\u{1F189} -]/gu,
        "",
      )
      .replaceAll(" ", "-"),
  "name",
  { value: "github_clean" },
);
