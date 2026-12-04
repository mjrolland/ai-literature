# papertab : extraction assistée par IA pour revues de littérature

Ce fichier donne le contexte du projet à Claude Code. Les décisions ci-dessous ont été prises avec Matthieu Rolland (MR, propriétaire du dépôt) le 4 décembre 2026. Ne les remets pas en cause sans le lui demander ; signale-lui plutôt les problèmes que tu rencontres.

## Objectif

À partir d'une liste de publications (export PubMed), produire automatiquement :

1. un **tableau de synthèse** des études (une ligne par article) ;
2. une **table d'estimations en format long**, prête pour une méta-analyse dans R ;
3. une **table de distribution des expositions** (pour convertir les estimations vers une échelle commune) ;
4. une **liste d'auteurs à contacter** quand des estimations ne sont disponibles qu'en figure.

Les méta-analyses ne sont pas destinées à être publiées : leurs estimations servent de **priors pour des modèles bayésiens** (projet srs-exposome, lien exposome chimique / Social Responsiveness Scale dans les cohortes BiSC et SEPAGES). Conséquence : les erreurs standard, intervalles de confiance et échelles d'exposition doivent être exacts et traçables.

L'outil doit être **générique** : il sera appliqué à toutes les familles de polluants disponibles (OPE, phénols, phtalates, PFAS, métaux…), toujours en épidémiologie environnementale avec des associations linéaires entre une exposition et une issue de santé. Rien ne doit être codé en dur pour les OPE.

## Utilisateurs

Des étudiants sans notion de programmation. Ils savent ouvrir le projet dans Positron ou RStudio et lancer un script. Tout doit donc passer par des scripts numérotés à lancer dans l'ordre (ajoutés par `init_review()`), avec des messages clairs en anglais dans la console (package `cli`) qui disent quoi faire ensuite. Pas de fonction à appeler avec des arguments compliqués.

## Premier test

Les 9 articles du premier bloc de l'onglet `abstract-selected` de `data/list_veronica.xlsx` (lignes avant la première ligne vide) :
38614325, 38092343, 38460461, 30951742, 42019669, 39923820, 42579111, 42732694, 33383451.

Échéance : au plus vite.

## Fichiers de départ

