# Pertinence des retours de review : plan d'implémentation

> **Plan exécuté.** Les règles ont changé depuis, en review et en recette : la règle en vigueur est dans le
> § « Tri des retours » de `global/skills/feature/SKILL.md` et dans la spec, pas dans ce plan.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** chaque retour de review porte une ligne de pertinence (probabilité, impact, coût du correctif), et un cas
limite n'est plus corrigé d'office.

**Architecture:** la règle vit dans le § « Tri des retours » de `global/skills/feature/SKILL.md` ; les autres
fichiers (`pr`, agents) y renvoient ou en recopient la partie qu'ils appliquent. Chaque phrase dont dépend la règle
est figée par un `assert_contains` dans `tests/test_skills.sh`.

**Tech Stack:** Markdown des skills et agents, tests bash (`tests/run.sh`, helpers `assert_contains`).

**Spec:** `docs/superpowers/specs/2026-12-03-pertinence-retours-design.md`

## Découpage en PR

Neuf fichiers touchés hors tests, spec et plan (`feature/SKILL.md`, `pr/comments.md`, `pr/merge.md`, `pr/push.md`,
`pr/review.md`, `agents/feedback-triager.md`, `agents/pr-reviewer.md`, `agents/sdd-final-reviewer.md`,
`docs/domaine.md` déjà commité avec la spec) : une seule PR, une seule story (P1).

## Global Constraints

- Prose Markdown ajoutée : 120 colonnes au plus (`test_branch_respects_rules`) ; tableaux exemptés. Une ligne déjà
  longue ne se réécrit pas : écrire dessous.
- Texte français : Edit/Write seulement, jamais `sed -i`, `python3 -c`, `printf` ni `echo`.
- Les phrases citées entre guillemets dans les tests ci-dessous s'écrivent **à l'identique** (même ponctuation,
  mêmes accents graves), chacune sur une seule ligne.
- Tests ajoutés dans `tests/test_skills.sh` : noms nouveaux, aucun ne redéclare `PR_SKILL_DIR` ni une fonction
  existante (`test_pr_skill_table_matches_files`, `test_pr_action_files_read_with_read`,
  `test_pr_switch_recognizes_fork_checked_out_here`, `test_no_bare_reference_to_pr_action`,
  `test_no_per_command_token`, `test_skills_call_require_token`, `test_quality_grid_cited_by_path`,
  `test_quality_grid_guard_catches_folded_citation`).
- Vérification : `bash tests/run.sh` (plus de 120 s), sortie lue par `grep -v '^PASS'`.
- Commits : gitmoji 📝, `Co-Authored-By: <modèle de l'implémenteur>`, fichier par fichier (`git commit -- <chemins>`),
  jamais `git add -A`.

## Review Focus

- Un point **théorique** à impact **données** : la grille dit « à trancher », jamais « cas limite » (test de la
  tâche 1 sur la ligne de grille).
- Le test de non-régression absent d'un correctif de bug reste bloquant : pertinence **courant**, sous le plafond
  (tâche 1 fige « **courant** (le bug est arrivé) », tâche 3 garde la règle de `review.md`).
- Un retour de faible pertinence sur sa propre PR (boucle `review` → `comments`) : écarté, non corrigé (tâche 2).
- `humanizer-writer` réécrit le `texte` : la ligne de pertinence doit survivre (tâche 3).
- Un écart de fidélité ou de conformité n'est jamais un cas limite ni plafonné (tâches 1 et 3).

## Table de traçabilité

| Exigence (§ spec) | Tâche | Test qui la prouve |
|---|---|---|
| Décisions « Pertinence », critère 1 : ligne, échelles, coût | 1 | `test_triage_rates_relevance` |
| Grille, critères 3, 4, 11 ; faible pertinence = cas limite (critère 2) | 1 | `test_triage_rates_relevance` (lignes de grille) |
| Remarques sans probabilité, critère 12 | 1 | `test_triage_rates_relevance` |
| Test absent, critère 6 | 1 | `test_triage_rates_relevance` |
| Rapport court, critère 10 | 1 | `test_triage_rates_relevance` |
| Point non retenu (définition), critère 8 | 1 | `test_triage_rates_relevance` |
| Point non retenu à `/pr push`, critère 8 | 2 | `test_leftovers_drop_edge_cases` |
| Reliquats de `/pr merge`, `feedback-triager` deux modes, critères 7 et 8 | 2 | `test_leftovers_drop_edge_cases` |
| `comments.md` écarte un cas limite avec réponse, critère 7 ; §7 découpage | 2 | `test_leftovers_drop_edge_cases` |
| Gravité plafonnée, critère 5 (courant avec cassé, `frontend-reviewer` compris : review P1, R2, M4) | 3 | `test_review_remarks_carry_relevance` |
| `pr-reviewer` : ligne en tête du `texte`, `humanizer-writer` la garde, critère 9 | 3 | `test_review_remarks_carry_relevance` |
| Glossaire (`docs/domaine.md`) | — (4) | grep des termes retirés |

