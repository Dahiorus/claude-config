# Nettoyage du `CLAUDE.md` du dépôt

## But

Le `CLAUDE.md` de `claude-config` est à son budget de lignes (71/71, `line_budget_overruns`). Chaque règle est
revue : une règle qu'un programme peut vérifier devient une garde mécanique (test ou hook), les autres se
condensent, se déplacent dans le skill qui les applique, ou partent si elles ne servent plus. La leçon de la PR 248
y trouve sa place.

## 1. Demande initiale

> **Nettoyage du `CLAUDE.md` du dépôt** : il est à son budget (71/71 lignes), et une leçon de la PR 248 (recette
> d'un agent modifié dans une session neuve) n'a pas pu y entrer. Passer chaque règle en revue : celles qu'un
> programme peut vérifier deviennent un hook ou un test (règle de tête du fichier), les autres se condensent, se
> déplacent dans le skill qui les applique, ou partent si elles ne servent plus. (PR 248, leçons)
> (docs/reste-a-faire.md, point 14)

Leçon de la PR 248 (`.superpowers/sdd/humanizer-writer-glob/lecons.md`) :

> juste après le commit qui ajoute `Glob` à `humanizer-writer`, l'agent lancé dans la session ouverte n'avait pas
> l'outil ; un `claude -p` neuf l'avait, et un appel plus tard dans la même session aussi. Recette d'un agent
> modifié : la faire dans une session neuve, et ne rien conclure de la session courante.

Vocabulaire : contexte « Leçons » de `docs/domaine.md` (règle, garde mécanique, budget de lignes, récidive).

## Revue des règles

Numéros de ligne de `CLAUDE.md` sur `main` (b9d99e9). Chaque décision a été vérifiée dans le code cité.

| Lignes | Règle | Décision | Preuve |
|---|---|---|---|
| 3 | Règle de tête | Gardée | — |
| 7-8 | Durée de `tests/run.sh`, `timeout`, `grep -v '^PASS'` | **Retirée** : délai du projet (R8), `tests/run.sh` n'affiche que les échecs (R9) | `printenv` et la description de l'outil Bash donnent 580000 en session neuve |
| 9 | `shellcheck` avant de commiter un script | **Garde** : pre-commit (R1) | le pre-push ne le voit qu'après 2 min |
| 10-11 | Script sans `.sh` à ajouter au motif shellcheck | **Retirée** | `test_shell_scripts_in_shellcheck_scope` échoue avec le nom du fichier |
| 12-14 | `commit`/`push`/`run.sh` seuls dans leur message ; réécriture refusée en mode auto | Condensée à la 1re phrase ; la 2e passe en tête de `bash-rewrite-hook.sh` (R3) | un hook ne voit pas les appels du même message (mémoire « transcript écrit en différé ») ; l'en-tête du hook dit déjà le mode auto, pas « ni pour un compte ou un jeton » |
| 15-16 | Interdits de `EnterWorktree` | Gardée | comportement de Claude Code |
| 17 | `gh`/`git` depuis l'arbre du dépôt | Gardée | — |
| 18-19 | Push depuis l'arbre extrait, propre ; modifications d'une autre session | 1re phrase **retirée**, 2e gardée | `githooks/pre-push` refuse déjà un SHA non extrait et un arbre modifié |
| 20-23 | Commits d'une autre session | « jamais `git add -A` » **passe aussi en permission** (R6), phrase et reste gardés | — |
| 27-32 | main-guard et bash-rewrite | Condensée (R4), dans `.claude/rules/hooks.md` (R7) | les messages de refus du hook disent `/pr push`, `shfmt` absent ou trop vieux |
| 33-36 | Hook ajouté : scripts adverses, mutations | Gardée, dans `.claude/rules/hooks.md` (R7) | — |
| 37-38 | Recette d'un hook, `pgrep -x` | Gardée, condensée, la recette d'un hook dans `.claude/rules/hooks.md` (R7) ; `pgrep -a`, `-fa` et `--list-full` passent aussi en permission (R6) | `pgrep -xa` et `ps aux` échappent à la permission |
| 39-40 | Aide `jq` sur sortie vide et ligne non objet ; test instable en boucle | Condensée : « ligne non objet » retirée ; dans `.claude/rules/hooks.md` (R7) | `test_jq_fromjson_selects_objects` la vérifie |
| 44-51 | Règle changée : grepper formulations et copies | Gardée, dans `.claude/rules/skills.md` (R7) | 4 récidives dans les `lecons.md`, rien ne la mécanise |
| 52 | Spec ou plan : `tests/run.sh` avant de commiter | **Garde** : pre-commit (R1) | `md_long_lines` ne lit pas `docs/superpowers/` : seuls les autres Markdown du commit comptent |
| 53-54 | Règle de cas rejouée sur le cas réel | Gardée, dans `.claude/rules/skills.md` (R7) | — |
| 55-56 | Skill qui gagne un mode ou un état | Gardée, dans `.claude/rules/skills.md` (R7) | — |
| 57-58 | Skill modifié : recette à blanc par un agent neuf | **Déplacée** dans l'étape 6 de `feature` et l'étape 7 de `bugfix` (R2) | `feature` ne la nomme qu'en passant, `bugfix` pas du tout |
| 59-61 | Skill ou agent neuf : `claude -p` dans un dépôt jetable | Gardée, dans `.claude/rules/skills.md` (R7) | — |
| 62 | Édition en masse : `assert`, `git diff --stat` | Gardée | — |
| 66-67 | `install` dans un worktree, à relancer après le merge | **Retirée** | `githooks/post-merge` relance `install` après un pull sur `main` du dépôt principal |
| 68-69 | Secret dans `settings/local.json` | Gardée | — |
| 70-71 | `version` d'un plugin de `mods/` | **Retirée** ; sa raison passe dans le message d'échec du test | `test_branch_respects_rules` (`plugins_without_bump`) |

## Règles

**R1 — pre-commit.** Un hook git `githooks/pre-commit` (actif par `core.hooksPath`, que pose `install`) lance, en
quelques secondes, ce que le pre-push refuserait après deux minutes :
- `shellcheck -x` sur les scripts shell du commit (motif de `tests/run.sh` : `*.sh`, `bin/*`, `githooks/*`,
  fichiers ajoutés, copiés, modifiés ou renommés) ; aucun script → rien ; `shellcheck` absent → ignoré, comme
  `tests/run.sh` ;
- `bash tests/run.sh test_branch_respects_rules test_instruction_files_within_line_budget
  test_pr_skill_table_matches_files` : colonnes du Markdown, version des plugins, budgets de lignes.

Un échec annule le commit et affiche la sortie ; `git commit --no-verify` passe outre. Il lit
l'arbre de travail, pas l'index (limite en `shortcut:`, comme les tests du pre-push), et retire les variables
`GIT_*` comme le pre-push.

**R2 — leçon de la PR 248.** Elle va dans le skill qui l'applique : étape 6 de `feature` et étape 7 de `bugfix`,
après « Skill ou agent modifié : la recette est un agent neuf qui l'exécute sur un cas réel » :
« ; un agent modifié se recette dans une session neuve (`claude -p`) : la session ouverte peut garder l'ancienne
définition, rien ne se conclut d'elle ».

Décision : la recette à blanc des lignes 57-58 se déplace dans l'étape 6 de `feature` et l'étape 7 de `bugfix`,
avec R2 : « Skill modifié : avant la review, recette à blanc par un agent neuf (ce qu'il ferait dans chaque situation
de la spec, sans rien pousser) ».

Décision : le glossaire « Recette réelle » s'aligne sur R2 : la session neuve ne vaut que pour un agent modifié,
seul cas constaté.

**R3 — en-tête de `bash-rewrite-hook.sh`.** Ses commentaires de tête gagnent « jamais pour un compte ou un jeton »,
seule partie des lignes 13-14 absente du hook.

**R4 — main-guard condensé.** Restent : depuis `main`, pousser un worktree par `git -C <worktree> push` (un `cd` ou
un switch ne compte qu'après `&&`) ; les limites en `shortcut:` en tête du hook, une ajoutée seulement sur cas réel,
avec une ligne dans « Limites » de la PR ; bash-rewrite classe « à trancher » une syntaxe que Claude n'écrit pas,
`shortcut:` par défaut. Partent : ce que disent les refus du hook (push vers main, `/pr push`, `shfmt`) et le renvoi
aux tests.

**R5 — budget.** Le budget de `CLAUDE.md` dans `line_budget_overruns` descend au nouveau nombre de lignes, comme le
demande le commentaire de la fonction (« Il se baisse à la main quand le fichier rétrécit »), et
`test_line_budget_overruns_names_each_file` suit.

**R6 — permissions deny.** Deux interdits deviennent des permissions `deny`, que Claude Code refuse sans lecture :
`git add -A`, `git add --all` et `git add .` dans un `.claude/settings.json` versionné du dépôt (règle propre à
`claude-config`) ; `pgrep -a…`, `pgrep -fa…` et `pgrep --list-full…` dans `settings/base.json`, donc dans tous les
projets, puisque `GH_TOKEN` fuit partout de la même façon. `pgrep -f` et `pgrep -lf` restent permis : ils n'affichent
que le PID et le nom. Dans `CLAUDE.md`, les deux phrases restent, condensées : la permission laisse passer
`git -C <dossier> add -A` et `rtk git add -A`, ainsi que `pgrep -xa` et `ps aux`, qui affichent le jeton.

**R7 — règles ciblées** (demande du 2026-12-16, après la review). Une règle qui ne sert qu'en touchant certains
fichiers va dans `.claude/rules/`, que Claude Code charge quand Read, Edit ou Write touche un fichier visé par
`paths:` : `hooks.md` (hooks, tests shell, `settings/base.json`) et `skills.md` (skills, agents, règles écrites).
Pas dans `feature` ni `bugfix`, qui servent à tous les projets. Constaté en session neuve (`InstructionsLoaded`) :
chargées par la session, par un sous-agent et par une session ouverte dans un worktree ; pas chargées quand la
session du dépôt principal lit un autre worktree. `CLAUDE.md` garde donc une consigne : les lire avant une édition par
Bash ou dans un autre worktree. Chaque fichier a son budget (R5), et un test refuse un motif qui ne vise plus rien.

**R8 — délai Bash.** `BASH_DEFAULT_TIMEOUT_MS` vaut 580000 dans `.claude/settings.json` : `tests/run.sh` et
`git push` n'ont plus besoin d'un `timeout` écrit. Contrepartie acceptée : dans ce dépôt, une commande bloquée attend
près de 10 minutes au lieu de 2.

**R9 — sortie des tests.** `tests/run.sh` n'affiche que les échecs, `SKIP` et le total : plus rien à filtrer, ni par
la session, ni par `pre-push` et `pre-commit`.

Décision : les deux permissions, avec les variantes : une variante écrite autrement passerait la garde.

Décision : le budget descend au nouveau nombre de lignes, règle écrite du test.

Décision : le pre-commit remplace les lignes 9 et 52.

Décision : le pre-commit lit l'arbre de travail, limite acceptée en `shortcut:`. Une modification d'une autre
session hors du commit peut le faire refuser ; son message de refus rappelle que l'arbre entier est lu et que
`git commit --no-verify` passe outre (le pre-push relance tout).

Décision : le pre-commit lance aussi `test_pr_skill_table_matches_files` (plafond de 200 lignes de
`pr/SKILL.md`, cité par la ligne 52).

## 2. Portée

| Endroit | Ce qu'il devient |
|---|---|
| `CLAUDE.md` | Règles retirées, condensées ou déplacées selon la revue |
| `.claude/rules/hooks.md`, `.claude/rules/skills.md` | Nouveaux (R7) |
| `tests/run.sh`, `tests/test_runner.sh` | Réussites comptées, plus listées (R9) |
| `githooks/pre-commit` | Nouveau (R1) |
| `tests/test_githooks.sh` | Tests du pre-commit |
| `tests/test_rules.sh` | Budget de `CLAUDE.md` et son test (R5) ; `test_shell_scripts_in_shellcheck_scope`, `test_branch_respects_rules`, `test_jq_fromjson_selects_objects` inchangés, désormais seules gardes de leurs règles |
| `bin/claude-config` | Inchangé : `core.hooksPath githooks` active le nouveau hook sans réinstallation |
| `githooks/pre-push`, `githooks/post-merge` | `pre-push` : filtre des `PASS` retiré (R9), reste inchangé ; désormais seules gardes des lignes 18 et 66-67 |
| `global/bash-rewrite-hook.sh` | Commentaire de tête (R3), comportement inchangé |
| `.claude/settings.json` (nouveau, versionné), `settings/base.json` | Permissions deny (R6) ; délai Bash dans le premier (R8) |
| `tests/test_rules.sh` `test_branch_respects_rules` | Message d'échec de `plugins_without_bump` : « sinon `claude plugin update` garde l'ancien code » |
| `docs/domaine.md` | Recette à blanc et recette réelle ajoutées par l'analyse `ddd` ; « Garde mécanique » cite aussi `githooks/*` et les permissions `deny` des réglages |
| `global/skills/feature/SKILL.md` étape 6, `global/skills/bugfix/SKILL.md` étape 7 | Leçon de la PR 248 (R2) |
| `global/agents/lessons-extractor.md`, `docs/domaine.md` (Budget de lignes, Règle ciblée) | Nomment les règles ciblées (R7) : cible d'une leçon, budget |
| `README.md` (Tests) | Décrit le pre-commit et son `--no-verify` |
| `docs/reste-a-faire.md` | Point 14 rayé |

Ce qui n'est plus lu dans `CLAUDE.md` : chaque ligne retirée de la revue, avec sa garde ou son skill. Aucune ligne
ne part sans l'un ou l'autre : la 1re phrase des lignes 18-19 a le pre-push ; la ligne 52 a le pre-commit, qui
lance au commit les tests qu'elle demandait (une spec ou un plan reste hors de `md_long_lines`, avant comme après).

## 3. Données existantes

Aucune donnée. Les commits déjà faits ne passent pas par le pre-commit ; le pre-push continue de tout relancer.

## 4. Critères d'acceptation

**P1 — un `CLAUDE.md` sous son budget, sans règle perdue** (story unique)
- `CLAUDE.md` ou le fichier de `.claude/rules/` nommé par la revue contient chaque règle « gardée » ou « condensée »,
  et aucune règle « retirée ».
- Lire un hook charge `hooks.md`, lire un skill charge `skills.md`, lire le README ne charge ni l'un ni l'autre.
- `bash tests/run.sh` passe, budget compris.
- Un commit d'un script shell qui échoue à `shellcheck` est refusé, avec la sortie de `shellcheck`.
- Un commit qui ajoute une ligne Markdown de plus de 120 colonnes dans un fichier vérifié est refusé.
- Un commit qui fait dépasser le budget de `CLAUDE.md` est refusé.
- Un commit sans script shell ne lance pas `shellcheck` ; sans `shellcheck` installé, le commit passe le reste.
- Combinés : script fautif et Markdown trop long dans le même commit → refus, les deux sorties affichées ; commit
  depuis un worktree → les tests ne voient pas les variables `GIT_*` ; Markdown trop long d'une autre session, hors
  du commit → refus, et le message dit que l'arbre entier est lu et comment passer outre.
- Les étapes 6 de `feature` et 7 de `bugfix` contiennent la recette à blanc d'un skill modifié et la leçon de la PR 248.
- `git add -A`, `pgrep -a`, `pgrep -fa` et `pgrep --list-full` sont refusés par les permissions (R6), sans
  lecture de `CLAUDE.md`.

## 5. Filet sur l'existant

`tests/test_rules.sh` couvre déjà le budget et les règles retirées (motif shellcheck, version des plugins, `jq`).
`CLAUDE.md`, les skills et le commentaire du hook n'ont pas de comportement : aucun test de caractérisation.

## 6. Origine

Point 14 du reste à faire, *défaut ancien* : leçon de la PR 248 restée hors du `CLAUDE.md` faute de place.

## 7. Dette du code touché

Aucune méthode modifiée : `line_budget_overruns` ne change que son budget.
