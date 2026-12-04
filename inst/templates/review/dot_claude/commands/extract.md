---
description: Extract every article in pdf/ that has no ai_results/<PMID>.json yet
argument-hint: "[PMID ...] (optional: only these articles)"
---

Extract articles for the literature review, following the project files.

R is run with `Rscript`. If `Rscript` is not found (common on Windows), use
the full path, e.g. `"C:/Program Files/R/R-<version>/bin/Rscript.exe"`
(look in `C:/Program Files/R/`).

1. List the articles to process: if PMIDs were given ($ARGUMENTS), use them;
   otherwise run `Rscript tools/validate_extraction.R --todo`.
   If the list is empty, say that everything is already extracted and stop.
2. For each PMID, launch one subagent (general-purpose); several can run at
   the same time, each on its own article. Give it this task,
   with the Rscript command that works on this computer:
   "Read `protocol.yml` and `ai_instructions/instructions.md`, then extract
   article <PMID> from its files in `pdf/` (`<PMID>.*` and `<PMID>_supp*`;
   see `pdf/text_status.csv`) into `ai_results/<PMID>.json`, valid against
   `ai_instructions/schema.json`. Read PDFs with the Read tool (pages parameter,
   20 pages at a time); if it cannot render them, extract their text with
   the R package pdftools (`pdf_text()`) and read tables with extra care,
   since columns may be misaligned. Read Markdown copies of Word/Excel supplements directly,
   and JATS XML directly or with a short R script (package xml2). Write any
   helper script in a temporary folder, never in the project. Then run
   `Rscript tools/validate_extraction.R <PMID>` and fix the file until it is
   valid. Reply with: number of estimates, number of distributions, authors
   to contact, and the `alerts` of the file, word for word."
3. At the end, run `Rscript tools/validate_extraction.R`. Then show the user,
   in the user's language, a summary per article: numbers of estimates and
   distributions, and **every alert, explicitly** (do not only point to the
   files). End with the next step: run `04_build_tables.R`.

Do not modify files in `pdf/`, `ai_instructions/` or `R/`.
