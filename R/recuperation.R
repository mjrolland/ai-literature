# Étape 1 : récupération des textes intégraux et des suppléments en accès libre.
#
# Sources, dans l'ordre :
#   1. identifiant PMC (PMCID) : liste d'entrée, sinon convertisseur d'identifiants de PMC ;
#   2. texte intégral XML (JATS) : API Europe PMC, puis NCBI E-utilities,
#      puis jeu de données ouvert PMC sur AWS (pmc-oa-opendata) ;
#   3. suppléments : API Europe PMC, puis jeu de données ouvert PMC sur AWS ;
#   4. sinon, PDF en accès libre trouvé par Unpaywall à partir du DOI
#      (version publiée ou acceptée seulement, jamais une prépublication).
# Ce qui n'a pas pu être récupéré va dans a_recuperer.xlsx, pour un
# téléchargement manuel via l'accès institutionnel. Aucune protection
# d'éditeur n'est contournée : une page qui ne renvoie pas directement le
# fichier est simplement signalée.

url_europepmc <- "https://www.ebi.ac.uk/europepmc/webservices/rest"
url_pmc_s3 <- "https://pmc-oa-opendata.s3.amazonaws.com"

# Fichier qui garde la trace de ce qui a été récupéré et d'où.
fichier_journal <- function() file.path(dossier_textes(), "recuperation.csv")

colonnes_journal <- c(
  "pmid", "pmcid", "source_texte", "n_supp_attendus", "supp_noms_originaux",
  "source_supp", "lien_acces_libre", "remarque", "date", "supplements_ok"
)

lire_journal <- function() {
  journal <- if (file.exists(fichier_journal())) {
    utils::read.csv(fichier_journal(), colClasses = "character", na.strings = "")
  } else {
    data.frame(pmid = character())
  }
  for (col in setdiff(colonnes_journal, names(journal))) journal[[col]] <- rep(NA_character_, nrow(journal))
  journal[, colonnes_journal, drop = FALSE]
}

ecrire_journal <- function(journal) {
  utils::write.csv(journal, fichier_journal(), row.names = FALSE, na = "")
}

# ---------------------------------------------------------------------------
# Identifiants PMC

# Complète les PMCID manquants avec le convertisseur d'identifiants de PMC
# (une seule requête pour toute la liste), puis Europe PMC en secours.
completer_pmcid <- function(articles) {
  manquants <- articles$PMID[is.na(articles$PMCID)]
  if (length(manquants) == 0) return(articles)

  req <- requete("https://pmc.ncbi.nlm.nih.gov/tools/idconv/api/v1/articles/", delai = 60) |>
    httr2::req_url_query(ids = paste(manquants, collapse = ","), format = "json", tool = "ai-literature")
  resp <- executer(req)
  trouves <- character()
  if (!is.null(resp)) {
    for (r in httr2::resp_body_json(resp)$records) {
      if (!is.null(r$pmcid)) trouves[as.character(r$pmid)] <- r$pmcid
    }
  } else {
    # Secours : recherche Europe PMC, article par article
    for (pmid in manquants) {
      req <- requete(paste0(url_europepmc, "/search"), delai = 30) |>
        httr2::req_url_query(query = paste0("EXT_ID:", pmid, " AND SRC:MED"), format = "json", resultType = "lite")
      resp <- executer(req)
      if (is.null(resp)) next
      res <- httr2::resp_body_json(resp)$resultList$result
      if (length(res) > 0 && !is.null(res[[1]]$pmcid)) trouves[pmid] <- res[[1]]$pmcid
    }
  }
  idx <- match(names(trouves), articles$PMID)
  articles$PMCID[idx] <- trouves
  articles
}

# ---------------------------------------------------------------------------
# Texte intégral XML

# Un XML n'est utile que s'il contient le corps de l'article (certains
# éditeurs n'autorisent que le résumé).
xml_complet <- function(brut) {
  doc <- tryCatch(xml2::read_xml(brut), error = function(e) NULL)
  if (is.null(doc)) return(FALSE)
  corps <- xml2::xml_find_first(doc, "//body")
  !inherits(corps, "xml_missing") && nchar(xml2::xml_text(corps)) > 2000
}

