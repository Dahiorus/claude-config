@RTK.md

# Réponses

Écris pour qu'un humain ait envie de lire : le résultat d'abord, en quelques lignes, jamais un long pavé de texte.
Un tableau est bienvenu quand il résume la réponse. Pas de récapitulatif de ce que tu viens de faire. Le contexte de
fin de ponytail (ce qui n'a pas été vérifié, les risques) reste, en une ou deux lignes.

# Navigation dans le code

Pour trouver une définition, un appel ou la structure d'un fichier dans un langage couvert par un plugin LSP (PHP,
TypeScript…), charger l'outil `LSP` (`ToolSearch select:LSP`) et l'utiliser avant `grep` ou `sed -n` : chaque
lecture en Bash est un tour de plus sur tout le contexte.

# Humanizer

Before publishing a text you wrote (final commit(s) of a PR, squashed or merged as is; PR description; review
comment; issue comment or body), write it to a file and run it through the `humanizer-writer` agent (model sonnet),
then publish the rewritten file once it answers `Réécrit :`. Leave code, commands, identifiers and quoted output as
is. If the agent is missing or answers `Non réécrit`, run the text through the `humanizer:humanizer` skill instead.

# Skills globaux

Les skills de `~/.claude/skills` et la grille `~/.claude/grille-qualite.md` viennent du dépôt `claude-config`. Depuis un
autre projet, ne pas les modifier : envoyer le diff proposé par `/notify claude-config`, la session `claude-config`
l'applique dans sa PR. Modification déjà faite : `/notify claude-config` au minimum, avec les fichiers et le diff.
