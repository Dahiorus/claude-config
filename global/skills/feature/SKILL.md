---
name: feature
description: Use when the user invokes /feature, asks to build a feature end to end (spec, plan, implementation, review, then delivery through /pr), starts designing one (« commence la spec », « écris le plan »), says « implémente le plan », « corrige 1 et M3 » on feature work, or asks for the feature's report (`/feature report`, « fais un bilan de la feature »). Not for fixing a bug (use bugfix).
argument-hint: "[report] [consigne]"
---

# Feature

## Principe

Une feature suit toujours le même cycle, dans cet ordre. Chaque étape a son outil et son modèle. La pression
(« démo dans une heure ») ne raccourcit aucune étape : elle se signale à l'utilisateur, qui décide.

**Respecter la lettre du cycle, c'est en respecter l'esprit.**

## Le cycle

| # | Étape | Comment |
|---|---|---|
| 1 | Conception | Feature multi-couches : avant les questions, 2-3 agents `Explore` en parallèle, lancés avec `model: "haiku"` (angles distincts : features voisines, flux de données entre couches, tests existants), chacun rend 5-10 fichiers clés à lire. Puis skill `ddd` (analyse) sur la demande, avec les fichiers clés rendus par les `Explore` : la spec reprend son langage, ses contextes bornés et ses questions. Puis `superpowers:brainstorming` → spec dans le dossier de specs que fixent les consignes du projet (à défaut `docs/superpowers/specs/`), avec les sections de fidélité (ci-dessous), passée à la validation fonctionnelle (ci-dessous), puis **toujours** ouverte dans Plannotator (`plannotator-annotate` avec les arguments `<fichier de la spec> --gate --json`, mode approbation) : appliquer chaque annotation, rouvrir jusqu'à l'approbation. Les questions de clarification du brainstorming ne se posent pas dans le chat : la spec est rédigée tout de suite, chaque point que seul l'utilisateur peut trancher y devient un bloc `:::question` à l'endroit qu'il touche, avec contexte, choix et `Recommended:` (syntaxe et règles : skill `plannotator`, § « Asking the reviewer questions »). Les réponses reviennent en tête du retour : remplacer chaque bloc par la décision en prose, adapter la spec, rouvrir ; une question `Skipped` garde son bloc au tour suivant. Une affirmation de la spec sur le comportement d'un outil ou d'un code existant (cause d'un échec, sortie d'une commande) se rejoue avant d'être écrite, jamais de mémoire |
| 1b | Passage au plan | Dès `"decision": "approved"`, **sans demander** : (a) relire les annotations et les réponses aux questions jointes à l'approbation, appliquer chacune à la spec (aucun bloc `:::question` ni renvoi à une question (« 3e question ») ne reste : une question non répondue prend la recommandation, notée comme telle) et commiter, avec le glossaire mis à jour par `ddd` ; une annotation qui change le comportement ou la portée → rouvrir Plannotator (`--gate`) ; (b) vérifier chaque fichier de la section « Portée » : il existe, la signature ou le champ cité correspond au code actuel ; (c) chercher dans tout le dépôt (grep, LSP) les usages de chaque symbole, route, champ ou concept modifié (liste fermée changée (étendue, réduite, renommée) : codes, listes copiées, mais aussi messages d'erreur et traductions écrits pour l'ancienne liste, par grep de l'ancienne valeur), puis les appelants de chaque méthode qui relaie une signature changée, jusqu'au point d'entrée (`incomingCalls` répété) : un usage absent de « Portée » → amender la spec et rouvrir Plannotator, sinon le noter pour le plan. Tout est cohérent → étape 2 dans la foulée. La spec change un contrat partagé avec un autre dépôt (API, format d'échange ; dépôt lié cité par AGENTS.md, CLAUDE.md ou la mémoire) → prévenir sa session avec le skill `notify` : ce qui change et le chemin absolu de la spec |
| 2 | Plan | `superpowers:writing-plans`, **fidèle à la spec** : aucun écart de signature, de champ d'API ni de code d'erreur. Table de traçabilité obligatoire (ci-dessous), avec les usages vérifiés à l'étape 1b ; chaque tâche cite les § de spec qu'elle implémente (« — » pour la tâche de mise à jour de la doc, voir **Plan**). Tâches sans fichier commun ni dépendance entre elles → regroupées en lot marqué « parallélisable », avec la liste des fichiers de chacune. Tâche qui touche à la concurrence, à une migration de données ou à un état partagé entre plusieurs écrans → ligne `**Modèle :** Opus — <raison>` sous son titre : `task-brief` la recopie dans le brief, où le contrôleur la lit avant de lancer l'implémenteur. Le code du plan respecte la grille qualité (`~/.claude/grille-qualite.md`). Un plan qui écrit un parseur (markdown, JQL, sortie de commande) liste dans ses tests les entrées hostiles : ligne sans le séparateur attendu, titre sur plusieurs lignes, bloc de code contenant le marqueur de section, entrée vide. Un fichier que le plan amène à moins de 20 lignes d'un seuil de la grille (200 lignes ; fichier de test ou de fixtures et script shell exclus) : le plan liste dès le départ les fonctions qui en sortent et leur module, avec la logique de décision (règles, enchaînement d'étapes dont l'exécution des commandes est passée en paramètre, pour la tester sans les lancer) dans un module testable dès la tâche qui l'écrit. Application native sans navigateur (fenêtre de l'utilisateur, pas de Playwright) : un sous-agent ne peut pas jouer sa recette, le plan prévoit donc le substitut (vérificateur de l'app, commande shell sur les données) et marque la recette visuelle « à faire par l'utilisateur ». Découpage en PR (ci-dessous) écrit en tête du plan, avant la table de traçabilité. Si la spec tient mal face au code, proposer d'amender la spec. Plan commité **sur la branche `feat/…`** (il fait partie de la PR). Ses commandes de commit écrivent `Co-Authored-By: <modèle de l'implémenteur>`, jamais un modèle figé. Les tâches gardent le titre `### Task <N> : …`, N entier (ni `C1`, ni « Tâche »), même dans un plan rédigé en français : le script `task-brief` ne reconnaît que ce motif, et une tâche titrée autrement passe sans erreur dans le brief de la précédente. Puis validation fonctionnelle du plan (ci-dessous), puis relecture du plan dans Plannotator (`plannotator-annotate` avec les arguments `<fichier du plan> --gate --json`, mode approbation) : appliquer chaque annotation, commiter, rouvrir jusqu'à l'approbation |
| 3 | `/clear` | Plan approuvé dans Plannotator, écrit dans cette session (ou session déjà utilisée) → **s'arrêter** et demander `/clear`, en donnant la commande de relance prête à copier : `/feature implémente @<chemin du plan>`. Ne jamais enchaîner |
| 4 | Exécution | `superpowers:subagent-driven-development`. Implémenteur **Sonnet**, dont le brief renvoie à la grille qualité par son chemin (`~/.claude/grille-qualite.md`, ou grille du projet), sans la recopier. Exception, **Opus** (modèle passé explicitement) : une tâche que le plan marque « Opus » parce qu'elle touche à la concurrence, à une migration de données ou à un état partagé entre plusieurs écrans ; et, pour une tâche que Sonnet n'a pas fait passer au contrôle, l'implémenteur neuf des tours 4-5 du fix loop de `subagent-driven-development` (les tours 1-3 reprennent l'implémenteur d'origine ; une tâche déjà en Opus reste en Opus, avec un implémenteur neuf comme les autres). Contrôle par tâche **Haiku** (effort low, de son frontmatter) : compilation + **tests du contexte borné entier** (`tests/<Contexte>`, pas seulement ceux de la tâche) + présence de chaque test nommé dans le brief et de la preuve du rouge dans le rapport (sortie ou résumé, voir « Exécution »), rien d'autre ; son brief donne le chemin du paquet `review-*.diff` de la tâche, à lire avec Read (Haiku reste bloqué sur `git diff`, que le hook réécrit en `rtk git diff`). Un écart de l'implémenteur au brief, même « pratique », revient au contrôleur, qui amende la spec ou fait corriger : jamais accepté en silence. Un amendement du plan en cours d'exécution (appelant oublié, arbitrage) se reporte dans la spec, dans le même commit. Agents `sdd-implementer` / `sdd-task-reviewer` / `sdd-final-reviewer` (`~/.claude/agents`, sauf agent du projet de même nom, qui prime). Toujours passer le modèle explicitement ; l'effort, jamais : il vient du frontmatter de l'agent (seul l'audit `impeccable`, sans fichier d'agent, le reçoit à l'appel). Lot « parallélisable » du plan : contrairement à la règle de `subagent-driven-development`, ses implémenteurs partent dans un même message, chacun dans un worktree créé par le contrôleur sur la tête de la branche (`git worktree add -b wt/task-<n> <dossier> HEAD`, `<dossier>` sous le répertoire de travail pour que le sandbox laisse écrire, avec les fichiers ignorés que le build exige, comme `local.properties`) : `isolation: "worktree"` part de `main` et disparaît si l'agent s'arrête sans commit. Le brief donne le chemin absolu du worktree : l'implémenteur y lit, écrit et commite (chemins absolus, `git -C <dossier>`), jamais dans le dépôt principal. Il rend son rapport dans sa réponse, le contrôleur l'écrit dans le dossier de suivi. Puis leurs commits se reportent sur la branche dans l'ordre du plan (`cherry-pick`) et le contrôle Haiku passe sur le résultat, tâche par tâche ; son brief dit que les SHA du rapport de worktree diffèrent après le report et donne le nouveau SHA de chaque tâche. Conflit au report ou fichier touché hors de sa liste → reprendre les tâches restantes du lot une par une. Dans tous les cas, en fin de lot : `git worktree remove --force <dossier>` et `git branch -D wt/task-<n>` (le `cherry-pick` change les SHA, `-d` refuse) |
| 5 | Vérification | Suite complète de tests + analyse statique, sortie lue. Une erreur d'environnement (base injoignable, port) se diagnostique, elle ne s'ignore pas. Le projet a un reste à faire → le mettre à jour et le commiter ici, avant les reviews : rayer ce que la branche règle, ajouter le hors périmètre de la spec (les points non retenus en review, définis au § « Tri des retours », s'y ajoutent à `/pr push`) |
| 5b | Convergence | Vérification au vert : un agent `convergence-checker` neuf (**Sonnet**, modèle passé explicitement) confronte le code à la spec et au plan, sans la conversation : chaque ligne de la table de traçabilité, chaque critère d'acceptation, chaque fichier de la portée ; en PR multiples, seulement ceux des tâches communes et des stories de cette PR (les suivantes sont ignorées). Il ne touche ni au code ni à la spec : chaque exigence absente ou partielle devient une tâche ajoutée à la fin de la story en cours (en fin de plan pour une PR unique), sous « Convergence N » (N : numéro du tour), titrée `### Task <N> : …` à la suite de la numérotation du plan (étape 2), avec le § de spec et le test attendu, commitée par le contrôleur. Ce test échoue sans le code qu'il couvre (voir **Plan**). Tâche de doc : « — » à la place du §, « rouge attendu : aucun (doc) » à la place du test. Tâches ajoutées → retour à l'étape 4 pour elles seules, puis 5 et 5b. Rien à ajouter → « convergé », plan inchangé. Toujours pas convergé après 3 tours → s'arrêter et rapporter les écarts restants. Sa sortie va dans `convergence-N.md` du dossier de suivi (skill `pr`, « Dossier de suivi »). Seul le plan amendé se commite : l'agent rend sortie et tâches dans sa réponse, le contrôleur les écrit et commite le plan |
| 6 | Recette | Si le plan en prévoit une : la faire soi-même dans le navigateur (Playwright), un appel par scénario comme dans `/pr recette` (`~/.claude/skills/pr/recette.md`, étape 3), résultat dans `recette.md` du dossier de suivi (skill `pr`, « Dossier de suivi »). Skill ou agent modifié : la recette est un agent neuf qui l'exécute sur un cas réel, et elle se relance sur le texte final après les correctifs de review, avant `/pr push`. Avant la review, un skill modifié passe aussi une recette à blanc : un agent neuf dit ce qu'il ferait dans chaque situation de la spec, sans rien pousser ; son brief donne le chemin du `SKILL.md` de la branche (le skill installé peut venir d'une autre) et ne souffle pas la règle visée. Un agent modifié se recette dans une session neuve (`claude -p`) : la session ouverte peut garder son ancienne définition, rien ne se conclut d'elle. Prompt que le code envoie à un agent, et dont l'effet fait doute : le jouer avec un agent neuf sur une copie jetable du fichier réel que ce prompt fait lire ou modifier, sans rien commiter, pousser ni publier. Application native sans navigateur : jouer le substitut prévu au plan (étape 2) ; la recette visuelle est notée « à faire par l'utilisateur » dans `recette.md` du dossier de suivi, d'où `/pr push` la reporte. Après plusieurs tours de correctifs, confronter la taille de la règle et le nombre de décisions qu'elle remonte au besoin d'origine de la spec, pas seulement aux copies. Si la spec renvoie à une maquette ou une planche, la recette la confronte aussi à l'écran, état par état (couleur d'icône, survol, bordures) : un style absent de la spec ou de la planche passe les tests, seul l'œil le voit. Chaque attendu de scénario vient de la spec ; les éléments qu'il cite (boutons, confirmations, libellés) se lisent dans le code de l'écran concerné, jamais de mémoire, et un écart entre les deux est un point de recette. Chaque attendu nomme l'écran où il s'observe (page, onglet, étape). Recette à blanc : chaque hésitation de l'agent (phrases qui se recouvrent, cas sans réponse) est un écart, corrigé avant l'étape 7, sinon les reviews la retrouvent |
| 7 | Reviews | **Automatiques**, sans attendre de demande, dès la vérification (et la recette) au vert : `ponytail:ponytail-review` et review complète par **Opus** (`sdd-final-reviewer`, modèle passé explicitement) sur toute la branche, en parallèle, plus les angles que `pr-risk` ajoute selon le risque, `frontend-reviewer` si le diff touche Angular et l'audit `impeccable` s'il touche un fichier de rendu (« Dosage des reviews », ci-dessous). Leur brief dit de rejouer dans un dépôt jetable ou un `git worktree add`, jamais par `git switch` ni édition dans le dépôt de travail. Spec ou plan décrivant un changement livré par un autre dépôt : relire le diff de sa PR avant de lancer les reviews, et aligner spec et plan sur ce qu'il livre. La review Opus vérifie d'abord la fidélité (demande initiale → spec → plan → code, ci-dessous) puis applique la grille qualité. Grille du projet ou non, elle cherche aussi les erreurs avalées et les tests absents, avec les règles de `/pr review` (`~/.claude/skills/pr/review.md`, étape 2) ; ses gravités deviennent I pour bloquant (C si l'échec perd ou corrompt des données), M pour non-bloquant, M rédigé en question pour question. Écrire les deux dans `final-review.md` du dossier de suivi (skill `pr`, « Dossier de suivi », qui définit `<sujet>` et fait réutiliser un dossier existant : celui de `feat/<sujet>-p<n>` pour les PR suivantes d'une feature en PR multiples, un fichier par story), numérotées une fois pour toutes (`P1…` pour ponytail, `C1…`, `I1…`, `M1…` par gravité pour Opus), puis **trier les points** (ci-dessous) une fois toutes les reviews lancées rendues (aucun commit de correctif pendant que l'une d'elles tourne : elle relit les commits en route) : corriger d'office les « à corriger », rapporter comme le § « Tri des retours » (« à trancher », corrigés d'office, cas limites), puis corriger ce que l'utilisateur retient (« corrige 1 et M3 », « corrige tout » = suivre les recommandations, y compris après un `/clear` : relire ce fichier) ; chaque point corrigé y reçoit son SHA. Le rapport complet de chaque review va dans `ponytail-review.md` et `opus-review.md` du même dossier, écrits par le contrôleur à partir de la réponse des agents (« Exécution »). Une décision qui change en cours de plan ou de correctif (comportement, choix de conception, critère, § de la spec), ou une phrase de la spec ou du plan devenue fausse, même sans changement de comportement, amende la spec, puis le plan et sa table de traçabilité, dans le commit qui change le code. Les points non retenus (§ « Tri des retours ») restent dans `final-review.md` : `/pr push` les reporte au reste à faire et en issues, sauf ceux de faible pertinence. Enfin, noter les leçons de la session dans `lecons.md`, avec leur étiquette (format : skill `pr`, « Dossier de suivi ») |
| 8 | Livraison | Skill `pr`, qui porte toutes les étapes de la PR. `/pr push` (reste à faire, issues, PR, `pr-risk`, puis la suite sans relecture humaine en Faible) part seul aux conditions du § « Push automatique » de `pr/push.md`, sinon sur demande explicite ; sur demande explicite : `/pr push draft` pour un travail interrompu (PR en draft, état du plan), `/pr <n°> recette` et `/pr <n°> comments` pour les correctifs après la PR (triés comme à l'étape 7, `push` simple), `/pr <n°> merge` (reliquats, leçons, squash, CI, merge, déploiement, nettoyage, mémoire). En PR multiples, `pr` marque la story livrée dans le plan. Quand `/pr push` a créé la PR (pas en draft ni à un push suivant : son rapport le dit), la session invoque le skill `explain-diff` sur `#<n°>` après le rapport de `/pr push`, suite sans relecture humaine comprise, sans demander : sa réponse (page privée ou 8 lignes) termine le rapport de la feature |

Une demande peut couvrir plusieurs étapes (« implémente, puis pousse »). L'exécution enchaîne d'elle-même vérification, convergence,
recette et reviews (étapes 5 à 7) : ne jamais demander s'il faut lancer les reviews. Pousser et ouvrir la PR
suivent le § « Push automatique » de `pr/push.md` ; merger attend toujours une demande explicite (`/pr <n°> merge`).

## `report` : bilan de la feature

`/feature report` (« fais un bilan de la feature ») décrit la branche `feat/…` courante, à n'importe quelle étape,
sans rien modifier ni commiter. Il tient même après un `/clear`.

**Sources, lues avant d'écrire :** `git log` et `git diff --stat origin/<base>...HEAD` (`<base>` : celle de la
PR, la branche principale du dépôt sans PR ; commits, fichiers, +/−), état
poussé/en cours ; la spec et le plan de la branche ; `final-review.md` et `recette.md` du dossier de suivi ; le reste à faire ; la PR (`gh` avec le
compte du profil du projet ; projet sans profil : compte actif). Le fonctionnel et les refactorings se confirment dans le diff, pas seulement dans
la spec : ce qui n'a pas été relu se dit à la fin.

**Forme** (titres omis s'ils sont vides) :
1. **En une phrase** : ce que la feature apporte et pourquoi, puis l'état de la branche (commits, fichiers, +/−,
   poussée ou non, PR avec lien, dernier SHA). En PR multiples : stories livrées (avec leur PR) et restantes.
2. **Fonctionnel** : tableau orienté utilisateur, *Écran ou objectif | Avant | Après* (ou *Objectif | Livré*),
   libellés réels entre guillemets.
3. **Couche par couche** : tableau *Couche | Apport* (domaine, lecture serveur ou API, base et migration, écrans,
   tests avec leur nombre).
4. **Refactorings** : extractions, déplacements, types introduits, méthodes découpées (avant → après en lignes) ;
   la dette du §7 de la spec, corrigée ou reportée.
5. **Bugs corrigés en route** : chacun avec sa cause en une ligne.
6. **Robustesse** : données existantes (§3 de la spec), compatibilité avec un ancien serveur ou client, mode
   dégradé.
7. **Vérification** : dernier passage des tests et de l'analyse statique, recette faite (tableau scénario | ✅/❌),
   points de review à trancher restants. Rien n'est relancé : dire de quand date le résultat.
8. **Ce qui reste** : liste numérotée (points du reste à faire avec leur numéro, hors périmètre, recette, review,
   squash, merge).

Finir par une ligne sur ce qui n'a pas été vérifié, puis proposer en une ligne de le publier en page.

## Fidélité à la demande

La demande de l'utilisateur est la référence ; la spec la précise, le plan l'argumente, le code l'exécute. Rien ne
s'ajoute ni ne se perd en route.

**Spec** — sept sections obligatoires, relues dans Plannotator :
1. **Demande initiale** : les mots de l'utilisateur, cités tels quels (et la recette ou le ticket d'origine s'il y en
   a). Toute exigence de la spec s'y rattache ; ce qui ne s'y rattache pas est retiré ou validé par l'utilisateur.
2. **Portée de chaque règle** : pour chaque règle nouvelle ou modifiée, la liste de tous les endroits qu'elle touche
   (écrans, boutons, champs, routes d'API, commandes, exports), établie en cherchant dans le code les usages de la
   donnée ou du concept, pas de mémoire. Chaque endroit dit ce qu'il devient, y compris « inchangé, parce que… ».
   Pour chaque donnée, colonne ou signature ajoutée ou modifiée : **tous ses lecteurs et écrivains**, dans le code
   serveur, l'interface, les gabarits et les exports, et dans les autres contextes ou modules qui la consomment
   (requêtes qui doivent la sélectionner, présentateurs, feuilles, imports). Un champ ajouté qu'un lecteur ne
   sélectionne pas, ou qu'un autre module ignore, est un oubli classique.
   Un écran qui se met à envoyer une donnée que le serveur gardait dit ce qui arrive quand une page restée ouverte la
   renvoie après un changement fait ailleurs.
   Une règle qui réduit ce qu'on lit, charge ou exécute (« lis seulement X », « ne charge que Y », table de renvois)
   liste aussi ce qui n'est plus lu : chaque section, fichier ou consigne qu'on lisait avant et que la règle laisse
   de côté, avec « gardé parce que… » ou « n'est plus lu parce que… ». Établi en comparant l'ancien périmètre de
   lecture au nouveau, pas de mémoire.
3. **Données existantes** : pour chaque validation ou contrainte ajoutée, ce que deviennent les enregistrements déjà
   en base qui ne la respectent pas (bloqués à l'enregistrement, corrigés par migration, tolérés).
4. **Critères d'acceptation**, groupés par **user story** priorisée (P1, P2…) : chaque story est un parcours
   utilisateur livrable, testable et démontrable seule, P1 étant le plus petit incrément utile. Chacune dit
   ce que voit l'utilisateur tant que la suivante n'est pas livrée (écran visible, masqué, désactivé). Une seule story
   suffit quand la demande ne se découpe pas. Pour chacune : cas nominaux, refus, et **cas combinés** (deux champs en erreur ensemble, deux règles
   qui se croisent, statut × état des données). Étape de skill décrite en puces de cas : lister d'abord chaque
   combinaison des états qu'elle croise (PR fermée ou non × dépôt qui supprime ou non…), puis écrire les puces.
5. **Filet sur l'existant** : pour chaque fichier modifié dont le comportement actuel n'est couvert par aucun test,
   les tests de caractérisation à écrire **avant** de le modifier (comportement actuel figé, vert sur `main`), pour
   qu'une régression sur ce qui ne devait pas changer se voie. Le plan en fait sa première tâche.
6. **Origine** : chaque point traité (repris du reste à faire, d'une recette, d'une review) et chaque point laissé
   « hors périmètre » porte son origine : *régression* introduite par une PR (la citer), *défaut ancien* découvert,
   ou *hors périmètre* d'une spec (la citer). Le reste à faire reprend cette origine.
7. **Dette du code touché** : pour chaque méthode que la feature modifie, ses écarts à la grille qualité (longueur,
   dépendances du constructeur, absence de tests…), relevés en même temps que la portée. Chaque écart reçoit une
   décision dans Plannotator : *corrigé dans cette PR* ou *reporté au reste à faire*. Seulement les méthodes
   modifiées, jamais le fichier entier. Un écart que règle une extraction dans la fonction touchée, sans effet sur la
   spec, est proposé *corrigé dans cette PR* par défaut.

**Plan** — une table de traçabilité en tête : chaque exigence de la spec (§) → tâche → test qui la prouve ; pour
chaque fichier touché, les usages trouvés à l'étape 1b, ce qu'ils deviennent et le test qui fige ce qu'il garde
inchangé, sinon la caractérisation à ajouter au §5. Une
exigence sans test, ou une tâche sans exigence, est un défaut du plan. Les tests du plan couvrent les cas combinés
des critères d'acceptation. Un test affirme le critère tel que la spec l'écrit, sans en garder une partie : un cas
« sur A et sur B » a un cas pour A et un pour B ; un cas combiné (« invalide et trop long ») a son propre test, ou un
jeu de données par combinaison ; « octet pour octet » compare la sortie entière, après avoir figé toute donnée tirée
au hasard. Un test cité comme preuve d'un critère, ou comme caractérisation avant un refactor, échoue quand on retire
le code qu'il couvre (garde, branche) : le plan relit chaque test contre le code qu'il couvre (code existant pour une
caractérisation, code du plan pour un critère). Chaque refus que le code du plan pose ou déplace d'une couche à l'autre (garde de type,
`?? throw`, valeur inconnue → 422) a son test dans la même tâche, même s'il reprend un refus existant. Un test
existant que le plan rend faux est nommé dans la tâche qui le casse. Un test ajouté à un fichier de test existant
ne redéclare aucun nom de premier niveau de ce fichier (constante, fonction, import, classe) : le plan relit ces
noms et renomme l'ajout. Une redéclaration casse à l'exécution (JS) ou écrase l'ancien test sans erreur (bash,
Python). Une tâche dont le test vise un symbole
encore absent l'écrit : « rouge attendu : échec de compilation ». Une tâche dont un test ne contient que des
assertions négatives l'écrit : « rouge attendu : par mutation (<code à casser>) ». Le plan d'un
changement de règle métier, de route, de contrat d'API, de schéma ou de tout autre comportement que la doc décrit a sa
tâche de mise à jour de la doc du projet (AGENTS.md, README, glossaire…). Elle met à jour chaque passage que le
changement rend obsolète, trouvé par le grep des termes retirés et par la relecture des passages qui décrivent le
comportement changé (une phrase peut devenir fausse sans qu'aucun terme soit retiré), et cite ces passages
(`fichier` + phrase). En PR multiples, la doc d'une PR ne décrit au présent que ce que cette PR et les précédentes
livrent : une règle d'une story suivante va à la tâche de doc de sa PR. Exception : le glossaire, commité
avec la spec (étape 1b), garde les termes et invariants de toutes les stories. La tâche de doc ne s'ajoute pas au
moment de la PR. Elle figure dans la table avec « — » à la place du §, sans être un défaut du plan, et ferme chaque
story concernée (le socle, pour un changement dans les tâches communes) : la convergence (5b) la vérifie comme les
autres lignes, le grep des termes retirés et la relecture de la doc contre le code tenant lieu de test. Elle
l'écrit : « rouge attendu : aucun (doc) », que le brief de l'implémenteur et celui du contrôle recopient.
Tout grep de vérification (plan, implémentation, review : terme retiré ou renommé, mot de
la colonne « À ne pas dire » du glossaire, lecteur d'un contrat, copie d'un doublon ou d'une règle) porte sur tout le dépôt (`git grep`), tests, scripts et docs compris, jamais sur une liste de
dossiers. Il n'exclut que l'historique des features, par pathspec (`docs/superpowers`, plus un `':!<dossier>'`
par dossier de specs ou de plans que fixent les consignes du projet) :
`git grep -nw "<ancien>" -- . ':!docs/superpowers'`. L'exclusion l'emporte sur un chemin cité dans le même appel :
un second grep couvre le texte de la spec (critères d'acceptation compris) et du plan de la branche,
`git grep -nw "<ancien>" -- <spec> <plan>`. Le grep d'un terme retiré vise un fragment propre à l'ancienne
phrase, tenu sur une seule ligne (`git grep -nF`), pas un préfixe que la nouvelle formulation garde : si une tâche
précédente réécrit cette phrase, « vide » n'est attendu que pour l'ancienne, et `git grep` ne voit pas une phrase
coupée par un retour à la ligne. Un terme retiré que le plan interdit par un `assert_not_contains` n'a pas de grep
vide à attendre : le fichier de ce test contient le terme, le test en tient lieu. Les tâches s'enchaînent dans cet
ordre, un commit chacune : tests de
caractérisation (§5), refacto sans changement de
comportement (écarts *corrigés* du §7), puis la feature. Tout code du plan (classe, test, commande, extrait de
configuration) est présenté dans un bloc de code délimité par ```` ``` ```` et étiqueté avec son langage (`kotlin`,
`typescript`, `php`, `sql`, `bash`, `yaml`…), jamais en ligne dans la prose ni dans un bloc sans langage ; le chemin
du fichier précède le bloc.

**Validation fonctionnelle** — avant la première ouverture dans Plannotator de la spec, puis du plan : skill `ddd`
en mode `revue` sur le document (`revue spec <spec>`, `revue plan <plan> <spec>`), sans l'avis de l'auteur. Pour une
spec, le contrôle YAGNI s'y ajoute : l'agent `spec-yagni-checker` (**Sonnet**, modèle passé explicitement), avec le
chemin de la spec et la racine du dépôt pour seule entrée, part en arrière-plan seul dans son message, puis
`ddd revue spec` au message suivant. Les deux tournent en même temps ; aucun écart ne s'applique avant le retour
des deux. Un plan n'y passe pas. Les « à corriger » de `ddd revue` et, pour une spec, du contrôle YAGNI
s'appliquent avant l'ouverture, leurs « à trancher » deviennent des blocs `:::question` à l'endroit qu'ils touchent.
Un point relevé par les deux donne une seule correction ou un seul bloc ; un « à trancher » posé sur un passage
qu'un « à corriger » de l'autre réécrit porte sur le texte corrigé. Le rapport du contrôle YAGNI reste dans la
conversation, comme celui de `ddd revue`. Les réouvertures suivantes ne les relancent pas, sauf si les annotations
changent le comportement ou la portée. Pour une spec, avant d'appliquer les « à corriger », l'auteur compare
d'abord la paraphrase qui ouvre le rapport de `ddd revue` (« Ce que la spec propose », « L'existant selon la
spec ») au § « Demande initiale » et à son intention : un écart dû à une formulation fait réécrire le passage qui a
égaré la revue, comme un « à corriger » ; un
comportement que la spec n'a pas tranché devient un bloc `:::question` à l'endroit qu'il touche.
`ddd revue` n'est pas relancée après cette réécriture. La paraphrase ne s'ouvre pas dans Plannotator.

**Découpage en PR** — le plan regroupe ses tâches par story, dans l'ordre des priorités, après les tâches
communes (caractérisation, refacto, socle partagé). Il estime les fichiers touchés hors tests, spec et plan : plus de
~15 → une PR par story, sinon une seule PR. Une story seule au-delà de ~15 se découpe aussi, en stories techniques
sans effet visible : le socle (structure ajoutée, double écriture, lecteurs) avant la story, le retrait de l'ancienne
structure (DROP de colonnes ou de tables, fin des écritures de transition) après elle ; chacune a sa PR, est
titrée « Story technique : … » et se marque « livrée » comme une story. En PR multiples, la première porte spec, plan, tâches communes et P1 ;
chaque suivante part de `main` après le merge de la précédente, sur `feat/<sujet>-p<n>`, et refait les étapes 3 à
8 pour sa story (relance : `/feature implémente @<chemin du plan>`, qui reprend la première story non marquée « livrée » ;
`/feature report` liste les stories livrées et restantes). Une story qui ne compile ou ne se teste pas sans la
suivante est mal découpée : la fusionner avec elle. Chaque PR, unique, première ou suivante, met ses briefs et
paquets de review dans le dossier de suivi de sa branche (skill `pr`, « Dossier de suivi » : lister l'existant avant
de le créer). Les deux scripts se lancent par `bash ~/.claude/skills/feature/sdd.sh task-brief|review-package
<arguments> <ce dossier>`, qui en déduit le nom du fichier (un paquet de review par plage : une re-review
n'écrase pas la précédente). `task-brief` imprime « wrote <chemin>: N lines », pas le chemin seul : ne pas le
capturer par `$(…)`, lire le chemin déjà connu. Le ledger `progress.md` reste dans le dossier nommé d'après le plan,
partagé entre les stories.

**Exécution** — avant d'écrire le code, l'implémenteur prouve le rouge dans son rapport : la sortie du test qui échoue,
ou un résumé qui nomme chaque test en échec avec son assertion ou son erreur. Le résumé vaut pour les tests ajoutés
comme pour les tests existants modifiés, et le contrôle l'accepte. Un échec de compilation (symbole encore absent) prévu par le plan vaut rouge : le brief de l'implémenteur et celui du contrôle le disent, et le contrôle ne le refuse pas. De même, le brief du contrôle recopie toute décision du plan qui ferait croire à un test absent ou non conforme : test volontairement écrit autrement (chaîne plutôt qu'enum), cas portés par un fournisseur de données (nommer la méthode et les clés attendues). L'implémenteur lance les tests du contexte borné entier avant de commiter. Le brief lui fait remplacer `<modèle de l'implémenteur>` par son propre modèle dans chaque commit. `task-brief` n'extrait que la section de la tâche : le contrôleur ajoute en tête de chaque brief les contraintes globales du plan (en-tête, conventions, décisions de relecture déjà prises) qu'elle applique. Ce que le brief ne dit pas ne s'invente pas :
NEEDS_CONTEXT. Un test existant modifié est signalé avec sa raison : la preuve du rouge vaut s'il change d'attendu,
sinon il reste vert.
Une tâche de doc (« rouge attendu : aucun (doc) ») n'a ni test ni rouge : le contrôle ne la refuse pas pour cela.
Un test qui ne contient que des assertions négatives (« ne contient pas », « n'appelle pas », sortie vide attendue)
passe avant le code : le plan l'écrit « rouge attendu : par mutation (<code à casser>) », et le brief de
l'implémenteur et celui du contrôle la citent comme rouge acceptée. Ce rouge se prouve
après le code : la mutation casse le code que la tâche
vient d'écrire, puis l'édition inverse la défait (ni `git checkout` du fichier, qui efface le code non commité, ni
`git stash`).
Pendant qu'un implémenteur travaille, le contrôleur ne commite pas ; si c'est indispensable, `git commit -- <chemin>`
(`git add <chemin>` avant, pour un fichier nouveau). Avant tout commit, `git fetch` (compte du profil) et comparer à
`origin/<branche>` quand elle existe : branche locale en retard ou divergente → s'arrêter et le dire.
Le fichier de sortie de chaque sous-agent est à un chemin absolu, hors de tout worktree qui sera supprimé.
L'implémenteur l'écrit lui-même, sauf en lot parallélisable (étape 4 : rapport dans sa réponse), et son brief le dit : « fichier de sortie à écrire avant de répondre ». À son
retour, le contrôleur vérifie que le fichier existe ; s'il manque, il l'écrit à partir de la réponse, sauf la preuve
du rouge, qu'on redemande à l'implémenteur avant le contrôle. Le brief des agents de contrôle, de convergence et de review leur interdit d'éditer, de commiter ou de
changer de branche dans le dépôt de travail (compiler et lancer les tests y restent permis), et d'écrire dans le
dossier de suivi : il demande le rapport complet dans la réponse, et le contrôleur écrit le fichier.
`spec-yagni-checker` obéit aux mêmes interdits et rend aussi son rapport dans sa réponse.
Un contrôle sans verdict (erreur, délai, réponse vide ou coupée, sans la ligne de verdict que son agent ou son skill
définit ; `pr-risk` : sans sa ligne `Not read:` ; `ponytail-review` : sans `Verdict:` ni `Looks good. Ship.` ;
pour `code-review` et `security-review`, sans ligne de verdict, seuls l'erreur, le délai et la réponse vide
comptent) est relancé une fois, par un nouvel appel `Agent` ou `Skill` avec le même brief et le même modèle.
Contrôles visés : `ddd revue` (spec et plan), `spec-yagni-checker`, `sdd-task-reviewer`, `convergence-checker`, et
chaque review lancée à l'étape 7, `pr-risk` compris.
Toujours sans verdict, le contrôle est « non lancé » : le contrôleur l'écrit avec la cause vue là où le verdict
serait allé, jamais un verdict (« aucun défaut », « aucun point », « rien à signaler », « conforme », « convergé »…).
Validation fonctionnelle : dans le message du contrôleur avant Plannotator, et le contrôle compte comme revenu.
Contrôle de tâche : dans `progress.md`, face à la tâche, puis s'arrêter et rapporter.
Convergence : dans `convergence-N.md`, puis s'arrêter et rapporter, comme sans convergence après 3 tours.
Review : dans son rapport et en tête de `final-review.md`, en « à trancher » numéroté `N1…` (relancer plus tard,
recommandé, ou livrer sans cet angle) ; « corrige N1 » relance cette review, et elle compte comme rendue pour le tri.
Une review coupée deux fois garde les points déjà lus : sa ligne `N…` les recopie, « à vérifier », et le tri les
vérifie comme les autres.
Un `pr-risk` « non lancé » vaut le niveau Moyen pour le dosage des reviews : le risque n'est jamais supposé faible
sans preuve. Ses dangers restent inconnus : sa ligne `N…` dit que `security-review` ne part pas faute de danger cité.

**PHP : outil `LSP` (plugin `php-lsp`, Intelephense)** — dans un projet PHP, l'outil `LSP` sert à chaque étape qui
cherche ou modifie un symbole : portée de la spec et usages de l'étape 1b (`findReferences`, `incomingCalls`,
`workspaceSymbol`), implémentation (signature et type réels par `hover`/`goToDefinition` avant d'appeler une classe,
appelants par `findReferences` avant de changer une signature ou de supprimer une classe), review finale (lecteurs
oubliés). Le brief de l'implémenteur et la consigne du reviewer Opus le rappellent. Il **complète le grep sans le
remplacer** : il manque les appels dynamiques (`$this->{$m}()`, routes, chaînes, gabarits, JS) et les propriétés non
typées. Il n'indexe que le dépôt où la session a démarré : feature dans un worktree → session lancée depuis le
worktree, sinon `LSP` lit le code de `main` sans le dire (vérifier qu'un symbole de la branche est trouvé). Erreur
« no server » → `volta install intelephense` (ou `npm install -g intelephense`), puis redémarrer la session.

**Angular : skill `angular-developer`** — dans un projet Angular, l'invoquer au plan, à l'implémentation et à la
review finale dès que le code front touche une API Angular (signals, `linkedSignal`, `resource`, formulaires, DI,
routage, ARIA, tests de composants) ; le brief de l'implémenteur et la consigne du reviewer Opus le rappellent. Une
retouche de CSS ou de libellé n'en a pas besoin. Les conventions du projet (`AGENTS.md` du front) priment : ses
consignes `ng generate` et `ng build` cèdent à la vérification du projet.

**Interface : skill `impeccable`** — dans un projet qui a `PRODUCT.md`, `DESIGN.md` ou `.impeccable/` (à la racine du
dépôt principal ou du sous-projet du fichier), toute édition d'un fichier de rendu (liste du § « Dosage des reviews »),
par la session ou un agent, correction de review comprise, se fait skill `impeccable` chargé :
`impeccable context` une fois par session, une fois par agent (directives init ou doctor ignorées ; il n'écrit rien),
puis, dans le dossier du skill, `reference/craft-floor.md` lu juste avant la première édition. `sdd-implementer` le
fait de lui-même. Sans ces fichiers, l'édition se fait sans le skill ; l'audit du « Dosage des reviews » passe quand
même.

**Review finale** — avant la grille qualité, Opus vérifie la chaîne : chaque phrase de la demande initiale est
couverte par la spec, chaque exigence de la spec (en PR multiples : celles des tâches communes et des stories livrées jusqu'à cette PR) par du code et un test, qui échoue quand on retire le code qu'il couvre (garde, branche : voir **Plan**), et le diff ne contient rien que la spec ne
demande, hors la tâche de mise à jour de la doc (voir **Plan**). Un écart (ajout, omission, règle appliquée à une partie seulement de sa portée) est au moins Important.

## Dosage des reviews (étape 7)

Le code est généré : la relecture est l'étape où la dépense vaut le plus. Elle se dose sur le risque de la branche.

- Avant de lancer les reviews : `git fetch origin <base>` (compte du profil ; `<base>` : `baseRefName` de la PR, sans PR
  la branche principale du dépôt), puis `git merge-tree --write-tree HEAD origin/<base>`.
  Conflit : sortie 1 et sortie standard non vide ;
  fetch en échec ou autre erreur → la diagnostiquer, sans conclure.
  Conflit, branche jamais poussée → noter le SHA local, puis `git rebase origin/<base>`, sans réunir les commits. À
  chaque arrêt, l'agent `rebase-resolver` propose (modèle `opus` passé explicitement), la session applique ; intention
  ambiguë → attendre la décision ; abandon → `git rebase --abort`. Puis les noms que la base a renommés (étape 4 de
  `~/.claude/skills/pr/rebase.md`, depuis le SHA noté), vérification refaite, et recette si elle a joué un
  fichier en conflit : les reviews jugent le code qui sera mergé.
  Branche déjà poussée : ne pas la réécrire ; noter le conflit en tête de `final-review.md` et au rapport, il se règle
  par `/pr <n°> rebase` ou à `merge`.
- Dans le message qui lance ponytail et Opus, la session invoque aussi `pr-risk` sans argument : il juge la branche
  courante contre sa base. Sans PR sur la branche (cas normal à ce stade), il ne publie rien ; si une PR existe
  (reviews relancées après `/pr push`), il poste ou met à jour son commentaire, ce n'est pas un défaut. Son verdict
  (niveau, dangers) va en tête de `final-review.md`.
  Une PR existe et `git rev-list --count @{u}..HEAD` donne plus de 0, ou échoue (pas d'amont) : il jugerait la PR
  poussée, pas ces commits, et publierait à côté. Ne pas l'invoquer : `pr-risk` est « non lancé » (commits non
  poussés), donc niveau Moyen et dangers inconnus, comme plus haut ; la session ne juge pas le risque elle-même.
  Recette faite : en citer le verdict et ses trous, tels quels, dans le brief de `pr-risk`, de `code-review` et
  des autres reviews (ils ne lisent pas `recette.md`), sinon ils rapportent comme dangers ce qu'elle a déjà
  réfuté et redécouvrent ses trous.
  Diff de tests seuls (aucun correctif de prod commité) : le dire dans son brief, sinon il suppose un correctif
  manquant. Chaque danger qu'il rapporte est vérifié dans le code (appelants, `git show origin/<base>:<fichier>`,
  schéma SQL) avant d'être relayé dans la description ou `final-review.md` : il déduit parfois d'un docblock
  ou d'un alias sans lire le SQL.
- **Faible** : rien de plus.
- **Moyen** : en plus, `code-review` avec `high <branche>` (chasse aux bugs).
- **Élevé** : `code-review` avec `xhigh <branche>`.
- Danger « Security » cité, quel que soit le niveau : en plus, `security-review` sur la branche.
- Diff qui touche une app Angular (fichier sous un dossier qui contient `angular.json`), quel que soit le niveau :
  en plus, l'agent `frontend-reviewer` (**Sonnet**, modèle passé explicitement), lancé avec ponytail et Opus. Son
  brief donne la plage, les fichiers front touchés et la spec (le constat pour un bugfix).
- Diff qui touche un fichier de rendu (`*.html`, `*.twig`, `*.css`, `*.scss`, gabarit de composant,
  composable Compose, `res/layout/*.xml`), quel que soit le niveau, bugfix compris : en plus, un agent
  `general-purpose` (**Sonnet**, effort `high`, passés explicitement), lancé avec ponytail et Opus, qui charge le skill
  `impeccable` et suit sa référence
  `audit` (`audit.native` pour une app mobile ou native) sur ces fichiers. Son brief donne la plage, ces fichiers,
  la plateforme et la spec (le constat pour un bugfix). Il lui interdit d'écrire où que ce soit (ni édition, ni
  commit, ni switch, ni dossier de suivi, ni `.impeccable/`) : pas de « Save the Report » (le rapport partirait chez
  Impeccable), ni `shot`, ni lancement de l'app ; `impeccable context` se lance, ses directives init ou doctor
  s'ignorent ; sur ces fichiers, s'ils sont web (Electron et WebView compris), `impeccable detect --json` aussi (il
  n'écrit rien ; code 0 = rien, 2 = constats, chacun classé P0 à P3 comme ceux de l'audit, 1 = cible non lue, à
  citer dans le rapport).
  Il ne rend que les défauts introduits par la branche, avec `fichier:ligne`, sans score ni commandes
  recommandées ; sur une app Angular, il laisse réactivité, templates et tests à `frontend-reviewer`. P0 et P1
  deviennent I s'ils passent le plafond du § « Gravité des reviews », M sinon ; P2 et P3 M ; jamais C.
  Son brief exige une dernière ligne `Verdict : <n> points` (`Verdict : aucun point` sinon) : sans elle, l'audit
  est coupé (« Exécution »).
- `code-review` et `security-review` partent dès le verdict rendu, depuis la session (`code-review` lance ses propres
  agents), `frontend-reviewer` et l'audit `impeccable` sans l'attendre ; jamais avec `--comment` ni `--fix`. Aucun
  ne voit les points des autres. Numérotation : `R1…` pour `code-review`, `S1…` pour `security-review`, `F1…` pour
  `frontend-reviewer`, `U1…` pour l'audit `impeccable` ; rapport complet dans `code-review.md`,
  `security-review.md`, `frontend-review.md` et `impeccable-review.md` du dossier de suivi.
- Le tri attend toutes les reviews lancées. Un point trouvé par plusieurs reviews garde un seul numéro et cite les
  autres (`I2, aussi R1`) : sur quelques features, ces renvois disent quel angle trouve ce que les autres ratent. Un
  angle qui n'apporte rien de propre se retire de ce dosage.

## Tri des retours (review, recette, commentaires)

L'utilisateur ne lit que ce qui demande son avis. Avant de rapporter, chaque point est vérifié dans le code (esprit
`superpowers:receiving-code-review` : la review peut se tromper), reçoit sa pertinence, puis est classé dans
`final-review.md`.

**Pertinence** : une ligne par point,
`Pertinence : <probabilité>, <impact>, correctif <coût> — <quand ça arrive>`.
- Probabilité : **courant** (un usage normal y passe), **rare** (cas réel mais peu fréquent),
  **théorique** (aucun usage réel connu n'y mène : entrée que le code ne reçoit pas, état que l'installation ne
  produit pas).
  Elle se juge dans le contexte du projet (utilisateurs, volume, environnement, entrées reçues : CLAUDE.md,
  AGENTS.md, README, spec) : un même chemin peut être courant dans une application publique et rare dans un outil
  interne à un seul utilisateur.
- Impact : **données** (perte, corruption, fuite, sécurité), **cassé** (une fonction ne marche plus), **gêne**
  (contournable, message faux, étape en plus), **cosmétique**.
- Coût : **trivial** (quelques lignes, ni branche ni test ajoutés), **petit** (une branche ou un test, un
  fichier), **lourd** (garde ou mécanisme nouveau, plusieurs fichiers, tests à écrire).
- « Quand ça arrive » : le chemin concret, établi dans le code ; sinon « non vérifié », classé comme **rare**, sauf
  l'impact **données** : « à trancher » (un défaut grave mal tracé ne descend pas seul). Dans la ligne de pertinence,
  « non vérifié » tient lieu de probabilité ; « quand ça arrive » dit le chemin supposé et ce qui manque.
  Un chemin n'est établi qu'avec le gabarit ou la fonction lus en entier : un extrait coupe un `@if` ou une garde.
- Reproduction : elle ne change pas la classe ; un chemin établi qu'un usage normal emprunte suffit à **courant**.
  Elle ne compte que pour la gravité des reviews (ci-dessous).
- Test absent : la pertinence du défaut qu'il attraperait. Le test de non-régression absent d'un bug corrigé est
  **courant** (le bug est arrivé), toujours « à corriger » quels que soient l'impact et le coût, jamais un cas limite.

| Probabilité ↓ / Impact → | données | cassé | gêne | cosmétique |
|---|---|---|---|---|
| **courant** | corriger | corriger | corriger si trivial ou petit, sinon à trancher | corriger si trivial, sinon cas limite |
| **rare** | corriger | corriger si trivial, sinon à trancher | cas limite | cas limite |
| **théorique** | à trancher | cas limite | cas limite | cas limite |

Remarque sans probabilité (lisibilité, grille qualité, doc) : corriger si le correctif est
trivial et dans une fonction que la branche touche (section, pour un texte), sinon cas limite.
Un écart de fidélité (copie de règle qui la contredit comprise) ou de conformité à la
demande n'est jamais un cas limite : il suit les règles des reviews.
Pour ces deux sortes de point, la ligne de pertinence ne donne que l'impact et le coût
(`Pertinence : <impact>, correctif <coût> — <où>`) ; un faux positif n'a pas de ligne.
Corriger un cas limite, ou faire un correctif lourd hors des cases « corriger », c'est la surqualité.

**Cas limite** : case « cas limite » de la grille, ou remarque sans probabilité dont le correctif n'est pas trivial
ou sort de ce que la branche touche. Jamais un impact **données**.
Jamais non plus un point cosmétique qui viole une règle écrite du projet.
Seule définition : agents et skills y renvoient sans la recopier.

- **À corriger** : case « corriger » ou écart de fidélité ou de conformité, ou point cosmétique qui viole une règle
  écrite du projet (correctif trivial ou petit), défaut confirmé dans le code (« non
  vérifié » ne porte que sur la probabilité), correctif sans effet sur le comportement voulu par la spec ni sur la
  portée, une seule façon raisonnable de faire. Corrigé d'office,
  un commit par point ou groupe cohérent, SHA reporté.
- **Écarté** : faux positif, écart imposé par le framework, hors grille, ou **cas limite**, même au correctif facile.
  Une ligne de raison, rien à faire.
  Un point jugé cosmétique ne s'écarte qu'après un grep de sa notion dans toutes les règles écrites du projet
  (`AGENTS.md`, `CLAUDE.md`, sous-dossiers compris, `.claude/rules/*.md`) : s'il en viole une, il est « à corriger »
  ou « à trancher ».
  Une raison qui s'appuie sur une source (issue « qui couvre déjà », schéma, `origin/<base>`, avis de `pr-risk`) la
  relit d'abord (`gh issue view <n>`, `git show origin/<base>:<fichier>`, commentaire `<!-- pr-risk -->` de la PR par
  `gh pr view <n°> --comments`) et cite ce qu'elle y a lu ; sans PR, l'avis est celui du dosage (étape 7), en tête
  de `final-review.md`.
- **À trancher** : case « à trancher », « non vérifié » d'impact **données**, ou case
  « corriger » dont le correctif change le comportement voulu par la spec ou la portée, touche une
  décision de la spec (une phrase seulement devenue fausse s'amende d'office, étape 7), ou laisse plusieurs options
  qui se valent, ou point cosmétique qui viole une règle écrite du projet et dont le correctif est
  lourd. Sa ligne de pertinence, puis une ligne : options, recommandation.

**Point non retenu** : « à trancher » que l'utilisateur n'a pas retenu, point hors périmètre de la spec ou reliquat ;
jamais un écarté. `/pr push` le reporte au reste à faire avec sa ligne de pertinence ; de faible pertinence (cas
limite), il reste dans `final-review.md` : ni reste à faire ni issue.

Le rapport dans le chat donne chaque « à trancher » en deux lignes (pertinence, puis options et recommandation),
puis une ligne par point corrigé d'office (id, pertinence, coût, SHA), puis une ligne pour tous les cas limites
écartés (« Cas limites : C3, I5 — `final-review.md` »), que l'utilisateur peut reprendre (« corrige C3 ») ;
les autres écartés tiennent en une ligne de décompte avec renvoi au fichier. « Corrige tout » vaut « suis tes
recommandations ». Dans le doute entre deux
catégories, « à trancher », sauf cas limite établi.

**Gravité des reviews** (`/pr review` et `pr-reviewer`, `sdd-final-reviewer`, `frontend-reviewer`, audit
`impeccable`) : « bloquant »,
C ou I exigent un impact **données**, une probabilité **courant** avec un impact **cassé**, ou un écart à la demande
(fidélité, conformité, spec) ; sinon non-bloquant ou M. Le test de non-régression absent d'un correctif reste
bloquant ou I.
Courant × cassé n'y suffit qu'avec le défaut constaté (test, commande ou scénario lancé), sauf défaut qui ne se
lance pas (texte d'un skill, comportement d'un agent) ; seulement déduit du code, non-bloquant ou M.
Un impact **données** ou **cassé** au chemin non établi se remonte quand même : pertinence « non vérifié »,
non-bloquant ou M (`/pr review` : tout cas concret au déclencheur non établi, `confirme: false`, publié sous
« À vérifier »).
Le relecteur ne lance pas de reproduction pour l'occasion : il dit si le point est constaté ou déduit du code.
Lancer un test existant ou la vérification de sa grille reste permis, et constate le défaut qu'il montre.

## Grille qualité (plan, implémentation, review Opus)

Grille du projet (WORKFLOW.md, ou un AGENTS.md qui en tient une complète) si elle existe, sinon
`~/.claude/grille-qualite.md`, adaptée au langage et amendée par les conventions de l'`AGENTS.md` du projet.

## Excuses et réalité

| Excuse | Réalité |
|---|---|
| « Le contexte est frais, pas besoin de /clear » | Le `/clear` est exigé. On s'arrête et on le demande. |
| « Pas le temps, je fais une review courte » | Review complète, ou on dit que ce n'est pas prêt. |
| « Les tests DB échouent, c'est l'environnement » | Diagnostiquer (port, conteneur) et relancer jusqu'au vert. |
| « Haiku peut aussi juger la qualité » | Non : compilation et tests seulement. La qualité, c'est Opus à la fin. |
| « Petit écart pratique au plan, je le signale » | Pas d'écart. On amende la spec. |
| « Les tests passent, tout le plan est implémenté » | La convergence (5b) compare le code à la spec ; tant qu'elle ajoute des tâches, ce n'est pas fini. |
| « Une seule grosse PR, c'est plus simple » | Plus de ~15 fichiers hors tests, spec et plan : une PR par story ; une story seule sépare son socle et le retrait de l'ancienne structure. |
| « J'ai écrit la spec, je sais qu'elle tient fonctionnellement » | `ddd revue` la déroule parcours par parcours avant Plannotator, puis le plan. |
| « Le plan est clair, je le résume dans le chat » | Le plan passe par Plannotator, approuvé avant le `/clear`. |
| « Le code est court, je l'écris dans la phrase » | Tout code du plan va dans un bloc délimité, étiqueté avec son langage. |
| « La spec est courte, l'utilisateur la lira dans le chat » | La spec s'ouvre toujours dans Plannotator. |
| « Je pose d'abord mes questions dans le chat, une par une » | Non : elles vont dans la spec en blocs `:::question`, répondues dans Plannotator. |
| « Spec approuvée, je demande si je passe au plan » | Non : l'approbation déclenche l'étape 1b puis le plan. |
| « Approuvée, donc les annotations jointes ne comptent pas » | Si : elles s'appliquent à la spec avant d'écrire le plan. |
| « Fermé sans annotation, c'est approuvé » | Non : seul `"decision": "approved"` (bouton Approuver de `--gate`) vaut approbation. Une session fermée (`dismissed`) se rouvre ou se confirme dans le chat. |
| « La règle ne touche que ce champ » | Chercher ses usages dans le code et lister toute sa portée dans la spec. |
| « La nouvelle validation ne concerne que les nouvelles saisies » | Elle s'applique aussi aux données en base au prochain enregistrement : la spec dit ce qu'elles deviennent. |
| « La méthode était déjà longue avant moi » | La spec dit ce qu'elle devient (corrigée ou reportée au reste à faire). |
| « Les tests du plan passent, la tâche est finie » | Le contexte borné entier passe, et le rouge a été vu avant le code. |
| « Tests et code écrits d'un jet, c'est pareil » | Non : sans rouge constaté, le test ne prouve rien. |
| « Les retours de review sont dans le chat, ça suffit » | Ils vont dans `final-review.md` : le `/clear` les efface du chat. |
| « L'utilisateur a dit « corrige tout », j'applique chaque point » | Chaque point est vérifié puis trié ; « tout » = les recommandations, les écartés restent écartés. |
| « Je rapporte tous les points, l'utilisateur triera » | Je trie ; seuls les « à trancher » demandent sa lecture. |
| « Le correctif est facile, je le fais » | Facile ou non, un cas limite est écarté : le corriger, c'est la surqualité. |
| « Je demande si l'utilisateur veut une review » | Non : ponytail-review et Opus se lancent seuls à la fin du développement. |

## Signaux d'alarme

- Implémenter dans la session qui a écrit le plan.
- Écrire le plan sans avoir cherché les usages des symboles modifiés.
- Lancer en parallèle des tâches que le plan n'a pas marquées « parallélisable », ou sans worktree isolé.
