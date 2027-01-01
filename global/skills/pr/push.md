# `push`

L'invocation vaut demande explicite de pousser et d'ouvrir la PR ;
le lancement par `feature` ou `bugfix` aux conditions du § « Push automatique » aussi. Jamais de squash ni de
réécriture : une PR peut porter plusieurs commits ; un historique désordonné se signale au plus dans le rapport.

`/pr push draft` (« pousse en draft ») : lire `push-draft.md` avant la première commande (ligne « Lu »), il change les
étapes 1, 2, 4, 5 et 6.

`/pr push` sans `draft` sur une PR en draft (`gh pr view --json isDraft,body`) : tâches restantes dans « État » →
les citer et demander avant de continuer. Sinon toutes les étapes, la description réécrite sans la section « État »
(`update-desc`), puis `gh pr ready` et `pr-risk` (étape 4). `merge` refuse un draft.

0. **Depuis la branche principale** (`<principale>` : `main`, ou `master` sur un dépôt pas encore migré) — `git fetch
   origin <principale>` ; ni modification en cours ni commit en avance sur `origin/<principale>` (`git log
   origin/<principale>..HEAD`) → rien à pousser, le dire et s'arrêter. Sinon `git switch -c <type>/<sujet>` depuis
   l'état courant (type d'après le contenu : `feat`, `fix`, `docs`, `chore` ; sujet court en kebab-case), qui emporte
   commits et modifications, puis `git branch -f <principale> origin/<principale>` pour la remettre au niveau du distant
   (ses commits vivent désormais sur la branche). Modifications en cours : les lister et demander avant de les commiter.
1. Le diff contre `origin/<base>` (`<base>` : celle de la PR, `<principale>` sans PR) ajoute ou change une règle
   écrite en texte (skill, doc, `CLAUDE.md`, `AGENTS.md`, spec), ou y fait une exception → `git grep` de ses autres
   formulations (synonymes compris) dans tout le dépôt et dans la description de la PR, puis alignement commité.
   Ensuite, vérification au vert dans cette session, sinon la lancer et lire la sortie. Rouge → on ne pousse pas. Ni
   merge ni rebase de `origin/<base>` ici : un conflit avec la base se règle à `merge` (étape 3 de `merge.md`).
