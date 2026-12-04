# Check the extraction files

Checks that each extraction (`ai_results/<PMID>.json`) is valid against
the schema (`ai_instructions/schema.json`), and that every estimate lies
inside its confidence interval and every ratio (OR, RR…) is positive.
Used by the `/extract` command of Claude Code after each article.

## Usage

``` r
validate_extractions(pmids = NULL)
```

## Arguments

- pmids:

  PMIDs to check (`NULL`: every extraction of the project).

## Value

`TRUE` when every file is valid, `FALSE` otherwise. Problems are shown
in the console.

## Examples

``` r
if (FALSE) { # \dontrun{
validate_extractions()
validate_extractions("42019669")
} # }
```