Usages vérifiés à l'étape 1b, et ce qu'ils deviennent :

| Fichier | Usage | Devient |
|---|---|---|
| `global/skills/pr/recette.md:30` | renvoie au tri de `feature` | inchangé (suit le § réécrit) |
| `global/skills/bugfix/SKILL.md:36` | trie comme `feature`, gravités « I pour bloquant » | inchangé : le plafond vit dans la définition de « bloquant » (`review.md`, tâche 3) |
| `global/skills/feature/SKILL.md:28` (étape 7) | même correspondance des gravités ; « points non retenus » | correspondance inchangée ; phrase des points non retenus complétée (tâche 1) |
| `global/skills/feature/SKILL.md:25` (étape 5) | « points non retenus en review » | renvoi à la définition (tâche 1) |
| `global/agents/convergence-checker.md:19` | « corrige tout » = recommandations | inchangé |
| `docs/reste-a-faire.md:193,202` | « review non retenue » dans des points existants | inchangés (§3 de la spec : données existantes) |

## Story P1 : le développeur juge chaque retour en une ligne

### Task 1 : § « Tri des retours » de `feature` porte la pertinence et la grille

**Files:**
- Modify: `global/skills/feature/SKILL.md` (§ « Tri des retours », lignes 264-281 ; étape 5, ligne 25 ; étape 7,
  ligne 28 ; tableau « Excuses et réalité »)
- Test: `tests/test_skills.sh`

**Interfaces:**
- Produces : le § « Tri des retours » (définitions Pertinence, grille, cas limite, point non retenu) que les tâches 2
  et 3 citent par son titre.

- [ ] **Step 1 : écrire le test rouge**

`tests/test_skills.sh` (à la fin) :

```bash
test_triage_rates_relevance() {
  local skill tri
  skill="$(cat "$REPO_SRC/global/skills/feature/SKILL.md")"
  tri="$(sed -n '/^## Tri des retours/,/^## Grille qualité/p' "$REPO_SRC/global/skills/feature/SKILL.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$tri" '`Pertinence : <probabilité>, <impact>, correctif <coût> — <quand ça arrive>`'
  assert_contains "$tri" '**courant** (un usage normal y passe)'
  assert_contains "$tri" '**théorique** (aucun usage'
  assert_contains "$tri" '**données** (perte, corruption, fuite, sécurité)'
  assert_contains "$tri" '**trivial** (quelques lignes, ni branche ni test ajoutés)'
  assert_contains "$tri" 'sinon « non vérifié » : d'"'"'impact **données** ou'
  assert_contains "$tri" '**courant** (le bug est arrivé) et n'"'"'est jamais un cas limite'
  assert_contains "$tri" '| **courant** | corriger | corriger | corriger si trivial ou petit, sinon à trancher | corriger si trivial, sinon cas limite |'
  assert_contains "$tri" '| **rare** | corriger | corriger si trivial, sinon à trancher | cas limite | cas limite |'
  assert_contains "$tri" '| **théorique** | à trancher | cas limite | cas limite | cas limite |'
  assert_contains "$tri" 'trivial et dans une fonction que la branche touche, sinon cas limite'
  assert_contains "$tri" "demande n'est jamais un cas limite"
  assert_contains "$tri" 'ne donne que l'"'"'impact'
  assert_contains "$tri" 'même au correctif facile'
  assert_contains "$tri" '**Point non retenu**'
  assert_contains "$tri" 'ni reste à faire ni issue'
  assert_contains "$tri" 'une ligne par point corrigé d'"'"'office (id, pertinence, coût, SHA)'
  assert_contains "$tri" 'sauf cas limite établi'
  assert_not_contains "$tri" '2-3 lignes : impact concret, options, recommandation'
  assert_contains "$skill" '| « Le correctif est facile, je le fais » |'
}
```

