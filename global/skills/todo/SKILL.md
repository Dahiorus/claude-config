---
name: todo
description: Use when the user invokes /todo, or asks to show, list, update, clean up or add to the project's « reste à faire » (reste-à-faire, TODO, reliquats, features restantes), or to check which leftovers recent commits or merged PRs have fixed.
model: sonnet
argument-hint: "[show|sync [depuis <date|sha>]|add <texte>|done <n°…|« titre »>]"
---

# Todo

Le reste à faire d'un projet vit dans un fichier versionné, qui fait foi. La mémoire de Claude n'est pas une source.
`show` par défaut.

## Trouver le fichier

`git ls-files | grep -iE '(^|/)(reste-a-faire|todo)\.md$'` (la casse varie : `docs/reste-a-faire.md`,
`docs/RESTE-A-FAIRE.md`). Plusieurs → celui de `docs/`, sinon demander. Aucun :

- `show`, `sync`, `done` → le dire et proposer de créer `docs/reste-a-faire.md` ;
- `add` → le créer (`# Reste à faire`, sections `## Features` et `## Corrections`) et le dire.

Suivre les conventions écrites en tête du fichier et celles des lignes voisines : rayer (`~~…~~`) ou retirer une
ligne faite, numérotation, sections, date « Mis à jour le ». Sans convention : rayer et ajouter `(PR #n)`.

## Actions

Point écrit ou reformulé dans le fichier, ou porté dans une issue, quelle que soit l'action : ce que Claude y affirme
du code se vérifie dans le code (écritures et lectures, pas un nom), et d'un service tiers (console, boutique
d'applications, API hébergée) dans son aide officielle, la doc du dépôt ne suffisant pas ; un usage, une portée ou une
priorité que l'utilisateur n'a pas dits se demandent.

- **`show`** — les points ouverts (ni rayés, ni cochés `[x]`), groupés par section, numéros d'origine conservés s'il y en a, une
  ligne chacun : titre et résumé. Puis le total. Pas de vérification du code.
