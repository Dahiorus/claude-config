# Livraison automatique d'une PR sans relecture humaine

## 1. Demande initiale

> j'aimerais améliorer le workflow d'une feature et pr, notamment sur le résultat de pr-risk, discutons de
> l'automatisation du push d'une pr d'une branche, puis de l'automatisation de la review, tests, comments, recette
> d'une pr avec un pr-risk de 0 relecture humaine

Deux demandes, dans cet ordre :
- **D1** : pousser la branche et ouvrir la PR sans attendre `/pr push`.
- **D2** : quand `pr-risk` rend 0 relecture humaine (niveau Faible), enchaîner seul review, tests, comments et
  recette de la PR.

## Pourquoi

Après l'étape 7 de `feature` (8 de `bugfix`), l'utilisateur tape aujourd'hui `/pr push`, puis `/pr N comments`,
attend la CI, lance `/pr N recette`, puis `/pr N merge`. Sur une PR que `pr-risk` juge Faible, aucun humain ne doit
la relire : chaque commande tapée est une attente sans décision. Le niveau de criticité dose aujourd'hui les reviews de
l'étape 7, puis finit dans le rapport de `push.md` (étape 4) et en tête de `final-review.md`, sans rien décider de
la livraison.

## Constats (relus le 2026-12-07)

- `feature/SKILL.md` L29 et L32-33, `bugfix/SKILL.md` L37 et L95 : pousser, ouvrir la PR et merger attendent une
  demande explicite.
- `pr/push.md` L3 : l'invocation vaut demande de pousser et d'ouvrir la PR. Étape 2 : les issues attendent l'accord.
  Étape 4 : `pr-risk` sur la PR créée, son niveau va au rapport.
- `pr/merge.md` L44 : l'invocation vaut demande de squasher et de merger. Étape 2 (leçons) : propositions appliquées
  après accord. Étape 4 : attente de la CI (GitHub Actions, Jenkins) avant `gh pr merge --rebase`.
- `pr/comments.md` étape 6 : sur sa propre PR, boucle `review` puis `comments`, 3 tours au plus. Les issues Sonar
  sont des retours sur sa propre PR.
- `pr/recette.md` étape 2 : recette sur l'environnement déployé de la PR s'il y en a un, sinon en local.
- `pr-risk/SKILL.md` : Faible = 0 humain, Moyen = 1, Élevé = 2. Copie de harnais : on ne l'édite pas ici. Son
  commentaire `<!-- pr-risk -->` ne note pas le SHA jugé.
- `feature` « Exécution » : un `pr-risk` « non lancé » vaut Moyen.
- Aucun test ne vérifie les phrases « demande explicite » ni les niveaux de `pr-risk`.
- `/ship` et `/steward` (skills de Claude Code) surveillent une PR jusqu'au merge, mais ne connaissent ni
  `pr-risk`, ni le tri des retours, ni l'agent `humanizer-writer`, et ne s'appellent que tapés par l'utilisateur.

## Approches

| Approche | Pour | Contre |
|---|---|---|
| **A. Enchaînement écrit dans les skills** : `feature`/`bugfix` lancent `/pr push` d'eux-mêmes, `push.md` enchaîne la suite selon le niveau | Réutilise `comments`, `recette`, l'attente de CI de `merge.md` et le tri ; un `/pr push` tapé à la main en profite aussi | Le texte de `push.md` grossit d'une étape |
| B. Nouvelle action `/pr auto` | Séparée de `push` | Doublon de `push` + `comments` + `recette` ; une action de plus à connaître |
| C. `/steward` après le push | Rien à écrire | Ignore `pr-risk`, le tri et l'humanizer ; ne s'appelle pas depuis un skill |

Retenue : **A**.

## Conception

### R1. Push automatique (D1)

Fin de l'étape 7 de `feature` (tri rapporté), ou de `bugfix` après le commit `🐛` de son étape 9 : la session lance
elle-même `/pr push` quand toutes ces conditions tiennent :
- aucun « à trancher » en attente dans `final-review.md` (les `N…` d'une review « non lancée » compris) ;
- vérification au vert et recette conforme (ou sans recette prévue) ;
- la PR n'est pas en draft (ci-dessous).

- PR de la branche absente, ou déjà prête : une PR en draft arrête le push automatique (rapport avec `/pr push`
  prêt à copier), car en sortir la rend visible de l'équipe ;
- recette notée « à faire par l'utilisateur » (application native) : le push part, mais sans suite (R2), un humain
  devant encore la jouer.

Tout niveau de `pr-risk` : la PR s'ouvre toujours, la suite (R2) seulement en Faible. Une PR Moyen ou Élevé doit de
toute façon exister pour que des humains la relisent.

Une condition manque : arrêt et rapport comme aujourd'hui, avec la commande `/pr push` prête à copier. Après un
« corrige … » de l'utilisateur, les correctifs faits et plus aucun « à trancher » : le push part, sans redemander.
`/pr push draft` reste manuel.

Issues proposées à l'étape 2 de `push.md` : le push automatique s'y arrête et attend l'accord, comme aujourd'hui.
L'accord donné (ou refusé), il reprend à l'étape 3, puis la suite.

### R2. Suite d'une PR sans relecture humaine (D2)

Nouvelle étape de `push.md`, après `pr-risk` (étape 4, sur une PR créée, ou existante non draft). Niveau Faible sur
le commit en tête, et recette non notée « à faire par l'utilisateur » : la suite s'enchaîne, arrêt à la première
étape en échec.

1. **Tests** : le dépôt a une CI s'il a un `.github/workflows/` non vide ou un `Jenkinsfile` à la racine (critère
   de `merge.md`, étape 4). CI : attendue comme à l'étape 4 de `merge.md` ; rouge, ou aucun check après ~2 min
   (~15 min pour Jenkins) → arrêt. Pas de CI : la vérification au vert de l'étape 1 de `push.md` en tient lieu.
