# =============================================================================
# 02 - Vérifier que tous les textes sont prêts pour l'extraction
# =============================================================================
# Cliquez sur « Source » (RStudio) ou « Run » (Positron) pour lancer le script.
#
# À lancer après avoir déposé à la main dans pdf/ les fichiers listés dans
# a_recuperer.xlsx. Ce script ne télécharge rien : il convertit les nouveaux
# suppléments Word / Excel, indique ce qui manque encore et met à jour
# a_recuperer.xlsx.

if (!requireNamespace("here", quietly = TRUE)) {
  stop("Lancez d'abord le script 00_installer_paquets.R.", call. = FALSE)
}
for (f in list.files(here::here("R"), pattern = "\\.R$", full.names = TRUE)) source(f, encoding = "UTF-8")
verifier_paquets()

cli::cli_h1("Vérification des textes avant l'extraction")

config <- lire_config()
articles <- lire_liste_articles(here::here(config$liste_articles))

# Fichiers mal nommés dans pdf/ (par exemple le nom donné par l'éditeur)
attendus <- "^[0-9]+(\\.(xml|pdf)|_supp[0-9]+(_[0-9]+)?\\.[A-Za-z0-9]+(\\.md)?)$"
autres <- setdiff(list.files(dossier_textes()), c("recuperation.csv", "statut_textes.csv"))
autres <- autres[!grepl(attendus, autres) & !dir.exists(file.path(dossier_textes(), autres))]
if (length(autres) > 0) {
  cli::cli_alert_warning("Fichiers mal nommés dans {.path pdf/} (ils ne seront pas lus) :")
  cli::cli_bullets(stats::setNames(autres, rep("*", length(autres))))
  cli::cli_text("Renommez-les en {.file <PMID>.pdf} ou {.file <PMID>_supp1.<ext>}, {.file <PMID>_supp2.<ext>}…")
}

# Fichiers d'articles qui ne sont pas dans la liste des inclus
pmid_fichiers <- unique(sub("^([0-9]+).*$", "\\1", list.files(dossier_textes(), pattern = "^[0-9]+([.](xml|pdf)$|_supp)")))
hors_liste <- setdiff(pmid_fichiers, articles$PMID)
if (length(hors_liste) > 0) {
  cli::cli_alert_info("Fichiers présents pour des PMID absents de la liste des inclus (ignorés) : {paste(hors_liste, collapse = ', ')}")
}

supplements <- preparer_supplements()
etat <- etat_textes(articles, supplements)
ecrire_a_recuperer(etat)
afficher_bilan(etat)
