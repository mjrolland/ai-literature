# Show the review protocol

Prints the scope choices saved in `protocol.yml` by
[`set_protocol()`](https://mjrolland.github.io/papertab/reference/set_protocol.md).

## Usage

``` r
show_protocol(protocol = read_protocol())
```

## Arguments

- protocol:

  The protocol, as a list. By default, read from `protocol.yml`.

## Value

Nothing; called for its console output.

## Examples

``` r
show_protocol(list(
  review_title = "Phthalates and IQ",
  exposure_family = "phthalates",
  main_outcome = "IQ",
  outcome_scope = "main_outcome_only"
))
#> 
#> ── Protocol ──
#> 
#> • Review: Phthalates and IQ
#> • Exposure family: phthalates
#> • Main outcome: IQ
#> • Outcomes to extract: Only the main outcome (same construct, any instrument)
```
