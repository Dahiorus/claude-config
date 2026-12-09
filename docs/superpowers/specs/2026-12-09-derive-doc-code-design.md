# Rapport de dérive doc/code

## But

Les agents d'un projet lisent ses `CLAUDE.md`, ses `AGENTS.md` et son glossaire `docs/domaine.md` comme une
description fidèle du code. Ces documents vieillissent : un champ renommé, une bibliothèque remplacée, une valeur
devenue fixe. L'agent qui les lit croit alors à ce qui n'existe plus. Rien ne le signale aujourd'hui : `todo sync`
vérifie le reste à faire, `ddd revue` une spec, aucun contrôle ne confronte les documents de référence au code. Un
skill lancé à la demande rend un rapport qui ne liste que les dérives, chacune prouvée, et l'utilisateur choisit
celles qui partent au reste à faire.

## 1. Demande initiale

`/feature`, qui reprend le point 4 des Features de `docs/reste-a-faire.md` :

> **Rapport de dérive doc/code** (EGM, `skills/egm-drift-report`) : confronter `CLAUDE.md`, `docs/domaine.md` et les
> `AGENTS.md` au code, et ne lister que les écarts (champ absent, valeur codée en dur, autre bibliothèque que
> prévu). Un mode de `todo` ou un petit skill, lancé à la demande. (docs/reste-a-faire.md, point 4)

Source reprise : `skills/egm-drift-report/SKILL.md` de google/elephant-goldfish-model (un rapport, une section par
document, « Report ONLY the differences », « No drift detected » sinon ; catégories Missing Features, Incomplete
Models, Logic Shortcuts, Architectural Divergence ; nom cité absent du code ; logique du code absente de toute doc).

Vocabulaire : contexte « Dérive doc/code » de `docs/domaine.md`. L'« écart » de la demande s'y nomme **dérive** :
« écart » désigne déjà un point de la validation fonctionnelle (contexte « Conception de feature »).

## Approches

| Approche | Pour | Contre |
|---|---|---|
| **A. Petit skill `derive` + agent `derive-checker`** (retenue dans Plannotator) | Un déclencheur clair ; `todo` reste un gestionnaire de fichier ; la lecture du code part dans des agents | Un skill de plus à connaître |
| B. Mode `todo derive` | Pas de nouveau skill ; le rapport débouche sur `todo add` | `todo` ne lit aucun document ; sa `description` grossit d'un usage sans rapport avec le reste à faire |
| C. Mode `ddd derive` | `ddd` possède le glossaire | `ddd` ne couvre ni `CLAUDE.md` ni `AGENTS.md`, et reste un skill d'analyse métier |

Écartée : faire toute la lecture dans la session, comme EGM (séquentiel, sans agent). Un projet à plusieurs
`AGENTS.md` remplit le contexte de la session de code lu une fois ; `todo sync` passe déjà par des agents au-delà de
5 points.

## Règles

**R1 — Documents de référence.** Le skill les trouve par `git ls-files` à la racine du dépôt courant : chaque
`CLAUDE.md` et chaque `AGENTS.md` versionnés, à toute profondeur, et `docs/domaine.md` s'il existe (ou le glossaire
que le skill `ddd` désigne, `ddd` SKILL.md l. 17-18). Sont exclus : un fichier sous un dossier `templates/` (gabarit
qui décrit un autre projet), la mémoire de Claude, le `CLAUDE.md` global de l'utilisateur hors dépôt. Hors dépôt
git, ou aucun document : le dire et s'arrêter, sans agent. Un `CLAUDE.md` « global » versionné dans le dépôt (ici
`global/CLAUDE.md`) est un document de référence comme les autres : les noms qu'il cite vivent dans le dépôt.
(Décisions prises dans Plannotator : glossaire désigné par `ddd` lu, `CLAUDE.md` versionné lu.)

