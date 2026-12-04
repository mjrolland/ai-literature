# Changelog

## papertab 0.2.2

- The tutorial and the README explain how to install the `claude`
  command (Windows and macOS / Linux), how to fix “claude is not
  recognized” on Windows (PATH), and to restart Positron or RStudio
  afterwards.
- After
  [`set_protocol()`](https://mjrolland.github.io/papertab/reference/set_protocol.md),
  the console links to these instructions.

## papertab 0.2.1

- [`set_protocol()`](https://mjrolland.github.io/papertab/reference/set_protocol.md)
  ends by saying how to run the extraction in Claude Code (Terminal tab,
  `claude`, then `/extract`).
- [`build_tables()`](https://mjrolland.github.io/papertab/reference/build_tables.md)
  without any extraction now says how to run it.
- The tutorial explains how to log in to Claude Code with a
  subscription, how to check the account with `/status`, and to restart
  R after an update.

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
