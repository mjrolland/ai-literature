# Conversion des suppléments pour l'étape 2 (extraction).
#
# Les PDF, XML, CSV, TXT et images sont lus tels quels. Les fichiers Word
# (.docx) et Excel (.xlsx, .xls) sont convertis en texte Markdown à côté de
# l'original : <PMID>_supp1.docx -> <PMID>_supp1.docx.md. Les images contenues
# dans un .docx sont extraites dans <PMID>_supp1_figures/ (utile pour
# repérer les estimations publiées seulement en figure). Les archives .zip
# sont décompressées en <PMID>_supp1_1.pdf, <PMID>_supp1_2.xlsx…
# L'original reste la référence : la conversion sert seulement à la lecture.

formats_lisibles <- c("pdf", "xml", "csv", "tsv", "txt", "md", "png", "jpg", "jpeg", "gif")
formats_convertibles <- c("docx", "xlsx", "xls")

# Met une cellule sur une seule ligne, sans casser le tableau Markdown.
nettoyer_cellule <- function(x) {
  x[is.na(x)] <- ""
  x <- gsub("[\r\n\t]+", " ", x)
  x <- gsub("\\|", "\\\\|", x)
  trimws(gsub(" {2,}", " ", x))
}

tableau_markdown <- function(lignes) {
  lignes <- Filter(function(l) any(nzchar(l)), lignes)
  if (length(lignes) == 0) return(character())
  n <- max(lengths(lignes))
  lignes <- lapply(lignes, function(l) c(nettoyer_cellule(l), rep("", n - length(l))))
  md <- vapply(lignes, function(l) paste0("| ", paste(l, collapse = " | "), " |"), character(1))
  c(md[1], paste0("|", strrep(" --- |", n)), md[-1])
}

# ---------------------------------------------------------------------------
# Word (.docx)

docx_vers_markdown <- function(chemin, sortie) {
  tmp <- tempfile("docx_")
  utils::unzip(chemin, exdir = tmp)
  on.exit(unlink(tmp, recursive = TRUE))
  doc <- xml2::read_xml(file.path(tmp, "word", "document.xml"))
  ns <- xml2::xml_ns(doc)
  if (!"a" %in% names(ns)) ns <- c(ns, a = "http://schemas.openxmlformats.org/drawingml/2006/main")
  if (!"r" %in% names(ns)) ns <- c(ns, r = "http://schemas.openxmlformats.org/officeDocument/2006/relationships")

  # Images : identifiant de relation -> fichier dans word/media
  rels_chemin <- file.path(tmp, "word", "_rels", "document.xml.rels")
  rels <- character()
  if (file.exists(rels_chemin)) {
    r <- xml2::xml_ns_strip(xml2::read_xml(rels_chemin))
    noeuds <- xml2::xml_find_all(r, "//Relationship")
    rels <- stats::setNames(xml2::xml_attr(noeuds, "Target"), xml2::xml_attr(noeuds, "Id"))
  }
  dossier_figures <- paste0(tools::file_path_sans_ext(sortie, compression = FALSE), "_figures")
  dossier_figures <- sub("\\.docx_figures$", "_figures", dossier_figures)

  texte_run <- function(run) {
    morceaux <- xml2::xml_find_all(
      run, "./w:t | ./w:tab | ./w:br | ./w:noBreakHyphen | .//a:blip[not(ancestor::*[local-name()='Fallback'])]", ns
    )
    txt <- vapply(morceaux, function(m) {
      switch(xml2::xml_name(m),
        t = xml2::xml_text(m),
        tab = " ",
        br = " ",
        noBreakHyphen = "-",
        blip = {
          cible <- rels[xml2::xml_attr(m, "r:embed", ns)]
          if (is.na(cible)) return("")
          src <- file.path(tmp, "word", cible)
          if (!file.exists(src)) return("")
          dir.create(dossier_figures, showWarnings = FALSE)
          file.copy(src, file.path(dossier_figures, basename(src)), overwrite = TRUE)
          paste0(" [Image : ", basename(dossier_figures), "/", basename(src), "] ")
        },
        ""
      )
    }, character(1))
    txt <- paste(txt, collapse = "")
    exposant <- xml2::xml_find_first(run, "./w:rPr/w:vertAlign[@w:val='superscript']", ns)
    if (!inherits(exposant, "xml_missing") && nzchar(txt)) txt <- paste0("^", txt)
    txt
  }
  # Word stocke certaines zones de texte deux fois (version moderne et version
  # de secours « mc:Fallback ») : on ignore la version de secours.
  texte_paragraphe <- function(p) {
    runs <- xml2::xml_find_all(p, ".//w:r[not(ancestor::*[local-name()='Fallback'])]", ns)
    paste(vapply(runs, texte_run, character(1)), collapse = "")
  }
  tableau <- function(tbl) {
    lignes <- lapply(xml2::xml_find_all(tbl, "./w:tr", ns), function(tr) {
      unlist(lapply(xml2::xml_find_all(tr, "./w:tc", ns), function(tc) {
        txt <- paste(vapply(xml2::xml_find_all(tc, ".//w:p", ns), texte_paragraphe, character(1)), collapse = " ")
        span <- as.integer(xml2::xml_attr(xml2::xml_find_first(tc, "./w:tcPr/w:gridSpan", ns), "w:val", ns))
        c(txt, rep("", max(0, (if (is.na(span)) 1 else span) - 1)))
      }))
    })
    c("", tableau_markdown(lignes), "")
  }

  corps <- xml2::xml_find_first(doc, "//w:body", ns)
  sortie_texte <- unlist(lapply(xml2::xml_children(corps), function(n) {
    switch(xml2::xml_name(n),
      p = texte_paragraphe(n),
      tbl = tableau(n),
      sdt = vapply(xml2::xml_find_all(n, ".//w:p", ns), texte_paragraphe, character(1)),
      character()
    )
  }))
  sortie_texte <- sortie_texte[!(sortie_texte == "" & c(FALSE, utils::head(sortie_texte, -1) == ""))]
  entete <- c(
    paste0("<!-- Conversion automatique de ", basename(chemin), " en texte. ",
           "En cas de doute sur une valeur, se reporter au fichier d'origine. ",
           "Un « ^ » marque un exposant (renvoi de note). ",
           "Les images sont extraites dans le dossier ", basename(dossier_figures), "/ ",
           "(les formats TIFF et EMF ne s'ouvrent pas toujours sans logiciel dédié). -->"),
    ""
  )
  writeLines(enc2utf8(c(entete, sortie_texte)), sortie, useBytes = TRUE)
}

