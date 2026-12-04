# Validates extraction files against ai_instructions/schema.json.
# Used by the /extract command of Claude Code, from the terminal:
#   Rscript tools/validate_extraction.R           (all extractions)
#   Rscript tools/validate_extraction.R 42019669  (one or more PMIDs)
#   Rscript tools/validate_extraction.R --todo    (PMIDs not yet extracted)

source(here::here("R", "setup.R"))

args <- commandArgs(trailingOnly = TRUE)

if (identical(args, "--todo")) {
  cat(pmids_to_extract(), sep = "\n")
  quit(status = 0)
}

pmids <- if (length(args) == 0) NULL else args
is_valid <- validate_extractions(pmids)
quit(status = if (is_valid) 0 else 1)
