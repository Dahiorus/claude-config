# `worktrees`

Retire les worktrees oubliés de tous les dépôts de `~/IdeaProjects`, sans n° de PR. Pas de `require-token` : le script
prend lui-même un jeton par dépôt (compte du profil du projet, sinon compte actif).

1. Lancer `bash ~/.claude/skills/pr/worktrees.sh run`, `timeout: 580000` (un appel gh par worktree, verrou attendu
   jusqu'à 5 minutes). Il ne tient pas compte du délai de 24 heures du hook, écrit la date du passage et marque son
   rapport comme affiché (le hook de la prochaine ouverture ne le répétera pas).
2. Afficher son rapport tel quel : ce qui est retiré, purgé, refusé ou non classé. Rien n'est demandé avant le
   retrait : les règles ci-dessous protègent le travail.
3. Un worktree gardé (travail non poussé, session ouverte, dépôt non classé…) reste en place : le rapport dit
   pourquoi, et il se retire à la main (`git worktree remove <chemin>`) une fois la raison levée.

## Règles

Un worktree est retiré (« oublié ») quand sa PR est mergée sur main et que rien de local ne manque à la PR. Les règles
se lisent dans l'ordre ; la première qui garde le worktree donne la raison du rapport.

| # | Gardé si… | Raison |
|---|---|---|
| 0 | un autre worktree est rangé sous lui (`.claude/worktrees/`, ignoré) | contient le worktree `<chemin>` |
| 1 | il est verrouillé | verrouillé |
| 2 | il a une modification ou un fichier non suivi | modifié ou fichier non suivi |
| 3 | un processus a son dossier courant dedans | session ouverte |
| 4 | son reflog a bougé il y a moins de 7 jours, sauf relecture d'une PR mergée | changé il y a N jours |
| 5 | aucune PR pour sa branche, ni pour `pr-<n°>` en HEAD détaché | sans PR ; N commits absents de main |
| 6 | la PR est ouverte | PR ouverte |
| 7 | la PR est fermée sans merge, ou mergée sur une base qui n'arrive pas à main | PR fermée / mergée sur `<base>` |
| 8 | la tête de la PR reste introuvable après `git fetch origin pull/<n°>/head` | tête de la PR #n introuvable |
| 9 | HEAD apporte quelque chose à la PR | contenu différent de la PR #n |

Sinon : retiré, avec la raison « PR #n mergée le `<date>` ».

**Mergée sur main** : directement, ou sur une branche dont la PR est mergée, de proche en proche, jusqu'à main
(5 niveaux au plus). Chaque base doit être mergée à la même date que la PR qu'elle porte ou après : mergée avant, ce
contenu n'a jamais atteint main.

**Rien de local ne manque à la PR** quand l'un de ces cas tient :

- l'arbre de HEAD est celui de la tête de la PR ;
- HEAD est un ancêtre de la tête de la PR (worktree en retard) ;
- fusionner HEAD dans la tête de la PR ne change rien (commits réécrits par un squash ou un rebase ; conflit → gardé) ;
- le worktree est une relecture (ci-dessous) ;
- HEAD est publié : commit ou ancienne tête de la PR (push forcé), ou contenu dans une branche que l'origine porte
  encore au même SHA.

Des commits locaux qui ne sont que des `fixup!` portent quand même du code absent de la PR : le worktree est gardé.

**Relecture** : le reflog de HEAD du worktree ne contient que sa création, des `checkout`, des `pull` en avance rapide
et des `reset` sur HEAD ; aucun commit n'y a été écrit (cas d'un `/pr review` sur la PR d'un collègue). Reflog vide,
purgé par `git gc` : pas une relecture.

Un échec de gh ou du réseau garde le worktree. Le retrait se fait sans `--force` et la branche locale reste.
