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
   - It writes **`to_fetch.xlsx`** (at the project root): what it could not download, with links.
2. Open `to_fetch.xlsx` and download what the `what_is_missing` column lists (the article PDF and/or its supplements: *Supplementary data*, *Appendix A*…), logged in through your institution's access.
   - **Do not rename anything**: drop the files as they are in the **`downloads/`** folder (or directly in `pdf/`).
3. Run **`02_refresh_texts.R`**. It recognises each file, puts it in `pdf/` under its standard name, converts what needs converting, and updates `to_fetch.xlsx` with what is still missing.
4. Repeat steps 2 and 3 as often as you like, until `to_fetch.xlsx` disappears (nothing left to fetch), or move on to the extraction knowing what is missing.

### What the refresh does for you

- **Recognising files.** It finds the article from the file name (PMID, DOI code) or from the DOI or title on the first pages. Supplements without a title go with the article file that has the same name stem (`...-mmc1.docx` goes with `...-main.pdf`).
- **Unrecognised files.** They stay in `downloads/` and are listed in `to_fetch.xlsx`. Put such a file in a folder named after the PMID (`downloads/38614325/`) and refresh.
- **Originals.** Once imported, they are moved to `downloads/imported/`.
- **Conversions.** Word and Excel supplements are converted to text (`<PMID>_supp1.docx.md`). Old formats (`.doc`, `.ppt`…) are converted to PDF if LibreOffice is installed.
- **Missing supplements.** It knows they are missing when the article lists supplementary material but none is there.

In `pdf/`, files are named `<PMID>.pdf` (or `.xml`) for the article and `<PMID>_supp1.docx`, `<PMID>_supp2.pdf`… for the supplements. `pdf/import_log.csv` records which original file became which.

## Step 2: extraction

1. **Set the review protocol.** Run `03_set_protocol.R` and answer the questions in the console: exposure family, main outcome, and which outcomes to extract. The answers are saved in `protocol.yml`, and a dated copy goes to `outputs/`. Run it again to change an answer.
2. **Extract with Claude Code.** In the terminal of RStudio or Positron, in the project folder, type `claude` and, once it has started, type:

   ```
   /extract
   ```

   Claude reads `protocol.yml` and `ai_instructions/instructions.md`, then processes every article in `pdf/` that has no extraction yet. It writes one file per article, `ai_results/<PMID>.json`, and checks each one against `ai_instructions/schema.json`. To process only some articles, type `/extract 42019669 38614325`.
3. **Check by hand** what Claude lists as "to check first" at the end.

To re-extract an article, delete its file in `ai_results/` and run `/extract` again.

## Step 3: the tables

Run `04_build_tables.R`. It reads every extraction and writes
`outputs/review_tables_<date>.xlsx` with these sheets:

| Sheet | Contents |
|---|---|
| `alerts` | What to check before using the tables (also shown in the console) |
| `summary` | One row per article, grouped by theme |
| `estimates` | One row per estimate, long format, ready for R |
| `exposure_distributions` | Exposure levels, to convert estimates to a common scale |
| `authors_to_contact` | Estimates only shown in figures |
| `articles` | The article list and whether each article was extracted |

**Read the alerts in the console.** In red: problems found by the automatic checks (missing extraction, DOI not matching the list, estimate outside its confidence interval…). In yellow: what the AI flagged while extracting (outcome not quite the one of the protocol, author manuscript only, inconsistencies in the article…).

## What not to do

- Do not try to get around publishers' protections: download by hand through your institution's access.
- Never put `ANTHROPIC_API_KEY` in your `.bashrc`, `.zshrc` or environment variables: Claude Code would then bill the API instead of using the subscription.
- Do not version the `pdf/` folder (the texts are copyrighted); `.gitignore` already takes care of it.

## Project layout

| Folder or file | Contents |
|---|---|
| `data/` | Article lists (inputs) |
| `downloads/` | Files downloaded by hand, as they are (not versioned) |
| `pdf/` | Full texts and supplements, standard names (not versioned) |
| `ai_instructions/` | Instructions and schema for the AI model (step 2) |
| `protocol.yml` | Scope choices of the review (written by `03_set_protocol.R`) |
| `ai_results/` | One JSON file per extracted article (step 2) |
| `outputs/` | Excel files, reports (not versioned) |
| `R/` | Functions used by the scripts (`setup.R` loads everything) |
| `tools/` | One-off scripts (for example, converting the old list format) |
| `config.yml` | Project settings (which article list to use) |
