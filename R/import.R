# Importing the files downloaded by hand.
#
# The user drops the files as downloaded (publisher names such as
# "1-s2.0-S0013935125003329-main.pdf") in downloads/, or directly in pdf/.
# For each file, the script finds which article it belongs to and whether it
# is the article or a supplement, copies it to pdf/ under the standard name
# (<PMID>.pdf, <PMID>_supp1.docx...) and moves the original to
# downloads/imported/. Files it cannot place stay in downloads/; dropping them
# in a folder named after the PMID (downloads/38614325/) settles it.
#
# How a file is matched to an article, in order:
#   1. it is in a downloads/<PMID>/ folder;
#   2. its name contains the PMID, the PMCID or a code from the DOI
#      (for example "6c01402" for 10.1021/acs.est.6c01402);
#   3. its first pages contain the article's DOI or title;
#   4. its name shares a stem with a matched file
#      ("...-mmc1.docx" goes with "...-main.pdf").

downloads_dir <- function() project_path("downloads")
imported_dir <- function() path(downloads_dir(), "imported")
import_log_path <- function() path(texts_dir(), "import_log.csv")

# Names of the files the scripts create in pdf/
project_files <- c("fetch_log.csv", "text_status.csv", "import_log.csv")

# Standard names in pdf/: <PMID>.xml, <PMID>.pdf, <PMID>_supp1.docx, and the
# converted copies <PMID>_supp1.docx.md or <PMID>_supp1.doc.pdf.
standard_name <- paste0(
  "^[0-9]+",
  "([.](xml|pdf)|_supp[0-9]+(_[0-9]+)?[.][A-Za-z0-9]+([.](md|pdf))?)$"
)

# Lock and hidden files left by Word, Excel or LibreOffice
is_temporary_file <- function(name) {
  str_detect(name, "^(~\\$|\\.~lock|\\.)")
}

# Text of the first pages of a file ------------------------------------------

# Lower case letters and digits only, ligatures expanded ("ﬀ" -> "ff"), so that
# line breaks and hyphenation in PDF text do not prevent a match.
normalize_text <- function(text) {
  text |>
    stringi::stri_trans_nfkc() |>
    str_to_lower() |>
    str_remove_all("[^a-z0-9]")
}

pdf_start_text <- function(file) {
  pages <- tryCatch(
    suppressMessages(pdftools::pdf_text(file)),
    error = \(e) character()
  )
  str_flatten(head(pages, 2), " ")
}

docx_plain_text <- function(file) {
  tryCatch(
    {
      document <- xml2::read_xml(unz(file, "word/document.xml"))
      document |>
        xml2::xml_find_all("//w:t", xml2::xml_ns(document)) |>
        xml2::xml_text() |>
        str_flatten(" ")
    },
    error = \(e) ""
  )
}

excel_plain_text <- function(file) {
  tryCatch(
    {
      cells <- readxl::read_excel(
        file,
        col_names = FALSE, col_types = "text", n_max = 50,
        .name_repair = "minimal"
      )
      str_flatten(na.omit(unlist(cells)), " ")
    },
    error = \(e) ""
  )
}

# The beginning of a file's text (empty for formats that cannot be read).
file_start_text <- function(file) {
  text <- switch(file_extension(file),
    pdf = pdf_start_text(file),
    docx = docx_plain_text(file),
    xlsx = excel_plain_text(file),
    xls = excel_plain_text(file),
    ""
  )
  str_sub(text, 1, 8000)
}

# Which article does a file belong to? ----------------------------------------

# Codes from the DOI that publishers put in file names: parts of the last
# DOI segment with both letters and digits ("6c01402" in acs.est.6c01402).
doi_name_codes <- function(doi) {
  if (is.na(doi)) {
    return(character())
  }
  doi |>
    str_extract("[^/]+$") |>
    str_split_1("[._-]") |>
    keep(\(part) str_length(part) >= 5) |>
    keep(\(part) str_detect(part, "[a-z]") && str_detect(part, "[0-9]")) |>
    str_to_lower()
}

name_matches_article <- function(name, pmid, pmcid, doi) {
  name <- str_to_lower(name)
  has_pmid <- str_detect(name, str_c("(?<![0-9])", pmid, "(?![0-9])"))
  has_pmcid <- !is.na(pmcid) && str_detect(name, str_to_lower(pmcid))
  has_doi_code <- any(str_detect(name, fixed(doi_name_codes(doi))))
  has_pmid || has_pmcid || has_doi_code
}

# Position of the article's DOI or title in the normalized text (Inf if
# absent). The title is compared on its first 60 characters.
content_match_position <- function(normalized_text, doi, title) {
  doi_position <- NA
  if (!is.na(doi)) {
    normalized_doi <- normalize_text(doi)
    doi_position <- str_locate(normalized_text, fixed(normalized_doi))[1, 1]
  }
  title_start <- str_sub(normalize_text(title), 1, 60)
  title_position <- str_locate(normalized_text, fixed(title_start))[1, 1]
  suppressWarnings(min(doi_position, title_position, na.rm = TRUE))
}

