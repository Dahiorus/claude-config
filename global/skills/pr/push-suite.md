# `push` : suite

Lu depuis l'étape 5 de `push.md`, quand `pr-risk` rend Faible et qu'aucun cas « Ne part pas » ne joue.

## Suite sans relecture humaine

Ces étapes dans l'ordre, arrêt à la première en échec :

1. **Tests** — CI attendue comme à l'étape 4 de `merge.md` (critère, attente, délais) ; rouge, ou aucun check
   après son délai → arrêt. Pas de CI : la vérification de l'étape 1 de `push.md` en tient lieu.
2. **Review et comments** — `review comments` sur la PR, en boucle (étape 6 de `comments.md`, 3 tours au plus),
   avec le « Rejeu » ci-dessous entre deux tours ; `review` y saute son étape 3 (`pr-risk`), déjà joué sur ce SHA.
   Arrêt : tout ce que l'étape 6 de `comments.md` (« Arrêt ») rapporte comme resté ouvert, un statut Sonar qui
   attend l'accord, ou des issues Sonar non lues.
3. **Recette** — dépôt qui déploie ses PR, su avant le déploiement : CLAUDE.md du projet, ou bloc d'environnement
   dans la description d'une PR récente (`gh pr list --state all --limit 5 --json title,body`, étape 2 de `recette.md`).
   Déploiement déclenché par le titre (`[DEPLOY_PR]`) : rien, dit au rapport. Sinon
   attendre le lien de la PR, ~15 min au plus, puis jouer les scénarios du plan ou de `recette.md` du dossier de
   suivi (action `recette`) ; aucun scénario prévu (plan, `recette.md`) : rien, dit au rapport. Lien absent après
   le délai, déploiement en échec, ou écart trié « à trancher » → arrêt.
   Dépôt qui ne déploie pas ses PR : rien, dit au rapport (la recette locale a joué le même code).
4. **Fin** — « prête à merger » : rapport avec `/pr N merge` prêt à copier. La suite ne merge jamais.

## Rejeu

Chaque push de la suite (correctif de `comments` ou de `recette`) relance `pr-risk`, puis l'étape 1 de la suite
(Tests), avant le tour ou l'étape suivante : la suite ne compare pas encore le SHA jugé
(`<!-- pr-risk-head: … -->`) à la tête de la PR.
Correctif de `recette` poussé : un tour de `review comments` sur ce correctif (périmètre de l'étape 0 de
`review.md`) avant la Fin, mêmes arrêts que l'étape 2.

## Arrêt

Niveau plus haut que Faible (étape 5 de `push.md`) → arrêt. Tout arrêt : le rapport donne l'étape atteinte, la cause et
la commande qui reprend (`/pr N review comments` après l'étape 1 (CI corrigée et verte) ou la 2,
`/pr N recette` après la 3, `/pr N merge` après un arrêt de niveau, la relecture humaine faite).
