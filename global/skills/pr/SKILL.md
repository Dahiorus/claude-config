---
name: pr
description: Use when the user invokes /pr, or asks to clean up forgotten worktrees (« ménage des worktrees »), to list the current repo's pull requests (or those awaiting my review) or act on one — show, check out, test, push and open (draft included), squash, rebase, recette, merge, rewrite its description, review it or address its review comments (« pousse et crée la PR », « pousse en draft », « squash et merge », « relis la PR 114 », « quelles PR dois-je relire ? », « traite les commentaires de alice »).
model: sonnet
argument-hint: "list | worktrees | <n°|branche> [action…] [consigne]"
---

# PR

Sans `/pr`, l'action vient de la demande : `squash`, `rebase`, `merge` et `review` seulement si l'utilisateur les
nomme, jamais déduites, hors la suite sans relecture humaine de `push.md` (elle lance `review` elle-même).

`view` par défaut. Plusieurs actions à la suite (`/pr 81 squash update-desc`, `/pr push recette`) s'exécutent dans
l'ordre, arrêt au premier échec ; chaque action attend la fin de la précédente, agents compris (`review comments` :
`comments` ne lit les fils qu'une fois la review publiée ; sur sa propre PR, la paire reprend selon l'étape 6 de
`comments.md`). Le texte libre qui suit les actions est une consigne pour elles (« en mode boîte noire », « la partie
front », « de amercadal »). La PR est cherchée dans le dépôt courant uniquement, sauf `worktrees`, qui parcourt tous les
dépôts avec un jeton par dépôt pris dans le script. Le compte gh vient du profil du projet par le jeton de session que
le plugin `profile` exporte : les commandes `gh`, `git push`, `git fetch` et `git pull` partent sans préfixe. Avant la
première d'entre elles, et après tout `cd` vers un autre dépôt, lancer `bash ~/.claude/profile.sh require-token` : s'il
échoue, rapporter sa sortie et s'arrêter. Un `cd` ne change le jeton qu'à l'appel Bash suivant. Projet sans profil :
compte actif. Jamais `gh auth switch`. Sur un dépôt privé, un `fetch` sans jeton répond « Repository not found » et
laisse `origin/main` périmée. En session `EnterWorktree`, Claude Code refuse `git -c …` et `VAR=… git/gh …` : ce skill
n'en écrit pas. Le classifieur du mode auto peut refuser `gh pr merge` et le push forcé de `rebase` et `squash` : donner
alors d'emblée la commande à lancer avec `!`. Seul `switch` change la branche de l'arbre courant, et seulement s'il est
propre : les autres actions travaillent dans l'arbre de la PR, le travail en cours n'est pas touché. Ce skill porte
toutes les étapes d'une PR, qu'elle vienne de `feature`, de `bugfix` ou de `release` ; `~/.claude/skills/feature/tri.md`
reste la référence pour le tri des retours ; la grille qualité est `~/.claude/grille-qualite.md`. Les étapes qui
demandent du jugement (tri des reliquats, découpage d'une PR volumineuse, conflits de rebase, leçons, tri de plus de 3
retours de `comments`) passent par un agent (modèle `sonnet` passé explicitement ; `opus` pour les conflits de rebase et
le découpage au squash), qui rend sa décision : la session l'applique. Agents nommés de `~/.claude/agents` (sauf agent
du projet de même nom, qui prime) : `pr-reviewer` (`review`), `feedback-triager` (`comments`, reliquats de `merge`),
`recette-runner` (`recette`, scénarios rejoués après `merge`), `rebase-resolver` (`rebase`), `lessons-extractor` (leçons
de `merge`) ; `general-purpose` pour les autres.

## Dossier de suivi

La conversation peut être effacée (`/clear`) à tout moment : rien ne s'appuie sur elle d'une invocation à l'autre.
Ce qui doit durer vit dans `<racine>/.superpowers/sdd/<sujet>/`, où `<racine>` est le dépôt principal (premier chemin
de `git worktree list`, même depuis un worktree) et `<sujet>` le nom de la branche sans son préfixe `<type>/`
(`feat/x` → `x`, `feat/x-p2` → `x-p2`). Avant de créer le dossier, lister `<racine>/.superpowers/sdd/` : un dossier
existant pour ce sujet, daté (`2026-11-08-x`) ou non, se réutilise ; on n'en crée pas un second. À la première
écriture, ajouter `.superpowers/` à `$(git rev-parse --git-common-dir)/info/exclude` s'il n'y est pas : sinon `switch` voit l'arbre « pas propre ».