- [ ] **Step 2 : lancer le test, constater le rouge**

Run : `bash tests/run.sh 2>&1 | grep -v '^PASS'`
Attendu : `FAIL test_triage_rates_relevance` (première assertion absente).

- [ ] **Step 3 : réécrire le § « Tri des retours »**

`global/skills/feature/SKILL.md`, remplacer tout le § (du titre jusqu'avant `## Grille qualité`) par :

```markdown
## Tri des retours (review, recette, commentaires)

L'utilisateur ne lit que ce qui demande son avis. Avant de rapporter, chaque point est vérifié dans le code (esprit
`superpowers:receiving-code-review` : la review peut se tromper), reçoit sa pertinence, puis est classé dans
`final-review.md`.

**Pertinence** : une ligne par point,
`Pertinence : <probabilité>, <impact>, correctif <coût> — <quand ça arrive>`.
- Probabilité : **courant** (un usage normal y passe), **rare** (cas réel mais peu fréquent),
  **théorique** (aucun usage réel connu n'y mène : entrée que le code ne reçoit pas, état que l'installation ne
  produit pas).
  Elle se juge dans le contexte du projet (utilisateurs, volume, environnement, entrées reçues : CLAUDE.md,
  AGENTS.md, README, spec) : un même chemin peut être courant dans une application publique et rare dans un outil
  interne à un seul utilisateur.
- Impact : **données** (perte, corruption, fuite, sécurité), **cassé** (une fonction ne marche plus), **gêne**
  (contournable, message faux, étape en plus), **cosmétique**.
- Coût : **trivial** (quelques lignes, ni branche ni test ajoutés), **petit** (une branche ou un test, un
  fichier), **lourd** (garde ou mécanisme nouveau, plusieurs fichiers, tests à écrire).
- « Quand ça arrive » : le chemin concret, établi dans le code ; sinon « non vérifié » : d'impact **données** ou
  **cassé**, le point est « à trancher », jamais un cas limite ; d'impact **gêne** ou **cosmétique**, cas limite.
  Il n'est pas **courant** pour la gravité des reviews. Dans la ligne de pertinence,
  « non vérifié » tient lieu de probabilité ; « quand ça arrive » dit ce qui manque (chemin supposé, ou
  reproduction impossible et pourquoi).
- Reproduction : un point **courant** ou d'impact **cassé** cite le test, la commande ou le scénario lancé qui
  montre le défaut ; sans elle, le trieur la lance lui-même s'il le peut sans rien changer à l'arbre, sinon le
  point est « non vérifié ».
  Un point que la grille range déjà en « cas limite » s'en passe : sans reproduction, il ne remonte pas.
  Un défaut qui ne se lance pas (texte d'un skill, comportement d'un agent) s'en passe : le chemin établi suffit.
  Le test de non-régression absent s'en passe aussi.
  L'impact **données** n'exige pas de reproduction : une perte ou une faille ne se rejoue pas toujours sans risque.
- Test absent : la pertinence du défaut qu'il attraperait. Le test de non-régression d'un bug corrigé est
  **courant** (le bug est arrivé) et n'est jamais un cas limite.

| Probabilité ↓ / Impact → | données | cassé | gêne | cosmétique |
|---|---|---|---|---|
| **courant** | corriger | corriger | corriger si trivial ou petit, sinon à trancher | corriger si trivial, sinon cas limite |
| **rare** | corriger | corriger si trivial, sinon à trancher | cas limite | cas limite |
| **théorique** | à trancher | cas limite | cas limite | cas limite |

Remarque sans probabilité (lisibilité, grille qualité, doc) : corriger si le correctif est
trivial et dans une fonction que la branche touche, sinon cas limite. Un écart de fidélité ou de conformité à la
demande n'est jamais un cas limite : il suit les règles des reviews. Sa ligne de pertinence ne donne que l'impact
et le coût. Corriger un cas limite, ou faire un correctif lourd hors des cases « corriger », c'est la surqualité.

- **À corriger** : case « corriger », point confirmé, correctif sans effet sur le comportement ni la portée, une
  seule façon raisonnable de faire. Corrigé d'office, un commit par point ou groupe cohérent, SHA reporté.
- **Écarté** : faux positif, écart imposé par le framework, hors grille, ou **cas limite** (case « cas limite »),
  même au correctif facile. Une ligne de raison, rien à faire.
  <phrase actuelle « Une raison qui s'appuie sur une source … en tête de `final-review.md`. », recopiée telle quelle>
- **À trancher** : case « à trancher », ou case « corriger » dont le correctif change le comportement ou la portée,
  touche la spec, ou laisse plusieurs options qui se valent. Sa ligne de pertinence, puis une ligne : options,
  recommandation.

**Point non retenu** : « à trancher » que l'utilisateur n'a pas retenu, point hors périmètre de la spec ou reliquat ;
jamais un écarté. `/pr push` le reporte au reste à faire avec sa ligne de pertinence ; de faible pertinence (case
« cas limite »), il reste dans `final-review.md` : ni reste à faire ni issue.

Le rapport dans le chat donne chaque « à trancher » en deux lignes (pertinence, puis options et recommandation),
puis une ligne par point corrigé d'office (id, pertinence, coût, SHA) ; les écartés tiennent en une ligne de
décompte avec renvoi au fichier. « Corrige tout » vaut « suis tes recommandations ». Dans le doute entre deux
catégories, « à trancher », sauf cas limite établi.
```

- [ ] **Step 4 : étapes 5 et 7, tableau « Excuses et réalité »**

Étape 5 (ligne 25, ligne de tableau, exemptée des 120 colonnes) : « (les points non retenus en review s'y ajoutent à
`/pr push`) » devient « (les points non retenus en review, définis au § « Tri des retours », s'y ajoutent à
`/pr push`) ».
Étape 7 (ligne 28) : « Les points non retenus restent dans `final-review.md` : `/pr push` les reporte au reste à
faire et en issues » devient « Les points non retenus (§ « Tri des retours ») restent dans `final-review.md` :
`/pr push` les reporte au reste à faire et en issues, sauf ceux de faible pertinence ».
Tableau « Excuses et réalité », après la ligne « Je rapporte tous les points, l'utilisateur triera » :

```markdown
| « Le correctif est facile, je le fais » | Facile ou non, un cas limite est écarté : le corriger, c'est la surqualité. |
```

- [ ] **Step 5 : vert**

Run : `bash tests/run.sh 2>&1 | grep -v '^PASS'`
Attendu : aucune ligne `FAIL`, shellcheck propre.

- [ ] **Step 6 : commit**

```bash
git commit -m "📝 feature: le tri des retours évalue la pertinence de chaque point

Co-Authored-By: <modèle de l'implémenteur>" -- global/skills/feature/SKILL.md tests/test_skills.sh
```

### Task 2 : `comments`, `push`, `merge` et `feedback-triager` écartent les cas limites

**Files:**
- Modify: `global/skills/pr/comments.md` (étape 2, lignes 37-49), `global/skills/pr/push.md` (étape 2, lignes
  34-37), `global/skills/pr/merge.md` (étape 1, lignes 7-11), `global/agents/feedback-triager.md` (§ « Classer » et
  « Réponse »)
- Test: `tests/test_skills.sh`

**Interfaces:**
- Consumes : § « Tri des retours » de la tâche 1 (grille, cas limite, point non retenu), cité par son titre.

- [ ] **Step 1 : écrire le test rouge**

`tests/test_skills.sh` (à la fin) :

```bash
test_leftovers_drop_edge_cases() {
  local comments push merge triager
  comments="$(sed -n '/^2\. Pour chaque retour/,/^3\. /p' "$PR_SKILL_DIR/comments.md")"
  push="$(cat "$PR_SKILL_DIR/push.md")"
  merge="$(cat "$PR_SKILL_DIR/merge.md")"
  triager="$(cat "$REPO_SRC/global/agents/feedback-triager.md")"
  assert_contains "$comments" 'sur sa propre PR comme sur celle d'"'"'un autre'
  assert_contains "$comments" 'écarté « cas limite », non corrigé'
  assert_contains "$comments" 'réponse proposée qui cite sa ligne de pertinence'
  assert_contains "$push" 'avec leur ligne de pertinence'
  assert_contains "$push" 'point non retenu de faible pertinence ne va ni au reste à faire ni en issue'
  assert_contains "$merge" 'reliquat de faible pertinence (cas limite) → ni fait ni reporté'
  assert_contains "$triager" '| reliquats | **cas limite** |'
  assert_contains "$triager" '| id | Classe | Pertinence | Preuve |'
  assert_contains "$triager" 'à trancher (cas limite compris) avec sa pertinence'
  assert_contains "$triager" 'sauf cas limite établi'
  assert_not_contains "$triager" 'à trancher : impact, options, recommandation |'
}
```

- [ ] **Step 2 : rouge**

Run : `bash tests/run.sh 2>&1 | grep -v '^PASS'`
Attendu : `FAIL test_leftovers_drop_edge_cases`.

- [ ] **Step 3 : `comments.md`, étape 2**

Découper la phrase du tri (« Tri : « à corriger » → corrigé … rien n'est corrigé avant l'accord. ») en une puce par
classe, sens inchangé, et ajouter à la puce « écarté » :
« Un retour de faible pertinence (case « cas limite » du tri de `feature`), sur sa propre PR comme sur celle d'un
autre, est écarté « cas limite », non corrigé, avec une réponse proposée qui cite sa ligne de pertinence. »
Les puces « à trancher » reçoivent « sa ligne de pertinence, puis options et recommandation ».

- [ ] **Step 4 : `push.md`, étape 2**

« points non retenus de `final-review.md`, avec leur origine) » devient « points non retenus de `final-review.md`
(définis dans `feature`, « Tri des retours »), avec leur origine et avec leur ligne de pertinence) » ; ajouter après
la phrase qui finit par « reçoit la mention « reste à faire ». » :
« Un point non retenu de faible pertinence ne va ni au reste à faire ni en issue : il reste dans `final-review.md`. »
(le fragment « point non retenu de faible pertinence ne va ni au reste à faire ni en issue » sur une seule ligne).

