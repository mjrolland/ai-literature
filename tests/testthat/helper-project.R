# Sets up a review project in a temporary folder, as a user would: a folder
# holding the article list in docs/, then init_review() run from it. Adds the
# example protocol and extraction shipped with the package.
local_example_project <- function(env = parent.frame()) {
  project <- withr::local_tempdir(.local_envir = env)
  project <- file.path(project, "review")
  dir.create(file.path(project, "docs"), recursive = TRUE)
  file.copy(
    system.file("extdata", "article_list_example.xlsx", package = "papertab"),
    file.path(project, "docs")
  )
  withr::with_dir(
    project,
    suppressMessages(init_review("docs/article_list_example.xlsx"))
  )
  file.copy(
    system.file("extdata", "example_protocol.yml", package = "papertab"),
    file.path(project, "protocol.yml")
  )
  file.copy(
    system.file("extdata", "example_extraction.json", package = "papertab"),
    file.path(project, "ai_results", "42019669.json")
  )
  project
}

# A project folder holding only the example article list, in docs/.
local_project_folder <- function(env = parent.frame()) {
  project <- file.path(withr::local_tempdir(.local_envir = env), "review")
  dir.create(file.path(project, "docs"), recursive = TRUE)
  file.copy(
    system.file("extdata", "article_list_example.xlsx", package = "papertab"),
    file.path(project, "docs")
  )
  project
}
