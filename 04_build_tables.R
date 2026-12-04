# =============================================================================
# 04 - Build the output tables and check them
# =============================================================================
# Click "Source" (RStudio) or "Run" (Positron) to run this script.
#
# Run it after the extraction (step 2). It reads every extractions/<PMID>.json
# and writes one Excel file in outputs/ with these sheets:
#   alerts                  what to check before using the tables
#   summary                 one row per article
#   estimates               one row per estimate (long format, for R)
#   exposure_distributions  exposure levels, to convert the estimates
#   authors_to_contact      estimates only shown in figures
#   articles                the article list and what was extracted
# The alerts are also shown in the console: read them.

if (!requireNamespace("here", quietly = TRUE)) {
  stop("Run 00_install_packages.R first.", call. = FALSE)
}
source(here::here("R", "setup.R"))

cli_h1("Building the review tables")

config <- read_config()
articles <- read_article_list(here::here(config$article_list))
if (file_exists(protocol_path())) {
  show_protocol()
}

tables <- build_tables(articles)
output_path <- write_tables(tables)
report_tables(tables, output_path)
