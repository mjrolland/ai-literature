---
description: Extract every article in pdf/ that has no extractions/<PMID>.json yet
argument-hint: "[PMID ...] (optional: only these articles)"
---

Extract articles for the literature review, following the project files.

1. List the articles to process: if PMIDs were given ($ARGUMENTS), use them;
   otherwise run `Rscript tools/validate_extraction.R --todo`.
   If the list is empty, say that everything is already extracted and stop.
2. For each PMID, launch one subagent (general-purpose), one article at a
   time, with this task:
   "Read `protocol.yml` and `extraction/instructions.md`, then extract
   article <PMID> from its files in `pdf/` (`<PMID>.*` and
   `<PMID>_supp*`; see `pdf/text_status.csv`) into
   `extractions/<PMID>.json`, valid against `extraction/schema.json`.
   Then run `Rscript tools/validate_extraction.R <PMID>` and fix the file
   until it is valid. Reply with: number of estimates, number of
   distributions, authors to contact, and anything the reviewer should
   check first."
3. At the end, run `Rscript tools/validate_extraction.R` and give the user a
   short summary per article (in the user's language), with what to check.

Do not modify files in `pdf/`, `extraction/` or `R/`.
