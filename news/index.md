# Changelog

## papertab 0.2.0

- [`init_review()`](https://mjrolland.github.io/papertab/reference/init_review.md)
  replaces `create_review()`. Create the review folder yourself, open it
  in Positron or RStudio, put the article list inside it (for example in
  `docs/`), then run `init_review("docs/my_list.xlsx")`. The path of the
  list is relative to the project folder and saved as such in
  `config.yml`; the list is no longer copied to `data/`. Existing files
  are kept.

## papertab 0.1.0

- First version: fetching the full texts, protocol, extraction with
  Claude Code (`/extract`), tables and quality checks.
