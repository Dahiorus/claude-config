# Glossaire du domaine

## Contexte : Profils

Responsabilité : dire quels réglages (plugins, skills, variables d'environnement, compte gh) valent pour un projet · Dans le code : plugin `mods/profile/` (`scripts/profile.sh`, lié depuis `global/profile.sh`, skill `/profile`), `global/profiles.json` · Dépend de : rien (source amont des comptes gh)

| Terme | Définition métier | Dans le code | À ne pas dire |
|---|---|---|---|
| Profil | Ensemble de réglages propre à une famille de projets (vidal, perso) : plugins, skills, variables d'environnement, compte gh | clé de `profiles.json`, `env.CLAUDE_PROFILE` | configuration, environnement |
| Propriétaire du dépôt | Compte ou organisation GitHub qui possède le dépôt `origin` du projet | `origin_owner`, `owners` | organisation (seule), auteur |
| Profil détecté | Profil que désigne le propriétaire du dépôt | `profile.sh detect` | profil courant |
| Secret de profil | Valeur d'une variable d'environnement gardée hors du dépôt public, lue dans un fichier local à l'application du profil | `secretEnv` | jeton commité |
| Profil appliqué | Profil écrit dans les réglages locaux du projet, au démarrage ou à la main | `profile.sh current`, `CLAUDE_PROFILE` | profil actif |
| Compte du profil | Compte gh avec lequel on agit sur un projet, déduit du profil détecté | `profile.sh account`, `.account` | compte actif, compte courant |
| Compte actif | Compte gh par défaut de la machine, celui de `gh auth switch` | `gh auth status` (Active account) | compte du projet |
| Jeton ponctuel | Jeton d'un compte donné, passé à une seule commande ou un seul processus sans changer le compte actif | `GH_TOKEN=$(gh auth token -u <compte>)` | switch de compte |
| Jeton de session | Jeton du compte du profil, exporté pour toutes les commandes Bash de la session, sous-agents compris, et recalculé à chaque `cd` qui change le dossier de la session (valable pour les appels suivants, pas pour la suite de l'appel qui fait le `cd`) | `GH_TOKEN` dans `CLAUDE_ENV_FILE`, marqueur `# claude-config-profile` | jeton ponctuel, compte actif |
| Jeton de session refusé | Projet à profil (compte du profil non vide) dont le `GH_TOKEN` manque (hook pas encore installé ou pas relancé, compte non connecté) ou appartient à un autre compte (`GH_TOKEN` du shell, `cd` annulé par Claude Code). gh agirait avec un autre compte : les skills s'arrêtent et renvoient à `/profile` | `profile.sh require-token` | compte non connecté (une des causes) |
| Compte non connecté | Compte du profil dont `gh auth token -u` répond « no oauth token found » : message au démarrage ou au `cd`, aucun jeton exporté ; un autre échec de gh (trousseau) est rapporté tel quel | `session-start`, `cwd-changed` | compte sans jeton |
| Projet sans profil | Projet dont le propriétaire n'est dans aucun profil, ou sans `origin` GitHub | `account` vide | projet inconnu |

Invariants : le compte du profil suit le propriétaire du dépôt, jamais le profil appliqué ; le compte actif n'est jamais changé ; un projet sans profil garde la configuration globale ; dans un projet à profil, un skill n'agit jamais sur GitHub avec le compte actif : jeton de session refusé, il s'arrête.

## Contexte : Statusline

Responsabilité : afficher l'état du projet (branche, PR, revue, CI, consommation) sans jamais bloquer · Dans le code : `global/statusline-command.sh`, appels `gh` dans `global/statusline-gh.sh` · Dépend de : Profils (en aval, via `profile.sh account`), GitHub (via `gh`)

| Terme | Définition métier | Dans le code | À ne pas dire |
|---|---|---|---|
| Compte de la statusline | Compte gh dont la statusline prend le jeton pour lire les PR du dépôt | `gh_user`, cache `ghuser-<dépôt>` | compte actif |
| Compte qui voit le dépôt | Repli quand le compte du profil manque (projet sans profil, compte invalide ou non connecté dans gh) : premier compte connecté de gh qui peut lire le dépôt. Sa recherche s'appelle la *sonde* | `probe_gh_user` (boucle sur `gh auth status` + `gh api repos/<dépôt>`), cache `ghuser-<dépôt>` | compte du profil |

Invariants : la statusline ne lit pas `profiles.json` elle-même, elle demande le compte à Profils ; elle ne change pas le compte actif (jeton ponctuel pour son seul processus).

## Contexte : Relecture de PR

Responsabilité : relire une PR (la sienne ou celle d'un autre) et publier une seule review :
ses remarques, ou, quand rien n'est nouveau sur une PR où sa relecture est demandée, une approbation ou le rappel des
réserves ; jamais un refus ; puis répondre aux fils qui attendent soi
· Dans le code : `global/skills/pr/review.md` · Dépend de : Criticité (`pr-risk`, en parallèle, publie son propre
commentaire), grille qualité `~/.claude/grille-qualite.md` (en aval, lue par l'agent faute de grille du projet)

| Terme | Définition métier | Dans le code | À ne pas dire |
|---|---|---|---|
| Relecture | Lecture critique du diff d'une PR contre sa base, du code touché et de son contexte (description, spec, issue) | `/pr review` | revue de code (ambigu avec la review finale de `/feature`) |
| Agent de relecture | Le relecteur qui lit le diff et la grille hors de la session ; `code-review`, la critique de design et Copilot relisent à côté, la session fusionne | agent `pr-reviewer`, `opus` | reviewer Opus (c'est celui de `/feature`) |
| Grille | Règles contre lesquelles une remarque se justifie : celle du projet (dont un `AGENTS.md` qui en tient une complète), sinon la grille qualité amendée par les conventions de l'`AGENTS.md` du projet | `WORKFLOW.md`, `AGENTS.md`, `CONTRIBUTING.md`, `global/grille-qualite.md` | checklist, bonnes pratiques |
| Grille qualité | Grille par défaut, commune à tous les projets, que plan, implémentation et reviews appliquent faute de grille du projet : principes SOLID, KISS, DRY, object calisthenics (neuf points numérotés, adaptés au script shell), état gardé sur une clé, commentaires après un changement, règles du texte (skills, spec, docs), liste « Ne pas signaler » et forme de la sortie | `global/grille-qualite.md` (`~/.claude/grille-qualite.md`) | bonnes pratiques, checklist |
| Remarque | Écart vérifié dans le code, avec sa nature et sa gravité, publié comme commentaire de ligne, comme commentaire de fichier (ligne hors du diff d'un fichier modifié) ou dans la synthèse (fichier hors du diff ; « À vérifier » si son déclencheur n'est pas établi) | `{path, line, side, inDiff, confirme, nature, gravite, texte}`, `startLine` et `suggestion` en option | finding, suggestion (c'est la Correction proposée) |
| Correction proposée | Code de remplacement joint à une remarque, que l'auteur de la PR applique d'un clic ou ignore ; la relecture ne l'applique jamais. Publiée seulement si ses bords égalent ceux de sa plage (`suggestions.sh`), sinon retirée et la remarque part sans elle | champ `suggestion`, bloc ` ```suggestion ` de GitHub | correctif, patch |
| Plage | Lignes du fichier à la tête de la PR (côté `RIGHT`, de `startLine` à `line`, `startLine` < `line`, dans un même hunk) que la correction proposée remplace en entier : appliquée, toute ligne de la plage absente de la correction est supprimée. Ses deux bords sont des lignes inchangées, recopiées en tête et en fin de la correction | `startLine`/`line`, `start_line`/`line` de `gh api …/reviews` | sélection, intervalle |
| Nature | Ce que la remarque touche : bug, sécurité, performance, test, lisibilité, doc, conformité, question | `nature`, gitmoji | catégorie, aspect |
| Conformité | Écart entre le diff et la demande (description, ticket Jira, spec, issue) : demandé mais absent, fait sans être demandé, fait autrement | nature `conformité`, 👔 | — |
| Gravité | Poids de la remarque pour le merge : bloquant, non-bloquant, question | `gravite` | sévérité, criticité |
| Review publiée | L'unique review d'une relecture : `COMMENT` avec la synthèse et toutes les remarques, `COMMENT` qui rappelle les réserves quand rien n'est nouveau, ou `APPROVE` quand rien n'est nouveau ni réservé | `gh api …/reviews`, `event: "COMMENT"` ou `"APPROVE"` | — |
| Erreur avalée | Échec masqué (catch vide ou trop large, erreur journalisée puis ignorée, repli silencieux) sur une opération dont l'échec compte | nature `bug` | silent failure |
| Test absent | Code de production modifié qui porte une règle (branche, boucle, calcul, parseur) sans test qui l'exerce, ni dans la PR ni dans les tests existants | nature `test` | couverture manquante |
| Correctif de bug | PR qui corrige un défaut : branche `fix/…`, commit `fix` ou 🐛, ou issue de bug liée | `fix/…`, 🐛 | hotfix |
| Projet sans suite de tests | Projet sans fichier de test (dossier de tests, `*.test.*`, `*.spec.*`) ni commande de test (CLAUDE.md, AGENTS.md, README, `package.json`, Makefile) | — | projet non testé |
| Criticité | Danger de la PR et nombre de relectures humaines qu'elle demande, dans un commentaire à part | skill `pr-risk` | gravité |
| Agent spécialisé | Relecteur limité à un angle (tests, erreurs avalées, commentaires, types), fourni par le plugin `pr-review-toolkit`. Non utilisé : ses deux angles utiles sont des règles de l'agent de relecture | `pr-test-analyzer`, `silent-failure-hunter`, `comment-analyzer`, `type-design-analyzer` | sous-reviewer |
| Soi | Le compte du profil du projet, celui avec lequel `/pr` publie | `profile.sh account`, jeton de session | moi, compte actif |
| Remarque déjà faite | Remarque qu'un relecteur (soi compris) a déjà publiée sur le même point, en fil, dans le `body` d'une review ou en commentaire de la conversation (hors `pr-risk` et bots), résolue ou non ; exceptions dans les invariants (bloquante résolue sans correction, code qui a régressé) | fils, `body` des reviews et commentaires de la conversation de la PR | doublon |
| Dernière relecture | La plus récente review de soi au `body` non vide et d'état autre que `PENDING` (les réponses aux fils créent des reviews vides, un brouillon est `PENDING`), et le commit qu'elle a relu | `reviews[].commit_id` | dernière review |
| Point ouvert | Point d'un relecteur (soi compris, hors `pr-risk`, bots et Copilot) dans un fil non résolu ou hors fil, que la relecture dit corrigé, levé, toujours là ou non vérifiable ici | étape 0 de `review.md` | fil en attente |
| Réserve | Point ouvert, toujours là ou non vérifiable ici, qui serait bloquant s'il est vrai : il retient l'approbation, quel que soit son auteur ou son préfixe | étape 3b de `review.md` | bloquante ouverte |
| Demande de relecture | PR ouverte dont la relecture est demandée à soi ou à une de ses équipes | `review-requested:@me` sous jeton de session | PR à valider |

Invariants : une relecture publie au plus une review, jamais `REQUEST_CHANGES` ; `APPROVE` seulement sans remarque
nouvelle, sur une PR d'un autre où soi est relecteur demandé, sans réserve ; relecture demandée sur la PR d'un autre :
une review part toujours ; une réponse à un fil part après la review, jamais sur sa propre PR ; une remarque de
goût sans règle de la grille derrière n'est pas publiée ; chaque remarque est vérifiée dans le code ; la criticité ne
se répète pas dans la review ; la session ne reçoit que les remarques, jamais le diff ; une remarque déjà faite n'est
pas republiée, sauf une remarque dont le code a régressé et une bloquante dont le fil a été résolu sans correction
ni réponse qui la lève (fil le plus récent sur ce point), qui repart en citant le fil,
même hors du périmètre incrémental ;
le périmètre incrémental (depuis la dernière relecture) est `git diff <commit_id>...HEAD` sans push forcé, squash,
rebase ni merge de la base depuis ; après un push forcé, squash ou rebase, `git fetch origin <base> <commit_id>`
puis, sans merge de la base
(`git rev-list --merges --first-parent origin/<base>..HEAD` vide), `git diff <commit_id> HEAD` si la base est la même,
ou `git range-diff` si elle a avancé et que l'ancienne série et la nouvelle ont le même nombre de commits ;
sinon (merge de la base, échec du fetch, du diff ou du range-diff, commit non apparié par le
range-diff, nombre de commits différent, aucune relecture) diff complet contre la base : le code des PR déjà
mergées n'est pas relu ; les `fichier:ligne` des remarques viennent toujours du diff contre la base.

## Contexte : Retours de PR

Responsabilité : traiter ce que les relecteurs ont écrit sur une PR (corriger, écarter, faire trancher) et leur
répondre · Dans le code : `global/skills/pr/comments.md` · Dépend de : Relecture de PR (en amont : ses remarques sur
un fichier hors du diff et ses points « À vérifier » arrivent dans le `body` de sa review, avec `fichier:ligne`), tri
(§ « Tri des retours » de `~/.claude/skills/feature/tri.md`), Profils (soi = compte du profil)
· Dépend aussi de : SonarQube Cloud (issues Sonar, par le MCP `sonarqube`)

| Terme | Définition métier | Dans le code | À ne pas dire |
|---|---|---|---|
| Fil | Discussion attachée à une ligne du diff, ou à un fichier du diff entier, que seul le relecteur résout | `reviewThreads`, `isResolved`, `subjectType` (`LINE`, `FILE`) | commentaire (seul) |
| Fil en attente de soi | Fil non résolu, pas ouvert par un bot, dont le dernier commentaire n'est pas de soi, ou, sur sa propre PR, fil de soi seul, sans aucune réponse | `comments(first: 1)`, `comments(last: 1)`, `totalCount` | fil non résolu (plus large) |
| Retour hors fil | Remarque écrite ailleurs que dans un fil : commentaire de la conversation de la PR ou `body` d'une review, dont les remarques de `/pr review` sur un fichier hors du diff ; un commentaire de conversation de soi est une réponse, pas un retour | `issues/<n°>/comments`, `reviews[].body` | commentaire général |
| Retour | Fil en attente de soi, retour hors fil ou issue Sonar ouverte, à trier | — | feedback |
| Analyse Sonar | Passage de SonarQube Cloud sur un commit de la PR, visible par son check run, qui donne la clé du projet et le n° de PR ; son résumé en commentaire de conversation, auteur `Bot`, n'est pas un retour | check run `SonarCloud Code Analysis` (app `sonarqubecloud`), `details_url` `?id=<clé>&pullRequest=<n°>` | commentaire Sonar |
| Issue Sonar | Problème qu'une analyse SonarQube Cloud signale dans le nouveau code d'une PR (règle, fichier, ligne, sévérité, message), ouvert tant que son statut est `OPEN` ou `CONFIRMED` | `search_sonar_issues_in_projects`, `key`, `rule`, `component`, `textRange` | commentaire Sonar, code smell (un seul de ses types) |

Invariants : un fil n'est jamais résolu par soi ; un retour hors fil se rattache à `fichier:ligne` quand son texte le permet, sinon il vaut pour toute la PR ; le commentaire de criticité (`<!-- pr-risk -->`) et ceux des bots ne sont pas des retours ; sur sa propre PR, `review comments` reprend la paire tant que la review du tour publie une remarque bloquante nouvelle et que `comments` pousse un correctif, au plus 3 tours, le premier compris (étape 6 de `comments.md`).
Une issue Sonar ne vit pas sur GitHub : elle se ferme par l'analyse d'un commit qui la corrige, ou par son statut Sonar
(`accept`, `falsepositive`), jamais par une réponse sur la PR. Elle n'est un retour que sur sa propre PR : sur celle
d'un autre, son auteur la traite.

## Contexte : Livraison

Responsabilité : merger une PR et garder ce qui servira aux sessions suivantes · Dans le code : `global/skills/pr/merge.md` · Dépend de : Profils (compte du profil pour pousser)
Pousse aussi la branche et enchaîne la suite d'une PR sans relecture humaine : `global/skills/pr/push.md`.

| Terme | Définition métier | Dans le code | À ne pas dire |
|---|---|---|---|
| Mémoire du projet | Notes que les sessions futures relisent, hors dépôt : pièges et décisions seulement | `~/.claude/projects/<projet>/memory/` | historique, journal |
| Piège | Comportement inattendu d'un outil ou du dépôt, avec le contournement | ligne « Pièges » de la mémoire | leçon (celle-ci va dans `lecons.md`) |
| Décision | Choix de l'utilisateur à ne pas reproposer, avec sa raison | ligne « Décisions » de la mémoire | préférence |
| Niveau de criticité | Faible, Moyen ou Élevé : la « Criticité » (contexte Relecture) jugée sur un commit de la PR, qui fixe 0, 1 ou 2 relectures humaines | `<!-- pr-risk -->`, titre « Risque de la PR : <NIVEAU> · <n> relecture(s) humaine(s) » | gravité, pertinence |
| PR sans relecture humaine | PR dont le niveau de criticité est Faible (0 relecture humaine) sur le commit en tête de la PR | — | PR sans risque, PR auto-mergeable |
| Suite sans relecture humaine | Étapes que `/pr push` enchaîne seul sur une PR sans relecture humaine : CI, `review comments` (`comments` seul si Opus a déjà relu la branche), recette sur l'environnement déployé | `push.md` (étape après `pr-risk`), étapes dans `push-suite.md` | auto-merge, pilote automatique |
| Prête à merger | Fin de la suite : rien n'attend l'utilisateur hors `/pr N merge` | rapport de `push.md` | mergée, validée |
| PR du dessus | PR ouverte dont la base est la branche de la PR qu'on merge | `gh pr list --base <headRefName> --state open` | PR fille, PR dépendante, PR suivante (déjà prise : la prochaine PR dans le temps) |
| PR empilée | PR dont la base n'est pas main, ou qui a une PR du dessus | en tête de `merge.md`, règles dans `merge-pile.md` | — |
| Pile GitHub | PR empilées qu'une personne a mises dans une pile GitHub (événement `added_to_stack`) : GitHub refuse de les merger hors `merge-async` (« part of a stack ») et repointe lui-même la PR du dessus | `.stack` non nul (`gh api repos/<owner/repo>/pulls/<n°>`), `merge-async` | chaîne de PR |
| PR posée sur une branche | PR du dessus que GitHub ne compte dans aucune pile (`.stack` nul) : GitHub la repointe quand il supprime lui-même la branche au merge (`delete_branch_on_merge`) ; après un `git push origin --delete`, non vérifié | — | PR empilée (le terme couvre aussi la pile GitHub) |
| Repointer | Changer la base d'une PR ouverte, sans toucher à ses commits | `gh pr edit <n°> --base <branche>`, `baseRefName` | rebaser (réécrit les commits : `rebase.md`) |

Invariants : la mémoire ne recopie pas ce que git ou GitHub savent déjà (n° de PR, SHA, date de merge, commits) ;
ce qui reste à faire va dans le reste à faire versionné s'il existe ; sinon un problème retenu par « Report » de
`tri.md`, ou un point que l'utilisateur demande de reporter, devient une issue GitHub, proposée puis créée après
accord, jamais la mémoire ; des PR empilées se mergent de bas en haut, et
le nettoyage d'une PR de pile GitHub attend que sa PR du dessus soit repointée ; une PR ouverte ne perd jamais sa
base sans être repointée ou signalée.

## Contexte : Leçons

Responsabilité : noter les frictions et les découvertes d'une branche et en tirer, au merge, ce qui évite que les
frictions reviennent et ce qui épargne aux sessions suivantes de refaire les découvertes ·
Dans le code : `lecons.md` du dossier de suivi (skill `pr`, « Dossier de suivi »), étape 2 de
`global/skills/pr/merge.md`, agent `global/agents/lessons-extractor.md` · Dépend de : `feature` (étape 7), `bugfix`
(étape 8) et les actions de `pr`, en amont, qui écrivent les leçons ; cibles en aval : `CLAUDE.md` ou `AGENTS.md` du
projet, grille qualité (`global/grille-qualite.md`), skills et agents globaux, `tests/` et hooks

| Terme | Définition métier | Dans le code | À ne pas dire |
|---|---|---|---|
| Friction | Moment où le travail a buté : correction de l'utilisateur, commande refusée, piège, consigne oubliée | — | erreur, incident |
| Découverte | Savoir acquis en route qui aurait fait gagner du temps s'il avait été écrit avant : commande, manière de tester qui a marché, convention du code suivie, particularité de l'environnement | — | astuce, tip, apprentissage |
| Leçon | Ligne datée de `lecons.md` qui décrit une friction ou une découverte de la branche | ligne `- <date> (<action>) [<étiquette>] : …` de `lecons.md` | piège (celui-ci va dans la mémoire), règle |
| Étiquette | Sort que mérite une leçon : `méca` (un programme peut vérifier la friction ; une découverte n'est jamais `méca`), `jugement` (seule une phrase lue par la session peut l'éviter ou la transmettre), `ponctuel` (cas unique sans chance de revenir) | `[méca]`, `[jugement]`, `[ponctuel]` dans la ligne de `lecons.md` | catégorie, type |
| Règle | Phrase écrite qu'une session doit lire et suivre | ligne de `CLAUDE.md`, `AGENTS.md`, d'un skill ou d'un agent | leçon, consigne (seule) |
| Règle ciblée | Règle que Claude Code charge seulement quand la session touche un fichier visé par ses motifs | `.claude/rules/*.md`, frontmatter `paths:` | règle conditionnelle, règle par chemin |
| Garde mécanique | Contrôle exécuté sans lecture : test, hook ou script, permission `deny`, ou changement qui supprime le piège | `tests/test_*.sh`, `global/*-hook.sh`, `githooks/*`, `permissions.deny` des réglages | règle |
| Proposition | Règle, garde mécanique, déplacement, retrait, ou issue ou point du reste à faire pour une garde trop grosse, que `lessons-extractor` soumet, appliquée après accord seulement | tableau de la réponse de `lessons-extractor` | leçon |
| Pertinence d'une leçon | Oui quand la cible, lue à l'étape où l'action a lieu, ne dit pas encore la règle ; sinon non, sans diff. Toujours prouvée par une ligne de la cible | colonne « Pertinence » de la réponse de `lessons-extractor` | utilité |
| Couverte par la PR | Proposition pour une leçon dont la PR a elle-même ajouté la règle : fichier et fragment, sans diff | tableau de la réponse de `lessons-extractor` | récidive |
| Récidive | Friction revenue, ou découverte refaite, alors qu'une règle écrite la couvrait déjà | — | rappel, doublon |
| Règle citée | Règle nommée dans la leçon d'une récidive, pour la retrouver et compter ses échecs | `(récidive : <fichier> « <fragment> »)` en fin de ligne de `lecons.md` | référence |
| Budget de lignes | Nombre maximal de lignes du `CLAUDE.md` de `claude-config`, de ses règles ciblées et de `global/CLAUDE.md`, vérifié par un test | `line_budget_overruns`, `tests/test_rules.sh` | limite de taille |
| Règle globale | Règle lue par les sessions de tous les projets : `CLAUDE.md` global et `RTK.md` qu'il importe, grille qualité (`global/grille-qualite.md`), skills et agents globaux | `global/` de `claude-config`, relié à `~/.claude/` | règle partagée, règle commune |
| Recette à blanc | Lecture d'un skill modifié par un agent neuf, qui dit ce qu'il ferait dans chaque situation de la spec (du constat pour `bugfix`), sans rien pousser | — | recette (seule), test |
| Recette réelle | Exécution d'un skill ou d'un agent, neuf ou modifié, sur un cas réel ; un agent modifié se recette dans une session lancée après son commit (`claude -p`), la session qui l'a modifié peut encore voir son ancienne définition et ne fait pas foi | `claude -p "/<skill>"`, étape 6 de `feature`, 7 de `bugfix` | recette dans la session, test manuel |
| Dossier de suivi | Ce qui reste d'une branche une fois la conversation effacée, dans le dépôt principal, non versionné | `<racine>/.superpowers/sdd/<sujet>/` | dossier SDD, dossier de travail |

Invariants : une leçon `ponctuel` ne produit ni règle ni garde ; une friction qu'un programme peut vérifier devient
une garde mécanique, jamais une règle ; une récidive met en cause sa règle (la mécaniser, la déplacer ou la retirer)
au lieu de la reformuler ; aucune proposition ne s'applique sans accord ; le `CLAUDE.md` de `claude-config`, ses
règles ciblées et `global/CLAUDE.md` ne dépassent pas leur budget de lignes.
Les citations d'une règle globale se comptent sur les leçons de tous les projets, pas du seul dépôt qui merge ; une
citation d'un autre projet compte même étiquetée `ponctuel` (l'étiquette est fausse si la leçon revient).

## Contexte : Réglages

Responsabilité : écrire `~/.claude/settings.json` depuis le dépôt · Dans le code : `settings/base.json`, `bin/claude-config install|capture` · Dépend de : rien

Invariants : `install` n'écrit que `base.json` (+ `local.json`), donc tout hook voulu sur la machine y figure, ou dans un plugin activé par `base.json` (le `SessionStart` de `profile`), sonar-secrets compris (PreToolUse `Read` et UserPromptSubmit), chacun sans effet quand son script manque.

## Contexte : Garde de main

Responsabilité : refuser, avant qu'il ne parte, un appel Bash qui pousse vers main, pour faire passer par `/pr push` · Dans le code : `global/main-guard-hook.sh`, `tests/test_main_guard.sh`, `tests/test_main_guard_track.sh`, `tests/test_main_guard_ast.sh` · Dépend de : shfmt et jq (lecture de l'appel), git (branche réelle d'un dossier), Réglages (hook PreToolUse déclaré dans `base.json`)

| Terme | Définition métier | Dans le code | À ne pas dire |
|---|---|---|---|
| Arbre de la commande | Lecture de l'appel par `shfmt --to-json` (mvdan/sh) : commandes simples, listes, pipelines, blocs, substitutions, heredocs et redirections, tels que bash les verrait | `compile` | parseur |
| Commande simple | Mot de commande et ses arguments, après développement de ce qui est connu (guillemets, `$'…'`, `~`) ; un mot calculé est inconnu | `call`, `words` | segment, ligne |
| Jugement | Réponse oui ou non : la commande simple pousse vers main dans l'un des états possibles | `push_main` | vérification, contrôle |
| État possible | Dossier jugé et branche prise que le shell peut avoir à un endroit de l'appel ; après `;`, `\|\|` ou un saut de ligne, la suite est jugée dans les états où la commande précédente a réussi et dans ceux où elle a échoué | ensemble d'états de `run` | état courant |
| Suivi | Mise à jour du dossier jugé ou de la branche prise par un `cd`/`pushd`/`popd` ou un `git switch`/`checkout`, valable pour ce qui suit un `&&` | `cd_state`, `switch_state` | jugement |
| Sous-shell | Partie de l'appel dont le suivi ne sort pas : pipeline, `( )`, `&`, `$( )`, backtick ; ses commandes sont jugées, ses `cd` ne comptent pas pour la suite | `dup` … `drop2` | — |
| Dossier de départ | Dossier où l'appel est lancé, premier état possible | `cwd` | dossier courant |
| Dossier jugé | Dossier où tourne la commande ; inconnu (calculé, `cd -`, absent) il est jugé comme main | `here`, « ? » | répertoire de travail |
| Branche prise | Branche qu'un `git switch` ou `checkout` suivi a donnée à un dépôt, à la place de sa branche réelle : celle qu'il crée (`-c`, `-b`, `-C`, `-B`, `--create`, `--force-create`, `--orphan`, options courtes collées comme `-qb`), sinon une branche inconnue, jugée comme main. Un état ne retient la branche prise que d'un dépôt connu : un switch dans un dépôt inconnu (`git -C "$X"`, après `cd "$X"`) ou dans un second dépôt rend la branche inconnue dans tous les dépôts | `switch_state` | branche courante |
| Préfixe de lancement | Mot qui lance la commande suivante (`env` et ses affectations, `sudo`, `command`, `builtin`, `nice`, `nohup`, `rtk`, `time`, `timeout`, `VAR=…`), lu avec ses options ; `command cd` et `builtin cd` changent le dossier du shell, `env cd` non ; le script littéral de `bash -c`, et les mots que `rtk run`, `err`, `summary` ou `test` donnent à `sh -c`, sont jugés comme un appel en sous-shell ; `rtk proxy` lance la commande qui suit | `call_one`, `opts`, `rtk_shell` | — |
| Refus faute de lecture | Sans shfmt 3.14 ou plus, ou quand shfmt ne lit pas l'appel, refus de tout appel qui cite `git` et `push` | `compile` | mode dégradé |
| Plafond de processus | Nombre maximal de processus lancés (git, shfmt, jq : 2000) au-delà duquel l'appel est refusé, faute de pouvoir le juger dans le délai du hook | `forks` | limite de lignes |
| Plafond d'états | Nombre maximal d'états possibles en un point de l'appel (64, un par `cd …;` répété) au-delà duquel un appel qui cite `git` et `push` est refusé : leur dédoublonnage, quadratique, dépasserait le délai du hook | `uniq_set` | limite de lignes |
| Budget de temps | Durée maximale du jugement (40 s, sous le délai de 60 s du hook qui laisserait tout passer) au-delà de laquelle un appel qui cite `git` et `push` est refusé : le plafond d'états borne les états, pas le nombre de commandes | `SECONDS` remis à 0 en tête du hook, lu dans `uniq_set` (`MAIN_GUARD_BUDGET` le raccourcit, pour les tests) | délai |
| Push vers main | `git push` qui met à jour la branche main du dépôt distant, ou master, branche principale des dépôts pas encore passés à main : refspec de destination `main` (`--delete` de main, `heads/main`, globs et `:` compris), `--all`/`--branches`/`--mirror` depuis n'importe quelle branche, ou sans refspec ou `HEAD`/`@` depuis la branche main selon `push.default` et l'upstream. Seul risque que rien ne rattrape, faute de protection de branche côté GitHub | `push_main`, `default_main` | push sur main (ambigu avec un push lancé depuis main) |
| Faux refus | Refus d'un appel qui ne pousse pas vers main (`cd <worktree>; git push`, `"$X"` lu comme refspec inconnue, `checkout -- <fichier>` lu comme une branche inconnue) | — | contournement |

Invariants : un `cd` ou un switch ne compte que suivi de `&&` ; un dossier, une branche ou une refspec inconnus sont jugés comme main ; un seul état possible qui pousse vers main suffit à refuser ; shfmt absent, appel illisible, plantage du hook ou plafond dépassé = refus, jamais passage sans jugement ; un commit, le push d'un tag, d'une autre branche et `--delete` d'une autre branche restent permis depuis main ; échappent au jugement ce qui dépend de l'exécution (alias et fonctions shell, `"$X"` qui cache une option) et les formes rares listées en `shortcut:` en tête du hook (alias git, `eval`, `xargs`, `exec`, `trap`, `watch`, `export GIT_DIR`, options abrégées, `remote.*.push`…).

## Contexte : Garde humanizer

Responsabilité : refuser, avant qu'il ne parte vers GitHub, un texte publié qui n'est pas passé par
`humanizer:humanizer` (consigne « Humanizer » du `CLAUDE.md` global), sans réécrire l'appel · Dans le code :
`global/humanizer-hook.sh`, déclaré dans `settings/base.json`, `tests/test_humanizer_hook.sh` · Dépend de : Réglages
(hook PreToolUse déclaré dans `base.json`), transcript de la session (`transcript_path`), skills `pr` (`push`,
`squash`, `merge`, `comments`, `review`, `rebase`), qui portent déjà la consigne à leur étape ; agent
`humanizer-writer` (en amont : il fait le passage, le hook en voit l'appel)

| Terme | Définition métier | Dans le code | À ne pas dire |
|---|---|---|---|
| Texte publié | Prose écrite par Claude que la consigne cite : description et titre de PR, commit final, remarque ou réponse de relecture, commentaire de conversation de la PR, commentaire d'issue (`gh issue comment` ; `gh issue close --comment` est détecté mais refusé comme corps en ligne), corps d'issue (`gh issue create`, `gh issue edit` avec `--body`/`--body-file`) | `--body-file`, `--title`, `-F body=@`, `--input`, `-c`/`--comment` | message, sortie |
| Commit final | Commit qui reste sur main après le merge : celui d'un squash, ou le commit unique d'une PR mergée tel quel | push forcé de `squash.md`, `gh pr merge` de `merge.md` | commit de squash (un cas seulement) |
| Point de publication | Appel Bash qui envoie un texte publié (liste fermée, tenue à jour dans le code ; push forcé sous toutes ses formes : `--force-with-lease`, `--force`, `-f`, `+<ref>`) | `line_is_publication` | commande d'écriture (plus large) |
| Passage humanizer | Réécriture d'un texte publié par le skill `humanizer:humanizer` avant de l'envoyer, code, commandes, identifiants et citations gardés tels quels | skill `humanizer:humanizer` | relecture, correction |
| Rédacteur humanizer | Sous-agent qui fait le passage humanizer hors de la session principale, pour que le skill (environ 12k tokens) ne s'ajoute pas à son contexte ; il réécrit en place le ou les fichiers qu'on lui confie, sans rien publier | `global/agents/humanizer-writer.md` | relecteur, correcteur |
| Passage récent | Appel de l'outil `Skill` à `humanizer:humanizer` postérieur au dernier message tapé par l'utilisateur (retours d'outil, messages méta, notifications, messages d'un plugin et résumé de compaction exclus). Claude Code écrit le transcript en différé : le hook note l'heure de chaque appel du skill par la session principale ou par le rédacteur humanizer dans `$XDG_RUNTIME_DIR/claude-humanizer/<session_id>`, et ce passage noté compte aussi, même sans aucun message tapé (session lancée par une autre session) ; il y inscrit l'heure et le chemin réel de chaque fichier passé | transcript, `mark_file` | — |
| Passage sans fichier | Passage dont les `args` ne citent aucun fichier existant : il couvre un point de publication sans fichier (push forcé, merge), jamais un fichier publié | ligne de marque réduite à l'horodatage | — |
| Fichier passé | Fichier qu'un passage humanizer a réécrit en place, connu par le chemin absolu cité dans les `args` de l'appel `Skill` (mode fichier) ; un passage sans fichier (texte passé dans les `args`) n'en a pas | `args` de l'appel `Skill` | fichier relu, fichier humanisé |
| Corps en ligne | Texte publié écrit dans la commande elle-même : `--body`/`-b`, `--comment`/`-c` de `gh issue close`, champ `body=…` de `gh api` sans `@`, entrée standard (`--body-file -`, `--input -`, `body=@-`) ; le titre (`--title`) et le `--comment` de `gh pr review` n'en sont pas ; refusé même si le transcript est illisible | — | texte en ligne, corps inline |
| Fichier publié | Fichier qu'un point de publication envoie : valeur de `--body-file` ou `-F` d'une commande `gh pr\|issue`, de `--input`, ou d'un champ `<clé>=@<fichier>` de `gh api` ; `-` (entrée standard) n'en est pas un ; il doit avoir une ligne de marque postérieure au dernier message tapé | — | pièce jointe |
| Refus | Réponse `deny` du hook à un point de publication sans passage récent ni marqueur, dont un fichier publié n'a pas eu son passage, ou dont le corps est en ligne ; sa raison cite la consigne | `permissionDecision` | rappel, blocage |
| Marqueur | Commentaire présent n'importe où dans l'appel qui dispense de tout contrôle (passage récent, fichier publié, corps en ligne) : texte qui n'est pas de la prose, ou déjà relu | `# humanizer: …` | contournement |

Invariants : le hook ne réécrit jamais la commande (le mode auto refuse un appel d'écriture modifié par un hook,
règle de `bash-rewrite`) ; un appel qui n'envoie pas de texte publié (`gh pr edit --add-reviewer`, `gh pr view`,
lecture `gh api`, commit WIP d'un agent, push simple) passe sans jugement ; entrée ou transcript illisibles → l'appel
passe, sauf un corps en ligne, qui se juge sur la seule commande.

## Contexte : Conception de feature

Responsabilité : faire contrôler une spec ou un plan avant qu'ils s'ouvrent dans Plannotator, pour que l'utilisateur
n'y tranche que ce qui reste ; nommer le contrôle qui n'a rendu aucun verdict (validation fonctionnelle, contrôle de
tâche, convergence, reviews) · Dans le code : `global/skills/feature/SKILL.md` (§ « Contrôle sans verdict »),
`conception.md` (§ « Validation fonctionnelle », étapes 1 et 1b), `plan.md` (étape 2), `execution.md`, `reviews.md`,
`global/skills/bugfix/SKILL.md` (étape 8), `global/skills/ddd/SKILL.md` (§ `revue`),
`global/agents/spec-yagni-checker.md`, `global/agents/sdd-task-reviewer.md`, `global/agents/convergence-checker.md`,
`global/agents/sdd-final-reviewer.md`, `global/agents/frontend-reviewer.md`
· Dépend de :
Plannotator (en aval : « à trancher » → blocs `:::question`)

| Terme | Définition métier | Dans le code | À ne pas dire |
|---|---|---|---|
| Validation fonctionnelle | Contrôle d'une spec ou d'un plan, sans la conversation ni l'avis de l'auteur, avant leur première ouverture dans Plannotator | § « Validation fonctionnelle » de `conception.md` | relecture (c'est celle d'une PR) |
| Revue métier | Contrôle qu'une spec ou un plan répond au besoin et parle le langage du glossaire | `ddd revue` | review (c'est celle de l'étape 7) |
| Écart | Point relevé par la validation fonctionnelle (`ddd revue`, `spec-yagni-checker`), trié à corriger, à trancher ou écarté | rapport de `ddd revue`, réponse de `spec-yagni-checker` | finding, remarque (c'est celle d'une PR) |
| Contrôle YAGNI | Contrôle d'une spec contre le code du dépôt, à la recherche d'un utilitaire existant, d'une option spéculative ou d'une optimisation prématurée | `spec-yagni-checker` | relecteur YAGNI, revue YAGNI |
| Utilitaire existant | Fonction, script, règle, skill ou agent du dépôt, ou outil standard déjà utilisé, qui fait déjà ce que la spec prévoit d'écrire | — | doublon |
| Option spéculative | Option, mode, réglage ou cas que la spec ajoute sans que la demande initiale le demande | — | évolutivité |
| Optimisation prématurée | Cache, parallélisme ou détour écrit pour la vitesse sans lenteur constatée ni volume qui l'exige | — | performance |
| Review finale | Relecture du code de la branche à l'étape 7 (`ponytail-review` et `sdd-final-reviewer`, Opus), après l'implémentation | `final-review.md` | revue métier |
| Tri des retours | Vérification dans le code de chaque point d'une review, d'une recette ou d'un relecteur, puis classement à corriger, écarté ou à trancher ; commun à `feature`, `bugfix` et `pr` (`comments`, `recette`) | § « Tri des retours » de `~/.claude/skills/feature/tri.md`, agent `feedback-triager`, `final-review.md` | triage |
| Pertinence | Ce que vaut un point pour l'utilisateur du code : probabilité (courant, rare, théorique, jugée dans le contexte du projet), impact réel (données, cassé, gêne, cosmétique) et coût du correctif (trivial, petit, lourd), avec le chemin qui y mène | ligne `Pertinence :` de chaque point trié et de chaque remarque de `pr-reviewer` | gravité (poids pour le merge), criticité (danger de la PR), sévérité |
| Cas limite | Point de faible pertinence, écarté même au correctif facile ; jamais un impact données, un écart de fidélité, un commentaire ou un passage de doc que la branche a rendu faux ni une régression courante ou rare que la spec ne demande pas. Définition unique : § « Tri des retours » de `~/.claude/skills/feature/tri.md` | écarté « cas limite » | edge case |
| Surqualité | Correction d'un cas limite, ou correctif lourd hors des cases « corriger » de la grille, dont le coût (code, review, délai des features suivantes) dépasse ce qu'il évite | — | robustesse, sur-ingénierie |
| Point non retenu | « À trancher » que l'utilisateur n'a pas retenu, point hors périmètre ou reliquat, reporté au reste à faire avec sa pertinence si « Report » de `tri.md` le retient (sinon il reste dans `final-review.md`) ; jamais un écarté, sauf report demandé par l'utilisateur | « points non retenus » de `final-review.md` | reliquat (plus large) |
| Contrôle non lancé | Contrôle (validation fonctionnelle, contrôle de tâche, convergence, review finale, review de `bugfix`, contrôle d'un document de référence (`derive-checker`)) qui n'a rendu aucun verdict deux fois de suite (erreur, délai, réponse vide ou coupée, ou sans la ligne de verdict que son agent ou son skill définit) : on ne sait rien du document ou du code relu | « non lancé » dans le rapport du contrôleur | aucun défaut, aucun point, rien à signaler, conforme, convergé (ce sont des verdicts) |
| Verdict | Mot qui conclut un contrôle rendu, défini par son agent ou son skill : « rien à signaler » ou le décompte à corriger / à trancher / écartés (`ddd revue`, `spec-yagni-checker`), `OK`, `KO` ou `BLOQUÉ` (`sdd-task-reviewer`), « convergé » ou « N écarts » (`convergence-checker`), « conforme » ou le décompte C/I/M (`sdd-final-reviewer`, `frontend-reviewer`), « Ship » ou ses points (`ponytail-review`), niveau Faible, Moyen ou Élevé (`pr-risk`), « aucune dérive » ou « N dérive(s) » (`derive-checker`) | ligne `Verdict :` finale (`ddd revue`, `spec-yagni-checker`, `sdd-final-reviewer`, `frontend-reviewer`, `sdd-task-reviewer`, `convergence-checker`, `derive-checker`), `Verdict:` ou `Looks good. Ship.` (`ponytail-review`), niveau de la première ligne, réponse close par `Not read:` (`pr-risk`) | — |

Invariants : la validation fonctionnelle ne reçoit pas l'avis de l'auteur et ne modifie pas le document ; un
élément cité dans la demande initiale n'est jamais une option spéculative ; ses « à trancher » deviennent des blocs
`:::question`. Un contrôle sans verdict n'est jamais compté comme rendu sans défaut : relancé une fois, puis « non
lancé ».

## Contexte : Économie de contexte

Responsabilité : limiter ce que les retours d'outil ajoutent au contexte, session principale et sous-agents, sans
refuser ni réécrire un appel : au-delà du plafond, Claude Code remplace la sortie par un aperçu · Dans le code :
`env.BASH_MAX_OUTPUT_LENGTH` de `settings/base.json`, consignes de `global/CLAUDE.md` (« Navigation dans le code ») et
`global/RTK.md` · Dépend de : Réglages (`install` recopie l'`env`), réécriture `bash-rewrite` (hors mode auto, rtk
compacte la sortie avant le plafond)

| Terme | Définition métier | Dans le code | À ne pas dire |
|---|---|---|---|
| Croissance du contexte | Tokens ajoutés au contexte de la session principale d'un appel assistant au suivant, répartis entre les outils de l'appel précédent au prorata de la taille de leurs résultats (sous-agents et messages `<synthetic>` exclus) | `usage` des transcripts `~/.claude/projects/*/*.jsonl` | consommation (la statusline l'emploie pour le coût), tokens dépensés |
| Grosse sortie | Retour d'outil qui ajoute plus de 5k tokens au contexte | — | sortie verbeuse |
| Lecture entière | Lecture d'un fichier du début à la fin : `Read` sans plage, `cat`, `sed -n` ou `head` sur tout le fichier | — | lecture complète |
| Lecture ciblée | Lecture de la seule partie utile : `Read` avec `offset`/`limit`, `grep -n` puis plage, LSP, agent `Explore` qui ne rend que sa conclusion | — | lecture partielle |
| Plafond de sortie | Taille (12 000 caractères) au-delà de laquelle une sortie Bash devient une sortie persistée | `env.BASH_MAX_OUTPUT_LENGTH` (défaut de Claude Code : 30 000) | limite, troncature |
| Sortie persistée | Sortie Bash au-delà du plafond que Claude Code range dans un fichier, en n'ajoutant au contexte qu'un aperçu de 2 Ko (environ 700 tokens) et le chemin du fichier, à relire par `Read` | `<persisted-output>` | sortie tronquée |

Invariants : le plafond ne vaut que pour Bash, `Read` garde son défaut (25 000 tokens) ; une sortie lue par un
programme (`| wc -l`, `| jq`, redirection, `$(…)`) n'est pas plafonnée ; un fichier d'action du skill `pr` (lu via sa
table « Actions à fichier ») ou un fichier d'étape du skill `feature` (colonne « Lire » de son cycle) se lit par
`Read`, jamais par `cat`.

## Contexte : Ménage des worktrees

Responsabilité : retirer les worktrees qu'aucune session ne reprendra, dans tous les projets, sans perdre de travail ·
Dans le code : `global/skills/pr/worktrees.sh`, hook `SessionStart` (`startup`) de `settings/base.json` et
`/pr worktrees` (`global/skills/pr/worktrees.md`) ; `global/skills/pr/merge.md`, « Nettoyage des branches », retire
ceux de la PR qu'il merge · Dépend de : git (registre `git worktree list` du dépôt principal, seule source de
l'inventaire), GitHub (état de la PR), Profils (compte du profil de chaque dépôt), Herdr et les skills qui créent les
worktrees (en amont, connus seulement par leur emplacement et leur branche)

| Terme | Définition métier | Dans le code | À ne pas dire |
|---|---|---|---|
| Worktree | Arbre de travail lié à un dépôt principal, inscrit dans son registre, où une branche ou un commit est extrait | `git worktree list --porcelain` | clone, copie |
| Dépôt principal | Premier arbre du registre, celui qui porte `.git` ; jamais un worktree à retirer | `<racine>` | worktree principal |
| Worktree de PR | Worktree ouvert par `/pr` pour une PR, nommé d'après son numéro ; en HEAD détaché quand on y a extrait la branche distante d'une PR | `<racine>.worktrees/pr-<n°>` | worktree de review |
| Worktree Herdr | Worktree ouvert par Herdr : soit sur la branche d'une PR (mod `pr-agents`, amont `origin/<branche>`), soit sur une branche locale libre dont le nom ne désigne pas forcément une PR | `~/.herdr/worktrees/<dépôt>/<nom>` | — |
| Worktree d'agent | Worktree créé pour un sous-agent (`isolation: "worktree"`, lot parallélisable de `feature`) | `.claude/worktrees/`, `wt/task-<n>` | — |
| PR associée | PR dont le worktree porte le travail | `headRefName`, `pr-<n°>` | PR du worktree (quand seul le nom le dit) |
| Worktree oublié | Worktree qui réunit les trois conditions de la demande : aucun changement depuis 7 jours (sauf relecture), contenu identique à la PR associée (ou déjà publié sur GitHub), PR associée mergée sur main (directement ou par une chaîne de PR mergées) ; et ni verrouillé, ni modifié, ni ouvert par une session | `worktrees.sh classify` (classe `oublié`) | worktree mort, worktree orphelin |
| Worktree orphelin | Worktree sans PR associée trouvable | — | worktree oublié |
| Worktree gardé | Worktree que le ménage ne retire pas, avec sa raison (modifié, session ouverte, changé il y a N jours, PR ouverte…) | `worktrees.sh classify` (classe `gardé`) | — |
| Session ouverte | Processus (terminal Herdr, session Claude) dont le dossier courant est dans le worktree | `/proc/*/cwd` | — |

Invariants : le dépôt principal n'est jamais retiré ; un worktree non propre (modification ou fichier non suivi) n'est
jamais retiré, il est dit ; une PR fermée sans merge ne rend pas son worktree oublié ; seuls les oubliés sont retirés,
sans `--force` ; la branche locale d'un worktree retiré est gardée ; la perte des fichiers ignorés est acceptée.

## Contexte : Dérive doc/code

Responsabilité : dire, à la demande, où les documents de référence d'un projet ne décrivent plus son code, sans rien
corriger · Dans le code : `global/skills/derive/`, `global/agents/derive-checker.md` · Dépend de : documents de
référence et code du projet (en amont, lus seulement), reste à faire (en aval : une dérive retenue par l'utilisateur y
devient un point, via `todo add`)

| Terme | Définition métier | Dans le code | À ne pas dire |
|---|---|---|---|
| Document de référence | Document versionné du projet qui décrit son code pour les agents et les humains : `CLAUDE.md` du projet, `AGENTS.md`, fichiers de règles, glossaire (`docs/domaine.md` ou celui que désigne le skill `ddd`) ; ni la mémoire, ni le `CLAUDE.md` global de l'utilisateur hors dépôt, ni un gabarit destiné à d'autres projets | skill `derive` | doc (seule), spec (c'est celle d'une feature) |
| Fichier de règles | Fichier versionné de `.claude/rules/`, à toute profondeur, ciblé (`paths:`) ou chargé au démarrage ; ses motifs `paths:` n'affirment rien sur le code | skill `derive`, `.claude/rules/**/*.md` | règles du projet (ce sont les phrases de `CLAUDE.md`) |
| Dérive | Différence prouvée entre les documents de référence et le code : ce qu'un document dit et que le code ne fait pas ou plus, ou ce que le code fait et qu'aucun document ne dit | réponse de `derive-checker` | écart (c'est celui de la validation fonctionnelle), drift, bug |
| Fonction absente | Dérive : comportement que le document décrit et que le code n'implémente pas | réponse de `derive-checker` | — |
| Modèle incomplet | Dérive : champ, attribut ou état que le document prête à une notion et que le code n'a pas | réponse de `derive-checker` | — |
| Valeur codée en dur | Dérive : valeur que le document dit configurable ou calculée et que le code fixe | réponse de `derive-checker` | raccourci (c'est un `shortcut:` déclaré, pas une dérive) |
| Divergence d'architecture | Dérive : le nom que le document cite existe, mais le code passe par une autre bibliothèque ou un autre outil que celui qu'il prévoit | réponse de `derive-checker` | — |
| Nom introuvable | Dérive : fichier, dossier, symbole, commande ou route que le document cite et que le dépôt ne contient pas, même si son équivalent existe ailleurs | réponse de `derive-checker` | lien cassé |
| Logique non documentée | Dérive : point d'entrée (route, commande, skill, hook, script exécutable) d'un dossier qu'un document cite, et qu'aucun document de référence ne mentionne, sauf s'il est nommé dans un `README.md`, si c'est un skill avec `description`, ou un script cité par son skill | réponse de `derive-checker` | dette |
| Rapport de dérive | Réponse unique, une section par document de référence qui dérive ou dont le contrôle n'a pas été lancé, chaque dérive avec sa catégorie et sa preuve ; « Aucune dérive » pour les autres | skill `derive` | audit, revue |

Invariants : le rapport ne liste que des dérives, jamais ce qui concorde ; chaque dérive porte la ligne du document et
la ligne du code, ou la recherche vide qui prouve l'absence ; un nom de la colonne « À ne pas dire » du glossaire n'est
jamais un nom introuvable ; le rapport ne modifie ni les documents ni le code.

## Contexte : Skill repris d'un plugin

Responsabilité : garder un skill local qui suit le skill d'un plugin tiers et y ajoute nos changements · Dans le
code : `global/skills/pr-risk/` (seul cas), lié dans `~/.claude/skills` par `install` · Dépend de : marketplace
`harnais` (en amont, lu dans le clone `~/.claude/plugins/marketplaces/harnais`, superficiel : une seule révision,
sans historique)

| Terme | Définition métier | Dans le code | À ne pas dire |
|---|---|---|---|
| Version amont | Le skill tel que le plugin le publie, à une révision donnée de son dépôt | `plugins/harnais/skills/pr-risk/` du clone, cache `~/.claude/plugins/cache/harnais/harnais/<sha>/` | original, source |
| Révision de référence | Révision amont dont le skill local est parti en dernier ; une version amont qui en diffère est une mise à jour amont | `softwarevidal/harnais@<révision>` (commentaire en tête du `SKILL.md` local, mis à jour par `bin/pr-risk-reprise`) | version figée |
| Version amont de référence | Copie de la version amont à la révision de référence, gardée pour la fusion de la prochaine reprise | `amont/harnais/pr-risk/SKILL.md` | référence (seul), original |
| Ajout local | Changement que nous gardons par-dessus la version amont, parce que l'amont ne l'a pas | commentaire en tête du `SKILL.md` local, `publish.sh` | divergence, fork |
| Reprise | Passage du skill local à une nouvelle version amont, ajouts locaux réappliqués | `bin/pr-risk-reprise`, test `test_pr_risk_amont_a_jour` | recopie, synchro |

Invariants : le skill local garde le nom de l'amont ; chaque ajout local reste nommé dans le
commentaire de tête ; une reprise ne perd ni le marqueur `<!-- pr-risk-humains -->` que lit `/pr approvals`, ni la
ligne `Not read:` que lisent les appelants.

## Contexte : Choix du modèle

Responsabilité : dire quel modèle et quel effort fait chaque étape d'un skill ou chaque agent · Dans le code :
frontmatter `model:` / `effort:` de `global/agents/*.md` et `global/skills/*/SKILL.md`, mentions « modèle passé
explicitement » des skills, `settings/base.json` (`model`, `env.CLAUDE_CODE_SUBAGENT_MODEL`, `modelSettings`) · Dépend
de : Claude Code (en amont : il résout un alias vers un modèle)

| Terme | Définition métier | Dans le code | À ne pas dire |
|---|---|---|---|
| Alias de modèle | Nom de famille (`opus`, `sonnet`, `haiku`, `fable`) que Claude Code traduit vers le modèle le plus récent de la famille | `model: sonnet`, `model: "haiku"` | version, modèle (seul) |
| Identifiant de modèle | Nom complet d'une version précise, qui ne suit pas les sorties | `claude-opus-5-5` (clés de `modelSettings`) | alias |
| Modèle de l'agent | Modèle dans lequel tourne un agent nommé ou une étape d'un skill | `model:` du frontmatter, paramètre `model` de l'appel `Agent` | modèle de la session |
| Modèle passé explicitement | Modèle que la session donne à l'appel `Agent`, en plus de celui du frontmatter, pour qu'il ne prenne pas `CLAUDE_CODE_SUBAGENT_MODEL` | « modèle `sonnet` passé explicitement » | — |
| Review de fin de développement | Agent de review lancé à l'étape 7 de `feature` (étape 8 de `bugfix`), ou résolution de rebase : réfléchit à `high` | `sdd-final-reviewer`, `frontend-reviewer`, audit `impeccable`, `rebase-resolver` (`effort: high`) | juge |
| Effort | Profondeur de réflexion demandée au modèle (`low` à `max`), réglée indépendamment du modèle | `effort:` du frontmatter | thinking, budget |

Invariants : un alias suit seul les sorties d'une famille, un identifiant de modèle non ; le jugement de qualité
général (`sdd-final-reviewer`, `pr-reviewer`) ne descend jamais sous le modèle qui a écrit le code relu, les reviews
spécialisées (`frontend-reviewer`, audit `impeccable`) restent en Sonnet. Une review de fin de développement réfléchit
à `high` (frontmatter `effort:`, ou paramètre `effort` pour un agent sans fichier propre).
L'implémenteur est en Sonnet, en Opus pour une tâche que le plan marque « Opus » ou aux tours 4-5 du fix loop
(implémenteur neuf après un contrôle raté).
