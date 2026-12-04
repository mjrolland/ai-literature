# Extraction instructions

These instructions tell an AI model (Claude Code now, the Anthropic API from R
later) how to extract one article into `ai_results/<PMID>.json`. The output
must be valid against `ai_instructions/schema.json`. The review's scope choices are
in `protocol.yml` at the project root: read it first.

The estimates are used as **priors for Bayesian models**. An error in an
estimate, a confidence interval or an exposure scale is worse than a missing
value. When in doubt, leave the value `null` and explain in `notes`.

## 1. What to read

All the files of the article in `pdf/` (see `pdf/text_status.csv`):

- `<PMID>.xml` (JATS full text) and/or `<PMID>.pdf` (article);
- `<PMID>_suppN.*` (supplements). Supplements in Word or Excel have a
  Markdown copy (`<PMID>_suppN.docx.md`, `.xlsx.md`): read the copy, but cite
  the original file name (`<PMID>_suppN.docx`) in `source_file`. Old Office
  formats have a PDF copy (`.doc.pdf`): same rule.

If both an XML and a PDF exist, the PDF is usually the publisher's version of
record and the XML may be an author manuscript: **numbers from the PDF win**.
Use the XML to read tables more easily, and check that the numbers match. If
they differ, use the PDF and say so in `notes`.

Read **every** supplement: many estimates (by sex, by window, sensitivity
models) are only there.

## 2. General rules

- Write in English. Texts are **as short as possible while keeping the
  information**: telegraphic style, no full sentences when a list does it.
- **Never compute, convert or round anything.** Copy numbers exactly as
  published (same decimals). Do not exponentiate, do not change scale, do not
  derive a SE from a CI. Conversions are done later in R.
- Numbers are JSON numbers with a dot as decimal separator and an ASCII minus
  sign (`-0.73`, never `"−0.73"` or `"-0.73 (-1.89, 0.42)"`).
- `null` when the information is not reported. Never guess.
- p-values reported as "< 0.001": put `0.001` in `p_value` and write
  "p < 0.001" in `notes`.

## 3. `extraction`

- `pmid`: the PMID (file name).
- `files_read`: every file you actually read (names as in `pdf/`).
- `extracted_by`: model name (e.g. "Claude Code (claude-opus-5-5)").
- `date`: today, `YYYY-MM-DD`.
- `protocol_updated`: the `updated` field of `protocol.yml`.
- `alerts`: everything the user must know before using this article's
  values. Each alert is one short, self-contained sentence, because alerts
  are shown as they are in the console and in the Excel file. Empty array if
  none. Always raise an alert when:
  - no outcome matches the protocol's main outcome, and only `uncertain`
    or `related` estimates were extracted (say which outcome was used
    instead, and which in-scope outcome was measured but not analysed);
  - no estimate at all could be extracted within the scope (say why);
  - single-pollutant estimates are only a sensitivity analysis;
  - estimates within the scope are only in figures;
  - only an author manuscript or a preprint was available, or XML and PDF
    numbers differ;
  - a file is missing or unreadable (e.g. a supplement cited for estimates);
  - the article has internal inconsistencies (N, percentages, CI around
    the estimate);
  - the exposure scale or the units are ambiguous.

## 4. `study` (summary tab: one row per article)

Describes the **whole** article, including analyses that are not extracted in
`estimates` (mixture models, outcomes outside the protocol scope).

- `study_id`: first author's family name + `_` + year, e.g. `Puvvula_2026`
  (letters and hyphens only, no accents; add `a`, `b` if needed).
- `reference`: "Author1 A, Author2 B, et al. Title. Journal. Year;Vol:pages."
- `doi`: copied from the article (no `https://doi.org/`).
- `short_title`: 10 words at most.
- `cohort`, `country`: cohort name (and acronym) and country.
- `study_design`: e.g. "Prospective birth cohort", "Cross-sectional".
- `recruitment`: where, when, who.
- `sample_size`: N of the **main analysis** (integer). `sample_size_detail`:
  other Ns (by window, by sex, by outcome) and how the sample was obtained.
