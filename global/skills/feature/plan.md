# Feature : plan

## Étape 2 — Plan

`superpowers:writing-plans`, **fidèle à la spec** : aucun écart de signature, de champ d'API ni de code d'erreur. Table
de traçabilité obligatoire (ci-dessous), avec les usages vérifiés à l'étape 1b ; chaque tâche cite les § de spec qu'elle
implémente (« — » pour la tâche de mise à jour de la doc, voir **Plan**). Tâches sans fichier commun ni dépendance entre
elles → regroupées en lot marqué « parallélisable », avec la liste des fichiers de chacune. Tâche qui touche à la
concurrence, à une migration de données ou à un état partagé entre plusieurs écrans → ligne
`**Modèle :** Opus — <raison>` sous son titre : `task-brief` la recopie dans le brief, où le contrôleur la lit avant de
lancer l'implémenteur. Le code du plan respecte la grille qualité (`~/.claude/grille-qualite.md`). Un plan qui écrit un
parseur (markdown, JQL, sortie de commande) liste dans ses tests les entrées hostiles : ligne sans le séparateur
attendu, titre sur plusieurs lignes, bloc de code contenant le marqueur de section, entrée vide. Un fichier que le plan
amène à moins de 20 lignes d'un seuil de la grille (200 lignes ; fichier de test ou de fixtures, script shell et
fichier déjà au-delà avant la branche exclus) : le plan liste dès le départ les fonctions qui en sortent et leur
module, avec la logique de décision (règles,
enchaînement d'étapes dont l'exécution des commandes est passée en paramètre, pour la tester sans les lancer) dans un
module testable dès la tâche qui l'écrit. Application native sans navigateur (fenêtre de l'utilisateur, pas de
Playwright) : un sous-agent ne peut pas jouer sa recette, le plan prévoit donc le substitut (vérificateur de l'app,
commande shell sur les données) et marque la recette visuelle « à faire par l'utilisateur ». Découpage en PR
(ci-dessous) écrit en tête du plan, avant la table de traçabilité. Si la spec tient mal face au code, proposer d'amender
la spec. Plan commité **sur la branche `feat/…`** (il fait partie de la PR). Ses commandes de commit écrivent
`Co-Authored-By: <modèle de l'implémenteur>`, jamais un modèle figé. Les tâches gardent le titre `### Task <N> : …`, N
entier (ni `C1`, ni « Tâche »), même dans un plan rédigé en français : le script `task-brief` ne reconnaît que ce motif,
et une tâche titrée autrement passe sans erreur dans le brief de la précédente. Puis validation fonctionnelle du plan
(relire `conception.md`, « Validation fonctionnelle », avant de la lancer), puis relecture du plan dans Plannotator
(`plannotator-annotate` avec les arguments `<fichier du plan> --gate --json`, mode approbation) : appliquer chaque
annotation, commiter, rouvrir jusqu'à l'approbation

## Étape 3 — `/clear`

Plan approuvé dans Plannotator, écrit dans cette session (ou session déjà utilisée) → **s'arrêter** et demander
`/clear`, en donnant la commande de relance prête à copier : `/feature implémente @<chemin du plan>`. Ne jamais
enchaîner

## Rédaction du plan

