# Literature review project

Created with the R package [papertab](https://mjrolland.github.io/papertab/).
The full guide is on the package website.

## Steps

Run the scripts in order (click "Source" in RStudio, "Run" in Positron):

1. The article list is named in `config.yml`, with a path relative to this
   folder. To use another list, put it in the project and change that path.
2. `01_fetch_texts.R`: fetches the full texts in open access.
3. Download by hand what is listed in `to_fetch.xlsx`, drop the files as they
   are in `downloads/`, then run `02_refresh_texts.R`. Repeat as needed.
4. `03_set_protocol.R`: answer the questions on the scope of the review.
5. In the Terminal tab, type `claude`, then `/extract`.
6. `04_build_tables.R`: writes the Excel file in `outputs/`. Read the alerts.

## Folders

| Folder or file | Contents |
|---|---|
| `downloads/` | Files downloaded by hand, as they are |
| `pdf/` | Full texts and supplements, standard names (never share it) |
| `ai_instructions/` | Instructions and schema read by the AI |
| `ai_results/` | One JSON file per extracted article |
| `outputs/` | Excel files and archived protocols |
| `config.yml` | Project settings |
| `protocol.yml` | Scope choices of the review |

Never put `ANTHROPIC_API_KEY` in your environment variables: Claude Code
would then bill the API instead of using your subscription.
