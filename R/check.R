# Status of the texts before extraction, and the list of files to fetch by hand.

to_fetch_path <- function() here::here("to_fetch.xlsx")

# Supplement confirmations ----------------------------------------------------
# When the number of supplements is unknown (PDF downloaded by hand), the
# student writes "yes" in the supplements_ok column of to_fetch.xlsx once all
# supplements are in pdf/ (or the article has none). These confirmations are
# saved in the fetch log, because a ready article leaves to_fetch.xlsx.

read_excel_confirmations <- function() {
  if (!file_exists(to_fetch_path())) {
    return(character())
  }
  to_fetch <- tryCatch(
    readxl::read_excel(to_fetch_path(), col_types = "text"),
    error = \(e) NULL
  )
  needed_columns <- c("pmid", "supplements_ok")
  if (is.null(to_fetch) || !all(needed_columns %in% names(to_fetch))) {
    return(character())
  }
  to_fetch |>
    filter(is_yes(supplements_ok)) |>
    pull(pmid)
}

update_confirmations <- function(fetch_log) {
  confirmed_pmids <- union(
    read_excel_confirmations(),
    fetch_log |> filter(is_yes(supplements_ok)) |> pull(pmid)
  )
  fetch_log <- fetch_log |>
    bind_rows(tibble(pmid = setdiff(confirmed_pmids, fetch_log$pmid))) |>
    mutate(supplements_ok = if_else(pmid %in% confirmed_pmids, "yes", NA))
  write_fetch_log(fetch_log)
  fetch_log
}

# Status of each article ------------------------------------------------------

# One row per included article: what is there, what is missing, and whether
# the article is ready for extraction.
text_status <- function(articles, supplements) {
  fetch_log <- update_confirmations(read_fetch_log())

  unreadable_files <- supplements |>
    filter(status %in% c("unreadable", "failed")) |>
    pull(file)

  articles |>
    pull(pmid) |>
    map(\(article_pmid) {
      article_status(
        article = filter(articles, pmid == article_pmid),
        log_entry = filter(fetch_log, pmid == article_pmid),
        unreadable = str_subset(unreadable_files, str_c("^", article_pmid, "_"))
      )
    }) |>
    list_rbind()
}

# A value from the article's fetch log entry (NA if there is no entry).
log_value <- function(log_entry, column) {
  if (nrow(log_entry) == 1) log_entry[[column]] else NA_character_
}

article_status <- function(article, log_entry, unreadable) {
  pmid <- article$pmid
  text_file <- main_text_file(pmid)
  present_files <- supplement_files(pmid)
  is_confirmed <- is_yes(log_value(log_entry, "supplements_ok"))

  # The number of supplements is only known when the article's XML lists them
  n_expected <- NA_integer_
  if (!is.na(text_file) && file_extension(text_file) == "xml") {
    n_expected <- as.integer(log_value(log_entry, "n_supplements_expected"))
  }
  missing_numbers <- integer()
  if (!is.na(n_expected)) {
    present_numbers <- supplement_number(present_files)
    missing_numbers <- setdiff(seq_len(n_expected), present_numbers)
  }
  original_names <- log_value(log_entry, "supplement_original_names") |>
    coalesce("") |>
    str_split_1(" ; ")

  todo <- describe_missing(
    pmid,
    has_text = !is.na(text_file),
    n_expected = n_expected,
    missing_numbers = missing_numbers,
    original_names = original_names,
    is_confirmed = is_confirmed,
    note = log_value(log_entry, "note")
  )
  if (length(unreadable) > 0) {
    unreadable_message <- str_c(
      "Unreadable format, save as PDF: ", str_flatten(unreadable, ", ")
    )
    todo$missing <- c(todo$missing, unreadable_message)
  }

  tibble(
    pmid = pmid,
    first_author = article$first_author,
    year = article$year,
    title = article$title,
    doi = article$doi,
    pmcid = coalesce(log_value(log_entry, "pmcid"), article$pmcid),
    theme = article$theme,
    text_file = text_file,
    text_source = log_value(log_entry, "text_source"),
    n_supplements_expected = n_expected,
    n_supplements_present = n_distinct(supplement_number(present_files)),
    supplement_files = str_flatten(present_files, " ; "),
    supplements_ok = if_else(is_confirmed, "yes", NA),
    open_access_link = log_value(log_entry, "open_access_link"),
    note = log_value(log_entry, "note"),
    ready = length(todo$missing) == 0,
    what_is_missing = str_flatten(todo$missing, " | "),
    files_to_add = str_flatten(todo$files, " ; ")
  )
}

