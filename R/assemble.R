# Step 3: reads every extraction (ai_results/<PMID>.json), builds the tables
# of the output Excel file and runs the quality checks. Problems found by the
# checks and alerts written during the extraction are shown in the console
# and in the first sheet of the Excel file.

# Reading the extractions -----------------------------------------------------

read_extractions <- function() {
  files <- dir_ls(ai_results_dir(), glob = "*.json")
  files |>
    map(\(file) jsonlite::read_json(file, simplifyVector = FALSE)) |>
    set_names(path_ext_remove(path_file(files))) |>
    make_study_ids_unique()
}

# Two articles by the same first author in the same year get the same
# study_id (e.g. Wang_2026): add a, b, c… in PMID order.
make_study_ids_unique <- function(extractions) {
  ids <- map_chr(extractions, \(extraction) extraction$study$study_id)
  for (id in unique(ids[duplicated(ids)])) {
    positions <- which(ids == id)
    for (k in seq_along(positions)) {
      new_id <- str_c(id, letters[k])
      extractions[[positions[k]]]$study$study_id <- new_id
    }
  }
  extractions
}

# Turns a list of JSON records (lists) into a tibble: one row per record,
# JSON null becoming NA.
records_to_tibble <- function(records) {
  records |>
    map(\(record) {
      record |>
        map(\(value) if (is.null(value)) NA else value) |>
        as_tibble()
    }) |>
    bind_rows()
}

# Identification columns put in front of every row of the long tables.
study_keys <- function(extraction, pmid) {
  tibble(
    study_id = extraction$study$study_id,
    pmid = pmid,
    doi = extraction$study$doi %||% NA_character_,
    cohort = extraction$study$cohort %||% NA_character_,
    country = extraction$study$country %||% NA_character_
  )
}

# Binds one part of every extraction (estimates, exposure_distributions…)
# into one table, with the study keys in front.
long_table <- function(extractions, part) {
  extractions |>
    imap(\(extraction, pmid) {
      rows <- records_to_tibble(extraction[[part]])
      if (nrow(rows) == 0) {
        return(NULL)
      }
      bind_cols(study_keys(extraction, pmid), rows)
    }) |>
    bind_rows()
}

# Tables ----------------------------------------------------------------------

summary_table <- function(extractions, articles) {
  extractions |>
    imap(\(extraction, pmid) {
      extraction$study |>
        records_to_tibble_one() |>
        mutate(
          pmid = pmid,
          n_estimates = length(extraction$estimates),
          alerts = str_c(unlist(extraction$extraction$alerts), collapse = "\n")
        )
    }) |>
    bind_rows() |>
    left_join(select(articles, pmid, theme), by = "pmid") |>
    arrange(theme, year, study_id) |>
    relocate(theme, study_id, pmid)
}

records_to_tibble_one <- function(record) records_to_tibble(list(record))

alerts_table <- function(extractions, checks) {
  from_extraction <- extractions |>
    imap(\(extraction, pmid) {
      tibble(
        pmid = pmid,
        study_id = extraction$study$study_id,
        found_by = "extraction",
        alert = as.character(unlist(extraction$extraction$alerts))
      )
    }) |>
    bind_rows()
  bind_rows(from_extraction, checks) |>
    arrange(pmid, found_by)
}

# Quality checks --------------------------------------------------------------

# Each check returns a tibble (pmid, alert); found_by is added at the end.
check_missing_extractions <- function(extractions, articles) {
  missing <- setdiff(articles$pmid, names(extractions))
  tibble(
    pmid = missing,
    alert = "No extraction for this article (no text in pdf/ yet?)."
  )
}

check_schema <- function(extractions) {
  validator <- make_validator()
  names(extractions) |>
    map(\(pmid) {
      problems <- schema_problems(extraction_path(pmid), validator)
      tibble(
        pmid = rep(pmid, length(problems)),
        alert = str_c("Invalid JSON: ", problems)
      )
    }) |>
    bind_rows()
}

check_doi <- function(extractions, articles) {
  extractions |>
    imap(\(extraction, pmid) {
      doi <- extraction$study$doi
      listed <- articles$doi[articles$pmid == pmid]
      alerts <- character()
      if (is.null(doi) || !is_valid_doi(doi)) {
        alerts <- "DOI missing or badly formatted."
      } else if (length(listed) == 1 && !is.na(listed) &&
                   str_to_lower(doi) != str_to_lower(listed)) {
        alerts <- str_glue("DOI {doi} differs from the list ({listed}).")
      }
      tibble(pmid = rep(pmid, length(alerts)), alert = alerts)
    }) |>
    bind_rows()
}

# The N of the summary should be the N of at least one main single-pollutant
# model in the whole sample (other windows or outcomes may have smaller Ns).
# Differences are reported, not corrected.
check_sample_size <- function(extractions) {
  extractions |>
    imap(\(extraction, pmid) {
      n_summary <- extraction$study$sample_size
      main_n <- extraction$estimates |>
        keep(\(e) isTRUE(e$is_main_model) && e$subgroup == "overall") |>
        map(\(e) e$n) |>
        compact() |>
        unlist() |>
        unique()
      if (is.null(n_summary) || length(main_n) == 0 ||
            n_summary %in% main_n) {
        return(NULL)
      }
      tibble(
        pmid = pmid,
        alert = str_glue(
          "Sample size {n_summary} in the summary, but main models use ",
          "N = {str_c(main_n, collapse = ', ')}: check."
        )
      )
    }) |>
    bind_rows()
}

