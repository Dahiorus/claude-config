# Modèles et effort des agents — plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal :** les reviews de fin de développement et la résolution de rebase réfléchissent à `high` ; la recette et le
contrôle de dérive passent en Haiku.

**Architecture :** une ligne `effort: high` dans le frontmatter de trois agents, l'effort passé explicitement à
l'audit `impeccable` (agent `general-purpose`), `model: haiku` pour deux agents et les mentions de leur modèle dans
les skills. Un test de caractérisation fige le modèle et l'effort de chaque agent de `global/agents/`.

**Tech Stack :** Markdown (frontmatter d'agents, skills) ; tests bash par `bash tests/run.sh` (`assert_eq`,
`assert_contains`, `fail` de `tests/helpers.sh`).

**Spec :** `docs/superpowers/specs/2026-12-22-modeles-agents-design.md`

## Découpage en PR

Une seule PR : 13 fichiers hors tests, spec et plan (`global/agents/sdd-final-reviewer.md`, `sdd-implementer.md`,
`frontend-reviewer.md`, `rebase-resolver.md`, `recette-runner.md`, `derive-checker.md`,
`global/skills/feature/SKILL.md`, `global/skills/pr/recette.md`, `global/skills/pr/merge-deploiement.md`,
`global/skills/derive/SKILL.md`, `global/skills/bugfix/SKILL.md`, `docs/reste-a-faire.md`, `docs/domaine.md`).

## Global Constraints

- Prose Markdown de 120 colonnes au plus (`md_long_lines`), hors tableaux et ligne `description:` du frontmatter.
- Vocabulaire du contexte « Choix du modèle » de `docs/domaine.md` : alias de modèle, modèle de l'agent, modèle
  passé explicitement, effort, review de fin de développement ; jamais « juge ».
- Le frontmatter garde l'ordre `name`, `description`, `model`, `effort` (s'il y en a un), `disallowedTools` /
  `tools`, comme `global/agents/sdd-task-reviewer.md`.
- Aucun skill ne passe le paramètre `effort` de l'appel `Agent`, sauf la ligne de l'audit `impeccable` (Task 2).
- Commits : `git add <fichier>` un par un, jamais `git add -A` ; `Co-Authored-By: <modèle de l'implémenteur>`.
- `git commit` et `bash tests/run.sh` partent seuls dans leur appel Bash.
- Les tests ajoutés à `tests/test_rules.sh` ne redéclarent aucun nom de premier niveau de ce fichier (`md_long_lines`,
  `plugins_without_bump`, `rules_repo`, `test_exploring_agents_locate_with_graphify`…) : noms retenus
  `test_agents_model_and_effort` et `test_end_reviews_get_effort_only_from_frontmatter`.
- Contexte borné : la suite complète `bash tests/run.sh` (plus de 2 min).

## Review Focus

- Un agent de projet de même nom prime sur l'agent global : hors périmètre (spec §3), rien à tester.
- `pr-reviewer` reste sans `effort:` (décision de la spec, R1) : le tableau de la Task 1 le fige.

## Traçabilité

