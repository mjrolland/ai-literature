# Converting supplements so that step 2 (extraction) can read them.
#
# PDF, XML, CSV, TXT and image files are read as they are. Word (.docx) and
# Excel (.xlsx, .xls) files are converted to Markdown text next to the
# original: <PMID>_supp1.docx -> <PMID>_supp1.docx.md. Images inside a .docx
# are extracted to <PMID>_supp1_figures/ (useful to spot estimates published
# only as figures). Zip archives are unzipped to <PMID>_supp1_1.pdf,
# <PMID>_supp1_2.xlsx... Other office formats (.doc, .ppt...) are converted
# to PDF with LibreOffice when it is installed: <PMID>_supp1.doc.pdf.
# The original file remains the reference: the conversion is only meant for
# reading.

readable_formats <- c(
  "pdf", "xml", "csv", "tsv", "txt", "md", "png", "jpg", "jpeg", "gif"
)
convertible_formats <- c("docx", "xlsx", "xls")
office_formats <- c("doc", "rtf", "odt", "ppt", "pptx", "odp", "ods", "wpd")

# LibreOffice ------------------------------------------------------------------

# Path to the LibreOffice program, or NA if it is not installed.
find_libreoffice <- function() {
  candidates <- c(
    Sys.which("soffice"),
    "C:/Program Files/LibreOffice/program/soffice.exe",
    "C:/Program Files (x86)/LibreOffice/program/soffice.exe",
    "/Applications/LibreOffice.app/Contents/MacOS/soffice"
  )
  candidates[nzchar(candidates) & file_exists(candidates)] |>
    unname() |>
    first(default = NA_character_)
}

# Converts an office file to PDF. A separate LibreOffice profile is used, so
# that the conversion also works while LibreOffice is open.
office_to_pdf <- function(office_path, output_path) {
  libreoffice <- find_libreoffice()
  output_dir <- dir_create(file_temp("office_"))
  on.exit(dir_delete(output_dir))
  profile <- str_c("-env:UserInstallation=file:///", output_dir, "/profile")

  system2(
    libreoffice,
    c(profile, "--headless", "--convert-to", "pdf",
      "--outdir", shQuote(output_dir), shQuote(office_path)),
    stdout = FALSE, stderr = FALSE
  )
  pdf_name <- str_c(path_ext_remove(path_file(office_path)), ".pdf")
  converted <- path(output_dir, pdf_name)
  if (!file_exists(converted)) {
    stop("LibreOffice could not convert the file.")
  }
  file_move(converted, output_path)
}

# Markdown tables -------------------------------------------------------------

# Puts a cell on a single line without breaking the Markdown table.
clean_cell <- function(text) {
  text |>
    coalesce("") |>
    str_replace_all("[\r\n\t]+", " ") |>
    str_replace_all(fixed("|"), "\\\\|") |>
    str_squish()
}

# Turns a list of rows (character vectors) into the lines of a Markdown table.
markdown_table <- function(rows) {
  rows <- keep(rows, \(row) any(!is.na(row) & row != ""))
  if (length(rows) == 0) {
    return(character())
  }

  n_columns <- max(lengths(rows))
  lines <- map_chr(rows, \(row) {
    cells <- c(clean_cell(row), rep("", n_columns - length(row)))
    str_c("| ", str_flatten(cells, " | "), " |")
  })
  separator <- str_c("|", strrep(" --- |", n_columns))
  c(lines[1], separator, lines[-1])
}

# Word (.docx) ----------------------------------------------------------------
# A .docx file is a zip archive; the text is in word/document.xml.

# XPath queries. Word stores some text boxes twice (a modern version and an
# "mc:Fallback" version): the fallback copy is skipped.
not_in_fallback <- "not(ancestor::*[local-name()='Fallback'])"
run_query <- paste0(".//w:r[", not_in_fallback, "]")
run_piece_query <- paste0(
  "./w:t | ./w:tab | ./w:br | ./w:noBreakHyphen | .//a:blip[",
  not_in_fallback, "]"
)
superscript_query <- "./w:rPr/w:vertAlign[@w:val='superscript']"

word_namespaces <- function(document) {
  defaults <- c(
    w = "http://schemas.openxmlformats.org/wordprocessingml/2006/main",
    a = "http://schemas.openxmlformats.org/drawingml/2006/main",
    r = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
  )
  namespaces <- xml2::xml_ns(document)
  c(namespaces, defaults[setdiff(names(defaults), names(namespaces))])
}

