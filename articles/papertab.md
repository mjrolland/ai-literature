# Tutorial: a review from start to finish

This tutorial takes you through a review, from the list of articles to
the Excel file of results. You do not need to know how to program: you
will run scripts and read what they say in the console.

## 0. Install (once)

1.  Install [R](https://cran.r-project.org/) and
    [RStudio](https://posit.co/download/rstudio-desktop/) (or Positron).
2.  Install [Claude Code](https://claude.com/claude-code), the AI tool
    that reads the articles. You need a Claude subscription.
3.  Optional: install [LibreOffice](https://www.libreoffice.org/), to
    read supplements in old formats (`.doc`, `.ppt`).
4.  In the R console, install papertab:

``` r

install.packages("pak")
pak::pak("mjrolland/papertab")
```

Never put `ANTHROPIC_API_KEY` in your environment variables
(`.Renviron`, `.bashrc`…): Claude Code would then bill the API instead
of using your subscription.

## 1. Prepare the article list

Search PubMed and export the results (*Save* \> *CSV*), then open the
file in Excel and save it as `.xlsx`, keeping a single sheet. Add two
columns:

- `included`: `yes` for the articles to extract, `no` for the others;
- `theme` (optional): a section name, such as `ADHD` or `Cognition`, to
  group the articles in the summary table.

Keep the PubMed columns as they are (`PMID`, `Title`, `First Author`,
`Publication Year`, `PMCID`, `DOI`…).

## 2. Create the review project

In the R console:

``` r

papertab::create_review(
  "C:/Users/me/Documents/phthalates_iq",
  article_list = "C:/Users/me/Downloads/pubmed_phthalates.xlsx"
)
```

This creates a folder with the numbered scripts and the folders the
review needs. **Open the `.Rproj` file** it contains (double-click it,
or *File* \> *Open Project*): from now on, you work in this project.

| Folder or file | Contents |
|----|----|
| `data/` | Your article list |
| `downloads/` | Files you download by hand, as they are |
| `pdf/` | Full texts and supplements, renamed by papertab (never share it: copyrighted) |
| `ai_instructions/` | Instructions and schema read by the AI |
| `ai_results/` | One file per extracted article |
| `outputs/` | Excel files |

## 3. Fetch the full texts

Open `01_fetch_texts.R` and click *Source* (RStudio) or *Run*
(Positron). The first time, the script asks for your e-mail address: the
Unpaywall service requires it. It is saved on your computer only.

The script looks for every included article in open access and saves the
texts and supplements in `pdf/`. At the end, it lists in `to_fetch.xlsx`
what it could not get, with links.

## 4. Download what is missing

For each line of `to_fetch.xlsx`, open the link (through your
institution’s access) and download the article and its supplements. **Do
not rename anything**: drop the files as they are in `downloads/`. Then
run `02_refresh_texts.R`.

papertab recognises each file (from its name, its DOI or its title),
decides whether it is the article or a supplement, copies it to `pdf/`
under a standard name and converts Word and Excel supplements so that
the AI can read them. `to_fetch.xlsx` is updated.

Repeat as often as needed. When `to_fetch.xlsx` disappears, nothing is
missing. You can also move on knowing what is missing: the extraction
uses what is there.

## 5. Set the protocol

Run `03_set_protocol.R` and answer the questions in the console:

- the exposure family (e.g. “phthalate metabolites”);
- the main outcome (e.g. “full-scale IQ”);
- which outcomes to extract: only the main outcome, also closely related
  outcomes, a whole domain, or everything.

With “only the main outcome”, outcomes that may or may not measure it
are still extracted, but flagged `uncertain` so that you decide.

## 6. Extract with Claude Code

In RStudio or Positron, open the **Terminal** tab (not the Console) and
type:

    claude

Once Claude Code has started, type:

    /extract

Claude reads the protocol and the instructions, then extracts every
article of `pdf/` that has not been extracted yet, one file per article
in `ai_results/`, and checks each file. At the end it gives a summary
per article with its **alerts**: read them.

To extract only some articles: `/extract 38614325 42019669`. To redo an
article, delete its file in `ai_results/` and run `/extract` again.

## 7. Build the tables

Run `04_build_tables.R`. It writes `outputs/review_tables_<date>.xlsx`
and shows the alerts in the console:

- **in red**, problems found by the automatic checks: an article without
  extraction, a DOI that does not match the list, an estimate outside
  its confidence interval, no estimate for the main outcome…
- **in yellow**, what the AI flagged while reading: an outcome that is
  not quite the one of the protocol, only an author manuscript
  available, inconsistencies between the text and the tables…

The same alerts are in the first sheet of the Excel file. See
`the article [The output tables](output-tables.html)` for the content of
each sheet.

## Going further

- Some values look wrong? Every estimate gives its `source_location`
  (e.g. “Table S8”) and `source_file`: check it in `pdf/`.
- Changed the protocol? Delete the files of `ai_results/`, run
  `/extract` again, then `04_build_tables.R`.
