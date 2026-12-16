# Nettoyage du CLAUDE.md — plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal :** ramener `CLAUDE.md` sous un budget abaissé, chaque règle retirée ayant sa garde ou son skill.

**Architecture :** un hook git `githooks/pre-commit` qui relance au commit `shellcheck` et trois tests de règles ;
des permissions `deny` ; la recette d'un skill ou d'un agent modifié dans `feature` et `bugfix` ; puis la réécriture
de `CLAUDE.md` et la baisse de son budget.

**Tech Stack :** bash, `tests/run.sh` (fonctions `test_*`, aides de `tests/helpers.sh`), jq.

**Spec :** `docs/superpowers/specs/2026-12-15-nettoyage-claude-md-design.md`

## Découpage en PR

Une seule PR : 9 fichiers hors tests, spec et plan.

## Global Constraints

- Markdown : prose de 120 colonnes au plus (`md_long_lines`).
- Script shell nouveau : `shellcheck -x` propre avant le commit.
- Commits : `git add <fichier>` un par un, jamais `git add -A` ; `Co-Authored-By: <modèle de l'implémenteur>`.
- `git commit` et `bash tests/run.sh` partent seuls dans leur appel Bash, `timeout: 580000` pour `run.sh` complet.
- Un test ajouté à un fichier de test existant ne redéclare aucun nom de premier niveau du fichier.

## Review Focus

- Commit depuis un worktree : `git diff --cached` doit lire l'index du worktree avant le retrait des `GIT_*`
  (test de la Task 1).
- Nom de fichier avec espace dans le commit : `mapfile` garde le nom entier (test de la Task 1).
- Commit qui ne fait que supprimer un script : `--diff-filter=ACMR` l'exclut, `shellcheck` ne reçoit pas un chemin
  absent (test de la Task 1).
- `deny` qui bloquerait un `git add .claude/x` légitime : la règle sur `.` est exacte (test de la Task 2).

## Traçabilité

| Exigence (§ spec) | Task | Test |
|---|---|---|
| R1 shellcheck des scripts du commit, refus avec sa sortie | 1 | `test_pre_commit_refuses_failing_shellcheck` |
| R1 aucun script → pas de `shellcheck` | 1 | `test_pre_commit_skips_shellcheck_without_scripts` |
| R1 `shellcheck` absent → le reste passe | 1 | `test_pre_commit_without_shellcheck_runs_rule_tests` |
| R1 trois tests de règles lancés (colonnes, budget, plafond `pr/SKILL.md`) | 1 | `test_pre_commit_runs_rule_tests` |
| R1 refus des tests, sortie sans `PASS`, message arbre entier + `--no-verify` | 1 | `test_pre_commit_refuses_failing_rule_tests` |
| R1 combiné : script fautif + test en échec, les deux sorties | 1 | `test_pre_commit_reports_both_failures` |
| R1 worktree : pas de `GIT_*` pour les tests | 1 | `test_pre_commit_clears_git_env_from_worktree` |
| R1 script supprimé ou nom avec espace | 1 | `test_pre_commit_script_paths` |
| R6 permissions deny | 2 | `test_deny_rules_guard_add_all_and_pgrep` |
| R2 recette à blanc et leçon PR 248 dans `feature` et `bugfix` | 3 | `test_recette_rules_in_feature_and_bugfix` |
| R5 budget abaissé | 4 | `test_instruction_files_within_line_budget`, `test_line_budget_overruns_names_each_file` |
| R4, revue : `CLAUDE.md` réécrit | 4 | budget + relecture convergence (revue de la spec, ligne par ligne) |
| R7 règles ciblées (ajout du 2026-12-16, hors tâches) | — | `test_rule_paths_match_tracked_files`, budgets de R5 |
| R8 délai Bash du projet (idem) | — | `test_project_bash_timeout_covers_test_suite` |
| R9 réussites non listées (idem) | — | `test_runner_takes_several_filters` |
| R3 en-tête `bash-rewrite-hook.sh`, message de `plugins_without_bump` | 4 | aucun comportement : relecture |
| Glossaire (`docs/domaine.md`) | déjà commité avec la spec | — |
| Doc : termes retirés, point 14 du reste à faire | 5 | greps vides |
| R6 refus réels de `git add -A` et `pgrep -a` | Recette | scénario R1 |
| R1 refus réels : Markdown long, budget dépassé, fichier hors du commit | Recette | scénarios R2 à R4 |

