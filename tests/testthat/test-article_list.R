test_that("yes / no answers are recognised in English and French", {
  expect_equal(
    is_yes(c("yes", "Oui", " y ", "x", "1", "no", "non", NA, "")),
    c(TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, FALSE, FALSE, FALSE)
  )
})

test_that("DOIs are checked", {
  expect_equal(
    is_valid_doi(c("10.1289/EHP2777", "doi:10.1289/EHP2777", "10.12/x", NA)),
    c(TRUE, FALSE, FALSE, FALSE)
  )
})

test_that("the example list is read with short column names", {
  list_path <- system.file(
    "extdata", "article_list_example.xlsx",
    package = "papertab"
  )
  articles <- read_article_list(list_path)
  expect_equal(nrow(articles), 9)
  expect_true(all(
    c("pmid", "title", "first_author", "year", "doi", "theme") %in%
      names(articles)
  ))
  expect_false(any(grepl("\\.0$", articles$pmid)))
})
