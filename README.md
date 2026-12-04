# ai-literature : extraction assistée par IA pour revues de littérature

À partir d'une liste d'articles exportée de PubMed, ce projet récupère les textes intégraux, en extrait les informations avec une IA, puis produit un fichier Excel prêt pour une méta-analyse dans R.

Le travail se fait en lançant des scripts numérotés, dans l'ordre. Chaque script dit dans la console ce qu'il a fait et ce qu'il faut faire ensuite.

> **État actuel** : l'étape 1 (récupération des textes) est prête. L'extraction (étape 2) et l'assemblage du fichier Excel (étape 3) sont en cours de construction.

## Avant de commencer (une seule fois)

1. Installez [R](https://cran.r-project.org/) puis [RStudio](https://posit.co/download/rstudio-desktop/) ou [Positron](https://positron.posit.co/).
2. Ouvrez le projet :
   - RStudio : double-cliquez sur `ai-literature.Rproj` ;
   - Positron : *File > Open Folder…* et choisissez le dossier `ai-literature`.
3. Ouvrez le script `00_installer_paquets.R` et lancez-le (bouton **Source** dans RStudio, **Run** dans Positron).

## Préparer la liste d'articles

La liste est un fichier Excel placé dans `data/` :

- l'export PubMed tel quel (colonnes PMID, Title, Authors, First Author, Publication Year, PMCID, DOI…), **sur un seul onglet** ;
- avec deux colonnes ajoutées à la main :
  - `inclus` : `oui` ou `non` ;
  - `theme` (facultative) : sert à regrouper les articles en sections dans le tableau de synthèse.

Indiquez ensuite le nom du fichier dans `config.yml`, à la ligne `liste_articles:`.

## Étape 1 : récupérer les textes

1. Lancez **`01_recuperer_textes.R`**.
   - La première fois, il vous demande votre adresse e-mail : le service Unpaywall, qui trouve les PDF en accès libre, l'exige. Elle est enregistrée dans `config_local.yml`, qui reste sur votre ordinateur. Laissez vide pour vous passer d'Unpaywall.
   - Le script télécharge dans le dossier `pdf/` tout ce qui est en accès libre : texte intégral et suppléments.
   - Il écrit **`a_recuperer.xlsx`** (à la racine du projet) : la liste de ce qu'il n'a pas pu télécharger.
2. Ouvrez `a_recuperer.xlsx`. Pour chaque ligne :
   - cliquez sur le lien DOI, en étant connecté à l'accès de votre institution (ou sur le lien PMC quand il y en a un) ;
   - téléchargez ce qui est indiqué dans `ce_qui_manque` : l'article en PDF et/ou ses suppléments (*Supplementary material*, *Appendix A*…) ;
   - **renommez** chaque fichier comme indiqué dans `fichiers_a_deposer` et mettez-le dans le dossier `pdf/` ;
   - quand tous les suppléments de l'article sont dans `pdf/`, ou s'il n'y en a pas, écrivez `oui` dans la colonne `supplements_ok`.
3. Enregistrez et **fermez** `a_recuperer.xlsx`, puis lancez **`02_verifier_textes.R`**. Il indique ce qui manque encore. Recommencez jusqu'à ce que tous les articles soient prêts.

### Nommage des fichiers dans `pdf/`

| Fichier | Nom à donner |
|---|---|
| Article | `<PMID>.pdf` (par exemple `38614325.pdf`) |
| Suppléments | `<PMID>_supp1.pdf`, `<PMID>_supp2.xlsx`, `<PMID>_supp3.docx`…, numérotés dans l'ordre du site de l'éditeur |

On garde l'extension d'origine. Les suppléments Word et Excel sont convertis automatiquement en texte (`<PMID>_supp2.xlsx.md`) pour l'extraction. Les anciens formats (`.doc`, `.ppt`) ne sont pas lus : enregistrez-les en PDF.

## Étapes suivantes

- **Étape 2 : extraction** par l'IA (à venir).
- **Étape 3 : assemblage** du fichier Excel et contrôles qualité (à venir).

## Ce qu'il ne faut pas faire

- Ne contournez pas les protections des sites d'éditeurs : téléchargez à la main via l'accès institutionnel.
- Ne mettez jamais `ANTHROPIC_API_KEY` dans votre `.bashrc`, votre `.zshrc` ou vos variables d'environnement : Claude Code facturerait alors l'API au lieu d'utiliser l'abonnement.
- Ne versionnez pas le dossier `pdf/` (les textes sont soumis au droit d'auteur) ; c'est déjà réglé dans `.gitignore`.

## Organisation du projet

| Dossier ou fichier | Contenu |
|---|---|
| `data/` | Listes d'articles (entrées) |
| `pdf/` | Textes intégraux et suppléments (non versionné) |
| `extraction/` | Consignes et schéma pour l'IA (étape 2, à venir) |
| `extractions/` | Un fichier JSON par article extrait (étape 2) |
| `outputs/` | Fichiers Excel, rapports (non versionné) |
| `R/` | Fonctions utilisées par les scripts |
| `outils/` | Scripts ponctuels (par exemple, conversion de l'ancien format de liste) |
| `config.yml` | Paramètres du projet (fichier de la liste d'articles) |