- `data/list_veronica.xlsx` : export PubMed en 3 onglets (`csv-organophos-set` = résultats bruts, `title-selected papers`, `abstract-selected papers`). Dans le dernier, les groupes sont séparés par des lignes vides et des lignes de titre (« COGNITIVE OUTCOMES », « ADHD ») : format à ne plus utiliser (voir « Format de la liste d'entrée »).
- `data/exemple_vicente.xlsx` : ancien tableau rempli à la main (revue triclosan / QI), qui sert de **référence pour le contenu attendu**, pas pour le format. Il contient des erreurs qu'on veut justement éviter :
  - DOI recopiés par incrémentation automatique d'Excel (10.1289/EHP2777 devenu EHP2778, EHP2779, EHP2780 sur les lignes suivantes) ;
  - effectif incohérent entre onglets (Etzel : 524 dans l'onglet 1, 794 dans l'onglet 2) ;
  - estimations saisies en texte « -0.7 (-2.6, 1.1) », avec parfois un signe moins Unicode (« − ») ;
  - onglet 2 en format large, une colonne par issue.

## Format de la liste d'entrée (pour les prochaines revues)

Export PubMed tel quel (colonnes PMID, Title, Authors, Citation, First Author, Journal/Book, Publication Year, PMCID, DOI…), **sur un seul onglet**, avec deux colonnes ajoutées :

- `included` : yes / no (les scripts acceptent aussi oui / non) ;
- `theme` : optionnelle, sert à regrouper les articles en sections dans le tableau de synthèse.

Prévoir une fonction qui convertit l'ancien format (`list_veronica.xlsx`) vers ce format pour le test.

## Pipeline

Trois étapes. Seule l'étape 2 dépend de l'outil d'IA utilisé.

### Étape 1 : récupération des textes

1. Pour chaque article inclus, chercher le texte intégral en accès libre : Europe PMC à partir du PMID/PMCID (le XML JATS est préférable au PDF pour lire les tableaux), puis Unpaywall à partir du DOI (demande une adresse e-mail en paramètre, stockée dans `config_local.yml`, non versionné). Europe PMC étant souvent en panne, NCBI PMC (E-utilities) et le jeu de données ouvert PMC sur AWS servent de sources de secours. Unpaywall : seulement les versions publiées ou acceptées, jamais une prépublication.
2. Récupérer aussi les **suppléments** (décision : toujours inclus, car beaucoup d'estimations par sexe, trimestre ou modèle secondaire ne sont que là). Europe PMC expose les fichiers supplémentaires des articles en accès libre.
3. Ranger les fichiers dans `pdf/` avec un nommage fixe : `<PMID>.pdf` (ou `.xml`), `<PMID>_supp1.pdf`, `<PMID>_supp2.xlsx`…
4. Pour ce qui n'a pas pu être récupéré, écrire `to_fetch.xlsx` : un **rapport** (PMID, premier auteur, année, titre, ce qui manque, liens DOI / PMC / accès libre cliquables), rien à y remplir. L'étudiant télécharge à la main via l'accès institutionnel.
5. **Décision MR (4 décembre 2026) : l'utilisateur ne fait que télécharger.** Il dépose les fichiers tels quels (noms de l'éditeur) dans `downloads/` ou directement dans `pdf/`, sans renommer, convertir ni remplir de fichier. `02_refresh_texts.R` reconnaît chaque fichier (dossier `downloads/<PMID>/`, PMID / PMCID / code du DOI dans le nom, DOI ou titre dans les premières pages, puis même racine de nom de fichier), décide article ou supplément, le copie dans `pdf/` sous le nom standard, archive l'original dans `downloads/imported/` (trace dans `pdf/import_log.csv`) et met à jour `to_fetch.xlsx`. Itérations libres, jusqu'à ce que `to_fetch.xlsx` disparaisse ou que l'utilisateur passe à la suite en sachant ce qui manque. Suppléments manquants : comptés d'après le XML quand il existe, sinon détectés par la mention de matériel supplémentaire dans le PDF de l'article.
6. Les suppléments en Word ou Excel sont convertis en Markdown pour l'étape 2 ; les anciens formats (.doc, .ppt…) en PDF avec LibreOffice s'il est installé.

Les éditeurs bloquent souvent les téléchargements automatisés : ne pas contourner leurs protections, se limiter aux sources ouvertes et à la liste manuelle.

### Étape 2 : extraction

- **Phase actuelle (test) : Claude Code sur l'abonnement de MR**, sans coût supplémentaire. MR ne veut pas payer d'API à ce stade.
- **Phase suivante : API Anthropic depuis R** avec le package `ellmer` (sortie structurée selon le schéma), quand le labo financera.
- Pour que le passage de l'une à l'autre ne demande que de remplacer cette étape, tout ce qui définit l'extraction vit dans des fichiers du projet, lus par les deux :
  - `ai_instructions/instructions.md` : consignes d'extraction (en anglais pour le contenu extrait) ;
  - `ai_instructions/schema.json` : schéma JSON de la sortie ;
  - sortie : un fichier `ai_results/<PMID>.json` par article, valide selon le schéma.
- Avec Claude Code, l'étudiant lance une commande simple dans le terminal (une commande slash du projet ou une consigne courte documentée dans le README) qui traite tous les articles présents dans `pdf/` et pas encore extraits.
- Attention : ne jamais définir `ANTHROPIC_API_KEY` dans l'environnement du shell (`.zshrc`, `.bashrc`), sinon Claude Code facture l'API au lieu d'utiliser l'abonnement. Pour la phase API, la clé ira dans `~/.Renviron`, lu seulement par R.

### Étape 3 : assemblage et contrôles

Un script R lit tous les JSON, construit l'Excel de sortie et lance les contrôles qualité (voir plus bas). Il écrit aussi un rapport des anomalies à vérifier par un humain.

## Choix de l'utilisateur, tracés

Certains choix de périmètre dépendent de chaque revue et sont **demandés à l'utilisateur**, avec une trace : par exemple quelles issues de santé garder (seulement celles proches de l'issue principale, ou tous les domaines neurodéveloppementaux), la famille d'expositions, l'issue principale. Proposition : un script interactif qui pose les questions dans la console et écrit un `protocole.yml` ; une copie horodatée est archivée avec chaque exécution dans `outputs/`. Les consignes d'extraction lisent ce protocole.

## Contenu des sorties

