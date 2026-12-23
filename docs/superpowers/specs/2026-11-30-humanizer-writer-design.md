# Rédacteur humanizer : le passage humanizer dans un sous-agent

## 1. Demande initiale

> pour humanizer, comment ne l'appeler qu'une seule fois par session ? peut-être l'appeler dans un sous-agent

puis `/feature agent humanizer-writer en sous-agent`.

Contexte chiffré (analyse des sessions du 25 au 30/11, tous projets) : 102 appels du skill `humanizer:humanizer`
dans la session principale, 32 à 37k caractères chargés à chaque appel, soit environ 12k tokens par appel et
1,25 M tokens en tout ; une review `/pr <n°> review` sur cinq de ses 50k tokens de croissance y passe.

## Constat qui oriente la conception

Rejoué le 30/11 (hook temporaire dans `.claude/settings.local.json`, puis retiré) :

| Hook | Entrée reçue |
|---|---|
| PreToolUse `Agent`, session principale | `tool_input.subagent_type`, pas d'`agent_id` |
| PostToolUse `Agent` | appelé au lancement (`status: async_launched`), pas à la fin de l'agent |
| PreToolUse `Skill` dans un sous-agent | `session_id` de la session principale, `agent_id`, `agent_type` (son nom) |
| SubagentStop | `session_id` de la session principale, `agent_id`, `agent_type` |

