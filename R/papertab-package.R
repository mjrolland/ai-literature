#' @keywords internal
#' @import cli
#' @import dplyr
#' @import fs
#' @import purrr
#' @import stringr
#' @importFrom readr read_csv write_csv write_lines cols col_character
#' @importFrom rlang %||% .env
#' @importFrom stats na.omit
#' @importFrom utils head tail
#' @importFrom zip zip_list
"_PACKAGE"

# Column names used inside dplyr verbs (data masking), declared so that
# R CMD check does not report them as undefined variables.
utils::globalVariables(c(
  "PMID", "Publication Year", "Title", "alert", "block", "block_title",
  "doi", "first_author", "found_by", "identified_by", "included",
  "is_article", "is_empty_row", "is_supp", "n_supplements_expected",
  "name", "number", "open_access_link", "original_name", "pmcid", "pmid",
  "ready", "role", "saved_as", "status", "stem_pmid", "study_id",
  "theme", "title", "what_is_missing", "year", "text_file", "stem", "text"
))
