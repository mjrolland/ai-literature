# =============================================================================
# 01 - Fetch the full texts
# =============================================================================
# Click "Source" (RStudio) or "Run" (Positron) to run this script.
#
# Looks for the full text and the supplements of every included article of
# the list (config.yml), in open sources only, and saves them in pdf/.
# What could not be found is listed in to_fetch.xlsx: download those files
# by hand, drop them as they are in downloads/, then run 02_refresh_texts.R.

library(papertab)

fetch_texts()
