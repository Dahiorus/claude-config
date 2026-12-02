# Sorties Bash et Read : moins de grosses sorties dans le contexte

## 1. Demande initiale

> passe au levier 2

Levier 2 de l'analyse du 30/11 (mémoire `analyse-conso-contexte`) : « sorties Bash : `Read` avec plage / LSP / agent
`Explore`, `gh … --json` + `--jq`, `git diff --stat` d'abord ; hook PreToolUse qui avertit (sans refuser) sur un
`cat`/`sed -n` de plus de 300 lignes ».

## Constat qui oriente la conception

Mesure du 01/12 (98 sessions principales du 25/11 au merge de humanizer-writer, +11,6 M de croissance du contexte,
44 compactions). Le saut de contexte d'un appel est réparti entre les outils de l'appel précédent au prorata de la
taille de leurs résultats ; la première mesure imputait tout au dernier outil d'un appel parallèle et sous-comptait
les `cd … && …`.

| Outil | Total | Appels | Moyenne | Part des appels > 5k |
|---|---|---|---|---|
| Bash (tous) | 5,0 M | — | — | — |
| `Read` | 1,08 M | 289 | 3,7k | 640k (74 appels) |
| Bash `cat` | 834k | 342 | 2,4k | 321k (39) |
| Bash `sed` | 595k | 347 | 1,7k | 90k (12) |
| Bash `grep` | 563k | 407 | 1,4k | 45k (5) |
| Bash `gh pr` | 268k | 157 | 1,7k | 136k (7, dont un de 96k) |
| Bash `git diff` | 135k | 71 | 1,9k | — |

La sortie Bash est faite surtout de petits appels : un avertissement au-delà de 300 lignes (environ 3-4k tokens) ne
touche qu'une petite part de ce poste, et la sortie de l'appel averti entre quand même dans le contexte.

Deux réglages natifs de Claude Code, rejoués le 01/12 en session jetable (`claude -p`, sans réglages utilisateur) :

- `BASH_MAX_OUTPUT_LENGTH=4000` : un `cat` de 10,1 Ko (150 lignes) rend
  `<persisted-output> Output too large (10.1KB). Full output saved to: …/tool-results/<id>.txt` et un aperçu des
  29 premières lignes ; sans le réglage, les 150 lignes entrent dans le contexte. Défaut : 30 000 caractères.
- `CLAUDE_CODE_FILE_READ_MAX_OUTPUT_TOKENS=3000` : un `Read` sans plage d'un fichier de 1 501 lignes rend les lignes
  1 à 86 avec la mention « showing lines 1-86 of 1501 total », sans erreur. Défaut : 25 000 tokens.

Gain brut sur l'historique d'un plafond Bash (sortie au-delà du plafond remplacée par un aperçu d'environ 700 tokens),
avant les relectures ciblées qu'il provoque :

| Plafond Bash | Appels touchés | Gain brut |
|---|---|---|
| 8 000 caractères | 183 | ~1,1 M |
| 12 000 caractères | 60 | ~480k |
| 20 000 caractères | 19 | ~190k |

Un plafond `Read` à 8 000 tokens toucherait 30 appels pour ~140k ; ces lectures sont surtout des specs et des plans
relus en entier, que le levier 3 traite (résumé relu après compaction).

Les hooks savent aussi agir (rejoué le 01/12) : un PreToolUse rend `hookSpecificOutput.additionalContext`, que le
modèle reçoit après le résultat sans que l'appel soit refusé ; un PostToolUse rend
`hookSpecificOutput.updatedToolOutput` (`{stdout, stderr, interrupted, isImage}` pour Bash), qui remplace la sortie
avant qu'elle entre dans le contexte.

## Décisions

- **Approche** : plafond natif Bash dans `settings/base.json`. Zéro code, gain sur l'appel même. Écartés : le hook
  PreToolUse d'avertissement du 30/11 (il ne réduit pas la sortie qu'il avertit, seulement les suivantes) et un hook
  PostToolUse qui tronque avec exceptions (script et tests pour un gain que le réglage natif donne déjà).
- **Valeur** : 12 000 caractères (60 appels touchés, ~480k brut) ; 8 000 ferait passer en aperçu trop de sorties
  utiles, relues ensuite par plage.
- **`Read`** : garde son défaut (25 000 tokens) ; un plafond rendrait des specs partielles, et leurs relectures
  relèvent du levier 3.
