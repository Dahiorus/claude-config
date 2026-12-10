# Vérifier la plage d'une correction proposée — plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal :** `/pr review` ne publie plus de bloc ` ```suggestion ` dont la plage ne tient pas : un script retire la
correction proposée avant la publication.

**Architecture :** script bash `global/skills/pr/suggestions.sh` (jq + `git show`), filtre JSON → JSON, appelé par
l'étape 4 de `review.md` ; la consigne de `pr-reviewer.md` impose les bords ancrés.

**Tech Stack :** bash, jq, git ; tests `tests/test_*.sh` lancés par `bash tests/run.sh`.

**Spec :** `docs/superpowers/specs/2026-12-10-plage-suggestions-design.md`

## Découpage en PR

Une seule PR : 3 fichiers hors tests, spec et plan (`suggestions.sh`, `review.md`, `pr-reviewer.md`). Une story (P1).

## Global Constraints

- Textes Markdown : 120 colonnes max, plafonds de lignes de `tests/test_skills.sh` ; `bash tests/run.sh` avant de
  commiter (`timeout: 580000`, sortie lue par `grep -v '^PASS'`).
- Script : `set -euo pipefail`, `shellcheck` propre avant le commit.
- Commits : gitmoji + portée, `Co-Authored-By: <modèle de l'implémenteur>`, fichier par fichier (`git add <chemin>`,
  jamais `-A`).
- Raisons, texte exact (R2), dans l'ordre des contrôles : `startLine absent`, `startLine ≥ line`,
  `bloc d'une seule ligne`, `fichier illisible au SHA`, `line au-delà du fichier`,
  `premier bord différent de la ligne startLine`, `dernier bord différent de la ligne line`.
  Ligne stderr : `<path>:<line> : <raison>`.

## Review Focus

1. Fichier sans retour à la ligne final : la dernière ligne lue par `git show | sed -n` doit égaler le bord → test.
2. Espaces en fin de ligne ou ligne vide en bord : `$(…)` ne retire que les retours à la ligne finaux, comparaison
   exacte → test.
3. `suggestion` terminée par `\n` : le `\n` final compte comme une dernière ligne vide, la correction est retirée
   (décision de relecture, spec R2 amendée) → test.
4. Chemin avec espaces → test (bac à sable « claude config test »).
5. Une remarque en échec (`git show`) n'arrête pas les autres → test.

## Traçabilité

| Exigence (spec) | Tâche | Test |
|---|---|---|
| R2, garde, bords égaux | 1 | `test_suggestions_keeps_anchored_range`, `test_suggestions_keeps_inner_rewrite` |
| R2, plage décalée (cas de la demande) | 1 | `test_suggestions_drops_shifted_range` |
| R2, ligne oubliée en tête / en fin | 1 | `test_suggestions_drops_missing_first_line`, `test_suggestions_drops_missing_last_line` |
| R2, un seul bord faux (chacun) | 1 | `test_suggestions_drops_one_wrong_edge` |
| R2, bloc d'une seule ligne | 1 | `test_suggestions_drops_single_line_block` |
| R2, `startLine` absent / ≥ `line` | 1 | `test_suggestions_drops_without_start_line`, `test_suggestions_drops_start_not_before_line` |
| R2, `line` au-delà du fichier | 1 | `test_suggestions_drops_line_past_end` |
| R2, fichier illisible, les autres continuent | 1 | `test_suggestions_unreadable_file_keeps_going` |
| R2, deux remarques, seule la fausse perd sa correction ; champs gardés, `startLine` gardé si < `line` | 1 | `test_suggestions_drops_only_the_wrong_one` |
| R2, sans `suggestion` inchangée ; liste vide ; JSON invalide | 1 | `test_suggestions_passes_plain_remarks`, `test_suggestions_empty_and_invalid` |
| R2, octet près (espaces, ligne vide, sans `\n` final, `\n` final du bloc) | 1 | `test_suggestions_byte_exact_edges` |
| R2, `startLine` hors plage sans bloc | 1 | `test_suggestions_drops_bad_start_line_without_block` |
| R1, R4 (`pr-reviewer.md`, `review.md` étape 2) | 2 | `test_review_texts_state_anchored_range` |
| R3, R3b, étape 5 (`review.md`) | 2 | `test_review_texts_state_anchored_range` |
| `docs/domaine.md` « Plage », « Correction proposée », « Agent de relecture » | — (commits de la spec) | déjà commités |
| Doc : retrait de « (absent : `line`) » | 2 (—) | `git grep -nF '(absent : \`line\`)' -- . ':!docs/superpowers'` vide |