**R2 — Ce qui se vérifie.** Seules les affirmations d'un document sur le code : nom de fichier, de dossier, de
symbole, de commande ou de route ; champ ou état prêté à une notion ; valeur (seuil, délai, défaut) ; bibliothèque
ou outil. Une consigne de comportement (« commiter fichier par fichier ») n'est pas une affirmation sur le code et ne
se vérifie pas : son contrôle relève de `claude-md-improver`. Dans le glossaire, une cellule « Dans le code » vide,
« — » ou « à créer » n'affirme rien ; un terme de la colonne « À ne pas dire » n'est jamais un nom introuvable. Un
chemin hors du dépôt (`~/…`, chemin absolu, URL) n'est pas une affirmation sur le code du dépôt (ajout du plan :
`global/CLAUDE.md` cite `~/.claude/skills`).

**R3 — Catégories de dérive** (termes du glossaire) : **fonction absente**, **modèle incomplet** (le « champ
absent » de la demande), **valeur codée en dur**, **divergence d'architecture** (l'« autre bibliothèque que
prévu »), **nom introuvable**, **logique non documentée**. Un nom cité absent du dépôt est un nom introuvable,
même si son équivalent existe ailleurs ; la divergence d'architecture vise un nom qui existe, quand le code passe par
une autre bibliothèque ou un autre outil que celui que le document prévoit.

La logique non documentée est bornée (décision prise dans Plannotator) : seuls les points d'entrée (route, commande,
skill, hook, script exécutable) des dossiers qu'un document cite, et qu'aucun document de référence ne mentionne.
Ligne du document : celle qui cite le dossier. Preuve : `fichier:ligne` du point d'entrée et la recherche vide de
son nom dans tous les documents de référence. Un point d'entrée hors des dossiers cités n'est pas lu.

**R4 — Preuve.** Chaque dérive porte la ligne du document (`document:ligne`) et sa preuve dans le code
(`fichier:ligne` de ce que fait le code, ou la recherche lancée et vide pour une absence). Sans preuve, ce n'est pas
une dérive : elle ne figure pas au rapport. L'agent relit chaque `fichier:ligne` cité avant de le rendre (ajout de
la review : une preuve hors du fichier est sortie en recette). Le rapport ne dit pas qui a raison, du document ou du code.

**R5 — Lecture.** Le code lu est l'arbre de travail de la branche courante ; l'en-tête du rapport donne la branche,
le SHA de `HEAD` et, si `git status --short` n'est pas vide, « arbre modifié ». Rien n'est modifié : ni document,
ni code, ni commit.

