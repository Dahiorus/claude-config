# Repointer la PR du dessus au merge

## But

`/pr merge` traite une PR dont la branche sert de base à une autre PR ouverte comme une pile GitHub, même quand
GitHub ne la compte dans aucune pile : il l'envoie en `merge-async` et attend un repointage pour nettoyer. Au
nettoyage, il supprime la branche distante sans regarder les PR qui la visent. Le skill doit distinguer la pile
GitHub de la PR posée sur une branche, et laisser chaque PR du dessus sur la bonne base, ou la signaler.

## 1. Demande initiale

`/feature`, qui reprend le point 10 des Features de `docs/reste-a-faire.md` :

> **Repointer une PR posée sur une branche sans être une pile GitHub** (une pile, GitHub la repointe au merge-async,
> `merge.md` étape 4) : `/pr merge` (étape 5, `merge.md`) supprime la branche distante sans toucher aux PR ouvertes
> qui la visent ; `gh pr edit --base main` reste à la main. `rebase.md` (étape 2) sait déjà rebaser une PR
> repointée. Plusieurs façons (repointer avant la suppression, ou seulement avertir), et une écriture sur la PR
> d'un autre auteur. (« Limites » de la PR #186) Cas voisin (review de #187) : la condition « visée par une PR
> ouverte » de `merge.md` étape 4 envoie en merge-async une PR visée hors pile GitHub, et le nettoyage attendrait
> un repointage qui n'arrive pas. À trancher par un essai GitHub (`merge-async` accepte-t-il ce cas ?). Il ajoute
> un garde (toujours sur `<headRefName>` une minute après `MERGED` : ne pas supprimer la branche, signaler la PR
> suivante) ou restreint la condition, avec l'item corrigé.

L'essai GitHub dans un dépôt jetable a été refusé par l'utilisateur. Les faits ci-dessous viennent de lectures
seules de l'API sur des PR passées.

Vocabulaire : contexte « Livraison » de `docs/domaine.md` (PR du dessus, PR empilée, pile GitHub, PR posée sur une
branche, repointer). La « PR suivante » de la demande s'y nomme **PR du dessus** : « PR suivante » désigne déjà la
prochaine PR dans le temps (`merge.md` étapes 2 et 7, `feature`).

## Faits établis (lecture seule)

