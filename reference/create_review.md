# Create a review project

Creates a folder with everything a review needs:

- the numbered scripts to run in order (`01_fetch_texts.R`…);

- `config.yml` (which article list to use);

- `ai_instructions/`: the extraction instructions and the output schema
  read by the AI;

- `.claude/commands/extract.md`: the `/extract` command of Claude Code;

- empty folders: `data/` (article list), `downloads/` (files downloaded
  by hand), `pdf/` (full texts), `ai_results/` (one JSON file per
  article), `outputs/` (Excel files);

- an RStudio / Positron project file (`.Rproj`).

## Usage

``` r
create_review(path, article_list = NULL)
```

## Arguments

- path:

  Folder to create. It must not exist yet, or be empty.

- article_list:

  Optional path of an article list (see
  [`read_article_list()`](https://mjrolland.github.io/papertab/reference/read_article_list.md)),
  copied into `data/`.

## Value

The path of the project (invisibly).

## Examples

``` r
project <- file.path(tempdir(), "my_review")
create_review(project)
#> ✔ Review project created in /tmp/Rtmpv6VpRL/my_review.
#> Next:
#> 1. Open my_review.Rproj (double-click it, or File > Open Project).
#> 2. Put your article list in data/articles.xlsx.
#> 3. Run the scripts in order, starting with 01_fetch_texts.R.
list.files(project)
#>  [1] "01_fetch_texts.R"   "02_refresh_texts.R" "03_set_protocol.R" 
#>  [4] "04_build_tables.R"  "README.md"          "ai_instructions"   
#>  [7] "ai_results"         "config.yml"         "data"              
#> [10] "downloads"          "my_review.Rproj"    "outputs"           
#> [13] "pdf"                "tools"             
```
