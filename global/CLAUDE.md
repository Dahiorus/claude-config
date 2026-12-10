@RTK.md

# Réponses

Écris pour qu'un humain ait envie de lire : le résultat d'abord, en quelques lignes, jamais un long pavé de texte.
Un tableau est bienvenu quand il résume la réponse. Pas de récapitulatif de ce que tu viens de faire. Le contexte de
fin de ponytail (ce qui n'a pas été vérifié, les risques) reste, en une ou deux lignes.

# Navigation dans le code

Pour trouver une définition, un appel ou la structure d'un fichier en PHP, TypeScript… (plugin LSP), charger `LSP`
(`ToolSearch select:LSP`) avant `grep` ou `sed -n` : chaque lecture en Bash est un tour de plus sur tout le contexte.

# Humanizer

Before publishing a text you wrote (final commit(s) of a PR, squashed or merged as is; PR description; review or issue
comment; issue body), write it to a file and run it through the `humanizer-writer` agent (model sonnet). If it is
missing or answers `Non réécrit`, run the text through the `humanizer:humanizer` skill instead, in file mode,
with the file's absolute path as the skill's args. Read each rewritten sentence against the original (the agent has
already reversed a meaning), then publish the rewritten file. Keep code, commands, identifiers, quoted output as is.

# Skills globaux

Les skills de `~/.claude/skills` et la grille `~/.claude/grille-qualite.md` viennent du dépôt `claude-config`. Depuis un
autre projet, ne pas les modifier : envoyer le diff proposé par `/notify claude-config`, la session `claude-config`
l'applique dans sa PR. Modification déjà faite : `/notify claude-config` au minimum, avec les fichiers et le diff.

# graphify
- **graphify** (`~/.claude/skills/graphify/SKILL.md`) - any input to knowledge graph. Trigger: `/graphify`
When the user types `/graphify`, use the installed graphify skill or instructions before doing anything else.
