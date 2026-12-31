# `recette`

Exécuter la recette sur l'environnement de recette indiqué dans la description de la PR ou, par défaut, en local sur
l'application lancée depuis l'arbre de la PR, puis corriger. Les retours de l'utilisateur viennent avec l'invocation
ou dans le message qui suit (liste numérotée écran + élément + observé + attendu + périmètre).

1. **Scénarios** — les retours de l'utilisateur, plus la recette prévue par la PR (description, plan commité sur la
   branche). Aucun des deux → déduire les scénarios de la description et du diff, les lister et attendre l'accord.
   Chaque attendu vient de la spec ou de la description ; les éléments qu'il cite (boutons, confirmations,
   libellés) se lisent dans le code de l'écran concerné, jamais de mémoire. Chaque attendu nomme l'écran où il s'observe
   (page, onglet, étape) : sinon l'agent le cherche ailleurs et rapporte un faux écart.
   Spec, constat ou description qui renvoie à une maquette ou une planche : un scénario par
   état qu'elle montre (repos, survol, focus, désactivé), attendu lu
   sur la planche (couleur d'icône, bordures), chemin de la planche dans le brief.
   Pour chaque scénario, nommer les données qui le rendent jouable (objet, mode, volume, état : ni
   terminé ni verrouillé si le scénario le modifie) et les vérifier en base avant de lancer l'agent ; données
   absentes ou dans un autre état → les créer ou marquer le scénario « non joué, données absentes », jamais conforme.
   Rendu dont l'échelle ou la mise en page dépend d'un volume (lignes, pages, taille d'un tableau) : jouer aussi le
   plus petit cas, pas seulement le plus gros.
   Scénario qui dépend d'un rôle : donner dans le brief le compte qui le porte. Aucun compte →
   « non joué, rôle absent » ; créer un compte ou accorder un droit demande l'accord de l'utilisateur.
   Skill ou agent modifié : un cas assez grand pour que l'agent ne lise pas tout, et où la règle de `main` et la
   nouvelle donnent deux résultats différents, rejoué aussi avec la version de `main` ; même résultat → l'effet n'est
   pas démontré, l'écrire dans `recette.md`. Fichiers lus par `~/.claude/` : les exporter de chaque référence dans le
   scratchpad et y réécrire ces chemins, sinon les deux versions lisent les fichiers installés.
2. **Environnement** — chercher dans la description de la PR un environnement de recette : lien d'un environnement
   déployé pour la PR, par exemple le bloc ajouté par le déploiement d'une PR titrée `[DEPLOY_PR][<env-id>]`
   (convention de renoshield : `:heavy_check_mark: … http://…-<env-id>…`). Lien présent, déploiement réussi →
   recetter sur ce lien, sans lancement local. Aucun environnement dans la description → recette en local, par
   défaut, sans demander. Environnement indiqué mais en échec ou injoignable → le dire, puis recette en local. En
   local : démarrer l'application dans l'arbre de la PR (commande du CLAUDE.md du projet, dépendances installées si
   le worktree est neuf), en arrière-plan (`run_in_background` ; noter l'identifiant de la tâche et le port).
   Port déjà pris ou service injoignable : le diagnostiquer, ne pas recetter une autre instance.
3. **Exécution** — dans l'agent `recette-runner` (modèle `haiku` passé explicitement), pour que snapshots et captures
   restent hors de la session. Un seul agent pour tous les scénarios, pas un par scénario en parallèle : ils partagent
   le navigateur et l'application. Brief : URL de l'environnement, scénarios numérotés avec leur attendu et son écran,
   leurs données vérifiées à l'étape 1,
   chemin de la planche s'il y en a une, consigne ci-dessous. Chaque scénario étape par étape, avec observé et attendu.
   Interface web : un scénario = un seul appel `browser_run_code_unsafe` de Playwright qui enchaîne ses étapes et
   renvoie l'observé de chacune ; snapshot et capture seulement sur un écart, sauf scénario confronté à une maquette :
   capture de chaque état, comparée à la planche. Un scénario qui a un écran se joue par clics et saisies, jamais par
   un appel d'API (`page.request`, `fetch`) ; écran introuvable → « non conforme ».
   Largeur mobile, recette jouée sans l'agent comprise : « Largeur mobile » de `~/.claude/agents/recette-runner.md`.
   Navigateur MCP tenu par une autre session, recette jouée sans l'agent comprise : « Navigateur occupé » de
   `~/.claude/agents/recette-runner.md`. Application à connexion : donner un compte dans le brief.
   L'agent ne corrige rien et rend un tableau scénario → conforme / non
   conforme, avec pour chaque écart l'observé, l'attendu et le chemin de la capture. Les rejeux de l'étape 4 passent par
   le même agent (`SendMessage`).
4. **Correctifs** — avant de tenir un écart de l'agent pour un défaut, relire soi-même ce qu'il dit vide ou absent
   (élément dans la page, ligne en base), avec le compte et les données du scénario. Écart qui ne tient pas → faire
   rejouer le scénario dans ces conditions, sans rien corriger.
   Les retours de l'utilisateur valent demande de correction ; les écarts trouvés par un scénario déduit se trient comme
   dans `~/.claude/skills/feature/tri.md` (« Tri des retours ») : « à corriger » corrigés d'office, « à trancher »
   rapportés. Observation faite en passant qui contredit la spec : un écart, trié de même.
   Appliquer la règle générale plutôt que le cas, sur tout le périmètre indiqué. Fichier de rendu dans un
   projet qui a `PRODUCT.md`, `DESIGN.md` ou `.impeccable/` → skill `impeccable`, comme dans `feature` (« Interface »).
   Intention ambiguë ou changement de comportement non prévu par la spec → « à trancher ». Puis contrôle des copies
   d'une règle changée (étape 1 de `push.md`), vérification du projet et nouvelle exécution des scénarios touchés,
   en local : rouge → ne pas pousser, rapporter. Sur environnement dédié, les rejouer aussi
   après le push, une fois le SHA poussé redéployé. Dépôt avec un `Jenkinsfile` à la racine : redéployé veut dire
   `continuous-integration/jenkins/pr-head` en `SUCCESS` sur ce SHA (`gh pr view --json headRefOid,statusCheckRollup`,
   section « Jenkinsfile » de `merge-deploiement.md`), jamais « le dernier build », qui peut être l'ancien ; absent
   après ~15 min : rapporter.
5. **Push** — nouveaux commits au format de `CONTRIBUTING.md`, `push` simple, sans réécriture ni squash. PR de fork ou
   `state` ≠ `OPEN` → corriger dans l'arbre de la PR sans pousser, et le dire.
6. **Arrêt** — arrêter ce que l'étape 2 a lancé : `TaskStop` sur sa tâche, `docker compose down` pour une pile Docker ;
   à défaut, le PID qui écoute sur le port (`ss -ltnp`, vide pour un processus d'un autre compte ou `docker-proxy`).
   Jamais `pkill -f <motif>` : il tue aussi le shell dont la ligne de commande contient le motif.
   Écrire `recette.md` et `lecons.md` (dossier de suivi). PR dont la description ne dit plus vrai après la recette
   (« non essayé », comportement corrigé) → la mettre à jour (`update-desc`) si la PR est à soi, sinon le
   signaler au rapport. Rapport : environnement recetté (lien ou local), scénarios et résultat, correctifs (SHA), ce
   qui reste.