Fichiers touchés et usages (étape 1b) : `review.md` l. 72-79, 95-103, 114-120 ; `pr-reviewer.md` l. 62-67 ;
`humanizer-writer.md:16`, `humanizer-hook.sh:11`, `comments.md:29` inchangés (spec § 2). Tests existants qui
lisent ces fichiers : `test_skills.sh:113-116` et `:198-212` — leurs phrases ne changent pas, restent verts.

---

### Task 1 : Script `suggestions.sh`

**Files :**
- Create : `global/skills/pr/suggestions.sh`
- Test : `tests/test_pr_suggestions.sh` (nouveau)

**Interfaces :**
- Produit : `bash global/skills/pr/suggestions.sh <remarques.json> <sha>`, lancé dans un dépôt git qui contient
  `<sha>`. Stdout : la liste JSON (compacte ou non), même ordre. Stderr : une ligne par correction retirée.
  Code 0 ; JSON illisible → code non nul, stdout vide.

- [ ] **Step 1 : écrire les tests (rouge attendu : script absent)**

Aide commune dans le fichier de test (noms préfixés `sg_` : aucun autre fichier ne les déclare) :

```bash
# shellcheck shell=bash
# Tests de global/skills/pr/suggestions.sh : retrait des corrections proposées dont la plage ne tient pas.
SG_SCRIPT="$REPO_SRC/global/skills/pr/suggestions.sh"

sg_repo() {  # dépôt jetable « $SANDBOX/pr tree » avec src/a.txt (lignes l1..l6) commité ; imprime le SHA
  local d="$SANDBOX/pr tree"
  git init -q "$d"
  mkdir -p "$d/src"
  printf 'l1\nl2\nl3\nl4\nl5\nl6\n' > "$d/src/a.txt"
  git -C "$d" add src/a.txt
  git -C "$d" -c user.name=t -c user.email=t@t commit -q -m init
  git -C "$d" rev-parse HEAD
}

sg_run() {  # <json> <sha> : lance le script dans le dépôt, stdout seul
  printf '%s' "$1" > "$SANDBOX/r.json"
  (cd "$SANDBOX/pr tree" && bash "$SG_SCRIPT" "$SANDBOX/r.json" "$2")
}
```

Tests (assertions par `jq` sur la sortie, `assert_eq`) :

- `test_suggestions_keeps_anchored_range` : `{path:"src/a.txt",startLine:2,line:4,suggestion:"l2\nX\nl4"}` →
  `.[0].suggestion == "l2\nX\nl4"`, `.[0].startLine == 2`.
- `test_suggestions_keeps_inner_rewrite` : plage 2-5, bloc `"l2\nA\nB\nC\nl5"` (une ligne de plus) → gardée.
- `test_suggestions_drops_shifted_range` : `startLine:1,line:4`, bloc `"l2\nX\nl4"` → `.[0] | has("suggestion")`
  faux, `.[0].startLine == 1`, stderr contient `src/a.txt:4 : premier bord différent de la ligne startLine`.
- `test_suggestions_drops_missing_first_line` : `startLine:2,line:4`, bloc `"X\nl4"` → retirée, même raison.
- `test_suggestions_drops_missing_last_line` : `startLine:2,line:4`, bloc `"l2\nX"` → retirée,
  raison `dernier bord différent de la ligne line`.
- `test_suggestions_drops_one_wrong_edge` : deux cas, premier bord juste et dernier faux (`"l2\nX\nl9"`), puis
  l'inverse (`"l9\nX\nl4"`) → retirée chaque fois.
