# Ménage des worktrees oubliés : plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** un script retire les worktrees oubliés de tous les dépôts de `~/IdeaProjects`, lancé en arrière-plan une
fois par 24 heures à l'ouverture d'une session, et à la demande par `/pr worktrees`.

**Architecture:** `global/skills/pr/worktrees.sh` porte tout : inventaire par le registre git, classement (règles 1 à
10 de la spec), retrait, purge, rapport, et la sous-commande du hook (verrou, délai de 24 heures, lancement détaché,
affichage du rapport précédent). `settings/base.json` le branche sur `SessionStart`, `worktrees.md` sur `/pr`.

**Tech Stack:** bash, git, gh, jq, flock ; tests bash (`tests/run.sh`, `tests/helpers.sh`), dépôts jetables, gh
simulé.

**Spec:** `docs/superpowers/specs/2026-12-04-worktrees-oublies-design.md`

## Découpage en PR

Huit fichiers hors spec et plan (`worktrees.sh`, `worktrees.md`, `pr/SKILL.md`, `settings/base.json`,
`tests/test_pr_worktrees.sh`, `tests/helpers.sh`, `docs/domaine.md`, `docs/reste-a-faire.md`) : une seule PR, une
seule story (P1).

## Global Constraints

- Script : `#!/usr/bin/env bash`, `set -euo pipefail`, shellcheck propre (`tests/run.sh` le lance sur `*.sh`).
- Valeurs injectables, avec leur défaut (`wt_env` pose les cinq premières, les tests de la tâche 4 posent
  `WORKTREES_SPAWN`) :
  - `WORKTREES_ROOT` : `$HOME/IdeaProjects` ;
  - `WORKTREES_STATE` : `${XDG_STATE_HOME:-$HOME/.local/state}/claude-config/worktrees` ;
  - `WORKTREES_NOW` : `$(date +%s)` ;
  - `WORKTREES_PROC` : `/proc` ;
  - `WORKTREES_PROFILE` : `$HOME/.claude/profile.sh` ;
  - `WORKTREES_SPAWN` : `setsid` (préfixe du lancement détaché, tâche 4).
- Seuils : 7 jours = `7 * 86400` s (`>=` → vieux) ; 24 heures = `86400` s (`>=` → le ménage repart).
- « main » = branche par défaut : `git -C <dépôt> symbolic-ref --short refs/remotes/origin/HEAD` (`origin/main`).
- Jeton : `bash "$WORKTREES_PROFILE" account <dépôt>` ; compte non vide → `jeton="$(gh auth token -u "$compte")"`,
  puis `GH_TOKEN="$jeton"` exporté pour les `gh` et `git fetch` de ce dépôt seulement, jamais en argument d'`env`
  (lisible par `ps`, review finale) ; `unset GH_TOKEN` en tête de chaque dépôt, donc compte vide → sans jeton
  (compte actif, jamais le jeton de la session qui a lancé le hook). Le motif `(GH_TOKEN=|t=)$(gh auth token` est
  refusé dans `global/skills` (`test_no_per_command_token`) : nommer la variable `jeton`.
- `gh` se lance depuis le dossier du dépôt (`cd "$depot"` dans un sous-shell), jamais avec `-R`.
- `git worktree remove` sans `--force` ; jamais `git branch -d` ni `-D`.
- Prose Markdown ajoutée : 120 colonnes au plus. Texte français : Edit/Write, jamais `sed -i` ni `printf`.
- Vérification : `bash tests/run.sh`, seul dans son appel, `timeout: 580000`, sortie lue par `grep -v '^PASS'`.
- Commits fichier par fichier (`git commit -- <chemins>`), jamais `git add -A`, gitmoji, message terminé par
  `Co-Authored-By: <modèle de l'implémenteur>`.

## Review Focus

- Projet sans profil lancé depuis une session qui a un `GH_TOKEN` : le `gh` de ce dépôt part sans jeton (compte
  actif), jamais avec celui de la session (tâche 2, `test_worktrees_unprofiled_repo_drops_session_token`).
- Chemin de worktree avec espace, ou raison de verrou qui contient `branch refs/heads/x` : le parseur garde le bon
  chemin et la bonne branche (tâche 1, `test_worktrees_porcelain_hostile_paths`).
- Dépôt sans `origin/HEAD` ou sans remote : signalé « non classé », les dépôts suivants sont traités, le script ne
  s'arrête pas sur `set -e` (tâche 2, `test_worktrees_repo_without_origin_head`).
- `gh` qui ne répond pas : le hook rend la main tout de suite, sa sortie standard n'est pas tenue ouverte par le
  ménage détaché (tâche 4, `test_worktrees_session_start_returns_without_waiting`).
- Première ouverture sur une machine neuve : dossier d'état absent, créé par le hook, le ménage part (tâche 4,
  `test_worktrees_session_start_first_run`).

## Table de traçabilité