# Returns a one-row tibble: pmid (NA if not found) and identified_by.
identify_file <- function(file, text, articles) {
  not_found <- tibble(pmid = NA_character_, identified_by = NA_character_)

  folder <- path_file(path_dir(file))
  if (folder %in% articles$pmid) {
    return(tibble(pmid = folder, identified_by = "folder name"))
  }

  file_name <- path_file(file)
  by_name <- articles |>
    filter(pmap_lgl(
      list(pmid, pmcid, doi),
      \(pmid, pmcid, doi) name_matches_article(file_name, pmid, pmcid, doi)
    ))
  if (nrow(by_name) == 1) {
    return(tibble(pmid = by_name$pmid, identified_by = "file name"))
  }

  if (text == "") {
    return(not_found)
  }
  # The article cited first (its own title or DOI) wins over references
  positions <- map2_dbl(
    articles$doi, articles$title,
    \(doi, title) content_match_position(normalize_text(text), doi, title)
  )
  if (all(is.infinite(positions))) {
    return(not_found)
  }
  tibble(
    pmid = articles$pmid[which.min(positions)],
    identified_by = "DOI or title in the file"
  )
}

# File name without publisher suffixes: "1-s2.0-S0013935125003329-mmc1.docx"
# and "1-s2.0-S0013935125003329-main.pdf" share "1-s2.0-S0013935125003329".
file_stem <- function(name) {
  suffixes <- str_c(
    "(?i)[-_ .]*",
    "(main|mmc\\d*|si[-_ ]?\\d*|esm\\d*|moesm\\d*|supp\\w*|appendix\\w*)$"
  )
  name |>
    path_ext_remove() |>
    str_remove(suffixes)
}

# Article or supplement? ------------------------------------------------------

supplement_name_hint <- paste0(
  "(?i)(mmc\\d|supp|(^|[-_ ])si([-_ .\\d]|$)|esm|moesm|appendix|",
  "additional|media-\\d)"
)
article_name_hint <- "(?i)(^|[-_ ])main([-_ .]|$)"
supplement_text_hint <- "^.{0,300}(supportinginformation|supplementa|appendix)"

# Only a PDF can be the article itself; anything else is a supplement.
is_supplement <- function(name, text) {
  if (file_extension(name) != "pdf") {
    return(TRUE)
  }
  if (str_detect(name, supplement_name_hint)) {
    return(TRUE)
  }
  if (str_detect(name, article_name_hint)) {
    return(FALSE)
  }
  str_detect(normalize_text(text), supplement_text_hint)
}

# Saving to pdf/ --------------------------------------------------------------

same_content <- function(file, other_files) {
  if (length(other_files) == 0) {
    return(FALSE)
  }
  unname(tools::md5sum(file)) %in% unname(tools::md5sum(other_files))
}

# Number for a new supplement: first the numbers listed in the article's XML
# that are still missing, then the next free number.
next_supplement_number <- function(pmid) {
  present <- supplement_number(supplement_files(pmid))
  n_expected <- read_fetch_log() |>
    filter(pmid == .env$pmid) |>
    pull(n_supplements_expected) |>
    as.integer() |>
    first(default = NA_integer_)
  missing_listed <- setdiff(seq_len(coalesce(n_expected, 0L)), present)
  if (length(missing_listed) > 0) {
    return(min(missing_listed))
  }
  max(c(0, present)) + 1
}

# Copies a file to pdf/ under its standard name. Returns the new name, or a
# reason why it was not copied.
save_to_texts <- function(file, pmid, role) {
  if (role == "article") {
    destination <- path(texts_dir(), str_c(pmid, ".pdf"))
    if (!file_exists(destination)) {
      file_copy(file, destination)
      return(path_file(destination))
    }
    if (same_content(file, destination)) {
      return("already in pdf/")
    }
    return(NA_character_)
  }

  existing <- path(texts_dir(), supplement_files(pmid))
  if (same_content(file, existing)) {
    return("already in pdf/")
  }
  number <- next_supplement_number(pmid)
  new_name <- str_c(pmid, "_supp", number, ".", file_extension(file))
  file_copy(file, path(texts_dir(), new_name))
  new_name
}

# Moves an imported original to downloads/imported/ (keeping both copies if
# a file with the same name is already there).
archive_original <- function(file) {
  dir_create(imported_dir())
  destination <- path(imported_dir(), path_file(file))
  if (file_exists(destination)) {
    stamp <- format(Sys.time(), "%Y%m%d-%H%M%S")
    destination <- path(imported_dir(), str_c(stamp, "_", path_file(file)))
  }
  file_move(file, destination)
}

# Main function ---------------------------------------------------------------

