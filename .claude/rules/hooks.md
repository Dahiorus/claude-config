---
paths:
  - "global/*-hook.sh"
  - "githooks/*"
  - "tests/*.sh"
  - "settings/base.json"
---

# Hooks et tests shell

- main-guard : depuis main, pousser un worktree par `git -C <worktree> push`. Ses limites sont en `shortcut:` en tête
  du hook ; une s'y ajoute quand un cas réel la demande, avec une ligne dans « Limites » de la PR. bash-rewrite garde sa
  lecture maison : une syntaxe que Claude n'écrit pas s'y classe « à trancher », par défaut un `shortcut:`.
- Hook ajouté ou corrigé : il est actif dans toutes les sessions dès la branche extraite. Motif changé : avant la
  review, rejouer base et tête sur les commandes voisines légitimes et chaque forme de mot shell (guillemets, `$(…)`,
  accents graves, `${…}`). Puis les scripts adverses de la relecture et une mutation par garde, dans un `git worktree
  add` du scratchpad (le hook de `global/` reste actif) : `assert` du motif avant d'écrire, échecs non nuls après
  (« 0 FAIL » : rien n'a été muté). Une garde sans test qui échoue reçoit le sien avant le push.
- Recette d'un hook avant `install` : `claude -p --settings <json>` (hooks pris de `settings/base.json` par `jq`).
- Test shell : aide `jq` lancée aussi sur une sortie vide ; test instable mesuré en boucle (`for i in $(seq 60)`) ;
  fichier supprimé : contenus distincts (sinon renommage) ; garde de texte : par occurrence (`grep -o`), pas par ligne.
