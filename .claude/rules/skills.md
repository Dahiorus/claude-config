---
paths:
  - "global/skills/**"
  - "global/agents/*.md"
  - "global/*.md"
  - "CLAUDE.md"
  - ".claude/rules/*.md"
---

# Règles et skills

- Règle ajoutée ou changée : avant le premier push, grepper ses formulations et ses copies (`global/skills/*/`,
  `global/agents/`, spec, `docs/domaine.md`, `CLAUDE.md`, `.claude/rules/`, titre et description de la PR), les
  commandes qui produisent l'objet visé (`gh pr create`, `git commit`…), les décomptes qu'elle rend faux (« les deux
  reviews »), l'objet et les exemptions d'un seuil changé, et les phrases de l'ancienne décision (« hors »,
  « inchangé »). Règle de `feature` : la reporter dans `bugfix` avec sa condition d'application (un renvoi « comme
  dans `feature` » la recopie, sinon il s'applique partout). Agent dont le rôle change : mettre à jour sa
  `description`. Bloc commun collé dans plusieurs agents : relire d'abord les interdits de chacun (outils, arbre,
  lecture à la référence), le bloc doit les respecter tous.
- Règle de cas (pile, draft, état…) : rejouer sa condition sur le cas réel visé avant le premier push (la PR du bas
  d'une pile a main pour base).
- Skill qui gagne un mode ou un état d'objet (draft…) : avant le premier push, écrire ce que fait chaque action du
  skill dans chaque état, entrée et sortie comprises.
- Skill ou agent neuf, pas encore installé : recette réelle par `claude -p "/<skill>"` dans un dépôt jetable où
  `.claude/skills/<skill>` et `.claude/agents/<agent>.md` lient la branche (`.claude/` dans `.git/info/exclude`),
  sans `install` ; les hooks de `~/.claude` y demandent `--settings '{"disableAllHooks":true}'`.