# ---------------------------------------------------------------------------
# Excel (.xlsx, .xls)

excel_vers_markdown <- function(chemin, sortie) {
  onglets <- readxl::excel_sheets(chemin)
  lignes <- c(
    paste0("<!-- Conversion automatique de ", basename(chemin), " en texte, un tableau par onglet. ",
           "Les colonnes sont nommées A, B, C… comme dans Excel ; ",
           "les nombres sont ceux stockés dans les cellules (sans arrondi d'affichage). -->"),
    ""
  )
  for (onglet in onglets) {
    d <- suppressMessages(readxl::read_excel(chemin, sheet = onglet, col_names = FALSE, col_types = "text"))
    lignes <- c(lignes, paste0("## Onglet : ", onglet), "")
    if (nrow(d) == 0) {
      lignes <- c(lignes, "(onglet vide)", "")
      next
    }
    d <- as.data.frame(d)
    garder <- vapply(d, function(col) any(!is.na(col)), logical(1))
    d <- d[, garder, drop = FALSE]
    lettres <- c(LETTERS, as.vector(outer(LETTERS, LETTERS, function(x, y) paste0(x, y))))
    entete <- lettres[which(garder)]
    contenu <- lapply(seq_len(nrow(d)), function(i) unlist(d[i, ], use.names = FALSE))
    contenu <- Filter(function(l) any(!is.na(l)), contenu)
    lignes <- c(lignes, tableau_markdown(c(list(entete), contenu)), "")
  }
  writeLines(enc2utf8(lignes), sortie, useBytes = TRUE)
}

# ---------------------------------------------------------------------------
# Archives .zip

decompresser_supplement <- function(chemin) {
  base <- tools::file_path_sans_ext(basename(chemin))
  tmp <- tempfile("zip_")
  contenu <- tryCatch(utils::unzip(chemin, exdir = tmp), error = function(e) character())
  contenu <- contenu[!grepl("__MACOSX|/\\.", contenu) & file.info(contenu)$size > 0]
  for (i in seq_along(contenu)) {
    file.copy(contenu[i], file.path(dirname(chemin), paste0(base, "_", i, ".", extension(contenu[i]))), overwrite = TRUE)
  }
  unlink(tmp, recursive = TRUE)
  length(contenu)
}

# ---------------------------------------------------------------------------
# Toutes les conversions, pour tous les suppléments présents dans pdf/.
# Renvoie un tableau : fichier, statut (lisible / converti / decompresse /
# non lisible / echec).

preparer_supplements <- function() {
  dossier <- dossier_textes()
  motif <- "^[0-9]+_supp[0-9]+(_[0-9]+)?\\.[A-Za-z0-9]+$"
  zips <- list.files(dossier, pattern = motif)
  zips <- zips[extension(zips) == "zip"]
  for (z in zips) {
    deja <- list.files(dossier, pattern = paste0("^", tools::file_path_sans_ext(z), "_[0-9]+\\."))
    if (length(deja) == 0) decompresser_supplement(file.path(dossier, z))
  }

  fichiers <- list.files(dossier, pattern = motif)
  statut <- vapply(fichiers, function(f) {
    ext <- extension(f)
    chemin <- file.path(dossier, f)
    if (ext %in% formats_lisibles) return("lisible")
    if (ext == "zip") return("decompresse")
    if (!ext %in% formats_convertibles) return("non lisible")
    sortie <- paste0(chemin, ".md")
    if (file.exists(sortie) && file.mtime(sortie) >= file.mtime(chemin)) return("converti")
    ok <- tryCatch({
      if (ext == "docx") docx_vers_markdown(chemin, sortie) else excel_vers_markdown(chemin, sortie)
      TRUE
    }, error = function(e) {
      cli::cli_alert_danger("Conversion impossible de {.file {f}} : {conditionMessage(e)}")
      FALSE
    })
    if (ok) "converti" else "echec"
  }, character(1))
  data.frame(fichier = fichiers, statut = unname(statut))
}