- **`sync [depuis <date|sha>]`** — vérifier chaque point ouvert contre le code, puis mettre le fichier à jour.
  1. Mettre à jour `origin/main` : `git fetch origin main` (pas de refspec explicite : avec `fetch.prune`, il supprime
     `origin/main` une fois sur deux). `origin/main` différent de `FETCH_HEAD` (refspec restreint) → travailler sur
     `FETCH_HEAD` à sa place. Point de départ : l'argument (date ou SHA), sinon le SHA du dernier
     commit de `origin/main` qui touche le fichier (`git log -1 --format=%H origin/main -- <fichier>`). Puis les
     commits (`git log <sha>..origin/main`, ou `--since=<date>` pour une date) et les PR mergées après ce commit
     (`gh pr list -R <owner/repo> --state merged --search "merged:>=<date du commit>"`, `<owner/repo>` tiré de
     `git remote get-url origin`).

     Le compte gh vient du profil du projet par le jeton de session que le plugin `profile` exporte : les commandes
     `gh`, `git push`, `git fetch` et `git pull` partent sans préfixe. Avant la première d'entre elles, et après
     tout `cd` vers un autre dépôt, lancer `bash ~/.claude/profile.sh require-token` : s'il échoue, rapporter sa
     sortie et s'arrêter. Un `cd` ne change le jeton qu'à l'appel Bash suivant. Projet sans profil : compte actif.
     Jamais `gh auth switch`.
     `git fetch` toujours en échec → travailler sur le `main` local et le dire dans le rapport. Fichier déjà modifié sans commit
     (`git status --short <fichier>`) → le signaler, et partir de cette version.
  2. Un point est ouvert tant qu'une partie n'est pas rayée ; le verdict porte sur cette partie. Une ligne qui ne fait
     que renvoyer à un autre point (« voir le point 2 des Features ») n'est pas un point. Pour chacun, lire le code
     actuel qu'il cite (`fichier:ligne`, symbole, route), ou chercher ses symboles et son concept (grep) s'il ne cite
     rien ou si la ligne a bougé : un message de commit ne suffit pas. Verdict : **fait** (preuve : SHA ou PR, et le
     code ; corrigé dans l'arbre sans commit → « fait, non commité » avec `fichier:ligne`), **faux positif** (le code
     ou le contexte de l'application montre que ce n'est pas un défaut, dire pourquoi), **ouvert**, **non vérifiable
     ici** (prod, base, appareil), **à trancher**.
     Plus de 5 points ouverts : la vérification passe par des agents `todo-verifier` (modèle `haiku` passé explicitement ;
     `~/.claude/agents`, sauf agent du projet de même nom, qui prime) lancés dans un même message, un par lot
     d'environ 5 points. Chaque brief donne les points (n°, texte), la liste des commits et PR de l'étape 1, la
     référence de l'étape 1 à lire (`git show <ref>:<fichier>`, `git grep <motif> <ref>` ; l'arbre de travail ne sert qu'au
     « fait, non commité ») et la règle de verdict ci-dessus ; l'agent rend une ligne par point : verdict, preuve (`fichier:ligne`, SHA ou PR).
     Un « fait » sans `fichier:ligne` dans la preuve redevient « ouvert », sauf code supprimé : recherche vide et SHA
     de la suppression. Un « fait » se relit contre le libellé du point avant de rayer : la preuve doit porter sur
     l'objet que le point vise, pas sur un voisin ni sur le défaut qu'il signale.
  3. Specs et PR mergées depuis le point de départ : leurs « hors périmètre » et reliquats absents du fichier sont des
     ajouts à proposer, si « Report » de `~/.claude/skills/feature/tri.md` les retient.
     Ils sont souvent dans le corps des règles plutôt que dans une section :
     `grep -in "hors périmètre\|reliquat"` sur les specs ajoutées ou modifiées par ces commits. Idem pour les
     `TODO`, `FIXME` et `shortcut:` ajoutés par ces commits (`git diff <sha>..origin/main | grep -E '^\+.*(TODO|FIXME|shortcut:)'`,
     avec une date : `<sha>` = `git rev-list -1 --before=<date> origin/main`), sans doublon avec un point existant.
  4. Appliquer : rayer ou retirer les points **faits** (avec la PR), mettre la date à jour. Ne pas toucher aux autres
     verdicts ni aux ajouts proposés : ils attendent la décision de l'utilisateur.
  5. Rapport : un tableau point → verdict → preuve, puis les décisions attendues.
- **`add <texte>`** — chercher d'abord un doublon. Puis la section qui convient (feature ou correction), au format des
  lignes voisines, avec le numéro suivant.
  Point tiré de la mémoire ou d'une autre session : le confronter au code, aux skills et aux agents avant de
  l'écrire (déjà couvert ? une cible ? description exacte ?). La mémoire peut porter l'erreur.
- **`done <n°…|« titre »>`** — rayer ou retirer ces points, avec la PR si elle est connue. Un point sans numéro se
  désigne par son titre. Un numéro peut se répéter d'une section à l'autre : la section nommée fait foi. Titre donné
  avec le numéro → vérifier qu'il correspond. Point introuvable, ambigu ou titre différent → le dire et
  ne pas rayer ce point ; les autres points de la demande sont traités.

## Après une modification

Le fichier reste modifié, sans commit. Sur une branche de feature, il part avec la PR (`/pr push`). Sur `main`, le
dire : ne rien commiter ni pousser sur `main` sans demande.

## Signaux d'alarme

- Déclarer un point fait sur la foi d'un message de commit, sans avoir lu le code.
- Renuméroter : d'autres documents et l'utilisateur citent les numéros (« point 3 », R1 à R15).
- Compléter le fichier de mémoire, ou répondre de mémoire sans relire le fichier.
