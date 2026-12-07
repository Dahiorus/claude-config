# Livraison automatique d'une PR sans relecture humaine : plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `feature` et `bugfix` poussent seuls la PR quand rien n'attend l'utilisateur, et `/pr push` enchaîne
CI, `review comments` et recette sur une PR que `pr-risk` juge Faible, jusqu'à « prête à merger ».

**Architecture:** les règles vivent une seule fois dans `global/skills/pr/push.md` (§ « Push automatique » et
§ « Suite sans relecture humaine ») ; `feature` et `bugfix` y renvoient. Aucun script : du texte de skill, gardé par
des `assert_contains`.

**Tech Stack:** Markdown (skills), bash (tests `tests/run.sh`).

**Spec:** `docs/superpowers/specs/2026-12-07-livraison-auto-design.md`

## Découpage en PR

3 fichiers touchés hors tests, spec et plan (`push.md`, `feature/SKILL.md`, `bugfix/SKILL.md`) : une seule PR.

## Global Constraints

- Prose Markdown ajoutée : 120 colonnes au plus (`test_branch_respects_rules`) ; une ligne déjà longue ne se
  réécrit pas, on écrit dessous. Les lignes de tableau sont exemptées.
- Texte français : Edit/Write, jamais `sed -i`, `python3 -c`, `printf` ni `echo`.
- Commits : un par tâche, message `📝 <portée>: <sujet>`, terminé par
  `Co-Authored-By: <modèle de l'implémenteur> <noreply@anthropic.com>`.
- `bash tests/run.sh` (filtre `livraison_auto` pour la tâche, suite complète avant de commiter) avec
  `timeout: 580000`, sortie lue par `grep -v '^PASS'`.
- `global/skills/pr-risk/SKILL.md`, `comments.md`, `recette.md`, `review.md`, `merge.md`, `pr/SKILL.md`,
  `release/SKILL.md` : inchangés (spec § 2). Amendé à la review finale (A1) : `pr/SKILL.md` L10 et aide de `push`.

## Review Focus

1. `/pr push` lancé par `release` : la suite ne part pas (le texte doit le dire, `release` ne le sait pas).
2. `/pr push recette` tapé : l'action nommée remplace la suite, pas de double recette.
3. Correctif poussé par la suite : `pr-risk` puis CI rejoués avant l'étape suivante, jamais « prête à merger » sur
   un commit non jugé.
4. PR en draft déjà ouverte : ni push automatique ni suite.
5. Merge : jamais déduit, même au bout de la suite.

Chacun a son `assert_contains` dans la Task 1.

## Traçabilité

| Exigence (§ de la spec) | Tâche | Test qui la prouve |
|---|---|---|
| R1 conditions du push automatique, tout niveau | 1 | `test_livraison_auto_push_conditions` |
| R1 draft existant → arrêt ; `/pr push draft` manuel | 1 | `test_livraison_auto_push_conditions` |
| R1 issues → arrêt, accord, reprise à l'étape 3 | 1 | `test_livraison_auto_push_conditions` |
| R1 recette « à faire par l'utilisateur » → push sans suite | 1 | `test_livraison_auto_push_conditions`, `test_livraison_auto_suite_skips` |
| R1 lancement par `feature` (fin étape 7) et `bugfix` (après commit `🐛`) | 2 | `test_livraison_auto_feature_bugfix_point_to_push` |
| § 2 `push.md` L3 : lancement automatique vaut demande | 1 | `test_livraison_auto_push_conditions` |
| § 2 `push.md` étape 4 : `pr-risk` sur PR créée ou existante non draft, brief | 1 | `test_livraison_auto_pr_risk_on_existing_pr` |
| R2.1 Tests (critère de CI, délais) | 1 | `test_livraison_auto_suite_steps` |
| R2.2 `review comments` en boucle, arrêts | 1 | `test_livraison_auto_suite_steps` |
| R2.3 Recette sur environnement déployé, attente ~15 min | 1 | `test_livraison_auto_suite_steps` |
| R2.4 Fin « prête à merger », pas de merge | 1 | `test_livraison_auto_suite_steps` |
| R3 rejeu de `pr-risk` puis CI après un push | 1 | `test_livraison_auto_suite_steps` |
| R4 Moyen/Élevé/non lancé → pas de suite ; rapport d'arrêt | 1 | `test_livraison_auto_suite_skips` |
| Draft : pas de suite (Review Focus 4) | 1 | `test_livraison_auto_suite_skips` |
| § 2 `release` : suite sautée | 1 | `test_livraison_auto_suite_skips` |
| § 2 `/pr push recette` : action nommée à la place de la suite | 1 | `test_livraison_auto_suite_skips` |
| § 2 `push.md` rapport : rappel de recette sauf recette jouée par la suite | 1 | `test_livraison_auto_suite_steps` |
| § 2 `feature` L29, L32-33 ; `bugfix` L37, L39, L95 | 2 | `test_livraison_auto_feature_bugfix_point_to_push` |
| P1 commit `🐛` automatique puis push (`bugfix` L39) | 2 | `test_livraison_auto_feature_bugfix_point_to_push` |
| § 2 `pr/SKILL.md` L10 (exception de la suite) et aide de `push` (review finale, A1) | — | `test_livraison_auto_pr_skill_names_suite` |
| § 4 P1/P2 critères | 1, 2 | tous les tests ci-dessus (critères en texte de skill) |
| Doc du projet (`docs/domaine.md`, déjà commité avec la spec) | 3 (—) | grep des termes retirés |

