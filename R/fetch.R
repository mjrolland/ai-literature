# Step 1: fetching open-access full texts and supplements.
#
# Sources, in order:
#   1. PubMed Central identifier (PMCID): from the article list, otherwise
#      from the PMC identifier converter (or Europe PMC as a fallback);
#   2. full-text XML (JATS): Europe PMC API, then NCBI E-utilities, then the
#      PMC open data set on AWS (pmc-oa-opendata);
#   3. supplements listed in the XML: Europe PMC API, then PMC on AWS;
#   4. otherwise, an open-access PDF found by Unpaywall from the DOI
#      (published or accepted version only, never a preprint).
# Whatever could not be fetched goes to to_fetch.xlsx, to be downloaded by
# hand through institutional access. Publisher protections are never bypassed:
# a page that does not return the file directly is simply reported.

europepmc_api <- "https://www.ebi.ac.uk/europepmc/webservices/rest"
ncbi_idconv_api <- "https://pmc.ncbi.nlm.nih.gov/tools/idconv/api/v1/articles/"
ncbi_efetch_api <- "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/efetch.fcgi"
pmc_s3_url <- "https://pmc-oa-opendata.s3.amazonaws.com"
unpaywall_api <- "https://api.unpaywall.org/v2/"

# Fetch log -------------------------------------------------------------------
# pdf/fetch_log.csv records, for each article, what was fetched and where from.

fetch_log_path <- function() path(texts_dir(), "fetch_log.csv")

fetch_log_columns <- c(
  "pmid", "pmcid", "text_source", "n_supplements_expected",
  "supplement_original_names", "supplement_source", "open_access_link",
  "note", "date", "supplements_ok"
)

read_fetch_log <- function() {
  fetch_log <- tibble(pmid = character())
  if (file_exists(fetch_log_path())) {
    fetch_log <- read_csv(
      fetch_log_path(),
      col_types = cols(.default = col_character())
    )
  }
  fetch_log[setdiff(fetch_log_columns, names(fetch_log))] <- NA_character_
  select(fetch_log, all_of(fetch_log_columns))
}

write_fetch_log <- function(fetch_log) {
  write_csv(fetch_log, fetch_log_path(), na = "")
}

# Files in pdf/ ---------------------------------------------------------------
# Naming: <PMID>.xml or <PMID>.pdf for the article, <PMID>_supp1.<ext>,
# <PMID>_supp2.<ext>... for the supplements.

file_extension <- function(file) {
  str_to_lower(path_ext(file))
}

# The article's full-text file name, or NA if there is none yet.
main_text_file <- function(pmid) {
  candidates <- path(texts_dir(), str_c(pmid, c(".xml", ".pdf")))
  candidates[file_exists(candidates)] |>
    path_file() |>
    as.character() |>
    first(default = NA_character_)
}

# The article's supplement file names. Converted copies such as
# <PMID>_supp2.xlsx.md are not counted.
supplement_files <- function(pmid) {
  pattern <- str_c("/", pmid, "_supp[0-9]+(_[0-9]+)?\\.[A-Za-z0-9]+$")
  dir_ls(texts_dir(), regexp = pattern) |>
    path_file() |>
    as.character()
}

# The supplement number in a file name: 2 for "38614325_supp2.xlsx".
supplement_number <- function(files) {
  as.integer(str_match(files, "_supp([0-9]+)")[, 2])
}

save_supplement <- function(pmid, number, source_path) {
  file_name <- str_c(pmid, "_supp", number, ".", file_extension(source_path))
  file_copy(source_path, path(texts_dir(), file_name), overwrite = TRUE)
}

# PubMed Central identifiers --------------------------------------------------

# Fills in the missing PMCIDs: one request to the PMC identifier converter for
# the whole list, or Europe PMC article by article if it does not answer.
add_missing_pmcids <- function(articles) {
  pmids_without_pmcid <- articles |>
    filter(is.na(pmcid)) |>
    pull(pmid)
  if (length(pmids_without_pmcid) == 0) {
    return(articles)
  }

  found_pmcids <- lookup_pmcids_ncbi(pmids_without_pmcid) %||%
    lookup_pmcids_europepmc(pmids_without_pmcid)

  mutate(articles, pmcid = coalesce(pmcid, unname(found_pmcids[pmid])))
}

# Returns a vector of PMCIDs named by PMID, or NULL if the service fails.
lookup_pmcids_ncbi <- function(pmids) {
  response <- build_request(ncbi_idconv_api) |>
    httr2::req_url_query(
      ids = str_flatten(pmids, ","),
      format = "json",
      tool = "ai-literature"
    ) |>
    perform_safely()
  if (is.null(response)) {
    return(NULL)
  }

  records <- httr2::resp_body_json(response)$records |>
    keep(\(record) !is.null(record$pmcid))
  set_names(
    map_chr(records, "pmcid"),
    map_chr(records, \(record) as.character(record$pmid))
  )
}

