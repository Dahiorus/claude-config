---
paths:
  - "global/*-hook.sh"
  - "githooks/*"
  - "tests/*.sh"
  - "settings/base.json"
---

# Hooks et tests shell

- main-guard : depuis main, pousser un worktree par `git -C <worktree> push` (un `cd` ou un switch ne compte
  qu'après `&&`). Ses limites sont en `shortcut:` en tête du hook ; une s'y ajoute quand un cas réel la demande, avec
  une ligne dans « Limites » de la PR. bash-rewrite garde sa lecture maison : une syntaxe que Claude n'écrit pas s'y
  classe « à trancher », par défaut un `shortcut:`.
- Hook ajouté ou corrigé : il est actif dans toutes les sessions dès la branche extraite. Rejouer les scripts
  adverses de la relecture, puis une mutation par garde, dans un `git worktree add` du scratchpad (le hook de
  `global/` reste actif pendant la mutation) : `assert` du motif avant d'écrire, échecs non nuls après
  (« 0 FAIL » veut dire que rien n'a été muté). Une garde sans test qui échoue reçoit le sien avant le push.
- Recette d'un hook avant `install` : `claude -p --settings <json>` (hooks pris de `settings/base.json` par `jq`).
- Test shell : une aide `jq` se lance aussi sur une sortie vide ; un test instable se mesure en boucle
  (`for i in $(seq 60)`) ; test « fichier supprimé » : un contenu distinct par fichier, sinon git y lit un renommage.