| Exigence (spec) | Tâche | Test qui la prouve |
|---|---|---|
| §5 filet : `model:` et `effort:` de chaque agent figés | 1 | `test_agents_model_and_effort` |
| R1, P1.1 : `effort: high` sur `sdd-final-reviewer`, `frontend-reviewer`, `rebase-resolver` ; `pr-reviewer` sans champ | 2 | `test_agents_model_and_effort` (lignes mises à jour) |
| R1, P1.2 : audit `impeccable` avec modèle `sonnet` et effort `high` passés explicitement | 2 | `test_end_reviews_get_effort_only_from_frontmatter` (`assert_contains`) |
| R1, P1.3 : aucun autre agent ne change d'effort | 2 | `test_agents_model_and_effort` (les 13 autres lignes inchangées) |
| R1, P1.4-P1.5 : le frontmatter atteint l'agent, `model` passé sans `effort` | 2 | doc citée par la spec ; recette (étape 6) en session neuve |
| R1, P1.6 : aucun skill ne passe `effort` aux reviews de fin de développement ni à `pr-reviewer` | 2 | `test_end_reviews_get_effort_only_from_frontmatter` (grep vide) |
| R2, P2.1 : `recette-runner` et `derive-checker` en `model: haiku`, description à jour | 3 | `test_agents_model_and_effort` ; `test_derive_checker_states_its_rules` (`tests/test_rules.sh:276`) |
| R2, P2.2 : `pr/recette.md`, `pr/merge-deploiement.md`, `derive/SKILL.md` demandent Haiku | 3 | `test_agents_model_and_effort` (`assert_contains` sur les trois phrases) ; `test_derive_skill_states_its_guards` (`tests/test_skills.sh:360`) |
| R2, P2.3 : `derive-checker` tourne en `claude-haiku-5-5` | 3 | recette (étape 6) en session neuve |
| R4 : 5.6 dans `modelSettings` au reste à faire | 4 | — (grep, Task 4) |
| — doc | 4 | `git grep` des termes retirés, vide |
| R5, P3.1-P3.3 : implémenteur Opus pour une tâche marquée « Opus » ou aux tours 4-5 du fix loop | 5 | `test_implementer_opus_for_delicate_tasks` ; `test_agents_model_and_effort` (`sdd-implementer sonnet -` inchangé) |

Usages vérifiés à l'étape 1b :