- [ ] **Step 5 : `merge.md`, étape 1**

« sinon → reste à faire, avec sa raison en une ligne. » devient « sinon → reste à faire, avec sa raison en une ligne
et sa ligne de pertinence ; reliquat de faible pertinence (cas limite) → ni fait ni reporté, compté au rapport. »

- [ ] **Step 6 : `feedback-triager.md`**

Tableau « Classer » : la ligne `retours` « écarté » finit par « , ou cas limite (case « cas limite » de la grille) » ;
ajouter la ligne :

```markdown
| reliquats | **cas limite** | case « cas limite » de la grille : ni fait ni reporté |
```

`description` (frontmatter) : « … classe chaque point à corriger / écarté / à trancher » devient « … classe chaque
point à corriger / écarté / à trancher (cas limite compris) avec sa pertinence ». Règle de doute (« Dans le doute
entre deux classes : à trancher (ou reste à faire). ») : ajouter « , sauf cas limite établi » avant le point.
Ajouter sous le tableau : « Chaque point reçoit sa ligne de pertinence (grille et échelles du § « Tri des
retours »), dans les deux modes. »
Tableau « Réponse » :

```markdown
| id | Classe | Pertinence | Preuve | Correction envisagée ou raison |
|---|---|---|---|---|
| … | … | `Pertinence : …` | `fichier:ligne` | à corriger : quoi, où (toutes les occurrences) ; écarté : raison et source citée ; à trancher : options, recommandation |
```

