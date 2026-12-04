# État des textes avant l'extraction, et liste de ce qu'il faut récupérer à la main.

fichier_a_recuperer <- function() here::here("a_recuperer.xlsx")

# PMID pour lesquels l'étudiant a écrit « oui » dans la colonne
# « supplements_ok » de a_recuperer.xlsx (tous les suppléments sont dans pdf/,
# ou l'article n'en a pas).
lire_confirmations <- function() {
  if (!file.exists(fichier_a_recuperer())) return(character())
  d <- tryCatch(readxl::read_excel(fichier_a_recuperer(), col_types = "text"), error = function(e) NULL)
  if (is.null(d) || !all(c("PMID", "supplements_ok") %in% names(d))) return(character())
  d$PMID[interpreter_inclus(d$supplements_ok)]
}

# Une ligne par article inclus : ce qui est présent, ce qui manque, et si
# l'article est prêt pour l'extraction.
etat_textes <- function(articles, supplements) {
  journal <- lire_journal()
  # Les « oui » saisis dans a_recuperer.xlsx sont mémorisés dans le journal :
  # une fois l'article prêt, il sort de a_recuperer.xlsx, mais la
  # confirmation doit rester.
  confirmes <- union(lire_confirmations(), journal$pmid[interpreter_inclus(journal$supplements_ok)])
  nouveaux <- setdiff(confirmes, journal$pmid)
  if (length(nouveaux) > 0) {
    ajout <- journal[rep(NA_integer_, length(nouveaux)), , drop = FALSE]
    ajout$pmid <- nouveaux
    journal <- rbind(journal, ajout)
  }
  journal$supplements_ok <- ifelse(journal$pmid %in% confirmes, "oui", NA_character_)
  ecrire_journal(journal)

  lignes <- lapply(seq_len(nrow(articles)), function(i) {
    a <- articles[i, ]
    pmid <- a$PMID
    j <- journal[journal$pmid == pmid, , drop = FALSE]
    texte <- fichier_texte(pmid)
    n_attendus <- if (nrow(j) == 1 && !is.na(texte) && grepl("\\.xml$", texte)) as.integer(j$n_supp_attendus) else NA_integer_
    presents <- supplements_presents(pmid)
    numeros <- numero_supplement(presents)
    manquants <- if (!is.na(n_attendus)) setdiff(seq_len(n_attendus), numeros) else integer()
    noms_orig <- if (nrow(j) == 1 && !is.na(j$supp_noms_originaux)) strsplit(j$supp_noms_originaux, " ; ")[[1]] else character()
    non_lisibles <- supplements$fichier[supplements$statut %in% c("non lisible", "echec") &
                                          startsWith(supplements$fichier, paste0(pmid, "_"))]
    confirme <- pmid %in% confirmes

    a_faire <- character()
    fichiers <- character()
    generique <- paste0(pmid, "_supp1.<ext>, ", pmid, "_supp2.<ext>… (dans l'ordre du site de l'éditeur)")
    if (is.na(texte)) {
      a_faire <- c(a_faire, "Article (texte intégral PDF) + suppléments : à télécharger sur le site de l'éditeur")
      fichiers <- c(paste0(pmid, ".pdf"), generique)
    } else if (length(manquants) > 0 && !confirme) {
      connus <- manquants <= length(noms_orig)
      detail <- paste0("supp", manquants, ifelse(connus, paste0(" (", noms_orig[manquants], ")"), ""))
      a_faire <- c(a_faire, paste0("Suppléments manquants : ", paste(detail, collapse = ", ")))
      fichiers <- ifelse(
        connus,
        paste0(pmid, "_supp", manquants, ".", extension(noms_orig[manquants]),
               " (fichier d'origine : ", noms_orig[manquants], ")"),
        paste0(pmid, "_supp", manquants, ".<ext>")
      )
    } else if (is.na(n_attendus) && !confirme) {
      a_faire <- c(a_faire, "Suppléments : vérifier sur le site de l'éditeur s'il y en a, les déposer, puis écrire oui dans supplements_ok")
      fichiers <- generique
    }
    if (length(non_lisibles) > 0) {
      a_faire <- c(a_faire, paste0("Format non lisible, à convertir en PDF : ", paste(non_lisibles, collapse = ", ")))
    }

    data.frame(
      PMID = pmid,
      premier_auteur = a$`First Author`,
      annee = a$`Publication Year`,
      titre = a$Title,
      DOI = a$DOI,
      PMCID = if (nrow(j) == 1) j$pmcid else a$PMCID,
      theme = a$theme,
      texte = texte,
      source_texte = if (nrow(j) == 1) j$source_texte else NA_character_,
      n_supp_attendus = n_attendus,
      n_supp_presents = length(unique(numeros)),
      supplements = paste(presents, collapse = " ; "),
      supplements_ok = if (confirme) "oui" else NA_character_,
      lien_acces_libre = if (nrow(j) == 1) j$lien_acces_libre else NA_character_,
      remarque = if (nrow(j) == 1) j$remarque else NA_character_,
      pret = length(a_faire) == 0,
      a_faire = paste(a_faire, collapse = " | "),
      fichiers_a_deposer = paste(fichiers, collapse = " ; ")
    )
  })
  do.call(rbind, lignes)
}

