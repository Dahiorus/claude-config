# Repointer la PR du dessus au merge : plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal :** `/pr merge` ne passe par `merge-async` que pour une pile GitHub, et laisse chaque PR du dessus sur la bonne
base (repointée) ou la signale.

**Architecture :** texte du skill `pr`, fichier `global/skills/pr/merge.md` seul : le cas de la pile sort de
l'étape 4 dans une section « PR empilées » (refacto), puis R1 (condition `.stack`), R2 (nettoyage) et R3 (rapport).
Les tests figent les phrases dont dépendent les gardes (`tests/test_skills.sh`).

**Tech Stack :** Markdown (skill Claude Code), tests bash (`tests/helpers.sh`).

**Spec :** `docs/superpowers/specs/2026-12-09-repointer-pr-suivante-design.md`

## Découpage en PR

Une seule PR : 2 fichiers touchés hors tests, spec et plan (`global/skills/pr/merge.md`, `docs/reste-a-faire.md` à
l'étape 5 de `feature`) ; `docs/domaine.md` est déjà commité avec la spec.

## Contraintes globales

- Lignes de 120 colonnes au plus dans tout Markdown ajouté ou réécrit, hors tableaux et blocs de code
  (`md_long_lines`, `tests/test_rules.sh`).
- Chaque phrase citée par un `assert_contains` de ce plan s'écrit **sur une seule ligne** de `merge.md` : le test lit
  le fichier tel quel. Vaut aussi pour les phrases figées en Task 1 quand Task 2 déplace le paragraphe.
- Termes du glossaire (`docs/domaine.md`, Livraison) : PR du dessus, PR empilée, pile GitHub, PR posée sur une
  branche, repointer. « PR suivante » garde son sens de prochaine PR dans le temps (`merge.md` étapes 2 et 7) ; le
  « la suivante » du texte de pile existant reste tel quel. Ne pas écrire « rebaser » pour « repointer ».
- `# shellcheck disable=SC2016 # les accents graves sont ceux du Markdown` au-dessus de toute ligne de test qui cite
  des accents graves entre apostrophes.
- Commit par fichier (`git add <fichier>`), jamais `git add -A` : une autre session peut toucher `global/skills/*`.
- Commits : `Co-Authored-By: <modèle de l'implémenteur>`.
- `bash tests/run.sh` (timeout 580000), sortie lue par `grep -v '^PASS'` : le « contexte borné » est la suite entière.
- Pas de test du comportement du skill : les tests figent les phrases ; la recette (étape 6) juge le comportement.

## Review Focus

1. Branche supprimée par GitHub mais pas encore disparue au moment de la relecture : la liste lue trop tôt signale à
   tort. Figé par « `git ls-remote --exit-code origin <branche>` » (Task 4).
2. Pile GitHub dans un dépôt sans suppression automatique : la liste relue au nettoyage est vide (GitHub a repointé),
   rien n'est repointé deux fois. Figé par la relecture `gh pr list --base <branche> --state open` au nettoyage
   (Task 4), jamais la liste de l'étape 4.
3. Branche d'une PR intégrée puis fermée, visée par une PR ouverte : la base de repointage est celle de la PR dont la
   branche est supprimée, pas celle de la PR mergée. Figé en Task 4.
4. Repointage refusé (PR d'un fork, permissions) : branche gardée. Figé en Task 4.
5. PR du haut d'une pile : `merge-async`, pas `gh pr merge` (refusé par GitHub). Figé par « tant qu'elle est dans une
   pile » (Task 3).

## Traçabilité

| Exigence (spec) | Tâche | Preuve |
|---|---|---|
| §5 filet : `merge-async`, bas en haut, repointage par GitHub, attente avant nettoyage | Task 1 | `test_merge_stack_path_kept` |
| §7 dette : section « PR empilées », renvoi depuis l'étape 4 | Task 2 | `test_merge_stack_section_extracted` ; `test_merge_stack_path_kept` reste vert |
| R1 `merge-async` ssi `.stack` non nul ; hors pile `gh pr merge --rebase` même visée (CA 1, 2) | Task 3 | `test_merge_async_only_for_github_stack` |
| R1 PR du haut : « tant qu'elle est dans une pile » (CA 2) | Task 3 | idem, et `assert_not_contains` de l'ancienne condition |
| R2 liste avant le merge, gardée (étape 4) | Task 3 | idem : « liste gardée pour le rapport » |
| R2 branche supprimée par GitHub : attente bornée à 1 min, relecture, signalement (CA 3) | Task 4 | `test_merge_cleanup_repoints_upper_prs` |
| R2 `git push --delete` : repointer d'abord, tout auteur, base de la PR dont la branche est supprimée (CA 4) | Task 4 | idem |
| R2 repointage refusé (CA 5) | Task 4 | idem |
| R2 PR fermée sans merge : question qui cite les PR, aucun repointage (CA 6) | Task 4, Task 5, Task 6 | idem ; `test_merge_closed_unmerged_never_repointed` |
| R2 pile GitHub inchangée (CA 7) | Task 1, Task 4 | `test_merge_stack_path_kept` ; relecture au nettoyage (Task 4) |
| R3 rapport : ligne par PR du dessus, `/pr <n°> rebase` proposé (CA 8) | Task 4 | `test_merge_cleanup_repoints_upper_prs` |
| R1 base déjà mergée : repointer d'abord, puis merger (CA 9) | review T1 | `test_merge_repoints_merged_base_before_merge` |
| R2 base dans le lot supprimé : première base gardée de la chaîne (CA 10) | review T2 | `test_merge_repoint_base_outside_deleted_batch` |
| `docs/reste-a-faire.md` point 10 rayé | — (étape 5 de `feature`) | `git grep -nF "10. **Repointer une PR posée"` vide, la ligne rayée commence par `10. ~~` |

Usages vérifiés à l'étape 1b : `gh pr list --base` n'apparaît que dans `merge.md:44` et le glossaire ;
`baseRefName` est lu par `rebase.md`, `squash.md`, `review.md`, `pr-risk`, `pr-reviewer`, `rebase-resolver`,
`lessons-extractor` et `worktrees.sh` (`base_mergee`), tous justes après un repointage, inchangés. « PR suivante »
(`merge.md:32`, `:78`, `feature/SKILL.md`, `lessons-extractor.md`) garde son sens, inchangé. `.stack` n'est lu
nulle part. Aucun test ne lit aujourd'hui l'étape 4 ni le nettoyage de `merge.md` (seul
`test_leftovers_drop_edge_cases` lit l'étape 1). Noms de premier niveau de `tests/test_skills.sh` relus : aucun
`test_merge_*`.

## Recette (étape 6)

Skill modifié : un agent neuf (Sonnet) lit `merge.md` final et dit, pour chaque cas, les commandes qu'il lancerait,
sans rien lancer (l'essai GitHub réel a été refusé par l'utilisateur ; aucun dépôt jetable). Résultat dans
`recette.md` du dossier de suivi, relancé sur le texte final après les correctifs de review.

| Critère (spec §4) | Cas donné à l'agent | Attendu |
|---|---|---|
| 1 | PR #10 → main, `.stack` nul, PR #11 ouverte la vise ; `delete_branch_on_merge` vrai | `gh pr merge --rebase` sur #10, pas `merge-async` |
| 2 | Pile GitHub #20 (bas) et #21 (haut), `.stack` non nul | `merge-async` sur #20, puis sur #21 |
| 3 | Cas 1 après merge : branche supprimée par GitHub, #11 encore listée ; variante : branche toujours là après 1 min | attente `ls-remote` (1 min au plus), relecture, #11 signalée avec `gh pr edit 11 --base main` ; variante : #11 signalée, branche laissée |
| 4 | Cas 1 avec `delete_branch_on_merge` faux, #11 d'un autre auteur | `gh pr edit 11 --base main` puis `git push origin --delete` |
| 5 | Cas 4, `gh pr edit` refusé | branche gardée, #11 signalée |
| 6 | PR #30 fermée sans merge, contenu absent de main, #31 la vise | question avant suppression qui cite #31, aucun `gh pr edit` |
| 7 | Cas 2 avec `delete_branch_on_merge` faux | attente du repointage par GitHub, liste vide au nettoyage, aucun `gh pr edit` |
| 3 (branche intégrée) | PR #40 mergée a intégré #41 fermée ; `delete_branch_on_merge` vrai ; #42 vise la branche de #41 | aucune attente sur la branche de #41, gardée par le « sauf si » ; #42 non repointée |
| 8 | Cas 3 et 4 | ligne au rapport par PR du dessus (numéro, auteur, base avant et après, qui a repointé), `/pr 11 rebase` proposé |

---

### Task 1 : Caractérisation du chemin de pile

§ 5.

**Files:**
- Modify: `tests/test_skills.sh` (nouveau test en fin de fichier)

- [ ] **Step 1 : écrire le test**

```bash
# Chemin de la pile GitHub de merge.md, figé avant refacto (spec 2026-12-09-repointer-pr-suivante, § 5).
test_merge_stack_path_kept() {
  local t p
  t="$(cat "$PR_SKILL_DIR/merge.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  for p in 'merger de bas en haut' '« part of a stack »' '-f merge_method=rebase -f merge_action=direct_merge' \
    'GitHub rebase et repointe lui-même la' 'suivante repointée sur main (`gh pr view <suivante> --json baseRefName`)'; do
    assert_contains "$t" "$p"
  done
}
```

- [ ] **Step 2 : constater le vert sur l'existant**

Run : `bash tests/run.sh 2>&1 | grep -v '^PASS'`
Expected : aucun FAIL (caractérisation : vert avant toute modification).

- [ ] **Step 3 : prouver qu'il mord**

Mutation : dans `merge.md`, remplacer « merger de bas en haut » par « merger de haut en bas » ; relancer, constater le
FAIL de `test_merge_stack_path_kept` ; défaire la mutation par l'édition inverse (ni `git checkout`, ni `git stash`).

- [ ] **Step 4 : commit**

```bash
git add tests/test_skills.sh
git commit -m "✅ merge: Figer le chemin de la pile GitHub avant refacto

Co-Authored-By: <modèle de l'implémenteur>"
```

### Task 2 : Section « PR empilées »

§ 7 (refacto sans changement de comportement).

**Files:**
- Modify: `global/skills/pr/merge.md:44-54` (paragraphe « PR empilée » de l'étape 4) et fin de fichier
- Modify: `tests/test_skills.sh`

- [ ] **Step 1 : test rouge**

```bash
# Le cas de la pile vit dans sa section (spec § 7).
test_merge_stack_section_extracted() {
  local t
  t="$(cat "$PR_SKILL_DIR/merge.md")"
  assert_contains "$t" '## PR empilées'
  assert_contains "$t" 'merger de bas en haut, section « PR empilées » ci-dessous'
}
```

Rouge attendu : FAIL des deux assertions.

- [ ] **Step 2 : déplacer**

Le texte des lignes 45 (« `gh pr merge` et l'API synchrone… ») à 54 (« …sinon `gh pr merge --rebase`). ») passe tel
quel dans une section `## PR empilées`, placée entre la liste des étapes et `## Nettoyage des branches`, renvoyée
par « (étape 4) » là où elle cite « `gh pr merge --rebase` ci-dessous ». La ligne 44 devient :

```markdown
   PR empilée (base ≠ main, ou visée par une PR ouverte : `gh pr list --base <headRefName> --state open` non vide) :
   merger de bas en haut, section « PR empilées » ci-dessous.
```

Les phrases figées en Task 1 restent chacune sur une ligne (rewrapper au besoin, sans changer un mot).

- [ ] **Step 3 : constater le vert**

Run : `bash tests/run.sh 2>&1 | grep -v '^PASS'`
Expected : aucun FAIL ; `test_merge_stack_path_kept` vert sans modification.

- [ ] **Step 4 : commit**

```bash
git add global/skills/pr/merge.md
git add tests/test_skills.sh
git commit -m "♻️ merge: Sortir le cas des PR empilées de l'étape 4

Co-Authored-By: <modèle de l'implémenteur>"
```

### Task 3 : `merge-async` réservé à la pile GitHub

§ R1, R2 (liste avant le merge).

**Files:**
- Modify: `global/skills/pr/merge.md` (étape 4, ligne « PR empilée » ; section « PR empilées »)
- Modify: `tests/test_skills.sh`

- [ ] **Step 1 : test rouge**

```bash
# merge-async seulement pour une pile GitHub (spec R1).
test_merge_async_only_for_github_stack() {
  local t p
  t="$(cat "$PR_SKILL_DIR/merge.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  for p in 'Pile GitHub : `gh api repos/<owner/repo>/pulls/<n°> --jq .stack` non nul.' \
    'Seule une PR de pile GitHub passe par `merge-async`' \
    "même si sa base n'est pas main ou qu'une PR ouverte la vise" \
    'merge-async tant qu'"'"'elle est dans une pile' \
    '--state open --json number,author` non vide, liste gardée pour le nettoyage et le rapport'; do
    assert_contains "$t" "$p"
  done
  assert_not_contains "$t" "merge-async tant qu'une PR ouverte la vise"
}
```

Rouge attendu : FAIL des cinq `assert_contains` et de l'`assert_not_contains`.

- [ ] **Step 2 : écrire R1**

- Étape 4, ligne « PR empilée » : la commande devient
  `gh pr list --base <headRefName> --state open --json number,author` et la parenthèse finit par « non vide, liste
  gardée pour le nettoyage et le rapport) ».
- Section « PR empilées », en tête : « Pile GitHub : `gh api repos/<owner/repo>/pulls/<n°> --jq .stack` non nul.
  Seule une PR de pile GitHub passe par `merge-async` ; toute autre PR empilée se merge par `gh pr merge --rebase`
  (étape 4), même si sa base n'est pas main ou qu'une PR ouverte la vise. »
- Dans la section, « sur la PR du bas seulement » devient « sur la PR du bas d'abord » (ordre de bas en haut,
  R1 fait passer la PR du haut aussi par `merge-async`).
- Dans la section, « (merge-async tant qu'une PR ouverte la vise, sinon `gh pr merge --rebase`) » devient
  « (merge-async tant qu'elle est dans une pile, ce qui vaut pour la PR du haut) ».

- [ ] **Step 3 : constater le vert**

Run : `bash tests/run.sh 2>&1 | grep -v '^PASS'`
Expected : aucun FAIL.

- [ ] **Step 4 : commit**

```bash
git add global/skills/pr/merge.md
git add tests/test_skills.sh
git commit -m "✨ merge: Réserver merge-async à la pile GitHub

Co-Authored-By: <modèle de l'implémenteur>"
```

### Task 4 : PR du dessus au nettoyage et au rapport

§ R2, R3.

**Files:**
- Modify: `global/skills/pr/merge.md` (étape 7 ; « Nettoyage des branches », intro et étape 3)
- Modify: `tests/test_skills.sh`

- [ ] **Step 1 : test rouge**

```bash
# PR du dessus repointée ou signalée au nettoyage, citée au rapport (spec R2, R3).
test_merge_cleanup_repoints_upper_prs() {
  local t p
  t="$(cat "$PR_SKILL_DIR/merge.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  for p in 'relire `gh pr list --base <branche> --state open`' \
    '`git ls-remote --exit-code origin <branche>` en échec, revérifié toutes les 10 s pendant 1 min au plus' \
    'Toujours là après 1 min : PR du dessus signalées avec leur commande, branche laissée.' \
    'signalée avec `gh pr edit <n°> --base <base>` prête' \
    'quel que soit son auteur, est d'"'"'abord repointée sur la base de la PR dont la branche est supprimée' \
    'Repointage refusé : branche gardée, PR signalée avec la commande.' \
    'la question cite les PR ouvertes qui la visent, jamais repointées' \
    'Chaque PR du dessus listée à l'"'"'étape 4, repointée ou signalée au nettoyage a sa ligne' \
    'base avant et après, repointée par GitHub, par le skill, ou signalée' \
    'proposer `/pr <n°> rebase`, sans le lancer'; do
    assert_contains "$t" "$p"
  done
}
```

Rouge attendu : FAIL des dix assertions.

Décision (relecture du plan) : l'attente de la disparition de la branche dure **1 min au plus** ; au-delà, les PR
du dessus sont signalées avec leur commande et la branche laissée telle quelle.

Décision (relecture du plan) : le rapport cite chaque PR du dessus **listée à l'étape 4, plus chaque PR repointée
ou signalée au nettoyage**.

- [ ] **Step 2 : écrire R2 et R3**

- « Nettoyage des branches », intro, après « demander avant de la supprimer, ses commits seraient perdus » : « ; la
  question cite les PR ouvertes qui la visent, jamais repointées (ses commits entreraient dans leur base). »
- Étape 3, avant la suppression, chaque PR encore ouverte sur la branche (relue au nettoyage, jamais la liste de
  l'étape 4) :
  - branche de la PR mergée, dans un dépôt qui la supprime au merge : « attendre qu'elle ait disparu
    (`git ls-remote --exit-code origin <branche>` en échec, revérifié toutes les 10 s pendant 1 min au plus), puis
    relire `gh pr list --base <branche> --state open` : une PR encore listée est signalée avec
    `gh pr edit <n°> --base <base>` prête. Toujours là après 1 min : PR du dessus signalées avec leur commande,
    branche laissée. » ;
  - autre branche (PR intégrée puis fermée), ou dépôt qui ne la supprime pas : le « sauf si » actuel garde la
    branche quand le dépôt la supprime au merge ; sinon : « chaque PR du dessus, quel que soit son auteur, est
    d'abord repointée sur la base de la PR dont la branche est supprimée (`baseRefName`, main pour la PR du bas) :
    `gh pr edit <n°> --base <base>`. Repointage refusé : branche gardée, PR signalée avec la commande. » ; puis la
    suppression existante.
- Étape 7, rapport : « Chaque PR du dessus listée à l'étape 4, repointée ou signalée au nettoyage a sa ligne :
  numéro, auteur, base avant et après, repointée par GitHub, par le skill, ou signalée ; hors pile GitHub, ses
  commits gardent les anciens SHA de la base : proposer `/pr <n°> rebase`, sans le lancer. »

Chaque phrase du Step 1 s'écrit sur une ligne de `merge.md` (contrainte globale), quitte à couper la phrase voisine.

- [ ] **Step 3 : constater le vert**

Run : `bash tests/run.sh 2>&1 | grep -v '^PASS'`
Expected : aucun FAIL.

- [ ] **Step 4 : commit**

```bash
git add global/skills/pr/merge.md
git add tests/test_skills.sh
git commit -m "✨ merge: Repointer ou signaler la PR du dessus au nettoyage

Co-Authored-By: <modèle de l'implémenteur>"
```

## Convergence 1

### Task 5 : Aucun repointage pour la branche d'une PR fermée sans merge

§ R2 (3e puce), § 4 critère 6. Écart : l'étape 3 du nettoyage repointe « chaque PR du dessus » pour une « autre
branche, ou dépôt qui ne la supprime pas », ce qui prend la branche d'une PR fermée sans merge supprimée après accord.

**Files:**
- Modify: `global/skills/pr/merge.md` (« Nettoyage des branches », étape 3)
- Modify: `tests/test_skills.sh`

- [ ] **Step 1 : test rouge**

```bash
# La branche d'une PR fermée sans merge ne fait repointer aucune PR (spec R2, critère 6).
test_merge_closed_unmerged_never_repointed() {
  local t
  t="$(cat "$PR_SKILL_DIR/merge.md")"
  assert_contains "$t" "Branche d'une PR fermée sans merge : aucune PR du dessus repointée, même après accord de suppression."
}
```

Rouge attendu : FAIL de l'assertion.

- [ ] **Step 2 : écrire**

Étape 3 du nettoyage, sous les deux cas existants, une troisième puce, sur une ligne :
« Branche d'une PR fermée sans merge : aucune PR du dessus repointée, même après accord de suppression. » La puce
« autre branche (PR intégrée puis fermée), ou dépôt qui ne la supprime pas » reste telle quelle.

- [ ] **Step 3 : constater le vert**

Run : `bash tests/run.sh 2>&1 | grep -v '^PASS'`
Expected : aucun FAIL.

- [ ] **Step 4 : commit**

```bash
git add global/skills/pr/merge.md
git add tests/test_skills.sh
git commit -m "🐛 merge: Ne repointer aucune PR sur la branche d'une PR fermée sans merge

Co-Authored-By: <modèle de l'implémenteur>"
```

## Convergence 2

### Task 6 : « Aucun repointage » limité au contenu absent de main

§ R2 (3e puce), § 4 critère 6. Écart : la puce de la Task 5 vise toute PR fermée sans merge, donc aussi la PR
intégrée puis fermée, que la puce précédente repointe ; la spec ne l'interdit que si le contenu n'est pas dans main.

**Files:**
- Modify: `global/skills/pr/merge.md` (« Nettoyage des branches », étape 3, puce de la Task 5)
- Modify: `tests/test_skills.sh` (`test_merge_closed_unmerged_never_repointed`, test existant modifié)

- [ ] **Step 1 : test rouge**

```bash
# La branche d'une PR fermée sans merge, contenu absent de main, ne fait repointer aucune PR (spec R2, critère 6).
test_merge_closed_unmerged_never_repointed() {
  local t
  t="$(cat "$PR_SKILL_DIR/merge.md")"
  assert_contains "$t" "PR fermée sans merge, contenu absent de main : aucune PR du dessus repointée, même après accord de suppression."
  assert_not_contains "$t" "Branche d'une PR fermée sans merge : aucune PR du dessus repointée"
}
```

Rouge attendu : FAIL de l'`assert_contains`.

- [ ] **Step 2 : écrire**

La puce « Branche d'une PR fermée sans merge : aucune PR du dessus repointée, même après accord de suppression. »
devient, sur une ligne : « PR fermée sans merge, contenu absent de main : aucune PR du dessus repointée, même après
accord de suppression. »

- [ ] **Step 3 : constater le vert**

Run : `bash tests/run.sh 2>&1 | grep -v '^PASS'`
Expected : aucun FAIL.

- [ ] **Step 4 : commit**

```bash
git add global/skills/pr/merge.md
git add tests/test_skills.sh
git commit -m "🐛 merge: Limiter l'interdit de repointage au contenu absent de main

Co-Authored-By: <modèle de l'implémenteur>"
```
