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

Le fichier d'une étape se lit en entier, par `Read`, jamais par `cat`, avant sa première action, à côté de ce
`SKILL.md`, et une ligne le dit (« Lu : `plan.md` »). Reprise après un `/clear` ou une compaction : relire celui de
l'étape en cours, jamais agir de mémoire. Fichier introuvable → le dire et s'arrêter.

| # | Étape | En bref | Lire |
|---|---|---|---|
| 1 | Conception | `ddd`, puis `superpowers:brainstorming` → spec, validée puis approuvée dans Plannotator | `conception.md` |
| 1b | Passage au plan | Dès l'approbation, sans demander : annotations appliquées, portée et usages vérifiés dans le code | `conception.md` |
| 2 | Plan | `superpowers:writing-plans` → plan avec table de traçabilité, validé puis approuvé dans Plannotator | `plan.md` |
| 3 | `/clear` | S'arrêter et donner la commande de relance `/feature implémente @<chemin du plan>` | `plan.md` |
| 4 | Exécution | `superpowers:subagent-driven-development` : un implémenteur puis un contrôle par tâche | `execution.md` |
| 5 | Vérification | Suite complète et analyse statique, sortie lue ; reste à faire à jour | `execution.md` |
| 5b | Convergence | `convergence-checker` confronte le code à la spec et au plan | `execution.md` |
| 6 | Recette | Celle que prévoit le plan, jouée avant les reviews | `execution.md` |
| 7 | Reviews | Automatiques, puis tri, correctifs et leçons ; « corrige 1 et M3 » reprend ici | `reviews.md`, `tri.md` |
| 8 | Livraison | Skill `pr` | ci-dessous |

`/feature report` → lire `report.md`, seul.

Une demande peut couvrir plusieurs étapes (« implémente, puis pousse »). L'exécution enchaîne d'elle-même vérification,
convergence, recette et reviews (étapes 5 à 7) : ne jamais demander s'il faut lancer les reviews. Pousser et ouvrir la
PR suivent le § « Push automatique » de `pr/push.md` ; merger attend toujours une demande explicite (`/pr <n°> merge`).

## Fidélité à la demande

La demande de l'utilisateur est la référence ; la spec la précise, le plan l'argumente, le code l'exécute. Rien ne
s'ajoute ni ne se perd en route.

## Étape 8 — Livraison

