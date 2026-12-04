# Convert an article list from the old format

Old format: the full PubMed export on one sheet, and the selected
articles on another, in blocks separated by empty rows; a block may
start with a title row (such as "ADHD"), which becomes the theme of its
articles. New format (see
[`read_article_list()`](https://mjrolland.github.io/papertab/reference/read_article_list.md)):
the full PubMed export on a single sheet, plus `included` and `theme`
columns.

## Usage

``` r
convert_old_list(
  path,
  output_path,
  raw_sheet = 1,
  selection_sheet = 3,
  blocks = NULL
)
```

## Arguments

- path:

  Path of the old Excel file.

- output_path:

  Path of the new Excel file.

- raw_sheet:

  Sheet holding the full PubMed export.

- selection_sheet:

  Sheet holding the selected articles, in blocks.

- blocks:

  Numbers of the blocks to mark as included (`NULL`: all).

## Value

A list with the numbers of articles in total, included, added (selected
but missing from the export) and of blocks.

## Examples

``` r
if (FALSE) { # \dontrun{
convert_old_list(
  "data/old_list.xlsx", "data/articles.xlsx",
  raw_sheet = 1, selection_sheet = 3, blocks = 1
)
} # }
```
