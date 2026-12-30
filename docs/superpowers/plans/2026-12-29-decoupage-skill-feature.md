# Skill `feature` : un fichier par moment du cycle — plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `global/skills/feature/SKILL.md` passe de 57 Ko à 14 000 octets au plus ; chaque moment du cycle a son
fichier,
lu quand il commence.

**Architecture:** déplacement de texte mot à mot vers six fichiers, plus un cycle bref avec une colonne « Lire ». Seuls
changent les renvois listés ici. Des tests bash gardent la colonne alignée sur les fichiers, la taille et les renvois.

**Tech Stack:** Markdown, bash (`tests/run.sh`, shellcheck), un script Python jetable.

**Spec:** `docs/superpowers/specs/2026-12-29-decoupage-skill-feature-design.md`

## Découpage en PR

Une seule PR, une seule story (P1). Fichiers touchés hors tests, spec et plan : 7 dans `feature/`, 8 agents, `bugfix`,
`ddd`, 6 dans `pr/`, `docs/domaine.md`, `docs/reste-a-faire.md` = 25. C'est au-delà de 15, mais 18 d'entre eux ne
changent que d'un renvoi, faux dès que le texte bouge : les séparer livrerait des renvois cassés.

## Global Constraints

- Texte déplacé mot à mot. Permis : retours à la ligne, cellule de tableau devenue section, renvois du tableau de la
  tâche 1. Toute autre phrase modifiée est nommée dans le rapport.
- `SKILL.md` : 14 000 octets au plus. Chaque fichier de `global/skills/feature/` : 200 lignes au plus.
- Lignes Markdown ajoutées : 120 colonnes au plus, comptées en caractères (tableaux exclus). Recouper par script
  (`textwrap`, `break_long_words=False`, `break_on_hyphens=False`), jamais à la main.
- Source du déplacement : `git show b548eff:global/skills/feature/SKILL.md`. Les numéros de ligne ci-dessous sont les
  siens.
- Commiter fichier par fichier (`git add <fichier>`), jamais `git add -A`.
- `git commit` et `bash tests/run.sh` partent seuls dans leur message, sans autre appel Bash.
- Arbre de travail : ce worktree. Ne rien écrire dans le dépôt principal ni dans `~/.claude`.

## Review Focus

1. Règle perdue ou en double au déplacement : comparaison phrase à phrase (tâche 1, étape 5).
2. Agent qui suit un renvoi vers une section partie de `SKILL.md` : `test_feature_no_stale_reference` (tâche 2).
3. Assertion négative qui passe à vide parce qu'elle lit le mauvais fichier : elle lit tout le dossier (tâche 1).
4. Fichier d'étape ajouté plus tard sans être nommé dans le cycle : `test_feature_cycle_matches_files` (tâche 1).
5. Session relancée après un `/clear` qui agit sans lire son fichier : recette à blanc (étape 6 du cycle).

## Traçabilité

| Spec | Tâche | Preuve |
|---|---|---|
| R1 fichiers, excuses et signaux | 1 | `test_feature_cycle_matches_files`, comparaison phrase à phrase |
| R2 `SKILL.md`, colonne « Lire », `Read`, fichier introuvable | 1 | `test_feature_skill_stays_short`, `test_feature_cycle_matches_files`, `test_feature_step_files_read_with_read` |
| R3 renvois dans `feature` | 1 | `test_feature_internal_references_name_their_file` |
| R3 renvois hors de `feature` | 2 | `test_feature_no_stale_reference` |
| R2 invariant `Read`, R3 `docs/domaine.md` | 3 | rouge attendu : aucun (doc) |
| R4 convergence et amendement qui font relire `plan.md` ou `conception.md` | 1 | `test_feature_internal_references_name_their_file` |
| R5 installation | — | rien à faire : le lien vise le dossier (`readlink ~/.claude/skills/feature`) |
| R6 impact « données » | 4 | `test_triage_rates_relevance` |
| R7 recette à blanc d'un skill découpé | leçons, avant le merge | rouge attendu : aucun (doc) |
| § 4 recettes à blanc et réelle | étape 6 du cycle | `recette.md` du dossier de suivi |
| § 5 filet | 1 | assertions existantes, phrases inchangées, chemins mis à jour ; `test_end_reviews_get_effort_only_from_frontmatter` lit aussi une phrase sur plusieurs lignes |

