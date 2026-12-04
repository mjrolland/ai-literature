# =============================================================================
# 01 - Fetch the open-access full texts and supplements
# =============================================================================
# Click "Source" (RStudio) or "Run" (Positron) to run this script.
#
# This script:
#   1. reads the article list set in config.yml (articles with included = yes);
#   2. downloads what is open access (Europe PMC / PMC, then Unpaywall) to the
#      pdf/ folder: <PMID>.xml or <PMID>.pdf, <PMID>_supp1.<ext>...;
#   3. converts Word and Excel supplements to text for the extraction;
#   4. writes to_fetch.xlsx: what has to be downloaded by hand.
# Then download those files as they are, drop them in downloads/ and run
# 02_refresh_texts.R.
#
# It is safe to run again: files already in pdf/ are not downloaded again.

if (!requireNamespace("here", quietly = TRUE)) {
  stop("Run 00_install_packages.R first.", call. = FALSE)
}
source(here::here("R", "setup.R"))

cli_h1("Step 1: fetching the texts")

config <- read_config()
list_path <- config$article_list
articles <- read_article_list(here::here(list_path))
cli_alert_info("{nrow(articles)} articles included in {.file {list_path}}.")

email <- get_unpaywall_email(config)
if (!nzchar(email)) {
  cli_alert_warning("No e-mail address: Unpaywall search skipped.")
}

# Files already downloaded by hand are imported first, so that the script
# does not look for them online.
import_downloads(articles) |>
  report_import()

fetch_texts(articles, email)
refresh_texts(articles)