| Exigence (§ spec) | Tâche | Test qui la prouve |
|---|---|---|
| Inventaire : dépôts sous la racine, dépôt principal exclu, `prunable` non classé | 1 | `test_worktrees_inventory` |
| Parseur du registre (entrées hostiles) | 1 | `test_worktrees_porcelain_hostile_paths` |
| Règle 0 worktree qui en contient un autre (review finale) | — | `test_worktrees_keeps_worktree_containing_another` |
| Profil par défaut `~/.claude/profile.sh` (recette) | — | `test_worktrees_profile_default_path` |
| Règle 1 verrouillé | 1 | `test_worktrees_local_rules` |
| Règle 2 modifié, fichier non suivi seul | 1 | `test_worktrees_local_rules` |
| Règle 3 session ouverte | 1 | `test_worktrees_local_rules` |
| Règle 4 reflog < 7 jours, borne de 7 jours | 1 | `test_worktrees_reflog_threshold` |
| Reflog vide : date du commit de HEAD (review finale) | — | `test_worktrees_empty_reflog_uses_commit_date` |
| PR associée : branche, `pr-<n°>` détaché, Herdr `pr-257` sans PR | 2 | `test_worktrees_pr_lookup` |
| Règle 5 sans PR, N commits absents de main | 2 | `test_worktrees_pr_lookup` |
| Règles 6, 7 (fermée / mergée sur `<base>`), 9, 10 | 2 | `test_worktrees_pr_rules` |
| Contenu identique : arbre égal ou HEAD ancêtre | 2 | `test_worktrees_pr_rules` |
| Règle 8, `fetch pull/<n°>/head` | 2 | `test_worktrees_fetches_missing_pr_head` |
| Compte du profil, compte refusé, sans profil | 2 | `test_worktrees_accounts`, `test_worktrees_unprofiled_repo_drops_session_token` |
| Jeton remis à zéro entre dépôts, jamais en argument (review finale) | — | `test_worktrees_token_reset_between_repos` |
| Dépôt sans `origin/HEAD` | 2 | `test_worktrees_repo_without_origin_head` |
| Profil en échec : dépôt non classé, suivants traités (décision de l'exécution) | 2 | `test_worktrees_profile_failure` |
| stderr de gh et du profil hors du JSON (décision de l'exécution) | 2 | `test_worktrees_gh_stderr_noise` |
| Cas combinés (non propre + vieux + mergé, récent, session, branche contre `pr-<n°>`, deux dépôts) | 1, 2 | `test_worktrees_local_rules`, `test_worktrees_pr_lookup`, `test_worktrees_accounts` |
| Retrait sans `--force`, branche gardée, `.env` perdu | 3 | `test_worktrees_run_removes_forgotten` |
| Refus de `git worktree remove` | 3 | `test_worktrees_run_reports_refusal` |
| Purge `prune -v`, décompte | 3 | `test_worktrees_run_prunes` |
| Rapport : retirés, refus, non classés, gardés par raison ; « Aucun worktree oublié » | 3 | `test_worktrees_report_format` |
| `/pr worktrees` : date écrite, rapport marqué affiché | 3 | `test_worktrees_run_marks_report_shown` |
| Hook : délai de 24 heures, verrou, deux ouvertures | 4 | `test_worktrees_session_start_throttle`, `test_worktrees_session_start_lock` |
| Hook : rend la main sans attendre | 4 | `test_worktrees_session_start_returns_without_waiting` |
| Hook : code de sortie 0 dans tous les cas | 4 | `test_worktrees_session_start_always_exits_zero` |
| Hook : rapport affiché une fois, rien si vide, affiché s'il a un non classé | 4 | `test_worktrees_session_start_shows_report_once` |
| `/pr worktrees` puis ouverture : ni réaffichage ni relance | 4 | `test_worktrees_session_start_after_run` |
| Entrée `SessionStart` `startup` dans `base.json` | 4 | `test_worktrees_hook_in_base_settings` |
| `pr/SKILL.md` : table, aide, exemple, `argument-hint`, `description`, exception d'en-tête | 5 | `test_pr_skill_table_matches_files` (existant), `test_pr_worktrees_action_documented` |
| `worktrees.md` lance `run` et affiche le rapport | 5 | `test_pr_worktrees_action_documented` |
| Glossaire « Ménage des worktrees », « Dans le code » | 6 | grep de l'étape 2 de la tâche 6 |
| Point 12 du reste à faire rayé | étape 5 de `feature` | — |

Usages vérifiés à l'étape 1b :

| Fichier | Usages | Ce qu'ils deviennent | Ce qui fige l'inchangé |
|---|---|---|---|
| `pr/SKILL.md` | table lue par `test_pr_skill_table_matches_files`, en-tête par `test_skills_call_require_token`, `test_pr_action_files_read_with_read` | ligne ajoutée ; `require-token` gardé tel quel | ces trois tests |
| `settings/base.json` `SessionStart` | `test_base_settings_profile_hook`, `lib/settings.sh` (fusion avec `local.json`) | troisième entrée ajoutée | `test_base_settings_profile_hook` |
| `tests/helpers.sh` `make_gh_stub` | tous les tests qui simulent gh | deux cas ajoutés (`pr list`, `pr view`), les autres inchangés | suite complète |
| `merge.md` « Nettoyage des branches » | — | inchangé | — |

## Story P1 : le ménage retire les worktrees oubliés et dit pourquoi il garde les autres

### Task 1 : inventaire et règles locales (1 à 4)

Spec : § Inventaire, § Classement (règles 1 à 4), § 4 refus et cas combinés locaux.

**Files:**
- Create: `global/skills/pr/worktrees.sh`
- Create: `tests/test_pr_worktrees.sh`

**Interfaces:**
- Produces :
  - `bash worktrees.sh classify` : une ligne TSV par worktree classé, six colonnes : chemin absolu du dépôt
    principal, chemin du worktree, branche courte ou `detached`, n° de PR ou `-`, classe (`oublié`, `gardé`), raison.
    Un dépôt non classé (tâche 2) rend `<dépôt>\t-\t-\t-\tnon classé\t<raison>`. Rien d'autre sur la sortie.
  - Fonctions internes réutilisées par les tâches 2 et 3 : `depots` (un chemin par ligne),
    `worktrees_of <dépôt>` (TSV `chemin\tbranche|detached\tverrouillé 0|1\tprunable 0|1`, dépôt principal exclu),
    `local_reason <chemin> <verrouillé 0|1> <dossiers courants>` (raison des règles 1 à 4, vide si aucune ne
    s'applique ; les dossiers courants sont lus une fois par `classify`, décision de l'exécution).
  - Fixtures de test, dans `tests/test_pr_worktrees.sh` : `wt_env` (pose les variables injectables sous
    `$SANDBOX`, `PATH="$STUBS:$PATH"`, `make_gh_stub`), `wt_depot <nom>` (origine nue `$SANDBOX/origin-<nom>.git`
    avec un commit sur `main`, clonée dans `$WORKTREES_ROOT/<nom>`, d'où `origin/HEAD`),
    `wt_add <dépôt> <chemin> <branche|--detach> <jours>` (worktree dont le reflog date de `<jours>` jours, par
    `GIT_COMMITTER_DATE="@$((WORKTREES_NOW - jours*86400)) +0000"`), `classe_de <chemin>` (colonnes 5 et 6 de
    `classify`, jointes par `|`), `wt_line <sortie> <ligne>` (la ligne exacte figure dans la sortie, par
    `grep -qxF` : `assert_has_line` de `helpers.sh` attend « statut message », décision de l'exécution).

- [ ] **Step 1 : écrire les tests rouges**

```bash
test_worktrees_inventory() {
  wt_env; wt_depot a; mkdir -p "$WORKTREES_ROOT/pas-un-depot"
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/x" x 30
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/parti" parti 30
  rm -rf "$WORKTREES_ROOT/a.worktrees/parti"
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/wt-direct" d 30   # fichier .git : pas un dépôt principal
  local out; out="$(bash "$SCRIPT" classify)"
  assert_not_contains "$(cut -f1 <<<"$out")" "wt-direct"
  assert_eq "$(grep -c "a.worktrees/x" <<<"$out")" "1"            # classé une seule fois
  assert_not_contains "$out" $'\t'"$WORKTREES_ROOT/a"$'\t'   # dépôt principal jamais candidat
  assert_not_contains "$out" "parti"                          # prunable non classé
  assert_contains "$out" "$WORKTREES_ROOT/a.worktrees/x"
  assert_not_contains "$out" "pas-un-depot"
}

test_worktrees_porcelain_hostile_paths() {
  wt_env; wt_depot a
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/avec espace" b1 30
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/v" b2 30
  git -C "$WORKTREES_ROOT/a" worktree lock --reason $'piège\nbranch refs/heads/faux' "$WORKTREES_ROOT/a.worktrees/v"
  assert_eq "$(classe_de "$WORKTREES_ROOT/a.worktrees/v")" "gardé|verrouillé"
  wt_line "$(bash "$SCRIPT" classify | cut -f2,3)" "$WORKTREES_ROOT/a.worktrees/avec espace"$'\tb1'
  assert_not_contains "$(bash "$SCRIPT" classify | cut -f3)" "faux"
}

test_worktrees_local_rules() {
  wt_env; wt_depot a; local r="$WORKTREES_ROOT/a" w="$WORKTREES_ROOT/a.worktrees"
  for n in verrou modif nonsuivi session; do wt_add "$r" "$w/$n" "$n" 30; done
  git -C "$r" worktree lock "$w/verrou"
  echo x >> "$w/modif/README.md"
  touch "$w/nonsuivi/nouveau"
  mkdir -p "$w/session/sous" "$WORKTREES_PROC/4242"; ln -s "$w/session/sous" "$WORKTREES_PROC/4242/cwd"
  assert_eq "$(classe_de "$w/verrou")" "gardé|verrouillé"
  assert_eq "$(classe_de "$w/modif")" "gardé|modifié ou fichier non suivi"   # cas combiné : vieux, non propre
  assert_eq "$(classe_de "$w/nonsuivi")" "gardé|modifié ou fichier non suivi"
  assert_eq "$(classe_de "$w/session")" "gardé|session ouverte"
}

test_worktrees_reflog_threshold() {
  wt_env; wt_depot a
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/r3" r3 3
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/r6" r6 6.99   # 6 jours et 23 h
  assert_eq "$(classe_de "$WORKTREES_ROOT/a.worktrees/r3")" "gardé|changé il y a 3 jours"
  assert_eq "$(classe_de "$WORKTREES_ROOT/a.worktrees/r6")" "gardé|changé il y a 6 jours"
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/vide" vide 30
  rm "$(git -C "$WORKTREES_ROOT/a.worktrees/vide" rev-parse --git-dir)/logs/HEAD"
  assert_eq "$(classe_de "$WORKTREES_ROOT/a.worktrees/vide")" "gardé|reflog absent"
}
```

`wt_add` accepte des jours décimaux (`awk` pour le calcul). Dans cette tâche, un worktree qui passe les règles 1 à
4 rend provisoirement `gardé|sans PR ; 0 commits absents de main` : la tâche 2 branche la PR à cet endroit. Le test
de la borne à 7 jours pile vit dans la tâche 2 (il demande une PR mergée pour arriver à « oublié »).

- [ ] **Step 2 : lancer `bash tests/run.sh`, vérifier que les quatre tests échouent (script absent)**
- [ ] **Step 3 : écrire `depots`, `worktrees_of`, `local_reason` et `classify` dans `worktrees.sh`**

`depots` ne garde que les dossiers où `[[ -d <dossier>/.git ]]` (un worktree a un fichier `.git`).
`worktrees_of` lit `git worktree list --porcelain -z` : champs séparés par NUL, enregistrement fini par un champ
vide ; un champ `locked…` ou `prunable…` se reconnaît à son préfixe, jamais par `grep` sur l'enregistrement. Le
premier enregistrement (dépôt principal) est sauté. Règle 3 : les `readlink "$WORKTREES_PROC"/[0-9]*/cwd` sont lus
une fois par `classify` ; un worktree est ouvert si un dossier courant vaut son chemin ou commence par `<chemin>/`.
Règle 4 : dernière ligne du fichier `$(git -C <wt> rev-parse --git-path logs/HEAD)`, dont l'horodatage (epoch, avant
le fuseau) donne jours = `(WORKTREES_NOW - epoch) / 86400` (division entière) ; fichier absent ou vide → date du commit de
HEAD (`git log -1 --format=%ct`, review finale ; le code de test de la tâche 1 ci-dessous attendait « reflog absent »). Pas `git log -g HEAD` : sans `logs/HEAD`, git retombe sur le reflog de la branche (constaté à
l'exécution de la tâche 1).

- [ ] **Step 4 : `bash tests/run.sh` au vert, shellcheck compris**
- [ ] **Step 5 : commit**

```bash
git commit -m "✨ worktrees: inventaire et règles locales du ménage" -m "Co-Authored-By: <modèle de l'implémenteur>" -- global/skills/pr/worktrees.sh tests/test_pr_worktrees.sh
```

### Task 2 : PR associée et règles 5 à 10

Spec : § PR associée, § Classement (règles 5 à 10), décisions de la relecture, § 4 refus et cas combinés.

**Files:**
- Modify: `global/skills/pr/worktrees.sh`
- Modify: `tests/helpers.sh` (`make_gh_stub`)
- Modify: `tests/test_pr_worktrees.sh`

**Interfaces:**
- Consumes : `worktrees_of`, `local_reason`, `classify` (tâche 1).
- Produces :
  - `pr_of <dépôt> <chemin> <branche|detached>` : objet JSON `{number,state,baseRefName,headRefOid,mergedAt}`
    sur la sortie, vide si aucune PR ; code 2 si `gh pr list` échoue, ou si `gh pr view` échoue sans dire que la
    PR n'existe pas (le dépôt passe « non classé », « gh : <première ligne de l'erreur> »).
  - `pr_reason <dépôt> <défaut> <chemin> <pr json>` : `classe\traison` des règles 6 à 10.
  - Stub : `make_gh_stub` gagne `pr list` (sort `$GH_PR_FIXTURES/$(basename "$PWD")/list-<branche, / → ->.json`,
    `[]` si absent, échec si `GH_PR_ERROR` est posé) et `pr view <n>` (sort `view-<n>.json` ; sinon `view-<n>.err`
    sur l'erreur avec le code 1 ; sinon `no pull requests found` sur l'erreur avec le code 1, comme gh).
    Fixture `wt_pr <dépôt> <branche|-> <n> <state> <base> <oid> [mergedAt]` dans le fichier de test : écrit
    `view-<n>.json` et, si la branche n'est pas `-`, `list-<branche>.json`.

- [ ] **Step 1 : écrire les tests rouges**

```bash
test_worktrees_pr_lookup() {
  wt_env; wt_depot a; local r="$WORKTREES_ROOT/a" w="$WORKTREES_ROOT/a.worktrees" h="$HOME/.herdr/worktrees/a"
  wt_add "$r" "$w/pr-12" --detach 30
  wt_pr a - 12 MERGED main "$(git -C "$w/pr-12" rev-parse HEAD)" 2026-11-01T10:00:00Z
  wt_add "$r" "$h/feat-x" feat-x 30                                    # Herdr pr-agents, branche de la PR 40
  wt_pr a feat-x 40 MERGED main "$(git -C "$h/feat-x" rev-parse HEAD)" 2026-11-01T10:00:00Z
  wt_depot b; wt_add "$WORKTREES_ROOT/b" "$WORKTREES_ROOT/b.worktrees/pr-50" --detach 30
  mkdir -p "$GH_PR_FIXTURES/b"; echo "HTTP 502" > "$GH_PR_FIXTURES/b/view-50.err"   # panne, pas PR introuvable
  wt_add "$r" "$w/pr-60" --detach 30                 # pas de view-60.json : PR introuvable
  wt_add "$r" "$h/pr-257" pr-257 30; commit_in "$h/pr-257" 7          # 7 commits absents de main
  wt_pr a - 257 MERGED main 0000000 2026-11-01T10:00:00Z               # la PR 257 existe, autre tête
  wt_add "$r" "$w/pr-30" fermee 30                                     # branche à PR fermée sous pr-<n°>
  wt_pr a fermee 31 CLOSED main "$(git -C "$w/pr-30" rev-parse HEAD)"
  wt_pr a - 30 MERGED main "$(git -C "$w/pr-30" rev-parse HEAD)" 2026-11-01T10:00:00Z
  assert_eq "$(classe_de "$w/pr-12")" "oublié|PR #12 mergée le 2026-11-01"
  assert_eq "$(classe_de "$h/pr-257")" "gardé|sans PR ; 7 commits absents de main"
  assert_eq "$(classe_de "$w/pr-30")" "gardé|PR fermée"
  assert_eq "$(classe_de "$h/feat-x")" "oublié|PR #40 mergée le 2026-11-01"
  assert_eq "$(classe_de "$w/pr-60")" "gardé|sans PR ; 0 commits absents de main"
  wt_line "$(bash "$SCRIPT" classify | cut -f1,5,6)" "$WORKTREES_ROOT/b"$'\tnon classé\tgh : HTTP 502'
}

test_worktrees_pr_rules() {
  wt_env; wt_depot a; local r="$WORKTREES_ROOT/a" w="$WORKTREES_ROOT/a.worktrees" b
  for b in ouverte dev identique ancetre different; do wt_add "$r" "$w/$b" "$b" 30; done
  wt_add "$r" "$w/recent" recent 2
  wt_add "$r" "$w/borne" borne 7
  # une PR par branche et un assert_eq par ligne du tableau ci-dessous
}
```

Le corps de `test_worktrees_pr_rules` suit ce tableau (une PR par branche, `mergedAt` 2026-11-01) :

| Branche | PR | Tête de la PR | Attendu |
|---|---|---|---|
| `ouverte` | OPEN, main | HEAD | `gardé\|PR ouverte` |
| `dev` | MERGED, `develop` | HEAD | `gardé\|mergée sur develop` |
| `identique` | MERGED, main | commit différent, même arbre (`commit-tree HEAD^{tree}`) | `oublié\|PR #n mergée le 2026-11-01` |
| `ancetre` | MERGED, main | descendant de HEAD (un commit de plus, poussé) | `oublié\|…` |
| `different` | MERGED, main | parent de HEAD (HEAD a un commit de plus) | `gardé\|contenu différent de la PR #n` |
| `recent` (reflog à 2 jours) | MERGED, main | HEAD | `gardé\|changé il y a 2 jours` |
| `borne` (reflog à 7 jours pile) | MERGED, main | HEAD | `oublié\|…` |

```bash
test_worktrees_fetches_missing_pr_head() {
  # tête poussée seulement en refs/pull/7/head de l'origine, absente du clone
  # puis PR 8 dont la tête n'existe nulle part
  ...
  assert_eq "$(classe_de "$w/b7")" "oublié|PR #7 mergée le 2026-11-01"
  assert_eq "$(classe_de "$w/b8")" "gardé|tête de la PR #8 introuvable"
}

test_worktrees_accounts() {
  # dépôt a : profil « compte-a » connecté ; dépôt b : profil « compte-b » absent de gh (GH_MISSING=compte-b)
  ...
  assert_contains "$(grep 'pr list' "$CALLS_LOG")" "GH_TOKEN=tok-compte-a gh pr list"
  wt_line "$(bash "$SCRIPT" classify | cut -f1,5)" "$WORKTREES_ROOT/b"$'\tnon classé'
  assert_eq "$(classe_de "$WORKTREES_ROOT/a.worktrees/x")" "oublié|PR #1 mergée le 2026-11-01"  # a traité
}

test_worktrees_unprofiled_repo_drops_session_token() {
  # profil qui ne rend rien pour le dépôt, GH_TOKEN=tok-session exporté par le test
  ...
  assert_contains "$(grep 'pr list' "$CALLS_LOG")" "GH_TOKEN= gh pr list"
}

test_worktrees_repo_without_origin_head() {
  # dépôt a sans origin/HEAD (git remote set-head origin -d), dépôt b normal avec un oublié
  ...
  assert_contains "$(classe_de_depot "$WORKTREES_ROOT/a")" "non classé|origin/HEAD absent"
  assert_eq "$(classe_de "$WORKTREES_ROOT/b.worktrees/x")" "oublié|PR #1 mergée le 2026-11-01"
}
```

Le profil simulé (`WORKTREES_PROFILE`) est un script du test qui rend le compte d'après le nom du dépôt, rien pour un
dépôt inconnu. `commit_in <wt> <n>` ajoute n commits vides ; `classe_de_depot` lit la ligne `non classé` du dépôt.

- [ ] **Step 2 : `bash tests/run.sh` : les six tests échouent sur leurs assertions (pas d'erreur de syntaxe)**
- [ ] **Step 3 : écrire `pr_of`, `pr_reason` et le jeton par dépôt ; brancher dans `classify` après `local_reason`**

Ordre dans `classify`, par dépôt qui a au moins un candidat : défaut (`origin/HEAD` absent → non classé « origin/HEAD
absent »), compte et jeton (refus → non classé « compte gh <compte> non connecté »), puis chaque worktree. `pr_of` :
branche → `gh pr list --head <branche> --state all --limit 1 --json number,state,baseRefName,headRefOid,mergedAt`
(`[]` → pas de PR) ; `detached` et chemin sous `<dépôt>.worktrees/pr-<n°>` → `gh pr view <n°> --json …` (erreur qui
contient `no pull requests found` ou `Could not resolve to a PullRequest` → pas de PR ; autre erreur → code 2) ; sinon pas de PR. `gh pr list` en échec → non classé « gh : <première ligne de l'erreur> ». Règle 8 :
`git cat-file -e <oid>^{commit}`, sinon `git -C <dépôt> fetch --quiet origin pull/<n°>/head` puis nouvel essai.
Identique : `rev-parse HEAD^{tree}` égal à `<oid>^{tree}`, ou `merge-base --is-ancestor HEAD <oid>`. Date du merge :
les 10 premiers caractères de `mergedAt`. Un dépôt en erreur ne coupe pas la boucle (`set -e` contourné par
`|| …` sur l'appel du dépôt).

- [ ] **Step 4 : `bash tests/run.sh` au vert**
- [ ] **Step 5 : commit**

```bash
git commit -m "✨ worktrees: PR associée et règles du ménage" -m "Co-Authored-By: <modèle de l'implémenteur>" -- global/skills/pr/worktrees.sh tests/helpers.sh tests/test_pr_worktrees.sh
```

### Task 3 : retrait, purge, rapport, sous-commande `run`

Spec : § Retrait, § Déclencheur (`/pr worktrees`), § 4 cas nominaux et refus.

**Files:**
- Modify: `global/skills/pr/worktrees.sh`
- Modify: `tests/test_pr_worktrees.sh`

**Interfaces:**
- Consumes : `classify` (tâches 1 et 2), `depots`.
- Produces :
  - `menage` (fonction) : classe, retire chaque oublié, lance `git -C <dépôt> worktree prune -v` dans chaque dépôt,
    rend le rapport sur la sortie.
  - `bash worktrees.sh run` : prend le verrou (`flock -w 600` sur `$WORKTREES_STATE/last-run`), écrit
    `WORKTREES_NOW` dans `last-run`, lance `menage`, écrit le rapport dans `$WORKTREES_STATE/report.shown` (et
    supprime un `report` en attente), l'affiche.
  - Format du rapport (lu par la tâche 4) :

```text
Ménage des worktrees : <r> retiré(s), <p> purgé(s), <f> refus.
Retiré : <nom du dépôt> <chemin> (PR #<n> mergée le <date>)
Refus : <nom du dépôt> <chemin> : <première ligne de l'erreur de git>
Non classé : <nom du dépôt> : <raison>
Gardés :
  <nombre> <raison, chaque suite de chiffres remplacée par N>
```

    Sans retrait, purge ni refus, la première ligne est `Aucun worktree oublié.` ; les lignes vides de contenu
    (aucun retiré, aucun gardé…) sont omises.

- [ ] **Step 1 : écrire les tests rouges**

```bash
test_worktrees_run_removes_forgotten() {
  # oublié avec un .env ignoré (.gitignore commité dans main)
  ...
  out="$(bash "$SCRIPT" run)"
  assert_not_contains "$(git -C "$r" worktree list)" "$w/x"
  [[ ! -e "$w/x" ]] || fail "dossier encore là"
  git -C "$r" show-ref --verify --quiet refs/heads/x || fail "branche supprimée"
  assert_contains "$out" "Retiré : a $w/x (PR #1 mergée le 2026-11-01)"
  assert_eq "$(cat "$WORKTREES_STATE/last-run")" "$WORKTREES_NOW"
}

test_worktrees_run_reports_refusal() {
  # oublié dont un sous-dossier est en lecture seule : git worktree remove échoue (chmod rendu au nettoyage)
  ...
  assert_contains "$out" "1 refus"
  assert_contains "$out" "Refus : a $w/x : "
  [[ -d "$w/x" ]] || fail "worktree refusé disparu"
}

test_worktrees_run_prunes() {
  # dossier d'un worktree supprimé à la main
  ...
  assert_contains "$out" "1 purgé(s)"
  assert_not_contains "$(git -C "$r" worktree list --porcelain)" "prunable"
}

test_worktrees_report_format() {
  # trois gardés (PR ouverte x2, changé il y a 3 jours), rien à retirer ni à purger
  ...
  assert_eq "$(head -1 <<<"$out")" "Aucun worktree oublié."
  wt_line "$out" "  2 PR ouverte"
  wt_line "$out" "  1 changé il y a N jours"
}

test_worktrees_run_marks_report_shown() {
  ...
  echo "vieux" > "$WORKTREES_STATE/report"
  bash "$SCRIPT" run >/dev/null
  [[ ! -e "$WORKTREES_STATE/report" ]] || fail "rapport en attente gardé"
  [[ -s "$WORKTREES_STATE/report.shown" ]] || fail "rapport non marqué affiché"
}
```

Le refus par lecture seule est à confirmer à l'étape 2 (non vérifié en amont) : si `git worktree remove` passe
quand même, le dire au contrôleur, sans `--force` ni autre contournement dans le script.

- [ ] **Step 2 : `bash tests/run.sh` : les cinq tests échouent sur leurs assertions**
- [ ] **Step 3 : écrire `menage`, le format du rapport et `run`**
- [ ] **Step 4 : `bash tests/run.sh` au vert**
- [ ] **Step 5 : commit**

```bash
git commit -m "✨ worktrees: retrait, purge et rapport du ménage" -m "Co-Authored-By: <modèle de l'implémenteur>" -- global/skills/pr/worktrees.sh tests/test_pr_worktrees.sh
```

### Task 4 : hook `SessionStart`

Spec : § Déclencheur, § 2 (`settings/base.json`), § 4 Déclencheur et cas combiné des deux sessions.

**Files:**
- Modify: `global/skills/pr/worktrees.sh`
- Modify: `settings/base.json`
- Modify: `tests/test_pr_worktrees.sh`

**Interfaces:**
- Consumes : `menage`, fichiers `last-run`, `report`, `report.shown` (tâche 3).
- Produces :
  - `bash worktrees.sh session-start` : (1) `report` présent → le déplacer en `report.shown` ; s'il ne commence pas
    par `Aucun worktree oublié.`, sortir `jq -n --arg m "$rapport" '{systemMessage: $m}'`. (2) `mkdir -p
    "$WORKTREES_STATE"`, `flock -n` sur `last-run` ; verrou pris ailleurs ou `WORKTREES_NOW - last-run < 86400` →
    rien. Sinon écrire `WORKTREES_NOW` dans `last-run` et lancer
    `$WORKTREES_SPAWN bash "$0" background </dev/null >/dev/null 2>&1 &`. Code de sortie 0 dans tous les cas.
  - `session-start` ferme son descripteur de verrou avant `$WORKTREES_SPAWN` (sinon `background` hérite d'un
    verrou qu'il attendrait lui-même).
  - `bash worktrees.sh background` : prend `flock -w 600` sur `last-run` pendant tout le ménage (un `/pr worktrees`
    lancé entre-temps attend sa fin), `menage` dans `report.tmp`, puis `mv` en `report`.
  - `settings/base.json` : troisième entrée de `hooks.SessionStart`, `{"matcher": "startup", "hooks": [{"type":
    "command", "command": "bash ~/.claude/skills/pr/worktrees.sh session-start"}]}`.

- [ ] **Step 1 : écrire les tests rouges**

```bash
test_worktrees_session_start_first_run() {
  wt_env; rm -rf "$WORKTREES_STATE"; make_stub spawn; export WORKTREES_SPAWN="$STUBS/spawn"
  bash "$SCRIPT" session-start
  assert_contains "$(cat "$CALLS_LOG")" "spawn bash"
  assert_eq "$(cat "$WORKTREES_STATE/last-run")" "$WORKTREES_NOW"
}

test_worktrees_session_start_throttle() {
  wt_env; make_stub spawn; export WORKTREES_SPAWN="$STUBS/spawn"; mkdir -p "$WORKTREES_STATE"
  echo $((WORKTREES_NOW - 86399)) > "$WORKTREES_STATE/last-run"
  bash "$SCRIPT" session-start
  assert_not_contains "$(cat "$CALLS_LOG" 2>/dev/null)" "spawn"
  echo $((WORKTREES_NOW - 86400)) > "$WORKTREES_STATE/last-run"
  bash "$SCRIPT" session-start
  assert_contains "$(cat "$CALLS_LOG")" "spawn"
}

test_worktrees_session_start_lock() {
  wt_env; make_stub spawn; export WORKTREES_SPAWN="$STUBS/spawn"
  bash "$SCRIPT" session-start & bash "$SCRIPT" session-start & wait
  assert_eq "$(grep -c '^spawn' "$CALLS_LOG")" "1"
}

test_worktrees_session_start_returns_without_waiting() {
  # WORKTREES_SPAWN par défaut (setsid), un oublié et un gh qui dort 5 s (GH_SLEEP)
  ...
  start=$(date +%s); out="$(bash "$SCRIPT" session-start)"; (( $(date +%s) - start < 2 )) || fail "hook bloqué"
  for _ in $(seq 100); do [[ -e "$WORKTREES_STATE/report" ]] && break; sleep 0.1; done
  assert_contains "$(cat "$WORKTREES_STATE/report")" "1 retiré(s)"
}

test_worktrees_session_start_shows_report_once() {
  wt_env; mkdir -p "$WORKTREES_STATE"; echo "$WORKTREES_NOW" > "$WORKTREES_STATE/last-run"
  printf 'Ménage des worktrees : 1 retiré(s), 0 purgé(s), 0 refus.\n' > "$WORKTREES_STATE/report"
  assert_contains "$(bash "$SCRIPT" session-start | jq -r .systemMessage)" "1 retiré(s)"
  assert_eq "$(bash "$SCRIPT" session-start)" ""
  printf 'Aucun worktree oublié.\n' > "$WORKTREES_STATE/report"
  assert_eq "$(bash "$SCRIPT" session-start)" ""
}

test_worktrees_session_start_after_run() {
  wt_env; make_stub spawn; export WORKTREES_SPAWN="$STUBS/spawn"
  bash "$SCRIPT" run >/dev/null
  assert_eq "$(bash "$SCRIPT" session-start)" ""
  assert_not_contains "$(cat "$CALLS_LOG" 2>/dev/null)" "spawn"
}

test_worktrees_hook_in_base_settings() {
  assert_eq "$(jq -r '.hooks.SessionStart[] | select(.matcher == "startup") | .hooks[].command' \
    "$REPO_SRC/settings/base.json" | grep -c 'worktrees.sh session-start')" "1"
}
```

`make_gh_stub` gagne `GH_SLEEP` (secondes avant de répondre à `pr list`), dans le même cas que la tâche 2.

- [ ] **Step 2 : `bash tests/run.sh` : les sept tests échouent**
- [ ] **Step 3 : écrire `session-start` et `background`, ajouter l'entrée à `settings/base.json`**
- [ ] **Step 4 : `bash tests/run.sh` au vert (`test_base_settings_profile_hook` compris)**
- [ ] **Step 5 : commits, un par fichier source**

```bash
git commit -m "✨ worktrees: ménage lancé à l'ouverture d'une session" -m "Co-Authored-By: <modèle de l'implémenteur>" -- global/skills/pr/worktrees.sh tests/test_pr_worktrees.sh tests/helpers.sh
git commit -m "🔧 settings: hook SessionStart du ménage des worktrees" -m "Co-Authored-By: <modèle de l'implémenteur>" -- settings/base.json
```

### Lot parallélisable : tâches 5 et 6

Aucun fichier commun : tâche 5 (`global/skills/pr/SKILL.md`, `global/skills/pr/worktrees.md`,
`tests/test_pr_worktrees.sh`), tâche 6 (`docs/domaine.md`).

### Task 5 : action `/pr worktrees`

Spec : § Déclencheur (à la demande), § 2 (`SKILL.md`, `worktrees.md`), § 7 (plafond de 200 lignes).

**Files:**
- Create: `global/skills/pr/worktrees.md`
- Modify: `global/skills/pr/SKILL.md` (front matter, l. 17-21 en-tête, bloc « Aide » l. 74-98, table l. 176-185)
- Modify: `tests/test_pr_worktrees.sh` (`tests/test_skills.sh` reste inchangé, spec § 2)

**Interfaces:**
- Consumes : `bash ~/.claude/skills/pr/worktrees.sh run` (tâche 3) et son rapport.

- [ ] **Step 1 : écrire le test rouge**

```bash
test_pr_worktrees_action_documented() {
  local skill; skill="$(cat "$PR_SKILL_DIR/SKILL.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$skill" '| `worktrees` | `worktrees.md` |'
  assert_contains "$skill" 'retire les worktrees oubliés de tous les dépôts (sans n°)'
  assert_contains "$skill" '/pr worktrees'
  assert_contains "$(sed -n '1,6p' "$PR_SKILL_DIR/SKILL.md")" 'worktrees'
  assert_contains "$(cat "$PR_SKILL_DIR/worktrees.md")" 'bash ~/.claude/skills/pr/worktrees.sh run'
}
```

- [ ] **Step 2 : `bash tests/run.sh` : le test échoue**
- [ ] **Step 3 : écrire `worktrees.md` et modifier `SKILL.md`**

`worktrees.md` : lancer `bash ~/.claude/skills/pr/worktrees.sh run` (pas de `require-token` : le script prend un
jeton par dépôt), afficher le rapport tel quel ; rien n'est demandé avant le retrait ; un worktree gardé se retire à
la main. `SKILL.md` : ligne `| \`worktrees\` | \`worktrees.md\` |` ; ligne d'aide et exemple `/pr worktrees` ;
`argument-hint` `"list | worktrees | <n°|branche> [action…] [consigne]"` ; `description` cite le ménage des
worktrees oubliés ; après « La PR est cherchée dans le dépôt courant uniquement. », une phrase : sauf `worktrees`,
qui parcourt tous les dépôts avec un jeton par dépôt pris dans le script. Le fichier reste à 200 lignes au plus.

- [ ] **Step 4 : `bash tests/run.sh` au vert (`test_pr_skill_table_matches_files`, `test_skills_call_require_token`)**
- [ ] **Step 5 : commit**

```bash
git commit -m "📝 pr: action worktrees" -m "Co-Authored-By: <modèle de l'implémenteur>" -- global/skills/pr/worktrees.md global/skills/pr/SKILL.md tests/test_pr_worktrees.sh
```

### Task 6 : glossaire

Spec : — (mise à jour de la doc).

**Files:**
- Modify: `docs/domaine.md` (contexte « Ménage des worktrees », l. 241-263)

- [ ] **Step 1 : « Dans le code » du contexte cite `global/skills/pr/worktrees.sh`, le hook `SessionStart` de
  `settings/base.json` et `/pr worktrees` (`worktrees.md`), à la place de « rien encore » ; la colonne « Dans le
  code » de « Worktree oublié » et « Worktree gardé » cite `worktrees.sh classify` (classes `oublié`, `gardé`).
  Les invariants gagnent : seuls les oubliés sont retirés, sans `--force` ; la branche locale d'un worktree retiré
  est gardée ; la perte des fichiers ignorés est acceptée.**
- [ ] **Step 2 : `grep -n "rien encore" docs/domaine.md` ne rend plus la ligne du contexte ; `bash tests/run.sh`
  au vert**
- [ ] **Step 3 : commit**

```bash
git commit -m "📝 domaine: ménage des worktrees dans le code" -m "Co-Authored-By: <modèle de l'implémenteur>" -- docs/domaine.md
```
