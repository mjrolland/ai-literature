# =============================================================================
# 03 - Set the review protocol (scope choices for the extraction)
# =============================================================================
# Click "Source" (RStudio) or "Run" (Positron) to run this script.
#
# The script asks a few questions in the console (exposure family, main
# outcome, which outcomes to extract) and saves the answers in protocol.yml.
# The extraction (step 2) follows this protocol. A dated copy is kept in
# outputs/ each time the protocol is set.
#
# Run it again to change an answer: pressing Enter keeps the current one.

if (!requireNamespace("here", quietly = TRUE)) {
  stop("Run 00_install_packages.R first.", call. = FALSE)
}
source(here::here("R", "setup.R"))

cli_h1("Review protocol")

protocol <- set_protocol()
show_protocol(protocol)

cli_alert_success("Saved in {.file protocol.yml}.")
cli_alert_info("Next step: the extraction (see the README).")