# Image identifiers used in the document text, and the files they point to.
read_image_relationships <- function(unzipped_dir) {
  relationships_path <- path(unzipped_dir, "word", "_rels", "document.xml.rels")
  if (!file_exists(relationships_path)) {
    return(character())
  }
  relationships <- xml2::read_xml(relationships_path) |>
    xml2::xml_ns_strip() |>
    xml2::xml_find_all("//Relationship")
  set_names(
    xml2::xml_attr(relationships, "Target"),
    xml2::xml_attr(relationships, "Id")
  )
}

docx_to_markdown <- function(docx_path, output_path) {
  unzipped_dir <- file_temp("docx_")
  utils::unzip(docx_path, exdir = unzipped_dir)
  on.exit(dir_delete(unzipped_dir))

  document <- xml2::read_xml(path(unzipped_dir, "word", "document.xml"))
  ns <- word_namespaces(document)
  image_files <- read_image_relationships(unzipped_dir)
  figures_dir <- str_replace(output_path, "\\.docx\\.md$", "_figures")

  # Copies an embedded image to the figures folder; returns a text marker.
  extract_image <- function(image_node) {
    target <- image_files[xml2::xml_attr(image_node, "r:embed", ns)]
    if (is.na(target)) {
      return("")
    }
    image_path <- path(unzipped_dir, "word", target)
    if (!file_exists(image_path)) {
      return("")
    }
    image_name <- path_file(image_path)
    dir_create(figures_dir)
    file_copy(image_path, path(figures_dir, image_name), overwrite = TRUE)
    str_c(" [Image: ", path_file(figures_dir), "/", image_name, "] ")
  }

  piece_text <- function(piece) {
    switch(xml2::xml_name(piece),
      t = xml2::xml_text(piece),
      tab = " ",
      br = " ",
      noBreakHyphen = "-",
      blip = extract_image(piece),
      ""
    )
  }

  # Text of a run (a piece of text with the same formatting)
  run_text <- function(run) {
    text <- run |>
      xml2::xml_find_all(run_piece_query, ns) |>
      map_chr(piece_text) |>
      str_flatten()
    superscript <- xml2::xml_find_first(run, superscript_query, ns)
    is_superscript <- !inherits(superscript, "xml_missing")
    if (is_superscript && text != "") str_c("^", text) else text
  }

  paragraph_text <- function(paragraph) {
    paragraph |>
      xml2::xml_find_all(run_query, ns) |>
      map_chr(run_text) |>
      str_flatten()
  }

  cell_text <- function(cell) {
    text <- cell |>
      xml2::xml_find_all(".//w:p", ns) |>
      map_chr(paragraph_text) |>
      str_flatten(" ")
    # A cell merged across several columns is followed by empty cells
    span <- cell |>
      xml2::xml_find_first("./w:tcPr/w:gridSpan", ns) |>
      xml2::xml_attr("w:val", ns) |>
      as.integer() |>
      coalesce(1L)
    c(text, rep("", span - 1))
  }

  table_lines <- function(table) {
    rows <- table |>
      xml2::xml_find_all("./w:tr", ns) |>
      map(\(row) {
        row |>
          xml2::xml_find_all("./w:tc", ns) |>
          map(cell_text) |>
          list_c()
      })
    c("", markdown_table(rows), "")
  }

  element_lines <- function(element) {
    switch(xml2::xml_name(element),
      p = paragraph_text(element),
      tbl = table_lines(element),
      sdt = map_chr(xml2::xml_find_all(element, ".//w:p", ns), paragraph_text),
      character()
    )
  }

  lines <- document |>
    xml2::xml_find_first("//w:body", ns) |>
    xml2::xml_children() |>
    map(element_lines) |>
    list_c()
  # Drop repeated empty lines
  lines <- lines[!(lines == "" & lag(lines, default = "start") == "")]

  header <- str_c(
    "<!-- Automatic text conversion of ", path_file(docx_path), ". ",
    "If in doubt about a value, check the original file. ",
    "A '^' marks superscript text (footnote marker). ",
    "Images are extracted to ", path_file(figures_dir), "/ ",
    "(TIFF and EMF images may need dedicated software to open). -->"
  )
  write_lines(c(header, "", lines), output_path)
}

# Excel (.xlsx, .xls) ---------------------------------------------------------