- `exposure_assessment`: matrix, compounds, timing of samples, lab method.
- `exposure_levels`: one line with the main medians or GMs and units.
- `outcome_assessment`: instrument(s), informant, scoring, version.
  `outcome_age`: age at evaluation.
- `statistical_analysis`: models, exposure scale (e.g. log2), main analyses
  and sensitivity analyses.
- `adjustment_factors`: covariates of the main model.
- `dilution_correction`: creatinine, specific gravity, osmolality, none.
- `lod_handling`: e.g. "LOD/√2 imputed", "machine-read values used".
- `detection_frequencies`: one line per compound or a range.
- `mixture_analyses`: methods (WQS, qgcomp, BKMR…) and main results, or
  `null`.
- `results`: main results, with numbers.
- `strengths_authors`, `limitations_authors`: as stated by the authors.
- `strengths_critical`, `limitations_critical`: your own critical appraisal
  (selection, exposure misclassification from single spot samples, outcome
  validity, confounding, multiple testing, power…). Keep the two sources
  separate: do not repeat the authors' points in the critical columns.
- `conclusion`: the authors' conclusion.
- `corresponding_author`, `corresponding_email`: from the article.

## 5. `estimates` (long format: one object per estimate)

### What to extract

- **Single-pollutant estimates and sums of metabolites only.** Mixture
  effects (WQS, qgcomp, BKMR overall or index effects, weights) are **not**
  extracted here; they are described in `study.mixture_analyses`. Nor are
  co-pollutant models (several compounds entered in the same model, each
  adjusted for the others): mention them in `study.statistical_analysis`
  and add an alert saying they were not extracted.
- **Everything** within the protocol scope: all models (crude, adjusted,
  sensitivity), all exposure windows, all subgroups (overall, by sex…), all
  effect types (β, OR, RR…), from the main text and the supplements.
- If the same estimate appears twice (main text and supplement), extract it
  once, citing the main text.

### Outcome scope (from `protocol.yml`)

- `main_outcome_only`: only outcomes measuring the main outcome construct,
  whatever the instrument (e.g. for autistic traits: SRS total and its
  subscales, other autism-trait scales such as an autism spectrum subscale).
- `related_outcomes`: also the outcomes listed in `outcome_scope_detail`.
- `broad_domain`: every outcome of the domain in `outcome_scope_detail`.
- `all_outcomes`: every outcome.

When an outcome is **borderline** (it may or may not measure the main
construct, e.g. a social skills scale for autistic traits), extract it with
`outcome_relevance = "uncertain"` and explain why in `notes`; the reviewer
decides. Use `"main"` for the main construct and `"related"` for outcomes
included because of `related_outcomes` or `broad_domain`.

### Fields

- `compound_reported`: name or abbreviation as in the article.
  `compound_std`: standard abbreviation in capitals (e.g. `DPHP`, `BDCIPP`,
  `MEHP`, `PFOS`, `BPA`); for sums, `SUM_` + the article's name (e.g.
  `SUM_DEHP`), and list the components in `notes`.