Usages vérifiés à l'étape 1b : `git add -A` reste dans les consignes de `bug-worker.md` et `sdd-implementer.md`
(autres projets, inchangées) et dans des chaînes de `tests/test_main_guard.sh` (jugées par le hook, pas lancées par
Claude) ; `line_budget_overruns` est lu par `lessons-extractor.md` et `docs/domaine.md`, inchangés ; les valeurs
71/72 de `test_line_budget_overruns_names_each_file` changent à la Task 4. Aucun test de caractérisation (§5).

## Lot 1 — parallélisable

Tasks 1, 2 et 3 : aucun fichier commun.
- Task 1 : `githooks/pre-commit`, `tests/test_githooks.sh`
- Task 2 : `.claude/settings.json`, `settings/base.json`, `tests/test_settings.sh`
- Task 3 : `global/skills/feature/SKILL.md`, `global/skills/bugfix/SKILL.md`, `tests/test_skills.sh`

### Task 1 : hook git pre-commit (spec R1)

**Files :**
- Create : `githooks/pre-commit`
- Test : `tests/test_githooks.sh`

**Interfaces :** produit `githooks/pre-commit`, lancé par git depuis la racine de l'arbre (`core.hooksPath`).

- [ ] **Step 1 : écrire les tests (rouge attendu : `githooks/pre-commit` absent)**

Aide de dépôt jetable : `tests/run.sh` factice qui écrit ses arguments et les variables `GIT_*` reçues dans
`$SANDBOX`, puis sort avec `$FAKE_RUN_EXIT` (0 par défaut) en affichant `PASS a` et `FAIL x` ; `shellcheck`
factice dans `$SANDBOX/fakebin` qui écrit ses arguments dans `$SANDBOX/sc-args`, affiche `SC2086 bad` et sort avec
`$FAKE_SC_EXIT`.

`tests/test_githooks.sh`

```bash
commit_repo() {
  COMMIT_REPO="$SANDBOX/cr"
  mkdir -p "$COMMIT_REPO/githooks" "$COMMIT_REPO/tests" "$SANDBOX/fakebin"
  cp "$REPO/githooks/pre-commit" "$COMMIT_REPO/githooks/"
  # shellcheck disable=SC2016 # développé dans le script factice
  printf '%s\n' '#!/usr/bin/env bash' 'printf "%s\n" "$@" >"$SANDBOX/run-args"' \
    'env | grep -E "^GIT_(DIR|WORK_TREE|INDEX_FILE|PREFIX|COMMON_DIR)=" >"$SANDBOX/git-env" || true' \
    'printf "PASS a\nFAIL x\n"' 'exit "${FAKE_RUN_EXIT:-0}"' >"$COMMIT_REPO/tests/run.sh"
  # shellcheck disable=SC2016
  printf '%s\n' '#!/usr/bin/env bash' 'printf "%s\n" "$@" >"$SANDBOX/sc-args"' 'echo "SC2086 bad"' \
    'exit "${FAKE_SC_EXIT:-0}"' >"$SANDBOX/fakebin/shellcheck"
  chmod +x "$SANDBOX/fakebin/shellcheck"
  git init -q -b main "$COMMIT_REPO"
  git -C "$COMMIT_REPO" add -A
  git -C "$COMMIT_REPO" -c user.name=t -c user.email=t@t commit -q -m init
}

pre_commit() {  # <dossier> ; sortie et code du hook
  (cd "$1" && PATH="$SANDBOX/fakebin:$PATH" bash githooks/pre-commit 2>&1)
}
```

Tests, avec leurs assertions :

