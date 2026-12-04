# =============================================================================
# 00 - Installer les paquets R nécessaires (à lancer une seule fois)
# =============================================================================
# Cliquez sur « Source » (RStudio) ou « Run » (Positron) pour lancer le script.

paquets <- c("cli", "here", "httr2", "jsonlite", "openxlsx2", "readxl", "xml2", "yaml", "zip")

manquants <- paquets[!vapply(paquets, requireNamespace, logical(1), quietly = TRUE)]
if (length(manquants) > 0) {
  message("Installation de : ", paste(manquants, collapse = ", "))
  install.packages(manquants, repos = "https://cloud.r-project.org")
}

manquants <- paquets[!vapply(paquets, requireNamespace, logical(1), quietly = TRUE)]
if (length(manquants) > 0) {
  stop("Installation incomplète, paquets manquants : ", paste(manquants, collapse = ", "),
       ". Relancez le script ou demandez de l'aide.", call. = FALSE)
}

cli::cli_alert_success("Tous les paquets sont installés.")
cli::cli_alert_info("Étape suivante : lancez {.file 01_recuperer_textes.R}.")
