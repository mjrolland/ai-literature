# Shared helpers: project paths, configuration, web requests and Excel output.

# Project folders -------------------------------------------------------------

# A review project is recognised by its ai_instructions/schema.json, written
# by create_review(). The project is
# looked for in the working directory and its parents, so that functions
# work from any subfolder.
is_review_project <- rprojroot::has_file("ai_instructions/schema.json")

project_root <- function() {
  root <- tryCatch(
    rprojroot::find_root(is_review_project, path = getwd()),
    error = function(error) NULL
  )
  if (is.null(root)) {
    cli_abort(c(
      "The working directory is not inside a papertab review project.",
      "i" = "Open the project ({.file .Rproj} file) in RStudio or Positron.",
      "i" = "No project yet? Create one with {.code create_review()}."
    ))
  }
  root
}

project_path <- function(...) path(project_root(), ...)

texts_dir <- function() project_path("pdf")
outputs_dir <- function() project_path("outputs")

# Configuration ---------------------------------------------------------------

# config.yml holds the project settings (versioned). config_local.yml holds
# personal settings such as the e-mail address (never versioned).
read_config <- function() {
  config_path <- project_path("config.yml")
  if (!file_exists(config_path)) {
    cli_abort("{.file config.yml} not found at the project root.")
  }
  config <- yaml::read_yaml(config_path)

  local_path <- project_path("config_local.yml")
  if (file_exists(local_path)) {
    local_config <- yaml::read_yaml(local_path) %||% list()
    config <- utils::modifyList(config, local_config)
  }
  config
}

# The e-mail address required by Unpaywall: read from config_local.yml, or
# asked once in the console and then saved in config_local.yml.
get_unpaywall_email <- function(config) {
  email <- config$unpaywall_email %||% Sys.getenv("UNPAYWALL_EMAIL")
  if (nzchar(email) || !interactive()) {
    return(email)
  }

  cli_alert_info("Unpaywall (open-access PDF search) needs an e-mail address.")
  email <- readline("Your e-mail (leave empty to skip Unpaywall): ") |>
    str_trim()
  if (nzchar(email)) {
    local_path <- project_path("config_local.yml")
    local_config <- list()
    if (file_exists(local_path)) {
      local_config <- yaml::read_yaml(local_path)
    }
    local_config$unpaywall_email <- email
    yaml::write_yaml(local_config, local_path)
    cli_alert_success("Saved in {.file config_local.yml} (not versioned).")
  }
  email
}

# Web requests ----------------------------------------------------------------

# Server answers worth retrying: too many requests, temporary server errors.
is_transient_error <- function(response) {
  httr2::resp_status(response) %in% c(429, 500, 502, 503, 504)
}

# A request that identifies the tool, gives up after `timeout` seconds and
# retries on temporary server errors (Europe PMC sometimes answers 500 or 502).
build_request <- function(url, timeout = 60, max_tries = 3) {
  httr2::request(url) |>
    httr2::req_user_agent("papertab (R; academic literature review)") |>
    httr2::req_timeout(timeout) |>
    httr2::req_retry(
      max_tries = max_tries,
      is_transient = is_transient_error,
      retry_on_failure = TRUE
    ) |>
    httr2::req_error(is_error = \(response) FALSE)
}

# Sends a request without ever stopping the script: returns NULL when the
# network fails or the server does not answer "200 OK".
perform_safely <- function(request) {
  response <- tryCatch(httr2::req_perform(request), error = \(e) NULL)
  if (is.null(response) || httr2::resp_status(response) != 200) {
    return(NULL)
  }
  response
}

# Downloads a file and returns its raw content, or NULL on failure.
download_raw <- function(url, timeout = 120) {
  response <- build_request(url, timeout = timeout) |>
    perform_safely()
  if (is.null(response)) {
    return(NULL)
  }
  httr2::resp_body_raw(response)
}

# Excel output ----------------------------------------------------------------

# Writes simple Excel tables: bold header, readable column widths, first row
# frozen. `sheets` is a named list of data frames, one per sheet. Columns
# listed in `link_columns` (web addresses) become clickable.
write_excel <- function(sheets, path, link_columns = character()) {
  # openxlsx2 otherwise zips the file with an external "zip" program when
  # R_ZIPCMD is set (as during R CMD check), which fails on Windows if that
  # program is missing. The zip package works everywhere.
  old_options <- options(
    openxlsx2.no_utils_zip = TRUE,
    openxlsx2.no_bsdtar = TRUE
  )
  on.exit(options(old_options), add = TRUE)

  workbook <- openxlsx2::wb_workbook()
  for (sheet in names(sheets)) {
    workbook <- add_sheet(workbook, sheet, sheets[[sheet]], link_columns)
  }
  openxlsx2::wb_save(workbook, path, overwrite = TRUE)
  invisible(path)
}

add_sheet <- function(workbook, sheet, data, link_columns) {
  workbook <- workbook |>
    openxlsx2::wb_add_worksheet(sheet) |>
    openxlsx2::wb_add_data(x = data, na.strings = "")

  for (column in intersect(link_columns, names(data))) {
    col_index <- match(column, names(data))
    for (row_index in which(!is.na(data[[column]]))) {
      cell <- openxlsx2::wb_dims(x = data, rows = row_index, cols = col_index)
      url <- data[[column]][row_index]
      workbook <- add_link(workbook, url = url, cell = cell)
    }
  }

  header <- openxlsx2::wb_dims(x = data, select = "col_names")
  everything <- openxlsx2::wb_dims(x = data, select = "x")
  workbook |>
    openxlsx2::wb_add_font(dims = header, bold = TRUE) |>
    openxlsx2::wb_add_cell_style(
      dims = everything,
      wrap_text = TRUE,
      vertical = "top"
    ) |>
    openxlsx2::wb_set_col_widths(
      cols = seq_along(data),
      widths = column_widths(data)
    ) |>
    openxlsx2::wb_freeze_pane(first_row = TRUE)
}

# Column widths that fit the content, but no wider than `max_width`
# characters: long texts wrap inside the cell instead.
column_widths <- function(data, max_width = 60) {
  content_width <- map_dbl(data, \(column) {
    lengths <- nchar(as.character(column), type = "width")
    max(c(0, lengths), na.rm = TRUE)
  })
  header_width <- nchar(names(data), type = "width")
  pmin(pmax(content_width, header_width) + 2, max_width)
}

# Turns a cell into a clickable link (blue, underlined).
add_link <- function(workbook, url, cell) {
  formula <- str_c('HYPERLINK("', url, '", "', url, '")')
  workbook |>
    openxlsx2::wb_add_formula(x = formula, dims = cell) |>
    openxlsx2::wb_add_font(
      dims = cell,
      color = openxlsx2::wb_color("blue"),
      underline = "single"
    )
}