2. **Review et comments** : actions `review comments` sur la PR, en boucle (étape 6 de `comments.md`, 3 tours au
   plus) : `review` publie ses remarques sur la PR, `comments` les traite avec les issues Sonar et les retours
   humains déjà là (les bots en sont exclus). Elle corrige, pousse et répond comme aujourd'hui. Arrêt : un « à
   trancher », une réponse ou un statut Sonar qui attend l'accord (sinon le rapport dirait « prête à merger » avec
   des retours sans réponse), une bloquante encore là après 3 tours, une non-bloquante laissée en attente par
   l'arrêt de la boucle, ou des issues Sonar non lues. Entre deux tours, le rejeu de R3 (review finale, I1 et R2).
3. **Recette** : le dépôt déploie ses PR, su avant le déploiement (CLAUDE.md du projet, ou bloc d'environnement dans
   la description d'une PR récente, titre lu avec elle, `recette.md` étape 2 ; déploiement déclenché par le titre
   `[DEPLOY_PR]` → rien, dit au rapport) → attendre
   le lien de la PR, ~15 min au plus comme Jenkins, puis jouer les scénarios du plan ou de `recette.md` du dossier
   de suivi. Lien absent après le délai, ou déploiement en échec → arrêt, dit au rapport. Le dépôt ne déploie pas
   ses PR → rien, dit au rapport : la recette locale de l'étape 6 de `feature` (7 de `bugfix`) a joué le même code.
   Non conforme → tri, arrêt si un « à trancher ».
4. **Fin** : arrêt « prête à merger », rapport avec `/pr N merge` prêt à copier. La suite ne merge pas :
   `pr/SKILL.md` L10 (merge jamais déduit) reste vrai.

### R3. Le niveau vaut pour un commit

Chaque push de la suite (correctif de `comments` ou de `recette`) relance `pr-risk` sur la PR, puis l'étape Tests
(R2.1), avant le tour de `review comments` ou l'étape suivante. Le commentaire `pr-risk` ne note pas le SHA
jugé : sans rejeu, un correctif automatique pourrait élargir le risque sans relecture. Niveau plus haut que
Faible → arrêt. `pr-risk` « non lancé » vaut Moyen (`feature`, « Exécution ») : arrêt.
Un correctif de `recette` reçoit, avant la Fin, un tour de `review comments` sur ce seul correctif, mêmes arrêts
que R2.2 : sans lui, il arriverait à « prête à merger » sans aucune relecture.

### R4. Arrêt

Moyen, Élevé ou « non lancé » à l'étape 4 : pas de suite, rapport comme aujourd'hui avec le nombre de relectures
humaines. Tout arrêt de la suite donne au rapport l'étape atteinte, la cause, et la commande qui reprend
(`/pr N review comments` après Tests (CI corrigée) ou Review et comments, `/pr N recette` après Recette,
`/pr N merge` après un arrêt de niveau, la relecture humaine faite). Écarts de la recette à blanc (cas 9 et 11),
corrigés le 2026-12-07.

## 2. Portée de chaque règle

