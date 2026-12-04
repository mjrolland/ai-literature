# Step 3: build the review tables and check them

Reads every extraction (`ai_results/<PMID>.json`), runs the quality
checks and writes one Excel file in `outputs/` with these sheets:

- `alerts`: what to check before using the tables;

- `summary`: one row per article;

- `estimates`: one row per estimate (long format, ready for a
  meta-analysis in R);

- `exposure_distributions`: exposure levels, to convert the estimates to
  a common scale;

- `authors_to_contact`: estimates only shown in figures;

- `articles`: the article list and what was extracted.

## Usage

``` r
build_tables()
```

## Value

The path of the Excel file (invisibly).

## Details

The alerts are also shown in the console: problems found by the
automatic checks in red, points flagged by the AI during the extraction
in yellow.

## Examples

``` r
if (FALSE) { # \dontrun{
build_tables()
} # }
```
