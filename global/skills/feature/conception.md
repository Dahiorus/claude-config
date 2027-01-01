# Feature : conception

## Étape 1 — Conception

Feature multi-couches : avant les questions, 2-3 agents `Explore` en parallèle, lancés avec `model: "haiku"` (angles
distincts : features voisines, flux de données entre couches, tests existants), chacun rend 5-10 fichiers clés à lire.
Puis skill `ddd` (analyse) sur la demande, avec les fichiers clés rendus par les `Explore` : la spec reprend son
langage, ses contextes bornés et ses questions. Puis `superpowers:brainstorming` → spec dans le dossier de specs que
fixent les consignes du projet (à défaut `docs/superpowers/specs/`), avec les sections de fidélité (ci-dessous), passée
à la validation fonctionnelle (ci-dessous), puis **toujours** ouverte dans Plannotator (`plannotator-annotate` avec les
arguments `<fichier de la spec> --gate --json`, mode approbation) : appliquer chaque annotation, rouvrir jusqu'à
l'approbation. Les questions de clarification du brainstorming ne se posent pas dans le chat : la spec est rédigée tout
de suite, chaque point que seul l'utilisateur peut trancher y devient un bloc `:::question` à l'endroit qu'il touche,
avec contexte, choix et `Recommended:` (syntaxe et règles : skill `plannotator`, § « Asking the reviewer questions »),
qui recopie le libellé entier d'un choix, jamais sa lettre.
Les réponses reviennent en tête du retour : remplacer chaque bloc par la décision en prose, adapter la spec, rouvrir ;
une question `Skipped` garde son bloc au tour suivant. Une affirmation de la spec sur le comportement d'un outil ou d'un
code existant (cause d'un échec, sortie d'une commande) se rejoue avant d'être écrite, jamais de mémoire

## Étape 1b — Passage au plan

