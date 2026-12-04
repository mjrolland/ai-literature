# =============================================================================
# 02 - Check that all texts are ready for extraction
# =============================================================================
# Click "Source" (RStudio) or "Run" (Positron) to run this script.
#
# Run it after adding to pdf/ the files listed in to_fetch.xlsx. It downloads
# nothing: it converts new Word / Excel supplements, reports what is still
# missing and updates to_fetch.xlsx.

if (!requireNamespace("here", quietly = TRUE)) {
  stop("Run 00_install_packages.R first.", call. = FALSE)
}
source(here::here("R", "setup.R"))

cli_h1("Checking the texts before extraction")

config <- read_config()
articles <- read_article_list(here::here(config$article_list))

# Files in pdf/ must be named <PMID>.pdf, <PMID>.xml or <PMID>_supp<n>.<ext>
expected_name <- str_c(
  "^[0-9]+",
  "([.](xml|pdf)|_supp[0-9]+(_[0-9]+)?[.][A-Za-z0-9]+([.]md)?)$"
)
files_in_folder <- dir_ls(texts_dir(), type = "file") |>
  path_file() |>
  setdiff(c("fetch_log.csv", "text_status.csv"))

# Badly named files (for example the name given by the publisher)
badly_named <- str_subset(files_in_folder, expected_name, negate = TRUE)
if (length(badly_named) > 0) {
  cli_alert_warning("Badly named files in {.path pdf/}, they will not be read:")
  cli_ul(badly_named)
  cli_text("Rename them {.file <PMID>.pdf} or {.file <PMID>_supp1.<ext>}...")
}

# Files of articles that are not in the list of included articles
not_included <- files_in_folder |>
  str_subset(expected_name) |>
  str_extract("^[0-9]+") |>
  unique() |>
  setdiff(articles$pmid)
if (length(not_included) > 0) {
  cli_alert_info("Ignored, not in the included articles: {not_included}")
}

supplements <- prepare_supplements()
status <- text_status(articles, supplements)
write_to_fetch_list(status)
report_status(status)