| Fichier | Usages | Devient | Ce qui fige l'inchangé |
|---|---|---|---|
| `global/agents/sdd-final-reviewer.md` | `feature` étape 7 et l. 248-271, `bugfix` étape 8 | `effort: high` | Task 1 |
| `global/agents/frontend-reviewer.md` | `feature` l. 266-268, `bugfix` (dosage repris de `feature`) | `effort: high` | Task 1 |
| `global/agents/rebase-resolver.md` | `pr/rebase.md:11`, `pr/SKILL.md:31-35` | `effort: high` | Task 1 |
| `global/agents/pr-reviewer.md` | `pr/review.md:42` (audit `impeccable` de `/pr review` lancé dans cet agent) | inchangé | Task 1 |
| `global/agents/recette-runner.md` | `pr/recette.md:23`, `pr/merge-deploiement.md:19`, `pr/SKILL.md:35` (sans modèle) | `model: haiku` | Task 1 |
| `global/agents/derive-checker.md` | `derive/SKILL.md:33`, `tests/test_rules.sh:181,273-313,325`, `docs/domaine.md:256,314-328` (nomment l'agent, pas son modèle) | `model: haiku` | tests existants de `test_rules.sh` |
| `global/skills/feature/SKILL.md:271` | ligne de l'audit `impeccable`, reprise par `bugfix` | effort `high` ajouté | Task 2 |

---

### Task 1 : caractérisation du modèle et de l'effort des agents

§ spec : §5.

**Fichiers :** `tests/test_rules.sh` (fin de fichier).

- [ ] Ajouter le test, vert sur la branche avant toute autre tâche :

`tests/test_rules.sh`
```bash
# Modèle et effort de chaque agent (spec 2026-12-22-modeles-agents) : un changement de modèle ou d'effort se voit ici.
test_agents_model_and_effort() {
  local line name model effort f
  local -a expected=(
    'bug-worker sonnet -' 'convergence-checker sonnet -' 'derive-checker sonnet -' 'diff-explainer sonnet -'
    'feedback-triager sonnet -' 'frontend-reviewer sonnet -' 'humanizer-writer sonnet -'
    'lessons-extractor sonnet -' 'pr-reviewer opus -' 'rebase-resolver opus -' 'recette-runner sonnet -'
    'sdd-final-reviewer opus -' 'sdd-implementer sonnet -' 'sdd-task-reviewer haiku low' 'spec-yagni-checker sonnet -'
    'todo-verifier haiku -'
  )
  assert_eq "$(find "$REPO_SRC/global/agents" -name '*.md' | wc -l)" "${#expected[@]}" "nombre d'agents"
  for line in "${expected[@]}"; do
    read -r name model effort <<<"$line"
    f="$REPO_SRC/global/agents/$name.md"
    [[ -f "$f" ]] || fail "$name.md absent"
    assert_eq "$(sed -n '2,/^---$/s/^model: //p' "$f")" "$model" "$name : modèle"
    assert_eq "$(sed -n '2,/^---$/s/^effort: //p' "$f")" "${effort/#-/}" "$name : effort"
    assert_contains "$(sed -n 's/^description: //p' "$f")" "model $model, passé explicitement" "$name : description"
  done
}
```

Le tableau couvre les 16 agents ; un agent ajouté sans ligne fait échouer le compte. La description se vérifie par
« model <alias>, passé explicitement » : `bug-worker` écrit « Lancer avec isolation worktree et model sonnet ».

- [ ] Vérifier qu'il échoue quand on retire le code qu'il fige : mutation temporaire `model: opus` → `model: sonnet`
  dans `global/agents/pr-reviewer.md`, le test échoue (« pr-reviewer : modèle »), puis édition inverse (ni
  `git checkout` ni `git stash`). Mutation de l'effort : `effort: low` → `effort: medium` dans
  `sdd-task-reviewer.md`, échec, puis édition inverse.
- [ ] `bash tests/run.sh` : vert.
- [ ] Commit :

```bash
git add tests/test_rules.sh
git commit -m "✅ test: Figer le modèle et l'effort de chaque agent

Co-Authored-By: <modèle de l'implémenteur>"
```

### Task 2 : effort `high` pour les reviews de fin de développement et le rebase

§ spec : R1, P1.1 à P1.6.

**Fichiers :** `global/agents/sdd-final-reviewer.md`, `global/agents/frontend-reviewer.md`,
`global/agents/rebase-resolver.md`, `global/skills/feature/SKILL.md` (l. 271), `tests/test_rules.sh`.

- [ ] Test d'abord. Dans `test_agents_model_and_effort`, remplacer les trois lignes :

`tests/test_rules.sh`
```bash
    'feedback-triager sonnet -' 'frontend-reviewer sonnet high' 'humanizer-writer sonnet -'
    'lessons-extractor sonnet -' 'pr-reviewer opus -' 'rebase-resolver opus high' 'recette-runner sonnet -'
    'sdd-final-reviewer opus high' 'sdd-implementer sonnet -' 'sdd-task-reviewer haiku low' 'spec-yagni-checker sonnet -'
```

Puis ajouter, à la fin du fichier :

`tests/test_rules.sh`
```bash
# Les reviews de fin de développement prennent leur effort dans le frontmatter et pr-reviewer n'en reçoit aucun ; seul
# l'audit impeccable, sans fichier d'agent, le reçoit à l'appel (spec 2026-12-22-modeles-agents, R1).
test_end_reviews_get_effort_only_from_frontmatter() {
  local hits
  hits="$(git -C "$REPO_SRC" grep -nE \
    '(sdd-final-reviewer|frontend-reviewer|rebase-resolver|pr-reviewer)[^|]*effort[ `:"]*(medium|high|xhigh|max)|effort[ `:"]*(medium|high|xhigh|max)[^|]*(sdd-final-reviewer|frontend-reviewer|rebase-resolver|pr-reviewer)' \
    -- global/skills || true)"
  assert_eq "$hits" "" "effort passé à l'appel d'une review de fin de développement"
  assert_contains "$(tr '\n' ' ' <"$REPO_SRC/global/skills/feature/SKILL.md")" \
    '`general-purpose` (**Sonnet**, effort `high`, passés explicitement)'
}
```

Le niveau `low` est exclu du motif : la cellule de l'étape 4 de `feature` (`feature/SKILL.md:24`) cite
`sdd-final-reviewer` et « effort low » (celui de `sdd-task-reviewer`) ; `[^|]` borne la recherche à une cellule de
tableau.

- [ ] Rouge : `bash tests/run.sh` échoue sur « frontend-reviewer : effort » (attendu `high`, obtenu vide) et sur
  l'`assert_contains` de l'audit. Le grep vide passe avant le code : rouge attendu par mutation (ajouter
  « , effort `high` » à la mention de `sdd-final-reviewer` de `global/skills/bugfix/SKILL.md:36`, constater
  l'échec, édition inverse), à prouver après le code.
- [ ] Code. Dans le frontmatter de `sdd-final-reviewer.md`, `frontend-reviewer.md` et `rebase-resolver.md`, après
  la ligne `model:` :

```yaml
effort: high
```

  Dans `global/skills/feature/SKILL.md`, ligne de l'audit `impeccable` :

`global/skills/feature/SKILL.md`
```markdown
  `general-purpose` (**Sonnet**, effort `high`, passés explicitement), lancé avec ponytail et Opus, qui charge le skill