**R6 — Un agent par document.** Le skill lance un agent `derive-checker` par document de référence, tous dans un
même message (modèle **Sonnet** passé explicitement ; `~/.claude/agents`, sauf agent du projet de même nom, qui
prime). Brief : le chemin du document, la liste de tous les documents de référence (pour la logique non documentée), la
racine du dépôt ; rien de la conversation (R2 à R4 sont dans le texte de l'agent). L'agent est en lecture
seule (`disallowedTools: Edit, Write, NotebookEdit`), lance git depuis la racine
(`git -C <racine> grep --untracked`, qui lit aussi les fichiers non suivis de l'arbre de travail), et finit sa réponse
par une dernière ligne `Verdict : <n> dérive(s)` ou `Verdict : aucune dérive`. Plus de 10 documents :
le skill donne leur nombre et demande avant de lancer (décision prise dans Plannotator) ; sans accord, rien ne part.

**R7 — Agent sans verdict.** Une réponse sans la ligne `Verdict :` (erreur, délai, réponse vide ou coupée) est
relancée une fois avec le même brief et le même modèle. Toujours sans verdict : la section du document dit « non
lancé » avec la cause, jamais « aucune dérive ».

**R8 — Rapport.** Dans la réponse de la session, sans fichier écrit :
- l'en-tête (R5) ;
- une section `## <document>` par document qui dérive ou non lancé, chaque dérive numérotée une fois pour tout le
  rapport (`D1`, `D2`…), sur une ligne : catégorie, ce que dit le document, ce que fait le code, les deux preuves ;
  un même point d'entrée non documenté rendu par deux agents ne compte qu'une fois, dans la section du premier
  document dans l'ordre de `git ls-files` ;
- une ligne finale pour les documents sans dérive (« Aucune dérive : `CLAUDE.md`, `api/AGENTS.md` ») ;
- puis une ligne qui propose d'envoyer au reste à faire les dérives choisies (« lesquelles ? D1, D3… »).

Sans aucune dérive ni document non lancé : l'en-tête et la ligne « Aucune dérive : … » seuls, sans proposition.

Rien de ce qui concorde n'apparaît : ni affirmation vérifiée, ni résumé de ce qui marche.

**R9 — Vers le reste à faire.** Les dérives que l'utilisateur désigne deviennent des points par l'action `add` du
skill `todo` (une par dérive, avec ses deux preuves et l'origine « rapport de dérive du <date> »). Sans réponse, rien
n'est écrit. Chaque point va dans la section « Corrections », avec « doc ou code à aligner » dans son texte : le
rapport ne dit pas lequel a tort (décision prise dans Plannotator).

## 2. Portée

| Endroit | Ce qu'il devient |
|---|---|
| `global/skills/derive/SKILL.md` | Nouveau : R1, R5, R6 (lancement et brief), R7, R8, R9 ; sans `argument-hint` (aucun argument) |
| `global/agents/derive-checker.md` | Nouveau : R2, R3, R4, interdits et réponse (lignes de dérive puis `Verdict :`), sur le modèle de `spec-yagni-checker.md` |
| `tests/test_rules.sh`, `test_controls_define_final_verdict_line` (l. 137-147) | La liste reçoit `global/agents/derive-checker.md` |
| `tests/test_rules.sh`, `test_derive_checker_states_its_rules` | Nouveau : fige les phrases de garde de l'agent (R2-R4, R6) |
| `tests/test_skills.sh`, `test_derive_skill_states_its_guards` | Nouveau : fige les phrases de garde du skill (R1, R5-R9) |
| `tests/test_rules.sh`, `test_agents_with_root_run_git_from_it` (l. 126-135) | Inchangé : il couvre le nouvel agent par le motif `<racine>`, sans liste |
| `docs/domaine.md`, contexte « Dérive doc/code » | « Dans le code » du contexte et des termes : `global/skills/derive/`, `global/agents/derive-checker.md` ; « Logique non documentée » bornée comme R3, et « Dérive » élargie à « ou ce que le code fait et qu'aucun document ne dit » ; « Verdict » et « Contrôle non lancé » (contexte « Conception de feature ») citent aussi `derive-checker` |
| `global/skills/todo/SKILL.md` | Inchangé : R9 passe par son action `add` telle quelle |
| `global/agents/todo-verifier.md` | Inchangé : il vérifie le reste à faire, pas les documents |
| `global/skills/feature/SKILL.md`, « Exécution », règle « non lancé » | Inchangé : R7 reprend la règle dans le skill `derive`, la liste des contrôles visés de `feature` ne concerne que la feature |
| `global/skills/ddd/SKILL.md` | Inchangé : il désigne le glossaire (R1) sans changer |
| `lib/links.sh`, `bin/claude-config install`, `README.md` | Inchangés : skills et agents de `global/` sont liés par motif |
| `tests/test_skills.sh`, `require-token` (l. 57-64) | Inchangé : `derive` ne lance ni `gh` ni `git fetch` |
| `docs/reste-a-faire.md` | Features point 4 rayé, hors périmètre reporté |

Rien n'est retiré de ce qu'un skill lisait : `derive` est un nouveau lecteur.

## 3. Données existantes

Sans objet : aucune donnée enregistrée, le rapport n'existe que dans la réponse.

## 4. Critères d'acceptation

Une seule story, **P1 — `/derive` rend le rapport de dérive du dépôt courant**.

- Nominal : un `AGENTS.md` qui cite un champ que la classe n'a pas → une dérive « modèle incomplet », avec
  `AGENTS.md:<ligne>` et `fichier:ligne` de la classe.
- Nominal : un document qui annonce une bibliothèque que le code n'importe pas (il en importe une autre) →
  « divergence d'architecture », avec l'import réel.
- Nominal : un document qui dit une valeur configurable que le code fixe → « valeur codée en dur ».
- Nominal : un chemin cité absent du dépôt → « nom introuvable », avec la recherche vide, même si un fichier
  équivalent existe ailleurs.
- Nominal : un document qui décrit un comportement (commande, option, étape) que le code n'implémente pas →
  « fonction absente », avec la recherche vide.
- Aucune dérive : la ligne « Aucune dérive : … » seule pour ce document, aucune section.
- Aucun document de référence, ou hors dépôt git : le skill le dit et s'arrête, sans agent.
- Aucune dérive dans aucun document : l'en-tête et la ligne « Aucune dérive : … », sans proposition d'envoi.
- Refus : une consigne de comportement d'un `CLAUDE.md` n'est pas vérifiée (R2).
- Refus : un terme de la colonne « À ne pas dire » absent du code n'est pas une dérive ; une cellule « Dans le code »
  « — » non plus.
- Refus : un gabarit sous `templates/` n'est pas lu.
- Nominal : une commande d'un dossier cité par un `AGENTS.md`, que nul document ne mentionne → « logique non
  documentée », avec `fichier:ligne` de la commande et la recherche vide dans les documents.
- Refus : un point d'entrée hors des dossiers cités n'est pas signalé ; un point d'entrée mentionné par un autre
  document de référence non plus.
- Combiné : deux documents qui citent le même dossier → le point d'entrée non documenté apparaît une fois.
- Plafond : 11 documents → le nombre est donné et la session demande avant de lancer ; sans accord, aucun agent.
- Glossaire : un `CONTEXT.md` désigné par `ddd` est lu comme `docs/domaine.md` ; `global/CLAUDE.md` versionné est lu.
- Preuve : une dérive sans preuve ne figure pas au rapport.
- Combiné : deux documents qui dérivent et un sans dérive → deux sections numérotées `D1…` en continu, puis la ligne
  « Aucune dérive » pour le troisième.
- Combiné : un agent sans verdict deux fois et un autre qui rend des dérives → la section du premier dit « non
  lancé » avec la cause, la seconde liste ses dérives.
- Combiné : arbre modifié → l'en-tête le dit, et le code lu est celui de l'arbre.
- Vers le reste à faire : « D2 » → un point ajouté par `todo add` en « Corrections », « doc ou code à aligner » ;
  sans réponse, `docs/reste-a-faire.md` inchangé.
- Lecture seule : après le rapport, `git status --short` est celui d'avant.

Le dépôt n'a pas de test automatique du comportement des skills ni des agents : chaque critère se vérifie à la
lecture du texte, et `test_controls_define_final_verdict_line` fige la ligne `Verdict :`. La recette (étape 6) lance
le skill dans un dépôt d'essai qui contient un `AGENTS.md` avec un champ absent, une bibliothèque remplacée, une
valeur fixée, un chemin disparu, une commande décrite et absente, un script d'un dossier cité que nul document ne
mentionne, une consigne de comportement, un `templates/x/CLAUDE.md` et un glossaire avec une
cellule « — » ; elle lit le rapport contre les critères ci-dessus.

## 5. Filet sur l'existant

Aucun test de caractérisation : les fichiers créés sont neufs, `test_rules.sh` gagne une entrée de liste et deux tests neufs
(un dans `test_skills.sh`) figent les phrases de garde, et
`bash tests/run.sh` reste vert.

## 6. Origine

Point 4 des Features de `docs/reste-a-faire.md`, idée reprise d'EGM (`skills/egm-drift-report`). Ni régression ni
défaut : une amélioration.

Hors périmètre :
- la logique non documentée hors des points d'entrée des dossiers cités (R3) ;
- un rapport écrit dans un fichier (EGM écrit `<date>_DRIFT_REPORT.md`) : la réponse suffit, R9 garde les dérives
  retenues ;
- le lancement automatique (hook, `/pr push`) : la demande dit « à la demande » ;
- la correction des documents ou du code : le rapport ne dit pas qui a raison (R4) ;
- d'autres documents (`README.md`, specs) : la demande cite trois sortes de documents.

## 7. Dette du code touché

Aucune méthode modifiée : deux fichiers neufs, deux tests neufs et une entrée de liste dans
`test_controls_define_final_verdict_line` (11 lignes, sans écart à la grille).