Un sous-agent peut appeler l'outil `Skill` : `humanizer:humanizer` s'y charge (premier titre lu :
« # Humanizer: remove AI writing patterns »). Sous haiku, le test « Ce n'est pas qu'un outil, c'est une
révolution. » a rendu « C'est une révolution. » : l'outil a disparu du sens.

Conséquence : la garde peut noter le passage au moment où l'agent charge vraiment le skill, sans matcher `Agent`
ni `SubagentStop`. Le point 24 du reste à faire (« `agent_id` d'un appel `Skill` de sous-agent non vérifié ») est
réglé : `agent_id` est présent.

## 2. Portée de chaque règle

### R1 : l'agent `humanizer-writer` fait le passage humanizer hors de la session principale

Nouveau fichier `global/agents/humanizer-writer.md` (lié dans `~/.claude/agents` par `install`, un lien par agent).

- `model: sonnet` dans l'en-tête ; sa `description` finit par « Lancer avec model sonnet, passé explicitement »,
  comme les autres agents.
- En-tête `tools: Skill, Read, Write, Edit, Glob` (liste blanche, à la différence des autres agents de `global/agents/`
  qui utilisent `disallowedTools`). Pas de `Bash` : l'agent ne peut rien publier ni commiter.
- Contrat : le brief donne un fichier (chemin absolu), ou un dossier que `Glob` liste, qui contient le ou les textes
  à réécrire, et ce qui doit
  rester tel quel : gitmoji, préfixe de gravité, citations `> …`, code, identifiants, et la structure du fichier
  (clés JSON des remarques de `review.md`, bloc ` ```suggestion `, `review.md` l. 90-91). L'agent appelle
  `humanizer:humanizer` en mode fichier, réécrit le fichier en place, et répond en une ligne :
  `Réécrit : <fichier>`, `Inchangé : <fichier> — relu, rien à corriger` (pas de repli) ou
  `Non réécrit : <fichier> — <cause>` (échec).
- Plusieurs textes d'une même étape (remarques d'une relecture, réponses de `comments`) vont dans un seul fichier,
  un seul appel : le skill ne se charge qu'une fois.

Décisions : un seul format d'entrée, le fichier (les points de publication en prennent déjà un : `--body-file`,
`git commit -F`) ; la session relit le fichier réécrit. Modèle sonnet : haiku a perdu « outil » au test du Constat,
et le modèle de la session coûte plus pour une réécriture.

### R2 : la garde compte le passage fait par l'agent

`global/humanizer-hook.sh`, branche `Skill` (l. 88-96) : le passage est noté (fichier `mark_file`) quand
`tool_input.skill` vaut `humanizer:humanizer` et que l'appel vient de la session principale (`agent_id` vide,
inchangé) **ou** de l'agent `humanizer-writer` (`agent_type == "humanizer-writer"`). Un autre sous-agent ne compte
toujours pas.

- Lecture du transcript (`recent_passage`) : inchangée. Le transcript de la session principale ne contient que
  l'appel `Agent`, et le lancement ne prouve pas la réécriture ; seul le passage noté compte pour l'agent.
  `$XDG_RUNTIME_DIR` effacé (déconnexion) entre l'agent et la publication → refus, l'agent se relance.
  Écrit en `shortcut:` en tête du hook ; le `shortcut:` de la l. 54 (« le transcript prend alors le relais »)
  précise qu'il ne vaut que pour le skill direct.
- Raison du refus (`deny`) : cite d'abord l'agent `humanizer-writer`, puis le skill direct.
- `settings/base.json` : inchangé (le matcher `Skill` voit déjà les appels des sous-agents), donc
  `tests/test_settings.sh` aussi.
- Commentaires du hook l. 4, 9, 54, 89 : mis à jour.

### R3 : les consignes envoient vers l'agent

Chaque « passé par `humanizer:humanizer` » des skills devient « passé par l'agent `humanizer-writer` ».
`global/CLAUDE.md` est en anglais ; son § Humanizer entier (l. 17-20, issues comprises) devient :

```markdown
Before publishing a text you wrote (final commit(s) of a PR, squashed or merged as is; PR description; review
comment; issue comment or body), write it to a file and run it through the `humanizer-writer` agent (model sonnet),
then publish the rewritten file once it answers `Réécrit :`. Leave code, commands, identifiers and quoted output as
is. If the agent is missing or answers `Non réécrit`, run the text through the `humanizer:humanizer` skill instead.
```

Décision d'exécution : `global/CLAUDE.md` a un budget de 26 lignes (`test_instruction_files_within_line_budget`,
qui ne se relève pas). Le commentaire et le corps d'issue rejoignent donc la première phrase, sans leurs commandes
`gh` : la liste des points de publication reste dans le hook et dans « Texte publié » de `docs/domaine.md`.

Décision : le repli s'écrit. Agent absent (`install` pas rejoué) ou réponse `Non réécrit : … — <cause>` → skill
`humanizer:humanizer` direct dans la session principale. Sans cette phrase, un `Non réécrit` laisserait partir le
texte non réécrit : le passage est déjà noté, l'agent ayant appelé le skill.

| Fichier | Lignes (au 30/11) |
|---|---|
| `global/CLAUDE.md`, § Humanizer | 17-18 (texte ci-dessus) |
| `global/skills/pr/SKILL.md` | 136 |
| `global/skills/pr/comments.md` | 54, 55, 58, 60, 64, 69 |
| `global/skills/pr/merge.md` | 34, 40 |
| `global/skills/pr/push.md` | 47, 53 |
| `global/skills/pr/review.md` | 86, 91, 103 |
| `global/skills/pr/squash.md` | 11 |
| `global/skills/bugfix/SKILL.md` | 37 |
| `global/skills/release/SKILL.md` | 28 |

`review.md` : le JSON des remarques réécrit en place par l'agent passe `jq empty` avant `gh api` (review, point R4) :
un échappement cassé par la réécriture se voit avant le 422 de GitHub.

Inchangés, parce qu'ils ne demandent pas de passage : les marqueurs `# humanizer: sans objet` de
`pr-risk/SKILL.md` (228, 239) et `pr/rebase.md` (16-17) ; `comments.md` 69-70 garde `# humanizer: déjà relu`.
`docs/domaine.md` : terme « Rédacteur humanizer » (ajouté par `ddd`), « Passage récent » étendu à l'appel du skill
par l'agent. `docs/reste-a-faire.md` : point 24 rayé (voir Constat).

## 3. Données existantes

Les fichiers de passage déjà notés dans `$XDG_RUNTIME_DIR/claude-humanizer/` gardent leur format et leur sens.
Rien d'autre n'est stocké.

## 4. Critères d'acceptation

Une seule story, P1 : un texte publié passé par l'agent part sans refus, et le skill ne se charge plus dans la
session principale.

- Appel `Skill` `humanizer:humanizer` avec `agent_type: humanizer-writer` et un `agent_id` → passage noté ; le point
  de publication qui suit est laissé passer.
- Même appel avec un autre `agent_type` (ou sans `agent_type`) et un `agent_id` → rien de noté, refus.
- Appel `Skill` de l'agent à un autre skill → rien de noté.
- Cas combiné : passage de l'agent noté, puis message tapé par l'utilisateur → refus (le passage est antérieur).
- Cas combiné : `agent_type: humanizer-writer` et `session_id` invalide → rien d'écrit hors du dossier.
- Skill direct dans la session principale → toujours accepté (inchangé).
- Raison du refus : cite `humanizer-writer` et `humanizer:humanizer`.
- `global/CLAUDE.md`, § Humanizer : contient la phrase de repli (`Non réécrit` ou agent absent → skill direct).
- Recette, jouée depuis la session contrôleur (un sous-agent ne lance pas d'agent), sur un cas réel (corps de PR
  jetable dans un fichier) : l'agent
  `humanizer-writer`, déclaré avec sa liste `tools:`, reçoit bien l'outil `Skill`, réécrit le fichier, répond
  `Réécrit :`, le hook laisse passer la commande de publication
  simulée, et la session principale ne contient pas le texte du skill.

## 5. Filet sur l'existant

`tests/test_humanizer_hook.sh` couvre déjà la branche `Skill` (`test_humanizer_skill_call_noted_before_transcript`,
`test_humanizer_skill_call_not_noted`) : pas de caractérisation à ajouter. `test_humanizer_skill_call_not_noted`
garde son cas `agent_id = "a1"` sans `agent_type`.

## 6. Origine

- Demande : analyse de consommation de contexte du 30/11 (cette session).
- Point 24 du reste à faire (PR du passage noté à l'appel du skill) : réglé par le Constat.
- Spec `2026-11-20-rappel-humanizer-design.md`, critère « Humanizer appelé par un sous-agent → ne compte pas » :
  remplacé pour le seul agent `humanizer-writer`.
- Hors périmètre : relire les fichiers après compaction et réduire les sorties Bash (même analyse, points 2 et 3).

## 7. Dette du code touché

Branche `Skill` du hook (l. 88-96) : 9 lignes, testée. La condition sur une seule ligne
(`"\(.tool_input.skill)|\(.agent_id)"`) grossit avec `agent_type` : extraite en fonction `noted_skill_call` si elle
dépasse 120 colonnes. Proposé : corrigé dans cette PR.
