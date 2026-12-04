# Setting up a review project: the user creates the folder and opens it in
# Positron or RStudio; init_review() adds the numbered scripts, the settings,
# the AI instructions and the working folders.

#' Set up a review project
#'
#' Run it once, in the R console, from the project folder you created and
#' opened in Positron (*File* > *Open Folder*) or RStudio (*File* >
#' *New Project* > *Existing Directory*). It adds what the review needs:
#' * the numbered scripts to run in order (`01_fetch_texts.R`…);
#' * `config.yml`, which points to the article list;
#' * `ai_instructions/`: the extraction instructions and the output schema
#'   read by the AI;
#' * `.claude/commands/extract.md`: the `/extract` command of Claude Code;
#' * empty folders: `downloads/` (files downloaded by hand), `pdf/` (full
#'   texts), `ai_results/` (one JSON file per article), `outputs/` (Excel
#'   files);
#' * a `.Rproj` file if there is none, so that the project also opens in
#'   RStudio.
#'
#' Files already in the folder are kept: nothing is overwritten.
#'
#' @param article_list Path of the article list (see [read_article_list()]),
#'   relative to the project folder, such as `"docs/pubmed_export.xlsx"`.
#'   The file stays where it is: it must be inside the project folder.
#' @param path The project folder. By default, the working directory, which
#'   is the project folder once it is open in Positron or RStudio.
#' @return The path of the project (invisibly).
#' @export
#' @examples
#' # A project folder holding the article list in docs/
#' project <- file.path(tempdir(), "my_review")
#' dir.create(file.path(project, "docs"), recursive = TRUE)
#' file.copy(
#'   system.file("extdata", "article_list_example.xlsx", package = "papertab"),
#'   file.path(project, "docs")
#' )
#'
#' # In practice, run from the open project: init_review("docs/...")
#' init_review("docs/article_list_example.xlsx", path = project)
#' list.files(project)
init_review <- function(article_list, path = ".") {
  project <- path_abs(path)
  check_project_folder(project)
  list_path <- locate_article_list(article_list, project)
  n_included <- nrow(read_article_list(path(project, list_path)))

  copied <- copy_template(project)
  dir_copy(package_file("ai_instructions"), path(project, "ai_instructions"))
  rproj <- ensure_rproj(project)
  c("downloads", "pdf", "ai_results", "outputs") |>
    walk(\(folder) dir_create(path(project, folder)))
  write_config(project, list_path)

  report_new_project(project, list_path, n_included, copied, rproj)
  invisible(project)
}

package_file <- function(...) {
  system.file(..., package = "papertab", mustWork = TRUE)
}

# Guards against setting up a review in the wrong place: the home folder
# (R's default working directory when no project is open), or a folder that
# already is a review.
check_project_folder <- function(project) {
  if (!dir_exists(project)) {
    cli_abort("Folder not found: {.file {project}}.")
  }
  home_folders <- path_abs(c(path_home(), path_expand_r("~")))
  if (project %in% home_folders) {
    cli_abort(c(
      "The working directory is your home folder, not a project folder.",
      "i" = paste(
        "Create a folder for the review, open it in Positron",
        "({.emph File > Open Folder}) or RStudio ({.emph File > New Project",
        "> Existing Directory}), then run {.code init_review()} again."
      )
    ))
  }
  if (file_exists(path(project, "ai_instructions", "schema.json"))) {
    cli_abort(c(
      "{.file {project}} is already a papertab review project.",
      "i" = "Run the numbered scripts, starting with {.file 01_fetch_texts.R}."
    ))
  }
}