# Files waiting to be imported: in downloads/ and its PMID folders, plus
# non-standard files dropped directly in pdf/ (moved to downloads/ first, so
# that pdf/ only holds standard names).
incoming_files <- function() {
  dir_create(downloads_dir())
  stray_files <- dir_ls(texts_dir(), type = "file") |>
    discard(\(file) path_file(file) %in% project_files) |>
    discard(\(file) str_detect(path_file(file), standard_name))
  walk(stray_files, \(file) {
    file_move(file, path(downloads_dir(), path_file(file)))
  })

  dir_ls(downloads_dir(), type = "file", recurse = 1) |>
    discard(\(file) path_dir(file) == imported_dir()) |>
    discard(\(file) is_temporary_file(path_file(file)))
}

# Imports the files downloaded by hand. Returns one row per file: original
# name, article, role, new name (NA if not imported) and how it was matched.
import_downloads <- function(articles) {
  files <- incoming_files()
  if (length(files) == 0) {
    return(tibble())
  }

  incoming <- tibble(file = as.character(files)) |>
    mutate(
      name = path_file(file),
      text = map_chr(file, file_start_text),
      stem = file_stem(name)
    )
  matches <- map2(incoming$file, incoming$text, \(file, text) {
    identify_file(file, text, articles)
  })
  incoming <- bind_cols(incoming, list_rbind(matches))

  # Files sharing a name stem with a matched file belong to the same article
  stems <- incoming |>
    filter(!is.na(pmid)) |>
    distinct(stem, pmid) |>
    filter(n() == 1, .by = stem)
  incoming <- incoming |>
    mutate(
      stem_pmid = stems$pmid[match(stem, stems$stem)],
      identified_by = if_else(
        is.na(pmid) & !is.na(stem_pmid),
        "same file name as the article's other files",
        identified_by
      ),
      pmid = coalesce(pmid, stem_pmid),
      is_supp = map2_lgl(name, text, is_supplement),
      role = if_else(is_supp, "supplement", "article")
    ) |>
    # Articles before supplements, supplements in name order (mmc1, mmc2...)
    arrange(pmid, role == "supplement", name)

  incoming$saved_as <- NA_character_
  for (i in which(!is.na(incoming$pmid))) {
    incoming$saved_as[i] <- save_to_texts(
      incoming$file[i], incoming$pmid[i], incoming$role[i]
    )
    if (!is.na(incoming$saved_as[i])) archive_original(incoming$file[i])
  }

  remove_empty_folders()
  result <- select(incoming, name, pmid, role, saved_as, identified_by)
  write_import_log(filter(result, !is.na(saved_as)))
  result
}

# Deletes the downloads/<PMID>/ folders emptied by the import.
remove_empty_folders <- function() {
  dir_ls(downloads_dir(), type = "directory") |>
    discard(\(folder) folder == imported_dir()) |>
    keep(\(folder) length(dir_ls(folder, all = TRUE)) == 0) |>
    walk(dir_delete)
}

write_import_log <- function(imported) {
  if (nrow(imported) == 0) {
    return(invisible(NULL))
  }
  entries <- mutate(imported, date = format(Sys.time(), "%Y-%m-%d %H:%M"))
  if (file_exists(import_log_path())) {
    previous <- read_csv(
      import_log_path(),
      col_types = cols(.default = col_character())
    )
    entries <- bind_rows(previous, entries)
  }
  write_csv(entries, import_log_path(), na = "")
}

# Console summary of the import.
report_import <- function(imported) {
  if (nrow(imported) == 0) {
    return(invisible(NULL))
  }
  cli_h2("Files downloaded by hand")

  saved <- filter(imported, !is.na(saved_as), saved_as != "already in pdf/")
  if (nrow(saved) > 0) {
    cli_alert_success("Imported {nrow(saved)} file{?s}:")
    saved |>
      str_glue_data("{name} -> {saved_as} ({identified_by})") |>
      cli_ul()
  }

  duplicates <- filter(imported, saved_as == "already in pdf/")
  if (nrow(duplicates) > 0) {
    cli_alert_info("Already in {.path pdf/}, ignored: {duplicates$name}")
  }

  second_article <- filter(imported, !is.na(pmid), is.na(saved_as))
  if (nrow(second_article) > 0) {
    cli_alert_warning("Not imported, the article PDF is already there:")
    second_article |>
      str_glue_data("{name} ({pmid}): delete pdf/{pmid}.pdf to replace it") |>
      cli_ul()
  }

  unknown <- filter(imported, is.na(pmid))
  if (nrow(unknown) > 0) {
    cli_alert_warning("Could not tell which article these files belong to:")
    cli_ul(unknown$name)
    cli_text(
      "Put each one in a folder named after its PMID, for example ",
      "{.path downloads/38614325/}, then refresh."
    )
  }
  invisible(imported)
}
