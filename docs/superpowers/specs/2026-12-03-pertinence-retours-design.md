# Pertinence des retours de review

## 1. Demande initiale

> **Pertinence des retours de review** (`feature`, « Tri des retours », et `/pr review`) : les bugs et les points
> hors périmètre trouvés sont souvent des cas limites trop pointus. Les corriger mène à la surqualité, et les
> correctifs retardent les nouvelles features. Chaque retour doit porter une évaluation courte de sa pertinence
> (probabilité, impact réel) : l'explication actuelle est trop verbeuse, le développeur ne la juge pas et accepte
> sans réfléchir.

Origine : point 13 de `docs/reste-a-faire.md`, *défaut ancien* du tri (aucune PR ne l'a introduit).

## Constat

- Le tri de `feature` (§ « Tri des retours ») classe à corriger / écarté / à trancher sur la **forme** du correctif
  (effet sur le comportement, nombre de façons de faire), jamais sur ce que vaut le point. Un cas limite au
  correctif facile est « à corriger » : corrigé d'office, l'utilisateur ne le voit qu'au décompte.
- Un « à trancher » s'écrit en 2-3 lignes (impact, options, recommandation) ; rien n'y dit si le cas arrive.
- `/pr review` n'a pas de tri : l'agent `pr-reviewer` publie chaque remarque avec un `texte` voulu exhaustif
  (l'auteur le passe à sa session Claude), sans rien qui dise si le cas vaut d'être traité.
- `/pr push` reporte au reste à faire les « points non retenus » de `final-review.md`, terme que rien ne définit :
  le tri dit d'un écarté « rien à faire », mais un cas limite non retenu peut devenir une ligne de plus au reste à
  faire, puis une issue proposée.

## Décisions

**Pertinence** (terme du glossaire) : une ligne, `Pertinence : <probabilité>, <impact>, correctif <coût> — <quand ça arrive>`.
- Probabilité : **courant** (un usage normal y passe), **rare** (cas réel mais peu fréquent), **théorique** (aucun
  usage réel connu n'y mène : entrée que le code ne reçoit pas, état que l'installation ne produit pas).
  Elle se juge dans le contexte du projet (utilisateurs, volume, environnement, entrées reçues : CLAUDE.md,
  AGENTS.md, README, spec) : un même chemin peut être courant dans une application publique et rare dans un outil
  interne à un seul utilisateur.
- Impact : **données** (perte, corruption, fuite, sécurité), **cassé** (une fonction ne marche plus), **gêne**
  (contournable, message faux, étape en plus), **cosmétique**.
- « Quand ça arrive » : le chemin concret qui y mène, établi dans le code comme le reste du tri. Un chemin non établi
  s'écrit « non vérifié » et se classe comme **rare**, sauf l'impact **données** : « à trancher » (un défaut grave mal
  tracé ne doit pas descendre seul). Remonter chaque soupçon à l'utilisateur coûterait plus que ce qu'il évite. Dans
  la ligne de pertinence, « non vérifié » tient lieu de probabilité ; « quand ça arrive » dit le chemin supposé et ce
  qui manque.
- Reproduction : elle ne change pas la classe ; un chemin établi qu'un usage normal emprunte suffit à **courant**.
  Elle ne compte que pour la gravité des reviews : courant × cassé n'y est bloquant (C ou I) que constaté (test,
  commande ou scénario lancé), sauf défaut qui ne se lance pas (texte d'un skill, comportement d'un agent).
  Un relecteur remonte quand même un impact **données** ou **cassé** au chemin non établi : pertinence « non vérifié »,
  non-bloquant (M).
- Nature sans probabilité (conformité à la demande, lisibilité, doc) : l'impact seul.
  (Review finale : ligne `Pertinence : <impact>, correctif <coût> — <où>` ; un faux positif n'a pas de ligne.)

**Faible pertinence** : les cases « cas limite » de la grille (« Retours non bloquants », plus bas), et la remarque
sans probabilité au correctif non trivial ou hors de ce que la branche touche. Jamais pour un impact **données**,
ni pour un écart de fidélité à la demande (copie de règle qui la contredit comprise).
Un **cas limite** est exactement un point de faible pertinence. Sa définition et le plafond de gravité vivent dans le
seul § « Tri des retours » de `feature` : agents, skills et glossaire y renvoient sans les recopier.

**Test absent non bloquant** : il prend la pertinence du défaut que le test attraperait. Le test de non-régression
d'un bug corrigé reste à part : bloquant, **courant** (le bug est arrivé), toujours « à corriger » quels que soient
l'impact et le coût.

**Tri** : un point de faible pertinence est **écarté « cas limite »**, même au correctif facile : ni corrigé ni
détaillé, avec sa ligne de pertinence dans `final-review.md`. Le rapport les liste tous en une ligne d'ids :
l'utilisateur peut le reprendre selon le problème soulevé (« corrige C3 »).

**Point non retenu** (`/pr push`, reste à faire) : un « à trancher » que l'utilisateur n'a pas retenu, un point
hors périmètre de la spec ou un reliquat ; jamais un écarté. Chacun porte sa ligne de pertinence, établie comme au
tri ; un point non retenu de faible pertinence ne va ni au reste à faire ni en issue : il reste dans
`final-review.md`. Même règle aux reliquats de `/pr merge` : un reliquat de faible pertinence n'est ni fait ni
reporté.

**Gravité plafonnée** : « bloquant » (`/pr review`) et C ou I (review Opus, `frontend-reviewer`) exigent un
impact **données**, une probabilité **courant** avec un impact **cassé**, ou un écart de fidélité ou de conformité à la
demande. Sinon, non-bloquant ou M. Le test de non-régression absent d'un correctif de bug reste bloquant.

### Retours non bloquants : quoi en faire

Aujourd'hui, un non-bloquant (M, `[non-bloquant]`) au correctif sans effet sur le comportement est « à corriger »,
donc corrigé d'office : c'est là que passe l'essentiel de la surqualité. La décision se lit dans une grille
probabilité × impact, et le **coût du correctif** départage les cases du milieu.

Coût : **trivial** (quelques lignes, ni branche ni test ajoutés), **petit** (une branche ou un test, un fichier),
**lourd** (garde ou mécanisme nouveau, plusieurs fichiers, tests à écrire).

| Probabilité ↓ / Impact → | données | cassé | gêne | cosmétique |
|---|---|---|---|---|
| **courant** | corriger | corriger | corriger si trivial ou petit, sinon à trancher | corriger si trivial, sinon cas limite |
| **rare** | corriger | corriger si trivial, sinon à trancher | cas limite | cas limite |
| **théorique** | à trancher | cas limite | cas limite | cas limite |

« Corriger » garde les conditions d'« à corriger » (défaut confirmé dans le code, « non vérifié » ne portant que
sur la probabilité ; sans effet sur le comportement, une seule façon) ;
le comportement visé est celui que veut la spec : le correctif d'un bug qui la rétablit reste « corriger » ;
sinon « à trancher ». **Surqualité** : corriger une case « cas limite », ou un correctif lourd hors des cases
« corriger ».

**Remarques sans probabilité** (lisibilité, grille qualité, doc, fréquentes chez `ponytail-review`) : corrigées si
le correctif est trivial et dans une fonction que la branche touche (section, pour un texte), sinon cas limite. Un
écart de fidélité ou de
conformité à la demande n'en fait pas partie : il suit les règles actuelles.

**Points corrigés d'office montrés** : le rapport du chat les liste après les corrections, une ligne chacun (id,
pertinence, coût, SHA), sous les « à trancher ».


