# Step 1: fetch the full texts

Looks for the full text and the supplements of every included article of
the list, in open sources only: Europe PMC, NCBI PMC (and its open data
on AWS) and Unpaywall (published or accepted versions, never preprints).
Files are saved in `pdf/` under standard names (`<PMID>.xml`,
`<PMID>.pdf`, `<PMID>_supp1.docx`…). What could not be found is listed
in `to_fetch.xlsx`, to download by hand.

## Usage

``` r
fetch_texts()
```

## Value

The text status of every article (invisibly).

## Details

Unpaywall needs an e-mail address: it is asked once in the console and
saved in `config_local.yml` (never shared).

Files already downloaded by hand into `downloads/` are imported first
(see
[`refresh_texts()`](https://mjrolland.github.io/papertab/reference/refresh_texts.md)).

## Examples

``` r
if (FALSE) { # \dontrun{
# In a review project (see create_review()):
fetch_texts()
} # }
```
