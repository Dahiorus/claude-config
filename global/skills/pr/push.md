# `push`

L'invocation vaut demande explicite de pousser et d'ouvrir la PR ;
le lancement par `feature` ou `bugfix` aux conditions du § « Push automatique » aussi. Jamais de squash ni de
réécriture : une PR peut porter plusieurs commits ; un historique désordonné se signale au plus dans le rapport.

**Draft** (`/pr push draft`, « pousse en draft ») : travail interrompu, branche avec la spec et le plan seuls ou
un plan entamé. Les étapes changent ainsi :
- étape 1 : pas de grep des règles (il se fait au push final) ; vérification au vert seulement si du code a changé
  depuis `origin/main`. Rouge → le dire et demander : pousser quand même sauve le travail, la description le note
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

`/pr push` sans `draft` sur une PR en draft (`gh pr view --json isDraft,body`) : tâches restantes dans « État » →
les citer et demander avant de continuer. Sinon toutes les étapes, la description réécrite sans la section « État »
(`update-desc`), puis `gh pr ready` et `pr-risk` (étape 4). `merge` refuse un draft.

0. **Depuis `main`** — `git fetch origin main` ; ni modification en cours ni commit en avance sur `origin/main`
   (`git log origin/main..HEAD`) → rien à pousser, le dire et s'arrêter. Sinon `git switch -c <type>/<sujet>` depuis
   l'état courant (type d'après le contenu : `feat`, `fix`, `docs`, `chore` ; sujet court en kebab-case), qui emporte
   commits et modifications, puis `git branch -f main origin/main` pour remettre `main` au niveau du distant (ses
   commits vivent désormais sur la branche). Modifications en cours : les lister et demander avant de les commiter.
1. Le diff contre `origin/main` ajoute ou change une règle écrite en texte (skill, doc, `CLAUDE.md`, `AGENTS.md`,
   spec), ou y fait une exception → `git grep` de ses autres formulations (synonymes compris) dans tout le dépôt et
   dans la description de la PR, puis alignement commité. Ensuite, vérification au vert dans cette session, sinon la
   lancer et lire la sortie. Rouge → on ne pousse pas.
2. **Reste à faire** — le projet en a un (skill `todo`) : y rayer les points que la PR règle et ajouter ses « hors
   périmètre » et reliquats (spec, plan, `recette.md`, points non retenus de `final-review.md`
   (définis dans `feature`, « Tri des retours »), avec leur origine et avec leur ligne de pertinence), puis le
   commiter avec la PR ; chaque point reporté y reçoit, dans `final-review.md`, la mention « reste à faire ». Un
   point non retenu de faible pertinence ne va ni au reste à faire ni en issue : il reste dans `final-review.md`
   (faible pertinence : cas limite du tri de `feature`, jamais un « à trancher »). Rien à changer → passer.
   **Issues** — dépôt aux issues activées (`gh repo view --json hasIssuesEnabled`) : chaque point ajouté qui est de
   la dette (§7 de la spec, `shortcut:`, review non retenue) ou un problème hors périmètre découvert pendant le
   développement devient une issue proposée, sauf deux cas. Dette locale à une méthode que la PR touche, au
   découpage mécanique (chaîne de `if`, extraction d'une fonction) : la proposer d'abord comme correctif dans la PR.
   Point que la liste « Ne pas signaler » de la grille exclut (longueur d'un fichier de test, par exemple) : relire
   cette liste avant, pas d'issue. Doublon d'abord (`gh issue list --state open --search "<mots-clés>"`) :
   trouvé → le citer, pas de nouvelle issue. Montrer la liste (titre, label, origine) et attendre l'accord (« crée
   tout », numéros) : une issue est visible de l'équipe. Puis `gh issue create --body-file <fichier>` par point : titre court, corps en français
   (constat avec `fichier:ligne`, impact, piste, origine : PR et spec), label `dette-technique` ou `hors-perimetre`
   (créé s'il manque : `gh label create <label>`). Corps passé par l'agent `humanizer-writer` après l'accord, juste
   avant la création. La ligne du reste à faire renvoie à `#n`.
3. `git push` simple (`-u origin <branche>` la première fois). Depuis un worktree, le cwd remis à zéro est le dépôt
   principal sur main et le hook refuse : `git -C <arbre> push origin <branche>` (`-u` la première fois), branche
   écrite en clair, dans un appel à part du commit.
4. Aucune PR ouverte pour la branche : `gh pr create --body-file <fichier>` (titre = sujet du commit ou de la feature, description
   fonctionnelle en français, sans détail d'un autre projet (nom, PR, taille, venus d'une autre session), passée par
   l'agent `humanizer-writer`, terminée par une ligne `Closes #n` par issue que la PR
   règle entièrement, prise dans la spec, les commits ou la branche ; une issue réglée en partie est citée sans `Closes`). PR existante : mettre à jour la description si le périmètre a changé (`update-desc`, `SKILL.md`).
   Avant `gh pr create`, relire la description contre le diff de la PR (`git diff origin/<base>...HEAD`, trois
   points : avec deux points, un commit de main absent de la branche passe pour retiré par la PR) : chaque
   affirmation s'y retrouve, et chaque commande citée (le grep de l'étape 1 compris) applique les règles
   que la PR ajoute.
   PR créée, ou existante non draft → skill `pr-risk` sur elle, invoqué par la session (depuis un sous-agent, son
   fork ne publie rien) ; son niveau et ses relectures humaines vont au rapport. Lancé en agent, son brief dit :
   « publie ou mets à jour le commentaire sans demander, l'invocation de `/pr` par l'utilisateur,
   ou le push automatique, vaut accord ».
