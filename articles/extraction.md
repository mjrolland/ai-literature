# How the extraction works

The extraction is the only step done by an AI model. Everything that
defines it lives in plain files of the review project, so that it can be
read, discussed and versioned like the rest of the review.

## The files

| File | Role |
|----|----|
| `protocol.yml` | Scope of the review: exposure family, main outcome, which outcomes to extract. Written by [`set_protocol()`](https://mjrolland.github.io/papertab/reference/set_protocol.md). |
| `ai_instructions/instructions.md` | What to extract and how: rules, field by field. |
| `ai_instructions/schema.json` | The exact structure of the output (JSON Schema). |
| `ai_results/<PMID>.json` | The output: one file per article. |
| `.claude/commands/extract.md` | The `/extract` command of Claude Code. |

`/extract` gives each article to a separate Claude Code agent, which
reads the protocol, the instructions and every file of the article in
`pdf/` (text, tables, supplements), writes the JSON file, and checks it
with
[`validate_extractions()`](https://mjrolland.github.io/papertab/reference/validate_extractions.md)
until it is valid.

## The rules the AI follows

- **Copy, never compute.** Numbers are copied exactly as published, with
  their scale: no exponentiation, no rescaling, no standard error
  derived from a CI. These conversions are done later, in R, where they
  can be checked.
- **Never guess.** When a value is not reported, it is left empty; when
  the scale of an estimate is not stated, it is recorded as `other` with
  an explanation.
- **Everything, then filter.** All models (crude, adjusted,
  sensitivity), all exposure windows and all subgroups are extracted;
  you select later. Only single-pollutant models and sums of metabolites
  go into the estimates table; mixture and co-pollutant models are
  described in the summary.
- **Never read figures.** Estimates only shown in figures go to the list
  of authors to contact.
- **Trace every value** to its table and file.
- **Raise alerts** for anything you need to know: outcome not matching
  the protocol, only an author manuscript available, inconsistencies in
  the article, ambiguous units…

## Checks

Each file is checked against the schema (types, allowed values, required
fields), then
[`build_tables()`](https://mjrolland.github.io/papertab/reference/build_tables.md)
checks that estimates lie inside their confidence intervals, that ratios
are positive, that DOIs match the article list, that sample sizes are
consistent, and that every included article has been extracted.

These checks catch format errors, not reading errors: a value copied
from the wrong row is still a valid number. Checking a sample of values
against the articles by hand remains necessary.

## Changing the instructions

The instructions are a text file: you can adapt them to a review (for
example to describe how a cohort reports its exposure windows). Keep the
schema and the instructions consistent, and re-extract the articles
after a change.

## Later: the Anthropic API

The same instructions and schema will be used to extract through the
Anthropic API directly from R, for larger reviews. Only this step will
change; the texts, the protocol and the tables stay the same.