**`/pr review`** : une remarque de faible pertinence est publiée en non-bloquant, ligne de pertinence en tête. Le
tri de `/pr comments` (sur sa propre PR comme sur celle d'un autre) l'écarte « cas limite » : il ne la corrige pas,
il propose une réponse qui cite sa pertinence.

**Rapport plus court** : dans le chat, chaque « à trancher » tient en deux lignes : sa pertinence, puis options et
recommandation. Le détail (preuve, correctif) reste dans `final-review.md`.

## 2. Portée de chaque règle

### R1 : chaque point trié porte sa pertinence

| Endroit | Devient |
|---|---|
| `global/skills/feature/SKILL.md`, § « Tri des retours » | définit la ligne, l'échelle et la faible pertinence ; chaque point de `final-review.md` (à corriger, écarté, à trancher) porte sa ligne ; grille probabilité × impact × coût, faible pertinence → écarté « cas limite », remarques sans probabilité ; dans le doute entre deux classes, toujours « à trancher », sauf faible pertinence établie |
| idem, étape 7 | « points non retenus » renvoie à la définition (§ « Tri des retours ») |
| idem, étape 5 | idem : les points non retenus reportés au reste à faire portent leur pertinence |
| idem, tableau « Excuses et réalité » | une ligne : « Le correctif est facile, je le fais » → faible pertinence, le tri l'écarte |
| `global/agents/feedback-triager.md` | tableau de classement et colonne de réponse : la pertinence de chaque point, modes `retours` et `reliquats` ; en `reliquats`, une 3e classe « cas limite » (ni fait ni reporté) |
| `global/skills/pr/merge.md`, étape 1 | reliquat de faible pertinence : ni fait ni reporté, compté au rapport |
| `global/skills/pr/comments.md`, étape 2 | sa copie des critères de tri reçoit la pertinence ; un retour de faible pertinence (humain, sa propre review, Sonar) est écarté « cas limite », non corrigé, avec sa réponse proposée qui cite la pertinence ; phrase de plus de 400 caractères découpée (§7) |
| `global/skills/pr/recette.md`, étape 4 | inchangée, parce qu'elle renvoie au tri de `feature` |
| `global/skills/bugfix/SKILL.md`, étape 8 | trie comme `feature`, son rapport renvoie à celui du § « Tri des retours » ; le test de non-régression du bug corrigé n'est jamais un cas limite (le bug est arrivé) |
| `global/agents/sdd-final-reviewer.md` | §3 : plafond de gravité (C/I exigent courant avec cassé, données, ou écart de fidélité) ; la pertinence elle-même reste établie par le tri |
| `global/agents/frontend-reviewer.md` | § « Gravité » : même plafond (ajouté en review, M4) |
| `ponytail-review`, `pr-risk`, `code-review` | inchangés (plugins) : le tri établit la pertinence de leurs points |
| `global/skills/pr/push.md`, étape 2 | point non retenu (défini dans `feature`) reporté avec sa pertinence ; faible pertinence → ni reste à faire ni issue |
| `docs/domaine.md` | lignes Pertinence, Cas limite (= faible pertinence), Surqualité, Tri des retours (déjà écrites par `ddd`), Point non retenu ; échelle reprise |

### R2 : chaque remarque de `/pr review` porte sa pertinence

| Endroit | Devient |
|---|---|
| `global/agents/pr-reviewer.md`, § « Réponse » | `texte` commence par la ligne de pertinence ; le reste reste exhaustif ; « bloquant » exige courant, données ou écart de conformité |
| `global/skills/pr/review.md`, étape 2 | sa copie du format de `texte` reçoit la ligne ; plafond de gravité (`sdd-final-reviewer` lit ses gravités ici) ; la règle « test absent » d'un correctif de bug reste bloquante |
| idem, étape 4 | la ligne de pertinence suit le préfixe de gravité ; `humanizer-writer` la garde telle quelle |
| idem, étape 5 | inchangée : toute remarque est publiée |

Ce qui n'est plus lu : rien, la règle ajoute une ligne sans retirer de lecture.

## 3. Données existantes

Les `final-review.md` déjà écrits n'ont pas de pertinence : laissés tels quels. Un « corrige tout » sur l'un d'eux
suit ses recommandations écrites.

## 4. Critères d'acceptation

**P1 (seule story)** : le développeur juge chaque retour en une ligne.
1. Le § « Tri des retours » définit la ligne de pertinence, ses deux échelles et la faible pertinence.
2. Un point de faible pertinence est écarté « cas limite » ; un impact **données** ou un écart de
   fidélité n'est jamais de faible pertinence, même **théorique**.
3. Cas combiné : point **théorique** au correctif facile → écarté « cas limite », non corrigé.
4. Cas combiné : point **théorique** à impact **données** → pas de faible pertinence, trié comme avant.
5. Gravité : un point **rare**, impact **cassé** → au plus non-bloquant ou M ; un écart de fidélité reste au moins I.
   Un point **courant**, impact **cosmétique** → au plus non-bloquant ou M.
6. Cas combiné : test de non-régression absent d'un correctif de bug → reste bloquant, pertinence **courant**,
   « à corriger » même pour un bug cosmétique au test non trivial.
7. `feedback-triager` rend la pertinence de chaque point (deux modes) ; `comments.md` écarte un retour de faible
   pertinence avec une réponse proposée, même sur sa propre PR.
8. Point non retenu de faible pertinence : ni reste à faire ni issue à `/pr push` ; reliquat de faible pertinence :
   ni fait ni reporté à `/pr merge`.
9. `pr-reviewer` commence chaque `texte` par la ligne ; `review.md` dit que `humanizer-writer` la garde.
10. Le rapport du chat donne deux lignes par « à trancher », puis une ligne par point corrigé d'office (id,
    pertinence, coût, SHA).