# The article list must be inside the project, so that config.yml can name it
# with a path relative to the project root (the project can then be moved or
# opened on another computer). Returns that relative path.
locate_article_list <- function(article_list, project) {
  if (missing(article_list) || length(article_list) != 1) {
    cli_abort(c(
      "Give the path of the article list.",
      "i" = "For example: {.code init_review(\"docs/pubmed_export.xlsx\")}."
    ))
  }
  full_path <- if (is_absolute_path(article_list)) {
    path_abs(article_list)
  } else {
    path_abs(path(project, article_list))
  }
  if (!file_exists(full_path)) {
    cli_abort(c(
      "Article list not found: {.file {full_path}}.",
      "i" = paste(
        "Give its path relative to the project folder",
        "{.file {project}}, such as {.file docs/pubmed_export.xlsx}."
      )
    ))
  }
  if (!path_has_parent(full_path, project)) {
    cli_abort(c(
      "The article list must be inside the project folder.",
      "i" = "Move {.file {full_path}} into {.file {project}} (for example in
        a {.file docs/} folder), then run {.code init_review()} again."
    ))
  }
  path_rel(full_path, project)
}

# Template files whose name starts with "dot_" become hidden files
# (".gitignore", ".claude/"): hidden files are not allowed in a package.
# Existing files are kept; an existing .gitignore gets the missing lines.
# Returns the relative paths of the files written.
copy_template <- function(project) {
  template <- package_file("templates", "review")
  files <- dir_ls(template, recurse = TRUE, type = "file", all = TRUE)
  written <- map_chr(files, \(file) {
    relative <- path_rel(file, template) |>
      str_replace_all("(^|/)dot_", "\\1.")
    target <- path(project, relative)
    if (relative == ".gitignore" && file_exists(target)) {
      merge_gitignore(file, target)
      return(NA_character_)
    }
    if (file_exists(target)) {
      return(NA_character_)
    }
    dir_create(path_dir(target))
    file_copy(file, target)
    relative
  })
  unname(written[!is.na(written)])
}

merge_gitignore <- function(template_file, target) {
  existing <- readLines(target, warn = FALSE)
  missing <- setdiff(readLines(template_file), c(existing, ""))
  if (length(missing) > 0) {
    write(c("", "# Added by papertab", missing), target, append = TRUE)
  }
}

# RStudio users create the .Rproj themselves; Positron users usually have
# none. One is written if missing, so that the team can open the project in
# either. Returns the name of the project file.
ensure_rproj <- function(project) {
  existing <- dir_ls(project, glob = "*.Rproj")
  if (length(existing) > 0) {
    return(path_file(existing[[1]]))
  }
  rproj <- paste0(path_file(project), ".Rproj")
  lines <- c(
    "Version: 1.0", "", "RestoreWorkspace: No", "SaveWorkspace: No",
    "AlwaysSaveHistory: Default", "", "EnableCodeIndexing: Yes",
    "UseSpacesForTab: Yes", "NumSpacesForTab: 2", "Encoding: UTF-8"
  )
  writeLines(lines, path(project, rproj))
  rproj
}

write_config <- function(project, list_path) {
  lines <- c(
    "# Project settings.",
    "# Personal settings (e-mail address) go in config_local.yml, which is",
    "# written automatically and never shared.",
    "",
    "# The article list, relative to the project folder: PubMed export with",
    "# an added 'included' column (yes / no) and an optional 'theme' column.",
    paste0("article_list: ", encodeString(list_path, quote = "\""))
  )
  writeLines(lines, path(project, "config.yml"))
}

report_new_project <- function(project, list_path, n_included, copied,
                               rproj) {
  cli_alert_success("Review project set up in {.file {project}}.")
  cli_alert_info(
    "Article list: {.file {list_path}} ({n_included} included articles)."
  )
  kept <- setdiff(
    c("README.md", "01_fetch_texts.R", "02_refresh_texts.R",
      "03_set_protocol.R", "04_build_tables.R"),
    copied
  )
  if (length(kept) > 0) {
    cli_alert_warning("Existing files kept, not replaced: {.file {kept}}.")
  }
  cli_text("Next:")
  cli_ol(c(
    "In RStudio, work in the project ({.file {rproj}}); in Positron, keep
      the folder open.",
    "Run the scripts in order, starting with {.file 01_fetch_texts.R}."
  ))
}