- `test_suggestions_drops_without_start_line` : `line:4`, bloc `"l4"`, sans `startLine` → retirée, raison
  `startLine absent`.
- `test_suggestions_drops_start_not_before_line` : `startLine:4,line:4` → `has("suggestion")` et
  `has("startLine")` faux, raison `startLine ≥ line`.
- `test_suggestions_drops_line_past_end` : `startLine:5,line:9`, bloc `"l5\nX"` → retirée, raison
  `line au-delà du fichier`.
- `test_suggestions_unreadable_file_keeps_going` : `[{path:"absent.txt",…},{path:"src/a.txt",startLine:2,line:4,
  suggestion:"l2\nX\nl4"}]` → première retirée (`fichier illisible au SHA`), seconde gardée, code 0.
- `test_suggestions_drops_only_the_wrong_one` : deux remarques complètes (`side`, `inDiff`, `nature`, `gravite`,
  `texte`), une juste, une décalée → sortie `jq -S` de la fausse = entrée moins `suggestion` ; la juste identique.
- `test_suggestions_passes_plain_remarks` : remarque sans `suggestion` → sortie `jq -S` égale à l'entrée.
- `test_suggestions_empty_and_invalid` : `[]` → `[]` ; `{` → code non nul, stdout vide.
- `test_suggestions_byte_exact_edges` : fichier `src/b.txt` = `"  a  \n\nmid\nz"` (pas de `\n` final), plage 1-4,
  bloc `"  a  \nX\nz"` → gardée (espaces gardés) ; bloc `"  a\nX\nz"` → retirée ; bloc `"  a  \nX\nz\n"` →
  retirée, raison `dernier bord différent de la ligne line` (`\n` final = dernière ligne vide).
  Ligne vide en bord : plage 2-3 du même fichier, bloc `"\nY\nmid"` → gardée.

- [ ] **Step 2 : vérifier le rouge**

Run : `bash tests/run.sh suggestions 2>&1 | grep -v '^PASS'`
Attendu : chaque `test_suggestions_*` en échec (script absent).

- [ ] **Step 3 : écrire `global/skills/pr/suggestions.sh`**

En-tête de 2-3 lignes (rôle, usage, sortie). `jq empty` sur l'entrée d'abord (échec → message sur stderr, code non
nul). Boucle sur les index des remarques qui ont `suggestion` ; pour chacune, `git show "<sha>:<path>"` dans une
variable (échec → raison `fichier illisible au SHA`) ; bords du bloc : première et dernière ligne du découpage sur
`\n`, un `\n` final donnant une dernière ligne vide ; lignes du fichier par `sed -n "<n>p"` et nombre de lignes par `awk
'END{print NR}'`
(compte une dernière ligne sans `\n`). Ordre des contrôles = ordre des raisons du § Global Constraints. Retrait par
`jq 'del(.[i].suggestion)'` (et `.startLine` pour `startLine ≥ line`). Sortie : le JSON final sur stdout.

- [ ] **Step 4 : vert et shellcheck**

Run : `bash tests/run.sh suggestions 2>&1 | grep -v '^PASS'` puis `shellcheck global/skills/pr/suggestions.sh
tests/test_pr_suggestions.sh`
Attendu : aucun échec, shellcheck muet.

- [ ] **Step 5 : commit**

```bash
git add global/skills/pr/suggestions.sh tests/test_pr_suggestions.sh
git commit -m "✨ pr: Retirer une correction proposée dont la plage ne tient pas

Co-Authored-By: <modèle de l'implémenteur>"
```

### Task 2 : Consignes de `pr-reviewer.md` et `review.md`

**Files :**
- Modify : `global/agents/pr-reviewer.md:62-67`
- Modify : `global/skills/pr/review.md:72-79`, `:95-103`, `:114-117`
- Test : `tests/test_pr_suggestions.sh`

**Interfaces :**
- Consomme : `suggestions.sh <remarques.json> <sha>` (Task 1).

- [ ] **Step 1 : écrire le test (rouge attendu : phrases absentes)**

