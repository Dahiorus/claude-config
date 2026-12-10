# Vérifier la plage d'une correction proposée avant de la publier

## But

`/pr review` publie une remarque avec un bloc ` ```suggestion ` qui remplace toute la plage (`start_line` à
`line`) du fichier. Quand le bloc ne recouvre pas exactement sa plage, l'auteur de la PR qui clique « Commit
suggestion » supprime ou duplique une ligne sans le voir. Deux phrases de consigne (`review.md`, `pr-reviewer.md`)
n'ont pas empêché la récidive : un script retire désormais toute correction proposée dont la plage ne tient pas,
avant la publication.

## 1. Demande initiale

`/feature commence le point 35 de la todo list`, point repris de `docs/reste-a-faire.md` (Corrections) :

> **Plage des suggestions multi-lignes de `/pr review` non vérifiée** (`global/skills/pr/review.md` l. 75-76 et
> 95-99, `global/agents/pr-reviewer.md` l. 62) : un bloc `suggestion` de `start_line` à `line` a été publié sans la
> première ligne de sa plage ; appliqué, il supprimait une ligne de spec. Deuxième récidive malgré les deux phrases.
> Garde attendue (script ou étape de `review.md`, avant `gh api`) : comparer la première et la dernière ligne de la
> suggestion à `sed -n '<start>,<line>p'` du fichier de la PR, et refuser la suggestion en cas d'écart (la passer
> dans le texte). Une fois la garde en place, réduire la phrase de `pr-reviewer.md` à un renvoi. Pertinence :
> utile, risque de perte de ligne chez l'auteur, correctif petit. (MtgCollection PR 200, `/notify`)

Vocabulaire : contexte « Relecture de PR » de `docs/domaine.md` (Remarque, Correction proposée, **Plage**, ajoutée
par l'analyse `ddd`). L'incident n'a pas été vu : « publié sans la première ligne de sa plage » peut être une plage
décalée d'une ligne ou un bloc qui a oublié une ligne. La règle couvre les deux.

## Le défaut

GitHub remplace toutes les lignes de la plage par le bloc. Deux erreurs donnent le même dégât :

- **plage décalée** : `startLine` pointe une ligne trop tôt, le bloc est juste → la ligne d'avant disparaît ;
- **ligne oubliée** : la plage est juste, le bloc saute sa première ligne inchangée → elle disparaît.

Comparer la première et la dernière ligne du bloc à celles de la plage (piste de la demande) attrape les deux, mais
refuse aussi une correction juste qui réécrit sa première ou sa dernière ligne, cas courant (renommer une variable
sur la ligne visée).

Décision : **bords ancrés**. Toute correction proposée porte `startLine` et commence et finit par une ligne
inchangée : la plage s'étend d'une ligne de chaque côté de ce qui change. Le script exige que la première ligne du
bloc soit la ligne `startLine` du fichier et la dernière la ligne `line`. Il attrape la plage décalée et la ligne
oubliée, sans refuser une correction juste. Limite : pas de correction proposée quand la ligne à changer est la
première ou la dernière du fichier ou du hunk (pas d'ancre) ; le code reste dans `texte`. Écartés : recopier le
texte remplacé dans un champ `remplace` (n'attrape pas la ligne oubliée) et les bords bruts de la demande (refusent
toute correction qui réécrit une extrémité). Autre limite : une plage décalée passe encore si la ligne d'avant a le
même texte que le vrai bord (deux `}` de suite) ; toute comparaison de texte l'a.

## Règles

**R1 — Bords ancrés (`pr-reviewer.md`).** Une remarque rend une `suggestion` seulement avec `startLine` < `line`,
et la première et la dernière ligne du bloc recopient telles quelles les lignes `startLine` et `line` du fichier,
inchangées. Les autres conditions actuelles restent (`RIGHT`, `inDiff`, un même hunk pour toute la plage,
remplacement suffisant seul, colonnes du projet).

**R2 — Script `global/skills/pr/suggestions.sh <remarques.json> <sha>`.** Lancé dans l'arbre de la PR. Il lit la
liste JSON de l'agent et, pour chaque remarque qui a une `suggestion`, lit le fichier `path` au commit `<sha>`
(`git show <sha>:<path>`). Il garde la correction proposée si `startLine` existe, `startLine` < `line`, `line` ne
dépasse pas le fichier, le bloc a au moins deux lignes (décision de review, I1 : un bloc d'une ligne dont les deux
bords sont la même ligne du fichier remplacerait toute la plage par une ligne), la première ligne du bloc égale la
ligne `startLine` et la dernière égale la ligne `line` (égalité à l'octet près ; le bloc se découpe sur chaque retour
à la ligne, un retour final y compte comme une dernière ligne vide, donc comme un dernier bord différent — décision
de relecture du plan). Sinon il retire `suggestion`
de la remarque, écrit
`<path>:<line> : <raison>` sur stderr, et la remarque garde tout le reste, `startLine` compris : le commentaire
couvre toujours les lignes en cause (`texte` contient déjà le code de la correction, rien n'est recopié). Seule
la raison « `startLine` ≥ `line` » retire aussi `startLine`, que GitHub refuserait. Raisons : « `startLine`
absent », « `startLine` ≥ `line` », « bloc d'une seule ligne », « `line` au-delà du fichier », « premier bord
différent de la ligne `startLine` », « dernier bord différent de la ligne `line` », « fichier illisible au SHA ».
Sur une remarque sans `suggestion`, un `startLine` < 1 ou ≥ `line` est aussi retiré (raisons « `startLine` < 1 »,
« `startLine` ≥ `line` »), parce que `start_line` part aussi sans bloc (R3) (décision de relecture de la PR, PR-R2).
Il rend la liste sur
stdout, code 0. JSON illisible → message sur stderr, rien sur stdout, code non nul. Un `git show` en échec retire
la correction, sans arrêter les autres.

**R3 — Étape 4 de `review.md`.** Avant d'écrire le fichier de la review, la session écrit la liste de l'agent dans
un fichier du scratchpad et la passe par `suggestions.sh` avec `headRefOid` de la PR (le diff publié, comme la
règle des hunks ; SHA absent de l'arbre → `git fetch origin pull/<n°>/head` d'abord) ; elle publie à partir de la
sortie. Code non nul → s'arrêter et rapporter. Toute remarque qui garde `startLine` publie `start_line` et
`start_side: "RIGHT"`, avec ou sans bloc. Le rapport (étape 5) cite chaque correction retirée, avec sa raison.

**R3b — Première ligne dans le diff.** Le contrôle des hunks de l'étape 4 (ligne hors des hunks du diff publié →
remarque reportée dans le `body`) vaut aussi pour `startLine` : `startLine` hors du hunk de `line` → remarque
reportée dans le `body`, comme une `line` hors hunk (décision de relecture : sinon GitHub refuse toute la review).

**R4 — Renvoi.** La phrase de `pr-reviewer.md` sur les lignes inchangées devient R1 et renvoie au script de
`review.md` étape 4 ; `review.md` étape 2 cite la règle des bords ancrés dans la description de `startLine` et
`suggestion`.

## 2. Portée

| Endroit | Ce qu'il devient |
|---|---|
| `global/skills/pr/suggestions.sh` (nouveau) | R2. |
| `global/skills/pr/review.md`, étape 2 (l. 72-79, format de la liste) | `startLine` obligatoire avec `suggestion`, bords ancrés (R4). |
| `global/skills/pr/review.md`, étape 4 (l. 95-103) | R3 et R3b : la liste passe par le script avant le fichier de la review. Le bloc ne part que pour les remarques qui gardent leur `suggestion` ; `start_line` pour toute remarque qui garde `startLine`. |
| `global/skills/pr/review.md`, étape 5 (rapport) | Corrections retirées, avec raison. |
| `global/agents/pr-reviewer.md`, « Réponse » point 1 (l. 62-67) | R1, renvoi au script (R4). |
| `docs/domaine.md`, « Plage » (ajoutée par `ddd`) et « Correction proposée » | « Plage » : de `startLine` à `line` (`startLine` < `line`), bords inchangés. « Correction proposée » : bords ancrés et vérification avant publication. |
| `docs/domaine.md`, « Agent de relecture » | Corrigée par `ddd` (`general-purpose` → `pr-reviewer`), dérive trouvée en passant, commit à part. |
| `global/agents/humanizer-writer.md` | Inchangé : le bloc s'ajoute après son passage. |
| `global/humanizer-hook.sh` | Inchangé : la ligne 11 décrit l'ajout du bloc après le passage, toujours vrai. |
| `global/skills/pr/comments.md` | Inchangé : son `startLine` est celui de Sonar (`textRange`), sans correction proposée. |
| `tests/test_pr_suggestions.sh` (nouveau) | Tests du script (§ 4) ; `assert_contains` des phrases R1 et R3 dans `pr-reviewer.md` et `review.md`. |

Décision de relecture : la correction de « Agent de relecture » part dans cette PR, en commit à part (📝, seul
`docs/domaine.md`).

Ce qui n'est plus lu : rien.

## 3. Données existantes

Aucune : les reviews déjà publiées ne changent pas.

## 4. Critères d'acceptation

**P1 — Une correction proposée dont la plage ne tient pas n'est jamais publiée en bloc `suggestion`.** Une seule
story.

Cas du script (états croisés : `suggestion` présente ou non × `startLine` absent, ≥ `line` ou < `line` × premier
bord égal ou non × dernier bord égal ou non × fichier lisible au SHA ou non × `line` dans le fichier ou au-delà) :

- remarque sans `suggestion` → rendue telle quelle, sauf un `startLine` < 1 ou ≥ `line`, retiré (raison sur stderr) ;
- bords égaux aux lignes `startLine` et `line` → gardée, remarque inchangée ;
- correction qui réécrit les lignes intérieures, bords ancrés → gardée ;
- `startLine` une ligne trop tôt, bloc juste (plage décalée, cas de la demande) → retirée ;
- plage juste, bloc sans sa première ligne (ligne oubliée) → retirée ;
- plage juste, bloc sans sa dernière ligne → retirée ;
- premier bord égal et dernier différent, et l'inverse → retirée, chacun son test ;
- `startLine` absent → retirée ; `startLine` = `line` → retirée, `startLine` retiré aussi ;
- bloc d'une seule ligne (bords identiques dans le fichier) → retirée ;
- `line` au-delà de la fin du fichier → retirée ;
- fichier absent au SHA → retirée, raison « fichier illisible au SHA », les autres remarques traitées ;
- deux remarques, une juste et une fausse → seule la fausse perd `suggestion` ;
- remarque retirée : `path`, `line`, `startLine` (si < `line`), `side`, `inDiff`, `nature`, `gravite`, `texte`
  inchangés ;
- liste vide → `[]` ; JSON invalide → code non nul, stdout vide ;
- ligne vide en bord, espaces en fin de ligne, fichier sans retour à la ligne final : comparés à l'octet près,
  gardée si égaux.
- bloc qui finit par un retour à la ligne → retirée, raison « dernier bord différent de la ligne `line` ».

Pas de test pour un bloc qui contient des accents graves : le script compare des lignes et la clôture à quatre
accents vient après lui (décision de relecture).


## 5. Filet sur l'existant

`review.md` et `pr-reviewer.md` sont des textes sans test de comportement ; `tests/test_skills.sh` vérifie leurs
plafonds. Le script est nouveau. Aucune caractérisation à écrire.

## 6. Origine

Point 35 des Corrections de `docs/reste-a-faire.md`, *défaut ancien* (leçon MtgCollection PR 200, deuxième
occurrence). Hors périmètre :

- réparer la plage d'office (le script retire, il ne corrige pas) ;
- correction proposée côté `LEFT` (déjà exclue par la consigne) ;
- les autres outils qui publient des lignes (`comments.md`, Sonar).

## 7. Dette du code touché

Textes de skill et d'agent : aucune méthode modifiée. `review.md` (120 lignes) et `pr-reviewer.md` (70) restent
sous les plafonds de `test_skills.sh` (vérifiés au plan).
