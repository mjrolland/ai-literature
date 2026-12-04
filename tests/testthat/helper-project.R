# Creates a review project in a temporary folder, with the example article
# list, protocol and extraction shipped with the package.
local_example_project <- function(env = parent.frame()) {
  project <- withr::local_tempdir(.local_envir = env)
  project <- file.path(project, "review")
  list_path <- system.file(
    "extdata", "article_list_example.xlsx",
    package = "papertab"
  )
  suppressMessages(create_review(project, article_list = list_path))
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