- `compound_type`: `single` or `sum`.
- `matrix`: e.g. "maternal urine", "child urine", "cord blood", "dust".
- `exposure_window`: one of the schema categories (`pregnancy`, `childhood`,
  `cumulative`…). `exposure_window_detail`: as in the article (e.g. "16 and
  26 weeks of gestation, averaged", "AUC from ages 1 to 8 years").
- `subgroup`: `overall`, `female`, `male`, or other as reported.
- `n`: N of that analysis when reported, else `null`.
- `outcome_instrument`: e.g. "SRS-2", "SSiS-RS". `outcome_subscale`: e.g.
  "Total T-score", "Social awareness". `outcome_informant`: e.g. "parent",
  "teacher", "self". `outcome_metric`: e.g. "T-score", "raw score", "z-score",
  "clinical cut-off (T ≥ 60)".
- `outcome_domain`: short, e.g. "autistic traits", "social skills".
- `outcome_age`: age at evaluation, e.g. "12 years".
- `outcome_direction`: `higher_is_worse` (e.g. SRS, problem behaviours),
  `higher_is_better` (e.g. social skills, IQ), `not_applicable` (binary
  outcomes analysed with OR/RR).
- `effect_type`: `beta` (difference in score), `standardized_beta`,
  `percent_change`, `OR`, `RR`, `IRR`, `HR`, `PR`, `other` (explain in notes).
- `estimate`, `ci_low`, `ci_high`: as published. `ci_level`: `95` unless
  stated otherwise. `se`, `p_value`: only if published.
- `exposure_scale`: how the exposure enters the model, i.e. what "one unit"
  means:
  - `linear`: per 1 unit of concentration (give the unit in detail);
  - `ln`, `log2`, `log10`: per 1 unit of the log-transformed concentration
    (log2 = per doubling; "per 2-fold increase" is `log2`);
  - `per_iqr`: per IQR increase (give the IQR value in detail if reported);
  - `per_sd`, `per_sd_ln`, `per_sd_log10`: per SD of the raw or log
    concentration;
  - `categorical`: tertiles, quartiles…: one object per category vs the
    reference, e.g. detail "T3 vs T1";
  - `binary`: detected vs not detected, above vs below a cut-off;
  - `other`: explain in detail.
  Watch for results reported as a percent change after back-transforming the
  outcome: keep them as published (`percent_change`) and explain in notes.
- `exposure_scale_detail`: the exact wording, plus the unit of the
  concentration and anything needed to convert (e.g. "per 2-fold increase in
  SG-standardized concentration (µg/L)", "per IQR = 1.2 ng/mL", "T3 vs T1,
  T1 < 0.5 ng/mL").
- `model_type`: `crude`, `adjusted`, `sensitivity`. `is_main_model`: `true`
  for the model the authors present as primary for single-pollutant
  estimates (only one per compound × outcome × window × subgroup). If the
  article's primary analysis is a mixture model and single-pollutant models
  are only a sensitivity analysis, use `model_type = "sensitivity"` and
  `is_main_model = true` for the fully adjusted single-pollutant model, and
  say so in `study.statistical_analysis`.
- `covariates`: the adjustment set of that model ("same as main model" is
  fine if `study.adjustment_factors` gives it, otherwise list them).
- `dilution_correction`: e.g. "specific gravity", "creatinine (covariate)".
- `source_location`: where the value is, e.g. "Table 3", "Table S8, row
  'Adolescent reported – Social skill – Overall'". `source_file`: the file
  name in `pdf/` (the original, e.g. `42019669_supp1.docx`).
- `notes`: anything needed to interpret the value, or `null`.

### Results only shown in figures

Never read values off a figure. If an estimate within the protocol scope is
only shown in a figure, add one object to `authors_to_contact` per figure:
`corresponding_author`, `email`, `missing` (compounds, outcomes, windows,
subgroups), `figure` (e.g. "Figure 2"), `source_file`.

## 6. `exposure_distributions`

One object per compound × matrix × window (× subgroup if only reported that
way) for which a distribution is reported, from the main text and the
supplements. These values are used to convert estimates to a common scale.

- Same `compound_reported`, `compound_std`, `matrix`, `exposure_window`,
  `exposure_window_detail` conventions as in `estimates`.
- `unit`: e.g. "µg/L", "ng/mL", "µg/g creatinine".
- `lod`: limit of detection (number, same unit) if reported.
- `detection_frequency`: percentage (0-100) above the LOD.
- `median`, `p25`, `p75`, `p95`, `gm`, `gsd`, `mean`, `sd`, `min`, `max`:
  as published, `null` if not reported. An "IQR" reported as one number (the
  width) goes into `notes`, not `p25`/`p75`.
- `dilution_corrected`: e.g. "specific gravity", "creatinine", "no".
- `source_location`, `source_file`, `notes`: as in `estimates`.

## 7. Before finishing

- Check every estimate against its source once more: sign, decimals, CI order,
  window, subgroup, scale.
- `ci_low <= estimate <= ci_high`; OR/RR and their bounds are positive.
- The JSON must be valid against `ai_instructions/schema.json`. Validate with:
  `Rscript tools/validate_extraction.R <PMID>`.
