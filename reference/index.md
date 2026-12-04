# Package index

## Create a review project

- [`create_review()`](https://mjrolland.github.io/papertab/reference/create_review.md)
  : Create a review project

## The steps of a review

Called by the numbered scripts of a review project, in this order (the
extraction itself is done in Claude Code with /extract).

- [`fetch_texts()`](https://mjrolland.github.io/papertab/reference/fetch_texts.md)
  : Step 1: fetch the full texts
- [`refresh_texts()`](https://mjrolland.github.io/papertab/reference/refresh_texts.md)
  : Step 1 (again): import the files downloaded by hand
- [`set_protocol()`](https://mjrolland.github.io/papertab/reference/set_protocol.md)
  : Step 2: set the review protocol
- [`show_protocol()`](https://mjrolland.github.io/papertab/reference/show_protocol.md)
  : Show the review protocol
- [`build_tables()`](https://mjrolland.github.io/papertab/reference/build_tables.md)
  : Step 3: build the review tables and check them

## Extraction checks

- [`validate_extractions()`](https://mjrolland.github.io/papertab/reference/validate_extractions.md)
  : Check the extraction files
- [`pmids_to_extract()`](https://mjrolland.github.io/papertab/reference/pmids_to_extract.md)
  : Articles still to extract

## Article lists

- [`read_article_list()`](https://mjrolland.github.io/papertab/reference/read_article_list.md)
  : Read an article list
- [`convert_old_list()`](https://mjrolland.github.io/papertab/reference/convert_old_list.md)
  : Convert an article list from the old format

## Package

- [`papertab`](https://mjrolland.github.io/papertab/reference/papertab-package.md)
  [`papertab-package`](https://mjrolland.github.io/papertab/reference/papertab-package.md)
  : papertab: AI-Assisted Data Extraction for Literature Reviews in
  Epidemiology
