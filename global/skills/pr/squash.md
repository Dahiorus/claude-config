# `squash`

L'invocation vaut demande de réécrire l'historique et de le pousser.

1. PR multiples d'une feature (plan à stories sur la branche) : marquer d'abord la story « livrée : PR #n » à son
   titre dans le plan et commiter, avant de noter les SHA. Puis `git fetch origin <base>` (`baseRefName` de la PR),
   noter le SHA local et le SHA distant (`git rev-parse origin/<headRefName>`) : retour par `git reset --hard <sha>`.
   Puis repartir de `origin/<base>` : `git reset --soft $(git merge-base HEAD origin/<base>)`, en rebasant d'abord
   sur `origin/<base>` si la branche est en retard (comme l'étape 2 de `rebase.md`, commits de l'ancienne base
   compris, puis les noms que la base a renommés, son étape 4 ; noter alors le SHA obtenu, référence de
   l'étape 2). Messages dans la langue et au format de `CONTRIBUTING.md` (attribution du system-reminder), passés par
   l'agent `humanizer-writer`.
   Un message que `final-review.md` note périmé (étape 3 de `comments.md`) se réécrit d'après le diff.
   - **PR de taille normale** : un seul commit qui résume la feature (spec + plan + code pour la première d'une
     feature).
   - **PR volumineuse** (plus de ~30-40 fichiers modifiés hors fichiers générés) : un commit par pan fonctionnel
     métier, chacun avec son code, ses tests et sa doc, découpage proposé par l'agent Opus (fichiers et message de
     chaque commit). Ordre de dépendance, pas de commit « correctifs de review ».
     Chaque commit doit compiler : compiler les intermédiaires (`git rebase --exec '<build>' origin/<base>`,
     sans tube dans `<build>` : `… | tail` rend le code de `tail` et un build rouge passe ;
     `<build>` compile seulement, les tests se jouent à l'étape 2). Rebase arrêté par un build rouge : un changement
     est rangé dans un commit trop tardif → `git rebase --abort`, corriger le découpage, recompiler ; ne pas pousser.
2. Arbre final identique à celui du SHA de départ (`git diff <sha>` vide ; branche rebasée à l'étape 1 : le SHA noté
   après le rebase, pas celui d'avant), puis vérification du projet sur le dernier commit. Rouge → ne pas pousser,
   rapporter.
3. Approbations existantes (première requête d'`approvals`, `SKILL.md`, sans `pr-risk`) → prévenir qu'un push forcé
   peut les invalider, puis
   `git push --force-with-lease=<headRefName>:<SHA distant noté> origin <headRefName>`, jamais `--force` seul.
4. Rapport : découpage en commits (SHA et sujet), noms renommés par la base et tests corrigés (ou « aucun »),
   résultat de la vérification.
