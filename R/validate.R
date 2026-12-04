# Checks that the extraction files (ai_results/<PMID>.json) are valid against
# ai_instructions/schema.json, and runs a few simple checks on the values that
# a schema cannot express (CI order, positive ratios).

ai_results_dir <- function() project_path("ai_results")

schema_path <- function() project_path("ai_instructions", "schema.json")

extraction_path <- function(pmid) {
  path(ai_results_dir(), str_c(pmid, ".json"))
}

#' Articles still to extract
#'
#' Used by the `/extract` command of Claude Code to find the articles that
#' have a full text in `pdf/` but no extraction in `ai_results/` yet.
#'
#' @return A character vector of PMIDs.
#' @export
#' @examples
#' \dontrun{
#' pmids_to_extract()
#' }
pmids_to_extract <- function() {
  extracted <- ai_results_dir() |>
    dir_ls(glob = "*.json") |>
    path_file() |>
    path_ext_remove()
  texts <- texts_dir() |>
    dir_ls(regexp = "/[0-9]+[.](xml|pdf)$") |>
    path_file() |>
    path_ext_remove() |>
    unique()
  setdiff(texts, extracted)
}

make_validator <- function() {
  jsonvalidate::json_validator(schema_path(), engine = "ajv")
}

# Returns a character vector of problems (empty when the file is fine).
schema_problems <- function(file, validator) {
  is_valid <- validator(file, verbose = TRUE, greedy = TRUE)
  if (is_valid) {
    return(character())
  }
  errors <- attr(is_valid, "errors")
  str_c(errors$instancePath, " ", errors$message)
}

ratio_types <- c("OR", "RR", "IRR", "HR", "PR")

value_problems <- function(file) {
  estimates <- jsonlite::read_json(file)$estimates
  if (length(estimates) == 0) {
    return(character())
  }
  estimates |>
    imap(\(estimate, i) estimate_problems(estimate, i)) |>
    list_c() |>
    as.character()
}

estimate_problems <- function(estimate, i) {
  value <- estimate$estimate
  low <- estimate$ci_low %||% NA
  high <- estimate$ci_high %||% NA
  problems <- character()
  label <- str_glue("estimate {i} ({estimate$source_location})")
  if (!is.na(low) && !is.na(high) && !(low <= value && value <= high)) {
    problems <- c(problems, str_glue("{label}: not inside its CI"))
  }
  is_ratio <- estimate$effect_type %in% ratio_types
  if (is_ratio && any(c(value, low, high) <= 0, na.rm = TRUE)) {
    problems <- c(problems, str_glue("{label}: ratio not positive"))
  }
  problems
}

#' Check the extraction files
#'
#' Checks that each extraction (`ai_results/<PMID>.json`) is valid against
#' the schema (`ai_instructions/schema.json`), and that every estimate lies
#' inside its confidence interval and every ratio (OR, RR…) is positive.
#' Used by the `/extract` command of Claude Code after each article.
#'
#' @param pmids PMIDs to check (`NULL`: every extraction of the project).
#' @return `TRUE` when every file is valid, `FALSE` otherwise. Problems are
#'   shown in the console.
#' @export
#' @examples
#' \dontrun{
#' validate_extractions()
#' validate_extractions("42019669")
#' }
validate_extractions <- function(pmids = NULL) {
  files <- if (is.null(pmids)) {
    dir_ls(ai_results_dir(), glob = "*.json")
  } else {
    extraction_path(pmids)
  }
  validator <- make_validator()
  results <- map_lgl(files, \(file) validate_file(file, validator))
  all(results)
}

validate_file <- function(file, validator) {
  name <- path_file(file)
  if (!file_exists(file)) {
    cli_alert_danger("{name}: file not found.")
    return(FALSE)
  }
  problems <- schema_problems(file, validator)
  if (length(problems) == 0) {
    problems <- value_problems(file)
  }
  if (length(problems) == 0) {
    cli_alert_success("{name}: valid.")
    return(TRUE)
  }
  cli_alert_danger("{name}: {length(problems)} problem{?s}:")
  cli_ul(head(problems, 30))
  FALSE
}