```

  (au lieu de « (**Sonnet**, modèle passé explicitement) » ; repli des lignes suivantes à 120 colonnes si besoin).
- [ ] `bash tests/run.sh` : vert. Preuve de la mutation du grep, puis édition inverse.
- [ ] Commit :

```bash
git add global/agents/sdd-final-reviewer.md
git add global/agents/frontend-reviewer.md
git add global/agents/rebase-resolver.md
git add global/skills/feature/SKILL.md
git add tests/test_rules.sh
git commit -m "✨ agents: Effort high pour les reviews de fin de développement et le rebase

Co-Authored-By: <modèle de l'implémenteur>"
```

### Task 3 : recette et contrôle de dérive en Haiku

§ spec : R2, P2.1 et P2.2.

**Fichiers :** `global/agents/recette-runner.md`, `global/agents/derive-checker.md`, `global/skills/pr/recette.md`
(l. 23), `global/skills/pr/merge-deploiement.md` (l. 19), `global/skills/derive/SKILL.md` (l. 33),
`tests/test_rules.sh`, `tests/test_skills.sh` (l. 360).

- [ ] Tests d'abord :
  - `test_agents_model_and_effort` : `'derive-checker haiku -'` et `'recette-runner haiku -'` ; ajouter à la fin
    de la fonction :

`tests/test_rules.sh`
```bash
  assert_contains "$(cat "$REPO_SRC/global/skills/pr/recette.md")" \
    '`recette-runner` (modèle `haiku` passé explicitement)'
  assert_contains "$(cat "$REPO_SRC/global/skills/pr/merge-deploiement.md")" \
    '`recette-runner`, modèle `haiku` passé explicitement'
```

  - `test_derive_checker_states_its_rules` (`tests/test_rules.sh:276`) : `assert_contains "$t" 'model: haiku'`.
  - `tests/test_skills.sh:360` : motif `'modèle **Haiku**'` au lieu de `'modèle **Sonnet**'`.
- [ ] Rouge : `bash tests/run.sh` échoue sur « derive-checker : modèle », « recette-runner : modèle », les deux
  `assert_contains` de `pr/`, `model: haiku` et `modèle **Haiku**`.
- [ ] Code :
  - `recette-runner.md` et `derive-checker.md` : `model: haiku` ; dans `description:`, « Lancer avec model haiku,
    passé explicitement. »
  - `pr/recette.md:23` : « dans l'agent `recette-runner` (modèle `haiku` passé explicitement) ».
  - `pr/merge-deploiement.md:19` : « `recette-runner`, modèle `haiku` passé explicitement ».
  - `derive/SKILL.md:33` : « avec le modèle **Haiku** passé ».
- [ ] `bash tests/run.sh` : vert.
- [ ] Commit :

```bash
git add global/agents/recette-runner.md
git add global/agents/derive-checker.md
git add global/skills/pr/recette.md
git add global/skills/pr/merge-deploiement.md
git add global/skills/derive/SKILL.md
git add tests/test_rules.sh
git add tests/test_skills.sh
git commit -m "✨ agents: Recette et contrôle de dérive en Haiku

