# Plafond de sortie Bash : plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** une sortie Bash de plus de 12 000 caractères n'entre plus entière dans le contexte (sortie persistée).

**Architecture:** réglage natif `env.BASH_MAX_OUTPUT_LENGTH` dans `settings/base.json`, que `install` recopie ; une
précision « avec `Read` » dans `pr/SKILL.md` pour que les fichiers d'action restent lus en entier.

**Tech Stack:** JSON de réglages Claude Code, tests bash (`tests/run.sh`, helpers `assert_eq`, `assert_contains`).

**Spec:** `docs/superpowers/specs/2026-12-01-sorties-bash-read-design.md`

## Découpage en PR

Trois fichiers touchés hors tests, spec et plan (`settings/base.json`, `global/skills/pr/SKILL.md`, `docs/domaine.md`
déjà commité avec la spec) : une seule PR, une seule story (P1).

## Global Constraints

- Valeur exacte : `"BASH_MAX_OUTPUT_LENGTH": "12000"` (chaîne, comme les autres clés de `env`).
- `Read` inchangé : aucune clé `CLAUDE_CODE_FILE_READ_MAX_OUTPUT_TOKENS`.
- `global/skills/pr/SKILL.md` reste à 200 lignes au plus (197 aujourd'hui, `test_pr_skill_table_matches_files`) : la
  précision tient dans la ligne 179, 120 colonnes au plus.
- Commits : `Co-Authored-By: <modèle de l'implémenteur>`.

## Review Focus

- `capture` remonte la clé dans `base.json` et ne la laisse pas filer vers `local.json` : couvert par le test existant
  de `capture` (clés absentes de `local.json` → `base.json`), rien à ajouter.
- Une session déjà ouverte garde l'ancien plafond : attendu (§3 de la spec), pas de test.

## Table de traçabilité

| Exigence (§ spec) | Tâche | Test qui la prouve |
|---|---|---|
| R1, A1 : `env.BASH_MAX_OUTPUT_LENGTH` = 12000 dans `base.json` | 1 | `test_base_settings_bash_output_cap` |
| R1, A2 : sortie au-delà du plafond persistée, en deçà entière | recette | scénario 1 (`recette.md`) |
| R1, A3 : `pr-reviewer` lit le fichier persisté d'un gros diff | recette | scénario 2 |
| A4 : gain net à une semaine | après merge | `mesure2.py` du dossier de suivi, noté en mémoire |
| R2 : fichiers d'action de `pr` lus avec `Read` | 2 | `test_pr_action_files_read_with_read` |
| R3 : glossaire | — (commité avec la spec, `08c2638`) | `git grep -nF 'Seuil de lecture' -- docs/domaine.md` et `git grep -nF 'hook PreToolUse à venir' -- docs/domaine.md` vides |
| §5 : filet sur `env` | 1 | même test que A1 |

Usages vérifiés (étape 1b) : `BASH_MAX_OUTPUT_LENGTH` absent du dépôt hors spec ; les clés `env` ne sont citées que
dans `settings/base.json` ; la phrase « se lisent dans leur fichier » n'existe que dans `pr/SKILL.md:179` (et dans
l'historique des features). Aucun test ne fige cette phrase : rien ne casse.

---

### Task 1 : plafond de sortie Bash dans `base.json`

**Files:**
- Modify: `settings/base.json` (clé `env`)
- Test: `tests/test_settings.sh` (après `test_base_settings_humanizer_hook`)

- [ ] **Step 1 : test rouge**

```bash
test_base_settings_bash_output_cap() {
  local b="$REPO/settings/base.json"
  assert_eq "$(jq -r '.env.BASH_MAX_OUTPUT_LENGTH' "$b")" "12000" "plafond de sortie Bash"
  assert_eq "$(jq -r '.env | has("CLAUDE_CODE_FILE_READ_MAX_OUTPUT_TOKENS")' "$b")" "false" "Read non plafonné"
}
```

- [ ] **Step 2 : constater le rouge** — `bash tests/run.sh 2>&1 | grep -v '^PASS'` :
  `FAIL test_base_settings_bash_output_cap` (`null` au lieu de `12000`).
- [ ] **Step 3 : ajouter `"BASH_MAX_OUTPUT_LENGTH": "12000"` dans `env` de `settings/base.json`.**
- [ ] **Step 4 : vert** — même commande, plus aucun `FAIL` de ce test.
- [ ] **Step 5 : commit** `⚙️ contexte: Plafond de sortie Bash à 12 000 caractères`

### Task 2 : fichiers d'action de `pr` lus avec `Read`

**Files:**
- Modify: `global/skills/pr/SKILL.md:179`
- Test: `tests/test_skills.sh` (après `test_pr_skill_table_matches_files`)

- [ ] **Step 1 : test rouge**

```bash
test_pr_action_files_read_with_read() {
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$(cat "$PR_SKILL_DIR/SKILL.md")" 'Les actions de cette table se lisent avec `Read` dans leur fichier'
}
```

- [ ] **Step 2 : constater le rouge** — `FAIL test_pr_action_files_read_with_read`.
- [ ] **Step 3 : ligne 179 devient**
  « Les actions de cette table se lisent avec `Read` dans leur fichier, à côté de ce `SKILL.md`, avant la moindre
  commande. » — sur une seule ligne, 120 colonnes au plus, sans ajouter de ligne au fichier.
- [ ] **Step 4 : vert** — `bash tests/run.sh 2>&1 | grep -v '^PASS'` sans `FAIL`
  (dont `test_pr_skill_table_matches_files` et `test_branch_respects_rules`).
- [ ] **Step 5 : commit** `📝 pr: Fichiers d'action lus avec Read`

## Recette (étape 6)

Après `bin/claude-config install` depuis le worktree de la branche, dans des sessions neuves :

1. A1/A2 : `jq .env.BASH_MAX_OUTPUT_LENGTH ~/.claude/settings.json` rend `"12000"` ; une session
   `claude -p --model haiku` lance `cat` d'un fichier de 20 Ko → `<persisted-output>` ; d'un fichier de 5 Ko → entier.
2. A3 : agent `pr-reviewer` neuf (modèle opus) sur la PR #200 (diff de 71 Ko, 21 fichiers, `edc7102..b1bae46`) : son
   transcript montre un `<persisted-output>` sur le diff, puis un `Read` du fichier `tool-results/…` qui en couvre la
   fin (sans `limit`, ou par plages jusqu'à la dernière ligne).

Après le merge, `install` se relance depuis le dépôt principal. A4 se mesure une semaine après :
`python3 -I .superpowers/sdd/2026-12-01-sorties-bash-read/mesure2.py <date du merge>`.
