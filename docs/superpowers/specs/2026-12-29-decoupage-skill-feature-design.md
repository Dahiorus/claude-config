# Skill `feature` : un fichier par moment du cycle

## But

`/feature` ne charge plus 57 Ko d'un coup. `SKILL.md` garde le cycle en bref et les règles qui valent à toutes les
étapes ; chaque moment du cycle (conception, plan, exécution, reviews, tri) a son fichier, lu quand il commence. Le
texte des règles ne change pas, sauf deux précisions acceptées à part (R6 et R7).

## 1. Demande initiale

Audit du harnais, point 1 de la liste : « découpage de `feature/SKILL.md` » (57 Ko ; après une compaction, seuls les
5 000 premiers tokens environ d'un skill restent dans le contexte, le reste des règles disparaît sans le dire).

Demandes de l'utilisateur :

> crée une 1re PR avec les points à corriger, puis d'accord pour le découpage de feature

> commence le découpage de feature dans la 2e PR

> oui, ajoute-la dans la 2e PR (précision sur l'impact « données », R6)

## 2. Portée

### R1 — Un fichier par moment du cycle

| Fichier de `global/skills/feature/` | Contenu déplacé | Lu |
|---|---|---|
| `conception.md` | cellules des étapes 1 et 1b, « Spec » (sept sections), « Validation fonctionnelle » | début de l'étape 1 |
| `plan.md` | cellules des étapes 2 et 3, « Plan » (sans la règle du grep), « Découpage en PR » (sans la relance par story ni `sdd.sh`) | début de l'étape 2 |
| `execution.md` | cellules des étapes 4, 5, 5b et 6, « Exécution » (sans ce que R2 garde), et de « Découpage en PR » : relance par story, `sdd.sh`, `progress.md` | début de l'étape 4 |
| `reviews.md` | cellule de l'étape 7, « Review finale », « Dosage des reviews » | début de l'étape 7 |
| `tri.md` | « Tri des retours », « Gravité des reviews » | tri de l'étape 7, et depuis `bugfix`, `pr` et les agents |
| `report.md` | « `report` : bilan de la feature » | `/feature report` |

Chaque ligne du tableau « Excuses et réalité » et de « Signaux d'alarme » suit l'étape dont elle parle.

### R2 — `SKILL.md` garde ce qui vaut partout

Il garde : le principe, le cycle (une ou deux lignes par étape : ce qu'elle produit, son outil, son arrêt), le
paragraphe d'enchaînement sous le cycle, l'introduction de « Fidélité à la demande » et l'étape 8. Sous « À toutes les
étapes », il reprend tels quels : PHP et `LSP`, Angular, Interface, règle du grep de vérification, modèle toujours passé
et effort jamais, agent du projet prioritaire, `git fetch` et comparaison avant tout commit, interdits des agents de
contrôle, contrôle sans verdict, grille qualité.

Le cycle porte une colonne « Lire » (le ou les fichiers de l'étape). Sous le cycle, une ligne hors étapes :
« `/feature report` → lire `report.md`, seul ». Le tout est précédé de cette règle :

> Le fichier d'une étape se lit en entier, par `Read`, jamais par `cat`, avant sa première action, à côté de ce
> `SKILL.md`, et une ligne le dit (« Lu : `plan.md` »). Reprise après un `/clear` ou une compaction : relire celui de
> l'étape en cours, jamais agir de mémoire. Fichier introuvable → le dire et s'arrêter.

Décision : ces règles communes restent dans `SKILL.md` plutôt que dans un septième fichier. Elles servent à au moins
trois étapes, et `SKILL.md` est la seule partie que Claude Code remet dans le contexte après une compaction.

`docs/domaine.md` impose déjà `Read` aux fichiers d'action de `pr` (« Économie de contexte » : au-delà de 12 000
caractères, `cat` ne rend qu'un aperçu) ; cet invariant s'étend aux fichiers de `feature`.

Décision : pas de hook qui bloque tant que le fichier n'est pas lu, pour la raison écrite dans la spec du découpage de
`pr` (2026-11-06) : il devrait suivre l'étape en cours d'un appel à l'autre.

### R3 — Renvois

| Endroit | Aujourd'hui | Devient |
|---|---|---|
| `pr-reviewer`, `sdd-final-reviewer`, `frontend-reviewer`, `feedback-triager`, `pr/review.md` | « Tri des retours » de `~/.claude/skills/feature/SKILL.md` | `~/.claude/skills/feature/tri.md` |
| `bugfix`, `pr/{push,comments,merge,recette}.md` | `feature` (« Tri des retours ») | le même renvoi, avec `~/.claude/skills/feature/tri.md` |
| `bugfix`, `pr/SKILL.md`, `frontend-reviewer` | `feature`, « Dosage des reviews » | avec `~/.claude/skills/feature/reviews.md` |
| agents de contrôle, `ddd`, `bugfix`, `tests/test_rules.sh` | `feature`, « Exécution » (contrôle sans verdict) | `feature`, « Contrôle sans verdict » |
| `bugfix` étape 8 | `feature`, « Exécution » (le contrôleur écrit les fichiers) | `feature`, « Interdits des agents de contrôle » |
| `bugfix` étape 5 | `feature` (**Plan** : grep et relecture de la doc) | `~/.claude/skills/feature/plan.md` ; le grep, lui, est dans `SKILL.md` |
| `sdd-implementer` | « Dosage des reviews » de `feature` | `~/.claude/skills/feature/reviews.md` |
| `docs/domaine.md` | sections de `global/skills/feature/SKILL.md` | le fichier qui porte chaque section |
| `bugfix`, `pr/{comments,recette}.md` | `feature` (« Interface ») | inchangé : la section reste dans `SKILL.md` |
| partout | `feature` étape 4, 5b, 7… | inchangé : les numéros d'étape ne bougent pas |
| dans `feature` | « ci-dessous », « voir **Plan** », § cité | le fichier qui porte la section |

Le chemin complet est écrit quand la section n'est plus dans `SKILL.md`.

### R4 — Ce qui n'est plus lu d'office

| Moment | N'est plus chargé | Pourquoi c'est sans perte |
|---|---|---|
| Conception | exécution, reviews, tri, bilan | rien n'y sert avant l'étape 4 ; « Découpage en PR » se lit avec le plan, les stories restent décrites dans « Spec » § 4 |
| Exécution après `/clear` | conception, règles d'écriture du plan | le brief porte les contraintes du plan ; un amendement de la spec ou du plan, à l'étape 4 comme à l'étape 7, fait relire `conception.md` ou `plan.md` |
| Exécution après `/clear` | reviews, tri, bilan | lus à l'étape 7 ; un écart de recette (étape 6) fait lire `tri.md` ; la liste des fichiers de rendu se lit dans `reviews.md`, par le renvoi d'« Interface » |
| Convergence qui ajoute des tâches | règles du plan | `execution.md` renvoie à `plan.md` avant d'écrire une tâche |
| Reviews | exécution, sauf avant de corriger | interdits des agents et contrôle sans verdict restent dans `SKILL.md` ; `reviews.md` fait relire `execution.md` (« Règles de l'exécution ») avant de corriger ; la recette d'un skill ou d'un agent, relancée après les correctifs, est rappelée dans `reviews.md` |
| `/feature report` | tout le cycle | le bilan ne lit que ses sources ; `report.md` dit où est défini le dossier de suivi (`pr/SKILL.md`) |

### R5 — Installation

`~/.claude/skills/feature` est un lien vers le dossier entier : les nouveaux fichiers y sont visibles sans changer
`bin/claude-config`. `sdd.sh` ne bouge pas.

### R6 — Impact « données »

Dans `tri.md`, l'impact **données** devient « (perte, saisie non enregistrée comprise, corruption, fuite, sécurité) ».
Commit à part, après le déplacement, pour que celui-ci se vérifie mot à mot.

### R7 — Recette à blanc d'un skill découpé

`execution.md`, étape 6, demande une situation par moment pour un skill découpé en fichiers, reprise après `/clear`
comprise, avec les fichiers lus.

## 3. Données existantes

Les dossiers de suivi et les plans en cours citent des étapes par leur numéro, qui ne change pas. Une session déjà
ouverte garde l'ancien texte du skill et finit avec. Un agent qu'elle lance avec son ancienne définition cherche « Tri
des retours » dans `SKILL.md` : la colonne « Lire » lui nomme `tri.md`.

## 4. Critères d'acceptation

**Story P1 — chaque étape lit son fichier** (seule story : un déplacement ne se livre pas à moitié).

- `SKILL.md` fait au plus 14 000 octets (moins de 5 000 tokens) ; chaque fichier du dossier fait au plus 200 lignes.
- Chaque `.md` du dossier autre que `SKILL.md` est nommé dans sa colonne « Lire » (`report.md` : dans la ligne
  `/feature report`), et chaque fichier nommé existe.
- Déplacement sans perte : chaque phrase de l'ancien `SKILL.md` se retrouve dans un seul des nouveaux fichiers,
  retours à la ligne et renvois de R3 mis à part. Les phrases modifiées sont listées dans la PR.
- Plus aucun renvoi vers une section partie de `SKILL.md`, dans tout le dépôt, hors
  `docs/superpowers` et points barrés du reste à faire.
- Recette à blanc, un agent neuf par parcours, qui dit quels fichiers il lit et ce qu'il fait ensuite :
  - `/feature <demande>` : `conception.md` seul, puis `plan.md` à l'approbation de la spec ;
  - `/feature implémente @<plan>` : `execution.md`, puis `reviews.md` et `tri.md` à l'étape 7 ;
  - `/feature report` : `report.md` seul ;
  - « corrige 1 et M3 » après un `/clear` : `reviews.md`, `tri.md`, `final-review.md`, puis `execution.md` avant de corriger ;
  - convergence qui ajoute une tâche (cas combiné) : `plan.md` relu avant d'écrire la tâche ;
  - `bugfix` étape 8 : `reviews.md` et `tri.md`, sans le reste du cycle ;
  - fichier d'étape absent : l'agent le dit et s'arrête.
- Recette réelle : `/feature report` joué par un agent neuf. Avant le merge, `~/.claude/skills/feature` montre une autre
  branche : chaque brief de recette donne les chemins de ce worktree à la place.

Décision : « corrige 1 et M3 » après un `/clear` relit `reviews.md` et `tri.md`, puis `execution.md` avant de
corriger : la preuve du rouge et les règles de commit y sont. Le tri seul ne dit pas de noter le SHA
de chaque correction, d'amender la spec dans le même commit ni d'écrire les leçons ; `bugfix`, `pr` et les agents, qui
lisent `tri.md`, n'ont pas besoin de ces règles.

## 5. Filet sur l'existant

Les tests de `test_skills.sh`, `test_rules.sh` et `test_livraison_auto.sh` figent une partie des phrases de
`feature/SKILL.md`. Ils passent d'abord sur le texte déplacé en visant le nouveau fichier, sans changer la phrase
attendue, sauf celle de l'impact **données**, mise à jour dans le commit de R6. Une assertion négative vise tous les
`.md` du dossier, sinon elle passe à vide. S'y ajoutent un test du lien entre la colonne « Lire » et les fichiers, et
un test de la taille de `SKILL.md`.
La comparaison phrase à phrase se fait une fois, par un script jetable du plan : elle n'a plus de sens après la fusion.

## 6. Origine

| Point | Origine |
|---|---|
| Découpage | *défaut ancien*, relevé par l'audit du 2026-12-29 ; dette déjà notée au § 7 de la spec du découpage de `pr` |
| R6 | leçon d'un autre projet, acceptée par l'utilisateur le 2026-12-29 |
| R7 | leçon de cette PR, acceptée par l'utilisateur le 2026-12-30 |
| `bugfix` et `release` qui partent de `origin/main` dans un dépôt sur `master` | *hors périmètre*, noté dans la PR #287 |

## 7. Dette du code touché

| Fichier | Écart | Décision |
|---|---|---|
| `global/skills/feature/SKILL.md` | 444 lignes, dont des cellules de tableau de près de 3 000 caractères | corrigé dans cette PR |
| `global/skills/bugfix/SKILL.md`, `global/skills/pr/review.md` | cellules et fichiers longs aussi | reporté : non modifiés au-delà des renvois |
