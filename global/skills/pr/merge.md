# `merge`

L'invocation vaut demande de squasher et de merger : c'est le merge qui impose l'historique final.
PR en draft (`gh pr view <n°> --json isDraft,body`) → ne rien faire : le dire, avec les tâches restantes de
sa section « État » s'il y en a, et proposer `/pr push` (qui la sort du draft, `push.md`), puis `merge`.
PR empilée (base ≠ main, ou visée par une PR ouverte : `gh pr list --base <headRefName>
--state open --json number,author` non vide, liste gardée pour le rapport) : lire `merge-pile.md` avant l'étape 1
(ligne « Lu »), merger de bas en haut. Sinon rien à lire ici : l'étape 7 lit au besoin « Rapport d'une pile ».

1. **Reliquats** — avant d'envoyer quoi que ce soit au reste à faire, passer en revue les points qu'il recevrait (ceux
   de l'étape 2 de `push.md`, plus ceux déjà ajoutés par cette PR) et ceux qu'il contient déjà sur le périmètre de la
   PR. L'agent `feedback-triager` (mode `reliquats`, modèle `sonnet` passé explicitement ; base de la PR,
   `baseRefName`, au brief) les trie comme dans `~/.claude/skills/feature/tri.md` (« Tri des retours ») : faisable ici
   (petit, dans le périmètre, une seule façon raisonnable, sans effet sur une décision de la spec, ni cas limite ni
   « à trancher » : table de l'agent) → le faire dans la PR, un commit par point, vérification du projet au vert ; sinon
   → reste à faire, avec sa raison en une ligne et sa ligne de pertinence ; reliquat de faible pertinence (cas limite)
   ou que « Report » de `tri.md` ne retient pas → ni fait ni reporté, compté au rapport ; déjà au reste à faire avant la
   PR, ou noté « reporté à la demande de l'utilisateur » dans `final-review.md`, il y reste. Rien de faisable → passer.
2. **Leçons** — avant le squash, pour qu'elles partent dans la PR et pas dans une PR à part. Sans attendre de demande,
   l'agent `lessons-extractor` (modèle `sonnet` passé explicitement ; brief : dossier de suivi, racine, arbre de la PR,
   description de la PR, projet `claude-config` ou non) lit le `lecons.md` et le `final-review.md` du dossier de suivi,
   puis ceux des PR précédentes (`<racine>/.superpowers/sdd/*/`) et, pour une règle globale, les `lecons.md` des autres
   projets, et trie les leçons par étiquette (« Trier » et « Récidive » de l'agent) : il propose une garde mécanique,
   une règle, ou le déplacement ou le retrait d'une règle qui a récidivé ; un hook ou un script trop gros pour la PR
   devient une issue ou un point du reste à faire, créé par la session après accord comme à l'étape **Issues** de
   `push.md`, sans l'offre de correctif dans la PR. Cibles : l'`AGENTS.md`, le `CLAUDE.md`, les `.claude/rules/*.md`
   ou les tests du projet, la grille qualité
   (`~/.claude/grille-qualite.md`) pour une règle de tous les projets, ou les fichiers globaux quand la règle est
   pour le skill ou l'agent global en cause. Ses propositions arrivent ensemble, en diff, avec la pertinence de chaque
   leçon et sa preuve, montrées sans attendre qu'on les demande, et ne s'appliquent qu'après
   accord, en un commit de la PR. Une règle globale (grille qualité, skills `pr`…) hors du projet `claude-config` ne
   s'écrit pas dans ses fichiers depuis cette session : après accord, `/notify claude-config` avec le diff proposé
   (skill `notify`), et la session `claude-config` l'applique dans sa propre PR. Si elle a quand même été écrite
   directement dans ses fichiers, `/notify claude-config` au minimum : fichiers modifiés et diff, pour qu'elle passe
   dans une PR. Une proposition qui
   s'appuie sur un autre projet le dit : ni le nom de ce projet, ni le texte de ses leçons, ni les chemins de la
   colonne « Source » ne vont dans le commit, la description ou une issue ; le message `notify` peut les citer, en
   rappelant qu'ils restent hors de la PR.
3. **Squash** — PR posée sur une base déjà mergée (section « PR empilées » de `merge-pile.md`) : la repointer
   d'abord, le squash rebase alors ses commits de l'ancienne base (étape 1 de `squash.md`). Après le repointage,
   `<base>` se relit par `gh pr view <n°> --json baseRefName --jq .baseRefName` : l'ancienne base n'existe plus.
   Branche en conflit avec `origin/<base>` (`git merge-tree --write-tree origin/<base> HEAD` en échec, après
   `git fetch origin <base>`) : étapes de `rebase.md` d'abord, vérification du projet comprise (tests unitaires et
   d'intégration), puis `recette.md` si une recette a joué un fichier en conflit. Résolution qui dévie la PR
   (logique réécrite au-delà de l'intention des deux côtés, fichiers hors du périmètre de la PR) : `git rebase
   --abort` (commits réunis : retour au SHA local, étape 3 de `rebase.md`), ne pas merger, rendre la main avec les
   fichiers en conflit, ce que la base y a changé et ce que la résolution imposerait.
   Sans conflit mais en retard sur `origin/<base>` : la PR et la base peuvent casser les
   tests une fois combinées ; le squash rebase et relance la vérification (étapes 1 et 2 de `squash.md`), il ne se
   saute donc pas.
   Puis reste à faire à jour (étape 2 de `push.md`), puis étapes de `squash.md`, sauf si l'historique en
   est déjà le résultat (un commit, ou un par pan fonctionnel, sans commit de correctif depuis)
   et à jour avec `origin/<base>` (`baseRefName` de la PR).
   Squash sauté : marque « livrée » en PR multiples (étape 1 de
   `squash.md`) et message du commit passé par l'agent `humanizer-writer` quand même, push forcé avec bail comme dans
   `squash.md` si le message change. Commit qui n'est pas le dernier : fichier dont la 1re ligne est
   `amend! <sujet actuel du commit>`, puis une ligne vide et le nouveau message entier ; `git commit --allow-empty -F
   <fichier>`, puis `GIT_SEQUENCE_EDITOR=true git rebase -i --autosquash origin/<base>`.
4. **Merge** — fichier de `src/` supprimé ou déplacé alors que le déploiement ne supprime pas (rsync sans
   `--delete`) → le signaler avant de merger. Issues réglées entièrement par la PR (spec, commits, branche) absentes de
   `gh pr view --json closingIssuesReferences` → ajouter leur `Closes #n` à la description avant de merger, relue contre le diff comme à l'étape 4 de `push.md` ; après le merge,
   vérifier que chacune est `CLOSED` (`gh issue view <n> --json state`), sinon la commenter, le commentaire citant la
   PR et le SHA de merge, passé par l'agent `humanizer-writer` (`gh issue comment <n> --body-file <fichier>`), puis
   `gh issue close <n>` (jamais `--comment`, qui écrit le texte dans la commande : refusé par la garde).
   CI de la PR au vert si le dépôt en a une (un workflow de `.github/workflows/` déclenché par `pull_request`,
   `pull_request_target` ou un `push` sur la branche de la PR ; un déploiement sur push main seul n'en est pas une) :
   revérifier toutes les 10 s `gh pr view <n°> --json headRefOid,statusCheckRollup` jusqu'à ce que `headRefOid` soit
   égal à `git -C <arbre> rev-parse HEAD` (`<arbre>` : l'arbre de la PR) et qu'au moins un check apparaisse, puis
   lancer
   `gh pr checks <n°> --watch` en arrière-plan (`run_in_background` : une CI peut dépasser les
   10 min d'un appel Bash ; juste après un push, il répond « no checks reported » ou suit le run annulé de l'ancien
   SHA). Toujours aucun check, ou un autre `headRefOid`, après ~2 min : ne pas
   merger, rapporter (filtre `on:` du workflow ? push pas arrivé ?).
   Attendre la notification de fin du suivi : code 0 → merger, sinon rapporter sans merger. Puis
   `gh pr merge <n°> --rebase --match-head-commit <SHA>`, jamais `--merge` (`<SHA>` : le `headRefOid` complet dont la
   CI vient de finir ; dépôt sans CI : `git -C <arbre> rev-parse HEAD`). Refus « Head branch was modified » : un commit
   est arrivé entre-temps, reprendre l'attente de la CI sur le nouveau SHA après l'avoir lu.
   Refusé par la garde humanizer : message du commit passé par l'agent `humanizer-writer` et inchangé depuis →
   relancer avec le marqueur `# humanizer: déjà relu` ; sinon repasser le message d'abord (« Squash sauté », étape 3)
   ; s'il change, attendre la CI du nouveau SHA avant de relancer.
   Jamais `sans objet` : ce message arrive sur la base.
   Refus « not mergeable », « Head branch is out of date » juste après un push forcé, ou erreur 5xx :
   la mergeabilité est encore `UNKNOWN`, relancer seul jusqu'à 3 fois à 10 s d'écart avant de rapporter l'échec.
   Refus « Base branch was modified » (main a bougé pendant le merge) : même relance. Dépôt
   avec un `Jenkinsfile` à la racine, ou si un push sur main déploie : lire `merge-deploiement.md` (ligne « Lu »)
   avant de merger : sections « Jenkinsfile » et « Déploiement ».
5. **Nettoyage** — de la branche de la PR et de celles des PR qu'elle a intégrées puis fermées (citées dans la
   description ou les commits) : section « Nettoyage des branches » ci-dessous, sans redemander, main contenant leur
   contenu.
6. **Mémoire** — n'y écrire qu'un piège (comportement inattendu et son contournement) ou une décision de
   l'utilisateur (choix à ne pas reproposer, avec sa raison) apparus dans la PR ; jamais n° de PR, SHA, date ou état
   du déploiement, que git et GitHub gardent. Rien de nouveau → rien. Ce qui reste à faire va dans le reste à faire
   versionné s'il existe ; sinon un problème retenu par « Report » de `tri.md`, ou un point que l'utilisateur demande
   de reporter, devient une issue, proposée puis créée après accord comme à l'étape **Issues** de `push.md`, sans
   l'offre de correctif, la PR étant mergée (label `hors-perimetre`, ou `bug` pour un bug). Jamais dans la mémoire.
7. Leçons du squash, du merge et du nettoyage dans `lecons.md` : la PR suivante les lira. Rapport : une
   ligne par étape faite (SHA, lien de PR, état du déploiement) et ce qui n'a pas été fait, avec la raison.
   PR du dessus listée en tête de `merge.md`, repointée ou signalée au nettoyage (PR intégrée comprise) : lire
   « Rapport d'une pile » de `merge-pile.md` (ligne « Lu ») : une ligne par PR, et `/pr <n°> rebase` proposé.

## Nettoyage des branches

Après un merge, ou une PR fermée sans merge. Branche d'une PR fermée sans merge dont le contenu n'est pas dans main
(ni intégré dans une autre PR) : demander avant de la supprimer, ses commits seraient perdus. Aucune PR du dessus
n'est repointée, même après accord de suppression : la question cite les PR ouvertes qui la visent, jamais repointées
(ses commits entreraient dans leur base).
Elle dit aussi qu'une fois la suppression acceptée, GitHub les ferme ; le rapport les cite fermées.
Branche gardée pour une nouvelle PR : retirer la marque « livrée » de la story dans son plan.

1. **Worktrees** — chaque worktree où la branche est extraite (`git worktree list --porcelain`), `pr-<n°>` compris.
   Dépôt principal : `git switch main && git pull --ff-only`. Autre worktree propre : `git worktree remove <chemin>`
   (session dedans : `ExitWorktree` avec `action: "keep"` d'abord. S'il répond « No-op », la session a été lancée
   dans ce worktree : ne pas le retirer ni supprimer la branche locale, faire quand même la vérification de
   l'étape 2, et donner la commande à lancer depuis le dépôt principal une fois la session fermée :
   `git worktree remove <chemin> && git branch -D <branche>`, sans `git branch -D` si la vérification montre un
   écart). Pas propre → le laisser et le dire. Puis `git worktree prune`.
2. **Branche locale** — `git branch -D` une fois vérifié que main contient son contenu (`git diff --quiet origin/main
   <branche> -- $(git diff --name-only origin/main...<branche>)`) : un merge en rebase change les SHA, `-d` refuse.
   Écart → le montrer et demander.
3. **Branche distante** — chaque PR encore ouverte sur la branche, relue ici (jamais la liste
   prise en tête de `merge.md`) :
   - branche de la PR mergée, dans un dépôt qui la supprime au merge : attendre qu'elle ait disparu
     (`git ls-remote --exit-code origin <branche>` en échec, revérifié toutes les 10 s pendant 1 min au plus), puis
     relire `gh pr list --base <branche> --state open` : une PR encore listée est
     signalée avec `gh pr edit <n°> --base <base>` prête.
     (`<base>` : `baseRefName` de la PR mergée)
     Toujours là après 1 min : PR du dessus signalées avec leur commande, branche laissée.
   - autre branche (PR intégrée, ou fermée sans merge au contenu déjà dans main), ou dépôt qui ne la
     supprime pas, hors PR fermée sans merge au contenu absent de main (voir plus haut) : dans un dépôt qui
     supprime au merge, le « sauf si » ci-dessous garde cette autre branche, aucune PR repointée.
     Sinon, chaque PR du dessus,
     quel que soit son auteur, est d'abord repointée sur la base de la PR dont la branche est supprimée
     (`baseRefName`, main pour la PR du bas) : `gh pr edit <n°> --base <base>`.
     Base elle-même dans le lot supprimé : remonter sa chaîne `baseRefName` jusqu'à une branche gardée, main au bout.
     Repointage refusé : branche gardée, PR signalée avec la commande.

   Puis, sauf si le dépôt la supprime au merge (`gh api repos/<owner/repo> --jq
   .delete_branch_on_merge`) : `git push origin --delete <branche>…`, toutes les branches en un appel, dans un appel
   seul (ni squash, ni autre push, ni switch). Refusé (permissions ou hook) → donner la commande prête à lancer
   avec `!`.
