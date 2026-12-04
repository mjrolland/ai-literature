# =============================================================================
# 04 - Build the review tables and check them
# =============================================================================
# Click "Source" (RStudio) or "Run" (Positron) to run this script.
#
# Run it after the extraction (/extract in Claude Code). It reads every
# ai_results/<PMID>.json and writes one Excel file in outputs/. The alerts
# (what to check before using the tables) are shown in the console and in
# the first sheet of the Excel file: read them.

library(papertab)

build_tables()
