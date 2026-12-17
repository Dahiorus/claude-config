# `/derive` contrôle les fichiers de règles — plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal :** les fichiers de `.claude/rules/` sont contrôlés par `/derive` comme les autres documents de référence.

**Architecture :** un motif de plus dans la liste de documents du skill `derive`, une puce dans l'agent
`derive-checker` pour les motifs `paths:`, et les deux `description` à jour. Ni agent, ni catégorie, ni étape en plus.

**Tech Stack :** Markdown (skill, agent), bash (`tests/run.sh`, `assert_contains` de `tests/helpers.sh`).

**Spec :** `docs/superpowers/specs/2026-12-17-derive-regles-ciblees-design.md`

## Découpage en PR

Une seule PR : 4 fichiers hors tests, spec et plan (`derive/SKILL.md`, `derive-checker.md`, `docs/domaine.md`,
`docs/reste-a-faire.md`).

## Global Constraints

- Prose Markdown de 120 colonnes au plus (`md_long_lines`). Frontmatter `description` : une seule ligne, sans limite.
- Terme : « fichier de règles », jamais « règles du projet » (spec R4).
- Commits : `git add <fichier>` un par un, jamais `git add -A` ; `Co-Authored-By: <modèle de l'implémenteur>`.
- `git commit` et `bash tests/run.sh` partent seuls dans leur message, sans autre appel Bash.

## Review Focus

Aucun test automatique ne couvre le comportement du skill ni de l'agent. Les cas suivants se jouent en recette :

- une règle d'un sous-dossier, et une règle sans `paths:` : contrôlées ;
- un motif valide écrit nulle part ailleurs (`src/*-x.sh`) : pas de « nom introuvable » ;
- un dossier visé par un seul motif : ses scripts ne sortent pas en « logique non documentée » ;
- un dépôt qui n'a qu'un fichier de règles : pas d'arrêt « aucun document » ;
- un dépôt sans `.claude/rules/` : rien ne change ;
- une règle sous `templates/` ou non versionnée : pas lue.

## Traçabilité

| Exigence (§ spec) | Task | Test |
|---|---|---|
| R1, motif des documents de référence | 1 | `test_derive_skill_states_its_guards` ; recette |
| R1, exclusions inchangées | 1 | `test_derive_skill_states_its_guards` (`templates/`, existant) ; recette |
| R2, motif ni « nom introuvable » ni « dossier cité » | 1 | `test_derive_checker_ignores_rule_paths` ; recette |
| R3, point d'entrée cité par une règle | 1, par R1 | `test_derive_checker_states_its_rules` (« dans tous les documents de la liste », existant) ; recette |
| R4, terme au glossaire | commit de la spec (`f7c7571`) | `git grep -niE "règles? du projet" -- global/skills/derive global/agents/derive-checker.md` vide |
| R5, point d'entrée documenté ailleurs | après la recette, par le contrôleur | `test_derive_checker_accepts_docs_elsewhere` ; recette |
| § 2, les deux `description` | 1 | les deux tests de la Task 1 |
| § 2, reste à faire | étape 5 du cycle, par le contrôleur | — |
| — Doc du projet | commit de la spec : « Document de référence » et « Fichier de règles » dans `docs/domaine.md` | relecture |

**Usages vérifiés (étape 1b)**, par `git grep` sur tout le dépôt :

| Usage | Ce qu'il devient |
|---|---|
| `docs/domaine.md`, « Contrôle non lancé », « Verdict », termes des dérives, « Rapport de dérive » | Inchangés : ils disent « document de référence », sans en donner la liste |
| `tests/test_rules.sh`, `test_controls_define_final_verdict_line`, `test_exploring_agents_locate_with_graphify` | Inchangés : ils lisent la ligne `Verdict :` et le paragraphe graphify, que la Task 1 ne touche pas |
| `tests/test_rules.sh`, `test_rule_paths_match_tracked_files` | Inchangé : il contrôle les motifs de ce dépôt |
| `templates/android/CLAUDE.md:4` | Inchangé : « documents de référence » y désigne ceux du projet Android |
| `pr-reviewer`, `pr/review.md`, `pr/comments.md`, `pr/comments-sonar.md`, `lessons-extractor` (« règle du projet ») | Inchangés : ils parlent d'une phrase, pas d'un fichier |

---

### Task 1 : Contrôler les fichiers de règles

Spec : R1, R2, R3, § 2.