| Endroit | Devient |
|---|---|
| `feature/SKILL.md` L29 (étape 8) | `/pr push` lancé seul aux conditions de R1 ; les autres actions inchangées |
| `feature/SKILL.md` L32-33 | « Pousser… attendent toujours une demande explicite » réécrit : push selon R1 ; merger attend toujours une demande explicite |
| `feature/SKILL.md` § « Tri des retours », rapport | Inchangé : le push part après le rapport |
| `bugfix/SKILL.md` L37 (étape 9), L39, L95 (signal d'alarme) | Même règle que `feature` ; le signal d'alarme vise le push hors conditions de R1 et tout merge sans demande |
| `pr/push.md` L3 | Ajoute : invoquée par `feature`/`bugfix` aux conditions de R1, elle vaut aussi demande |
| `pr/push.md` étape 2 (issues) | Inchangée : le push automatique s'y arrête et attend l'accord |
| `pr/push.md` étape 4 | `pr-risk` sur une PR créée, ou existante non draft ; son brief (« l'invocation de `/pr` par l'utilisateur vaut accord ») couvre aussi le lancement selon R1 |
| `pr/push.md`, nouvelle étape après l'étape 4 | R2, R3, R4 |
| `pr/push.md` étape 5 (rapport) | Ajoute l'étape atteinte de la suite ; le rappel de recette n'est donné que si la suite ne l'a pas jouée ni atteint « prête à merger » après un push automatique |
| `pr/push.md`, draft | Inchangé : ni push automatique ni suite |
| `pr/SKILL.md` L10 et aide de `push` | L10 : exception « hors la suite sans relecture humaine de `push.md` » ; le merge n'est jamais déduit. Aide : `push` cite `pr-risk` et la suite (review finale, A1) |
| `pr/review.md` | Étape 3 (`pr-risk`) sautée dans la suite, déjà jouée sur ce SHA |
| `pr/comments.md`, `pr/recette.md` | Inchangés : appelés tels quels par la suite ; leur `push` simple ne lance pas de suite |
| `pr/merge.md` | Inchangé : la suite s'arrête avant |
| `release/SKILL.md` étape 2 (`/pr push` de la PR de version) | Suite sautée : `release` merge lui-même à son étape 3, après la CI ; une review d'un changement de version n'apporte rien. `push.md` le dit, invoqué par `release` |
| `pr/SKILL.md` L13 (`/pr push recette`) | Une action nommée après `push` prend la place de la suite : la suite ne part pas, les actions nommées s'exécutent comme aujourd'hui |
| `pr/merge.md` L5 (`/pr push` pour sortir du draft) | Inchangé : `/pr push` tapé, la suite s'applique |
| `global/main-guard-hook.sh`, `humanizer-hook.sh` | Inchangés : le push automatique passe par une branche, et son texte par l'agent `humanizer-writer` dans le même tour |
| `pr-risk/SKILL.md` | Inchangé (copie de harnais) |
| `docs/domaine.md` | Contexte Livraison élargi à `push.md` ; termes « Niveau de criticité », « PR sans relecture humaine », « Suite sans relecture humaine », « Prête à merger » |
| `tests/test_skills.sh` | `assert_contains` sur les phrases d'arrêt de R2-R4 |

N'est plus lu : rien. La suite appelle des actions existantes sans en retirer d'étape.

## 3. Données existantes

PR déjà ouvertes : aucune suite rétroactive. Un `/pr push` sur une PR existante non draft relance `pr-risk`
(étape 4) et la suite s'applique.

## 4. Critères d'acceptation

### P1. Push automatique

- Étape 7 terminée, aucun « à trancher », vert, recette conforme → PR ouverte sans `/pr push`, quel que soit le
  niveau.
- Issues proposées à l'étape 2 → arrêt, accord attendu ; accord donné → push et suite.
- PR en draft déjà ouverte → arrêt, rapport avec `/pr push`.
- Recette « à faire par l'utilisateur » → PR ouverte, pas de suite.
- Un « à trancher » en attente → arrêt, rapport avec `/pr push`.
- « corrige 1 » puis plus aucun « à trancher » → push sans redemander.
- Combiné : vert mais recette non conforme → arrêt ; « à trancher » et `pr-risk` Faible → arrêt.
- Même comportement dans `bugfix` : fin de l'étape 8 sans « à trancher » → commit `🐛` de l'étape 9 sans
  demande, puis PR ouverte. Le commit `🐛` devient automatique (décision du 2026-12-07, relecture du plan).

Tant que P2 n'est pas livrée : la PR s'ouvre, le rapport est celui d'aujourd'hui.

### P2. Suite sans relecture humaine

- Faible, CI verte, review sans bloquante, `comments` sans retour, pas d'environnement déployé → rapport « prête à
  merger » avec `/pr N merge`, sans merge.
- Review qui publie une bloquante, `comments` la corrige et pousse → `pr-risk` et CI rejoués, puis tour suivant.
- `comments` a une réponse en attente d'accord → arrêt, rapport avec `/pr N review comments`.
- Dépôt qui déploie ses PR, lien absent après ~15 min → arrêt, dit au rapport.
- Moyen ou Élevé à l'étape 4 → pas de suite, rapport avec le nombre de relectures humaines.
- CI rouge → arrêt avant `comments`.
- `comments` pousse un correctif, `pr-risk` rejoué passe à Moyen → arrêt avant la recette.
- Combiné : Faible, environnement déployé, recette non conforme avec un « à trancher » → arrêt, rapport avec
  `/pr N recette`.
- PR en draft → ni push automatique ni suite.

## 5. Filet sur l'existant

Fichiers de skill (texte) : pas de comportement exécutable à figer. Les phrases de garde ajoutées reçoivent leur
`assert_contains` dans la tâche qui les écrit.

## 6. Origine

Demande nouvelle de l'utilisateur, 2026-12-07. Aucun point du reste à faire repris.

## 7. Dette du code touché

- `pr/push.md` étape 4 : un paragraphe de 12 lignes qui mêle création de PR, relecture de la description et
  `pr-risk`. La suite (R2) s'écrit en étape à part plutôt que dans ce paragraphe : *corrigé dans cette PR*.
- `feature/SKILL.md` ligne 8 du tableau : cellule longue, inchangée hors la phrase de R1 : *reporté*.