# Écrit a_recuperer.xlsx pour les articles qui ne sont pas prêts. Garde les
# « oui » déjà saisis dans la colonne supplements_ok.
ecrire_a_recuperer <- function(etat) {
  manque <- etat[!etat$pret, , drop = FALSE]
  if (nrow(manque) == 0) {
    if (file.exists(fichier_a_recuperer())) unlink(fichier_a_recuperer())
    return(invisible(NULL))
  }
  tableau <- data.frame(
    PMID = manque$PMID,
    premier_auteur = manque$premier_auteur,
    annee = manque$annee,
    titre = manque$titre,
    lien_DOI = ifelse(doi_valide(manque$DOI), paste0("https://doi.org/", manque$DOI), NA),
    # Page PMC : les suppléments des manuscrits d'auteur (NIHMS) y sont téléchargeables
    lien_PMC = ifelse(is.na(manque$PMCID), NA, paste0("https://pmc.ncbi.nlm.nih.gov/articles/", manque$PMCID, "/")),
    lien_acces_libre = manque$lien_acces_libre,
    ce_qui_manque = manque$a_faire,
    fichiers_a_deposer = manque$fichiers_a_deposer,
    dossier_de_destination = normalizePath(dossier_textes(), winslash = "/"),
    supplements_ok = manque$supplements_ok,
    check.names = FALSE
  )

  ok <- tryCatch({
    ecrire_excel(tableau, fichier_a_recuperer(), onglet = "a_recuperer",
                 liens = c("lien_DOI", "lien_PMC", "lien_acces_libre"))
    TRUE
  }, error = function(e) FALSE)
  if (!ok) {
    cli::cli_alert_danger(
      "Impossible d'écrire {.file a_recuperer.xlsx} : fermez-le dans Excel puis relancez le script."
    )
  }
  invisible(tableau)
}

# Bilan dans la console et fichier pdf/statut_textes.csv (lu par l'étape 2).
afficher_bilan <- function(etat) {
  utils::write.csv(etat, file.path(dossier_textes(), "statut_textes.csv"), row.names = FALSE, na = "")
  n <- nrow(etat)
  n_pret <- sum(etat$pret)
  cli::cli_h2("Bilan")
  cli::cli_text("{n_pret} article{?s} sur {n} prêt{?s} pour l'extraction.")
  if (n_pret > 0) {
    cli::cli_alert_success("Prêts : {paste(etat$PMID[etat$pret], collapse = ', ')}")
  }
  if (n_pret < n) {
    pas_prets <- etat[!etat$pret, ]
    cli::cli_alert_warning("À compléter à la main ({nrow(pas_prets)}) :")
    for (i in seq_len(nrow(pas_prets))) {
      cli::cli_bullets(c("*" = "{pas_prets$PMID[i]} ({pas_prets$premier_auteur[i]}, {pas_prets$annee[i]}) : {pas_prets$a_faire[i]}"))
    }
    cli::cli_h2("Que faire maintenant ?")
    cli::cli_ol(c(
      "Ouvrez {.file a_recuperer.xlsx} (à la racine du projet).",
      "Pour chaque ligne, ouvrez le lien DOI (connecté à l'accès de votre institution) et téléchargez l'article et ses suppléments.",
      "Renommez chaque fichier comme indiqué dans la colonne {.field fichiers_a_deposer} et mettez-le dans le dossier {.path pdf/}.",
      "Quand tous les suppléments d'un article sont déposés (ou s'il n'y en a pas), écrivez {.val oui} dans la colonne {.field supplements_ok}, puis enregistrez et fermez le fichier.",
      "Lancez {.file 02_verifier_textes.R} pour vérifier."
    ))
  } else {
    cli::cli_alert_success("Tout est prêt. Étape suivante : l'extraction (voir le README).")
  }
  invisible(etat)
}
