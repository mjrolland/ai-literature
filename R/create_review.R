# Creating a review project: a folder with the numbered scripts, the
# settings, the AI instructions and the empty working folders.

#' Create a review project
#'
#' Creates a folder with everything a review needs:
#' * the numbered scripts to run in order (`01_fetch_texts.R`…);
#' * `config.yml` (which article list to use);
#' * `ai_instructions/`: the extraction instructions and the output schema
#'   read by the AI;
#' * `.claude/commands/extract.md`: the `/extract` command of Claude Code;
#' * empty folders: `data/` (article list), `downloads/` (files downloaded
#'   by hand), `pdf/` (full texts), `ai_results/` (one JSON file per article),
#'   `outputs/` (Excel files);
#' * an RStudio / Positron project file (`.Rproj`).
#'
#' @param path Folder to create. It must not exist yet, or be empty.
#' @param article_list Optional path of an article list (see
#'   [read_article_list()]), copied into `data/`.
#' @return The path of the project (invisibly).
#' @export
#' @examples
#' project <- file.path(tempdir(), "my_review")
#' create_review(project)
#' list.files(project)
create_review <- function(path, article_list = NULL) {
  path <- path_abs(path)
  if (dir_exists(path) && length(dir_ls(path, all = TRUE)) > 0) {
    cli_abort("{.file {path}} already exists and is not empty.")
  }
  dir_create(path)

  copy_template(path)
  dir_copy(package_file("ai_instructions"), path(path, "ai_instructions"))
  write_rproj(path)
  c("data", "downloads", "pdf", "ai_results", "outputs") |>
    walk(\(folder) dir_create(path(path, folder)))

  list_name <- "articles.xlsx"
  if (!is.null(article_list)) {
    list_name <- path_file(article_list)
    file_copy(article_list, path(path, "data", list_name))
  }
  write_config(path, list_name)

  report_new_project(path, has_list = !is.null(article_list))
  invisible(path)
}

package_file <- function(...) {
  system.file(..., package = "papertab", mustWork = TRUE)
}

# Template files whose name starts with "dot_" become hidden files
# (".gitignore", ".claude/"): hidden files are not allowed in a package.
copy_template <- function(project) {
  template <- package_file("templates", "review")
  files <- dir_ls(template, recurse = TRUE, type = "file")
  walk(files, \(file) {
    relative <- path_rel(file, template) |>
      str_replace_all("(^|/)dot_", "\\1.")
    target <- path(project, relative)
    dir_create(path_dir(target))
    file_copy(file, target)
  })
}

write_rproj <- function(project) {
  lines <- c(
    "Version: 1.0", "", "RestoreWorkspace: No", "SaveWorkspace: No",
    "AlwaysSaveHistory: Default", "", "EnableCodeIndexing: Yes",
    "UseSpacesForTab: Yes", "NumSpacesForTab: 2", "Encoding: UTF-8"
  )
  writeLines(lines, path(project, str_c(path_file(project), ".Rproj")))
}

write_config <- function(project, list_name) {
  lines <- c(
    "# Project settings.",
    "# Personal settings (e-mail address) go in config_local.yml, which is",
    "# written automatically and never shared.",
    "",
    "# The article list: PubMed export with an added 'included' column",
    "# (yes / no) and an optional 'theme' column.",
    str_c("article_list: data/", list_name)
  )
  writeLines(lines, path(project, "config.yml"))
}

report_new_project <- function(project, has_list) {
  rproj <- str_c(path_file(project), ".Rproj")
  cli_alert_success("Review project created in {.file {project}}.")
  cli_text("Next:")
  steps <- c(
    "Open {.file {rproj}} (double-click it, or File > Open Project).",
    "Run the scripts in order, starting with {.file 01_fetch_texts.R}."
  )
  if (!has_list) {
    steps <- append(
      steps,
      "Put your article list in {.file data/articles.xlsx}.",
      after = 1
    )
  }
  cli_ol(steps)
}