# Excel column names: A, B, ..., Z, AA, AB...
excel_column_names <- function(n) {
  c(LETTERS, as.vector(outer(LETTERS, LETTERS, str_c)))[seq_len(n)]
}

sheet_to_markdown <- function(excel_path, sheet) {
  cells <- readxl::read_excel(
    excel_path,
    sheet = sheet,
    col_names = FALSE,
    col_types = "text",
    .name_repair = "minimal"
  )
  if (nrow(cells) == 0) {
    return("(empty sheet)")
  }

  is_used_column <- map_lgl(cells, \(column) any(!is.na(column)))
  header <- excel_column_names(ncol(cells))[is_used_column]
  rows <- cells[is_used_column] |>
    as.matrix() |>
    asplit(1) |>
    map(as.character)
  markdown_table(c(list(header), rows))
}

excel_to_markdown <- function(excel_path, output_path) {
  header <- str_c(
    "<!-- Automatic text conversion of ", path_file(excel_path), ", ",
    "one table per sheet. Columns are named A, B, C... as in Excel; ",
    "numbers are the values stored in the cells (no display rounding). -->"
  )
  sheet_lines <- function(sheet) {
    c(str_c("## Sheet: ", sheet), "", sheet_to_markdown(excel_path, sheet), "")
  }
  body <- readxl::excel_sheets(excel_path) |>
    map(sheet_lines) |>
    list_c()
  write_lines(c(header, "", body), output_path)
}

# Zip archives ----------------------------------------------------------------

unzip_supplement <- function(zip_path) {
  unzipped_dir <- file_temp("zip_")
  on.exit(if (dir_exists(unzipped_dir)) dir_delete(unzipped_dir))

  unzipped_files <- tryCatch(
    utils::unzip(zip_path, exdir = unzipped_dir),
    error = \(e) character()
  )
  unzipped_files <- unzipped_files |>
    str_subset("__MACOSX|/\\.", negate = TRUE) |>
    keep(\(file) file_size(file) > 0)

  base_name <- path_ext_remove(zip_path)
  walk2(unzipped_files, seq_along(unzipped_files), \(file, i) {
    new_name <- str_c(base_name, "_", i, ".", file_extension(file))
    file_copy(file, new_name, overwrite = TRUE)
  })
}

# All supplements -------------------------------------------------------------

supplement_paths <- function() {
  dir_ls(texts_dir(), regexp = "/[0-9]+_supp[0-9]+(_[0-9]+)?\\.[A-Za-z0-9]+$")
}

is_newer <- function(file, than) {
  file_info(file)$modification_time >= file_info(than)$modification_time
}

# Converts one supplement if needed; returns its status: "readable",
# "converted", "unzipped", "unreadable" or "failed".
convert_supplement <- function(supplement_path) {
  extension <- file_extension(supplement_path)
  if (extension %in% readable_formats) {
    return("readable")
  }
  if (extension == "zip") {
    return("unzipped")
  }

  # Which conversion, and to which file
  if (extension %in% convertible_formats) {
    output_path <- str_c(supplement_path, ".md")
    convert <- if (extension == "docx") docx_to_markdown else excel_to_markdown
  } else if (extension %in% office_formats && !is.na(find_libreoffice())) {
    output_path <- str_c(supplement_path, ".pdf")
    convert <- office_to_pdf
  } else {
    return("unreadable")
  }

  if (file_exists(output_path) && is_newer(output_path, supplement_path)) {
    return("converted")
  }
  tryCatch(
    {
      convert(supplement_path, output_path)
      "converted"
    },
    error = \(e) {
      file_name <- path_file(supplement_path)
      cli_alert_danger("Could not convert {.file {file_name}}:")
      cli_text(conditionMessage(e))
      "failed"
    }
  )
}

# Unzips the archives, then converts every supplement in pdf/.
# Returns a tibble: file, status.
prepare_supplements <- function() {
  zip_paths <- keep(supplement_paths(), \(file) file_extension(file) == "zip")
  for (zip_path in zip_paths) {
    prefix <- str_c(path_file(path_ext_remove(zip_path)), "_")
    other_files <- path_file(supplement_paths())
    if (!any(str_starts(other_files, fixed(prefix)))) {
      unzip_supplement(zip_path)
    }
  }

  paths <- supplement_paths()
  tibble(
    file = as.character(path_file(paths)),
    status = unname(map_chr(paths, convert_supplement))
  )
}
