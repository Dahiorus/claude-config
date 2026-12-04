# `worktrees`

Retire les worktrees oubliés de tous les dépôts de `~/IdeaProjects`, sans n° de PR. Pas de `require-token` : le script
prend lui-même un jeton par dépôt (compte du profil du projet, sinon compte actif).

1. Lancer `bash ~/.claude/skills/pr/worktrees.sh run`, `timeout: 580000` (un appel gh par worktree, verrou attendu
   jusqu'à 10 minutes). Il ne tient pas compte du délai de 24 heures du hook, écrit la
   date du passage et marque son rapport comme affiché (le hook de la prochaine ouverture ne le répétera pas).
2. Afficher son rapport tel quel : ce qui est retiré, purgé, refusé ou non classé. Rien n'est demandé avant le
   retrait : les gardes du classement protègent le travail.
3. Un worktree gardé (travail non poussé, session ouverte, dépôt non classé…) reste en place : le rapport dit
   pourquoi, et il se retire à la main (`git worktree remove <chemin>`) une fois la raison levée.
