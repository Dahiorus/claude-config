# `merge` : PR empilées

Lu depuis `merge.md` : « PR empilées » dès que la PR est empilée (en tête de `merge.md`, avant l'étape 1) ;
« Rapport d'une pile » à l'étape 7, dès qu'une PR du dessus a été listée en tête de `merge.md`, repointée ou signalée au
nettoyage (PR intégrée comprise).

## PR empilées

Pile GitHub : `gh api repos/<owner/repo>/pulls/<n°> --jq .stack` non nul.
Seule une PR de pile GitHub passe par `merge-async` ; toute autre PR empilée se merge par la commande de
l'étape 4 (`gh pr merge`), même si sa base n'est pas main ou qu'une PR ouverte la vise.
Base ≠ main dont la PR est déjà mergée (`gh pr list --head <base> --state merged --json baseRefName,mergedAt`,
la plus récente) et qu'aucune PR ouverte n'a pour tête (`gh pr list --head <base> --state open` vide) :
repointer d'abord sur la base de cette PR (`gh pr edit <n°> --base <sa base>`), avant le squash (étape 3),
puis merger ;
repointage refusé → s'arrêter et le dire.
Base protégée (`gh api repos/<owner/repo>/branches/<base> --jq .protected` vrai, branche longue comme `develop`) :
demander avant de repointer, refus → s'arrêter.

`gh pr merge` et l'API synchrone refusent une PR de pile (« part of a stack ») :
`gh api -X PUT repos/<owner/repo>/pulls/<n°>/merge-async -f merge_method=rebase -f merge_action=direct_merge
-f sha=<headRefOid complet>`, sur la PR du bas d'abord, à la place de `gh pr merge`
(étape 4, dont la règle du refus par la garde humanizer vaut aussi ici).
Toujours « enqueued » après quelques minutes : renvoyer la même requête. Merge fini quand
`gh pr view <n°> --json state,mergeCommit` donne `MERGED` (revérifier toutes les 10 s) : le SHA de merge est
`mergeCommit.oid`. Issues, déploiement et nettoyage (étape 5) ne partent qu'ensuite, le nettoyage une fois la
suivante repointée sur main (`gh pr view <suivante> --json baseRefName`). GitHub rebase et repointe lui-même la
suivante, sans `gh pr edit --base` ni rebase local (le push forcé échouerait en « stale info ») : dans son arbre,
`git fetch` puis `git reset --hard origin/<branche>`, attendre sa CI sur le nouveau SHA, puis la merger de même
(merge-async tant qu'elle est dans une pile, ce qui vaut pour la PR du haut).

## Rapport d'une pile

Chaque PR du dessus listée en tête de `merge.md`, repointée ou signalée au nettoyage (PR intégrée comprise) a sa ligne :
numéro, auteur, base avant et après, repointée par GitHub, par le skill, ou signalée ; hors pile GitHub, ses
commits gardent les anciens SHA de la base :
proposer `/pr <n°> rebase`, sans le lancer.
La « base après »
se relit par `gh pr view <n°> --json state,baseRefName` pour chaque PR de la ligne ; une PR fermée y est dite fermée.