### Task 1: Découper `SKILL.md`

**Files:**
- Create: `global/skills/feature/{conception,plan,execution,reviews,tri,report}.md`
- Modify: `global/skills/feature/SKILL.md`
- Test: `tests/helpers.sh`, `tests/test_skills.sh`, `tests/test_rules.sh`, `tests/test_livraison_auto.sh`

**Interfaces:**
- Produces: les six fichiers et, dans `SKILL.md`, les titres `### Contrôle sans verdict`, `### Interdits des agents de
  contrôle`, `### Interface : skill impeccable`, `### Grep de vérification`, que la tâche 2 cite. Fonctions de test
  `flat <fichier>` et `feature_all`, dans `tests/helpers.sh`, chargé par `tests/run.sh` avant chaque test.

- [ ] **Étape 1 : écrire les tests**

`tests/helpers.sh` :

```bash
FEATURE_DIR="$REPO_SRC/global/skills/feature"

# Texte sur une ligne : une phrase recoupée à 120 colonnes reste trouvable.
flat() { tr -s '\n ' ' ' <"$1"; }
feature_all() { cat "$FEATURE_DIR"/*.md | tr -s '\n ' ' '; }
```

`tests/test_skills.sh` :

```bash
test_feature_cycle_matches_files() {
  local listed files
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  listed="$(grep -E '^\| [0-9]+b? \||^`/feature report` →' "$FEATURE_DIR/SKILL.md" | sed 's/.*| \([^|]*\) |$/\1/' |
    grep -oE '`[a-z]+\.md`' | tr -d '`' | sort -u)"
  files="$(find "$FEATURE_DIR" -maxdepth 1 -name '*.md' ! -name SKILL.md -printf '%f\n' | sort)"
  assert_eq "$listed" "$files" "colonne « Lire » et fichiers du dossier"
}

