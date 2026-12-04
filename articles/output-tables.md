# The output tables

This article describes the Excel file written by
[`build_tables()`](https://mjrolland.github.io/papertab/reference/build_tables.md),
and shows how to use the estimates in R. It runs on the example shipped
with the package: the extraction of one open-access article (Puvvula et
al. 2026, *Environmental Research*, CC BY licence), in a review of
organophosphate esters and autistic traits.

## An example project

``` r

library(papertab)

# A project folder with the article list in docs/, as a user would make it
project <- file.path(tempdir(), "example_review")
dir.create(file.path(project, "docs"), recursive = TRUE)
file.copy(
  system.file("extdata", "article_list_example.xlsx", package = "papertab"),
  file.path(project, "docs")
)
#> [1] TRUE

# From the open project, init_review() takes the path relative to it
setwd(project)
init_review("docs/article_list_example.xlsx")
#> ✔ Review project set up in /tmp/RtmpHadWke/example_review.
#> ℹ Article list: docs/article_list_example.xlsx (9 included articles).
#> Next:
#> 1. In RStudio, work in the project (example_review.Rproj); in Positron, keep
#> the folder open.
#> 2. Run the scripts in order, starting with 01_fetch_texts.R.

# The protocol and the extraction of one article, as written by
# set_protocol() and by /extract in Claude Code
file.copy(
  system.file("extdata", "example_protocol.yml", package = "papertab"),
  file.path(project, "protocol.yml")
)
#> [1] TRUE
file.copy(
  system.file("extdata", "example_extraction.json", package = "papertab"),
  file.path(project, "ai_results", "42019669.json")
)
#> [1] TRUE
```

## Building the tables

[`build_tables()`](https://mjrolland.github.io/papertab/reference/build_tables.md)
must run inside the project (as when the project is open in Positron or
RStudio):

``` r

setwd(project)
excel_file <- build_tables()
#> 
#> ── Building the review tables ──────────────────────────────────────────────────
#> ℹ 9 articles included in docs/article_list_example.xlsx.
#> 
#> ── Protocol ──
#> 
#> • Review: Organophosphate esters and autistic traits (test review)
#> • Exposure family: organophosphate esters (OPE) and their metabolites
#> • Main outcome: Autistic traits and social responsiveness (Social
#> Responsiveness Scale, SRS)
#> • Outcomes to extract: Only the main outcome (same construct, any instrument)
#> 
#> ── Content ──
#> 
#> • 1 article in the summary
#> • 72 estimates
#> • 48 exposure distributions
#> • 0 authors to contact
#> 
#> ── Alerts: read them before using the tables ──
#> 
#> ── Doherty BT 2019 (PMID 30951742)
#> ✖ No extraction for this article (no text in pdf/ yet?).
#> 
#> ── Liu W 2021 (PMID 33383451)
#> ✖ No extraction for this article (no text in pdf/ yet?).
#> 
#> ── Hernandez-Castro I 2024 (PMID 38092343)
#> ✖ No extraction for this article (no text in pdf/ yet?).
#> 
#> ── Cheng X 2024 (PMID 38460461)
#> ✖ No extraction for this article (no text in pdf/ yet?).
#> 
#> ── Zhou Y 2024 (PMID 38614325)
#> ✖ No extraction for this article (no text in pdf/ yet?).
#> 
#> ── Lu M 2025 (PMID 39923820)
#> ✖ No extraction for this article (no text in pdf/ yet?).
#> 
#> ── Puvvula_2026 (PMID 42019669)
#> ✖ No estimate for the main outcome: only 'related' or 'uncertain'.
#> ! Only the PMC author manuscript (XML) was available, no version of record PDF: check numbers against the published version if possible.
#> ! No outcome matches the main outcome (autistic traits): the SSiS Autism Spectrum subscale was collected (caregiver) but not analysed. Estimates extracted for the SSiS Social Skills composite instead (relevance 'uncertain'); Problem Behaviors not extracted.
#> ! Single-pollutant models are a sensitivity analysis (main analysis = quantile g-computation).
#> ! Table S4 has a few inconsistent percentages (e.g. BCEP delivery detected 182/209 reported as 89.72%, BCEP and DPHP age 12); copied as published.
#> 
#> ── Wang X 2026 (PMID 42579111)
#> ✖ No extraction for this article (no text in pdf/ yet?).
#> 
#> ── Wang X 2026 (PMID 42732694)
#> ✖ No extraction for this article (no text in pdf/ yet?).
#> ────────────────────────────────────────────────────────────────────────────────
#> ✔ Tables written to /tmp/RtmpHadWke/example_review/outputs/review_tables_20261204-1500.xlsx.
#> ℹ The same alerts are in the first sheet (alerts) of the file.
```

The list has 9 included articles but only one was extracted: the
automatic checks say so, in red. The other alerts were written by the AI
during the extraction.

## The sheets

``` r

readxl::excel_sheets(excel_file)
#> [1] "alerts"                 "summary"                "estimates"             
#> [4] "exposure_distributions" "articles"
```

### `alerts`

One row per alert: `pmid`, `study_id`, `found_by` (`automatic check` or
`extraction`) and the `alert` itself. Read them before using the tables.

### `summary`

One row per article, grouped by `theme`. It describes the **whole**
article, including what is not in the estimates table (mixture models,
outcomes outside the protocol):

``` r

summary_table <- readxl::read_excel(excel_file, "summary")
names(summary_table)
#>  [1] "theme"                 "study_id"              "pmid"                 
#>  [4] "first_author"          "reference"             "year"                 
#>  [7] "doi"                   "short_title"           "cohort"               
#> [10] "country"               "study_design"          "recruitment"          
#> [13] "sample_size"           "sample_size_detail"    "exposure_assessment"  
#> [16] "exposure_levels"       "outcome_assessment"    "outcome_age"          
#> [19] "statistical_analysis"  "adjustment_factors"    "dilution_correction"  
#> [22] "lod_handling"          "detection_frequencies" "mixture_analyses"     
#> [25] "results"               "strengths_authors"     "limitations_authors"  
#> [28] "strengths_critical"    "limitations_critical"  "conclusion"           
#> [31] "corresponding_author"  "corresponding_email"   "n_estimates"          
#> [34] "alerts"
```

Strengths and limitations come in two pairs of columns: as stated by the
authors (`strengths_authors`, `limitations_authors`) and as appraised by
the AI (`strengths_critical`, `limitations_critical`).

### `estimates`

One row per estimate, in long format. Only single-pollutant models and
sums of metabolites are extracted: mixture effects (WQS, quantile
g-computation, BKMR) and co-pollutant models are not.

``` r

estimates <- readxl::read_excel(excel_file, "estimates")
dplyr::glimpse(estimates)
#> Rows: 72
#> Columns: 37
#> $ study_id               <chr> "Puvvula_2026", "Puvvula_2026", "Puvvula_2026",…
#> $ pmid                   <chr> "42019669", "42019669", "42019669", "42019669",…
#> $ doi                    <chr> "10.1016/j.envres.2026.124553", "10.1016/j.envr…
#> $ cohort                 <chr> "Health Outcomes and Measures of the Environmen…
#> $ country                <chr> "USA (Cincinnati, Ohio)", "USA (Cincinnati, Ohi…
#> $ compound_reported      <chr> "BCEP", "BDCIPP", "DNBP", "DPHP", "BCEP", "BDCI…
#> $ compound_std           <chr> "BCEP", "BDCIPP", "DNBP", "DPHP", "BCEP", "BDCI…
#> $ compound_type          <chr> "single", "single", "single", "single", "single…
#> $ matrix                 <chr> "maternal urine", "maternal urine", "maternal u…
#> $ exposure_window        <chr> "pregnancy", "pregnancy", "pregnancy", "pregnan…
#> $ exposure_window_detail <chr> "Gestational: AUC (trapezoid) of SG-standardize…
#> $ subgroup               <chr> "overall", "overall", "overall", "overall", "ov…
#> $ n                      <dbl> 236, 236, 236, 236, 232, 232, 232, 232, 236, 23…
#> $ outcome_instrument     <chr> "SSiS Rating Scales", "SSiS Rating Scales", "SS…
#> $ outcome_subscale       <chr> "Social Skills composite", "Social Skills compo…
#> $ outcome_informant      <chr> "self (adolescent, student form)", "self (adole…
#> $ outcome_metric         <chr> "age-standardized composite score (US norms, me…
#> $ outcome_domain         <chr> "social skills", "social skills", "social skill…
#> $ outcome_age            <chr> "12 years", "12 years", "12 years", "12 years",…
#> $ outcome_direction      <chr> "higher_is_better", "higher_is_better", "higher…
#> $ outcome_relevance      <chr> "uncertain", "uncertain", "uncertain", "uncerta…
#> $ effect_type            <chr> "beta", "beta", "beta", "beta", "beta", "beta",…
#> $ estimate               <dbl> -0.73, 0.64, -0.51, 0.51, -0.76, -0.10, -0.93, …
#> $ ci_low                 <dbl> -1.89, -0.76, -2.27, -1.11, -1.78, -1.63, -2.68…
#> $ ci_high                <dbl> 0.42, 2.03, 1.25, 2.13, 0.26, 1.44, 0.83, 0.80,…
#> $ ci_level               <dbl> 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95,…
#> $ se                     <lgl> NA, NA, NA, NA, NA, NA, NA, NA, NA, NA, NA, NA,…
#> $ p_value                <lgl> NA, NA, NA, NA, NA, NA, NA, NA, NA, NA, NA, NA,…
#> $ exposure_scale         <chr> "log2", "log2", "log2", "log2", "log2", "log2",…
#> $ exposure_scale_detail  <chr> "per 2-fold increase in AUC of SG-standardized …
#> $ model_type             <chr> "sensitivity", "sensitivity", "sensitivity", "s…
#> $ is_main_model          <lgl> TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE,…
#> $ covariates             <chr> "Maternal education, race, marital status, mate…
#> $ dilution_correction    <chr> "specific gravity (standardized)", "specific gr…
#> $ source_location        <chr> "Table S8, block 'Adolescent reported – Social …
#> $ source_file            <chr> "42019669_supp1.docx", "42019669_supp1.docx", "…
#> $ notes                  <chr> "Social Skills composite: not an autism-specifi…
```

The main columns:

| Column | Meaning |
|----|----|
| `compound_std`, `compound_type` | Compound (standard abbreviation), `single` or `sum` |
| `matrix`, `exposure_window`, `exposure_window_detail` | Where and when exposure was measured |
| `subgroup`, `n` | `overall`, `female`, `male`…, and the N of that analysis |
| `outcome_instrument`, `outcome_subscale`, `outcome_informant`, `outcome_age` | The outcome |
| `outcome_direction` | `higher_is_worse` or `higher_is_better` |
| `outcome_relevance` | `main` (the protocol’s outcome), `related`, or `uncertain` (borderline, to decide) |
| `effect_type` | `beta`, `OR`, `RR`… |
| `estimate`, `ci_low`, `ci_high`, `ci_level`, `se`, `p_value` | Numbers as published, never recomputed |
| `exposure_scale`, `exposure_scale_detail` | What “one unit” of exposure means: `ln`, `log2`, `log10`, `per_iqr`, `per_sd`, `categorical` (e.g. “T3 vs T1”)… |
| `model_type`, `is_main_model` | `crude`, `adjusted` or `sensitivity`; the authors’ main model |
| `source_location`, `source_file` | Where the value was found (e.g. “Table S8”, `42019669_supp1.docx`) |

Values keep their published scale: converting them to a common scale
(for example from log2 to ln, or per IQR) is done in R, with the
exposure distributions.

### `exposure_distributions`

One row per compound × matrix × window: `unit`, `lod`,
`detection_frequency`, `median`, `p25`, `p75`, `p95`, `gm`, `gsd`,
`mean`, `sd`, `min`, `max`, with their source.

### `authors_to_contact`

Estimates within the protocol that are only shown in figures (never read
off a figure), with the corresponding author’s e-mail.

## Using the estimates in R

For example, the main single-pollutant estimates in the whole sample:

``` r

estimates |>
  dplyr::filter(is_main_model, subgroup == "overall") |>
  dplyr::select(
    study_id, compound_std, exposure_window, outcome_informant,
    estimate, ci_low, ci_high, exposure_scale
  ) |>
  head(8)
#> # A tibble: 8 × 8
#>   study_id     compound_std exposure_window outcome_informant    estimate ci_low
#>   <chr>        <chr>        <chr>           <chr>                   <dbl>  <dbl>
#> 1 Puvvula_2026 BCEP         pregnancy       self (adolescent, s…    -0.73  -1.89
#> 2 Puvvula_2026 BDCIPP       pregnancy       self (adolescent, s…     0.64  -0.76
#> 3 Puvvula_2026 DNBP         pregnancy       self (adolescent, s…    -0.51  -2.27
#> 4 Puvvula_2026 DPHP         pregnancy       self (adolescent, s…     0.51  -1.11
#> 5 Puvvula_2026 BCEP         childhood       self (adolescent, s…    -0.76  -1.78
#> 6 Puvvula_2026 BDCIPP       childhood       self (adolescent, s…    -0.1   -1.63
#> 7 Puvvula_2026 DNBP         childhood       self (adolescent, s…    -0.93  -2.68
#> 8 Puvvula_2026 DPHP         childhood       self (adolescent, s…    -1     -2.8 
#> # ℹ 2 more variables: ci_high <dbl>, exposure_scale <chr>
```

A per-doubling (log2) estimate becomes a per-ln-unit estimate by
dividing it by `log(2)`; the standard error of a symmetric 95% CI is
`(ci_high - ci_low) / (2 * qnorm(0.975))`:

``` r

estimates |>
  dplyr::filter(exposure_scale == "log2") |>
  dplyr::mutate(
    se_from_ci = (ci_high - ci_low) / (2 * qnorm(0.975)),
    estimate_per_ln = estimate / log(2),
    se_per_ln = se_from_ci / log(2)
  ) |>
  dplyr::select(compound_std, estimate, estimate_per_ln, se_per_ln) |>
  head(4)
#> # A tibble: 4 × 4
#>   compound_std estimate estimate_per_ln se_per_ln
#>   <chr>           <dbl>           <dbl>     <dbl>
#> 1 BCEP            -0.73          -1.05      0.850
#> 2 BDCIPP           0.64           0.923     1.03 
#> 3 DNBP            -0.51          -0.736     1.30 
#> 4 DPHP             0.51           0.736     1.19
```