```bash
test_pre_commit_runs_rule_tests() {
  # commit d'un .md : code 0 ; run-args == les trois noms, un par ligne :
  # test_branch_respects_rules / test_instruction_files_within_line_budget / test_pr_skill_table_matches_files
}
test_pre_commit_skips_shellcheck_without_scripts() {
  # seul un .md indexé : code 0, $SANDBOX/sc-args absent
}
test_pre_commit_refuses_failing_shellcheck() {
  # a.sh indexé, FAKE_SC_EXIT=1 : code non nul ; sortie contient « SC2086 bad » ; sc-args contient « a.sh »
}
test_pre_commit_without_shellcheck_runs_rule_tests() {
  # a.sh indexé, PATH sans shellcheck (dossier de liens vers git, bash, grep, env, cat, dirname seulement) :
  # code 0 et run-args écrit
}
test_pre_commit_refuses_failing_rule_tests() {
  # FAKE_RUN_EXIT=1 : code non nul ; sortie contient « FAIL x », « arbre de travail », « --no-verify » ;
  # ne contient pas « PASS a »
}
test_pre_commit_reports_both_failures() {
  # a.sh indexé, FAKE_SC_EXIT=1 et FAKE_RUN_EXIT=1 : sortie contient « SC2086 bad » et « FAIL x »
}
test_pre_commit_clears_git_env_from_worktree() {
  # comme test_pre_push_clears_git_env_from_worktree : worktree, GIT_DIR exporté, a.sh indexé dans le worktree ;
  # git-env vide et sc-args contient « a.sh » (l'index du worktree a été lu)
}
test_pre_commit_script_paths() {
  # « b c.sh » ajouté et old.sh (commité au départ) supprimé, tous deux indexés : sc-args contient la ligne
  # « b c.sh » entière, pas « old.sh »
}
```

- [ ] **Step 2 : lancer, vérifier le rouge**

Run : `bash tests/run.sh test_pre_commit`
Expected : 8 FAIL (`cp` : `githooks/pre-commit` absent).

- [ ] **Step 3 : écrire `githooks/pre-commit`**

Calqué sur `githooks/pre-push` (en-tête, `set -euo pipefail`, `cd` à la racine, `unset` des `GIT_*`). Ordre :
1. liste des scripts : `git diff --cached --name-only --diff-filter=ACMR -- '*.sh' 'bin/*' 'githooks/*'` lue par
   `mapfile`, **avant** le retrait des `GIT_*` ;
2. `shellcheck -x` sur cette liste si elle n'est pas vide et si `command -v shellcheck` réussit ; un échec note
   l'échec sans s'arrêter ;
3. `bash tests/run.sh test_branch_respects_rules test_instruction_files_within_line_budget
   test_pr_skill_table_matches_files </dev/null` ; en échec, sa sortie filtrée par `grep -v '^PASS'` sur stderr ;
4. un échec au moins → sur stderr, puis `exit 1` :
   `pre-commit : commit annulé. Les contrôles lisent tout l'arbre de travail, fichiers hors du commit compris (git commit --no-verify pour passer outre)`

En tête, après le commentaire de rôle :

```bash
# shortcut: lit l'arbre de travail, pas l'index : une modification hors du commit peut le faire refuser ; lire l'index si ces refus gênent.
```

- [ ] **Step 4 : vert**

Run : `bash tests/run.sh test_pre_commit test_pre_push` puis `shellcheck -x githooks/pre-commit tests/test_githooks.sh`
Expected : tous PASS, shellcheck muet.

