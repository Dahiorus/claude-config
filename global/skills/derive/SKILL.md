---
name: derive
description: Use when the user invokes /derive, or asks whether the project's CLAUDE.md, AGENTS.md, rule files (.claude/rules/) or glossary (docs/domaine.md) still match the code (« rapport de dérive », « la doc est-elle à jour ? », documentation drift).
---

# Derive

Rapport de dérive : confronte les documents de référence du dépôt au code et ne liste que les dérives, chacune
prouvée. Rien n'est modifié : ni document, ni code, ni commit. Le rapport ne dit pas qui a raison, du document ou
du code.

## Documents de référence

`git ls-files` à la racine du dépôt courant, puis :

- chaque fichier de motif `(^|/)CLAUDE\.md$` ou `(^|/)AGENTS\.md$`, à toute profondeur ;
- chaque fichier de règles, de motif `(^|/)\.claude/rules/.*\.md$`, avec ou sans `paths:` ;
- `docs/domaine.md` s'il existe, ou le glossaire que désigne le skill `ddd` (« Le glossaire »).

Exclus : un fichier sous un dossier `templates/` (gabarit qui décrit un autre projet), la mémoire de Claude, le
`CLAUDE.md` global de l'utilisateur hors dépôt. Un `CLAUDE.md` « global » versionné dans le dépôt est un document de
référence comme les autres : les noms qu'il cite vivent dans le dépôt.

Hors dépôt git, ou aucun document : le dire et s'arrêter, sans agent.

## Lecture

Le code lu est l'arbre de travail de la branche courante. L'en-tête du rapport donne la branche, le SHA de `HEAD` et,
si `git status --short` n'est pas vide, « arbre modifié ».

## Agents

Un agent `derive-checker` par document, tous lancés dans un même message, avec le modèle **Sonnet** passé
explicitement. L'agent du projet de même nom prime sur celui de `~/.claude/agents`.

Brief, rien de la conversation : le chemin du document, la liste de tous les documents de référence, la racine du
dépôt.

Plus de 10 documents : donner leur nombre et demander avant de lancer ; sans accord, rien ne part.

## Sans verdict

Une réponse sans la ligne `Verdict :` (erreur, délai, réponse vide ou coupée) est relancée une fois, avec le même
brief et le même modèle. Toujours sans verdict : la section du document dit « non lancé » avec la cause,
jamais « aucune dérive ».

## Rapport

Dans la réponse de la session, sans fichier écrit :

- l'en-tête (« Lecture ») ;
- une section `## <document>` par document qui dérive ou non lancé ; chaque dérive y est numérotée une fois pour
  tout le rapport (`D1`, `D2`…), sur une ligne : catégorie, ce que dit le document, ce que fait le code, les deux
  preuves. Un même point d'entrée non documenté rendu par deux agents ne compte qu'une fois, dans la section du
  premier document dans l'ordre de `git ls-files` ;
- une ligne finale pour les documents sans dérive (« Aucune dérive : `CLAUDE.md`, `api/AGENTS.md` ») ;
- une ligne qui propose d'envoyer au reste à faire les dérives choisies (« lesquelles ? D1, D3… »).

Sans aucune dérive ni document non lancé : l'en-tête et la ligne « Aucune dérive : … » seuls, sans proposition.

Rien de ce qui concorde n'apparaît : ni affirmation vérifiée, ni résumé de ce qui marche.

## Vers le reste à faire

Les dérives que l'utilisateur désigne deviennent des points par l'action `add` du skill `todo`, une par dérive, avec
ses deux preuves et l'origine « rapport de dérive du <date> ». Chaque point va dans la section « Corrections », avec
« doc ou code à aligner » dans son texte : le rapport ne dit pas lequel a tort. Sans réponse, rien n'est écrit.

## Signaux d'alarme

- Corriger un document ou le code.
- Dire qui a raison, du document ou du code.
- Lister ce qui concorde.
- Écrire au reste à faire sans réponse de l'utilisateur.