# Liste les fichiers du jeu de données ouvert PMC sur AWS pour un PMCID.
lister_pmc_s3 <- function(pmcid) {
  req <- requete(url_pmc_s3, delai = 60) |>
    httr2::req_url_query(`list-type` = 2, prefix = paste0(pmcid, "."))
  resp <- executer(req)
  if (is.null(resp)) return(character())
  doc <- xml2::xml_ns_strip(xml2::read_xml(httr2::resp_body_string(resp)))
  cles <- xml2::xml_text(xml2::xml_find_all(doc, "//Contents/Key"))
  # Garder la version la plus récente de l'article (PMC123.1/, PMC123.2/…)
  if (length(cles) == 0) return(cles)
  versions <- as.integer(sub("^[^.]+\\.([0-9]+)/.*$", "\\1", cles))
  cles[versions == max(versions)]
}

telecharger_brut <- function(url, delai = 120) {
  resp <- executer(requete(url, delai = delai))
  if (is.null(resp)) return(NULL)
  httr2::resp_body_raw(resp)
}

# Télécharge le XML JATS ; renvoie le nom de la source utilisée, ou NA.
telecharger_xml <- function(pmcid, destination) {
  sources <- list(
    "Europe PMC" = function() telecharger_brut(paste0(url_europepmc, "/", pmcid, "/fullTextXML"), delai = 45),
    "NCBI PMC" = function() telecharger_brut(paste0(
      "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/efetch.fcgi?db=pmc&tool=ai-literature&id=",
      sub("^PMC", "", pmcid)
    )),
    "PMC (AWS)" = function() {
      cle <- grep("\\.xml$", lister_pmc_s3(pmcid), value = TRUE)
      if (length(cle) == 0) return(NULL)
      telecharger_brut(paste0(url_pmc_s3, "/", cle[1]))
    }
  )
  for (nom in names(sources)) {
    brut <- sources[[nom]]()
    if (!is.null(brut) && xml_complet(brut)) {
      writeBin(brut, destination)
      return(nom)
    }
  }
  NA_character_
}

# Liste des suppléments déclarés dans le XML : numéro, nom de fichier
# d'origine, légende.
lister_supplements_xml <- function(chemin_xml) {
  doc <- xml2::read_xml(chemin_xml)
  noeuds <- xml2::xml_find_all(doc, "//*[local-name()='supplementary-material']")
  noms <- vapply(noeuds, function(n) {
    porteurs <- c(list(n), as.list(xml2::xml_find_all(n, ".//*[local-name()='media' or local-name()='inline-supplementary-material']")))
    for (p in porteurs) {
      attrs <- xml2::xml_attrs(p)
      href <- attrs[grepl("href$", names(attrs))]
      if (length(href) > 0 && nzchar(href[1])) return(unname(href[1]))
    }
    NA_character_
  }, character(1))
  legendes <- vapply(noeuds, function(n) {
    texte <- xml2::xml_text(xml2::xml_find_first(n, ".//*[local-name()='caption' or local-name()='label']"))
    if (is.na(texte)) "" else trimws(gsub("\\s+", " ", texte))
  }, character(1))
  garder <- !is.na(noms) & !duplicated(noms)
  data.frame(numero = seq_len(sum(garder)), fichier_original = noms[garder], legende = legendes[garder])
}

extension <- function(nom) tolower(tools::file_ext(nom))

# Fichiers de suppléments présents pour un PMID : <PMID>_supp1.pdf,
# <PMID>_supp2.xlsx… Les versions converties (<PMID>_supp2.xlsx.md) ne sont
# pas comptées.
supplements_presents <- function(pmid) {
  list.files(dossier_textes(), pattern = paste0("^", pmid, "_supp[0-9]+(_[0-9]+)?\\.[A-Za-z0-9]+$"))
}

numero_supplement <- function(fichiers) {
  as.integer(sub("^[0-9]+_supp([0-9]+).*$", "\\1", fichiers))
}