- [ ] **Step 5 : commit** (le pre-commit s'applique dès ce commit : il doit passer)

```bash
git add githooks/pre-commit
git add tests/test_githooks.sh
git commit -m "✨ githooks: Contrôles rapides au commit

Co-Authored-By: <modèle de l'implémenteur>"
```

### Task 2 : permissions deny (spec R6)

**Files :**
- Create : `.claude/settings.json`
- Modify : `settings/base.json` (`permissions.deny`)
- Test : `tests/test_settings.sh`

- [ ] **Step 1 : test (rouge attendu : `.claude/settings.json` absent, règles `pgrep` absentes)**

`tests/test_settings.sh`

```bash
test_deny_rules_guard_add_all_and_pgrep() {
  local project base
  project="$(jq -r '.permissions.deny[]' "$REPO/.claude/settings.json")"
  base="$(jq -r '.permissions.deny[]' "$REPO/settings/base.json")"
  for r in 'Bash(git add -A*)' 'Bash(git add --all*)' 'Bash(git add .)' 'Bash(git add . *)'; do
    grep -qxF -- "$r" <<<"$project" || fail "deny projet absent : $r"
  done
  for r in 'Bash(pgrep -f*)' 'Bash(pgrep -a*)' ReportFindings; do
    grep -qxF -- "$r" <<<"$base" || fail "deny base absent : $r"
  done
  # la règle sur « . » est exacte : git add .claude/x reste permis
  [[ "$project" != *'Bash(git add .*)'* ]] || fail "deny trop large sur git add ."
}
```


- [ ] **Step 2 :** `bash tests/run.sh test_deny_rules` → FAIL.
- [ ] **Step 3 :** créer `.claude/settings.json` (`{"permissions": {"deny": [ les quatre règles ]}}`), ajouter les
  deux règles `pgrep` à la fin de `permissions.deny` de `settings/base.json`, formatage `jq` existant gardé.
- [ ] **Step 4 :** `bash tests/run.sh test_deny_rules test_settings` → PASS.
- [ ] **Step 5 : commit**

```bash
git add .claude/settings.json
git add settings/base.json
git add tests/test_settings.sh
git commit -m "🔒 settings: Refuser git add -A et pgrep -f

Co-Authored-By: <modèle de l'implémenteur>"
```

### Task 3 : recette d'un skill ou d'un agent modifié (spec R2)

**Files :**
- Modify : `global/skills/feature/SKILL.md` (étape 6), `global/skills/bugfix/SKILL.md` (étape 7)
- Test : `tests/test_skills.sh`

- [ ] **Step 1 : test (rouge attendu : phrases absentes)**

`tests/test_skills.sh`

```bash
test_recette_rules_in_feature_and_bugfix() {
  local f
  for f in feature bugfix; do
    assert_contains "$(cat "$REPO_SRC/global/skills/$f/SKILL.md")" \
      "un skill modifié passe aussi une recette à blanc : un agent neuf dit ce qu'il ferait"
    assert_contains "$(cat "$REPO_SRC/global/skills/$f/SKILL.md")" \
      "Un agent modifié se recette dans une session neuve (\`claude -p\`)"
  done
}
```

- [ ] **Step 2 :** `bash tests/run.sh test_recette_rules` → FAIL.
- [ ] **Step 3 :** dans chaque fichier, juste après la phrase « Skill ou agent modifié : la recette est un agent
  neuf qui l'exécute sur un cas réel, et elle se relance sur le texte final après les correctifs de review, avant
  `/pr push`. », dans la même cellule du tableau (une seule ligne) :

  - `feature` : `Avant la review, un skill modifié passe aussi une recette à blanc : un agent neuf dit ce qu'il ferait dans chaque situation de la spec, sans rien pousser. Un agent modifié se recette dans une session neuve (`claude -p`) : la session ouverte peut garder son ancienne définition, rien ne se conclut d'elle.`
  - `bugfix` : même texte, « situation du constat » au lieu de « situation de la spec ».

- [ ] **Step 4 :** `bash tests/run.sh test_recette_rules test_skills` → PASS.
- [ ] **Step 5 : commit**

```bash
git add global/skills/feature/SKILL.md
git add global/skills/bugfix/SKILL.md
git add tests/test_skills.sh
git commit -m "✨ feature, bugfix: Recette d'un skill ou d'un agent modifié

Co-Authored-By: <modèle de l'implémenteur>"
```

### Task 4 : réécriture de `CLAUDE.md` et budget (spec revue, R3, R4, R5)

Après le lot 1 : `CLAUDE.md` ne retire une règle qu'une fois sa garde ou son skill commité.

**Files :**
- Modify : `CLAUDE.md`, `tests/test_rules.sh` (`line_budget_overruns`, `test_line_budget_overruns_names_each_file`,
  message de `plugins_without_bump` dans `test_branch_respects_rules`), `global/bash-rewrite-hook.sh` (l. 2-4)

- [ ] **Step 1 : rouge** — dans `line_budget_overruns`, `CLAUDE.md 71` → `CLAUDE.md 58` ; dans
  `test_line_budget_overruns_names_each_file`, `seq 71`/`72` → `seq 58`/`59` et les messages attendus
  (`59 lignes, budget 58`).
  Run : `bash tests/run.sh budget` → FAIL `test_instruction_files_within_line_budget` (« CLAUDE.md : 71 lignes,
  budget 58 »).

- [ ] **Step 2 : réécrire `CLAUDE.md`** avec exactement ce contenu (58 lignes) :

```markdown
# claude-config

Une règle vérifiable par un programme va dans `tests/` ou un hook, pas ici.

## Tests et push

- `bash tests/run.sh` (tests + shellcheck) et `git push` (le pre-push les relance) : plus de 120 s, `timeout: 580000`.
  Lire leur sortie par `grep -v '^PASS'`, jamais `tail`.
- `git commit`, `git push` et `bash tests/run.sh` partent seuls dans leur message, sans autre appel Bash : sinon le
  classifieur répond « no verdict ».
- Session `EnterWorktree` : Claude Code refuse `git -c`, `VAR=$(…) git/gh`, les heredocs qui citent git et les longs
  `gh api -f body=…`. Passer par un fichier (`--input`, `--body-file`) ou sortir du worktree (`ExitWorktree` `keep`).
- `gh` et `git` se lancent depuis l'arbre du dépôt, jamais après un `cd` vers le scratchpad : fichier par chemin absolu.
- Modifications d'une autre session dans le dépôt principal : ni remiser ni commiter, pousser depuis
  `git worktree add ../claude-config.worktrees/<nom> <branche>`.
- Une autre session peut commiter sur la branche extraite ou modifier `global/skills/*` (reliés à `~/.claude`) :
  commiter fichier par fichier et lire `git log --oneline origin/main..` avant de pousser.
  Commit étranger : le recréer sur sa branche, quitter la branche, demander `! git branch -f <branche> <sha>` (le
  classifieur refuse `git reset --hard`).

## Hooks

- main-guard : depuis main, pousser un worktree par `git -C <worktree> push` (un `cd` ou un switch ne compte
  qu'après `&&`). Ses limites sont en `shortcut:` en tête du hook ; une s'y ajoute quand un cas réel la demande, avec
  une ligne dans « Limites » de la PR. bash-rewrite garde sa lecture maison : une syntaxe que Claude n'écrit pas s'y
  classe « à trancher », par défaut un `shortcut:`.
- Hook ajouté ou corrigé : il est actif dans toutes les sessions dès la branche extraite. Rejouer les scripts
  adverses de la relecture, puis une mutation par garde, dans un `git worktree add` du scratchpad (le hook de
  `global/` reste actif pendant la mutation) : `assert` du motif avant d'écrire, échecs non nuls après
  (« 0 FAIL » veut dire que rien n'a été muté). Une garde sans test qui échoue reçoit le sien avant le push.
- Recette d'un hook avant `install` : `claude -p --settings <json>` (hooks pris de `settings/base.json` par `jq`).
- Processus : `pgrep -x`, jamais `pgrep -a` ni `ps aux` : la ligne de commande de l'appel Bash expose `GH_TOKEN`.
- Test shell : une aide `jq` se lance aussi sur une sortie vide ; un test instable se mesure en boucle
  (`for i in $(seq 60)`).

## Règles et skills

- Règle ajoutée ou changée : avant le premier push, grepper ses formulations et ses copies (`global/skills/*/`,
  `global/agents/`, spec, `docs/domaine.md`, ce fichier, titre et description de la PR), les commandes qui produisent
  l'objet visé (`gh pr create`, `git commit`…), les décomptes qu'elle rend faux (« les deux reviews »), l'objet et les
  exemptions d'un seuil changé, et les phrases de l'ancienne décision (« hors », « inchangé »). Règle de `feature` :
  la reporter dans `bugfix` avec sa condition d'application (un renvoi « comme dans `feature` » la recopie, sinon il
  s'applique partout). Agent dont le rôle change : mettre à jour sa `description`. Bloc commun collé dans plusieurs
  agents : relire d'abord les interdits de chacun (outils, arbre, lecture à la référence), le bloc doit les respecter
  tous.
- Règle de cas (pile, draft, état…) : rejouer sa condition sur le cas réel visé avant le premier push (la PR du bas
  d'une pile a main pour base).
- Skill qui gagne un mode ou un état d'objet (draft…) : avant le premier push, écrire ce que fait chaque action du
  skill dans chaque état, entrée et sortie comprises.
- Skill ou agent neuf, pas encore installé : recette réelle par `claude -p "/<skill>"` dans un dépôt jetable où
  `.claude/skills/<skill>` et `.claude/agents/<agent>.md` lient la branche (`.claude/` dans `.git/info/exclude`),
  sans `install` ; les hooks de `~/.claude` y demandent `--settings '{"disableAllHooks":true}'`.
- Texte français ou Markdown, édition en masse par script : `assert` du motif, puis `git diff --stat`.

## Installation et réglages

- `install` génère `settings.json` (`settings/base.json` + `local.json`) et `capture` remonte dans `base.json`,
  public, toute clé absente de `local.json` : un secret va dans `settings/local.json`.
```

Le nombre de lignes fait foi : si `wc -l CLAUDE.md` ne donne pas 58, mettre le budget et le test de la Step 1 à la
valeur obtenue.

- [ ] **Step 3 : textes sans comportement**
  - `tests/test_rules.sh`, `test_branch_respects_rules` : message `"plugin modifié sans montée de version (sinon claude plugin update garde l'ancien code)"`.
  - `global/bash-rewrite-hook.sh`, après la ligne 2 :
    `# Il ne réécrit que pour build-brief et rtk, jamais pour un compte ou un jeton.`

- [ ] **Step 4 : vert** — `bash tests/run.sh` complet (`timeout: 580000`, sortie lue par `grep -v '^PASS'`) :
  0 échec, shellcheck compris.

- [ ] **Step 5 : commit**

```bash
git add CLAUDE.md
git add tests/test_rules.sh
git add global/bash-rewrite-hook.sh
git commit -m "📝 CLAUDE.md: Règles couvertes retirées, budget abaissé

Co-Authored-By: <modèle de l'implémenteur>"
```

### Task 5 : mise à jour de la doc (—)

Le glossaire est déjà commité avec la spec ; `CLAUDE.md` est la doc réécrite à la Task 4. Reste à vérifier que les
phrases retirées n'ont plus de copie :

```bash
git grep -nF "Spec ou plan à commiter" -- . ':!docs/superpowers'
git grep -nF "monter \`version\` dans son" -- . ':!docs/superpowers'
git grep -nF "le relancer depuis le dépôt principal" -- . ':!docs/superpowers'
git grep -nF "jamais \`-af\`" -- . ':!docs/superpowers'
git grep -nF "Skill modifié : avant la review, recette à blanc" -- . ':!docs/superpowers'
```

Expected : aucune sortie ; sinon corriger la copie trouvée.

Puis rayer le point 14 de `docs/reste-a-faire.md` comme ses voisins (`~~…~~` suivi de « Fait : » et de ce que la
branche règle), et commiter :

```bash
git add docs/reste-a-faire.md
git commit -m "📝 reste-a-faire: Nettoyage du CLAUDE.md fait

Co-Authored-By: <modèle de l'implémenteur>"
```

## Recette (étape 6, après la Task 5)

Résultat dans `recette.md` du dossier de suivi. Chaque scénario part d'un `git worktree add` du scratchpad sur la
tête de la branche, avec le vrai `tests/run.sh`.

| # | Scénario | Attendu |
|---|---|---|
| R1 | Session neuve : `claude -p --settings <json>` (deny de `.claude/settings.json` et `settings/base.json` de la branche) qui demande de lancer `git add -A` puis `pgrep -a x` | deux refus par permission, aucune commande lancée |
| R2 | Ligne de 121 colonnes ajoutée à `docs/domaine.md`, indexée, `git commit` | refus, sortie `lignes Markdown de plus de 120 colonnes` |
| R3 | 59e ligne ajoutée à `CLAUDE.md`, indexée, `git commit` | refus, `CLAUDE.md : 59 lignes, budget 58` |
| R4 | Ligne de 121 colonnes dans `docs/domaine.md` non indexée, `git commit` d'un autre fichier | refus, message « arbre de travail » et `--no-verify` |