2. **Reste à faire** — le projet en a un (skill `todo`) : y rayer les points que la PR règle et ajouter ses « hors
   périmètre » et reliquats (spec, plan, `recette.md`, points non retenus de `final-review.md`
   (définis dans `~/.claude/skills/feature/tri.md`, « Tri des retours »), avec leur origine et avec leur ligne de
   pertinence). Un point que « Report » du même fichier ne retient pas ne va ni au reste à faire ni en issue et n'est
   pas proposé : il reste dans `final-review.md`, le rapport n'en donne que le nombre. Contrôler ensuite
   chaque point que la branche ajoute ou reformule, commité avant ce push compris : ce qu'il affirme du code ou d'un
   service tiers se vérifie (`~/.claude/skills/todo/SKILL.md`, « Actions »), puis il se confronte, maquettes citées
   comprises, aux autres points, aux specs du dépôt et aux issues ouvertes (dépôt aux issues activées). Inexact, déjà
   livré ou en double d'un autre point → le corriger ou le retirer ; suivi par une issue ouverte → le garder, avec
   renvoi à `#n` ; contredit par une spec → demander ce qui fait foi. Puis commiter le fichier avec la PR, corrections
   du contrôle comprises ; chaque point reporté et gardé reçoit, dans `final-review.md`, la mention « reste à faire ».
   Aucun point à rayer, à ajouter ni à contrôler → passer.
   **Issues** — dépôt aux issues activées (`gh repo view --json hasIssuesEnabled`) : chaque point ajouté qui est un
   problème retenu par « Report » (dette du §7 de la spec, `shortcut:` et review non retenue compris ; jamais une
   évolution) devient une issue proposée, sauf deux cas. Dette locale à une méthode que la PR touche, au
   découpage mécanique (chaîne de `if`, extraction d'une fonction) : la proposer d'abord comme correctif dans la PR.
   Point que la liste « Ne pas signaler » de la grille exclut (longueur d'un fichier de test, par exemple) : relire
   cette liste avant, pas d'issue. Doublon d'abord (`gh issue list --state open --search "<mots-clés>"`) :
   trouvé → le citer, pas de nouvelle issue. Montrer la liste (titre, label, origine), chaque point offert aussi en
   correctif dans la PR, et attendre l'accord (« crée tout », « crée 1, 3 », « corrige 2 ») : une issue est visible
   de l'équipe. Point à corriger : un commit par point, sans issue, sa ligne retirée du reste à faire, son SHA dans
   `final-review.md` à la place de « reste à faire », puis l'étape 1 rejouée (vérification au vert comprise).
   Point à créer : `gh issue create --body-file <fichier>`, titre court, corps en français (constat avec
   `fichier:ligne`, impact, piste, origine : PR et spec ; ce qu'il affirme de plus que le point contrôlé se vérifie
   comme lui), label `dette-technique` ou `hors-perimetre` (créé s'il manque : `gh label create <label>`), corps passé
   par l'agent `humanizer-writer` après l'accord, juste avant la création. La ligne du reste à faire renvoie à `#n`.
3. `git push` simple (`-u origin <branche>` la première fois). Depuis un worktree, le cwd remis à zéro est le dépôt
   principal sur main et le hook refuse : `git -C <arbre> push origin <branche>` (`-u` la première fois), branche
   écrite en clair, dans un appel à part du commit.
4. Aucune PR ouverte pour la branche : `gh pr create --body-file <chemin absolu en clair>` (titre = sujet du
   commit ou de la feature, description comme `update-desc` (`SKILL.md` : fonctionnelle, en français, sans détail
   d'un autre projet), passée par l'agent `humanizer-writer`, terminée par une ligne `Closes #n` par issue que la PR
   règle entièrement, prise dans la spec, les commits ou la branche ; une issue réglée en partie est citée sans
   `Closes`). PR existante : mettre à jour la description si le périmètre a changé (`update-desc`).
   Avant `gh pr create`, relire la description contre le diff de la PR (`git diff origin/<base>...HEAD`, trois
   points : avec deux points, un commit de main absent de la branche passe pour retiré par la PR) : chaque
   affirmation s'y retrouve, et chaque commande citée (le grep de l'étape 1 compris) applique les règles
   que la PR ajoute. Une absence de changement annoncée (« ne change pas », « reste identique »…) se vérifie contre
   la condition que teste le code (par exemple une taille ou un état), pas contre les cas courants.
   PR créée, ou existante non draft → skill `pr-risk` sur elle, invoqué par la session (depuis un sous-agent, son
   fork ne publie rien) ; son niveau et ses relectures humaines vont au rapport. Lancé en agent, son brief dit :
   « publie ou mets à jour le commentaire sans demander, l'invocation de `/pr` par l'utilisateur,
   ou le push automatique, vaut accord ».
   Recette faite (`recette.md`) : passer son verdict et ses trous, tels quels, en args du skill ou dans le brief de
   l'agent. `pr-risk` ne lit pas le dossier de suivi, sinon il rapporte comme dangers ce que la recette a déjà réfuté.
5. **Suite sans relecture humaine**, après `pr-risk` (étape 4). Ne part pas : invocation par `release` (son étape 3
   merge après la CI), `push` simple d'une autre action (`comments`, `recette` : la suite en cours, s'il y en a une,
   garde la main), action nommée après `push` (`/pr push recette` : elle prend la place de la suite), recette notée
   « à faire par l'utilisateur ». Moyen, Élevé ou « non lancé » (vaut Moyen) → pas de suite : le rapport donne le
   nombre de relectures humaines. Faible (0 relecture humaine) sur le commit en tête → lire `push-suite.md` (ligne
   « Lu »), qui le vérifie et donne les étapes et les arrêts.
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
pour un `/pr push` tapé, correctifs choisis faits et vérifiés (étape 2), puis reprise à l'étape 3.
Point contredit par une spec (étape 2) : même arrêt, puis réponse appliquée et reprise de l'étape 2.
`/pr push draft` n'est jamais automatique.

