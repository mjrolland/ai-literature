# =============================================================================
# 01 - Récupérer les textes intégraux et les suppléments en accès libre
# =============================================================================
# Cliquez sur « Source » (RStudio) ou « Run » (Positron) pour lancer le script.
#
# Ce script :
#   1. lit la liste d'articles indiquée dans config.yml (articles avec inclus = oui) ;
#   2. télécharge ce qui est en accès libre (Europe PMC / PMC, puis Unpaywall)
#      dans le dossier pdf/ : <PMID>.xml ou <PMID>.pdf, <PMID>_supp1.<ext>… ;
#   3. convertit les suppléments Word et Excel en texte lisible pour l'extraction ;
#   4. écrit a_recuperer.xlsx : ce qu'il faut télécharger à la main.
#
# On peut le relancer sans risque : ce qui est déjà dans pdf/ n'est pas re-téléchargé.

if (!requireNamespace("here", quietly = TRUE)) {
  stop("Lancez d'abord le script 00_installer_paquets.R.", call. = FALSE)
}
for (f in list.files(here::here("R"), pattern = "\\.R$", full.names = TRUE)) source(f, encoding = "UTF-8")
verifier_paquets()

cli::cli_h1("Étape 1 : récupération des textes")

config <- lire_config()
articles <- lire_liste_articles(here::here(config$liste_articles))
cli::cli_alert_info("{nrow(articles)} article{?s} inclus dans {.file {config$liste_articles}}.")

email <- obtenir_email_unpaywall(config)
if (!nzchar(email)) {
  cli::cli_alert_warning("Pas d'adresse e-mail : la recherche Unpaywall (PDF en accès libre) est désactivée.")
}

recuperer_textes(articles, email)

cli::cli_h2("Conversion des suppléments (Word, Excel, zip)")
supplements <- preparer_supplements()
cli::cli_alert_info("{sum(supplements$statut == 'converti')} supplément{?s} converti{?s} en texte.")

etat <- etat_textes(articles, supplements)
ecrire_a_recuperer(etat)
afficher_bilan(etat)