# Télécharge les suppléments manquants déclarés dans le XML.
# Renvoie la (les) source(s) utilisée(s).
telecharger_supplements <- function(pmid, pmcid, supp) {
  deja <- numero_supplement(supplements_presents(pmid))
  a_faire <- supp[!supp$numero %in% deja, , drop = FALSE]
  if (nrow(a_faire) == 0) return(character())
  sources <- character()

  enregistrer <- function(numero, chemin_source) {
    dest <- file.path(dossier_textes(), paste0(pmid, "_supp", numero, ".", extension(chemin_source)))
    file.copy(chemin_source, dest, overwrite = TRUE)
  }

  # 1. Europe PMC : une archive zip avec tous les suppléments
  zip <- telecharger_brut(paste0(url_europepmc, "/", pmcid, "/supplementaryFiles"), delai = 180)
  if (!is.null(zip) && length(zip) > 4 && identical(zip[1:2], charToRaw("PK"))) {
    tmp <- tempfile("supp_")
    dir.create(tmp)
    fichier_zip <- file.path(tmp, "supp.zip")
    writeBin(zip, fichier_zip)
    contenu <- tryCatch(utils::unzip(fichier_zip, exdir = tmp), error = function(e) character())
    for (i in seq_len(nrow(a_faire))) {
      trouve <- contenu[basename(contenu) == basename(a_faire$fichier_original[i])]
      if (length(trouve) > 0) {
        enregistrer(a_faire$numero[i], trouve[1])
        sources <- union(sources, "Europe PMC")
      }
    }
    unlink(tmp, recursive = TRUE)
  }

  # 2. Jeu de données ouvert PMC sur AWS, fichier par fichier
  deja <- numero_supplement(supplements_presents(pmid))
  a_faire <- a_faire[!a_faire$numero %in% deja, , drop = FALSE]
  if (nrow(a_faire) > 0) {
    cles <- lister_pmc_s3(pmcid)
    for (i in seq_len(nrow(a_faire))) {
      cle <- cles[basename(cles) == basename(a_faire$fichier_original[i])]
      if (length(cle) == 0) next
      brut <- telecharger_brut(paste0(url_pmc_s3, "/", cle[1]), delai = 300)
      if (is.null(brut)) next
      tmp <- file.path(tempdir(), basename(cle[1]))
      writeBin(brut, tmp)
      enregistrer(a_faire$numero[i], tmp)
      unlink(tmp)
      sources <- union(sources, "PMC (AWS)")
    }
  }
  sources
}

# ---------------------------------------------------------------------------
# Unpaywall

# Cherche un PDF en accès libre pour un DOI. Ne garde que les versions
# publiées ou acceptées (une prépublication peut avoir d'autres chiffres).
# Renvoie list(source, lien_acces_libre, remarque).
telecharger_unpaywall <- function(doi, email, destination) {
  res <- list(source = NA_character_, lien = NA_character_, remarque = NA_character_)
  if (!nzchar(email) || !doi_valide(doi)) return(res)

  req <- requete(paste0("https://api.unpaywall.org/v2/", utils::URLencode(doi, reserved = FALSE)), delai = 30) |>
    httr2::req_url_query(email = email)
  resp <- executer(req)
  if (is.null(resp)) {
    res$remarque <- "Unpaywall : pas de réponse"
    return(res)
  }
  info <- httr2::resp_body_json(resp)
  if (!isTRUE(info$is_oa) || length(info$oa_locations) == 0) {
    res$remarque <- "pas de version en accès libre connue d'Unpaywall"
    return(res)
  }

  versions_ok <- c("publishedVersion", "acceptedVersion")
  lieux <- Filter(function(l) isTRUE(l$version %in% versions_ok), info$oa_locations)
  if (length(lieux) == 0) {
    res$lien <- info$oa_locations[[1]]$url %||% NA_character_
    res$remarque <- "seule une prépublication est en accès libre : chercher la version publiée"
    return(res)
  }
  res$lien <- lieux[[1]]$url_for_landing_page %||% lieux[[1]]$url %||% NA_character_

  for (l in lieux) {
    url <- l$url_for_pdf
    if (is.null(url)) next
    brut <- telecharger_brut(url, delai = 120)
    if (!is.null(brut) && length(brut) > 1000 && identical(brut[1:4], charToRaw("%PDF"))) {
      writeBin(brut, destination)
      res$source <- paste0("Unpaywall (", l$host_type %||% "?", ", ", l$version, ")")
      return(res)
    }
  }
  res$remarque <- "accès libre signalé, mais le site ne permet pas le téléchargement automatique"
  res
}