Dès `"decision": "approved"`, **sans demander** : (a) relire les annotations et les réponses aux questions jointes à
l'approbation, appliquer chacune à la spec (aucun bloc `:::question` ni renvoi à une question (« 3e question ») ne reste
: une question non répondue prend la recommandation, notée comme telle) et commiter
sur la branche `feat/<sujet>` (absente : la créer ici, depuis la branche principale à jour du distant), avec le
glossaire mis à jour par `ddd` ;
une annotation qui change le comportement ou la portée → rouvrir Plannotator (`--gate`) ; (b) vérifier chaque
fichier de la section « Portée » : il existe, la signature ou le champ cité correspond au code actuel ; (c) chercher
dans tout le dépôt (grep, LSP) les usages de chaque symbole, route, champ ou concept modifié (liste fermée changée
(étendue, réduite, renommée) : codes, listes copiées, mais aussi messages d'erreur et traductions écrits pour l'ancienne
liste, par grep de l'ancienne valeur), puis les appelants de chaque méthode qui relaie une signature changée, jusqu'au
point d'entrée (`incomingCalls` répété) : un usage absent de « Portée » → amender la spec et rouvrir Plannotator, sinon
le noter pour le plan. Tout est cohérent → étape 2 dans la foulée. La spec change un contrat partagé avec un autre dépôt
(API, format d'échange ; dépôt lié cité par AGENTS.md, CLAUDE.md ou la mémoire) → prévenir sa session avec le skill
`notify` : ce qui change et le chemin absolu de la spec

## Rédaction de la spec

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
4. **Critères d'acceptation**, groupés par **user story** priorisée (P1, P2…) : chaque story est un parcours utilisateur
   livrable, testable et démontrable seule, P1 étant le plus petit incrément utile. Chacune dit ce que voit
   l'utilisateur tant que la suivante n'est pas livrée (écran visible, masqué, désactivé). Une seule story suffit quand
   la demande ne se découpe pas. Pour chacune : cas nominaux, refus, et **cas combinés** (deux champs en erreur
   ensemble, deux règles qui se croisent, statut × état des données). Étape de skill décrite en puces de cas : lister
   d'abord chaque combinaison des états qu'elle croise (PR fermée ou non × dépôt qui supprime ou non…), puis écrire les
   puces. Valeur remplie après une lecture asynchrone : dire ce que montre le champ pendant la lecture, après un échec
   et quand la source change.
5. **Filet sur l'existant** : pour chaque fichier modifié dont le comportement actuel n'est couvert par aucun test,
   les tests de caractérisation à écrire **avant** de le modifier (comportement actuel figé, vert sur `main`), pour
   qu'une régression sur ce qui ne devait pas changer se voie. Le plan en fait sa première tâche. La spec n'écrit
   « déjà couvert » qu'après mutation du code visé, un test rougissant à chaque fois (corps envoyé : champ par champ).
   La mutation se défait par l'édition inverse, comme à l'étape 4 d'`execution.md`.
6. **Origine** : chaque point traité (repris du reste à faire, d'une recette, d'une review) et chaque point laissé
   « hors périmètre » porte son origine : *régression* introduite par une PR (la citer), *défaut ancien* découvert,
   ou *hors périmètre* d'une spec (la citer). Le reste à faire reprend cette origine.
7. **Dette du code touché** : pour chaque méthode que la feature modifie, ses écarts à la grille qualité (longueur,
   dépendances du constructeur, absence de tests…), relevés en même temps que la portée. Chaque écart reçoit une
   décision dans Plannotator : *corrigé dans cette PR* ou *laissé* (ni reste à faire ni issue, sauf si « Report » de
   `tri.md` le retient). Seulement les méthodes
   modifiées, jamais le fichier entier. Un écart que règle une extraction dans la fonction touchée, sans effet sur la
   spec, est proposé *corrigé dans cette PR* par défaut.

## Contrôle avant Plannotator

**Validation fonctionnelle** — avant la première ouverture dans Plannotator de la spec, puis du plan : skill `ddd`
en mode `revue` sur le document (`revue spec <spec>`, `revue plan <plan> <spec>`), sans l'avis de l'auteur. Pour une
spec, le contrôle YAGNI s'y ajoute : l'agent `spec-yagni-checker` (**Sonnet**, modèle passé explicitement), avec le
chemin de la spec et la racine du dépôt pour seule entrée, part en arrière-plan seul dans son message, puis
`ddd revue spec` au message suivant. Les deux tournent en même temps ; aucun écart ne s'applique avant le retour
des deux. Un plan n'y passe pas. Les « à corriger » de `ddd revue` et, pour une spec, du contrôle YAGNI
s'appliquent avant l'ouverture, leurs « à trancher » deviennent des blocs `:::question` à l'endroit qu'ils touchent.
Plan déjà commité : ces corrections ont leur propre commit, avant l'ouverture, car il peut être
approuvé sans annotation.
Un point relevé par les deux donne une seule correction ou un seul bloc ; un « à trancher » posé sur un passage
qu'un « à corriger » de l'autre réécrit porte sur le texte corrigé. Le rapport du contrôle YAGNI reste dans la
conversation, comme celui de `ddd revue`. Les réouvertures suivantes ne les relancent pas, sauf si les annotations
changent le comportement ou la portée. Pour une spec, avant d'appliquer les « à corriger », l'auteur compare
d'abord la paraphrase qui ouvre le rapport de `ddd revue` (« Ce que la spec propose », « L'existant selon la
spec ») au § « Demande initiale » et à son intention : un écart dû à une formulation fait réécrire le passage qui a
égaré la revue, comme un « à corriger » ; un
comportement que la spec n'a pas tranché devient un bloc `:::question` à l'endroit qu'il touche.
`ddd revue` n'est pas relancée après cette réécriture. La paraphrase ne s'ouvre pas dans Plannotator.

## Excuses et réalité

| Excuse | Réalité |
|---|---|
| « J'ai écrit la spec, je sais qu'elle tient fonctionnellement » | `ddd revue` la déroule parcours par parcours avant Plannotator, puis le plan. |
| « La spec est courte, l'utilisateur la lira dans le chat » | La spec s'ouvre toujours dans Plannotator. |
| « Je pose d'abord mes questions dans le chat, une par une » | Non : elles vont dans la spec en blocs `:::question`, répondues dans Plannotator. |
| « Spec approuvée, je demande si je passe au plan » | Non : l'approbation déclenche l'étape 1b puis le plan. |
| « Approuvée, donc les annotations jointes ne comptent pas » | Si : elles s'appliquent à la spec avant d'écrire le plan. |
| « Fermé sans annotation, c'est approuvé » | Non : seul `"decision": "approved"` (bouton Approuver de `--gate`) vaut approbation. Une session fermée (`dismissed`) se rouvre ou se confirme dans le chat. |
| « La règle ne touche que ce champ » | Chercher ses usages dans le code et lister toute sa portée dans la spec. |
| « La nouvelle validation ne concerne que les nouvelles saisies » | Elle s'applique aussi aux données en base au prochain enregistrement : la spec dit ce qu'elles deviennent. |
| « La méthode était déjà longue avant moi » | La spec dit ce qu'elle devient (corrigée ou laissée). |
