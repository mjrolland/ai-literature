# =============================================================================
# 02 - Refresh: import the files downloaded by hand, see what is missing
# =============================================================================
# Click "Source" (RStudio) or "Run" (Positron) to run this script.
#
# Download the files listed in to_fetch.xlsx as they are (no renaming) and
# drop them in downloads/ (or directly in pdf/). This script recognises
# them, copies them to pdf/ under standard names, converts the Word and Excel
# supplements, and updates to_fetch.xlsx.
# Run it as often as you like. When to_fetch.xlsx is gone, nothing is
# missing; you can also move on knowing what is missing.

library(papertab)

refresh_texts()