Skill `pr`, qui porte toutes les étapes de la PR. `/pr push` (reste à faire, issues, PR, `pr-risk`, puis la suite sans
relecture humaine en Faible) part seul aux conditions du § « Push automatique » de `pr/push.md`, sinon sur demande
explicite ; sur demande explicite : `/pr push draft` pour un travail interrompu (PR en draft, état du plan),
`/pr <n°> recette` et `/pr <n°> comments` pour les correctifs après la PR (triés comme à l'étape 7, `push` simple),
`/pr <n°> merge` (reliquats, leçons, squash, CI, merge, déploiement, nettoyage, mémoire). En PR multiples, `pr` marque
la story livrée dans le plan. Quand `/pr push` a créé la PR (pas en draft ni à un push suivant : son rapport le dit), la
session invoque le skill `explain-diff` sur `#<n°>` après le rapport de `/pr push`, suite sans relecture humaine
comprise, sans demander : sa réponse (page privée ou 8 lignes) termine le rapport de la feature

## À toutes les étapes

### Agents, modèle et effort

Agents `sdd-implementer` / `sdd-task-reviewer` / `sdd-final-reviewer` (`~/.claude/agents`, sauf agent du projet de même
nom, qui prime). Toujours passer le modèle explicitement ; l'effort, jamais : il vient du frontmatter de l'agent (seul
l'audit `impeccable`, sans fichier d'agent, le reçoit à l'appel).

### Grep de vérification

Tout grep de vérification (plan, implémentation, review : terme retiré ou renommé, mot de la colonne « À ne pas dire »
du glossaire, lecteur d'un contrat, copie d'un doublon ou d'une règle) porte sur tout le dépôt (`git grep`), tests,
scripts et docs compris, jamais sur une liste de dossiers. Il n'exclut que l'historique des features, par pathspec
(`docs/superpowers`, plus un `':!<dossier>'` par dossier de specs ou de plans que fixent les consignes du projet) :
`git grep -nw "<ancien>" -- . ':!docs/superpowers'`. L'exclusion l'emporte sur un chemin cité dans le même appel : un
second grep couvre le texte de la spec (critères d'acceptation compris) et du plan de la branche,
`git grep -nw "<ancien>" -- <spec> <plan>`. Le grep d'un terme retiré vise un fragment propre à l'ancienne phrase, tenu
sur une seule ligne (`git grep -nF`), pas un préfixe que la nouvelle formulation garde : si une tâche précédente réécrit
cette phrase, « vide » n'est attendu que pour l'ancienne, et `git grep` ne voit pas une phrase coupée par un retour à la
ligne. Un terme retiré que le plan interdit par un `assert_not_contains` n'a pas de grep vide à attendre : le fichier de
ce test contient le terme, le test en tient lieu.

### Avant tout commit

Avant tout commit, `git fetch` (compte du profil) et comparer à `origin/<branche>` quand elle existe : branche locale en
retard ou divergente → s'arrêter et le dire.

### Interdits des agents de contrôle

Le brief des agents de contrôle, de convergence et de review leur interdit d'éditer, de commiter ou de changer de
branche dans le dépôt de travail (compiler et lancer les tests y restent permis), et d'écrire dans le dossier de suivi :
il demande le rapport complet dans la réponse, et le contrôleur écrit le fichier. `spec-yagni-checker` obéit aux mêmes
interdits et rend aussi son rapport dans sa réponse.

### Contrôle sans verdict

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

### PHP : outil `LSP` (plugin `php-lsp`, Intelephense)

Dans un projet PHP, l'outil `LSP` sert à chaque étape qui cherche ou modifie un symbole : portée de la spec et usages de
l'étape 1b (`findReferences`, `incomingCalls`, `workspaceSymbol`), implémentation (signature et type réels par
`hover`/`goToDefinition` avant d'appeler une classe, appelants par `findReferences` avant de changer une signature ou de
supprimer une classe), review finale (lecteurs oubliés). Le brief de l'implémenteur et la consigne du reviewer Opus le
rappellent. Il **complète le grep sans le remplacer** : il manque les appels dynamiques (`$this->{$m}()`, routes,
chaînes, gabarits, JS) et les propriétés non typées. Il n'indexe que le dépôt où la session a démarré : feature dans un
worktree → session lancée depuis le worktree, sinon `LSP` lit le code de `main` sans le dire (vérifier qu'un symbole de
la branche est trouvé). Erreur « no server » → `volta install intelephense` (ou `npm install -g intelephense`), puis
redémarrer la session.

### Angular : skill `angular-developer`

Dans un projet Angular, l'invoquer au plan, à l'implémentation et à la review finale dès que le code front touche une
API Angular (signals, `linkedSignal`, `resource`, formulaires, DI, routage, ARIA, tests de composants) ; le brief de
l'implémenteur et la consigne du reviewer Opus le rappellent. Une retouche de CSS ou de libellé n'en a pas besoin. Les
conventions du projet (`AGENTS.md` du front) priment : ses consignes `ng generate` et `ng build` cèdent à la
vérification du projet.

### Interface : skill impeccable

Dans un projet qui a `PRODUCT.md`, `DESIGN.md` ou `.impeccable/` (à la racine du dépôt principal ou du sous-projet du
fichier), toute édition d'un fichier de rendu (liste du § « Dosage des reviews » de `reviews.md`), par la session ou un
agent, correction de review comprise, se fait skill `impeccable` chargé : `impeccable context` une fois par session, une
fois par agent (directives init ou doctor ignorées ; il n'écrit rien), puis, dans le dossier du skill,
`reference/craft-floor.md` lu juste avant la première édition. `sdd-implementer` le fait de lui-même. Sans ces fichiers,
l'édition se fait sans le skill ; l'audit du « Dosage des reviews » de `reviews.md` passe quand même.

### Grille qualité (plan, implémentation, review Opus)

Grille du projet (WORKFLOW.md, ou un AGENTS.md qui en tient une complète) si elle existe, sinon
`~/.claude/grille-qualite.md`, adaptée au langage et amendée par les conventions de l'`AGENTS.md` du projet.