lookup_pmcids_europepmc <- function(pmids) {
  pmcids <- map_chr(pmids, \(pmid) {
    response <- build_request(str_c(europepmc_api, "/search"), timeout = 30) |>
      httr2::req_url_query(
        query = str_c("EXT_ID:", pmid, " AND SRC:MED"),
        format = "json",
        resultType = "lite"
      ) |>
      perform_safely()
    if (is.null(response)) {
      return(NA_character_)
    }
    httr2::resp_body_json(response)$resultList$result |>
      pluck(1, "pmcid", .default = NA_character_)
  })
  set_names(pmcids, pmids)
}

# Full-text XML ---------------------------------------------------------------

# An XML file is only useful if it holds the article body: some publishers
# only allow the abstract to be distributed.
has_full_body <- function(raw_xml) {
  document <- tryCatch(xml2::read_xml(raw_xml), error = \(e) NULL)
  if (is.null(document)) {
    return(FALSE)
  }
  body <- xml2::xml_find_first(document, "//body")
  !inherits(body, "xml_missing") && nchar(xml2::xml_text(body)) > 2000
}

# Files of an article in the PMC open data set on AWS (latest version only:
# PMC123.1/, PMC123.2/...).
list_pmc_s3_files <- function(pmcid) {
  response <- build_request(pmc_s3_url) |>
    httr2::req_url_query(`list-type` = 2, prefix = str_c(pmcid, ".")) |>
    perform_safely()
  if (is.null(response)) {
    return(character())
  }

  keys <- httr2::resp_body_string(response) |>
    xml2::read_xml() |>
    xml2::xml_ns_strip() |>
    xml2::xml_find_all("//Contents/Key") |>
    xml2::xml_text()
  if (length(keys) == 0) {
    return(keys)
  }
  versions <- as.integer(str_match(keys, "^PMC[0-9]+\\.([0-9]+)/")[, 2])
  keys[versions == max(versions)]
}

# One function per XML source: each returns the raw XML, or NULL.
xml_from_europepmc <- function(pmcid) {
  download_raw(str_c(europepmc_api, "/", pmcid, "/fullTextXML"), timeout = 45)
}

xml_from_ncbi <- function(pmcid) {
  pmc_number <- str_remove(pmcid, "^PMC")
  query <- str_c("?db=pmc&tool=ai-literature&id=", pmc_number)
  download_raw(str_c(ncbi_efetch_api, query))
}

xml_from_pmc_s3 <- function(pmcid) {
  xml_key <- str_subset(list_pmc_s3_files(pmcid), "\\.xml$")
  if (length(xml_key) == 0) {
    return(NULL)
  }
  download_raw(str_c(pmc_s3_url, "/", xml_key[1]))
}

# Downloads the full-text XML; returns the name of the source used, or NA.
download_xml <- function(pmcid, destination) {
  sources <- list(
    "Europe PMC" = xml_from_europepmc,
    "NCBI PMC" = xml_from_ncbi,
    "PMC (AWS)" = xml_from_pmc_s3
  )
  for (source_name in names(sources)) {
    raw_xml <- sources[[source_name]](pmcid)
    if (!is.null(raw_xml) && has_full_body(raw_xml)) {
      writeBin(raw_xml, destination)
      return(source_name)
    }
  }
  NA_character_
}

# Supplements -----------------------------------------------------------------

# Supplements listed in the XML: number, original file name, caption.
list_xml_supplements <- function(xml_path) {
  nodes <- xml2::read_xml(xml_path) |>
    xml2::xml_find_all("//*[local-name()='supplementary-material']")

  tibble(
    original_name = map_chr(nodes, supplement_file_name),
    caption = map_chr(nodes, supplement_caption)
  ) |>
    filter(!is.na(original_name)) |>
    distinct(original_name, .keep_all = TRUE) |>
    mutate(number = row_number(), .before = 1)
}

# The file name is in an "xlink:href" attribute, either on the
# <supplementary-material> element itself or on a <media> element inside it.
supplement_file_name <- function(node) {
  media_nodes <- xml2::xml_find_all(
    node,
    ".//*[local-name()='media' or local-name()='inline-supplementary-material']"
  )
  c(list(node), as.list(media_nodes)) |>
    map_chr(href_attribute) |>
    discard(is.na) |>
    first(default = NA_character_)
}