Usages vérifiés à l'étape 1b : `release/SKILL.md` étape 2 (suite sautée, test Task 1), `pr/SKILL.md` L13
(`/pr push recette`, test Task 1), `pr/merge.md` L5 (inchangé : `/pr push` tapé), `pr/SKILL.md` L10
(exception ajoutée en review, A1),
`main-guard-hook.sh` et `humanizer-hook.sh` (inchangés : branche, passage humanizer dans le tour ;
`tests/test_main_guard*.sh` et `tests/test_humanizer_hook.sh` restent verts).

---

### Task 1 : `push.md` — push automatique et suite sans relecture humaine

Spec : R1, R2, R3, R4, § 2 (`push.md`, `release`, `/pr push recette`).

**Files:**
- Modify: `global/skills/pr/push.md` (L3, bloc Draft L15, étape 4 L62-63, étape 5 L64-66, fin de fichier)
- Create: `tests/test_livraison_auto.sh`

- [ ] **Step 1 : écrire les tests**

`tests/test_livraison_auto.sh`
```bash
# shellcheck shell=bash
# Livraison automatique (spec 2026-12-07-livraison-auto) : phrases de garde de push.md, feature et bugfix.

LIVRAISON_PUSH="$REPO_SRC/global/skills/pr/push.md"

test_livraison_auto_push_conditions() {
  local t
  t="$(cat "$LIVRAISON_PUSH")"
  assert_contains "$t" "## Push automatique"
  assert_contains "$t" "quel que soit le niveau de criticité (\`pr-risk\`)"
  assert_contains "$t" "Une condition manque → arrêt, rapport avec \`/pr push\` prêt à copier"
  assert_contains "$t" "le push part sans redemander"
  assert_contains "$t" "aucun « à trancher » en attente dans \`final-review.md\`"
  assert_contains "$t" "pas de PR en draft pour la branche"
  assert_contains "$t" "\`/pr push draft\` n'est jamais automatique"
  assert_contains "$t" "Issues proposées à l'étape 2 : arrêt et accord attendu"
  assert_contains "$t" "notée « à faire par l'utilisateur »"
  assert_contains "$t" "le lancement par \`feature\` ou \`bugfix\` aux conditions du § « Push automatique » aussi"
}

test_livraison_auto_pr_risk_on_existing_pr() {
  local t
  t="$(cat "$LIVRAISON_PUSH")"
  assert_contains "$t" "PR créée, ou existante non draft → skill \`pr-risk\`"
  assert_contains "$t" "ou le push automatique, vaut accord"
}

test_livraison_auto_suite_steps() {
  local t
  t="$(cat "$LIVRAISON_PUSH")"
  assert_contains "$t" "## Suite sans relecture humaine"
  assert_contains "$t" "aucun check après ~2 min (~15 min pour Jenkins)"
  assert_contains "$t" "\`review comments\` sur la PR, en boucle"
  assert_contains "$t" "une réponse ou un statut Sonar qui attend l'accord"
  assert_contains "$t" "attendre le lien de la PR, ~15 min au plus"
  assert_contains "$t" "La suite ne merge jamais"
  assert_contains "$t" "relance \`pr-risk\`, puis l'étape 1"
  assert_contains "$t" "sauf si la suite a joué la recette"
  assert_contains "$t" "arrêt à la première en échec"
  assert_contains "$t" "Niveau plus haut que Faible → arrêt"
}

test_livraison_auto_suite_skips() {
  local t
  t="$(cat "$LIVRAISON_PUSH")"
  assert_contains "$t" "invocation par \`release\`"
  assert_contains "$t" "action nommée après \`push\`"
  assert_contains "$t" "Moyen, Élevé ou « non lancé » (vaut Moyen) → pas de suite"
  assert_contains "$t" "la commande qui reprend"
  assert_contains "$t" "étape 5 : sautée, pas de suite"
}
```