**Plan** — une table de traçabilité en tête : chaque exigence de la spec (§) → tâche → test qui la prouve ; pour chaque
fichier touché, les usages trouvés à l'étape 1b, ce qu'ils deviennent et le test qui fige ce qu'il garde inchangé, sinon
la caractérisation à ajouter au §5. Une exigence sans test, ou une tâche sans exigence (hors correctif lourd de
`tri.md`), est un défaut du plan. Les tests
du plan couvrent les cas combinés des critères d'acceptation. Un test affirme le critère tel que la spec l'écrit, sans
en garder une partie : un cas « sur A et sur B » a un cas pour A et un pour B ; un cas combiné (« invalide et trop long
») a son propre test, ou un jeu de données par combinaison ; « octet pour octet » compare la sortie entière, après avoir
figé toute donnée tirée au hasard. Un test cité comme preuve d'un critère, ou comme caractérisation avant un refactor,
échoue quand on retire le code qu'il couvre (garde, branche, branchement d'un geste à son effet) : le plan relit chaque
test contre le code qu'il couvre (code existant pour une caractérisation, code du plan pour un critère). Un critère
« geste → effet » se teste depuis l'écran ou le point d'entrée réel : un composant au callback vide reste vert sans le
branchement. Chaque refus que le code du plan pose ou déplace
d'une couche à l'autre (garde de type, `?? throw`, valeur inconnue → 422) a son test dans la même tâche, même s'il
reprend un refus existant. Un test d'un refus que le plan retire passe par le composant réel qui le jugeait (vraie base
pour une lecture) : si le refus dépendait d'un paramètre que le plan supprime, une doublure ne peut plus reproduire ce
refus, et le test reste vert même quand le composant réel refuse encore. Un retrait visible exigé par la spec (par
exemple champ, texte, route) a un test qui échoue tant que l'élément est là ; un retrait sans effet visible (par exemple
code mort) n'a pas de test propre, sans que ce soit un défaut du plan ; la tâche qui ne fait que ce retrait l'écrit :
« rouge attendu : aucun (retrait sans effet visible) ». Un test existant que le plan rend faux est nommé dans la tâche
qui le casse. Une valeur par défaut ou un repli retiré peut laisser vert un test qui s'appuyait dessus (attendu `null`
ou vide) : le plan cherche ces tests et les nomme, à réécrire ou à supprimer,
dans la tâche qui fait le retrait. Un test ajouté à
un fichier de test existant ne redéclare aucun nom de premier niveau de ce fichier (constante, fonction, import, classe)
: le plan relit ces noms et renomme l'ajout. Une redéclaration casse à l'exécution (JS) ou écrase l'ancien test sans
erreur (bash, Python). Une tâche dont le test vise un symbole encore absent l'écrit : « rouge attendu : échec de
compilation ». Une tâche dont un test ne contient que des assertions négatives l'écrit : « rouge attendu : par mutation
(<code à casser>) ». Exception, le test d'un retrait encore à faire : il est rouge tant que l'élément est là, son rouge
se prend avant le code, sans mutation. Retrait déjà fait (tâche de convergence) : « rouge attendu : par mutation
(remettre <élément>, gabarit compris) ». Résultat qui peut venir de plusieurs sources (paramètre, réglage, défaut) : le
test donne à chacune une valeur différente, sinon il reste vert quand le code lit la mauvaise.
Le plan d'un changement de règle métier, de route, de contrat d'API, de schéma ou de tout autre
comportement que la doc décrit a sa tâche de mise à jour de la doc du projet (AGENTS.md, README, glossaire…). Elle met à
jour chaque passage que le changement rend obsolète, trouvé par le grep des termes retirés et par la relecture des
passages qui décrivent le comportement changé (une phrase peut devenir fausse sans qu'aucun terme soit retiré), et cite
ces passages (`fichier` + phrase). En PR multiples, la doc d'une PR ne décrit au présent que ce que cette PR et les
précédentes livrent : une règle d'une story suivante va à la tâche de doc de sa PR. Exception : le glossaire, commité
avec la spec (étape 1b), garde les termes et invariants de toutes les stories. La tâche de doc ne s'ajoute pas au moment
de la PR. Elle figure dans la table avec « — » à la place du §, sans être un défaut du plan, et ferme chaque story
concernée (le socle, pour un changement dans les tâches communes) : la convergence (5b) la vérifie comme les autres
lignes, le grep des termes retirés et la relecture de la doc contre le code tenant lieu de test. Elle l'écrit : « rouge
attendu : aucun (doc) », que le brief de l'implémenteur et celui du contrôle recopient. Les tâches s'enchaînent dans cet
ordre, un commit chacune : tests de caractérisation (§5), refacto sans changement de comportement (écarts *corrigés* du
§7), puis la feature. Tout code du plan (classe, test, commande, extrait de configuration) est présenté dans un bloc de
code délimité par ```` ``` ```` et étiqueté avec son langage (`kotlin`, `typescript`, `php`, `sql`, `bash`, `yaml`…),
jamais en ligne dans la prose ni dans un bloc sans langage ; le chemin du fichier précède le bloc.

## Plusieurs PR

**Découpage en PR** — le plan regroupe ses tâches par story, dans l'ordre des priorités, après les tâches communes
(caractérisation, refacto, socle partagé). Il estime les fichiers touchés hors tests, spec et plan : plus de ~15 → une
PR par story, sinon une seule PR. Une story seule au-delà de ~15 se découpe aussi, en stories techniques sans effet
visible : le socle (structure ajoutée, double écriture, lecteurs) avant la story, le retrait de l'ancienne structure
(DROP de colonnes ou de tables, fin des écritures de transition) après elle ; chacune a sa PR, est titrée « Story
technique : … » et se marque « livrée » comme une story. En PR multiples, la première porte spec, plan, tâches communes
et P1. Une story qui ne compile ou ne se teste pas sans la suivante est mal découpée : la fusionner avec elle.

## Excuses et réalité

| Excuse | Réalité |
|---|---|
| « Le contexte est frais, pas besoin de /clear » | Le `/clear` est exigé. On s'arrête et on le demande. |
| « Une seule grosse PR, c'est plus simple » | Plus de ~15 fichiers hors tests, spec et plan : une PR par story ; une story seule sépare son socle et le retrait de l'ancienne structure. |
| « Le plan est clair, je le résume dans le chat » | Le plan passe par Plannotator, approuvé avant le `/clear`. |
| « Le code est court, je l'écris dans la phrase » | Tout code du plan va dans un bloc délimité, étiqueté avec son langage. |

## Signaux d'alarme

- Implémenter dans la session qui a écrit le plan.
- Écrire le plan sans avoir cherché les usages des symboles modifiés.