5. **Suite** — § « Suite sans relecture humaine » ci-dessous.
6. Rapport : commit(s), lien de la PR, grep de l'étape 1, ce qui reste (recette, review), étape atteinte par la
   suite. Terminer par ce rappel, mot pour mot, sauf si la suite a joué la recette, ou atteint « prête à merger »
   après un push automatique (recette locale conforme ou sans recette prévue) :
   « Recette : `/clear`, puis `/pr N recette` avec tous les retours en un message — liste numérotée écran + élément +
   observé + attendu + périmètre, règle générale plutôt que cas. »

## Push automatique

`feature` (fin de l'étape 7, tri rapporté) et `bugfix` (après le commit `🐛` de l'étape 9) lancent `/pr push`
d'eux-mêmes, quel que soit le niveau de criticité (`pr-risk`), quand toutes ces conditions tiennent :
- aucun « à trancher » en attente dans `final-review.md`, les `N…` d'une review « non lancée » compris ;
- vérification au vert ; recette conforme, sans recette prévue, ou notée « à faire par l'utilisateur » (application
  native : la PR s'ouvre, mais la suite ne part pas, un humain devant encore la jouer) ;
- pas de PR en draft pour la branche : en sortir la rendrait visible de l'équipe.

Une condition manque → arrêt, rapport avec `/pr push` prêt à copier. Après un « corrige … », correctifs faits et plus
aucun « à trancher » → le push part sans redemander. Issues proposées à l'étape 2 : arrêt et accord attendu, comme
pour un `/pr push` tapé, puis reprise à l'étape 3. `/pr push draft` n'est jamais automatique.

## Suite sans relecture humaine

Après `pr-risk` (étape 4). Ne part pas : invocation par `release` (son étape 3 merge après la CI), `push` simple
d'une autre action (`comments`, `recette` : la suite en cours, s'il y en a une, garde la main),
action nommée après `push` (`/pr push recette` : elle prend la place de la suite), recette notée
« à faire par l'utilisateur ».
Moyen, Élevé ou « non lancé » (vaut Moyen) → pas de suite : le rapport donne le nombre de relectures humaines.
Faible (0 relecture humaine) sur le commit en tête → ces étapes dans l'ordre, arrêt à la première en échec :

1. **Tests** — CI attendue comme à l'étape 4 de `merge.md` (critère, attente, délais) ; rouge, ou aucun check
   après son délai → arrêt. Pas de CI : la vérification de l'étape 1 de `push.md` en tient lieu.
2. **Review et comments** — `review comments` sur la PR, en boucle (étape 6 de `comments.md`, 3 tours au plus),
   avec le rejeu ci-dessous entre deux tours ; `review` y saute son étape 3 (`pr-risk`), déjà joué sur ce SHA.
   Arrêt : un « à trancher », une réponse ou un statut Sonar qui attend l'accord, une bloquante encore là après 3
   tours, une non-bloquante laissée en attente par l'arrêt de la boucle, ou des issues Sonar non lues.
3. **Recette** — dépôt qui déploie ses PR, su avant le déploiement : CLAUDE.md du projet, ou bloc d'environnement
   dans la description d'une PR récente (`gh pr list --state all --limit 5 --json title,body`, étape 2 de `recette.md`).
   Déploiement déclenché par le titre (`[DEPLOY_PR]`) : rien, dit au rapport. Sinon
   attendre le lien de la PR, ~15 min au plus, puis jouer les scénarios du plan ou de `recette.md` du dossier de
   suivi (action `recette`) ; aucun scénario prévu (plan, `recette.md`) : rien, dit au rapport. Lien absent après
   le délai, déploiement en échec, ou écart trié « à trancher » → arrêt.
   Dépôt qui ne déploie pas ses PR : rien, dit au rapport (la recette locale a joué le même code).
4. **Fin** — « prête à merger » : rapport avec `/pr N merge` prêt à copier. La suite ne merge jamais.

Chaque push de la suite (correctif de `comments` ou de `recette`) relance `pr-risk`, puis l'étape 1 de la suite
(Tests), avant le tour ou l'étape suivante : la suite ne compare pas encore le SHA jugé
(`<!-- pr-risk-head: … -->`) à la tête de la PR.
Correctif de `recette` poussé : un tour de `review comments` sur ce correctif (périmètre de l'étape 0 de
`review.md`) avant la Fin, mêmes arrêts que l'étape 2.
Niveau plus haut que Faible → arrêt. Tout arrêt : le rapport donne l'étape atteinte, la cause et
la commande qui reprend (`/pr N review comments` après l'étape 1 (CI corrigée et verte) ou la 2,
`/pr N recette` après la 3, `/pr N merge` après un arrêt de niveau, la relecture humaine faite).