Fichier Excel de sortie (texte en **anglais**, paragraphes **aussi courts que possible tant que l'information est là**).

### Onglet 1 : synthèse (une ligne par article, regroupées par `theme`)

Colonnes du tableau de Vicente : Reference, Year, DOI, Shortened title, Cohort/Country, Study design, Recruitment, Sample size, Exposure assessment, Exposure levels, Outcome assessment / age at evaluation, Statistical analysis, Results, Strengths, Limitations, Conclusion.

Colonnes ajoutées (validé) : adjustment factors, urinary dilution correction (créatinine, densité spécifique…), handling of values below LOD, detection frequencies.

Forces et limites (validé) : **celles déclarées par les auteurs ET une évaluation critique**, dans des colonnes distinctes pour qu'on sache d'où vient chaque point.

Cet onglet décrit **toutes** les analyses de l'article, y compris les modèles de mélange.

### Onglet 2 : estimations (format long, une ligne par estimation)

Décisions validées :
- extraction **complète** pour l'instant : tous les modèles (bruts, ajustés, sensibilité), toutes les fenêtres d'exposition, tous les sous-groupes (ensemble, par sexe…), β comme OR/RR. On réduira ensuite dans R ;
- uniquement les estimations **uni-polluant** et les **sommes de métabolites** ; pas les effets de mélange (WQS, BKMR, qgcomp), qui restent décrits dans l'onglet 1 ;
- la **fenêtre d'exposition** est toujours explicite, dans une colonne ;
- la valeur est extraite **telle que publiée, avec son échelle** (ln, log2, log10, IQR, écart-type, tertiles…) ; la conversion vers une échelle commune se fait ensuite dans R.

Colonnes proposées (à affiner) : `study_id`, `pmid`, `doi`, `cohort`, `country`, `compound_reported`, `compound_std`, `compound_type` (single / sum), `matrix`, `exposure_window`, `exposure_window_detail`, `subgroup`, `n`, `outcome_instrument`, `outcome_subscale`, `outcome_domain`, `outcome_age`, `outcome_direction` (un score plus élevé = plus ou moins favorable), `effect_type` (beta, OR, RR…), `estimate`, `ci_low`, `ci_high`, `ci_level`, `se`, `p_value`, `exposure_scale` (ln, log2, log10, IQR, SD, categorical…), `exposure_scale_detail` (ex. « T3 vs T1 », « per IQR = 1.2 ng/mL »), `model_type` (crude / adjusted / sensitivity…), `is_main_model`, `covariates`, `dilution_correction`, `source_location` (ex. « Table 3 », « Table S5 »), `source_file`, `notes`.

Toutes les valeurs numériques sont de vrais nombres (signe moins ASCII), jamais du texte « est (IC) ».

### Onglet 3 : distribution des expositions

Une ligne par étude × composé × matrice × fenêtre : `study_id`, `compound_std`, `matrix`, `exposure_window`, `n`, `unit`, `lod`, `detection_frequency`, `median`, `p25`, `p75`, `gm`, `mean`, `sd`, `dilution_corrected`, `source_location`. Sert aux conversions d'échelle (validé).

### Auteurs à contacter

Quand une estimation n'existe que sous forme de figure : `study_id`, auteur correspondant, e-mail si disponible, ce qui manque (composé, issue, fenêtre), référence de la figure. Validé par MR.

## Traçabilité

Chaque valeur de l'onglet 2 et de l'onglet 3 indique où elle a été trouvée (`source_location`, `source_file`) pour que la relecture humaine soit rapide. Le niveau de relecture humaine n'est pas encore décidé.

## Contrôles qualité automatiques (étape 3)

Au minimum :
- DOI : format valide et cohérent avec le PMID de la liste d'entrée ;
- effectif identique entre l'onglet 1 et l'onglet 2 pour l'analyse principale (signaler les écarts plutôt que les corriger) ;
- `ci_low <= estimate <= ci_high` ; pour OR/RR, bornes positives ;
- `exposure_scale` et `effect_type` toujours renseignés ;
- valeurs numériques bien numériques ;
- chaque article de la liste a son JSON, et chaque JSON est valide selon le schéma.

## Conventions du projet

- **Package R `papertab` (décision MR, 4 décembre 2026)**, dépôt GitHub `mjrolland/papertab` (anciennement `ai-literature`), site pkgdown `https://mjrolland.github.io/papertab/` publié par GitHub Actions (branche `gh-pages`). Le dépôt ne contient que le package : `R/` (fonctions, roxygen2), `inst/ai_instructions/` (consignes et schéma, copiés dans chaque projet), `inst/templates/review/` (scripts numérotés, README, `.claude/commands/extract.md`, `tools/validate_extraction.R` ; les fichiers cachés y sont nommés `dot_…`), `inst/extdata/` (exemples : liste, protocole, extraction de Puvvula 2026, article CC BY), `tests/testthat/`, `vignettes/` (tutoriel, tables de sortie, fonctionnement de l'extraction). Ce fichier est dans `.claude/CLAUDE.md` pour ne pas être publié sur le site.
- **Chaque revue est un projet séparé.** Décision MR (4 décembre 2026) : l'utilisateur crée lui-même le dossier racine, l'ouvre dans Positron (ou crée un `.Rproj` dans RStudio), y dépose la liste Excel où il veut (ex. `docs/`), puis lance `init_review("docs/liste.xlsx")` depuis le projet ouvert ; le chemin de la liste est relatif à la racine du projet, la liste n'est pas copiée, rien d'existant n'est écrasé, et le tutoriel présente cette démarche. `init_review()` ajoute : scripts numérotés (`01_fetch_texts.R` → `fetch_texts()`, `02_refresh_texts.R` → `refresh_texts()`, `03_set_protocol.R` → `set_protocol()`, `04_build_tables.R` → `build_tables()`), `config.yml`, `ai_instructions/`, `downloads/`, `pdf/` (jamais partagé), `ai_results/`, `outputs/`. Les fonctions trouvent la racine du projet avec `rprojroot` (fichier `ai_instructions/schema.json`), pas avec `here`.
- **Revue test OPE (décision MR : projet séparé)** : `C:/Users/User/Documents/Projects/ope-review` (hors dépôt, non versionné), avec `data/list_veronica.xlsx`, `data/exemple_vicente.xlsx`, `tools/convert_old_list.R`.
- **Langue (décision MR, 4 décembre 2026)** : tout en anglais (noms de fichiers, d'objets et de colonnes, commentaires, messages console, documentation). Ce fichier CLAUDE.md reste en français.
- **Style (décision MR, 4 décembre 2026)** : syntaxe et guide de style tidyverse autant que possible (pipe natif `|>`, `dplyr`, `purrr`, `stringr`, `fs`, fonctions anonymes `\(x)`, lignes de 80 caractères au plus, vérifié avec `lintr`). Le code doit être facile à lire par un humain : petites fonctions aux noms explicites, commentaires qui expliquent le pourquoi.
- Dépendances déclarées dans `DESCRIPTION` (Imports), importées dans `R/papertab-package.R` (cli, dplyr, fs, purrr, stringr en entier ; le reste avec `::`). Pas d'appel à `str_c()` au niveau supérieur d'un fichier (utiliser `paste0()`) : le code est évalué avant les imports.
- Développement : `roxygen2::roxygenise()`, `R CMD INSTALL .`, `testthat::test_local()`. Pandoc pour pkgdown en local : `RSTUDIO_PANDOC=C:/Users/User/AppData/Local/Programs/Positron/resources/app/quarto/bin/tools`. Rscript : `"C:/Program Files/R/R-4.6.2/bin/Rscript.exe"`.
- Le mainteneur dans `DESCRIPTION` a l'adresse GitHub anonyme (`mjrolland@users.noreply.github.com`) : ne pas publier l'adresse personnelle de MR sans son accord.
- MR travaille dans Positron ; l'équipe utilise surtout RStudio. Les deux doivent marcher.

**Décision MR (4 décembre 2026) : les alertes sont montrées explicitement.** Tout ce que l'utilisateur doit savoir (issue hors protocole, manuscrit auteur seulement, incohérences, fichiers manquants…) va dans `extraction.alerts` du JSON, et s'affiche dans la console (`build_tables()`, résumé final de `/extract`) et dans le premier onglet de l'Excel, pas seulement dans un rapport. Cas limites : faire au mieux tant que c'est expliqué. Les alertes restent génériques (valables pour toute famille d'expositions et toute issue). Seuls les modèles uni-polluant (et sommes de métabolites) vont dans l'onglet estimations ; pas les modèles de mélange ni multi-polluants.

## Ordre de travail suggéré

1. Structure du projet, `.gitignore`, README minimal. (fait)
2. Conversion de la liste d'entrée et script de récupération (étape 1), testé sur les 9 articles. (fait)
3. Schéma, consignes, protocole, commande `/extract`, validation. (fait)
4. Assemblage et contrôles (étape 3). (fait)
5. Extraction des 9 articles (fait, 4 décembre 2026 ; MR garde cette version de l'Excel, corrections plus tard). Reste : vérification manuelle de quelques valeurs ; PDF de l'article 42579111 manquant.
6. Package `papertab` et site pkgdown. (fait, 4 décembre 2026)
7. Plus tard : données factices pour les exemples (à discuter avec MR), fonction `ellmer` pour la phase API.
