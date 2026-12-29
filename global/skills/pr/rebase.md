# `rebase`

L'invocation vaut demande de réécrire la branche et de la pousser.

1. Noter le SHA local et le SHA distant (`git rev-parse origin/<headRefName>`) : retour par `git reset --hard <sha>`.
2. `<base>` = `gh pr view <n°> --json baseRefName --jq .baseRefName`. `git fetch origin <base>`, puis dans
   l'arbre de la PR `git log --oneline origin/<base>..HEAD`. Commits qui ne sont pas ceux de la PR (base réécrite
   par squash ou rebase, ou base mergée puis PR repointée sur `main`) : `git rebase --onto origin/<base> <plus
   récent d'entre eux>`, sinon ils sont rejoués en double ; `git merge-base --fork-point origin/<base> HEAD` le
   donne quand la base est réécrite. Sinon `git rebase origin/<base>`.
3. Conflit sur un fichier que d'autres commits à rejouer touchent (`git log --oneline REBASE_HEAD..ORIG_HEAD --
   <fichier>` non vide) : il peut y revenir. PR qui finit en un seul commit (taille normale, étape 1 de
   `squash.md`) → avant de lancer l'agent, noter `git -C <arbre> rev-parse HEAD` (`<arbre>` : l'arbre de la PR ; il
   porte les résolutions déjà faites),
   `git rebase --abort`, `git reset --soft` sur le point de départ de la PR
   (`--onto` à l'étape 2 : le plus récent des commits qui ne sont pas de la PR, jamais `origin/<base>` ; sinon
   `git merge-base HEAD origin/<base>`), un commit au message de `squash.md` (passage humanizer compris), puis
   l'étape 2 de nouveau : un seul arrêt, où reprendre ces résolutions (`git show <HEAD noté>:<fichier>`).
   Rebase abandonné ensuite : `git rebase --abort`, puis `git reset --hard <SHA local de l'étape 1>` (`--abort` seul
   laisse le commit réuni) ; refusé en mode auto → donner la commande à lancer avec `!`.
   PR volumineuse → garder ses commits, l'agent à chaque arrêt.
   Conflits : l'agent `rebase-resolver` (modèle `opus` passé explicitement) lit les deux versions et propose, fichier
   par fichier, la résolution qui garde l'intention de chacune ; jamais `--ours`/`--theirs` en bloc.
   Intention ambiguë → montrer le conflit et attendre la décision (rebase laissé en cours).
   Le brief de l'agent donne la base (`origin/<base>`).
4. Libellé ou identifiant renommé par la base (`git diff <départ> origin/<base>`, `<départ>` : avec `--onto`, le plus
   récent des commits qui ne sont pas de la PR, étape 2 ; sinon `git merge-base <SHA local de l'étape 1>
   origin/<base>`) → chercher l'ancien nom dans les tests de la PR, même sans conflit : une assertion négative
   (`doesNotMatch`, `assertNotContains`) sur un nom disparu reste verte sans rien prouver. Y mettre le nouveau nom,
   dans un nouveau commit de la PR (message passé par l'agent `humanizer-writer`, sauf dans `squash`, qui le réunit).
   Dans tous les cas, vérification du projet dans l'arbre de la PR. Rouge → ne pas pousser, rapporter, laisser l'arbre
   en l'état.
5. Approbations existantes (première requête d'`approvals`, `SKILL.md`, sans `pr-risk`) → prévenir qu'un push forcé
   peut les invalider, puis pousser :
   `git push --force-with-lease=<headRefName>:<SHA distant noté> origin <headRefName> # humanizer: sans objet`
   (aucun texte publié : sans le marqueur, le hook `humanizer-hook.sh` refuse ce push forcé), jamais `--force` seul.
   Commits réunis à l'étape 3 ou commit ajouté à l'étape 4 : leur message est un texte publié, pousser sans
   le marqueur.
   Push refusé parce que l'utilisateur a écrit depuis le passage humanizer : repasser le message, amender, repousser.
6. Leçons dans `lecons.md`. Rapport : commits rejoués (ou réunis en un, étape 3), fichiers en conflit et résolution
   choisie, noms renommés par la base et tests corrigés (ou « aucun »), résultat des tests, nouveau SHA.