- [ ] **Step 2 : rouge** — `bash tests/run.sh livraison_auto 2>&1 | grep -v '^PASS'` : les 4 tests en FAIL
  (« ## Push automatique » absent, etc.). Garder la sortie pour le rapport.

- [ ] **Step 3 : écrire le texte dans `push.md`**

L3, la phrase d'ouverture devient (deux lignes, 120 colonnes au plus) :
```markdown
L'invocation vaut demande explicite de pousser et d'ouvrir la PR ; le lancement par `feature` ou `bugfix` aux
conditions du § « Push automatique » aussi. Jamais de squash ni de réécriture : une PR peut
porter plusieurs commits ; un historique désordonné se signale au plus dans le rapport.
```

Étape 4, les deux dernières lignes (« PR créée → skill `pr-risk` … vaut accord ».) deviennent :
```markdown
   PR créée, ou existante non draft → skill `pr-risk` sur elle, invoqué par la session (depuis un sous-agent, son
   fork ne publie rien) ; son niveau et ses relectures humaines vont au rapport. Lancé en agent, son brief dit :
   « publie ou mets à jour le commentaire sans demander, l'invocation de `/pr` par l'utilisateur, ou le push
   automatique, vaut accord ».
5. **Suite** — § « Suite sans relecture humaine » ci-dessous.
```

Bloc « Draft », la ligne « - étape 5 : rapport sans le rappel de recette, … » devient :
```markdown
- étape 5 : sautée, pas de suite (pas de `pr-risk`) ; étape 6 : rapport sans le rappel de recette, avec la
  commande de reprise (`/feature implémente @<chemin du plan>`)
```
(la ligne suivante, « et le rappel que `/pr push` sans `draft` … », inchangée).

L'ancienne étape 5 devient 6 :
```markdown
6. Rapport : commit(s), lien de la PR, grep de l'étape 1, ce qui reste (recette, review), étape atteinte par la
   suite. Terminer par ce rappel, mot pour mot, sauf si la suite a joué la recette :
   « Recette : `/clear`, puis `/pr N recette` avec tous les retours en un message — liste numérotée écran + élément +
   observé + attendu + périmètre, règle générale plutôt que cas. »
```

Fin du fichier, deux sections :
```markdown
## Push automatique

`feature` (fin de l'étape 7, tri rapporté) et `bugfix` (après le commit `🐛` de l'étape 9) lancent `/pr push`
d'eux-mêmes, quel que soit le niveau de criticité (`pr-risk`), quand toutes ces conditions tiennent :
- aucun « à trancher » en attente dans `final-review.md`, les `N…` d'une review « non lancée » compris ;
- vérification au vert ; recette conforme, sans recette prévue, ou notée « à faire par l'utilisateur » (application
  native : la PR s'ouvre, mais la suite ne part pas, un humain devant encore la jouer) ;
- pas de PR en draft pour la branche : en sortir la rendrait visible de l'équipe.

Une condition manque → arrêt, rapport avec `/pr push` prêt à copier. Après un « corrige … », correctifs faits et plus
aucun « à trancher » → le push part sans redemander. Issues proposées à l'étape 2 : arrêt et accord attendu, comme
pour un `/pr push` tapé, puis reprise à l'étape 3. `/pr push draft` n'est jamais automatique.

## Suite sans relecture humaine

Après `pr-risk` (étape 4). Ne part pas : invocation par `release` (son étape 3 merge après la CI), action nommée
après `push` (`/pr push recette` : elle prend la place de la suite), recette notée « à faire par l'utilisateur ».
Moyen, Élevé ou « non lancé » (vaut Moyen) → pas de suite : le rapport donne le nombre de relectures humaines.
Faible (0 relecture humaine) sur le commit en tête → ces étapes dans l'ordre, arrêt à la première en échec :

1. **Tests** — le dépôt a une CI s'il a un `.github/workflows/` non vide ou un `Jenkinsfile` à la racine. CI :
   attendue comme à l'étape 4 de `merge.md` ; rouge, ou aucun check après ~2 min (~15 min pour Jenkins) → arrêt.
   Pas de CI : la vérification de l'étape 1 en tient lieu.
2. **Review et comments** — `review comments` sur la PR, en boucle (étape 6 de `comments.md`, 3 tours au plus).
   Arrêt : un « à trancher », une réponse ou un statut Sonar qui attend l'accord (le rapport ne dit pas « prête à
   merger » avec des retours sans réponse), une bloquante encore là après 3 tours.
3. **Recette** — dépôt qui déploie ses PR (bloc d'environnement dans la description, étape 2 de `recette.md`) :
   attendre le lien de la PR, ~15 min au plus, puis jouer les scénarios du plan ou de `recette.md` du dossier de
   suivi (action `recette`). Lien absent après le délai, déploiement en échec, ou écart trié « à trancher » →
   arrêt. Dépôt qui ne déploie pas ses PR : rien, dit au rapport (la recette locale a joué le même code).
4. **Fin** — « prête à merger » : rapport avec `/pr N merge` prêt à copier. La suite ne merge jamais.

Chaque push de la suite (correctif de `comments` ou de `recette`) relance `pr-risk`, puis l'étape 1, avant l'étape
suivante : le commentaire `pr-risk` ne note pas le SHA jugé. Niveau plus haut que Faible → arrêt. Tout arrêt : le
rapport donne l'étape atteinte, la cause et la commande qui reprend (`/pr N review comments`, `/pr N recette`,
`/pr N merge`).
```

- [ ] **Step 4 : vert** — `bash tests/run.sh livraison_auto 2>&1 | grep -v '^PASS'` : 0 échec. Puis
  `shellcheck tests/test_livraison_auto.sh` sans sortie, puis `bash tests/run.sh 2>&1 | grep -v '^PASS'` : 0 échec.

- [ ] **Step 5 : commit**
```bash
git add tests/test_livraison_auto.sh
git commit -m "📝 push: push automatique et suite d'une PR sans relecture humaine

Co-Authored-By: <modèle de l'implémenteur> <noreply@anthropic.com>" -- global/skills/pr/push.md tests/test_livraison_auto.sh
```

### Task 2 : `feature` et `bugfix` renvoient au push automatique

Spec : R1 (lancement), § 2 (`feature` L29, L32-33 ; `bugfix` L37, L39, L95).

**Files:**
- Modify: `global/skills/feature/SKILL.md` (L29, L32-33)
- Modify: `global/skills/bugfix/SKILL.md` (L37, L39, L95)
- Test: `tests/test_livraison_auto.sh`

**Interfaces:** consomme le titre de section `## Push automatique` de `push.md` (Task 1).

- [ ] **Step 1 : ajouter le test** à `tests/test_livraison_auto.sh` (aucun nom de premier niveau redéclaré) :
```bash
test_livraison_auto_feature_bugfix_point_to_push() {
  local feature bugfix
  feature="$(cat "$REPO_SRC/global/skills/feature/SKILL.md")"
  bugfix="$(cat "$REPO_SRC/global/skills/bugfix/SKILL.md")"
  assert_contains "$feature" "« Push automatique » de \`pr/push.md\`"
  assert_contains "$feature" "merger attend toujours une demande explicite"
  assert_not_contains "$feature" "attendent toujours une demande explicite"
  assert_contains "$bugfix" "« Push automatique » de \`pr/push.md\`"
  assert_contains "$bugfix" "ou merger sans demande explicite"
  assert_contains "$bugfix" "puis le commit de l'étape 9 et le push aux conditions du"
  assert_not_contains "$bugfix" "- Pousser ou merger sans demande explicite."
}
```

- [ ] **Step 2 : rouge** — `bash tests/run.sh livraison_auto 2>&1 | grep -v '^PASS'` : ce test en FAIL.

- [ ] **Step 3 : écrire le texte**

`global/skills/feature/SKILL.md`, ligne 8 du tableau (cellule « Comment ») : remplacer le début
« Skill `pr`, qui porte toutes les étapes de la PR, sur demande explicite : `/pr push` (reste à faire, issues, PR,
`pr-risk`), » par :
```markdown
Skill `pr`, qui porte toutes les étapes de la PR. `/pr push` (reste à faire, issues, PR, `pr-risk`, puis la suite sans relecture humaine en Faible) part seul aux conditions du § « Push automatique » de `pr/push.md`, sinon sur demande explicite ; sur demande explicite : `/pr push draft`
```
(le reste de la cellule, depuis « pour un travail interrompu », inchangé : « ou `/pr push draft` » est remplacé).

`global/skills/feature/SKILL.md` L32-33, la phrase « Pousser, ouvrir la PR et merger attendent toujours une demande
explicite de l'utilisateur : ce sont les actions de `/pr`. » devient :
```markdown
recette et reviews (étapes 5 à 7) : ne jamais demander s'il faut lancer les reviews. Pousser et ouvrir la PR
suivent le § « Push automatique » de `pr/push.md` ; merger attend toujours une demande explicite (`/pr <n°> merge`).
```

`global/skills/bugfix/SKILL.md` L37 (étape 9), remplacer « Puis skill `pr` sur demande explicite : `push` (reste à
faire, PR), `recette`, `merge` (leçons, squash, nettoyage, mémoire). » par :
```markdown
Puis skill `pr` : `push` (reste à faire, PR, puis la suite sans relecture humaine en Faible) part seul aux conditions du § « Push automatique » de `pr/push.md`, sinon sur demande explicite ; `recette`, `merge` (leçons, squash, nettoyage, mémoire) sur demande explicite.
```

Décision (Plannotator) : le commit `🐛` de l'étape 9 devient automatique, puis le push aux conditions de R1 ;
la spec est amendée en conséquence (§ 2, critère P1).

`global/skills/bugfix/SKILL.md` L39 : « Les étapes 1 à 8 s'enchaînent sans demander. » devient (le reste de la
phrase passe à la ligne suivante si besoin, 120 colonnes au plus) :
```markdown
Les étapes 1 à 8 s'enchaînent sans demander, puis le commit de l'étape 9 et le push aux conditions du
§ « Push automatique » de `pr/push.md`. Rapport à la fin de l'étape 8 : cause, correctif (`fichier:ligne`),
```

