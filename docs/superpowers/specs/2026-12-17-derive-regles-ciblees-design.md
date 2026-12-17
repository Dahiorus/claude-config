# `/derive` contrôle les fichiers de règles

## But

Depuis la PR #249, une partie des règles de `CLAUDE.md` vit dans `.claude/rules/*.md`. `/derive` ne lit que les
`CLAUDE.md`, les `AGENTS.md` et le glossaire : un fichier ou une commande que ces règles citent peut disparaître du
code sans que le rapport le dise. Les fichiers de règles deviennent des documents de référence comme les autres.

## 1. Demande initiale

`/feature`, qui reprend le point 15 des Features de `docs/reste-a-faire.md` :

> **`/derive` ignore `.claude/rules/`** : les règles ciblées ne sont pas contrôlées contre le code, alors qu'elles
> l'étaient dans `CLAUDE.md`. Ajouter ces fichiers aux documents de référence (`derive/SKILL.md`, sa
> `description`, `derive-checker`, `docs/domaine.md`). Pertinence : rare, gêne, correctif petit. (PR #249, review)

Vocabulaire : contexte « Dérive doc/code » de `docs/domaine.md` (document de référence, dérive, nom introuvable) et
« Règle ciblée » du contexte « Leçons ».

## Approches

| Approche | Pour | Contre |
|---|---|---|
| **A. Un motif de plus dans la liste des documents de référence** (retenue) | La demande le nomme ; un agent par document, rapport et seuil restent tels quels | Un agent de plus par fichier de règles |
| B. Joindre les règles au document `CLAUDE.md` voisin, lues par le même agent | Moins d'agents | Change le brief, la numérotation et « une section par document » pour un gain faible (2 fichiers ici) |

## Règles

**R1 — Documents de référence.** S'ajoute à la liste du skill chaque fichier versionné de motif
`(^|/)\.claude/rules/.*\.md$`, à toute profondeur. Claude Code lit les sous-dossiers de `.claude/rules/` et charge au
démarrage une règle sans `paths:` (documentation « memory ») : elle décrit le code autant qu'une règle ciblée, elle
est donc lue aussi. Les exclusions actuelles s'appliquent telles quelles : `templates/`, fichier non versionné, règles
de `~/.claude/rules/`, hors dépôt.

**R2 — Motifs de `paths:`.** Un motif de `paths:` dit quand charger la règle, il n'affirme rien sur le code :
- il n'est jamais un « nom introuvable ». L'agent cherche chaque nom cité par `git grep` ; un motif valide comme
  `global/*-hook.sh` n'est écrit nulle part ailleurs et sortirait à tort ;
- il n'est pas un « dossier cité » pour la logique non documentée. Seul le texte de la règle cite des dossiers.

Un motif qui ne vise plus aucun fichier n'est donc pas signalé (décision prise dans Plannotator). La règle cesse alors
de se charger sans message ; ce dépôt a déjà un test qui le refuse (`test_rule_paths_match_tracked_files`).

**R3 — Point d'entrée cité par une règle.** La liste passée à chaque agent contient désormais les règles : un point
d'entrée mentionné seulement par l'une d'elles devient documenté.

**R4 — Terme.** Un **fichier de règles** est un fichier versionné de `.claude/rules/`, ciblé ou chargé au démarrage
(décision prise dans Plannotator). « Règle » désigne déjà une phrase, et « règle ciblée » ne couvre pas un fichier sans
`paths:`. Le terme entre au glossaire, contexte « Dérive doc/code » ; à ne pas dire : « règles du projet ».

**R5 — Point d'entrée documenté ailleurs.** Demande de l'utilisateur après la recette : cinq des six « logiques non
documentées » trouvées dans ce dépôt étaient décrites hors des documents de référence, ou sans besoin de l'être.
N'est plus une dérive un point d'entrée :
- nommé dans un `README.md` versionné (le README reste hors des documents de référence : ses affirmations ne sont pas
  contrôlées) ;
- skill dont le `SKILL.md` a une `description`, que Claude Code charge à chaque session ;
- script que cite un fichier de son skill.

Un hook absent du README et des documents de référence reste signalé.

## 2. Portée

| Endroit | Ce qu'il devient |
|---|---|
| `global/skills/derive/SKILL.md`, `description` | Cite `.claude/rules/` |
| `global/skills/derive/SKILL.md`, « Documents de référence » | Reçoit le motif de R1 |
| `global/skills/derive/SKILL.md`, « Agents », « Sans verdict », « Rapport », « Vers le reste à faire » | Inchangés : ils parlent de « document » ; les règles comptent dans le seuil de 10 |
| `global/agents/derive-checker.md`, `description` | Cite les fichiers de règles |
| `global/agents/derive-checker.md`, « Ce qui se vérifie » | Reçoit R2 |
| `global/agents/derive-checker.md`, « Catégories », logique non documentée | Reçoit R5 |
| `docs/domaine.md`, « Document de référence » | Cite les fichiers de règles ; « Fichier de règles » devient un terme du contexte (R4) |
| `docs/domaine.md`, « Règle ciblée », « Nom introuvable » | Inchangés : leur sens ne bouge pas |
| `docs/domaine.md`, « Logique non documentée » | Reçoit R5 |
| `tests/test_skills.sh`, `test_derive_skill_states_its_guards` | Fige le motif de R1 |
| `tests/test_rules.sh` | Deux nouveaux tests, qui figent R2 et R5 ; `test_rule_paths_match_tracked_files` inchangé |
| `global/skills/pr/merge.md`, `global/agents/lessons-extractor.md` | Inchangés : ils écrivent ou proposent des règles ciblées, ne les contrôlent pas contre le code |
| `docs/reste-a-faire.md` | Features, point 15 rayé |

Rien n'est retiré de ce que le skill lisait.

## 3. Données existantes

Aucune donnée enregistrée. Dans ce dépôt, le rapport passe de 3 documents (`CLAUDE.md`, `docs/domaine.md`,
`global/CLAUDE.md`) à 5, sous le seuil de 10. Un projet qui dépasse 10 avec ses règles voit la demande d'accord déjà
prévue.

## 4. Critères d'acceptation

Une seule story, **P1 — `/derive` contrôle les fichiers de règles**.

- Nominal : une règle qui cite un fichier disparu → « nom introuvable », dans la section de la règle.
- Nominal : une règle sans `paths:` et une règle d'un sous-dossier (`.claude/rules/front/x.md`) sont contrôlées.
- Refus : un motif `paths:` n'est jamais une dérive, qu'il vise un fichier ou non.
- Refus : un point d'entrée d'un dossier visé par un motif, et qu'aucun document ne cite, n'est pas « logique non
  documentée ».
- Refus : un point d'entrée d'un dossier cité par `CLAUDE.md`, que seule une règle mentionne, n'est pas signalé.
- Refus : une règle sous `templates/` ou non versionnée n'est pas lue.
- Combiné : une règle avec un motif sans fichier et un fichier disparu dans son texte → une seule dérive, le fichier.
- Combiné : une règle faite de consignes, avec des motifs → citée dans « Aucune dérive ».
- Combiné : un dépôt sans `CLAUDE.md`, avec une règle seule → la règle est contrôlée, sans arrêt « aucun document ».
- Refus : un script nommé dans le README, un skill avec `description` et un script cité par son skill, dans un dossier
  qu'un document cite, ne sont pas signalés.
- Nominal : un hook que ni le README ni un document de référence ne nomme est signalé.
- Inchangé : hors R5, un dépôt sans `.claude/rules/` rend le même rapport qu'avant.

Les tests figent les phrases du skill et de l'agent. Le comportement se vérifie en recette : `claude -p "/derive"` dans
un dépôt jetable qui contient ces cas, puis un passage sur ce dépôt.

## 5. Filet sur l'existant

Les deux tests de garde actuels (`test_derive_skill_states_its_guards`, `test_derive_checker_states_its_rules`)
figent déjà le texte existant des deux fichiers et restent verts. Aucune caractérisation à ajouter.

## 6. Origine

Point 15 des Features de `docs/reste-a-faire.md` : *régression* de la PR #249, qui a déplacé des règles hors de
`CLAUDE.md` sans étendre `/derive`.

Hors périmètre : les motifs `paths:` sans fichier visé (R2), `CLAUDE.local.md` et les fichiers importés par `@` (non
demandés).

## 7. Dette du code touché

- `test_derive_skill_states_its_guards` (17 lignes) : un motif de plus dans sa liste, sous le seuil de 20.
- `test_derive_checker_states_its_rules` (28 lignes, au-dessus du seuil) : non modifié, les nouvelles gardes vont dans
  leur propre test.
