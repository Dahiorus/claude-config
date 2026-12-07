# Ménage des worktrees oubliés

## 1. Demande initiale

> **Nettoyer les worktrees oubliés** (agent, skill ou plugin) : ceux de Herdr et des projets. Un worktree se
> supprime quand trois conditions sont réunies : aucun changement depuis 7 jours, contenu identique à la PR associée,
> PR mergée sur main. Aujourd'hui, seul `/pr merge` (`merge.md`, « Nettoyage des branches ») retire les worktrees
> de la branche qu'il merge ; ceux d'une PR mergée ailleurs ou d'une session abandonnée restent.
> (docs/reste-a-faire.md, point 12)

Précision à la relecture de la spec : « dans l'idéal un agent qui se lance à l'ouverture d'une session, à la demande
si besoin ».

## Pourquoi

Les worktrees s'accumulent : 31 dans le registre de renoshield (29 sous `renoshield.worktrees/`, 2 sous
`~/.herdr/worktrees/renoshield/`), 2 dans babel. `/pr merge` ne retire que ceux de la PR qu'il merge, le jour du
merge. Une PR mergée par un collègue, une PR relue en HEAD détaché ou une session Herdr abandonnée laissent le leur.

Objectif : retirer sans y penser ceux qu'aucune session ne reprendra. Anti-objectif : perdre du travail (commit
absent de main, modification, fichier non suivi) ou casser une session encore ouverte.

## Constats sur la machine (rejoués le 2026-12-04)

- Tous les worktrees, Herdr compris, sont inscrits dans le registre de leur dépôt principal (`git worktree list
  --porcelain`) : l'inventaire part du dépôt principal, jamais de `~/.herdr`.
- `git worktree remove` refuse un worktree qui a une modification ou un fichier non suivi, et efface sans le dire
  les fichiers ignorés (`.env`, `vendor/`) : constaté dans un dépôt jetable.
- Un worktree de PR relue est en HEAD détaché (`pr-314` à `pr-344`) : seul son nom `pr-<n°>` donne sa PR.
- Herdr crée deux sortes de worktrees. Le mod `pr-agents` (`~/.config/herdr-app/mods/pr-agents/worktree.js`)
  extrait la branche de la PR dans `~/.herdr/worktrees/<dépôt>/<branche>`, avec `origin/<branche>` pour amont : sa
  branche donne sa PR. Les autres portent une branche locale libre, dont le nom ne désigne pas forcément une PR :
  `~/.herdr/worktrees/renoshield/pr-257`, branche `pr-257`, porte du travail POSO-123 absent de main, alors que la
  PR 257 est POSO-124.
- Après un squash ou un rebase poussé depuis une autre session, l'arbre du worktree diffère de la tête de la PR
  (`pr-355`, `pr-344`, `pr-320`) : l'égalité stricte des arbres ne vaut que pour 3 worktrees sur 22.
- Le critère de `merge.md` (main contient le contenu de la branche) ne tient que le jour du merge : main change
  ensuite (`pr-308`, `pr-311`).
