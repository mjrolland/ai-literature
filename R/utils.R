# Fonctions utilitaires communes à tous les scripts.

# Dossiers du projet (chemins relatifs à la racine, via here)
dossier_textes <- function() here::here("pdf")
dossier_sorties <- function() here::here("outputs")

# Paquets nécessaires : arrête le script avec un message clair s'il en manque.
verifier_paquets <- function() {
  paquets <- c("cli", "here", "httr2", "jsonlite", "openxlsx2", "readxl", "xml2", "yaml", "zip")
  manquants <- paquets[!vapply(paquets, requireNamespace, logical(1), quietly = TRUE)]
  if (length(manquants) > 0) {
    stop(
      "Paquets R manquants : ", paste(manquants, collapse = ", "),
      ". Lancez d'abord le script 00_installer_paquets.R.",
      call. = FALSE
    )
  }
  invisible(TRUE)
}

# Lit config.yml (paramètres du projet, versionné) et config_local.yml
# (paramètres personnels comme l'adresse e-mail, jamais versionné).
lire_config <- function() {
  chemin <- here::here("config.yml")
  if (!file.exists(chemin)) {
    cli::cli_abort("Le fichier {.file config.yml} est introuvable à la racine du projet.")
  }
  config <- yaml::read_yaml(chemin)
  chemin_local <- here::here("config_local.yml")
  if (file.exists(chemin_local)) {
    config <- utils::modifyList(config, yaml::read_yaml(chemin_local) %||% list())
  }
  config
}

# Adresse e-mail pour Unpaywall : lue dans config_local.yml, sinon demandée
# une fois dans la console puis enregistrée dans config_local.yml.
obtenir_email_unpaywall <- function(config) {
  email <- config$email_unpaywall %||% Sys.getenv("UNPAYWALL_EMAIL")
  if (nzchar(email)) return(email)
  if (!interactive()) return("")

  cli::cli_alert_info(
    "Unpaywall (recherche de PDF en accès libre) demande une adresse e-mail."
  )
  email <- trimws(readline("Votre adresse e-mail (laissez vide pour ne pas utiliser Unpaywall) : "))
  if (nzchar(email)) {
    chemin_local <- here::here("config_local.yml")
    local <- if (file.exists(chemin_local)) yaml::read_yaml(chemin_local) else list()
    local$email_unpaywall <- email
    yaml::write_yaml(local, chemin_local)
    cli::cli_alert_success("Adresse enregistrée dans {.file config_local.yml} (non versionné).")
  }
  email
}

# Requête HTTP commune : identifiant de l'outil, délai, nouvelles tentatives
# en cas d'erreur passagère du serveur (Europe PMC renvoie parfois 500/502).
requete <- function(url, delai = 60, essais = 3) {
  httr2::request(url) |>
    httr2::req_user_agent("ai-literature (R; revue de litterature, usage academique)") |>
    httr2::req_timeout(delai) |>
    httr2::req_retry(
      max_tries = essais,
      is_transient = function(r) httr2::resp_status(r) %in% c(429, 500, 502, 503, 504),
      retry_on_failure = TRUE
    ) |>
    httr2::req_error(is_error = function(r) FALSE)
}

# Exécute une requête sans jamais arrêter le script : renvoie NULL en cas
# d'échec réseau ou de statut HTTP différent de 200.
executer <- function(req) {
  resp <- tryCatch(httr2::req_perform(req), error = function(e) NULL)
  if (is.null(resp) || httr2::resp_status(resp) != 200) return(NULL)
  resp
}

# Écrit un tableau Excel simple, en-tête en gras, colonnes de largeur lisible.
# Les colonnes nommées dans « liens » (adresses web) deviennent cliquables.
ecrire_excel <- function(donnees, chemin, onglet = "Feuille1", liens = character()) {
  wb <- openxlsx2::wb_workbook()
  wb <- openxlsx2::wb_add_worksheet(wb, onglet)
  wb <- openxlsx2::wb_add_data(wb, x = donnees, na.strings = "")
  for (col in liens) {
    j <- match(col, names(donnees))
    for (i in which(!is.na(donnees[[col]]) & nzchar(donnees[[col]]))) {
      url <- gsub('"', '""', donnees[[col]][i])
      wb <- openxlsx2::wb_add_formula(
        wb, x = paste0('HYPERLINK("', url, '", "', url, '")'),
        dims = openxlsx2::wb_dims(x = donnees, rows = i, cols = j)
      )
      wb <- openxlsx2::wb_add_font(
        wb, dims = openxlsx2::wb_dims(x = donnees, rows = i, cols = j),
        color = openxlsx2::wb_color("blue"), underline = "single"
      )
    }
  }
  wb <- openxlsx2::wb_add_font(wb, dims = openxlsx2::wb_dims(x = donnees, select = "col_names"), bold = TRUE)
  wb <- openxlsx2::wb_set_col_widths(wb, cols = seq_along(donnees), widths = "auto")
  wb <- openxlsx2::wb_freeze_pane(wb, first_row = TRUE)
  openxlsx2::wb_save(wb, chemin, overwrite = TRUE)
  invisible(chemin)
}