test_feature_skill_stays_short() {
  local f
  (( $(wc -c <"$FEATURE_DIR/SKILL.md") <= 14000 )) || fail "feature/SKILL.md dépasse 14 000 octets"
  for f in "$FEATURE_DIR"/*.md; do
    (( $(wc -l <"$f") <= 200 )) || fail "$f dépasse 200 lignes"
  done
}

# shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
test_feature_step_files_read_with_read() {
  local t; t="$(flat "$FEATURE_DIR/SKILL.md")"
  assert_contains "$t" 'se lit en entier, par `Read`, jamais par `cat`, avant sa première action'
  assert_contains "$t" 'relire celui de l'"'"'étape en cours, jamais agir de mémoire'
  assert_contains "$t" 'Fichier introuvable → le dire et s'"'"'arrêter.'
}

# shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
test_feature_internal_references_name_their_file() {
  assert_contains "$(flat "$FEATURE_DIR/execution.md")" 'Avant d'"'"'écrire ces tâches, relire `plan.md`.'
  assert_contains "$(flat "$FEATURE_DIR/execution.md")" 'Avant d'"'"'amender, relire `conception.md` (spec) ou `plan.md` (plan).'
  assert_contains "$(flat "$FEATURE_DIR/reviews.md")" 'avant d'"'"'amender, relire `conception.md` (spec) ou `plan.md` (plan).'
  assert_contains "$(flat "$FEATURE_DIR/report.md")" 'du dossier de suivi (`~/.claude/skills/pr/SKILL.md`, « Dossier de suivi »)'
  assert_contains "$(flat "$FEATURE_DIR/reviews.md")" '**trier les points** (`tri.md`)'
  assert_contains "$(flat "$FEATURE_DIR/reviews.md")" 'est coupé (`~/.claude/skills/feature/SKILL.md`, « Contrôle sans verdict »)'
  # Session relancée par « corrige … » : elle ne lit pas execution.md, où vit la règle de la recette relancée.
  assert_contains "$(flat "$FEATURE_DIR/reviews.md")" 'Skill ou agent modifié : après les correctifs, relancer la recette sur le texte final, avant `/pr push` (`execution.md`, étape 6).'
  assert_contains "$(flat "$FEATURE_DIR/reviews.md")" 'y compris après un `/clear` : relire `final-review.md`)'
  assert_contains "$(flat "$FEATURE_DIR/reviews.md")" 'Avant de corriger, relire `execution.md` (« Règles de l'"'"'exécution »).'
  assert_contains "$(flat "$FEATURE_DIR/execution.md")" 'Écart trouvé par la recette : lire `tri.md` avant de le classer.'
  assert_contains "$(flat "$FEATURE_DIR/plan.md")" 'relire `conception.md`, « Validation fonctionnelle », avant de la lancer'
  assert_contains "$(flat "$FEATURE_DIR/SKILL.md")" '(liste du § « Dosage des reviews » de `reviews.md`)'
}
```

- [ ] **Étape 2 : constater le rouge** — `bash tests/run.sh test_skills`. Attendu : les quatre tests `test_feature_*`
  échouent (fichiers absents, 57 486 octets), les autres passent.

- [ ] **Étape 3 : déplacer le texte** selon ce tableau. Une cellule du cycle devient une section `## Étape <n> — <nom>`,
  en paragraphes ; les titres en gras (« **Spec** — ») restent. Chaque fichier commence par `# Feature : <moment>`.

| Fichier | Lignes de l'ancien `SKILL.md` | Excuses (lignes) | Signaux |
|---|---|---|---|
| `conception.md` | 20, 21, 70-104, 152-167 | 421, 424-431 | — |
| `plan.md` | 22, 23, 106-134 (jusqu'à « recopient. »), 144-150 (dès « Les tâches s'enchaînent »), 169-178 (sans « chaque suivante… restantes) ») | 414, 420, 422, 423 | 442, 443 |
| `execution.md` | 24 (sans « Agents `sdd-implementer`… à l'appel). »), 25-27, 175-177 (« chaque suivante… restantes) »), 178-184 (dès « Chaque PR »), 186-199 (jusqu'à « fichier nouveau). »), 201-204 (jusqu'à « avant le contrôle. ») | 416-419, 432, 433 | 444 |
| `reviews.md` | 28, 250-252, 254-313 | 415, 434, 438 | — |
| `tri.md` | 315-403 | 435-437 | — |
| `report.md` | 35-63 | — | — |
| `SKILL.md` | 1-14, 31-33, 65-68, 29 (section « Étape 8 — Livraison »), puis « À toutes les étapes » : 24 (« Agents `sdd-implementer`… à l'appel). »), 134-144 (« Tout grep… en tient lieu. »), 199-200 (« Avant tout commit… le dire. »), 204-207 (« Le brief des agents de contrôle… dans sa réponse. »), 208-224, 226-248, 405-408 | — | — |

  La phrase des lignes 174-177 se coupe en deux : `plan.md` garde « En PR multiples, la première porte spec, plan,
  tâches
  communes et P1. », `execution.md` reçoit « En PR multiples, chaque PR suivante part de `main`… ».

  Texte neuf de `SKILL.md`, sous `## Le cycle` :

```markdown
Le fichier d'une étape se lit en entier, par `Read`, jamais par `cat`, avant sa première action, à côté de ce
`SKILL.md`, et une ligne le dit (« Lu : `plan.md` »). Reprise après un `/clear` ou une compaction : relire celui de
l'étape en cours, jamais agir de mémoire. Fichier introuvable → le dire et s'arrêter.

| # | Étape | En bref | Lire |
|---|---|---|---|
| 1 | Conception | `ddd`, puis `superpowers:brainstorming` → spec, validée puis approuvée dans Plannotator | `conception.md` |
| 1b | Passage au plan | Dès l'approbation, sans demander : annotations appliquées, portée et usages vérifiés dans le code | `conception.md` |
| 2 | Plan | `superpowers:writing-plans` → plan avec table de traçabilité, validé puis approuvé dans Plannotator | `plan.md` |
| 3 | `/clear` | S'arrêter et donner la commande de relance `/feature implémente @<chemin du plan>` | `plan.md` |
| 4 | Exécution | `superpowers:subagent-driven-development` : un implémenteur puis un contrôle par tâche | `execution.md` |
| 5 | Vérification | Suite complète et analyse statique, sortie lue ; reste à faire à jour | `execution.md` |
| 5b | Convergence | `convergence-checker` confronte le code à la spec et au plan | `execution.md` |
| 6 | Recette | Celle que prévoit le plan, jouée avant les reviews | `execution.md` |
| 7 | Reviews | Automatiques, puis tri, correctifs et leçons ; « corrige 1 et M3 » reprend ici | `reviews.md`, `tri.md` |
| 8 | Livraison | Skill `pr` | ci-dessous |

`/feature report` → lire `report.md`, seul.
```

  Le motif du test lit la dernière cellule d'une ligne du tableau, et la ligne `/feature report` entière.

- [ ] **Étape 4 : mettre à jour les renvois internes**

| Fichier | Ancien | Nouveau |
|---|---|---|
| `plan.md` | « validation fonctionnelle du plan (ci-dessous) » | « validation fonctionnelle du plan (relire `conception.md`, « Validation fonctionnelle », avant de la lancer) » |
| `execution.md`, étape 5 | « définis au § « Tri des retours » » | « définis dans `tri.md` » |
| `execution.md`, étape 5b | « numérotation du plan (étape 2) », « (voir **Plan**) » | « (`plan.md`, étape 2) », « (voir **Plan** dans `plan.md`) » |
| `execution.md`, étape 5b | — | ajouter « Avant d'écrire ces tâches, relire `plan.md`. » après « rouge attendu : aucun (doc) » à la place du test. » |
| `execution.md`, étape 4 | — | ajouter « Avant d'amender, relire `conception.md` (spec) ou `plan.md` (plan). » après « se reporte dans la spec, dans le même commit. » |
| `reviews.md`, étape 7 | « **trier les points** (ci-dessous) » | « **trier les points** (`tri.md`) » |
| `reviews.md`, étape 7 | « le § « Tri des retours » », « (§ « Tri des retours ») » | « `tri.md` », « (`tri.md`) » |
| `reviews.md`, étape 7 | « réponse des agents (« Exécution ») » | « (`~/.claude/skills/feature/SKILL.md`, « Interdits des agents de contrôle ») » |
| `reviews.md`, « Review finale » | « voir **Plan** » (deux fois) | « voir **Plan** dans `plan.md` » |
| `reviews.md`, « Dosage » | « dangers inconnus, comme plus haut » | « dangers inconnus (`~/.claude/skills/feature/SKILL.md`, « Contrôle sans verdict ») » |
| `reviews.md`, « Dosage » | « du § « Gravité des reviews » » | « du § « Gravité des reviews » de `tri.md` » |
| `reviews.md`, « Dosage » | « est coupé (« Exécution ») » | « est coupé (`~/.claude/skills/feature/SKILL.md`, « Contrôle sans verdict ») » |
| `reviews.md`, étape 7 | « relire ce fichier » | « relire `final-review.md` » |
| `reviews.md`, étape 7 | — | ajouter « Avant de corriger, relire `execution.md` (« Règles de l'exécution »). » après « chaque point corrigé y reçoit son SHA. » |
| `reviews.md`, étape 7 | — | ajouter « Skill ou agent modifié : après les correctifs, relancer la recette sur le texte final, avant `/pr push` (`execution.md`, étape 6). » |
| `reviews.md`, étape 7 | — | ajouter « avant d'amender, relire `conception.md` (spec) ou `plan.md` (plan) » |
| `execution.md`, étape 6 | — | ajouter « Écart trouvé par la recette : lire `tri.md` avant de le classer. » |
| `execution.md`, étape 6 | — | ajouter « Skill découpé en fichiers : une situation par moment, reprise après `/clear` comprise, avec les fichiers lus. » (R7) |
| `report.md` | « du dossier de suivi » | « du dossier de suivi (`~/.claude/skills/pr/SKILL.md`, « Dossier de suivi ») » |
| `SKILL.md`, « Interface » | « (liste du § « Dosage des reviews ») », « l'audit du « Dosage des reviews » » | les mêmes, suivis de « de `reviews.md` » |

- [ ] **Étape 5 : comparer phrase à phrase.** Écrire ce script dans le scratchpad, hors du dépôt, et le lancer depuis la
  racine du worktree :

```python
import pathlib, re, subprocess
SRC = "b548eff:global/skills/feature/SKILL.md"
norm = lambda t: re.sub(r"\s+", " ", re.sub(r"(?m)^[|>#\s-]+|[|]", " ", t))
old = subprocess.run(["git", "show", SRC], capture_output=True, text=True, check=True).stdout
new = {p.name: norm(p.read_text()) for p in pathlib.Path("global/skills/feature").glob("*.md")}
for s in filter(lambda s: len(s) > 0, map(str.strip, re.split(r"(?<=[.;:!?])\s", norm(old)))):
    hits = [n for n, t in new.items() for _ in range(t.count(s))]
    if len(hits) != norm(old).count(s):
        print(len(hits), hits, s[:160])
```

  Attendu : les phrases du tableau de l'étape 4, la phrase coupée (l. 174-177) et les fragments à cheval sur deux
  cellules de l'ancien cycle (l. 18-31, 11 lignes au plus) ; pour chacun, vérifier que ses deux moitiés sont présentes.
  Toute autre ligne est une perte ou un doublon à corriger. Copier la sortie dans le rapport.

- [ ] **Étape 6 : viser les nouveaux fichiers dans les tests existants**, sans changer aucune phrase attendue. Lire par
  `flat` quand la phrase est recoupée.

| Test | Lit désormais |
|---|---|
| `test_conflict_check_before_reviews` | `reviews.md` pour `$feature` |
| `test_triage_asks_only_on_spec_decision` | `tri.md` pour l'assertion positive, `feature_all` pour `touche la spec` |
| `test_triage_rates_relevance` | `$tri` : `tri.md` entier ; `dossier de specs…` : `conception.md` ; `Le correctif est facile` : `tri.md` ; les `assert_not_contains "$tri"` : `feature_all` |
| `test_leftovers_drop_edge_cases`, `test_review_remarks_carry_relevance` | `tri.md` |
| `test_impeccable_audit_has_verdict_line` | `reviews.md` |
| `test_recette_rules_in_feature_and_bugfix` | `execution.md` pour `feature`, `SKILL.md` pour `bugfix` |
| `test_livraison_auto_feature_bugfix_point_to_push` | `SKILL.md` ; l'assertion négative : tous les `.md` du dossier |
| `test_impeccable_reaches_ui_edits_and_audits` | craft-floor, `context` une fois, condition projet : `SKILL.md` ; fichiers de rendu, `context` se lance, `detect` : `reviews.md` |
| `test_end_reviews_get_effort_only_from_frontmatter` | `general-purpose` : `reviews.md` ; « l'effort, jamais » : `SKILL.md` ; effort passé à une review, phrase sur plusieurs lignes : tous les `.md` du dossier |
| `test_implementer_opus_for_delicate_tasks` | `execution.md` ; la ligne `**Modèle :** Opus` : `plan.md` |
| `test_doc_task_marker_shared` | `plan.md` et `execution.md` au lieu de `SKILL.md` |

- [ ] **Étape 7 : constater le vert** — `bash tests/run.sh test_skills`, puis `test_rules`, puis `test_livraison_auto`.
  Attendu : 0 échec. Preuve de l'assertion négative : ajouter « touche la spec » à la fin de `report.md`,
  `test_triage_asks_only_on_spec_decision` échoue ; retirer la ligne par l'édition inverse.

- [ ] **Étape 8 : commiter** les sept fichiers de `global/skills/feature/` et les quatre fichiers de test, un `git add`
  par fichier :

```text
♻️ feature: Lire un fichier par moment du cycle

Co-Authored-By: <modèle de l'implémenteur>
```

### Task 2: Mettre à jour les renvois des autres skills et agents

**Files:**
- Modify:
`global/agents/{convergence-checker,feedback-triager,frontend-reviewer,pr-reviewer,sdd-final-reviewer,sdd-implementer,sdd-task-reviewer,spec-yagni-checker}.md`
- Modify: `global/skills/bugfix/SKILL.md`, `global/skills/ddd/SKILL.md`,
  `global/skills/pr/{SKILL,comments,merge,push,recette,review}.md`
- Test: `tests/test_skills.sh`, commentaires et message de `tests/test_rules.sh` (l. 175, 187, 201)

**Interfaces:**
- Consumes: les titres et fichiers de la tâche 1.

- [ ] **Étape 1 : écrire le test**

```bash
# Une section partie de feature/SKILL.md se cite par le chemin de son fichier, sinon le lecteur ne la trouve pas.
# shortcut: un renvoi coupé par un retour à la ligne échappe au test, à revoir si un cas réel le demande.
test_feature_no_stale_reference() {
  local hits
  # shellcheck disable=SC2016 # motif de grep, accents graves littéraux
  hits="$(git -C "$REPO_SRC" grep -nE \
    '`feature`?[^|`]{0,12}« ?(Exécution|Tri des retours|Dosage des reviews)|(Tri des retours|Dosage des reviews) ?»[^|]{0,8}`(~/\.claude/skills/)?feature(/SKILL\.md)?`|feature \(« Exécution' \
    -- global tests docs/domaine.md ':!tests/test_skills.sh' || true)"
  assert_eq "$hits" "" "renvoi vers une section partie de feature/SKILL.md"
}
```

- [ ] **Étape 2 : constater le rouge** — `bash tests/run.sh test_skills`. Attendu : `test_feature_no_stale_reference`
  échoue et cite entre autres `feedback-triager.md:35`, `convergence-checker.md:73` et `docs/domaine.md:251`. Retirer
  `docs/domaine.md` du pathspec pour cette tâche ; la tâche 3 l'y remet.

- [ ] **Étape 3 : remplacer**

| Fichiers | Ancien | Nouveau |
|---|---|---|
| `feedback-triager`, `frontend-reviewer`, `pr-reviewer`, `sdd-final-reviewer`, `pr/review.md` | « Tri des retours » de `~/.claude/skills/feature/SKILL.md` | « Tri des retours » de `~/.claude/skills/feature/tri.md` |
| `bugfix` (étape 8, deux fois ; rapport), `pr/{comments,merge,push,recette}.md` | `feature` (« Tri des retours ») et variantes | même tournure, avec `~/.claude/skills/feature/tri.md` à la place de `feature` |
| `bugfix` étape 8 (deux fois), `pr/SKILL.md`, `sdd-implementer`, description de `frontend-reviewer` | `feature`, « Dosage des reviews » | `~/.claude/skills/feature/reviews.md`, « Dosage des reviews » |
| `convergence-checker`, `frontend-reviewer`, `sdd-final-reviewer`, `sdd-task-reviewer`, `spec-yagni-checker`, `ddd`, `bugfix` (paragraphe « sans verdict »), `tests/test_rules.sh` | `feature`, « Exécution » | `feature`, « Contrôle sans verdict » |
| `bugfix` étape 8 | « comme dans `feature`, « Exécution » » (le contrôleur écrit les fichiers) | « comme dans `feature`, « Interdits des agents de contrôle » » |
| `bugfix` étape 5 | « comme dans `feature` (**Plan** : grep des termes retirés et relecture… » | « comme dans `~/.claude/skills/feature/plan.md` (**Plan** : grep des termes retirés, « Grep de vérification » de `feature`, et relecture… » |

  Inchangés : `feature` (« Interface »), « tri de `feature` », les numéros d'étape. Une phrase citée par un test garde
  sa
  forme ou le test change dans ce commit.

- [ ] **Étape 4 : constater le vert** — `bash tests/run.sh test_skills`, puis `test_rules`. Attendu : 0 échec. Relire
  chaque renvoi coupé par un retour à la ligne (dont `bugfix/SKILL.md:41`), aucun ne doit rester à corriger :

```bash
git grep -nE 'Tri des$|Dosage des$|(Tri des retours|Dosage des reviews) » de$|« Exécution' -- global
```

- [ ] **Étape 5 : commiter**, un `git add` par fichier :

```text
📝 skills: Citer les sections de `feature` par leur fichier

Co-Authored-By: <modèle de l'implémenteur>
```

### Task 3: Mettre à jour le glossaire et le reste à faire

Implémente : —. Rouge attendu : aucun (doc).

**Files:**
- Modify: `docs/domaine.md` (l. 91, 234-235, 243, 251, 253, 281-283), `docs/reste-a-faire.md` (l. 155, 158)
- Test: `tests/test_skills.sh` (pathspec de `test_feature_no_stale_reference`)

- [ ] **Étape 1 : remplacer**

| Ligne | Nouveau |
|---|---|
| 91, 251, 253 | § « Tri des retours » de `~/.claude/skills/feature/tri.md` |
| 234-235 | `global/skills/feature/SKILL.md` (§ « Contrôle sans verdict »), `conception.md` (§ « Validation fonctionnelle », étapes 1 et 1b), `plan.md` (étape 2), `execution.md`, `reviews.md` |
| 243 | § « Validation fonctionnelle » de `conception.md` |
| 281-283 | « un fichier d'action du skill `pr` (lu via sa table « Actions à fichier ») ou un fichier d'étape du skill `feature` (colonne « Lire » de son cycle) se lit par `Read`, jamais par `cat` » |
| `docs/reste-a-faire.md`, 155 et 158 | « Dosage des reviews » de `~/.claude/skills/feature/reviews.md` |

- [ ] **Étape 2 : remettre `docs/domaine.md` dans le pathspec du test, puis relire** le contexte « Conception de
  feature » en entier contre les nouveaux fichiers. `bash tests/run.sh test_skills` : 0 échec.

- [ ] **Étape 3 : commiter** les trois fichiers :

```text
📝 domaine: Situer les sections de `feature` dans leurs fichiers

Co-Authored-By: <modèle de l'implémenteur>
```

### Task 4: Compter la saisie non enregistrée comme une perte de données

Implémente : R6.

**Files:**
- Modify: `global/skills/feature/tri.md`
- Test: `tests/test_skills.sh` (`test_triage_rates_relevance`)

- [ ] **Étape 1 : changer l'assertion**, puis `bash tests/run.sh test_skills`. Attendu : `test_triage_rates_relevance`
  échoue.

```bash
  assert_contains "$tri" '**données** (perte, saisie non enregistrée comprise, corruption, fuite, sécurité)'
```

- [ ] **Étape 2 : écrire la même parenthèse dans `tri.md`.** `git grep -nF 'perte, corruption, fuite' -- .
  ':!docs/superpowers'`
  ne doit plus rien rendre ; une copie trouvée ailleurs se corrige dans ce commit.

- [ ] **Étape 3 : constater le vert** (`bash tests/run.sh test_skills`), puis commiter les deux fichiers :

```text
📝 tri: Compter une saisie non enregistrée comme une perte de données

Co-Authored-By: <modèle de l'implémenteur>
```

## Convergence 1

### Task 5: Nommer le fichier des derniers renvois vers `feature`

Implémente : R3 (tâche de doc). Rouge attendu : aucun (doc).

**Files:**
- Modify: `global/skills/bugfix/SKILL.md` (étape 8), `docs/reste-a-faire.md` (point 22)

- [ ] **Étape 1 : remplacer**

| Fichier | Ancien | Nouveau |
|---|---|---|
| `bugfix`, étape 8 | « rejouées hors du dépôt de travail comme dans `feature` » | « … comme dans `~/.claude/skills/feature/reviews.md` » |
| `bugfix`, étape 8 | « numérotées comme dans `feature` » | « numérotées comme dans `~/.claude/skills/feature/reviews.md` » |
| `docs/reste-a-faire.md`, point 22 | « dans `feature` (étape 1, ligne 20) » | « dans `~/.claude/skills/feature/conception.md` (étape 1) » |

- [ ] **Étape 2 : vérifier** — `bash tests/run.sh test_skills test_rules` : 0 échec. Puis commiter les deux fichiers :

```text
📝 skills: Nommer le fichier des derniers renvois vers `feature`

Co-Authored-By: <modèle de l'implémenteur>
```