- La dernière entrée du reflog de HEAD d'un worktree se lit par `git -C <worktree> log -g -1 --format=%gd
  --date=iso HEAD` (ex. `pr-199` : 2026-11-09). La date de modification de `logs/HEAD` n'est pas fiable : plusieurs
  worktrees portent la même (`2026-11-24 14:39:28`).
- Un worktree dont le dossier a disparu (`kisscool-poc-save-noramlized-product`) est marqué `prunable` dans le
  registre ; `git worktree prune` l'en retire sans toucher à aucun fichier.
- Les hooks `SessionStart` de `settings/base.json` lancent `~/.claude/*.sh` (ex. `dirty-skills-hook.sh`, matcher
  `startup`) et parlent à l'utilisateur par `systemMessage`.

## Approches

| Approche | Pour | Contre |
|---|---|---|
| **Script lancé par un hook `SessionStart`, en arrière-plan, au plus une fois par jour ; même script derrière `/pr worktrees`** | Aucun jeton dépensé, rien à attendre au démarrage ; règles testables dans le script | Retrait sans confirmation au démarrage : les gardes du classement font toute la sûreté |
| Agent (Haiku) que la session lance à l'ouverture, sur consigne d'un hook | Correspond au mot « agent » de la demande | Dépense des jetons à chaque ouverture ; un agent suit des consignes, un script des règles : rien à juger ici |
| Action `/pr worktrees` seule, à la demande | Confirmation avant tout retrait | Il faut y penser : c'est l'oubli qui a fait accumuler les worktrees |

Retenue : le script lancé par le hook, et `/pr worktrees` à la demande (décision de la relecture, § Déclencheur).

## Conception

Ici, « main » désigne la branche par défaut du dépôt (`origin/HEAD`), décision de la relecture : 11 dépôts sont
parcourus, 9 ont `main`, `bo-database-manager` a `master` et `viva-termino` a `develop`.

### Inventaire

- Dépôts parcourus : chaque dossier directement sous `~/IdeaProjects` qui a un dossier `.git` (dépôt principal).
  Les worktrees Herdr, d'agent et de PR sont trouvés dans le registre de leur dépôt.
- Le dépôt principal (premier arbre du registre) n'est jamais un candidat. Un worktree `prunable` n'est pas classé :
  le retrait lance `git worktree prune` dans chaque dépôt parcouru.

### Classement de chaque worktree

Le script `global/skills/pr/worktrees.sh` rend une ligne TSV par worktree : dépôt, chemin, branche ou `detached`,
PR associée, classe, raison. La première règle qui s'applique gagne :

| # | Condition | Classe | Raison affichée |
|---|---|---|---|
| 0 | Un autre worktree du dépôt est rangé sous lui (`.claude/worktrees/`, ignoré) | gardé | contient le worktree `<chemin>` |
| 1 | Marqué `locked` | gardé | verrouillé |
| 2 | `git status --porcelain` non vide | gardé | modifié ou fichier non suivi |
| 3 | Un processus a son dossier courant dans le worktree (`/proc/*/cwd`) | gardé | session ouverte |
| 4 | Dernière entrée du reflog de HEAD à moins de 7 jours, hors relecture d'une PR mergée | gardé | changé il y a N jours |
| 5 | Aucune PR associée trouvée | gardé | sans PR ; N commits absents de main |
| 6 | PR ouverte | gardé | PR ouverte |
| 7 | PR fermée sans merge, ou mergée sur une base qui n'arrive pas à main | gardé | PR fermée / mergée sur `<base>` |
| 8 | Tête de la PR absente du dépôt, et `git fetch origin pull/<n°>/head` échoue | gardé | tête de la PR #n introuvable |
| 9 | PR mergée sur main, contenu différent de la PR | gardé | contenu différent de la PR #n |
| 10 | PR mergée sur main, contenu identique | oublié | PR #n mergée le <date> |

« N commits absents de main » : `git rev-list --count origin/<défaut>..HEAD`. La tête de la PR (`headRefOid`) peut
manquer au dépôt local (branche distante supprimée au merge, worktree en retard) : elle est alors récupérée par
`git fetch origin pull/<n°>/head`, comme pour une PR de fork (`SKILL.md`, worktree de PR).

Règle 0, ajoutée en review finale : une session isolée lancée depuis un worktree range le sien dans
`<worktree>/.claude/worktrees/`, ignoré, donc absent de `git status` ; retirer le premier effacerait le second et ses
fichiers non suivis.

Décisions de la relecture :
- La raison d'un worktree sans PR donne le nombre de commits absents de main : il dit si le worktree porte du
  travail (Herdr `pr-257` : 7 commits).
- La règle 7 distingue « PR fermée » et « mergée sur `<base>` » : `state` et `baseRefName` viennent du même appel.
- « Mergée sur main » comprend une PR mergée sur une branche dont la PR est mergée, de proche en proche, sur main
  (5 niveaux au plus) ; PR intermédiaire ouverte, fermée ou introuvable, échec de gh → mergée sur `<base>`. Chaque
  base doit être mergée à la même date que la PR qu'elle porte ou après : mergée avant, ce contenu n'a jamais atteint
  main (relecture de la PR, 2026-12-07).
- Seuls les oubliés sont retirés. Un worktree qui ne réunit pas les trois conditions est gardé avec sa raison, et
  se retire à la main ; aucune classe ne propose un retrait au choix.
- « Contenu identique à la PR » : l'arbre de HEAD est celui de la tête de la PR, ou HEAD est un ancêtre de la tête
  de la PR (le worktree est en retard sur elle, rien de local n'en est absent), ou fusionner HEAD dans la tête de la
  PR ne change rien (`git merge-tree`, commits locaux réécrits par un squash ou un rebase ; conflit → différent),
  ou le worktree est une relecture, ou HEAD est publié : commit ou ancienne tête de la PR (push forcé, timeline GitHub), ou contenu dans une branche
  que l'origine porte encore au même SHA (`ls-remote`). Échec de gh ou du réseau → différent. Des commits locaux qui
  ne sont que des `fixup!` restent différents : ils portent du code absent de la PR (décision de l'utilisateur,
  2026-12-07, qui retire la règle des fixups pour avoir moins de code à maintenir).
- « Relecture » : le reflog de HEAD du worktree ne contient que sa création, des `checkout`, des `pull` en avance
  rapide et des `reset` sur HEAD, aucun commit (worktree de `/pr review` sur la PR d'un collègue). Rien n'y est local :
  PR mergée → oublié, sans délai de 7 jours ni comparaison du contenu (décision de l'utilisateur, 2026-12-05 : les
  relectures restaient gardées à vie quand l'auteur avait réécrit ses commits). Reflog vide → pas une relecture.
- « Aucun changement depuis 7 jours » : la dernière entrée du reflog de HEAD du worktree a 7 jours ou plus. Reflog
  vide ou absent : la date du commit de HEAD le remplace (`git gc` vide le reflog d'un worktree inactif depuis
  90 jours : « reflog absent » l'aurait gardé à vie ; décision de la review finale). Le reflog se lit dans le fichier
  `logs/HEAD` du worktree : sans lui, `git log -g HEAD` retombe sur le reflog de la branche (constaté à l'exécution).
- `gh pr view` d'un `pr-<n°>` qui répond que la PR n'existe pas : pas de PR associée (règle 5) ; toute autre erreur
  de gh rend le dépôt non classé (décision du plan).
- Fichiers ignorés (`.env`, `local.properties`, `vendor/`) : leur perte est acceptée, rien n'est vérifié.

La règle 3 n'est pas dans la demande : c'est une garde contre l'anti-objectif. Un terminal Herdr ou une session
Claude peut rester ouvert plus de 7 jours dans un worktree propre ; le retirer lui ôterait son dossier courant. Elle
garde aussi le worktree de la session qui lance le ménage. Limite non vérifiée : une session Claude entrée par
`EnterWorktree` ne change peut-être pas le dossier courant de son processus ; elle reste alors protégée par les règles
2 et 4 (travail en cours ou mouvement de moins de 7 jours).

### PR associée

Cherchée avec le compte gh du profil du dépôt : `profile.sh account <dépôt>`, puis `gh auth token -u <compte>`
passé en `GH_TOKEN` pour ce dépôt seulement. Projet sans profil (`account` vide) : compte actif. Dans l'ordre :

1. branche du worktree : `gh pr list --head <branche> --state all` (la plus récente) ;
2. HEAD détaché sous `<racine>.worktrees/pr-<n°>` : la PR n°. Le nom ne compte que sous ce dossier, jamais pour
   un worktree Herdr ;
3. sinon, pas de PR associée (règle 5).

Compte non connecté, `profile.sh` ou gh en erreur, pour un dépôt : ses worktrees ne sont pas classés, le rapport le
dit et passe au dépôt suivant.

### Retrait

Pour chaque oublié : `git -C <dépôt> worktree remove <chemin>`, sans `--force` (un refus le laisse et le dit).
Puis `git -C <dépôt> worktree prune -v` dans chaque dépôt parcouru, qui purge aussi les dossiers disparus. La
branche locale du worktree n'est pas supprimée : la demande ne parle que des worktrees, et une branche locale reste
récupérable.

Rapport : les retirés (dépôt, chemin, PR, date du merge), le nombre de purgés et de refus, les dépôts non classés
(compte gh), et les gardés en une ligne de décompte par raison. Aucun oublié et rien à purger : « Aucun worktree
oublié », avec le décompte des gardés.

### Déclencheur

À l'ouverture d'une session (matcher `startup`), un hook `SessionStart` lance le script en arrière-plan, détaché,
sans attendre sa fin : le démarrage n'est pas ralenti. Le ménage ne passe qu'une fois par 24 heures, toutes sessions
confondues : le hook prend un verrou (`flock -n` sur le fichier d'état), écrit la date du passage, puis lance le
script ; verrou déjà pris ou dernier passage à moins de 24 heures → rien ne part. Le rapport est écrit dans un
fichier à côté ; le hook de l'ouverture suivante l'affiche en `systemMessage` s'il a retiré, purgé ou refusé quelque
chose, ou s'il liste un dépôt non classé (sinon un jeton gh expiré arrêterait le ménage sans bruit), puis le marque
comme affiché.

À la demande, l'action `/pr worktrees` (fichier `global/skills/pr/worktrees.md`) lance le même script sans délai de
24 heures et affiche le rapport ; elle écrit la date du passage et marque son rapport comme affiché.

Décision de la relecture : le hook retire les oubliés sans confirmation, `/pr worktrees` aussi ; le rapport dit ce
qui est parti. Les gardes du classement protègent le travail ; seuls les fichiers ignorés se perdent, comme décidé.

Réponse de la relecture : « le hook peut lancer l'agent, si je change de machine, je perds le hook, je pense ». Fait
vérifié : le hook ne se perd pas plus qu'un agent. `bin/claude-config install` génère `~/.claude/settings.json`
depuis `settings/base.json`, versionné (`lib/settings.sh`), et relie les agents de `global/agents` (`lib/links.sh`) :
sur une nouvelle machine, hook et agents reviennent par le même `install`.

Décision de la relecture : le hook lance le script lui-même, en arrière-plan, sans agent. Le classement suit des
règles fixes, sans rien à juger ; un agent Haiku dépenserait des jetons à chaque passage pour le même résultat.

## 2. Portée de chaque règle

| Endroit | Ce qu'il devient |
|---|---|
| `global/skills/pr/worktrees.sh` | Nouveau : inventaire, classement, retrait, rapport ; sous-commande pour le hook (délai de 24 heures, lancement détaché, rapport de l'ouverture précédente) |
| `global/skills/pr/worktrees.md` | Nouveau : action `/pr worktrees`, lance le script et affiche le rapport |
| `global/skills/pr/SKILL.md` | Ligne `worktrees` dans la table des actions et dans le bloc « Aide » (« retire les worktrees oubliés de tous les dépôts (sans n°) », plus `/pr worktrees` dans les exemples) ; `argument-hint` et `description` citent `worktrees` (action sans n° de PR, comme `list`). L'en-tête (« dépôt courant uniquement », `require-token` avant tout `gh`) gagne l'exception : `worktrees` parcourt tous les dépôts, avec un jeton par dépôt pris dans le script |
| `settings/base.json`, `hooks.SessionStart` | Nouvelle entrée, matcher `startup`, qui lance la sous-commande du hook |
| `tests/test_pr_worktrees.sh` | Nouveau : classement et retrait sur des dépôts jetables, gh simulé par `make_gh_stub`, délai de 24 heures et rapport du hook |
| `tests/test_skills.sh` | Inchangé : sa vérification table ↔ fichiers couvre `worktrees.md` |
| `tests/test_settings.sh` | Inchangé : il vérifie que `base.json` garde `dirty-skills-hook.sh` et n'a pas `profile.sh` en `SessionStart` ; la nouvelle entrée n'y touche pas |
| `tests/run.sh` | Inchangé : `worktrees.sh` entre dans le motif `*.sh` de shellcheck |
| `global/skills/pr/merge.md`, « Nettoyage des branches » | Inchangé, parce qu'il traite la branche mergée le jour même, avec le critère « main contient la branche », plus strict et juste ce jour-là |
| `mods/profile/scripts/profile.sh` | Inchangé, lu par `account <dossier>` |
| Herdr (`~/.config/herdr-app`) | Inchangé : ses worktrees sont lus dans le registre git ; un terminal ouvert dedans les garde (règle 3). Un dossier retiré peut rester dans sa liste `recent` (`view.json`), comme aujourd'hui pour un dossier supprimé à la main |
| `docs/domaine.md`, contexte « Ménage des worktrees » | « Dans le code » cite le script, le hook et l'action ; classes « oublié » et « gardé », « session ouverte » et invariants repris de cette spec |
| `docs/reste-a-faire.md`, point 12 | Rayé à l'étape 5 |

Lecteurs du TSV et du rapport du script : l'action `worktrees.md` et le hook.

## 3. Données existantes

Les worktrees déjà présents (environ 35) sont classés au premier passage comme les autres : ceux qui réunissent les
trois conditions sont retirés dès ce passage. Les dossiers vides hors registre (`~/.herdr/worktrees/claude-config/`,
`claude-config.worktrees/`) sont ignorés.

## 4. Critères d'acceptation

### P1 — Le ménage retire les worktrees oubliés et dit pourquoi il garde les autres

Une seule story : la demande ne se découpe pas.

Cas nominaux :
- Worktree propre, reflog de 7 jours ou plus, branche avec PR mergée sur main, arbre identique → retiré, absent de
  `git worktree list` ensuite.
- Même cas, HEAD ancêtre de la tête de la PR (arbre différent) → retiré.
- Même cas, commit local réécrit dans la PR (autre SHA, même contenu) puis complété → retiré.
- Même cas, HEAD ancienne tête de la PR avant un push forcé, ou dans une branche de l'origine → retiré ; branche
  supprimée de l'origine (`origin/<b>` local seul) → gardé.
- Même cas, commits locaux tous `fixup!`/`amend!` d'un commit publié de la PR, absents de sa tête → gardé.
- PR mergée sur une branche dont la PR est mergée sur main → retiré ; PR intermédiaire ouverte, ou base mergée sur
  main avant la PR → gardé.
- Relecture dont le reflog porte une ligne sans message autre que la création (`update-ref` sans `-m`) → pas une
  relecture.
- Relecture (HEAD détaché sous `pr-<n°>`, reflog sans commit) d'une PR mergée, récente ou au contenu réécrit depuis
  → retiré ; PR ouverte, commit local ou reflog vide → règles ordinaires.
- Worktree Herdr de `pr-agents` sur la branche d'une PR mergée, mêmes conditions → retiré.
- HEAD détaché sous `<racine>.worktrees/pr-<n°>`, PR n° mergée, contenu identique, vieux → retiré.
- Dossier de worktree disparu → purgé du registre par `git worktree prune -v`, compté dans le rapport.
- Rien à retirer → « Aucun worktree oublié », avec le décompte des gardés par raison.
- Fichier ignoré (`.env`) dans un oublié → retiré quand même.
- Branche locale d'un worktree retiré → toujours présente.

Refus (gardé, avec la raison) :
- Modification suivie ; un seul fichier non suivi.
- Reflog à 3 jours → « changé il y a 3 jours ».
- PR ouverte. Worktree verrouillé. Processus dont le dossier courant est dans le worktree.
- PR fermée sans merge ; PR mergée sur une base qui n'arrive pas à main.
- PR mergée, HEAD avec un commit absent de la PR → « contenu différent de la PR #n ».
- Worktree Herdr `pr-257` sur la branche locale `pr-257` sans PR de cette tête → « sans PR », pas rattaché à la
  PR 257, avec le nombre de commits absents de main.
- Dépôt principal → jamais listé.
- `git worktree remove` refuse → le worktree reste, le rapport le dit.
- Compte gh non connecté pour un dépôt → dépôt signalé, les suivants sont traités. Projet sans profil → compte actif.

Déclencheur :
- Ouverture d'une session, dernier passage il y a plus de 24 heures → le ménage part en arrière-plan, le hook rend
  la main sans l'attendre.
- Dernier passage il y a moins de 24 heures → rien ne part.
- Ouverture suivante, rapport avec au moins un retrait, une purge ou un refus → affiché une fois ; rapport vide de
  tout cela → rien n'est affiché.
- `/pr worktrees` → passe même dans les 24 heures, affiche le rapport ; l'ouverture suivante ne le réaffiche pas
  et ne relance pas de ménage avant 24 heures.
- PR mergée dont la branche distante est supprimée et la tête absente du dépôt → récupérée par
  `fetch pull/<n°>/head`, puis classée ; fetch en échec → gardé, « tête de la PR #n introuvable ».

Cas combinés :
- Non propre + PR mergée + 30 jours → gardé (règle 2 avant 10).
- Propre + PR mergée + identique + reflog à 2 jours → gardé.
- Session ouverte + tout le reste « oublié » → gardé.
- Branche avec PR fermée, sous `<racine>.worktrees/pr-<n°>` d'une PR mergée → la branche gagne : gardé, PR fermée.
- Deux dépôts, l'un au compte refusé, l'autre avec un oublié → l'oublié est retiré, le premier signalé.
- Deux sessions ouvertes dans la même minute après 24 heures → un seul ménage part.


## 5. Filet sur l'existant

`global/skills/pr/SKILL.md` gagne une ligne de table et une exception d'en-tête : `tests/test_skills.sh` vérifie
déjà la table et le plafond de 200 lignes. `settings/base.json` gagne une entrée `SessionStart` sans toucher aux
deux existantes. Aucun autre fichier existant ne change de comportement : pas de test de caractérisation à écrire.

## 6. Origine

- Traité : point 12 du reste à faire, *défaut ancien* (le nettoyage de `merge.md` ne couvre que la PR mergée).
- Hors périmètre : branche locale et branche distante ; dossiers vides hors registre ; dépôts hors de
  `~/IdeaProjects` ; recherche de la PR par SHA (GitHub ne relie plus un commit réécrit à sa PR :
  `commits/<sha>/pulls` vide pour `ad565011`) ; retrait au choix des worktrees gardés.

## 7. Dette du code touché

- `global/skills/pr/SKILL.md` (188 lignes, plafond 200) : la ligne de table, la ligne d'aide, l'exemple et
  l'exception le portent vers 192.
  Reporté : rien à corriger tant que le plafond tient.
- Aucune méthode existante modifiée.