href_attribute <- function(element) {
  attrs <- xml2::xml_attrs(element)
  attrs[str_detect(names(attrs), "href$")] |>
    unname() |>
    first(default = NA_character_)
}

supplement_caption <- function(node) {
  node |>
    xml2::xml_find_first(
      ".//*[local-name()='caption' or local-name()='label']"
    ) |>
    xml2::xml_text() |>
    str_squish() |>
    coalesce("")
}

# The supplements of the list that are not in pdf/ yet.
missing_supplements <- function(pmid, supplements) {
  filter(supplements, !number %in% supplement_number(supplement_files(pmid)))
}

# The first path whose file name matches `file_name`, or NA.
find_file <- function(paths, file_name) {
  paths[path_file(paths) == path_file(file_name)] |>
    first(default = NA_character_)
}

is_zip <- function(raw_file) {
  !is.null(raw_file) &&
    length(raw_file) > 4 &&
    identical(raw_file[1:2], charToRaw("PK"))
}

# Downloads Europe PMC's zip archive of supplements and returns the paths of
# the unzipped files (none if the archive is not available).
download_europepmc_archive <- function(pmcid) {
  url <- str_c(europepmc_api, "/", pmcid, "/supplementaryFiles")
  raw_zip <- download_raw(url, timeout = 180)
  if (!is_zip(raw_zip)) {
    return(character())
  }

  temp_dir <- dir_create(file_temp("supplements_"))
  zip_path <- path(temp_dir, "supplements.zip")
  writeBin(raw_zip, zip_path)
  tryCatch(
    utils::unzip(zip_path, exdir = temp_dir),
    error = \(e) character()
  )
}

# Downloads the supplements listed in the XML that are not in pdf/ yet.
# Returns the sources used.
download_supplements <- function(pmid, pmcid, supplements) {
  sources_used <- character()

  # 1. Europe PMC: a single zip archive with all the supplements
  to_download <- missing_supplements(pmid, supplements)
  if (nrow(to_download) > 0) {
    archive_files <- download_europepmc_archive(pmcid)
    for (i in seq_len(nrow(to_download))) {
      source_path <- find_file(archive_files, to_download$original_name[i])
      if (!is.na(source_path)) {
        save_supplement(pmid, to_download$number[i], source_path)
        sources_used <- union(sources_used, "Europe PMC")
      }
    }
  }

  # 2. PMC open data on AWS: one file at a time
  to_download <- missing_supplements(pmid, supplements)
  if (nrow(to_download) > 0) {
    s3_keys <- list_pmc_s3_files(pmcid)
    for (i in seq_len(nrow(to_download))) {
      s3_key <- find_file(s3_keys, to_download$original_name[i])
      if (is.na(s3_key)) next

      raw_file <- download_raw(str_c(pmc_s3_url, "/", s3_key), timeout = 300)
      if (is.null(raw_file)) next

      temp_path <- path(tempdir(), path_file(s3_key))
      writeBin(raw_file, temp_path)
      save_supplement(pmid, to_download$number[i], temp_path)
      file_delete(temp_path)
      sources_used <- union(sources_used, "PMC (AWS)")
    }
  }

  sources_used
}

# Unpaywall -------------------------------------------------------------------

is_pdf <- function(raw_file) {
  !is.null(raw_file) &&
    length(raw_file) > 1000 &&
    identical(raw_file[1:4], charToRaw("%PDF"))
}

# Published or accepted versions only: a preprint may report other numbers.
is_final_version <- function(location) {
  isTRUE(location$version %in% c("publishedVersion", "acceptedVersion"))
}

# Looks for an open-access PDF of a DOI and saves it to `destination`.
# Returns a list: source (NA if no PDF was saved), link (open-access page)
# and note (why nothing was saved).
download_from_unpaywall <- function(doi, email, destination) {
  result <- list(source = NA_character_, link = NA_character_, note = NA)
  if (!nzchar(email) || !is_valid_doi(doi)) {
    return(result)
  }

  response <- build_request(str_c(unpaywall_api, doi), timeout = 30) |>
    httr2::req_url_query(email = email) |>
    perform_safely()
  if (is.null(response)) {
    result$note <- "no answer from the service"
    return(result)
  }

  record <- httr2::resp_body_json(response)
  if (!isTRUE(record$is_oa) || length(record$oa_locations) == 0) {
    result$note <- "no open-access version known"
    return(result)
  }

  locations <- keep(record$oa_locations, is_final_version)
  if (length(locations) == 0) {
    result$link <- record$oa_locations[[1]]$url %||% NA_character_
    result$note <- "only a preprint is open access"
    return(result)
  }
  result$link <- locations[[1]]$url_for_landing_page %||%
    locations[[1]]$url %||%
    NA_character_

  for (location in locations) {
    if (is.null(location$url_for_pdf)) next
    raw_pdf <- download_raw(location$url_for_pdf, timeout = 120)
    if (is_pdf(raw_pdf)) {
      writeBin(raw_pdf, destination)
      host <- location$host_type %||% "?"
      result$source <- str_c("Unpaywall (", host, ", ", location$version, ")")
      return(result)
    }
  }

  result$note <- "free on the website, but no automatic download"
  result
}

