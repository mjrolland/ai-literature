# Set up a review project

Run it once, in the R console, from the project folder you created and
opened in Positron (*File* \> *Open Folder*) or RStudio (*File* \> *New
Project* \> *Existing Directory*). It adds what the review needs:

- the numbered scripts to run in order (`01_fetch_texts.R`…);

- `config.yml`, which points to the article list;

- `ai_instructions/`: the extraction instructions and the output schema
  read by the AI;

- `.claude/commands/extract.md`: the `/extract` command of Claude Code;

- empty folders: `downloads/` (files downloaded by hand), `pdf/` (full
  texts), `ai_results/` (one JSON file per article), `outputs/` (Excel
  files);

- a `.Rproj` file if there is none, so that the project also opens in
  RStudio.

## Usage

``` r
init_review(article_list, path = ".")
```

## Arguments

- article_list:

  Path of the article list (see
  [`read_article_list()`](https://mjrolland.github.io/papertab/reference/read_article_list.md)),
  relative to the project folder, such as `"docs/pubmed_export.xlsx"`.
  The file stays where it is: it must be inside the project folder.

- path:

  The project folder. By default, the working directory, which is the
  project folder once it is open in Positron or RStudio.

## Value

The path of the project (invisibly).

## Details

Files already in the folder are kept: nothing is overwritten.

## Examples

``` r
# A project folder holding the article list in docs/
project <- file.path(tempdir(), "my_review")
dir.create(file.path(project, "docs"), recursive = TRUE)
file.copy(
  system.file("extdata", "article_list_example.xlsx", package = "papertab"),
  file.path(project, "docs")
)
#> [1] TRUE

# In practice, run from the open project: init_review("docs/...")
init_review("docs/article_list_example.xlsx", path = project)
#> ✔ Review project set up in /tmp/Rtmpab4oEi/my_review.
#> ℹ Article list: docs/article_list_example.xlsx (9 included articles).
#> Next:
#> 1. In RStudio, work in the project (my_review.Rproj); in Positron, keep the
#> folder open.
#> 2. Run the scripts in order, starting with 01_fetch_texts.R.
list.files(project)
#>  [1] "01_fetch_texts.R"   "02_refresh_texts.R" "03_set_protocol.R" 
#>  [4] "04_build_tables.R"  "README.md"          "ai_instructions"   
#>  [7] "ai_results"         "config.yml"         "docs"              
#> [10] "downloads"          "my_review.Rproj"    "outputs"           
#> [13] "pdf"                "tools"             
```