- [ ] **Step 7 : vert, puis commit**

Run : `bash tests/run.sh 2>&1 | grep -v '^PASS'` — aucune ligne `FAIL`.

```bash
git commit -m "📝 pr: comments, push et merge écartent les retours de faible pertinence

Co-Authored-By: <modèle de l'implémenteur>" -- global/skills/pr/comments.md global/skills/pr/push.md global/skills/pr/merge.md global/agents/feedback-triager.md tests/test_skills.sh
```

### Task 3 : remarques de `/pr review` et gravités plafonnées

**Files:**
- Modify: `global/agents/pr-reviewer.md` (§ grille et « Réponse », lignes 40-56), `global/skills/pr/review.md`
  (étape 2, lignes 43-46 et 74-76 ; étape 4, lignes 85-88), `global/agents/sdd-final-reviewer.md` (§3, lignes 61-63)
- Test: `tests/test_skills.sh`

**Interfaces:**
- Consumes : § « Tri des retours » de la tâche 1 (échelles), cité par son titre.

- [ ] **Step 1 : écrire le test rouge**

`tests/test_skills.sh` (à la fin) :

```bash
test_review_remarks_carry_relevance() {
  local review reviewer final
  review="$(cat "$PR_SKILL_DIR/review.md")"
  reviewer="$(cat "$REPO_SRC/global/agents/pr-reviewer.md")"
  final="$(cat "$REPO_SRC/global/agents/sdd-final-reviewer.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$reviewer" '`texte` commence par sa ligne de pertinence'
  assert_contains "$review" '« bloquant » exige un impact **données**, une probabilité **courant** avec un impact **cassé**,'
  assert_contains "$reviewer" '« bloquant » exige un impact **données**, une probabilité **courant** avec un impact **cassé**,'
  assert_contains "$review" 'la ligne de pertinence'
  assert_contains "$final" 'C ou I exigent un impact **données**, une probabilité **courant** avec un impact **cassé**,'
}
```

