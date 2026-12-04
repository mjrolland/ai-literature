# ai-literature: AI-assisted data extraction for literature reviews

Starting from a list of articles exported from PubMed, this project fetches the full texts, extracts their content with an AI model, and produces an Excel file ready for a meta-analysis in R.

You work by running numbered scripts, in order. Each script says in the console what it did and what to do next.

> **Current status**: step 1 (fetching the texts) is ready. Extraction (step 2) and building the Excel file (step 3) are under construction.

## Before you start (once)

1. Install [R](https://cran.r-project.org/), then [RStudio](https://posit.co/download/rstudio-desktop/) or [Positron](https://positron.posit.co/).
2. Open the project:
   - RStudio: double-click `ai-literature.Rproj`;
   - Positron: *File > Open Folder…* and choose the `ai-literature` folder.
3. Open `00_install_packages.R` and run it (**Source** button in RStudio, **Run** in Positron).

## Preparing the article list

The list is an Excel file in `data/`:

- the PubMed export as it is (columns PMID, Title, Authors, First Author, Publication Year, PMCID, DOI…), **on a single sheet**;
- with two columns added by hand:
  - `included`: `yes` or `no`;
  - `theme` (optional): groups the articles into sections in the summary table.

Then write the file name in `config.yml`, on the `article_list:` line.

## Step 1: fetching the texts

1. Run **`01_fetch_texts.R`**.
   - The first time, it asks for your e-mail address: Unpaywall, the service that finds open-access PDFs, requires one. It is saved in `config_local.yml`, which stays on your computer. Leave it empty to skip Unpaywall.
   - The script downloads everything that is open access (full texts and supplements) to the `pdf/` folder.
   - It writes **`to_fetch.xlsx`** (at the project root): the list of what it could not download.
2. Open `to_fetch.xlsx`. For each row:
   - click the DOI link while logged in through your institution's access (or the PMC link when there is one);
   - download what the `what_is_missing` column lists: the article as a PDF and/or its supplements (*Supplementary material*, *Appendix A*…);
   - **rename** each file as shown in `files_to_add` and put it in the `pdf/` folder;
   - once all the article's supplements are in `pdf/`, or if it has none, write `yes` in the `supplements_ok` column.
3. Save and **close** `to_fetch.xlsx`, then run **`02_check_texts.R`**. It tells you what is still missing. Repeat until every article is ready.

### File names in `pdf/`

| File | Name |
|---|---|
| Article | `<PMID>.pdf` (for example `38614325.pdf`) |
| Supplements | `<PMID>_supp1.pdf`, `<PMID>_supp2.xlsx`, `<PMID>_supp3.docx`…, numbered in the order of the publisher's website |

Keep the original file extension. Word and Excel supplements are automatically converted to text (`<PMID>_supp2.xlsx.md`) for the extraction. Old formats (`.doc`, `.ppt`) cannot be read: save them as PDF.

## Next steps

- **Step 2: extraction** by the AI model (coming soon).
- **Step 3: assembly** of the Excel file and quality checks (coming soon).

## What not to do

- Do not try to get around publishers' protections: download by hand through your institution's access.
- Never put `ANTHROPIC_API_KEY` in your `.bashrc`, `.zshrc` or environment variables: Claude Code would then bill the API instead of using the subscription.
- Do not version the `pdf/` folder (the texts are copyrighted); `.gitignore` already takes care of it.

## Project layout

| Folder or file | Contents |
|---|---|
| `data/` | Article lists (inputs) |
| `pdf/` | Full texts and supplements (not versioned) |
| `extraction/` | Instructions and schema for the AI model (step 2, coming soon) |
| `extractions/` | One JSON file per extracted article (step 2) |
| `outputs/` | Excel files, reports (not versioned) |
| `R/` | Functions used by the scripts (`setup.R` loads everything) |
| `tools/` | One-off scripts (for example, converting the old list format) |
| `config.yml` | Project settings (which article list to use) |
