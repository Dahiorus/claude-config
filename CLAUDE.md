# claude-config

Une règle vérifiable par un programme va dans `tests/` ou un hook, pas ici.

## Tests et push

- Vérification : `bash tests/run.sh` (tests + shellcheck), que le pre-push relance : plus de 2 min.
- `git commit`, `git push` et `bash tests/run.sh` partent seuls dans leur message, sans autre appel Bash : sinon le
  classifieur répond « no verdict ».
- Session `EnterWorktree` : Claude Code refuse `git -c`, `VAR=$(…) git/gh`, les heredocs qui citent git et les longs
  `gh api -f body=…`. Passer par un fichier (`--input`, `--body-file`) ou sortir du worktree (`ExitWorktree` `keep`).
- `gh` et `git` se lancent depuis l'arbre du dépôt, jamais après un `cd` vers le scratchpad : fichier par chemin absolu.
- Modifications d'une autre session dans le dépôt principal : ni remiser ni commiter, pousser depuis
  `git worktree add ../claude-config.worktrees/<nom> <branche>`.
- Une autre session peut commiter sur la branche extraite ou modifier `global/skills/*` (reliés à `~/.claude`) :
  commiter fichier par fichier, jamais `git add -A` (la permission laisse passer `git -C` et `rtk`), et lire
  `git log --oneline origin/main..` avant de pousser. Commit étranger : le recréer sur sa branche, quitter la branche,
  demander `! git branch -f <branche> <sha>` (le classifieur refuse `git reset --hard`).

## Hooks, règles et skills

- Avant de modifier un hook, un test shell ou `settings/base.json` : `.claude/rules/hooks.md` ; un skill, un agent ou
  une règle écrite : `.claude/rules/skills.md`. Read, Edit et Write les chargent seuls ; les lire avant une édition par
  Bash ou dans un autre worktree que celui de la session.
- Processus : `pgrep -x`, jamais `pgrep -a` ni `ps aux` : la ligne de commande de l'appel Bash expose `GH_TOKEN`.
- Texte français ou Markdown, édition en masse par script : `assert` du motif, puis `git diff --stat`.

## Installation et réglages

- `install` génère `settings.json` (`settings/base.json` + `local.json`) et `capture` remonte dans `base.json`,
  public, toute clé absente de `local.json` : un secret va dans `settings/local.json`.