# ---------------------------------------------------------------------------
# Boucle principale

fichier_texte <- function(pmid) {
  candidats <- file.path(dossier_textes(), paste0(pmid, c(".xml", ".pdf")))
  present <- candidats[file.exists(candidats)]
  if (length(present) == 0) NA_character_ else basename(present[1])
}

recuperer_textes <- function(articles, email) {
  dir.create(dossier_textes(), showWarnings = FALSE)
  journal <- lire_journal()

  cli::cli_progress_step("Recherche des identifiants PMC")
  articles <- completer_pmcid(articles)
  cli::cli_progress_done()

  for (i in seq_len(nrow(articles))) {
    a <- articles[i, ]
    pmid <- a$PMID
    cli::cli_h3("{pmid} - {a$`First Author`} ({a$`Publication Year`})")

    ligne <- journal[journal$pmid == pmid, , drop = FALSE]
    if (nrow(ligne) == 0) {
      ligne <- journal[NA_integer_, , drop = FALSE]
      ligne$pmid <- pmid
    }
    ligne$pmcid <- a$PMCID
    ligne$date <- format(Sys.time(), "%Y-%m-%d %H:%M")

    # Texte intégral
    texte <- fichier_texte(pmid)
    if (!is.na(texte)) {
      cli::cli_alert_success("Texte déjà présent : {.file {texte}}")
    } else {
      if (!is.na(a$PMCID)) {
        source <- telecharger_xml(a$PMCID, file.path(dossier_textes(), paste0(pmid, ".xml")))
        if (!is.na(source)) {
          ligne$source_texte <- paste0(source, " (XML)")
          cli::cli_alert_success("Texte intégral XML récupéré ({source})")
        }
      }
      if (is.na(fichier_texte(pmid))) {
        up <- telecharger_unpaywall(a$DOI, email, file.path(dossier_textes(), paste0(pmid, ".pdf")))
        ligne$lien_acces_libre <- up$lien
        ligne$remarque <- up$remarque
        if (!is.na(up$source)) {
          ligne$source_texte <- up$source
          cli::cli_alert_success("PDF récupéré via {up$source}")
        } else {
          cli::cli_alert_danger("Texte intégral non récupéré{if (!is.na(up$remarque)) paste0(' : ', up$remarque) else ''}")
        }
      }
    }

    # Suppléments déclarés dans le XML
    xml <- file.path(dossier_textes(), paste0(pmid, ".xml"))
    if (file.exists(xml)) {
      supp <- lister_supplements_xml(xml)
      ligne$n_supp_attendus <- nrow(supp)
      ligne$supp_noms_originaux <- paste(supp$fichier_original, collapse = " ; ")
      if (nrow(supp) == 0) {
        cli::cli_alert_info("Aucun supplément déclaré dans l'article")
      } else {
        sources <- telecharger_supplements(pmid, a$PMCID, supp)
        if (length(sources) > 0) ligne$source_supp <- paste(sources, collapse = " + ")
        n_ok <- sum(supp$numero %in% numero_supplement(supplements_presents(pmid)))
        if (n_ok == nrow(supp)) {
          cli::cli_alert_success("Suppléments : {n_ok}/{nrow(supp)}")
        } else {
          cli::cli_alert_warning("Suppléments : {n_ok}/{nrow(supp)} (les autres vont dans la liste à récupérer)")
        }
      }
    } else if (!is.na(fichier_texte(pmid))) {
      cli::cli_alert_info("Suppléments : à vérifier sur le site de l'éditeur")
    }

    journal <- rbind(journal[journal$pmid != pmid, , drop = FALSE], ligne[, names(journal)])
  }
  ecrire_journal(journal)
  invisible(articles)
}