# Main loop -------------------------------------------------------------------

fetch_texts <- function(articles, email) {
  dir_create(texts_dir())
  fetch_log <- read_fetch_log()

  cli_progress_step("Looking up PubMed Central identifiers (PMCID)")
  articles <- add_missing_pmcids(articles)
  cli_progress_done()

  for (i in seq_len(nrow(articles))) {
    article <- articles[i, ]
    previous_entry <- filter(fetch_log, pmid == article$pmid)
    new_entry <- fetch_article(article, email, previous_entry)
    fetch_log <- fetch_log |>
      filter(pmid != article$pmid) |>
      bind_rows(new_entry)
  }

  write_fetch_log(fetch_log)
  invisible(articles)
}

# Fetches the full text and supplements of one article; returns its fetch log
# entry (a one-row tibble).
fetch_article <- function(article, email, previous_entry) {
  pmid <- article$pmid
  cli_h3("{pmid} - {article$first_author} ({article$year})")

  # Start from the previous log entry, so that earlier information is kept
  entry <- list(pmid = pmid)
  if (nrow(previous_entry) == 1) {
    entry <- as.list(previous_entry)
  }
  entry$pmcid <- article$pmcid
  entry$date <- format(Sys.time(), "%Y-%m-%d %H:%M")

  entry <- fetch_main_text(article, email, entry)
  entry <- fetch_listed_supplements(article, entry)

  entry |>
    map(as.character) |>
    as_tibble()
}

# Full text: XML from PubMed Central, otherwise PDF from Unpaywall.
fetch_main_text <- function(article, email, entry) {
  pmid <- article$pmid
  if (!is.na(main_text_file(pmid))) {
    cli_alert_success("Full text already there: {.file {main_text_file(pmid)}}")
    return(entry)
  }

  if (!is.na(article$pmcid)) {
    xml_path <- path(texts_dir(), str_c(pmid, ".xml"))
    xml_source <- download_xml(article$pmcid, xml_path)
    if (!is.na(xml_source)) {
      entry$text_source <- str_c(xml_source, " (XML)")
      cli_alert_success("Full-text XML downloaded ({xml_source})")
      return(entry)
    }
  }

  pdf_path <- path(texts_dir(), str_c(pmid, ".pdf"))
  unpaywall <- download_from_unpaywall(article$doi, email, pdf_path)
  entry$open_access_link <- unpaywall$link
  entry$note <- unpaywall$note
  if (!is.na(unpaywall$source)) {
    entry$text_source <- unpaywall$source
    cli_alert_success("PDF downloaded via {unpaywall$source}")
  } else if (!is.na(unpaywall$note)) {
    cli_alert_danger("Full text not found (Unpaywall: {unpaywall$note})")
  } else {
    cli_alert_danger("Full text not found")
  }
  entry
}

# Supplements listed in the article's XML (unknown for a PDF).
fetch_listed_supplements <- function(article, entry) {
  pmid <- article$pmid
  xml_path <- path(texts_dir(), str_c(pmid, ".xml"))
  if (!file_exists(xml_path)) {
    if (!is.na(main_text_file(pmid))) {
      cli_alert_info("Supplements: to check on the publisher's website")
    }
    return(entry)
  }

  supplements <- list_xml_supplements(xml_path)
  entry$n_supplements_expected <- nrow(supplements)
  entry$supplement_original_names <- supplements$original_name |>
    str_flatten(" ; ")
  if (nrow(supplements) == 0) {
    cli_alert_info("No supplement listed in the article")
    return(entry)
  }

  sources_used <- download_supplements(pmid, article$pmcid, supplements)
  if (length(sources_used) > 0) {
    entry$supplement_source <- str_flatten(sources_used, " + ")
  }

  n_expected <- nrow(supplements)
  n_present <- n_expected - nrow(missing_supplements(pmid, supplements))
  if (n_present == n_expected) {
    cli_alert_success("Supplements: {n_present}/{n_expected}")
  } else {
    cli_alert_warning("Supplements {n_present}/{n_expected}: see to_fetch.xlsx")
  }
  entry
}
