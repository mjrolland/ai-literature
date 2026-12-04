test_that("create_review() writes a complete project", {
  project <- local_example_project()

  expected <- c(
    "01_fetch_texts.R", "02_refresh_texts.R", "03_set_protocol.R",
    "04_build_tables.R", "config.yml", "README.md", ".gitignore",
    "review.Rproj", "ai_instructions/schema.json",
    "ai_instructions/instructions.md", ".claude/commands/extract.md",
    "tools/validate_extraction.R", "data/article_list_example.xlsx"
  )
  expect_true(all(file.exists(file.path(project, expected))))
  expect_true(all(dir.exists(
    file.path(project, c("pdf", "downloads", "ai_results", "outputs"))
  )))
  expect_false(any(grepl("dot_", list.files(project, recursive = TRUE))))

  config <- yaml::read_yaml(file.path(project, "config.yml"))
  expect_equal(config$article_list, "data/article_list_example.xlsx")
})

test_that("create_review() refuses a folder that is not empty", {
  project <- local_example_project()
  expect_error(suppressMessages(create_review(project)), "not empty")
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