- `final-review.md` : retours de review et commentaires de PR, triés (`feature`, `bugfix`, `comments`) ;
- `recette.md` : chaque recette, datée : environnement, scénarios et résultat, correctifs (SHA), ce qui reste ;
- `ponytail-review.md`, `opus-review.md` : rapport complet de chaque review (`feature` étape 7, `bugfix` étape 8) ;
  `code-review.md`, `security-review.md`, `frontend-review.md`, `impeccable-review.md` pour les angles ajoutés
  (`~/.claude/skills/feature/reviews.md`, « Dosage des reviews ») ; `convergence-N.md` : sortie du tour N de convergence
  (`feature` étape 5b). Écrits par le contrôleur à partir de la réponse de l'agent, dont le brief interdit d'écrire dans
  le dossier de suivi ;
- `lecons.md` : une ligne `- <date> (<action>) [<étiquette>] : <friction ou découverte>` par friction (correction de
  l'utilisateur, commande refusée, piège, consigne oubliée) ou découverte (savoir acquis en route qui aurait fait
  gagner du temps : par exemple commande trouvée, manière de tester qui a marché, convention du code suivie,
  particularité de l'environnement), action facultative. Pas de découverte que la session a reçue du code, de git ou
  d'un fichier lu à chaque session ; refaite sans l'avoir trouvée dans une règle écrite qui la donnait : récidive
  (ci-dessous). Une particularité propre à la machine (chemin local, compte, outil installé ici seulement) est un
  piège : l'écrire tout de suite dans la mémoire du projet (format de `merge.md`, étape 6), pas dans `lecons.md`.
  Étiquette : `méca` (un programme peut vérifier la friction ; une découverte n'est jamais `méca`), `jugement`
  (seule une phrase lue l'évite ou la transmet), `ponctuel` (cas unique sans retour).
  Règle écrite qui couvrait la friction revenue ou la découverte refaite : finir par
  `(récidive : <fichier> « <fragment d'une ligne> »)`. Ajoutée en fin de session sur la branche (`feature` étape 7,
  `bugfix` étape 8, `push`, `squash`, `recette`, `comments`, `rebase`, `merge` avant l'étape 2, à la fin). Rien → rien.

En session `EnterWorktree`, le classifieur du mode auto refuse un Bash qui écrit par heredoc vers le dépôt principal,
et un Write vers le dossier de suivi : écrire dans le scratchpad, puis `cp` vers le dossier.

## Aide

`/pr` ou `/pr help` → afficher ce bloc tel quel, sans rien faire d'autre. Action inconnue proche d'une action connue
(`viw`, `sswitch`) → proposer celle-ci et attendre ; sinon la nommer et afficher ce bloc.

```text
/pr <n°|branche> [action…] [consigne]   PR du dépôt courant, « view » par défaut

  list          liste les PR du dépôt (sans n°) : open par défaut, closed, à relire
  worktrees     retire les worktrees oubliés de tous les dépôts (sans n°)
  view          affiche la PR
  approvals     compte les approbations (objectif : `pr-risk`, lancé sur ta PR si absent ou périmé ; au moins 1)
  switch        extrait la branche ici ; arbre pas propre → propose son worktree
  test          lance la vérification du projet dans l'arbre de la PR
  push          pousse les commits tels quels, crée la PR ou met à jour sa description ;
                puis `pr-risk` et, en Faible, la suite sans relecture humaine (CI, review comments ou comments seul, recette) ;
                « push draft » : travail interrompu, PR en draft avec l'état du plan
  squash        réécrit en un commit (un par pan fonctionnel si PR volumineuse), push forcé
  rebase        rebase sur la base de la PR, résout les conflits (commits réunis si l'un peut revenir), push forcé
  recette       déroule la recette (env. de la PR, sinon local), corrige, pousse ; retours en
                liste numérotée écran + élément + observé + attendu + périmètre
  merge         reliquats faisables traités dans la PR, leçons, squash si besoin, merge en rebase,
                déploiement, nettoyage, pièges et décisions en mémoire
  update-desc   réécrit la description d'après les commits et le suivi
  review        relit la PR (la sienne comprise) avec code-review et, si le front change, une critique de design ;
                évalue sa criticité (relecture humaine requise ?), publie les commentaires et répond aux fils ;
                relecture demandée et rien de nouveau : approuve, ou rappelle ce qui
                retient l'approbation ; attend la revue Copilot si elle est demandée sur GitHub
  comments      traite les fils, commentaires et issues Sonar en attente, corrige, pousse, répond, redemande la relecture
  help          cette aide

Exemples : /pr list · /pr list closed · /pr list à relire · /pr worktrees · /pr 42 · /pr 42 switch · /pr push recette · /pr 42 squash merge · /pr 42 review la partie front
           /pr 42 comments de alice · /pr main switch · /pr push draft
```

## Résoudre la PR

`gh pr view <n°|branche> --json number,headRefName,headRefOid,isCrossRepository,state,isDraft`. Introuvable → le dire et
s'arrêter (PR d'un autre dépôt : lancer `/pr` depuis ce projet). Ne visent pas de PR : `/pr list`,
`/pr worktrees`, `/pr main switch`, et `push` sur une branche qui n'a pas encore de PR (`/pr push` sans référence
vise la branche courante, `main` comprise : voir `push.md`).

## Actions sans arbre

- **`list`** — tableau markdown, rendu tel quel dans la réponse (pas dans un bloc de code) ; liste vide → une phrase
  qui nomme le filtre (« aucune PR ouverte », « aucune PR fermée de alice »), jamais l'en-tête seul ; la consigne se
  traduit en options `gh` (`open` ou « ouvertes » → défaut, `closed` ou « fermées » → `--state closed`, « toutes » →
  `--state all`, « de alice » → `--author alice`,
  « les miennes » → `--author @me`, « à relire » → `--search "review-requested:@me"` (sous jeton de session, `@me` =
  soi ; demandes à une équipe comprises), dépôt courant seulement ; aucune → « aucune PR ne demande ta relecture ») :

  ```bash
  gh pr list --json number,title,headRefName,state,isDraft,author,updatedAt --jq '
    "| N° | Titre | Branche | État | Auteur | Mise à jour |", "|---|---|---|---|---|---|",
    (.[] | "| #\(.number) | \(.title | gsub("\\|"; "\\|")) | `\(.headRefName)` | \(if .isDraft then "DRAFT" else .state end) | \(.author.login) | \(.updatedAt[:10]) |")'
  ```
- **`view`** — `gh pr view <n°>` et rendre la sortie telle quelle.
- **`approvals`** — dernier avis décisif de chaque relecteur (un `COMMENTED` n'annule pas une approbation) :

  ```bash
  gh pr view <n°> --json reviews --jq '[.reviews[] | select(.state != "COMMENTED" and .state != "PENDING")]
    | group_by(.author.login) | map(max_by(.submittedAt)) | map(select(.state == "APPROVED") | .author.login)'
  gh pr view <n°> --json headRefOid,author,comments --jq '.headRefOid as $t | .author.login as $a
    | [.comments[] | select(.author.login == $a) | .body | select(startswith("<!-- pr-risk -->"))] | first // "" | [capture("<!-- pr-risk-humains: (?<n>[0-2]) -->").n] as $n
    | if $n == [] then "absent" elif contains($t) then "\([($n[0] | tonumber), 1] | max) tête" else "2 ancienne-tête" end'
  ```
  Objectif (seconde requête) : `pr-risk-humains` du 1er commentaire `pr-risk` de l'auteur, au moins 1 ; 2 si `absent` ;
  rien si `gh` échoue : le dire, sans rien lancer. `absent` ou `ancienne-tête` sur sa propre PR ouverte, hors draft
  (`author.login` = `gh api user --jq .login`) → skill `pr-risk` invoqué par la session (brief : `push.md`), attendu,
  puis seconde requête rejouée une fois ; toujours l'un des deux → 2, avec l'erreur. Autre PR ou draft → le dire, 2.
  Rapport : `1/1 (alice) → prête pour la QA`, `1/2 (alice) — il en manque 1` ; signaler les `CHANGES_REQUESTED` actifs.
- **`update-desc`** — l'invocation vaut demande de réécrire la description. Sources : le dossier de suivi
  (`recette.md`, `final-review.md`), puis les commits de la PR que la description ne reflète pas encore
  (`gh pr view <n°> --json body,commits,files`). Suivre le format de description du projet (AGENTS.md, CLAUDE.md,
  CONTRIBUTING.md, `.github/pull_request_template.md`), en français, fonctionnelle : elle décrit l'état final de la
  PR, pas l'historique des correctifs, sans détail d'un autre projet (nom, PR, taille, venus d'une autre session). Garder les lignes `Closes #n` (et en ajouter une par issue que la PR règle entièrement, comme `push.md`) et tel quel ce que l'auteur n'a pas écrit (bloc d'un bot de déploiement en
  tête, comme `<span id="carmen">…</span>`), les liens et les sections inchangées ; ne pas toucher au titre. Rien à
  changer → le dire. Sinon texte passé par l'agent `humanizer-writer` puis relu contre le diff (comme `push.md`
  étape 4), `gh pr edit <n°> --body-file <fichier>`, puis rapport : sections modifiées et pourquoi.

## Arbre de la PR (`test`, `push`, `squash`, `rebase`, `recette`, `merge`, `review`, `comments`)

Branche déjà extraite quelque part (`git worktree list` la montre, arbre courant compris) → travailler dans ce chemin ;
PR de fork : seulement le worktree `<racine>.worktrees/pr-<n°>`, jamais un worktree trouvé par le nom de branche.
Sinon worktree `<racine>.worktrees/pr-<n°>`, à côté du dépôt, où `<racine>` est le premier chemin de
`git worktree list` (le dépôt principal) :

1. Worktree absent → `git fetch origin <headRefName>`, puis : branche locale existante →
   `git worktree add <chemin> <headRefName>` (ne pas l'écraser) ; sinon
   `git worktree add <chemin> -B <headRefName> --track origin/<headRefName>`. PR d'un fork (`isCrossRepository`) :
   `git fetch origin pull/<n°>/head` puis `git worktree add --detach <chemin> FETCH_HEAD`.
2. Worktree présent → arbre propre : `git -C <chemin> pull --ff-only` (PR de fork, en HEAD détaché :
   `git -C <chemin> fetch origin pull/<n°>/head` puis `git -C <chemin> merge --ff-only FETCH_HEAD`) ; modifications
   non commitées ou pull refusé : ne rien toucher, le signaler, continuer sur l'état local.

`push` sur une branche sans PR qui n'est extraite nulle part → le dire et s'arrêter.

Préconditions communes à `push`, `squash`, `rebase`, `merge` et `comments` (s'arrêter et le dire si l'une manque) :
branche ≠ `main` (sauf `push`, qui crée alors sa branche) ; arbre propre, ou modifications en cours à intégrer (les lister et demander avant de les commiter) ; PR de fork
ou `state` ≠ `OPEN` → refuser, sauf `push` qui n'a pas encore de PR.

### `test`

Lancer la vérification du projet (commande du CLAUDE.md, installation des dépendances comprise si le worktree est
neuf) dans l'arbre de la PR, sans quitter l'arbre courant. Rapporter le résultat et lire la sortie : rouge se dit rouge.

### Actions à fichier

Les actions de cette table se lisent avec `Read` dans leur fichier, à côté de ce `SKILL.md`, avant la moindre commande.
Plusieurs actions à la suite : lire tous leurs fichiers avant la première commande. Un renvoi vers un autre fichier
(« étape 2 de `push.md` ») se lit au moment où il sert. Fichier introuvable → le dire et s'arrêter, ne jamais agir de
mémoire. Avant la première commande, une ligne de la réponse nomme les fichiers lus (« Lu : `squash.md`, `merge.md` ») ;
un fichier lu plus tard par renvoi a sa propre ligne avant la commande suivante (« Lu : `push.md`, étape 2 »). Sans
elles, l'utilisateur voit que la lecture a sauté. Action hors table (`help`, `view`, `test`…) : pas de ligne « Lu ».

| Action | Lire avant d'agir |
|---|---|
| `switch` | `switch.md` |
| `push` | `push.md` |
| `squash` | `squash.md` |
| `rebase` | `rebase.md` |
| `recette` | `recette.md` |
| `merge` | `merge.md` |
| `review` | `review.md` |
| `comments` | `comments.md` |
| `worktrees` | `worktrees.md` |

Nettoyage d'une branche, après un merge ou une PR fermée sans merge : section « Nettoyage des branches » de
`merge.md`, lue avant la première commande, avec sa ligne « Lu ».

Fichiers de cas, hors table : `push-draft.md`, `push-suite.md`, `merge-pile.md`,
`merge-deploiement.md`, `comments-sonar.md`, `review-fichier.md`. Chacun se lit seulement quand la condition
écrite dans le fichier qui le cite se présente, avec sa ligne « Lu » (renvoi, règle ci-dessus).
