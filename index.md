# papertab

papertab turns a list of publications into the tables of a literature
review in environmental epidemiology. It was written for reviews of
linear associations between an exposure (phthalates, phenols, PFAS,
organophosphate esters, metals…) and a health outcome, whose estimates
feed a meta-analysis or the priors of a Bayesian model.

From a PubMed export, papertab:

1.  **fetches the full texts and supplements** in open access (Europe
    PMC, NCBI PMC, Unpaywall), and recognises the files you download by
    hand without you having to rename them;
2.  lets an **AI model extract** the content of each article (Claude
    Code today), following versioned instructions and a JSON schema,
    with every value traced back to its table;
3.  **assembles and checks** the results in one Excel file:

| Sheet | Contents |
|----|----|
| `alerts` | What to check before using the tables |
| `summary` | One row per study: design, exposure, outcome, methods, results, strengths and limitations (authors’ and critical) |
| `estimates` | One row per estimate (β, OR…), with its CI, exposure scale, window, subgroup and source table, ready for R |
| `exposure_distributions` | Exposure levels, to convert estimates to a common scale |
| `authors_to_contact` | Estimates only shown in figures |

No programming is needed: you run numbered scripts, and each one says in
the console what it did and what to do next.

## Installation

You need [R](https://cran.r-project.org/) (4.2 or later), RStudio or
Positron, and the `claude` command of Claude Code for the extraction,
with a Claude subscription (no API credits). Install Claude Code in a
terminal (PowerShell on Windows):

``` sh
# Windows (PowerShell)
irm https://claude.ai/install.ps1 | iex
# macOS / Linux
curl -fsSL https://claude.ai/install.sh | bash
```

Then close and reopen Positron or RStudio, and check that
`claude --version` works in its Terminal. If Windows says `claude` is
not recognized, see [the
tutorial](https://mjrolland.github.io/papertab/articles/papertab.html#installing-claude-code).

Then, in the R console:

``` r

install.packages("pak")
pak::pak("mjrolland/papertab")
```

## Getting started

Create a folder for the review and open it in Positron (*File* \> *Open
Folder*) or RStudio (*File* \> *New Project* \> *Existing Directory*).
Put your article list inside it, for example in `docs/`, then set up the
review from the R console, with the path of the list relative to the
project folder:

``` r

papertab::init_review("docs/pubmed_export.xlsx")
```

Then follow the
[tutorial](https://mjrolland.github.io/papertab/articles/papertab.html).

## Principles

- **Values are copied, never computed.** Estimates keep their published
  scale (ln, log2, per IQR, tertiles…); conversions are done later in R.
- **Everything is traceable.** Each value says in which table and file
  it was found.
- **Problems are shown, not hidden.** What the AI could not settle and
  what the automatic checks found is printed in the console and in the
  first sheet of the Excel file.
- **Open sources only.** papertab never gets around publishers’
  protections; what is not in open access is listed for you to download
  through your institution.
