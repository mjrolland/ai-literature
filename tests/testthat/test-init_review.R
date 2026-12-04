test_that("init_review() sets up a complete project", {
  project <- local_example_project()

  expected <- c(
    "01_fetch_texts.R", "02_refresh_texts.R", "03_set_protocol.R",
    "04_build_tables.R", "config.yml", "README.md", ".gitignore",
    "review.Rproj", "ai_instructions/schema.json",
    "ai_instructions/instructions.md", ".claude/commands/extract.md",
    "tools/validate_extraction.R", "docs/article_list_example.xlsx"
  )
  expect_true(all(file.exists(file.path(project, expected))))
  expect_true(all(dir.exists(
    file.path(project, c("pdf", "downloads", "ai_results", "outputs"))
  )))
  expect_false(any(grepl("dot_", list.files(project, recursive = TRUE))))
})

test_that("config.yml names the list relative to the project", {
  project <- local_example_project()
  config <- yaml::read_yaml(file.path(project, "config.yml"))
  expect_equal(config$article_list, "docs/article_list_example.xlsx")
})

test_that("an absolute path inside the project is made relative", {
  project <- local_project_folder()
  list_path <- file.path(project, "docs", "article_list_example.xlsx")
  suppressMessages(init_review(normalizePath(list_path), path = project))
  config <- yaml::read_yaml(file.path(project, "config.yml"))
  expect_equal(config$article_list, "docs/article_list_example.xlsx")
})

test_that("init_review() keeps existing files", {
  project <- local_project_folder()
  writeLines("my notes", file.path(project, "README.md"))
  writeLines("my_file.txt", file.path(project, ".gitignore"))
  writeLines("Version: 1.0", file.path(project, "mine.Rproj"))

  suppressMessages(
    init_review("docs/article_list_example.xlsx", path = project)
  )
  expect_equal(readLines(file.path(project, "README.md")), "my notes")
  gitignore <- readLines(file.path(project, ".gitignore"))
  expect_equal(gitignore[1], "my_file.txt")
  expect_true("pdf/" %in% gitignore)
  expect_false(file.exists(file.path(project, "review.Rproj")))
})

test_that("init_review() refuses a list outside the project", {
  project <- local_project_folder()
  outside <- withr::local_tempfile(fileext = ".xlsx")
  file.copy(file.path(project, "docs", "article_list_example.xlsx"), outside)
  expect_error(init_review(outside, path = project), "inside the project")
})

test_that("init_review() refuses a missing list", {
  project <- local_project_folder()
  expect_error(init_review("docs/nope.xlsx", path = project), "not found")
  expect_error(init_review(path = project), "path of the article list")
})

test_that("init_review() refuses a project already set up", {
  project <- local_example_project()
  expect_error(
    init_review("docs/article_list_example.xlsx", path = project),
    "already a papertab review"
  )
})

test_that("functions find the project from a subfolder", {
  project <- local_example_project()
  withr::local_dir(file.path(project, "pdf"))
  expect_equal(
    normalizePath(project_root()),
    normalizePath(project)
  )
})

test_that("outside a project, the error says what to do", {
  withr::local_dir(withr::local_tempdir())
  expect_error(project_root(), "not inside a papertab review project")
})