`global/skills/bugfix/SKILL.md` L95 :
```markdown
- Pousser hors des conditions du § « Push automatique » de `pr/push.md`, ou merger sans demande explicite.
```

- [ ] **Step 4 : vert** — `bash tests/run.sh 2>&1 | grep -v '^PASS'` : 0 échec.

- [ ] **Step 5 : commit**
```bash
git commit -m "📝 feature, bugfix: le push part seul aux conditions de pr/push.md

Co-Authored-By: <modèle de l'implémenteur> <noreply@anthropic.com>" -- global/skills/feature/SKILL.md global/skills/bugfix/SKILL.md tests/test_livraison_auto.sh
```

### Task 3 : doc du projet et termes retirés

Spec : — (mise à jour de la doc). `docs/domaine.md` est déjà à jour (commit de la spec : contexte Livraison, termes
« Niveau de criticité », « PR sans relecture humaine », « Suite sans relecture humaine », « Prête à merger »).

**Files:** aucun attendu ; tout fichier trouvé par les greps ci-dessous.

- [ ] **Step 1 : grep des anciennes phrases** — chacun doit être vide :
```bash
git grep -nF "attendent toujours une demande explicite" -- . ':!docs/superpowers'
git grep -nF "Pousser ou merger sans demande explicite" -- . ':!docs/superpowers'
git grep -nF "sur demande explicite : \`/pr push\`" -- . ':!docs/superpowers'
git grep -nF "PR créée → skill \`pr-risk\`" -- . ':!docs/superpowers'
```
Puis les mêmes sur la spec et le plan : `git grep -nF "<fragment>" -- docs/superpowers/specs/2026-12-07-livraison-auto-design.md docs/superpowers/plans/2026-12-07-livraison-auto.md`
(attendu : seules les citations de l'ancien texte dans le plan et les constats de la spec).

- [ ] **Step 2 : `README.md`, `CONTRIBUTING.md`, `docs/domaine.md`** relus pour une phrase qui dit que pousser
  attend toujours l'utilisateur ; trouvée → la réécrire comme en Task 2. Rien → pas de commit, le dire au rapport.