- **La pile GitHub est un objet explicite.** `gh api repos/<owner/repo>/pulls/<n°> --jq .stack` rend `null` pour
  une PR hors pile (Dahiorus/claude-config#187) et un objet (`number`, `position`, `size`) pour une PR de pile
  (softwarevidal/renoshield #263, #264, #268, pile 265, lus avec le compte `brondon-ung`). L'entrée dans la pile
  est un événement `added_to_stack` de la timeline, fait par une personne : une chaîne de PR n'est pas une pile
  d'elle-même.
- **La PR du haut d'une pile reste dans la pile jusqu'à son merge** : #268 (position 3 sur 3) garde `.stack` non nul
  une fois mergée, et s'est mergée par `merge-async` (leçon du 2026-11-23 de renoshield, « merge-async de #268 »).
- **GitHub repointe une PR posée sur une branche quand il supprime cette branche au merge.** renoshield #334
  (`stack: null`) visait `fix/overlap-last-validated-version`, branche de #327 (`stack: null`). #327 mergée à
  08:57:29, sa branche supprimée à 08:57:32 (`delete_branch_on_merge` du dépôt) ; #334 s'est mergée plus tard sur
  `main`, sans `BaseRefChangedEvent` vers `main` dans sa timeline : le repointage vient de GitHub, pas d'une
  personne.
- **Une PR hors pile visée par une PR ouverte se merge sans `merge-async`** : #327 l'a été
  pendant que #334 la visait. La doc GitHub ne réserve le refus « part of a stack » qu'aux piles.
- **`delete_branch_on_merge`** vaut `true` sur Dahiorus/claude-config, Dahiorus/vending-app et les dépôts
  softwarevidal lus (renoshield, babel, carmen, kisscool, krema), `false` sur tuonick/GECCO : la suppression par
  `git push origin --delete` sert un dépôt réel.
- **Non vérifié** : le repointage par GitHub après un `git push origin --delete`. Les règles ci-dessous n'en
  dépendent pas : elles repointent avant de supprimer.

## Approches

| Approche | Pour | Contre |
|---|---|---|
| A. Repointer avant de supprimer | La PR du dessus ne dépend d'aucun comportement GitHub non vérifié ; même résultat que GitHub quand il supprime lui-même | Écrit sur la PR (base seulement) |
| B. Seulement avertir, branche gardée | Aucune écriture sur une PR | Branche distante qui traîne, repointage à la main : c'est la situation d'aujourd'hui, nommée |
| C. Garde « une minute après `MERGED` » (piste de la demande) | Rattrape tout cas | Attente fixe, et ne règle pas la condition d'entrée en `merge-async` |

La condition d'entrée en `merge-async` se restreint à la pile GitHub (`.stack` non nul) : la piste « restreindre la
condition » de la demande, établie par lecture seule au lieu de l'essai. L'attente de C est reprise sous une forme
bornée par un fait (branche disparue), en R2.

Décision : **repointer avant de supprimer (A)**, dans un dépôt sans suppression automatique.

Décision : **une PR du dessus d'un autre auteur se repointe aussi**, citée au rapport avec son auteur.

## Règles

**R1 — Pile GitHub (`merge.md`, étape 4).** Une PR passe par `merge-async` si et seulement si elle est dans une
pile GitHub : `gh api repos/<owner/repo>/pulls/<n°> --jq .stack` non nul. Sinon `gh pr merge --rebase`, même si sa
base n'est pas main ou qu'une PR ouverte la vise. « Merger de bas en haut » reste pour toute PR empilée. La suite
de la pile (attendre le repointage par GitHub, `fetch` + `reset`, merger la PR du dessus) reste inchangée, sauf la
condition de méthode : « merge-async tant qu'une PR ouverte la vise » devient « tant qu'elle est dans une pile »
(`.stack` non nul). Changement assumé : la PR du haut d'une pile passe aussi par `merge-async`, comme #268 l'a déjà
fait.
PR dont la base n'est pas main et dont la PR de cette base est déjà mergée (PR du dessus signalée au nettoyage
d'avant, laissée en place), la plus récente si plusieurs, sans PR ouverte qui ait encore cette base pour tête : avant le squash (étape 3), elle est repointée sur la base de la PR mergée
(`gh pr edit <n°> --base <sa base>`), squashée (ses commits de l'ancienne base retirés), puis mergée ; repointage refusé → s'arrêter et le dire. Sans cela, son merge
en rebase irait dans une branche déjà mergée et resterait absent de main.
Base protégée (branche longue comme `develop`, dont une PR vers main a été mergée) : demander avant de
repointer, refus → s'arrêter.

**R2 — PR du dessus au nettoyage (`merge.md`, « Nettoyage des branches », étape 3).** Les PR du dessus se listent
avant le merge (`gh pr list --base <headRefName> --state open --json number,author`, la commande que l'étape 4 lance
déjà) et se gardent pour le rapport. Au nettoyage de chaque branche distante :
- Branche de la PR mergée, supprimée par GitHub (`delete_branch_on_merge`) : attendre qu'elle ait disparu
  (`git ls-remote --exit-code origin <branche>` en échec, revérifié toutes les 10 s pendant 1 min au plus), puis relire
  `gh pr list --base <branche> --state open`. Vide : GitHub les a repointées. Une PR encore listée est signalée au
  rapport avec la commande prête (`gh pr edit <n°> --base <base>`).
  Branche toujours là après 1 min (décision de relecture du plan) : PR du dessus signalées avec leur commande,
  branche laissée.
- Suppression par `git push origin --delete` : chaque PR du dessus est d'abord repointée sur la base de la PR dont
  la branche est supprimée (`baseRefName`, main pour la PR du bas), par `gh pr edit <n°> --base <base>`, puis la
  branche est supprimée. Repointage refusé (permissions) → branche gardée, PR signalée avec la commande.
  Base elle-même dans le lot supprimé : remonter sa chaîne `baseRefName` jusqu'à une branche gardée, main au bout
  (sinon la PR serait repointée sur une branche supprimée dans le même appel).
- Branche d'une PR fermée sans merge dont le contenu n'est pas dans main : la règle existante (« demander avant de
  la supprimer ») s'y applique, et la question cite les PR qui la visent ; aucune n'est repointée (ses commits
  entreraient dans la base). La question dit aussi qu'une fois la suppression acceptée, GitHub les ferme ; le
  rapport les cite fermées.
- Pile GitHub : inchangé, GitHub repointe et le nettoyage l'attend (étape 4).

Le repointage vaut pour toute PR du dessus, quel que soit son auteur (décision ci-dessus).

**R3 — Rapport.** Chaque PR du dessus listée avant le merge, repointée ou signalée au nettoyage a sa ligne au
rapport de `merge` (étape 7) : numéro, auteur, base avant et après, repointée par GitHub, par le skill, ou signalée.
Hors pile GitHub, merge en rebase : ses commits gardent les anciens SHA de la base, le rapport propose
`/pr <n°> rebase` (`rebase.md` étape 2), sans le lancer.
La « base après » se relit par `gh pr view <n°> --json state,baseRefName` pour chaque PR de la ligne ; une PR
fermée par GitHub y est dite fermée.

## 2. Portée

| Endroit | Devient |
|---|---|
| `global/skills/pr/merge.md` étape 4, paragraphe « PR empilée » | R1 : `merge-async` sur `.stack` non nul ; la condition « visée par une PR ouverte » ne choisit plus la méthode de merge, elle liste les PR du dessus pour R3 (R2 les relit au nettoyage) |
| `merge.md` étape 4, « merge-async tant qu'une PR ouverte la vise » | « tant qu'elle est dans une pile » (`.stack` non nul) |
| `merge.md` étape 4, « le nettoyage une fois la suivante repointée sur main » | inchangé, parce que réservé à la pile GitHub par R1 |
| `merge.md` « Nettoyage des branches », intro et étape 3 | R2 |
| `merge.md`, section « PR empilées » (nouvelle) | reçoit le cas de la pile de l'étape 4, qui y renvoie (§ 7) |
| `merge.md` étape 7 (rapport) | R3 |
| `merge.md` étapes 2 et 7, « la PR suivante les lira » | inchangé : sens « prochaine PR dans le temps », que le glossaire laisse à « PR suivante » |
| `global/skills/pr/rebase.md` étape 2 | inchangé, parce qu'il rebase déjà une PR repointée |
| `global/skills/pr/SKILL.md` | inchangé : aucune mention de pile (vérifié par grep) |
| `global/skills/pr/worktrees.sh`, `worktrees.md` | inchangés : ne suppriment pas de branche distante |
| `global/skills/feature/SKILL.md` | inchangé : chaque PR d'une feature en PR multiples part de main après le merge de la précédente |
| `docs/domaine.md`, contexte Livraison | termes PR du dessus, PR empilée, pile GitHub (`.stack`, `added_to_stack`), PR posée sur une branche, repointer ; invariant : une PR ouverte ne perd jamais sa base sans être repointée ou signalée |
| `docs/reste-a-faire.md` point 10 | rayé, avec le hors périmètre |
| `tests/test_skills.sh` | `assert_contains` des phrases de R1 à R3 dans `merge.md` |

Autres lecteurs de `baseRefName` (`git grep -n baseRefName`) : `rebase.md`, `squash.md`, `review.md`, `pr-risk`,
`pr-reviewer`, `rebase-resolver`, `lessons-extractor` lisent la base courante d'une PR, juste dans les deux cas ;
`worktrees.sh` (`base_mergee`) remonte la base des PR mergées jusqu'à main, et une PR repointée sur main avant son
merge y arrive en un pas. Tous inchangés. `gh pr list --base` n'apparaît que dans `merge.md` et le glossaire. Le
hook humanizer couvre déjà `gh pr merge` et `merge-async` : R1 n'y change rien.

## 3. Données existantes

Aucune donnée en base. Les PR déjà ouvertes sur une branche mergée et supprimée avant cette PR ne sont pas
rattrapées : `/pr merge` ne les voit qu'au merge de leur base.

## 4. Critères d'acceptation

Une seule story (P1) : `merge.md` règle la PR du dessus au merge.

1. PR hors pile (`.stack` nul) visée par une PR ouverte : `merge.md` la fait merger par `gh pr merge --rebase`,
   pas par `merge-async`.
2. PR de pile GitHub (`.stack` non nul), du bas comme du haut : `merge-async`.
3. Dépôt avec `delete_branch_on_merge` : après le merge, la branche distante disparue, `gh pr list --base
   <branche> --state open` est relu ; une PR encore listée est signalée avec sa commande.
4. Dépôt sans `delete_branch_on_merge` : chaque PR du dessus est repointée sur la base de la PR dont la branche est
   supprimée, avant le `git push origin --delete`.
5. Repointage refusé : branche gardée, PR signalée.
6. Cas combiné : PR fermée sans merge, contenu absent de main, visée par une PR ouverte : la question avant
   suppression cite cette PR, aucun repointage.
7. Cas combiné : PR de pile GitHub et `delete_branch_on_merge` : comportement de pile inchangé.
8. Le rapport cite chaque PR du dessus listée avant le merge, avec sa base avant et après, et propose
   `/pr <n°> rebase`.
9. #11 signalée sur B10, #10 mergée, `/pr 11 merge` : `gh pr edit 11 --base main`, squash rebasé sur main (commits
   de #10 retirés), puis `gh pr merge --rebase`.
10. #40 a intégré #41 posée sur B40, #42 posée sur B41, dépôt sans suppression : #42 repointée sur main, pas sur B40.

## 5. Filet sur l'existant

`merge.md` n'a qu'un test de contenu (`test_leftovers_drop_edge_cases`, étape 1). Avant de modifier l'étape 4,
figer par `assert_contains` ce qui ne doit pas changer pour la pile GitHub : la commande `merge-async`
(`merge_action=direct_merge`), « merger de bas en haut », « GitHub rebase et repointe lui-même la suivante », et
l'attente du repointage avant le nettoyage.

## 6. Origine

- Point 10 : *hors périmètre* de la PR #186 (« Limites ») et *défaut ancien* relevé en review de #187 (condition
  « visée par une PR ouverte » de l'étape 4, introduite par #187).
- Hors périmètre de cette spec : repointer une PR du dessus d'une branche supprimée hors de `/pr merge` ; rebaser
  d'office la PR repointée ; la PR du dessus dans un fork (les piles GitHub n'existent pas entre forks) ; les
  branches des PR intégrées puis fermées que `delete_branch_on_merge` ne supprime pas (défaut ancien, sans effet sur
  l'invariant : la branche reste).

## 7. Dette du code touché

Décision : **corrigé dans cette PR**. Le cas de la pile sort de l'étape 4 dans une section « PR empilées » de
`merge.md`, renvoyée depuis l'étape 4 comme « Nettoyage des branches », sans changer le comportement ; le filet du
§ 5 passe avant.
