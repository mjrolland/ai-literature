# =============================================================================
# 02 - Refresh: import the files downloaded by hand, see what is missing
# =============================================================================
# Click "Source" (RStudio) or "Run" (Positron) to run this script.
#
# Download the files listed in to_fetch.xlsx as they are (no renaming) and
# drop them in downloads/ (or directly in pdf/). This script then:
#   1. recognises each file (which article, article or supplement) and copies
#      it to pdf/ under its standard name; the original goes to
#      downloads/imported/;
#   2. converts Word, Excel and old office supplements for the extraction;
#   3. updates to_fetch.xlsx with what is still missing.
# Run it as often as you like. It downloads nothing.

if (!requireNamespace("here", quietly = TRUE)) {
  stop("Run 00_install_packages.R first.", call. = FALSE)
}
source(here::here("R", "setup.R"))

cli_h1("Refreshing the texts")

config <- read_config()
articles <- read_article_list(here::here(config$article_list))

refresh_texts(articles)