11. Grille : **rare × cassé** au correctif lourd → à trancher ; **courant × cosmétique** non trivial → cas limite ;
    **théorique × données** → à trancher.
12. Remarque de lisibilité triviale dans une fonction touchée → corrigée ; hors fonction touchée → cas limite.
13. Chemin « non vérifié » : classé comme **rare** (cassé trivial → corrigé, gêne → cas limite), sauf impact
    **données** → à trancher.
14. Point **courant** au chemin établi sans reproduction lancée → reste **courant** dans le tri ; en review,
    courant × cassé seulement déduit du code → non-bloquant ou M ; le relecteur ne lance pas de reproduction.

## 5. Filet sur l'existant

Fichiers Markdown de règles : pas de test de comportement. `tests/test_skills.sh` vérifie déjà leurs liens et leurs
plafonds ; le plan ajoute un `assert_contains` par phrase dont dépend la règle (échelle, faible pertinence,
exception données et fidélité, ligne en tête du `texte`).

## 6. Origine

- Point 13 du reste à faire : *défaut ancien* du tri de `feature` et de `/pr review`.
- Hors périmètre : la sortie des plugins `ponytail-review`, `pr-risk` et `code-review` (non modifiables ici).

## 7. Dette du code touché

Sections modifiées, pas du code. § « Tri des retours » : 17 lignes, sans écart.

`comments.md` étape 2 : la phrase de plus de 400 caractères du tri, que l'ajout allonge, est *corrigée dans cette
PR* (découpée, sans effet sur le sens).
