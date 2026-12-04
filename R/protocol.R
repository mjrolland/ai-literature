# The review protocol: the scope choices of each review (exposure family,
# main outcome, which outcomes to extract), asked to the user and saved in
# protocol.yml. The extraction instructions read this file.

protocol_path <- function() project_path("protocol.yml")

outcome_scopes <- c(
  main_outcome_only = "Only the main outcome (same construct, any instrument)",
  related_outcomes = "The main outcome and closely related outcomes",
  broad_domain = "Every outcome of a broad domain (e.g. neurodevelopment)",
  all_outcomes = "Every outcome reported in the articles"
)

read_protocol <- function() {
  if (!file_exists(protocol_path())) {
    return(list())
  }
  yaml::read_yaml(protocol_path())
}

# Asking questions in the console ---------------------------------------------

# Asks for a text answer; pressing Enter keeps the current value.
ask_text <- function(question, current = NULL) {
  cli_text("")
  cli_text("{.strong {question}}")
  if (!is.null(current) && nzchar(current)) {
    cli_text("Current answer: {.val {current}} (press Enter to keep it)")
  }
  answer <- str_trim(readline("> "))
  if (answer == "" && !is.null(current)) current else answer
}

# Asks to pick one of `choices` (a named vector: code = label). Returns the
# code. Pressing Enter keeps the current choice.
ask_choice <- function(question, choices, current = NULL) {
  cli_text("")
  cli_text("{.strong {question}}")
  cli_ol(unname(choices))
  if (!is.null(current) && current %in% names(choices)) {
    current_number <- match(current, names(choices))
    cli_text("Current answer: {current_number} (press Enter to keep it)")
  }
  repeat {
    answer <- str_trim(readline("Number: "))
    if (answer == "" && !is.null(current)) {
      return(current)
    }
    number <- suppressWarnings(as.integer(answer))
    if (!is.na(number) && number %in% seq_along(choices)) {
      return(names(choices)[number])
    }
    cli_alert_warning("Type a number between 1 and {length(choices)}.")
  }
}

# Setting the protocol --------------------------------------------------------

#' Step 2: set the review protocol
#'
#' Asks a few questions in the console (review title, exposure family, main
#' outcome, which outcomes to extract) and saves the answers in
#' `protocol.yml`, which the AI reads before extracting. A dated copy is kept
#' in `outputs/` whenever the protocol changes. Run it again to change an
#' answer: pressing Enter keeps the current one.
#'
#' Outcome scopes:
#' * only the main outcome (same construct, any instrument); borderline
#'   outcomes are extracted but flagged `uncertain`;
#' * the main outcome and closely related outcomes (listed by you);
#' * every outcome of a broad domain (e.g. neurodevelopment);
#' * every outcome reported.
#'
#' @return The protocol, as a list (invisibly).
#' @export
#' @examples
#' \dontrun{
#' set_protocol()
#' }
set_protocol <- function() {
  if (!interactive()) {
    cli_abort("Run this script in RStudio or Positron: it asks questions.")
  }
  current <- read_protocol()

  protocol <- list(
    review_title = ask_text(
      "Short title of the review?",
      current$review_title
    ),
    exposure_family = ask_text(
      "Exposure family (e.g. organophosphate esters (OPE), phthalates, PFAS)?",
      current$exposure_family
    ),
    main_outcome = ask_text(
      "Main outcome of the review (e.g. autistic traits measured by the SRS)?",
      current$main_outcome
    ),
    outcome_scope = ask_choice(
      "Which outcomes should the estimates table include?",
      outcome_scopes,
      current$outcome_scope
    )
  )
  if (protocol$outcome_scope %in% c("related_outcomes", "broad_domain")) {
    protocol$outcome_scope_detail <- ask_text(
      "Which outcomes count as related, or which domain?",
      current$outcome_scope_detail
    )
  }
  protocol$notes <- ask_text(
    "Anything else the extraction should know? (Enter to skip)",
    current$notes %||% ""
  )
  protocol$updated <- format(Sys.time(), "%Y-%m-%d %H:%M")

  yaml::write_yaml(protocol, protocol_path())
  archive_protocol()
  report_next_extraction()
  invisible(protocol)
}

# The extraction is the only step that is not an R script: say how to run it.
report_next_extraction <- function() {
  cli_alert_success("Protocol saved in {.file protocol.yml}.")
  cli_text("Next, extract the articles with Claude Code:")
  cli_ol(c(
    "Open the {.strong Terminal} tab (not the Console).",
    "Type {.code claude} and press Enter.",
    "Type {.code /extract} and press Enter.",
    "When it is done, run {.file 04_build_tables.R}."
  ))
  install_help <- paste0(
    "https://mjrolland.github.io/papertab/articles/papertab.html",
    "#installing-claude-code"
  )
  cli_alert_info(
    "{.code claude} not recognized? Install Claude Code: {.url {install_help}}"
  )
}

# Saves a dated copy of protocol.yml in outputs/, to keep track of the
# choices used at each run. No new copy when the protocol has not changed
# since the last one.
archive_protocol <- function() {
  dir_create(outputs_dir())
  archives <- dir_ls(outputs_dir(), glob = "*/protocol_*.yml")
  latest <- tail(sort(archives), 1)
  if (length(latest) == 1 && same_content(latest, protocol_path())) {
    return(invisible(latest))
  }
  stamp <- format(Sys.time(), "%Y%m%d-%H%M%S")
  archive_path <- path(outputs_dir(), str_c("protocol_", stamp, ".yml"))
  file_copy(protocol_path(), archive_path)
  invisible(archive_path)
}

#' Show the review protocol
#'
#' Prints the scope choices saved in `protocol.yml` by [set_protocol()].
#'
#' @param protocol The protocol, as a list. By default, read from
#'   `protocol.yml`.
#' @return Nothing; called for its console output.
#' @export
#' @examples
#' show_protocol(list(
#'   review_title = "Phthalates and IQ",
#'   exposure_family = "phthalates",
#'   main_outcome = "IQ",
#'   outcome_scope = "main_outcome_only"
#' ))
show_protocol <- function(protocol = read_protocol()) {
  cli_h2("Protocol")
  cli_ul(c(
    "Review: {protocol$review_title}",
    "Exposure family: {protocol$exposure_family}",
    "Main outcome: {protocol$main_outcome}",
    "Outcomes to extract: {outcome_scopes[[protocol$outcome_scope]]}"
  ))
  if (nzchar(protocol$outcome_scope_detail %||% "")) {
    cli_text("Detail: {protocol$outcome_scope_detail}")
  }
}