check_estimate_values <- function(extractions) {
  extractions |>
    imap(\(extraction, pmid) {
      problems <- extraction$estimates |>
        imap(\(estimate, i) estimate_problems(estimate, i)) |>
        list_c() |>
        as.character()
      tibble(pmid = rep(pmid, length(problems)), alert = problems)
    }) |>
    bind_rows()
}

check_relevance <- function(extractions) {
  extractions |>
    imap(\(extraction, pmid) {
      relevance <- map_chr(extraction$estimates, \(e) e$outcome_relevance)
      alert <- if (length(relevance) == 0) {
        "No estimate extracted for this article."
      } else if (!"main" %in% relevance) {
        "No estimate for the main outcome: only 'related' or 'uncertain'."
      }
      if (is.null(alert)) NULL else tibble(pmid = pmid, alert = alert)
    }) |>
    bind_rows()
}

run_checks <- function(extractions, articles) {
  bind_rows(
    check_missing_extractions(extractions, articles),
    check_schema(extractions),
    check_doi(extractions, articles),
    check_sample_size(extractions),
    check_estimate_values(extractions),
    check_relevance(extractions)
  ) |>
    mutate(
      alert = as.character(alert),
      found_by = "automatic check",
      study_id = map_chr(pmid, \(id) study_label(id, extractions, articles))
    )
}

# Study id of an extracted article, or "First author Year" from the list.
study_label <- function(pmid, extractions, articles) {
  study_id <- extractions[[pmid]]$study$study_id
  if (!is.null(study_id)) {
    return(study_id)
  }
  article <- articles[articles$pmid == pmid, ]
  str_c(article$first_author, " ", article$year)
}

# Building the Excel file -----------------------------------------------------

assemble_tables <- function(articles) {
  extractions <- read_extractions()
  if (length(extractions) == 0) {
    cli_abort(c(
      "No extraction found in {.file ai_results/}.",
      "i" = paste(
        "Extract the articles first: in the Terminal tab (not the",
        "Console), type {.code claude}, then {.code /extract}."
      )
    ))
  }
  unlisted <- setdiff(names(extractions), articles$pmid)
  if (length(unlisted) > 0) {
    cli_alert_warning(
      "Extractions not in the article list (left out): {unlisted}"
    )
    extractions <- extractions[setdiff(names(extractions), unlisted)]
  }

  checks <- run_checks(extractions, articles)
  list(
    alerts = alerts_table(extractions, checks),
    summary = summary_table(extractions, articles),
    estimates = long_table(extractions, "estimates"),
    exposure_distributions = long_table(extractions, "exposure_distributions"),
    authors_to_contact = long_table(extractions, "authors_to_contact")
  ) |>
    discard(\(table) is.null(table) || nrow(table) == 0) |>
    c(list(articles = article_status(articles, extractions)))
}

# Last sheet: the article list with the extraction status of each article.
article_status <- function(articles, extractions) {
  articles |>
    select(pmid, first_author, year, title, doi, theme) |>
    mutate(extracted = if_else(pmid %in% names(extractions), "yes", "no"))
}

write_tables <- function(tables) {
  dir_create(outputs_dir())
  stamp <- format(Sys.time(), "%Y%m%d-%H%M")
  output_path <- path(outputs_dir(), str_c("review_tables_", stamp, ".xlsx"))
  write_excel(tables, output_path)
  if (file_exists(protocol_path())) {
    archive_protocol()
  }
  output_path
}

count_rows <- function(table) if (is.null(table)) 0 else nrow(table)

# Console report: every alert is shown, grouped by article. Automatic check
# problems are shown in red, alerts written during the extraction in yellow.
report_tables <- function(tables, output_path) {
  n_articles <- count_rows(tables$summary)
  n_estimates <- count_rows(tables$estimates)
  n_distributions <- count_rows(tables$exposure_distributions)
  n_authors <- count_rows(tables$authors_to_contact)
  cli_h2("Content")
  cli_ul(c(
    "{n_articles} article{?s} in the summary",
    "{n_estimates} estimate{?s}",
    "{n_distributions} exposure distribution{?s}",
    "{n_authors} author{?s} to contact"
  ))

  alerts <- tables$alerts
  cli_h2("Alerts: read them before using the tables")
  if (count_rows(alerts) == 0) {
    cli_alert_success("No alert.")
    alerts <- tibble(pmid = character(), study_id = character())
  }
  alerts |>
    mutate(study_id = coalesce(study_id, "")) |>
    group_by(pmid, study_id) |>
    group_walk(\(rows, key) {
      cli_h3("{key$study_id} (PMID {key$pmid})")
      walk2(rows$alert, rows$found_by, show_alert)
    })

  cli_rule()
  cli_alert_success("Tables written to {.file {output_path}}.")
  cli_alert_info(
    "The same alerts are in the first sheet ({.field alerts}) of the file."
  )
}

# Alert texts are inserted with {} so that braces inside them are printed
# as they are.
show_alert <- function(alert, found_by) {
  if (found_by == "automatic check") {
    cli_alert_danger("{alert}")
  } else {
    cli_alert_warning("{alert}")
  }
}