# What is missing for an article, and the names to give to the files the
# student downloads. Returns a list: missing, files.
describe_missing <- function(pmid, has_text, n_expected, missing_numbers,
                             original_names, is_confirmed, note) {
  nothing_missing <- list(missing = character(), files = character())
  any_supplement_names <- str_c(
    pmid, "_supp1.<ext>, ", pmid, "_supp2.<ext>... ",
    "(in the order of the publisher's website)"
  )

  if (!has_text) {
    # The Unpaywall note says, for example, that a free version exists
    unpaywall_note <- if (is.na(note)) "" else str_c(" (Unpaywall: ", note, ")")
    return(list(
      missing = str_c(
        "Article (full-text PDF) and supplements: ",
        "download from the publisher's website", unpaywall_note
      ),
      files = c(str_c(pmid, ".pdf"), any_supplement_names)
    ))
  }

  if (is_confirmed) {
    return(nothing_missing)
  }

  if (length(missing_numbers) > 0) {
    original <- coalesce(original_names[missing_numbers], "")
    is_known <- original != ""
    supplement_labels <- if_else(
      is_known,
      str_c("supp", missing_numbers, " (", original, ")"),
      str_c("supp", missing_numbers)
    )
    file_names <- if_else(
      is_known,
      str_c(
        pmid, "_supp", missing_numbers, ".", file_extension(original),
        " (original file: ", original, ")"
      ),
      str_c(pmid, "_supp", missing_numbers, ".<ext>")
    )
    return(list(
      missing = str_c(
        "Missing supplements: ", str_flatten(supplement_labels, ", ")
      ),
      files = file_names
    ))
  }

  if (is.na(n_expected)) {
    return(list(
      missing = str_c(
        "Supplements: check on the publisher's website whether there are ",
        "any, add them, then write yes in supplements_ok"
      ),
      files = any_supplement_names
    ))
  }

  nothing_missing
}

# Outputs ---------------------------------------------------------------------

# Writes to_fetch.xlsx for the articles that are not ready, keeping the "yes"
# already entered in supplements_ok. Deletes it when everything is ready.
write_to_fetch_list <- function(status) {
  not_ready <- filter(status, !ready)
  if (nrow(not_ready) == 0) {
    if (file_exists(to_fetch_path())) file_delete(to_fetch_path())
    return(invisible(NULL))
  }

  to_fetch <- not_ready |>
    transmute(
      pmid,
      first_author,
      year,
      title,
      doi_link = if_else(is_valid_doi(doi), str_c("https://doi.org/", doi), NA),
      # PMC page: supplements of author manuscripts (NIHMS) can be found there
      pmc_link = str_c("https://pmc.ncbi.nlm.nih.gov/articles/", pmcid, "/"),
      open_access_link,
      what_is_missing,
      files_to_add,
      destination_folder = normalizePath(texts_dir(), winslash = "/"),
      supplements_ok
    )

  tryCatch(
    write_excel(
      to_fetch,
      to_fetch_path(),
      sheet = "to_fetch",
      link_columns = c("doi_link", "pmc_link", "open_access_link")
    ),
    error = \(e) {
      cli_alert_danger("Could not write {.file to_fetch.xlsx}.")
      cli_alert_info("Close it in Excel and run the script again.")
    }
  )
  invisible(to_fetch)
}

# Prints the summary and next steps, and writes pdf/text_status.csv (read by
# step 2).
report_status <- function(status) {
  write_csv(status, path(texts_dir(), "text_status.csv"), na = "")

  ready_pmids <- status |> filter(ready) |> pull(pmid)
  not_ready <- filter(status, !ready)

  cli_h2("Summary")
  cli_text("{length(ready_pmids)} of {nrow(status)} articles ready.")
  if (length(ready_pmids) > 0) {
    cli_alert_success("Ready: {ready_pmids}")
  }
  if (nrow(not_ready) == 0) {
    cli_alert_success("All ready. Next step: extraction (see the README).")
    return(invisible(status))
  }

  cli_alert_warning("To complete by hand ({nrow(not_ready)}):")
  not_ready |>
    str_glue_data("{pmid} ({first_author}, {year}): {what_is_missing}") |>
    cli_ul()

  cli_h2("What to do now")
  cli_ol(c(
    "Open {.file to_fetch.xlsx} (at the project root).",
    "For each row, open the DOI link through your institution's access.",
    "Download what the {.field what_is_missing} column lists.",
    "Rename each file as in {.field files_to_add}; put it in {.path pdf/}.",
    "Once an article's supplements are all there, write {.val yes} in
     {.field supplements_ok}; do the same if it has none.",
    "Save and close {.file to_fetch.xlsx}, then run {.file 02_check_texts.R}."
  ))
  invisible(status)
}
