# Loads the packages and the project functions used by the numbered scripts.
# Every script starts with: source(here::here("R", "setup.R"))

required_packages <- c(
  "cli", "dplyr", "fs", "here", "httr2", "openxlsx2", "pdftools", "purrr",
  "readr", "readxl", "stringi", "stringr", "tibble", "xml2", "yaml", "zip",
  "jsonlite", "jsonvalidate"
)

is_installed <- vapply(
  required_packages, requireNamespace, logical(1),
  quietly = TRUE
)
if (!all(is_installed)) {
  stop(
    "Missing R packages: ",
    paste(required_packages[!is_installed], collapse = ", "),
    ". Run 00_install_packages.R first.",
    call. = FALSE
  )
}

suppressPackageStartupMessages({
  library(cli)
  library(dplyr)
  library(fs)
  library(purrr)
  library(readr)
  library(stringr)
  library(tibble)
})

# Project functions: every file in R/ except this one
here::here("R") |>
  dir_ls(glob = "*.R") |>
  discard(\(file) path_file(file) == "setup.R") |>
  walk(\(file) source(file, encoding = "UTF-8"))
