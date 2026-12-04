# Lecture de la liste d'articles (export PubMed + colonnes inclus / theme)
# et conversion de l'ancien format (list_veronica.xlsx).

# Colonnes minimales attendues dans un export PubMed
colonnes_pubmed <- c("PMID", "Title", "First Author", "Publication Year", "PMCID", "DOI")

# Normalise la colonne « inclus » : oui / yes / 1 / x / TRUE deviennent TRUE.
interpreter_inclus <- function(x) {
  tolower(trimws(as.character(x))) %in% c("oui", "o", "yes", "y", "1", "x", "true", "vrai")
}

# Un DOI valide commence par « 10. », suivi d'un préfixe et d'un suffixe.
doi_valide <- function(doi) {
  !is.na(doi) & grepl("^10\\.[0-9]{4,9}/\\S+$", doi)
}

# Lit la liste d'articles et renvoie les articles inclus.
# Le fichier doit avoir un seul onglet utile (le premier est lu).
lire_liste_articles <- function(chemin) {
  if (!file.exists(chemin)) {
    cli::cli_abort(c(
      "Liste d'articles introuvable : {.file {chemin}}.",
      "i" = "Vérifiez le paramètre {.field liste_articles} dans {.file config.yml}."
    ))
  }
  liste <- readxl::read_excel(chemin, sheet = 1, col_types = "text")
  liste <- as.data.frame(liste, check.names = FALSE)

  manquantes <- setdiff(c(colonnes_pubmed, "inclus"), names(liste))
  if (length(manquantes) > 0) {
    cli::cli_abort(c(
      "Colonnes manquantes dans {.file {basename(chemin)}} : {paste(manquantes, collapse = ', ')}.",
      "i" = "Le fichier doit être l'export PubMed avec une colonne {.field inclus} (oui / non) ajoutée."
    ))
  }
  if (!"theme" %in% names(liste)) liste$theme <- NA_character_

  liste <- liste[!is.na(liste$PMID) & nzchar(trimws(liste$PMID)), , drop = FALSE]
  # Les PMID lus comme nombres par Excel peuvent arriver en « 38614325.0 »
  liste$PMID <- sub("\\.0+$", "", trimws(liste$PMID))
  liste$DOI <- trimws(liste$DOI)
  liste$PMCID <- trimws(liste$PMCID)
  liste$PMCID[!is.na(liste$PMCID) & !nzchar(liste$PMCID)] <- NA

  doublons <- unique(liste$PMID[duplicated(liste$PMID)])
  if (length(doublons) > 0) {
    cli::cli_alert_warning("PMID en double dans la liste (gardés une seule fois) : {paste(doublons, collapse = ', ')}")
    liste <- liste[!duplicated(liste$PMID), , drop = FALSE]
  }

  inclus <- liste[interpreter_inclus(liste$inclus), , drop = FALSE]
  if (nrow(inclus) == 0) {
    cli::cli_abort("Aucun article marqué {.val oui} dans la colonne {.field inclus}.")
  }

  doi_douteux <- inclus$PMID[!doi_valide(inclus$DOI)]
  if (length(doi_douteux) > 0) {
    cli::cli_alert_warning("DOI absent ou mal formé pour les PMID : {paste(doi_douteux, collapse = ', ')}")
  }
  rownames(inclus) <- NULL
  inclus
}

# Convertit l'ancien format (onglets séparés, groupes séparés par des lignes
# vides et des lignes de titre) vers le nouveau format : export PubMed sur un
# seul onglet + colonnes « inclus » et « theme ».
#
# - onglet_brut : export PubMed complet (toutes les publications trouvées) ;
# - onglet_selection : articles retenus, en blocs séparés par des lignes vides,
#   chaque bloc pouvant commencer par une ligne de titre (le thème) ;
# - blocs : numéros des blocs à marquer « inclus = oui » (NULL = tous).
convertir_ancien_format <- function(chemin, sortie,
                                    onglet_brut = 1, onglet_selection = 3,
                                    blocs = NULL) {
  brut <- as.data.frame(readxl::read_excel(chemin, sheet = onglet_brut, col_types = "text"),
                        check.names = FALSE)
  selection <- as.data.frame(readxl::read_excel(chemin, sheet = onglet_selection, col_types = "text"),
                             check.names = FALSE)

  # Découpage en blocs : une ligne entièrement vide ferme le bloc courant ;
  # une ligne sans PMID mais avec du texte donne le thème du bloc suivant.
  vide <- apply(selection, 1, function(l) all(is.na(l) | !nzchar(trimws(l))))
  bloc <- 1
  theme <- NA_character_
  selection$bloc <- NA_integer_
  selection$theme <- NA_character_
  dans_bloc <- FALSE
  for (i in seq_len(nrow(selection))) {
    if (vide[i]) {
      if (dans_bloc) bloc <- bloc + 1
      dans_bloc <- FALSE
      theme <- NA_character_
    } else if (is.na(selection$PMID[i])) {
      theme <- trimws(paste(stats::na.omit(unlist(selection[i, setdiff(names(selection), c("bloc", "theme"))])),
                            collapse = " "))
    } else {
      selection$bloc[i] <- bloc
      selection$theme[i] <- theme
      dans_bloc <- TRUE
    }
  }
  selection <- selection[!is.na(selection$bloc), , drop = FALSE]
  retenus <- if (is.null(blocs)) selection else selection[selection$bloc %in% blocs, , drop = FALSE]

  # Articles sélectionnés absents de l'export brut : ajoutés en fin de liste
  absents <- selection[!selection$PMID %in% brut$PMID, , drop = FALSE]
  for (colonne in setdiff(names(brut), names(absents))) absents[[colonne]] <- NA
  liste <- rbind(brut, absents[, names(brut), drop = FALSE])

  liste$inclus <- ifelse(liste$PMID %in% retenus$PMID, "oui", "non")
  liste$theme <- selection$theme[match(liste$PMID, selection$PMID)]
  # Les articles inclus en premier, dans l'ordre de la sélection
  ordre <- order(liste$inclus != "oui", match(liste$PMID, selection$PMID))
  liste <- liste[ordre, , drop = FALSE]
  liste$`Publication Year` <- as.integer(liste$`Publication Year`)

  ecrire_excel(liste, sortie, onglet = "articles")
  list(
    n_total = nrow(liste), n_inclus = sum(liste$inclus == "oui"),
    n_ajoutes = nrow(absents), n_blocs = max(selection$bloc)
  )
}
