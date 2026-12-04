# Read an article list

Reads a PubMed export saved as an Excel file (single sheet), with an
added `included` column (yes / no; oui / non, y / n, x, 1 also work) and
an optional `theme` column that groups articles into sections in the
summary.

## Usage

``` r
read_article_list(path)
```

## Arguments

- path:

  Path of the Excel file.

## Value

A tibble of the included articles, with short column names: `pmid`,
`title`, `first_author`, `year`, `pmcid`, `doi`, `theme`, plus the other
columns of the export.

## Examples

``` r
list_path <- system.file("extdata", "article_list_example.xlsx",
  package = "papertab"
)
read_article_list(list_path)
#> # A tibble: 9 × 13
#>   pmid    title Authors Citation first_author `Journal/Book` year  `Create Date`
#>   <chr>   <chr> <chr>   <chr>    <chr>        <chr>          <chr> <chr>        
#> 1 386143… Pren… Zhou Y… Sci Tot… Zhou Y       Sci Total Env… 2024  45395        
#> 2 380923… Pren… Hernan… Environ… Hernandez-C… Environ Pollut 2024  45273        
#> 3 384604… Pren… Cheng … Int J H… Cheng X      Int J Hyg Env… 2024  45360        
#> 4 309517… Pren… Dohert… Neuroto… Doherty BT   Neurotoxicolo… 2019  43561        
#> 5 420196… Asso… Puvvul… Environ… Puvvula J    Environ Res    2026  46134        
#> 6 399238… Preg… Lu M, … Environ… Lu M         Environ Res    2025  45697        
#> 7 425791… Sex-… Wang X… Environ… Wang X       Environ Sci T… 2026  46245        
#> 8 427326… Asso… Wang X… Environ… Wang X       Environ Int    2026  46278        
#> 9 333834… Pren… Liu W,… J Hazar… Liu W        J Hazard Mater 2021  44196        
#> # ℹ 5 more variables: pmcid <chr>, `NIHMS ID` <chr>, doi <chr>, included <chr>,
#> #   theme <chr>
```
