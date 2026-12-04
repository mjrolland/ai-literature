# Step 1 (again): import the files downloaded by hand

Download the files listed in `to_fetch.xlsx` as they are, without
renaming them, and drop them in `downloads/` (or directly in `pdf/`).
This function then:

1.  recognises each file (which article; article or supplement) from its
    folder, its name or its first pages, copies it to `pdf/` under its
    standard name and moves the original to `downloads/imported/`;

2.  converts Word and Excel supplements to Markdown, and old office
    formats to PDF (with LibreOffice, if installed), for the extraction;

3.  updates `to_fetch.xlsx` with what is still missing (the file is
    deleted when nothing is missing).

## Usage

``` r
refresh_texts()
```

## Value

The text status of every article (invisibly).

## Details

Run it as often as needed. It downloads nothing.

## Examples

``` r
if (FALSE) { # \dontrun{
refresh_texts()
} # }
```
