# =============================================================================
# Convert the old list format (list_veronica.xlsx) to the new one
# =============================================================================
# Old format: 3 sheets; the selected articles are grouped in blocks separated
# by empty rows and title rows ("COGNITIVE OUTCOMES", "ADHD").
# New format: the PubMed export on a single sheet, plus "included" and
# "theme" columns.
#
# For the first test, only the articles of the first block are marked
# included = yes (blocks = 1). To include every block: blocks = NULL.

source(here::here("R", "setup.R"))

result <- convert_old_list(
  path = here::here("data", "list_veronica.xlsx"),
  output_path = here::here("data", "articles_ope_test.xlsx"),
  raw_sheet = "csv-organophos-set",
  selection_sheet = "abstract-selected papers",
  blocks = 1
)

cli_alert_success("{.file data/articles_ope_test.xlsx} written.")
cli_text(
  "{result$n_total} articles, {result$n_included} included ",
  "(block 1 of {result$n_blocks})."
)
if (result$n_added > 0) {
  cli_alert_info("{result$n_added} selected article{?s} added to the export.")
}
