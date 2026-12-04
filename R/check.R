# Status of the texts before extraction, and the report of what is missing.

to_fetch_path <- function() project_path("to_fetch.xlsx")

# Are supplements missing? ----------------------------------------------------
# When the article's XML lists its supplements, their number is known. For a
# PDF, the article text says whether supplementary material exists.

supplement_mention <- paste0(
  "(?i)supplementary (data|material|information)|",
  "supplemental (data|material|information)|",
  "supporting information|appendix a\\b"
)

mentions_supplements <- function(pdf_file) {
  text <- tryCatch(
    suppressMessages(pdftools::pdf_text(pdf_file)),
    error = \(e) ""
  )
  any(str_detect(text, supplement_mention))
}

# A value from the article's fetch log entry (NA if there is no entry).
log_value <- function(log_entry, column) {
  if (nrow(log_entry) == 1) log_entry[[column]] else NA_character_
}

# What is missing for an article (character vector, empty if nothing).
describe_missing <- function(pmid, log_entry, unreadable) {
  text_file <- main_text_file(pmid)
  present_files <- supplement_files(pmid)
  missing <- character()

  if (is.na(text_file)) {
    unpaywall_note <- log_value(log_entry, "note")
    missing <- if (length(present_files) > 0) {
      "Article PDF (supplements already there)"
    } else {
      "Article PDF and its supplements"
    }
    if (!is.na(unpaywall_note)) {
      missing <- str_c(missing, " - Unpaywall: ", unpaywall_note)
    }
  } else if (file_extension(text_file) == "xml") {
    # The XML lists the supplements: compare with what is there
    n_expected <- as.integer(log_value(log_entry, "n_supplements_expected"))
    missing_numbers <- setdiff(
      seq_len(coalesce(n_expected, 0L)),
      supplement_number(present_files)
    )
    if (length(missing_numbers) > 0) {
      original_names <- log_value(log_entry, "supplement_original_names") |>
        coalesce("") |>
        str_split_1(" ; ")
      missing <- str_c(
        "Supplements: ",
        str_flatten(original_names[missing_numbers], ", "),
        " (or the publisher's supplementary files)"
      )
    }
  } else if (length(present_files) == 0) {
    pdf_file <- path(texts_dir(), text_file)
    if (mentions_supplements(pdf_file)) {
      missing <- "Supplements (the article mentions supplementary material)"
    }
  }

  if (length(unreadable) > 0) {
    missing <- c(
      missing,
      str_c("Cannot read ", str_flatten(unreadable, ", "), ": save as PDF")
    )
  }
  missing
}

# Status of each article ------------------------------------------------------

# One row per included article: what is there, what is missing, and whether
# the article is ready for extraction.
text_status <- function(articles, supplements) {
  fetch_log <- read_fetch_log()
  unreadable_files <- supplements |>
    filter(status %in% c("unreadable", "failed")) |>
    pull(file)

  articles |>
    pull(pmid) |>
    map(\(article_pmid) {
      article <- filter(articles, pmid == article_pmid)
      log_entry <- filter(fetch_log, pmid == article_pmid)
      unreadable <- str_subset(unreadable_files, str_c("^", article_pmid, "_"))
      missing <- describe_missing(article_pmid, log_entry, unreadable)
      present_files <- supplement_files(article_pmid)

      tibble(
        pmid = article_pmid,
        first_author = article$first_author,
        year = article$year,
        title = article$title,
        doi = article$doi,
        pmcid = coalesce(log_value(log_entry, "pmcid"), article$pmcid),
        theme = article$theme,
        text_file = main_text_file(article_pmid),
        text_source = log_value(log_entry, "text_source"),
        supplement_files = str_flatten(present_files, " ; "),
        open_access_link = log_value(log_entry, "open_access_link"),
        ready = length(missing) == 0,
        what_is_missing = str_flatten(missing, " | ")
      )
    }) |>
    list_rbind()
}

# Outputs ---------------------------------------------------------------------

# Writes to_fetch.xlsx: the articles that are not ready, and the downloaded
# files that could not be matched. Deletes it when there is nothing left.
write_to_fetch_list <- function(status, imported) {
  to_fetch <- status |>
    filter(!ready) |>
    transmute(
      pmid,
      first_author,
      year,
      what_is_missing,
      doi_link = if_else(is_valid_doi(doi), str_c("https://doi.org/", doi), NA),
      # PMC page: supplements of author manuscripts (NIHMS) can be found there
      pmc_link = str_c("https://pmc.ncbi.nlm.nih.gov/articles/", pmcid, "/"),
      open_access_link,
      title
    )
  unknown_files <- tibble(file = character())
  if (nrow(imported) > 0) {
    unknown_files <- imported |>
      filter(is.na(pmid)) |>
      transmute(file = name, where = "downloads/")
  }

  if (nrow(to_fetch) == 0 && nrow(unknown_files) == 0) {
    if (file_exists(to_fetch_path())) file_delete(to_fetch_path())
    return(invisible(NULL))
  }

  sheets <- list(to_fetch = to_fetch)
  if (nrow(unknown_files) > 0) {
    sheets$unrecognised_files <- unknown_files
  }
  tryCatch(
    write_excel(
      sheets,
      to_fetch_path(),
      link_columns = c("doi_link", "pmc_link", "open_access_link")
    ),
    error = \(e) {
      cli_alert_danger("Could not update {.file to_fetch.xlsx}.")
      cli_alert_info("Close it in Excel or LibreOffice and refresh again.")
    }
  )
  invisible(to_fetch)
}

# Prints the summary and writes pdf/text_status.csv (read by step 2).
report_status <- function(status) {
  write_csv(status, path(texts_dir(), "text_status.csv"), na = "")

  ready_pmids <- status |> filter(ready) |> pull(pmid)
  not_ready <- filter(status, !ready)

  cli_h2("Summary")
  cli_text("{length(ready_pmids)} of {nrow(status)} articles complete.")
  if (length(ready_pmids) > 0) {
    cli_alert_success("Complete: {ready_pmids}")
  }
  if (nrow(not_ready) == 0) {
    cli_alert_success("Everything is there. Next step: extraction.")
    return(invisible(status))
  }

  cli_alert_warning("Still missing ({nrow(not_ready)} article{?s}):")
  not_ready |>
    str_glue_data("{pmid} ({first_author}, {year}): {what_is_missing}") |>
    cli_ul()

  cli_h2("What to do now")
  cli_ul(c(
    "Links are in {.file to_fetch.xlsx}. Download the files as they are
     and drop them in {.path downloads/}, then run
     {.file 02_refresh_texts.R}.",
    "Or move on to the extraction: it will use what is there."
  ))
  invisible(status)
}

# One refresh: import the downloads, convert the supplements, report.
refresh_all_texts <- function(articles) {
  imported <- import_downloads(articles)
  report_import(imported)

  supplements <- prepare_supplements()
  status <- text_status(articles, supplements)
  write_to_fetch_list(status, imported)
  report_status(status)
}