**Files:**
- Modify: `global/skills/derive/SKILL.md` (`description` ; « Documents de référence »)
- Modify: `global/agents/derive-checker.md` (`description` ; « Ce qui se vérifie »)
- Test: `tests/test_skills.sh` (`test_derive_skill_states_its_guards`)
- Test: `tests/test_rules.sh` (nouveau `test_derive_checker_ignores_rule_paths`)

- [ ] **Step 1 : écrire les tests**

`tests/test_skills.sh`, dans la liste de `test_derive_skill_states_its_guards`, après la ligne
`"dans l'ordre de \`git ls-files\`"` (dont le `; do` passe à la nouvelle ligne) :

```bash
    "dans l'ordre de \`git ls-files\`" \
    'AGENTS.md, rule files (.claude/rules/)' '`(^|/)\.claude/rules/.*\.md$`'; do
```

`tests/test_rules.sh`, juste après `test_derive_checker_states_its_rules` :

```bash
# Un motif `paths:` dit quand charger la règle, pas ce que fait le code (spec 2026-12-17-derive-regles-ciblees, R2).
test_derive_checker_ignores_rule_paths() {
  local t
  t="$(cat "$REPO_SRC/global/agents/derive-checker.md")"
  assert_contains "$t" '(CLAUDE.md, AGENTS.md, fichier de règles, glossaire)'
  assert_contains "$t" "un motif de \`paths:\` n'affirme rien : ni nom introuvable, ni dossier cité."
}
```

- [ ] **Step 2 : constater le rouge**

```bash
bash tests/run.sh test_derive_
```

Attendu : 2 échecs, `test_derive_skill_states_its_guards` (« rule files » absent) et
`test_derive_checker_ignores_rule_paths` (« fichier de règles » absent) ; `test_derive_checker_states_its_rules` passe.

- [ ] **Step 3 : modifier le skill et l'agent**

`global/skills/derive/SKILL.md` : dans la `description`, `CLAUDE.md, AGENTS.md or glossary` devient :

```text
CLAUDE.md, AGENTS.md, rule files (.claude/rules/) or glossary
```

Même fichier, « Documents de référence », nouvelle puce après celle de `CLAUDE.md` et `AGENTS.md` :

```markdown
- chaque fichier de règles, de motif `(^|/)\.claude/rules/.*\.md$`, avec ou sans `paths:` ;
```

`global/agents/derive-checker.md` : dans la `description`, `(CLAUDE.md, AGENTS.md, glossaire)` devient :

```text
(CLAUDE.md, AGENTS.md, fichier de règles, glossaire)
```

Même fichier, « Ce qui se vérifie », nouvelle puce après celle du glossaire (« Dans un glossaire, une cellule… ») :

```markdown
- Dans un fichier de règles, un motif de `paths:` n'affirme rien : ni nom introuvable, ni dossier cité.
```

- [ ] **Step 4 : constater le vert**

```bash
bash tests/run.sh test_rules test_skills
```

Attendu : 0 échec.

- [ ] **Step 5 : commiter**, en deux messages distincts

```bash
git add global/skills/derive/SKILL.md global/agents/derive-checker.md tests/test_skills.sh tests/test_rules.sh
```

```bash
git commit -m "✨ derive: Contrôler les fichiers de règles" -m "Co-Authored-By: <modèle de l'implémenteur>"
```

---

## Vérification et recette (après la Task 1)

- `bash tests/run.sh` complet, puis point 15 des Features rayé dans `docs/reste-a-faire.md`.
- Recette à blanc : un agent neuf lit le skill et l'agent, et dit ce qu'il ferait dans chaque critère du § 4.
- Recette réelle, en session neuve (`claude -p "/derive"`). `~/.claude/skills/derive` et
  `~/.claude/agents/derive-checker.md` pointent vers le dépôt principal : vérifier d'abord qu'il est sur la branche
  (`grep -c 'claude/rules' ~/.claude/skills/derive/SKILL.md` non nul). Aucun lien dans les dépôts jetables, aucune
  exclusion de `.claude/` : les fichiers de règles y sont versionnés. Trois dépôts :
  - (a) `CLAUDE.md` et fichiers de règles, avec tous les cas du § 4 sauf les deux suivants ;
  - (b) un fichier de règles seul, sans `CLAUDE.md` ;
  - (c) un `CLAUDE.md` sans `.claude/rules/` : le rapport ne porte que sur lui, avec ses dérives attendues.
- Puis un passage sur ce dépôt : 5 documents, et `git status --short` identique avant et après.