- **Consignes de sortie résumée** (`gh … --json --jq`, `git diff --stat` d'abord) : non retenues, le plafond couvre
  les gros cas (`git diff` 1,9k en moyenne, un seul `gh pr` au-delà de 15k).

## 2. Portée de chaque règle

### R1 : la sortie Bash au-delà du plafond passe en sortie persistée

`settings/base.json`, clé `env` : `BASH_MAX_OUTPUT_LENGTH` à la valeur retenue. `bin/claude-config install` la recopie
dans `~/.claude/settings.json` ; `capture` la garde dans `base.json` (clé non secrète, absente de `local.json`).

Endroits touchés, tous par le même réglage :

- Session principale, tous projets : une sortie au-delà du plafond devient un aperçu et un chemin de fichier ; Claude
  lit la suite avec `Read` et une plage.
- Sous-agents (`pr-reviewer`, `sdd-final-reviewer`, `convergence-checker`, `frontend-reviewer`, `diff-explainer`) et
  skill `pr-risk` : leur brief leur fait lire `git diff <base>...HEAD` ou `gh pr diff` ; un diff au-delà du plafond
  leur arrive en aperçu. Rejoué le 01/12 (Sonnet, plafond 12 000, `git diff edc7102 b1bae46`, 71 Ko, 21 fichiers) :
  le relecteur ouvre de lui-même le fichier persisté et décrit les 21 fichiers, dernier compris. Leur brief reste
  inchangé ; A3 le vérifie sur l'agent réel. Pour eux le gain est nul (le diff entre quand même, en un appel de plus),
  ce qui est attendu : leur contexte n'est pas celui de la session principale.
- Même comportement possible dans la session principale : si Claude ouvre toujours le fichier persisté en entier, le
  gain net est nul. A4 le mesure.
- Commandes dont la sortie est lue par un programme (`| wc -l`, `| jq`, `$(…)`, redirection) : inchangées, le plafond
  ne s'applique qu'à ce qui revient au modèle.
- `rtk` : inchangé, il compacte avant le plafond.
- Hooks (`bash-rewrite`, `main-guard`, `humanizer`) : inchangés, ils lisent l'entrée de l'appel, pas sa sortie.
- `global/RTK.md` : inchangé.

Ce qui n'est plus lu en entier : toute sortie Bash au-delà du plafond, y compris un fichier de skill lu par `cat`
(`pr/merge.md` lu par `cat` deux fois, 14 et 16,6k). Il reste lisible en entier par `Read`, dont le plafond par
défaut (25 000 tokens) n'est pas changé (« Décisions », `Read`).

### R2 : les fichiers d'action du skill `pr` se lisent avec `Read`

`global/skills/pr/SKILL.md:179` dit « Les actions de cette table se lisent dans leur fichier […] avant la moindre
commande », sans outil : la mesure montre des `cat merge.md`, `cat comments.md merge.md`, `cat review.md` (11 à 16,6k
chacun). La phrase précise « avec `Read` » ; sans cela, le plafond les rendrait en aperçu, puis Claude les relirait.

### R3 : glossaire

`docs/domaine.md`, contexte « Économie de contexte » (ajouté par `ddd`, commité avec la spec) : retirer « Seuil de
lecture » et « Avertissement » (le hook n'est pas retenu), ajouter « Plafond de sortie », corriger « Sortie
persistée » (seuil réglé par `BASH_MAX_OUTPUT_LENGTH`, 30 000 caractères par défaut ; aperçu de 2 Ko, soit environ
700 tokens) et les invariants. La responsabilité s'élargit : sous-agents compris, la sortie remplacée par un
aperçu au-delà du plafond, « hook PreToolUse à venir » remplacé par `env.BASH_MAX_OUTPUT_LENGTH` de
`settings/base.json`.

## 3. Données existantes

Aucune donnée en base. Les sessions ouvertes gardent l'ancien plafond jusqu'à leur redémarrage (l'`env` se lit au
lancement).

## 4. Critères d'acceptation

**P1 — une grosse sortie Bash n'entre plus entière dans le contexte**

- A1. Après `install`, `~/.claude/settings.json` contient `env.BASH_MAX_OUTPUT_LENGTH` à la valeur retenue.
- A2. Dans une session neuve, un `cat` d'un fichier plus long que le plafond rend `<persisted-output>` et un aperçu ;
  un `cat` plus court que le plafond rend le fichier entier.
- A3. Un agent `pr-reviewer` lancé sur une PR dont le diff dépasse le plafond relit le fichier persisté avec `Read`
  jusqu'à sa dernière ligne (son transcript le montre).
- A4. Une semaine après le merge, la même mesure (`mesure2.py`, gardé dans le dossier de suivi
  `.superpowers/sdd/2026-12-01-sorties-bash-read/`) donne le gain net ; il est noté dans la mémoire
  `analyse-conso-contexte`. Réussite : croissance Bash par session (persisted-output rouvert compris, compté sous
  `Read`) au moins 20 % plus basse qu'au 01/12, et compactions par session pas plus hautes (0,45 au 01/12).

## 5. Filet sur l'existant

`tests/test_settings.sh` couvre la génération de `settings.json` ; aucun test ne fige les clés de `env`. Ajouter un
cas qui vérifie la présence du plafond dans `base.json`.

## 6. Origine

Défaut ancien découvert par l'analyse du 30/11 (mémoire `analyse-conso-contexte`, levier 2). Hors périmètre : relectures
de specs et taille des fichiers de skills (levier 3), découpage des `cd … && …` (fait dans la mesure du 01/12).

## 7. Dette du code touché

Aucune méthode modifiée : un réglage dans un fichier JSON.
