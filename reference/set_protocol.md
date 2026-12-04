# Step 2: set the review protocol

Asks a few questions in the console (review title, exposure family, main
outcome, which outcomes to extract) and saves the answers in
`protocol.yml`, which the AI reads before extracting. A dated copy is
kept in `outputs/` whenever the protocol changes. Run it again to change
an answer: pressing Enter keeps the current one.

## Usage

``` r
set_protocol()
```

## Value

The protocol, as a list (invisibly).

## Details

Outcome scopes:

- only the main outcome (same construct, any instrument); borderline
  outcomes are extracted but flagged `uncertain`;

- the main outcome and closely related outcomes (listed by you);

- every outcome of a broad domain (e.g. neurodevelopment);

- every outcome reported.

## Examples

``` r
if (FALSE) { # \dontrun{
set_protocol()
} # }
```
