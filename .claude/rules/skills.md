---
paths:
  - "global/skills/**"
  - "global/agents/*.md"
  - "global/*"
  - "CLAUDE.md"
  - ".claude/rules/*.md"
---

# Règles et skills

- Règle ou hook touché : avant le premier push, lancer `bin/rule-copies` sur ses formulations, sa conclusion, les
  commandes qui produisent l'objet visé (`gh pr create`, `git commit`…), les décomptes qu'elle rend faux (« les deux
  reviews »), l'objet et les exemptions d'un seuil changé, et les phrases de l'ancienne décision (fragments courts,
  chacun sur une ligne, jamais un mot seul comme « hors »), puis relire le titre et la description de la PR (hors du
  périmètre du script). Règle de `feature` : la reporter dans `bugfix` avec sa condition d'application. Agent dont le
  rôle ou le brief change : mettre à jour `description`, entrée, lecture et réponse. Bloc commun collé dans plusieurs
  agents : relire d'abord les interdits de chacun (outils, arbre, lecture à la référence), le bloc les respecte tous.
- Règle de cas (pile, draft, état…) : avant chaque push qui la change, correctif de review compris, rejouer sa condition
  sur le cas réel tel que sa source l'écrit (spec, sortie de l'outil ; la PR du bas d'une pile a main pour base).
- Skill qui gagne un mode, un état ou un effet : écrire avant le 1er push chaque action par état, entrée et sortie.
- Phrase de skill ou d'agent portant une garde (repli, refus) : son `assert_contains`, rouge sans elle, dans la même PR.
- Skill ou agent neuf, pas encore installé : recette réelle par `claude -p -- "/<skill>"` dans un dépôt jetable où
  `.claude/skills/<skill>` et `.claude/agents/<agent>.md` lient la branche (`.claude/` dans `.git/info/exclude`),
  sans `install` ; les hooks de `~/.claude` y demandent `--settings '{"disableAllHooks":true}'`. Juger un agent (modèle,
  effort, réponse) : `<session>/subagents/agent-*` (`.meta.json` : `agentType` ; `.jsonl` : appel `SubagentHandback`).
