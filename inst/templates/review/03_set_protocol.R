# =============================================================================
# 03 - Set the review protocol
# =============================================================================
# Click "Source" (RStudio) or "Run" (Positron) to run this script.
#
# Answer the questions in the console (exposure family, main outcome, which
# outcomes to extract). The answers are saved in protocol.yml and read by the
# AI during the extraction. Run it again to change an answer.
#
# Then extract the articles with Claude Code: in the Terminal tab, type
#   claude
# and, once it has started, type
#   /extract

library(papertab)

set_protocol()
show_protocol()
