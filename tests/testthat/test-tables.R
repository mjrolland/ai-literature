test_that("the example extraction is valid", {
  project <- local_example_project()
  withr::local_dir(project)
  expect_true(suppressMessages(validate_extractions()))
  expect_setequal(pmids_to_extract(), character())
})

test_that("an estimate outside its CI is detected", {
  estimate <- list(
    estimate = 2, ci_low = 0.5, ci_high = 1.5,
    effect_type = "OR", source_location = "Table 2"
  )
  expect_match(estimate_problems(estimate, 1), "not inside its CI")

  ratio <- list(
    estimate = -0.2, ci_low = -0.5, ci_high = 0.1,
    effect_type = "OR", source_location = "Table 2"
  )
  expect_match(estimate_problems(ratio, 1), "ratio not positive")
})

test_that("build_tables() writes the Excel file and reports the alerts", {
  project <- local_example_project()
  withr::local_dir(project)
  output_path <- suppressMessages(build_tables())

  expect_true(file.exists(output_path))
  sheets <- readxl::excel_sheets(output_path)
  expect_equal(
    sheets,
    c(
      "alerts", "summary", "estimates", "exposure_distributions",
      "articles"
    )
  )

  estimates <- readxl::read_excel(output_path, "estimates")
  expect_equal(nrow(estimates), 72)
  expect_type(estimates$estimate, "double")
  expect_true(all(estimates$ci_low <= estimates$estimate))

  alerts <- readxl::read_excel(output_path, "alerts")
  missing <- alerts$alert[alerts$found_by == "automatic check"]
  expect_equal(sum(grepl("No extraction", missing)), 8)
})

test_that("two studies with the same id get a and b", {
  extraction <- list(study = list(study_id = "Wang_2026"))
  extractions <- list("1" = extraction, "2" = extraction)
  ids <- make_study_ids_unique(extractions) |>
    purrr::map_chr(\(x) x$study$study_id)
  expect_equal(unname(ids), c("Wang_2026a", "Wang_2026b"))
})
