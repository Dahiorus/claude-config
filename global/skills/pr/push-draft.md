# `push draft`

Lu depuis `push.md` pour `/pr push draft` (« pousse en draft »). Travail interrompu : branche avec la spec et le plan
seuls ou un plan entamé. Les étapes de `push.md` changent ainsi :
- étape 1 : pas de grep des règles (il se fait au push final) ; vérification au vert seulement si du code a changé
  depuis `origin/<base>`. Rouge → le dire et demander : pousser quand même sauve le travail, la description le note
  (un hook pre-push qui lance les tests refuse ce push : le dire, `git push --no-verify` seulement sur accord) ;
- étape 2 passée : reste à faire et issues attendent le push final ;
- étape 4 : `gh pr create --draft`, description = objectif tiré de la spec, puis une section « État » : tâches du
  plan faites (titre, SHA) et restantes, vérification (vert, rouge, sans code). Draft existant : mettre « État » à
  jour. Pas de `pr-risk`. La relecture contre le diff (étape 4) ne vise que « État » : l'objectif décrit la cible ;
- étape 5 : sautée, pas de suite (pas de `pr-risk`) ; étape 6 : rapport sans le rappel de recette, avec la
  commande de reprise (`/feature implémente @<chemin du plan>`)
  et le rappel que `/pr push` sans `draft` sortira la PR du draft.

`/pr push draft` sur une PR déjà prête (`isDraft` faux) : ne rien pousser ni modifier, le dire et proposer
`gh pr ready --undo` à l'utilisateur.
