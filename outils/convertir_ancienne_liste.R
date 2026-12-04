# =============================================================================
# Conversion de l'ancien format de liste (list_veronica.xlsx) vers le nouveau
# =============================================================================
# Ancien format : 3 onglets, articles retenus groupés en blocs séparés par des
# lignes vides et des lignes de titre (« COGNITIVE OUTCOMES », « ADHD »).
# Nouveau format : l'export PubMed sur un seul onglet + colonnes « inclus » et
# « theme ».
#
# Pour le premier test, seuls les articles du premier bloc sont marqués
# inclus = oui (blocs = 1). Pour inclure tous les blocs : blocs = NULL.

for (f in list.files(here::here("R"), pattern = "\\.R$", full.names = TRUE)) source(f, encoding = "UTF-8")
verifier_paquets()

res <- convertir_ancien_format(
  chemin = here::here("data", "list_veronica.xlsx"),
  sortie = here::here("data", "articles_ope_test.xlsx"),
  onglet_brut = "csv-organophos-set",
  onglet_selection = "abstract-selected papers",
  blocs = 1
)

cli::cli_alert_success(
  "{.file data/articles_ope_test.xlsx} écrit : {res$n_total} articles, dont {res$n_inclus} inclus (bloc 1 sur {res$n_blocs})."
)
if (res$n_ajoutes > 0) {
  cli::cli_alert_info("{res$n_ajoutes} article{?s} sélectionné{?s} absent{?s} de l'export brut, ajouté{?s} en fin de liste.")
}
