# Feature : tri

## Tri des retours (review, recette, commentaires)

L'utilisateur ne lit que ce qui demande son avis. Avant de rapporter, chaque point est vérifié dans le code (esprit
`superpowers:receiving-code-review` : la review peut se tromper), reçoit sa pertinence, puis est classé dans
`final-review.md`.

**Pertinence** : une ligne par point,
`Pertinence : <probabilité>, <impact>, correctif <coût> — <quand ça arrive>`.
- Probabilité : **courant** (un usage normal y passe), **rare** (cas réel mais peu fréquent),
  **théorique** (aucun usage réel connu n'y mène : entrée que le code ne reçoit pas, état que l'installation ne
  produit pas).
- Impact : **données** (perte, saisie non enregistrée comprise, corruption, fuite, sécurité), **cassé** (une fonction ne
  marche plus), **gêne** (contournable, message faux, étape en plus), **cosmétique**.
- Coût : **trivial** (quelques lignes, ni branche ni test ajoutés), **petit** (une branche ou un test, un
  fichier), **lourd** (garde ou mécanisme nouveau, plusieurs fichiers, tests à écrire).
- « Quand ça arrive » : le chemin concret, établi dans le code ; sinon « non vérifié », classé comme **rare**, sauf
  l'impact **données** : « à trancher » (un défaut grave mal tracé ne descend pas seul). Dans la ligne de pertinence,
  « non vérifié » tient lieu de probabilité ; « quand ça arrive » dit le chemin supposé et ce qui manque.
  Un chemin n'est établi qu'avec le gabarit ou la fonction lus en entier : un extrait coupe un `@if` ou une garde.
  Un code qui le permet ne suffit pas : la probabilité se juge dans le contexte du projet (utilisateurs, organisation
  réelle, volume, environnement, entrées reçues : CLAUDE.md, AGENTS.md, README, spec) ; un même chemin peut être
  courant dans une application publique et rare dans un outil interne à un seul utilisateur.
- Reproduction : elle ne change pas la classe ; un chemin établi qu'un usage normal emprunte suffit à **courant**.
  Elle ne compte que pour la gravité des reviews (ci-dessous).
- Test absent : la pertinence du défaut qu'il attraperait. Le test de non-régression absent d'un bug corrigé est
  **courant** (le bug est arrivé), toujours « à corriger » quels que soient l'impact et le coût, jamais un cas limite.

| Probabilité ↓ / Impact → | données | cassé | gêne | cosmétique |
|---|---|---|---|---|
| **courant** | corriger | corriger | corriger si trivial ou petit, sinon à trancher | cas limite |
| **rare** | corriger | corriger si trivial, sinon à trancher | cas limite | cas limite |
| **théorique** | à trancher | cas limite | cas limite | cas limite |

Remarque sans probabilité : un écart à la grille qualité se corrige si le correctif est
trivial et dans une fonction que la branche touche (section, pour un texte), sinon cas limite ;
toute autre remarque (lisibilité, formulation, doc) est un cas limite, même au correctif trivial.
Un écart de fidélité (copie de règle qui la contredit comprise) ou de conformité à la
demande n'est jamais un cas limite : il suit les règles des reviews.
Pour ces deux sortes de point, la ligne de pertinence ne donne que l'impact et le coût
(`Pertinence : <impact>, correctif <coût> — <où>`) ; un faux positif n'a pas de ligne.
Corriger un cas limite, ou faire un correctif lourd hors des cases « corriger », c'est la surqualité.

**Cas limite** : case « cas limite » de la grille, ou remarque sans probabilité que la règle ci-dessus n'envoie pas
en correction. Jamais un impact **données**.
Jamais non plus un point cosmétique qui viole une règle écrite du projet.
Jamais non plus un commentaire que la branche a rendu faux : il se corrige, même hors des fonctions qu'elle touche.
Un passage de la doc du projet (AGENTS.md, README, glossaire) que la branche a rendu faux suit la même règle.
Jamais non plus une régression **courante** ou **rare** que la spec ne demande pas : si le même chemin marchait dans
`git show origin/<base>:<fichier>`, le point est « à corriger » (case « corriger », ou correctif trivial ou petit) ou
« à trancher » (lourd hors case « corriger », ou condition de « À corriger » non remplie), même si sa case dit autre
chose. Une régression **théorique** suit la grille.
Seule définition : agents et skills y renvoient sans la recopier.

- **À corriger** : case « corriger » ou écart de fidélité ou de conformité, ou point cosmétique qui viole une règle
  écrite du projet (correctif trivial ou petit), ou régression que « Cas limite » y classe, ou commentaire ou
  passage de doc que la branche a rendu faux, défaut confirmé dans le code (« non vérifié » ne porte que sur la
  probabilité), correctif sans effet sur le comportement voulu par la spec ni sur la portée, une seule façon
  raisonnable de faire. Corrigé d'office,
  un commit par point ou groupe cohérent, SHA reporté. La session corrige elle-même, ce que l'utilisateur retient
  compris ; aux étapes 6 et 7 de `feature`, un correctif **lourd** devient une tâche ajoutée au plan, confiée à un
  `sdd-implementer` (`execution.md`, étape 4, contrôle compris). Titrée `### Task <N> : …` à la suite de la
  numérotation, elle a sa ligne dans la table de traçabilité (l'id du point à la place du § s'il n'en a pas). Ensuite,
  vérification (étape 5) et scénarios touchés de la recette, comme après tout correctif (`reviews.md`, étape 7).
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
  lourd, ou régression que « Cas limite » y classe. Sa ligne de pertinence, puis une ligne : options, recommandation.

**Point non retenu** : « à trancher » que l'utilisateur n'a pas retenu, point hors périmètre de la spec ou reliquat ;
jamais un écarté, sauf si l'utilisateur demande de le reporter (noté « reporté à la demande de l'utilisateur » dans
`final-review.md`). `/pr push` le reporte au reste à faire avec sa ligne de pertinence si « Report » le retient ; sinon
il reste dans `final-review.md` : ni reste à faire ni issue.

**Report** : seuls vont au reste à faire ou en issue
- un impact **données** courant, rare ou « non vérifié » ;
- un problème **courant** d'impact **cassé** ou **gêne**, ressenti par l'utilisateur du projet ;
- une régression courante ou rare que la spec ne demande pas ;
- au reste à faire seulement, sans issue : une évolution fonctionnelle que la spec met hors périmètre (projet sans
  reste à faire : citée au rapport) ;
- un point que l'utilisateur demande lui-même de reporter.

Tout le reste n'est ni reporté ni proposé : dette sans effet pour l'utilisateur (fichier ou méthode trop longs, code ou
colonne morts, nommage, copie), garde qui ne protège que d'une telle dette, lenteur que personne ne ressent, cas rare
ou théorique. Le rapport en donne le nombre, en une ligne. Seule définition : les autres skills et agents y renvoient.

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

## Excuses et réalité

| Excuse | Réalité |
|---|---|
| « L'utilisateur a dit « corrige tout », j'applique chaque point » | Chaque point est vérifié puis trié ; « tout » = les recommandations, les écartés restent écartés. |
| « Je rapporte tous les points, l'utilisateur triera » | Je trie ; seuls les « à trancher » demandent sa lecture. |
| « Le correctif est facile, je le fais » | Facile ou non, un cas limite est écarté : le corriger, c'est la surqualité. |
