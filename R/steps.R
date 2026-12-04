# The steps of a review, as called by the numbered scripts of a review
# project. Each step reads the project settings itself, so that users never
# have to pass arguments.

#' Step 1: fetch the full texts
#'
#' Looks for the full text and the supplements of every included article of
#' the list, in open sources only: Europe PMC, NCBI PMC (and its open data on
#' AWS) and Unpaywall (published or accepted versions, never preprints).
#' Files are saved in `pdf/` under standard names (`<PMID>.xml`,
#' `<PMID>.pdf`, `<PMID>_supp1.docx`…). What could not be found is listed in
#' `to_fetch.xlsx`, to download by hand.
#'
#' Unpaywall needs an e-mail address: it is asked once in the console and
#' saved in `config_local.yml` (never shared).
#'
#' Files already downloaded by hand into `downloads/` are imported first
#' (see [refresh_texts()]).
#'
#' @return The text status of every article (invisibly).
#' @export
#' @examples
#' \dontrun{
#' # In a review project (see create_review()):
#' fetch_texts()
#' }
fetch_texts <- function() {
  cli_h1("Step 1: fetching the texts")
  config <- read_config()
  articles <- read_project_list(config)

  email <- get_unpaywall_email(config)
  if (!nzchar(email)) {
    cli_alert_warning("No e-mail address: Unpaywall search skipped.")
  }

  # Files already downloaded by hand are imported first, so that they are
  # not looked for online.
  import_downloads(articles) |>
    report_import()
  fetch_all_texts(articles, email)
  refresh_all_texts(articles)
}

#' Step 1 (again): import the files downloaded by hand
#'
#' Download the files listed in `to_fetch.xlsx` as they are, without
#' renaming them, and drop them in `downloads/` (or directly in `pdf/`).
#' This function then:
#' 1. recognises each file (which article; article or supplement) from its
#'    folder, its name or its first pages, copies it to `pdf/` under its
#'    standard name and moves the original to `downloads/imported/`;
#' 2. converts Word and Excel supplements to Markdown, and old office formats
#'    to PDF (with LibreOffice, if installed), for the extraction;
#' 3. updates `to_fetch.xlsx` with what is still missing (the file is deleted
#'    when nothing is missing).
#'
#' Run it as often as needed. It downloads nothing.
#'
#' @return The text status of every article (invisibly).
#' @export
#' @examples
#' \dontrun{
#' refresh_texts()
#' }
refresh_texts <- function() {
  cli_h1("Refreshing the texts")
  config <- read_config()
  articles <- read_project_list(config)
  refresh_all_texts(articles)
}

#' Step 3: build the review tables and check them
#'
#' Reads every extraction (`ai_results/<PMID>.json`), runs the quality checks
#' and writes one Excel file in `outputs/` with these sheets:
#' * `alerts`: what to check before using the tables;
#' * `summary`: one row per article;
#' * `estimates`: one row per estimate (long format, ready for a
#'   meta-analysis in R);
#' * `exposure_distributions`: exposure levels, to convert the estimates to a
#'   common scale;
#' * `authors_to_contact`: estimates only shown in figures;
#' * `articles`: the article list and what was extracted.
#'
#' The alerts are also shown in the console: problems found by the automatic
#' checks in red, points flagged by the AI during the extraction in yellow.
#'
#' @return The path of the Excel file (invisibly).
#' @export
#' @examples
#' \dontrun{
#' build_tables()
#' }
build_tables <- function() {
  cli_h1("Building the review tables")
  config <- read_config()
  articles <- read_project_list(config)
  if (file_exists(protocol_path())) {
    show_protocol()
  }
  tables <- assemble_tables(articles)
  output_path <- write_tables(tables)
  report_tables(tables, output_path)
  invisible(output_path)
}

# The article list named in config.yml, with its included articles only.
read_project_list <- function(config) {
  list_path <- config$article_list
  articles <- read_article_list(project_path(list_path))
  cli_alert_info("{nrow(articles)} articles included in {.file {list_path}}.")
  articles
}
