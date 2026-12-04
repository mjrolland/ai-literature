# The article list: a PubMed export on a single sheet, with two added columns,
# "included" (yes / no) and "theme" (optional, groups articles into sections).
# Also converts the old list format (list_veronica.xlsx) to this one.

pubmed_columns <- c(
  pmid = "PMID",
  title = "Title",
  first_author = "First Author",
  year = "Publication Year",
  pmcid = "PMCID",
  doi = "DOI"
)

# "yes", "y", "oui", "1", "x" and "true" all mean yes.
is_yes <- function(x) {
  x |>
    as.character() |>
    str_trim() |>
    str_to_lower() |>
    is.element(c("yes", "y", "oui", "o", "1", "x", "true"))
}

# A DOI starts with "10.", then a registrant code, a slash and a suffix.
is_valid_doi <- function(doi) {
  !is.na(doi) & str_detect(doi, "^10\\.[0-9]{4,9}/\\S+$")
}

# Reading the list ------------------------------------------------------------

#' Read an article list
#'
#' Reads a PubMed export saved as an Excel file (single sheet), with an added
#' `included` column (yes / no; oui / non, y / n, x, 1 also work) and an
#' optional `theme` column that groups articles into sections in the summary.
#'
#' @param path Path of the Excel file.
#' @return A tibble of the included articles, with short column names:
#'   `pmid`, `title`, `first_author`, `year`, `pmcid`, `doi`, `theme`, plus
#'   the other columns of the export.
#' @export
#' @examples
#' list_path <- system.file("extdata", "article_list_example.xlsx",
#'   package = "papertab"
#' )
#' read_article_list(list_path)
read_article_list <- function(path) {
  if (!file_exists(path)) {
    cli_abort(c(
      "Article list not found: {.file {path}}.",
      "i" = "Check the {.field article_list} setting in {.file config.yml}."
    ))
  }
  articles <- readxl::read_excel(path, sheet = 1, col_types = "text")
  check_list_columns(articles, path)

  articles <- articles |>
    rename(all_of(pubmed_columns)) |>
    filter(!is.na(pmid), str_trim(pmid) != "") |>
    mutate(
      # PMIDs stored as numbers in Excel can come back as "38614325.0"
      pmid = pmid |> str_trim() |> str_remove("\\.0+$"),
      doi = doi |> str_trim() |> na_if(""),
      pmcid = pmcid |> str_trim() |> na_if("")
    )
  if (!"theme" %in% names(articles)) {
    articles <- mutate(articles, theme = NA_character_)
  }

  duplicated_pmids <- unique(articles$pmid[duplicated(articles$pmid)])
  if (length(duplicated_pmids) > 0) {
    cli_alert_warning("PMIDs listed twice (kept once): {duplicated_pmids}")
    articles <- distinct(articles, pmid, .keep_all = TRUE)
  }

  included_articles <- filter(articles, is_yes(included))
  if (nrow(included_articles) == 0) {
    cli_abort("No article marked {.val yes} in the {.field included} column.")
  }

  pmids_with_bad_doi <- included_articles |>
    filter(!is_valid_doi(doi)) |>
    pull(pmid)
  if (length(pmids_with_bad_doi) > 0) {
    cli_alert_warning("Missing or malformed DOI for: {pmids_with_bad_doi}")
  }

  included_articles
}

check_list_columns <- function(articles, path) {
  missing_columns <- setdiff(c(pubmed_columns, "included"), names(articles))
  if (length(missing_columns) > 0) {
    cli_abort(c(
      "Missing columns in {.file {path_file(path)}}: {missing_columns}.",
      "i" = "Expected: the PubMed export plus an {.field included} column."
    ))
  }
}

# Converting the old format ---------------------------------------------------

#' Convert an article list from the old format
#'
#' Old format: the full PubMed export on one sheet, and the selected articles
#' on another, in blocks separated by empty rows; a block may start with a
#' title row (such as "ADHD"), which becomes the theme of its articles.
#' New format (see [read_article_list()]): the full PubMed export on a single
#' sheet, plus `included` and `theme` columns.
#'
#' @param path Path of the old Excel file.
#' @param output_path Path of the new Excel file.
#' @param raw_sheet Sheet holding the full PubMed export.
#' @param selection_sheet Sheet holding the selected articles, in blocks.
#' @param blocks Numbers of the blocks to mark as included (`NULL`: all).
#' @return A list with the numbers of articles in total, included, added
#'   (selected but missing from the export) and of blocks.
#' @export
#' @examples
#' \dontrun{
#' convert_old_list(
#'   "data/old_list.xlsx", "data/articles.xlsx",
#'   raw_sheet = 1, selection_sheet = 3, blocks = 1
#' )
#' }
convert_old_list <- function(path, output_path,
                             raw_sheet = 1,
                             selection_sheet = 3,
                             blocks = NULL) {
  raw_export <- readxl::read_excel(path, sheet = raw_sheet, col_types = "text")
  selection <- read_selection_blocks(path, selection_sheet)

  kept_articles <- selection
  if (!is.null(blocks)) {
    kept_articles <- filter(selection, block %in% blocks)
  }

  # Selected articles missing from the raw export are added at the end
  missing_from_export <- selection |>
    filter(!PMID %in% raw_export$PMID) |>
    select(any_of(names(raw_export)))

  article_list <- raw_export |>
    bind_rows(missing_from_export) |>
    mutate(
      included = if_else(PMID %in% kept_articles$PMID, "yes", "no"),
      theme = selection$theme[match(PMID, selection$PMID)],
      `Publication Year` = as.integer(`Publication Year`)
    ) |>
    # Included articles first, in the order of the selection sheet
    arrange(included != "yes", match(PMID, selection$PMID))

  write_excel(list(articles = article_list), output_path)

  list(
    n_total = nrow(article_list),
    n_included = sum(article_list$included == "yes"),
    n_added = nrow(missing_from_export),
    n_blocks = max(selection$block)
  )
}

# Reads the selection sheet: one row per article, with its block number and
# the block title as theme.
read_selection_blocks <- function(path, sheet) {
  readxl::read_excel(path, sheet = sheet, col_types = "text") |>
    mutate(
      is_empty_row = if_all(everything(), \(x) is.na(x) | str_trim(x) == ""),
      is_article = str_detect(PMID, "^[0-9]+$") %in% TRUE,
      # A new block starts at each empty row that follows a non-empty row
      block = cumsum(is_empty_row & !lag(is_empty_row, default = TRUE)) + 1,
      block_title = if_else(
        !is_empty_row & !is_article,
        coalesce(Title, PMID),
        NA
      )
    ) |>
    group_by(block) |>
    mutate(theme = first(na.omit(block_title))) |>
    ungroup() |>
    filter(is_article) |>
    mutate(block = dense_rank(block))
}