Co-Authored-By: <modèle de l'implémenteur>"
```

### Task 4 : reste à faire et grep des termes retirés

§ spec : — (R4 au reste à faire).

**Fichiers :** `docs/reste-a-faire.md`.

- [ ] Ajouter le point 38 en fin de liste :

`docs/reste-a-faire.md`
```markdown
38. **Opus et Sonnet 5.6 sans `autoCompactWindow`** (`settings/base.json`, `modelSettings`) : la doc de Claude Code
    fait résoudre `opus` et `sonnet` vers la 5.6 depuis la 2.1.354, mais ce compte reçoit encore la 5.5. Quand un
    transcript montre `claude-opus-5-6` ou `claude-sonnet-5-6`, ajouter leurs clés avec `autoCompactWindow: 250000`.
    (hors périmètre de la spec `2026-12-22-modeles-agents-design.md`, R4)
```

- [ ] Grep des termes retirés, sur tout le dépôt hors historique des features, chacun vide :

```bash
git grep -nF 'recette-runner` (modèle `sonnet`' -- . ':!docs/superpowers'
git grep -nF 'recette-runner`, modèle `sonnet`' -- . ':!docs/superpowers'
git grep -nF 'avec le modèle **Sonnet** passé' -- . ':!docs/superpowers'
git grep -nF '`general-purpose` (**Sonnet**, modèle passé explicitement)' -- . ':!docs/superpowers'
git grep -nE '\| Juge \||les juges|un juge\b|des juges' -- docs/domaine.md global
```

  Le dernier vise le nom « juge » écarté par la spec (le verbe « juger » reste) ; la colonne « À ne pas dire » du
  glossaire le cite sans être visée par le motif.
- [ ] `bash tests/run.sh` : vert.
- [ ] Commit :

```bash
git add docs/reste-a-faire.md
git commit -m "📝 reste-a-faire: Opus et Sonnet 5.6 dans modelSettings

Co-Authored-By: <modèle de l'implémenteur>"
```

### Task 5 : implémenteur Opus pour les tâches délicates

§ spec : R5, P3.1 à P3.3 (ajoutée en cours d'exécution, proposition d'une session renoshield retenue par
l'utilisateur).

**Fichiers :** `global/skills/feature/SKILL.md` (étapes 2 et 4), `global/agents/sdd-implementer.md` (`description:`),
`docs/domaine.md` (invariant du contexte « Choix du modèle »), `tests/test_rules.sh`.

- [x] Test `test_implementer_opus_for_delicate_tasks` (fin de `tests/test_rules.sh`) : `assert_contains` sur
  l'exception de l'étape 4, les tours 4-5 du fix loop, la ligne `**Modèle :** Opus — <raison>` de l'étape 2 et la description de
  `sdd-implementer`. Rouge par mutation (description, puis exception), édition inverse.
- [x] Code et `bash tests/run.sh` vert ; commit avec la spec amendée.

## Recette (étape 6)

Agents modifiés : session neuve `claude -p` (l'agent ouvert garde son ancienne définition) :

1. Lancer `sdd-final-reviewer` sur une plage courte du dépôt (brief en lecture seule) ; lire son transcript : effort
   `high` s'il est écrit, sinon « non vérifiable », la doc citée par la spec (P1.4) tenant lieu de preuve.
2. Lancer `derive-checker` sur un document réel (`CLAUDE.md` du dépôt), modèle `haiku` passé : verdict rendu, ligne
   `Verdict : …` présente, transcript en `claude-haiku-5-5`.
3. Recette à blanc du skill `feature` modifié : un agent neuf dit ce qu'il passe à l'appel de l'audit `impeccable`
   et de `frontend-reviewer` (attendu : modèle et effort pour le premier, modèle seul pour le second).