```bash
test_review_texts_state_anchored_range() {
  local reviewer review
  reviewer="$(cat "$REPO_SRC/global/agents/pr-reviewer.md")"
  review="$(cat "$REPO_SRC/global/skills/pr/review.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$reviewer" 'seulement avec `startLine` < `line`'
  assert_contains "$reviewer" 'recopient telles quelles les lignes `startLine` et `line`'
  assert_contains "$reviewer" 'suggestions.sh'
  assert_not_contains "$reviewer" '(absent : `line`)'
  assert_contains "$review" '`startLine` obligatoire avec `suggestion`'
  assert_contains "$review" 'bash ~/.claude/skills/pr/suggestions.sh'
  assert_contains "$review" 'headRefOid'
  assert_contains "$review" 'git fetch origin pull/<n°>/head'
  assert_contains "$review" '`startLine` hors du hunk de `line`'
  assert_contains "$review" 'toute remarque qui garde `startLine`'
  assert_contains "$review" 'corrections proposées retirées'
}
```

- [ ] **Step 2 : vérifier le rouge**

Run : `bash tests/run.sh test_review_texts_state_anchored_range 2>&1 | grep -v '^PASS'` — attendu : échec sur la
première phrase absente.

- [ ] **Step 3 : réécrire les passages**

- `pr-reviewer.md` « Réponse » point 1, phrase `suggestion` (R1, R4) : `suggestion` seulement avec `startLine` <
  `line` ; la première et la dernière ligne du bloc recopient telles quelles les lignes `startLine` et `line` du
  fichier, inchangées (bords ancrés : la plage s'étend d'une ligne inchangée de chaque côté ; pas d'ancre dans le
  hunk → pas de `suggestion`) ; conditions existantes gardées (`RIGHT`, `inDiff`, même hunk, suffit seul, colonnes) ;
  renvoi : la session vérifie la plage par `suggestions.sh` (`review.md` étape 4) et retire le bloc qui ne tient
  pas. Retirer « (absent : `line`) ».
- `review.md` étape 2, format (l. 75-77) : la phrase contient « `startLine` obligatoire avec `suggestion` », bords
  ancrés.
- `review.md` étape 4 (R3, R3b), avant « Remarque avec `suggestion` » : la session écrit la liste de l'agent dans un
  fichier du scratchpad, lance `bash ~/.claude/skills/pr/suggestions.sh <fichier> <headRefOid>` dans l'arbre de la
  PR (SHA absent → `git fetch origin pull/<n°>/head` d'abord), publie à partir de sa sortie ; code non nul →
  s'arrêter et rapporter. Puce `suggestion` : `start_line` et `start_side: "RIGHT"` pour toute remarque qui garde
  `startLine`, bloc ou non. Paragraphe des hunks : `startLine` hors du hunk de `line` → remarque reportée dans le
  `body`, comme une `line` hors hunk.
- `review.md` étape 5 : le rapport cite les corrections proposées retirées (`path:line`, raison).

- [ ] **Step 4 : vert, plafonds, terme retiré**

Run (`timeout: 580000`) :

```bash
bash tests/run.sh 2>&1 | grep -v '^PASS'
git grep -nF '(absent : `line`)' -- . ':!docs/superpowers'
```

Attendu : aucun échec ; grep vide.

- [ ] **Step 5 : commit**

```bash
git add global/agents/pr-reviewer.md global/skills/pr/review.md tests/test_pr_suggestions.sh
git commit -m "📝 pr: Ancrer les bords d'une correction proposée et vérifier sa plage

Co-Authored-By: <modèle de l'implémenteur>"
```

## Recette (étape 6)

Skill et agent modifiés : un agent neuf (Sonnet) déroule à blanc l'étape 4 de `review.md` (texte final de la
branche), sans rien publier, sur un dépôt jetable et une liste de deux remarques : une plage décalée d'une ligne,
une correction juste. Attendu : il lance `suggestions.sh` avec le SHA de tête ; seule la juste garde son bloc
` ```suggestion ` ; `start_line` part pour les deux ; le rapport cite la correction retirée et sa raison. Résultat
dans `recette.md` du dossier de suivi ; relancée sur le texte final après les correctifs de review.

