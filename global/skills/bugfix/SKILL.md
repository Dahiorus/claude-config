---
name: bugfix
description: Use when the user invokes /bugfix, reports a bug, crash, regression or unexpected behaviour to fix (« corrige le bug… », « ça plante quand… », « régression sur… », a ticket or an error trace), or says « corrige 1 et P2 » on bug-fix work.
argument-hint: "[description | ticket | trace]"
---

# Bugfix

## Principe

Un bug se corrige à sa cause, et un test qui échouait avant le prouve. Pas de spec ni de plan : la référence est le
comportement attendu, donné par l'utilisateur ou le ticket. La pression ne raccourcit aucune étape : elle se signale
à l'utilisateur, qui décide.

## Bascule vers `/feature`

S'arrêter, le dire avec le constat et proposer `/feature` dès que la correction :

- change un comportement voulu par une spec ou par les utilisateurs (le « bug » est une règle à changer) ;
- modifie un contrat partagé avec un autre dépôt (API, format d'échange) ;
- touche plusieurs couches, ou plus de ~5 fichiers hors tests.

Comportement attendu absent ou ambigu → le demander, ne pas le choisir.

## Le cycle

| # | Étape | Comment |
|---|---|---|
| 1 | Constat | Citer la demande telle quelle (ticket, trace, retour de recette) : observé, attendu, périmètre. Plusieurs bugs dans la demande → « Plusieurs bugs en parallèle » avant tout : un agent `bug-worker` par cause, jamais par lot (deux symptômes d'une même cause connue : un seul agent). Issue ou ticket ancien : `git log --since=<date de création> -- <fichiers visés>` avant de reproduire, un commit postérieur peut l'avoir déjà réglé |
| 2 | Branche | `fix/<sujet>` depuis `origin/main` à jour (`git fetch origin main`, avec le compte du profil, voir `profile`), jamais sur `main` ni sur la branche d'une autre PR. Arbre pas propre → le dire et s'arrêter, sauf si seul le reste à faire est modifié : lire son `git diff HEAD`. Fichier suivi où chaque ligne ajoutée ou retirée ne contient que `(lancée le <date>)`, espaces mis à part → continuer, les marques suivent la branche et se commitent à l'étape 8 ; autre chose (fichier non suivi, point ajouté, rayé ou réécrit, travail d'une autre session) → le lister et demander s'il part avec la branche ; refus → s'arrêter. Si git refuse de basculer (la version commitée du fichier diffère entre la branche courante et `origin/main`) → le dire et s'arrêter, sans stash ni écrasement |
| 3 | Cause | `superpowers:systematic-debugging` : reproduire (test, commande, Playwright) avant de corriger, remonter à la cause racine, puis chercher (grep, LSP) tous les appelants du code fautif et les autres occurrences du même défaut, et décider pour chaque appelant s'il garde l'ancien comportement : un correctif qui change le code partagé (délai, valeur par défaut, erreur levée) change aussi les appelants hors du constat, ce que la description de la PR dit ; correctif qui change une liste fermée (codes, valeurs acceptées) : grep de l'ancienne valeur, messages d'erreur et traductions écrits pour l'ancienne liste compris ; correctif qui change la source d'une valeur (chemin, identifiant) : relire chaque comparaison qui la consomme (égalité, préfixe, clé de cache) ; correctif qui fait envoyer par un écran une donnée que le serveur gardait : dire ce qui arrive quand une page restée ouverte la renvoie après un changement fait ailleurs. Non reproductible → rapporter ce qui a été essayé, ne rien corriger à l'aveugle |
| 4 | Rouge | Un test qui reproduit le bug au plus près de la cause, lancé et vu échouer pour la bonne raison ; sortie gardée pour le rapport. Cause dans le branchement d'un geste à son effet : le test part de l'écran ou du point d'entrée réel et échoue sans le branchement. Résultat qui peut venir de plusieurs sources (paramètre, réglage, défaut) : le test donne à chacune une valeur différente. Bug impossible à tester automatiquement → le dire et décrire la vérification manuelle |
| 5 | Correctif | À la cause, une seule fois, dans le code partagé ; le même défaut ailleurs se corrige aussi (règle générale plutôt que cas). Valeur par défaut ou repli retiré : chercher les tests qui s'appuyaient dessus (attendu `null` ou vide), ils peuvent rester verts sans plus rien prouver : les réécrire, ou les supprimer si leur cas n'existe plus. Rien d'autre : ni refactor ni amélioration en passant. Seuls ajouts : les commentaires que le correctif rend faux se corrigent avec lui (« Commentaires après un changement » de la grille qualité) ; chaque passage de la doc du projet (AGENTS.md, README, glossaire…) que le correctif rend obsolète, trouvé comme dans `~/.claude/skills/feature/plan.md` (**Plan** : grep des termes retirés, « Grep de vérification » de `feature`, et relecture des passages qui décrivent le comportement changé), se met à jour avec lui. Code front qui touche une API Angular → skill `angular-developer`, comme dans `feature`. Fichier de rendu dans un projet qui a `PRODUCT.md`, `DESIGN.md` ou `.impeccable/` → skill `impeccable`, comme dans `feature` (« Interface »). Test au vert |
| 6 | Vérification | Suite complète de tests + analyse statique, sortie lue. Rouge ailleurs → diagnostiquer, pas ignorer |
| 7 | Recette | Bug visible dans une interface : rejouer le scénario du constat sur l'application locale (Playwright), par clics et saisies, ses données vérifiées avant (`~/.claude/skills/pr/recette.md`, étapes 1 et 3, sans l'agent `recette-runner` ; application lancée et arrêtée comme à ses étapes 2 et 6), résultat dans `recette.md` du dossier de suivi. Si le constat renvoie à une maquette ou une planche, la recette la confronte aussi à l'écran, état par état (couleur d'icône, survol, bordures), une capture par état comparée à la planche, comme dans `/pr recette` (`~/.claude/skills/pr/recette.md`, étape 3). Skill ou agent modifié : la recette est un agent neuf qui l'exécute sur un cas réel, et elle se relance sur le texte final après les correctifs de review, avant `/pr push`. Avant la review, un skill modifié passe aussi une recette à blanc : un agent neuf dit ce qu'il ferait dans chaque situation du constat, sans rien pousser ; son brief donne le chemin du `SKILL.md` de la branche (le skill installé peut venir d'une autre) et ne souffle pas la règle visée. Un agent modifié se recette dans une session neuve (`claude -p`) : la session ouverte peut garder son ancienne définition, rien ne se conclut d'elle. Prompt que le code envoie à un agent, et dont l'effet fait doute : le jouer avec un agent neuf sur une copie jetable du fichier réel que ce prompt fait lire ou modifier, sans rien commiter, pousser ni publier. Application native sans navigateur (pas de Playwright, un sous-agent ne peut pas jouer la recette) : rejouer le scénario par un substitut (vérificateur de l'app, commande shell sur les données) ; la recette visuelle est notée « à faire par l'utilisateur » dans `recette.md` du dossier de suivi, d'où `/pr push` la reporte |
| 8 | Review | D'abord commiter le correctif en `WIP` sur `fix/<sujet>`, reste à faire modifié à l'étape 2 compris (déjà fait par un `bug-worker`). Puis le contrôle de conflit avec la base, comme dans `~/.claude/skills/feature/reviews.md` (« Dosage des reviews »), dans l'arbre qui porte `fix/<sujet>` (plusieurs bugs : `git -C <worktree>`, rebase compris). Ensuite, **automatique** : `ponytail:ponytail-review`. Correctif de plus de ~50 lignes hors tests, ou code sensible (sécurité, argent, données) → aussi Opus (`sdd-final-reviewer` ; modèle passé explicitement, l'effort jamais : il vient du frontmatter ; grille qualité `~/.claude/grille-qualite.md`), en parallèle, rejouées hors du dépôt de travail comme dans `~/.claude/skills/feature/reviews.md`. Toujours aussi `pr-risk`, invoqué par la session (depuis un agent, son fork ne publie rien), et ses angles, dosés comme dans `~/.claude/skills/feature/reviews.md` (« Dosage des reviews »), audit `impeccable` (`U1…`, `impeccable-review.md`) d'un diff de rendu compris ; verdict Moyen ou Élevé → Opus aussi, quelle que soit la taille. Grille du projet ou non, la review Opus cherche aussi les erreurs avalées et les tests absents, avec les règles de `/pr review` (`~/.claude/skills/pr/review.md`, étape 2) ; ses gravités deviennent I pour bloquant (C si l'échec perd ou corrompt des données), M pour non-bloquant, M rédigé en question pour question. Écrites dans `final-review.md` du dossier de suivi, rapport complet dans `ponytail-review.md` et `opus-review.md` (skill `pr`, « Dossier de suivi » ; le brief des agents de review leur interdit d'éditer, de commiter ou de changer de branche dans le dépôt de travail, et d'écrire dans le dossier de suivi : le contrôleur écrit ces fichiers à partir de leur réponse, comme dans `feature`, « Interdits des agents de contrôle »), ligne `Relue par Opus` (Opus lancé seulement) et numérotation comme dans `~/.claude/skills/feature/reviews.md`, triées comme dans `~/.claude/skills/feature/tri.md` (« Tri des retours »), une fois les reviews rendues (aucun commit de correctif pendant que l'une tourne) : « à corriger » corrigés d'office, rapport comme dans `~/.claude/skills/feature/tri.md` (« Tri des retours ») ; corriger ce que l'utilisateur retient, chaque point avec son SHA ; une fois tous les correctifs faits, relancer la vérification (étape 6) et, hors skill ou agent, rejouer les scénarios de la recette (étape 7) qu'ils touchent ; leçons de la session dans `lecons.md`, avec leur étiquette (format : skill `pr`, « Dossier de suivi ») |
| 9 | Livraison | Dans l'arbre qui porte `fix/<sujet>` (plusieurs bugs : `git -C <worktree>` à chaque commande), refaire le `WIP` et les correctifs de review : `git merge-base HEAD origin/main`, puis `git reset --soft <SHA rendu>`, écrit en clair (branche déjà poussée : `git merge-base --is-ancestor origin/fix/<sujet> HEAD`, puis `git reset --soft origin/fix/<sujet>`, seuls les commits non poussés sont refaits ; sortie non nulle → la branche distante a d'autres commits : ne pas faire le `reset`, s'arrêter et le dire), et un commit `🐛` au format de `CONTRIBUTING.md`, message passé par l'agent `humanizer-writer` : la cause et le correctif. Reporter son SHA dans `final-review.md` à la place de ceux des commits refaits. Puis skill `pr` : `push` (reste à faire, PR, puis la suite sans relecture humaine en Faible) part seul aux conditions du § « Push automatique » de `pr/push.md`, sinon sur demande explicite ; `recette`, `merge` (leçons, squash, nettoyage, mémoire) sur demande explicite. Correctif qui change un contrat partagé → `notify`. Quand `/pr push` a créé la PR (pas en draft ni à un push suivant : son rapport le dit), la session invoque le skill `explain-diff` sur `#<n°>` après le rapport de `/pr push`, suite sans relecture humaine comprise, sans demander : sa réponse (page privée ou 8 lignes) termine le rapport du bugfix |

Les étapes 1 à 8 s'enchaînent sans demander, puis, sans « à trancher » en attente, le commit de l'étape 9 et le
push aux conditions du § « Push automatique » de `pr/push.md`. Rapport à la fin de l'étape 8 : cause, correctif
(`fichier:ligne`), sortie du test rouge puis verte, vérification, reviews (rapport du § « Tri des retours » de
`~/.claude/skills/feature/tri.md`), ce qui reste.

Une review de l'étape 8 sans verdict, `pr-risk` compris, se relance une fois, puis s'écrit « non lancé » en « à
trancher » `N1…` de `final-review.md`, jamais un verdict, comme dans `feature`, « Contrôle sans verdict » ; un `pr-risk`
« non lancé » vaut le niveau Moyen, donc Opus part.

**Issue de couverture** (la règle est juste, aucun test ne la protège) → rouge par mutation, à l'étape 4 : casser la
règle en production (édition ciblée par motif, jamais par numéro de ligne ; relire le code muté pour vérifier qu'elle
a pris), lancer le test, le voir échouer pour la bonne raison, puis restaurer le code par
`git checkout -- <fichier de prod>` (jamais `git stash`, qui emporte le test non commité ; `git diff` vide hors
tests et reste à faire). L'étape 3 ne reproduit pas de défaut, elle situe la règle non protégée ; l'étape 5 n'a pas de
correctif de prod (seul le test est commité, avec le reste à faire modifié à l'étape 2) ; le commit `✅` et le
rapport le disent, sans cause ni correctif.

**PHP : outil `LSP` (plugin `php-lsp`, Intelephense)**, avec les règles et limites du paragraphe du même nom du
skill `feature` : à l'étape 3, `findReferences`/`incomingCalls` sur le code fautif pour ses appelants, et
`workspaceSymbol` pour les autres occurrences du défaut ; à l'étape 5, `hover`/`goToDefinition` avant d'appeler un
symbole et `findReferences` avant d'en changer la signature. Toujours avec le grep, jamais à sa place ; correctif
dans un worktree → session lancée depuis le worktree.

## Plusieurs bugs en parallèle

Un agent `bug-worker` par cause (`~/.claude/agents`, sauf agent du projet de même nom, qui prime ; modèle `sonnet`
passé explicitement), lancé avec `isolation: "worktree"` (il part de `main`, ce qui convient à `fix/<sujet>`). Claude
Code refuse dans ce worktree toute commande dont il ne peut pas vérifier qu'elle y reste : son brief l'impose donc.
Le brief donne aussi le chemin du dépôt principal et les dossiers et fichiers ignorés par git dont les tests ont besoin
(dépendances installées, assets générés, `local.properties`), à copier dans le worktree avant de lancer les tests :
sans eux la suite est incomplète. Le contrôleur les choisit dans
`git ls-files -o -i --exclude-standard --directory`, lancé depuis le dépôt principal : l'agent ne peut pas y lancer
git. Un environnement à chemins absolus (`.venv` Python) se réinstalle, le brief le dit au lieu de le citer.
Le brief cite aussi les tests déjà écrits qui figent le comportement voisin du bug (contrats d'autres PR), pour que le
correctif ne les casse pas.
L'agent fait les étapes 1 à 7, sans le fetch de l'étape 2. Avant de répondre, il commite sur `fix/<sujet>` (commit
`WIP`, refait à l'étape 9), sinon le worktree disparaît, et rend la branche, le SHA et son rapport. Le contrôleur
fait la review (étape 8) sur `git diff origin/main...fix/<sujet>`, puis la livraison (étape 9).

- Avant de lancer les agents, le contrôleur fait le `git fetch origin main` de l'étape 2, avec le compte du profil.
  L'agent crée sa branche par `git switch -c fix/<sujet> origin/main` : les refs d'`origin` sont partagées entre
  worktrees.
- Reste à faire modifié sans commit dans le dépôt principal : les worktrees ne l'ont pas, aucune branche ne l'emporte.
  Le laisser tel quel et le dire au rapport : il peut bloquer le `git pull` qui suit le merge.
- Lancer les commandes depuis la racine du worktree, sans `cd` vers un autre dossier, sans `git -C` ni
  `rtk git`, sans variable calculée (`D=…; cd $D`, `$(…)`) dans une commande git, sed, php ou gh.
- Modifier les fichiers avec Edit et Write, pas avec un `sed -i` ou un heredoc python.
- Ne rien écrire dans le dépôt principal : le rapport revient dans sa réponse, et le contrôleur l'écrit dans
  le dossier de suivi.

## Excuses et réalité

| Excuse | Réalité |
|---|---|
| « Le correctif est évident, pas besoin de reproduire » | Sans reproduction, on ne sait pas qu'on corrige le bon défaut. |
| « J'écris le test après le correctif » | Un test jamais vu rouge ne prouve rien. |
| « Je protège ce seul appel » | Corriger la cause dans le code partagé, et les autres occurrences. |
| « Tant que j'y suis, je nettoie ce fichier » | Hors périmètre : une autre PR. |
| « L'attendu est sûrement celui-ci » | Le demander. |
| « Ça touche trois couches mais reste un bug » | C'est une feature : `/feature`. |

## Signaux d'alarme

- Modifier le code avant d'avoir reproduit le bug.
- Un `try/catch`, un `if (x != null)` ou un délai ajouté sans cause identifiée.
- Un test existant modifié pour passer au vert sans raison écrite.
- Pousser hors des conditions du § « Push automatique » de `pr/push.md`, ou merger sans demande explicite.
