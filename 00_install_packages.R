# =============================================================================
# 00 - Install the R packages used by the project (run once)
# =============================================================================
# Click "Source" (RStudio) or "Run" (Positron) to run this script.

packages <- c(
  "cli", "dplyr", "fs", "here", "httr2", "openxlsx2", "pdftools", "purrr",
  "readr", "readxl", "stringi", "stringr", "tibble", "xml2", "yaml", "zip",
  "jsonlite", "jsonvalidate"
)

is_installed <- function(packages) {
  vapply(packages, requireNamespace, logical(1), quietly = TRUE)
}

to_install <- packages[!is_installed(packages)]
if (length(to_install) > 0) {
  message("Installing: ", paste(to_install, collapse = ", "))
  install.packages(to_install, repos = "https://cloud.r-project.org")
}

still_missing <- packages[!is_installed(packages)]
if (length(still_missing) > 0) {
  stop(
    "Installation incomplete, missing packages: ",
    paste(still_missing, collapse = ", "),
    ". Run the script again or ask for help.",
    call. = FALSE
  )
}

cli::cli_alert_success("All packages are installed.")
cli::cli_alert_info("Next step: run {.file 01_fetch_texts.R}.")