- [ ] **Step 2 : rouge**

Run : `bash tests/run.sh 2>&1 | grep -v '^PASS'`
Attendu : `FAIL test_review_remarks_carry_relevance`.

- [ ] **Step 3 : `review.md`**

Étape 2, après « Pas de remarque de goût sans règle du projet derrière. » :
« Gravité plafonnée par la pertinence (`feature`, « Tri des retours ») : « bloquant » exige un impact
**données**, une probabilité **courant** avec un impact **cassé**, ou un écart de conformité à la demande ; sinon
non-bloquant. Le test de non-régression absent d'un correctif reste bloquant. » Le fragment « « bloquant » exige …
**cassé**, » tient sur une seule ligne, ici comme dans `pr-reviewer.md`.
Même étape, phrase « `texte` est exhaustif, car … : problème et preuve » : « : ligne de pertinence, problème et
preuve ».
Étape 4, « qui garde tels quels le gitmoji, le préfixe de gravité (l'`APPROVE` en dépend) et les identifiants »
devient « … le préfixe de gravité (l'`APPROVE` en dépend), la ligne de pertinence et les identifiants ».

- [ ] **Step 4 : `pr-reviewer.md`**

Après « Pas de remarque de goût sans règle du projet derrière. » (fin du § grille), la même phrase de plafond que
`review.md`. § « Réponse », point 1, avant « L'auteur le passe souvent tel quel » : « `texte` commence par sa ligne
de pertinence (`Pertinence : <probabilité>, <impact>, correctif <coût> — <quand ça arrive>`, échelles du § « Tri des
retours » de `~/.claude/skills/feature/SKILL.md`), puis reste exhaustif. »

- [ ] **Step 5 : `sdd-final-reviewer.md`, §3**

Après « question → **M** rédigé en question. » : « C ou I exigent une probabilité **courant**, un impact
**données**, ou un écart de fidélité (§1) ; sinon **M** (échelles du § « Tri des retours » de
`~/.claude/skills/feature/SKILL.md`). » Fragment « C ou I exigent … écart de fidélité » sur une seule ligne.

- [ ] **Step 6 : vert, puis commit**

Run : `bash tests/run.sh 2>&1 | grep -v '^PASS'` — aucune ligne `FAIL`.

```bash
git commit -m "📝 review: chaque remarque porte sa pertinence, la gravité se plafonne

Co-Authored-By: <modèle de l'implémenteur>" -- global/skills/pr/review.md global/agents/pr-reviewer.md global/agents/sdd-final-reviewer.md tests/test_skills.sh
```

### Task 4 : glossaire et grep des termes retirés

**Files:**
- Modify (si le grep trouve une copie) : `docs/domaine.md`, ou le fichier qui garde l'ancienne phrase

- [ ] **Step 1 : grep des anciennes formulations**

```bash
git grep -nF "2-3 lignes : impact concret, options, recommandation" -- . ':!docs/superpowers'
git grep -nF "à trancher : impact, options, recommandation" -- . ':!docs/superpowers'
git grep -nF "qu'un usage réel n'atteint que rarement ou jamais" -- . ':!docs/superpowers'
```

Attendu : aucune sortie. Une copie trouvée → l'aligner sur la nouvelle formulation, commit 📝.

- [ ] **Step 2 : glossaire**

`docs/domaine.md` : les lignes Pertinence, Cas limite, Surqualité, Point non retenu (commitées avec la spec) disent
la même chose que le § « Tri des retours » (trois échelles, cas limite = case « cas limite » de la grille, point
non retenu jamais écarté ; de faible pertinence, ni reste à faire ni issue). Écart → aligner, commit 📝
`docs/domaine.md` seul.
