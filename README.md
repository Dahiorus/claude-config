# claude-config

Ma configuration Claude Code versionnée : installation sur une machine Linux/WSL,
détection des écarts et bootstrap de nouveaux repos.

## Installation sur une nouvelle machine

```bash
git clone git@github.com:Dahiorus/claude-config.git ~/IdeaProjects/claude-config
cd ~/IdeaProjects/claude-config
bin/claude-config install --dry-run   # relire ce qui va changer
bin/claude-config install
ln -s "$PWD/bin/claude-config" ~/.local/bin/claude-config   # facultatif
```

Prérequis : `jq` et `git`. `install` s'occupe des outils et des plugins décrits dans
[Ce qui est intégré](#ce-qui-est-intégré).

## Commandes

| Commande | Effet |
|---|---|
| `install [--dry-run] [--no-deps]` | Symlinke `global/*` dans `~/.claude` (et retire les liens morts vers `global/`), génère `settings.json`, installe les dépendances, règle `core.hooksPath` sur `githooks/` |
| `status` | Liste les écarts entre le repo et `~/.claude` (code 1 en cas d'écart) |
| `capture` | Recopie `~/.claude/settings.json` dans `settings/base.json` (à relire avec `git diff`, puis à commiter) |
| `init-project <dir> [--template <nom>] [--force]` | Copie `templates/<nom>/` (défaut `default`) dans un repo. Templates : `default`, `android` (hook build-brief sur `./gradlew`, convention gitmoji) |

Les fichiers existants sont toujours sauvegardés en `<nom>.bak-<date>` avant d'être remplacés.

## Ce qui est intégré

### Skills

Dans `global/skills/`, sauf `profile` (plugin du dépôt, `mods/profile/`) et `angular-developer` (installé par `npx`,
ignoré avec un avertissement si `npx` est absent).

| Skill | Rôle |
|---|---|
| `/feature` | Mène une feature de la spec à la livraison : plan, implémentation par agents, recette, reviews. `/feature report` en fait le bilan |
| `/bugfix` | Corrige un bug : reproduction, test qui échoue, correctif à la cause, review |
| `/pr` | Agit sur une pull request : pousser, relire, traiter les commentaires, recetter, squasher, merger. `/pr help` liste les actions |
| `pr-risk` | Évalue le danger d'une PR et dit si une relecture humaine est nécessaire ; suit harnais, mise à jour par `bash bin/pr-risk-reprise` |
| `/release` | Publie une version en suivant la procédure de livraison du projet |
| `/todo` | Affiche, complète et met à jour le « reste à faire » du projet |
| `/derive` | Compare les documents de référence (`CLAUDE.md`, `AGENTS.md`, glossaire…) au code et liste les écarts, sans rien corriger |
| `/ddd` | Analyse le métier d'une demande (vocabulaire, contextes bornés), ou relit une spec ou un plan face au besoin |
| `explain-diff` | Explique un changement qu'on n'a pas suivi, dans le terminal ou en page privée |
| `/notify` | Envoie un message à une autre session Claude Code ou à un autre projet |
| `/profile` | Affiche ou change le profil du projet : plugins, télémétrie, compte gh |
| `angular-developer` | Guide l'écriture de code Angular. Coupé dans le profil perso |

Les agents de `global/agents/` sont lancés par ces skills, pas à la main ; `humanizer-writer` l'est aussi par la
consigne « Humanizer » de `global/CLAUDE.md`.

### Plugins

« Tous » vaut aussi pour un projet sans profil. Les plugins présents mais désactivés sont à `false` dans
`settings/base.json`.

| Plugin | Rôle | Profils |
|---|---|---|
| `superpowers` | Méthodes de travail : brainstorming, plans, TDD, débogage, exécution par sous-agents | Tous |
| `ponytail` | Pousse vers la solution la plus simple ; `/ponytail-review` relit un changement | Tous |
| `plannotator` | Annote et approuve specs, plans et diffs dans le navigateur | Tous |
| `humanizer` | Réécrit un texte qui sonne « IA » sans en changer le sens | Tous |
| `impeccable` | Conçoit, audite et retouche les interfaces | Tous |
| `graphify` | Construit un graphe de connaissances du dépôt, interrogeable à la place du grep | Tous |
| `context7` | Fournit la documentation à jour des bibliothèques | Tous |
| `playwright` | Pilote un navigateur, pour les recettes | Tous |
| `security-guidance` | Signale les failles dans le code que Claude écrit | Tous |
| `claude-md-management` | Audite et améliore les `CLAUDE.md` | Tous |
| `caveman-mode-short-answers` | Réponses courtes, à la demande | Tous |
| `profile` | Applique le profil du projet et exporte le jeton du bon compte gh | Tous |
| `jdtls-lsp` | Navigation dans le code Java | Tous |
| `php-lsp` | Navigation dans le code PHP | Tous sauf vidal |
| `typescript-lsp` | Navigation dans le code TypeScript et JavaScript | Tous sauf perso |
| `atlassian` | Accès à Jira et Confluence | Tous sauf perso |
| `sonarqube` | Qualité du code et recherche de secrets | vidal |
| `harnais` | Configuration d'équipe : règles, skills, statuslines | vidal |
| `jk` | Pilote Jenkins en ligne de commande | vidal |
| `gradle-skills` | Audite un build Gradle et met à jour le wrapper | vidal |
| `docker-skills` | Bonnes pratiques Dockerfile et Compose | vidal |
| `merlin` | Recherche dans la base médicaments VIDAL | vidal |
| `blaise` | Recherche dans le code de l'organisation | vidal |

`humanizer` et `impeccable` viennent de la marketplace `harnais` (`softwarevidal/harnais`) dans tous les profils. Le
profil vidal y prend aussi `superpowers`, `ponytail` et `plannotator`, au lieu de leur marketplace habituelle.

### Outils en ligne de commande

Installés par `deps.sh` s'ils manquent ; un échec affiche un avertissement sans arrêter `install`.

| Outil | Rôle |
|---|---|
| `rtk` | Raccourcit la sortie des commandes avant que Claude la lise |
| `build-brief` | Fait de même pour les builds Gradle (demande `brew`) |
| `plannotator` | Programme dont le plugin du même nom a besoin |
| `uv` | Lance graphify par `uvx` |
| `shfmt` | Analyse les commandes shell pour la garde de `main` : absent ou antérieur à 3.14, elle refuse tout push |

### Hooks et statusline

Branchés dans `settings/base.json`.

| Élément | Quand | Rôle |
|---|---|---|
| `bash-rewrite-hook.sh` | Avant une commande Bash | Fait passer la commande par `build-brief` ou `rtk`, sauf en mode auto (le mode par défaut) : Claude y écrit `rtk` lui-même |
| `main-guard-hook.sh` | Avant une commande Bash | Refuse un push vers `main` ou `master`, ou un push qu'il ne sait pas analyser |
| `humanizer-hook.sh` | Avant une commande Bash ou un skill | Refuse une commande qui publie sur GitHub un texte non passé par `humanizer` ; avant un skill, note seulement ce passage |
| `sonar-secrets` | Avant une lecture, à l'envoi d'un message | Cherche des secrets, si ses scripts sont installés dans `~/.claude/hooks/` |
| `session-intro.md` | Au démarrage et après `/clear` | Affiche le rappel de méthode |
| `dirty-skills-hook.sh` | Au démarrage | Signale les fichiers de `global/` modifiés et non commités |
| `skills/pr/worktrees.sh` | Au démarrage, au plus une fois par 24 h | Retire les worktrees oubliés (PR mergée, rien de local à perdre) de tous les dépôts de `~/IdeaProjects`, et affiche le rapport à un démarrage suivant |
| graphify | Au démarrage et à la reprise | Met à jour le graphe du projet, s'il en a un |
| `profile.sh` | Après un `cd` | Suit le compte gh du dépôt |
| `statusline-command.sh` | En continu | Affiche la barre d'état |

## Où modifier quoi

- `CLAUDE.md`, `RTK.md`, statusline, skills et agents perso : directement dans `global/` (ils sont symlinkés ;
  `global/agents/*.md` un par un dans `~/.claude/agents`).
- Profils par projet (`global/profiles.json`) : plugins, variables d'environnement (télémétrie
  coupée en perso) et compte gh selon le propriétaire du dépôt. Ils vivent dans le plugin `profile`
  (`mods/profile/` : hook `SessionStart`, script, skill `/profile`) ; `global/profile.sh` en est un lien, et le hook
  `CwdChanged` de `settings/base.json` suit le compte après un `cd`. Après `claude-config install`, lancer
  `claude plugin update profile@claude-config`.
- Plugins perso : dans `mods/<nom>/`, déclarés dans `.claude-plugin/marketplace.json` et activés dans `settings/base.json` (`<nom>@claude-config`). Pas de dossier `plugins/` : ignoré par `.gitignore`.
  Tout changement de `mods/<nom>/` monte `version` dans son `.claude-plugin/plugin.json` : Claude Code range sa
  copie par version, et `claude plugin update` ne voit rien tant qu'elle ne change pas.
- Settings : via Claude Code (`/config`…), puis `claude-config capture`. On peut aussi éditer
  `settings/base.json` à la main, puis lancer `claude-config install`.
- Surcharges propres à une machine : `settings/local.json` (non versionné), fusionné par-dessus la base.
- Nouveau template : créer `templates/<nom>/`. `{{PROJECT_NAME}}` y est remplacé par le nom du dossier cible.

## Jamais versionné

Credentials, historique, sessions, caches, `skills/synced/` : voir `.gitignore`.

## Tests

```bash
tests/run.sh           # tous les tests + shellcheck
tests/run.sh capture   # seulement les tests dont le nom contient « capture »
tests/run.sh a b       # les tests dont le nom contient « a » ou « b »
```

La sortie ne liste que les échecs, puis le total.

Pas de CI : `githooks/pre-push` lance `tests/run.sh` avant chaque push (plus de 2 min) et le refuse si l'arbre a des
modifications non commitées ou n'est pas la branche poussée. `git push --no-verify` passe outre.
`githooks/pre-commit` lance à chaque commit `shellcheck` sur les scripts du commit et les tests des règles (colonnes,
versions des plugins, budgets de lignes), sur tout l'arbre de travail. `git commit --no-verify` passe outre.
`githooks/post-merge` relance `claude-config install --no-deps` après un pull sur `main` du dépôt principal.
