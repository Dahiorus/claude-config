# Rédacteur humanizer — plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** faire le passage humanizer dans l'agent `humanizer-writer`, que la garde compte comme passage récent.

**Architecture:** un agent (`global/agents/humanizer-writer.md`) réécrit un fichier en place avec le skill
`humanizer:humanizer` ; la branche `Skill` de `global/humanizer-hook.sh` note aussi l'appel du skill fait par cet
agent (`agent_type`) ; les consignes envoient vers l'agent, skill direct en repli.

**Tech Stack:** bash, jq, Markdown ; tests `tests/run.sh` (shellcheck compris).

**Spec:** `docs/superpowers/specs/2026-11-30-humanizer-writer-design.md`

## Découpage en PR

Une seule PR : 12 fichiers hors tests, spec et plan, une seule story (P1).

## Global Constraints

- Prose Markdown ajoutée : 120 colonnes au plus (`test_branch_respects_rules`, qui dit quoi faire d'une ligne déjà
  longue : `comments.md` l. 54 et 58, `push.md` l. 53, `pr/SKILL.md` l. 136 dépassent déjà).
- Texte français ou Markdown : Edit/Write, jamais `sed -i`, `printf` ni `echo`.
- Commits : gitmoji + portée, `Co-Authored-By: <modèle de l'implémenteur>`, fichier par fichier (`git add <f>`).
- `bash tests/run.sh` avec `timeout: 580000`, sortie lue par `grep -v '^PASS'`.
- `global/` est relié à `~/.claude` : un changement y est actif dans toutes les sessions dès le commit.

## Review Focus

- Appel `Skill` d'un sous-agent sans `agent_type` (ancienne version de Claude Code) → rien de noté (Task 1).
- `agent_type` d'un autre agent dont le nom contient `humanizer-writer` (`x-humanizer-writer`) → rien de noté
  (Task 1, égalité stricte).
- Entrée non objet ou JSON invalide sur la branche `Skill` → silence, code 0 (Task 1, `test_humanizer_fail_open`
  inchangé doit rester vert).
- Agent déclaré avec `tools:` sans l'outil `Skill` → recette (étape 6), pas testable hors session réelle.
- Fichier JSON de remarques réécrit avec ses clés traduites → recette, contrat dans le corps de l'agent (Task 2).

## Traçabilité

| Exigence (spec) | Tâche | Test |
|---|---|---|
| R2 : appel du skill par `humanizer-writer` noté | 1 | `test_humanizer_writer_skill_call_noted` |
| R2 : autre agent, sans `agent_type`, autre skill, session invalide | 1 | `…_writer_other_calls_not_noted` |
| §4 cas combiné : passage de l'agent puis message tapé → refus | 1 | `test_humanizer_writer_skill_call_noted` (fin) |
| R2 : skill direct toujours accepté | 1 | `test_humanizer_skill_call_noted_before_transcript` (inchangé) |
| R2 : raison du refus cite les deux | 1 | `test_humanizer_denies_pr_create_without_passage` (assert ajouté) |
| R2 : `shortcut:` en tête, l. 54 précisée, commentaires l. 4, 9, 89 | 1 | relecture (commentaires) |
| §7 : condition extraite en `noted_skill_call` | 1 | tests de la branche `Skill` ci-dessus |
| R1 : agent, `model: sonnet`, `tools: Skill, Read, Write, Edit`, contrat | 2 | `…_agent_header` ; recette |
| R3 : `global/CLAUDE.md` (texte anglais + repli) et 8 fichiers de skills | 3 | `git grep` de la tâche 3 |
| R3 : reste à faire, point 24 rayé ; glossaire (fait au commit de la spec) | 3 | `git grep` de la tâche 3 |
| R3 : `jq empty` du JSON rendu par l'agent (`review.md`, review R4) | correctif de review | `git grep -n 'jq empty' -- global/skills/pr/review.md` |
| Mise à jour de la doc | — (3) | `git grep` des termes retirés |

Usages vérifiés à l'étape 1b : `humanizer:humanizer` n'apparaît (hors `docs/superpowers`) que dans les fichiers de
R3, `docs/domaine.md`, `docs/reste-a-faire.md`, le hook, ses tests et `settings/base.json` (inchangé : le matcher
`Skill` voit les appels des sous-agents). `agent_id`/`agent_type` : seulement le hook (l. 89-90) et
`test_humanizer_skill_call_not_noted` (l. 222, inchangé : son cas sans `agent_type` doit rester refusé). Aucun
fichier n'énumère les agents (`install` les lie un par un, `tests/test_links.sh`).

---

### Task 1 : la garde note le passage de l'agent

**Files:**
- Modify: `global/humanizer-hook.sh:4,9,10,54,79,88-96`
- Test: `tests/test_humanizer_hook.sh`

**Interfaces:**
- Produces: `noted_skill_call <entrée JSON>` : code 0 si `tool_input.skill == "humanizer:humanizer"` et
  (`agent_id` absent ou vide, ou `agent_type == "humanizer-writer"`), 1 sinon (JSON invalide compris).

- [ ] **Step 1 : écrire les tests en échec**

`tests/test_humanizer_hook.sh`, à la suite de `test_humanizer_skill_call_not_noted` (noms nouveaux, aucun nom de
premier niveau redéclaré) :

```bash
test_humanizer_writer_skill_call_noted() {
  transcript "$(t_prompt_at 2000-01-01T00:00:00.000Z a)"
  assert_eq "$(run_skill humanizer:humanizer '| .agent_id = "a1" | .agent_type = "humanizer-writer"')" "" \
    "Skill laissé passer"
  assert_eq "$(decision 'gh pr create --body-file /tmp/b.md')" "silence" "passage de l'agent noté"
  transcript "$(t_prompt_at 2999-01-01T00:00:00.000Z b)"
  assert_eq "$(decision 'gh pr create --body-file /tmp/b.md')" "deny" "message tapé après le passage de l'agent"
}

test_humanizer_writer_other_calls_not_noted() {
  transcript "$(t_prompt_at 2000-01-01T00:00:00.000Z a)"
  run_skill humanizer:humanizer '| .agent_id = "a1" | .agent_type = "general-purpose"' >/dev/null
  run_skill humanizer:humanizer '| .agent_id = "a1" | .agent_type = "x-humanizer-writer"' >/dev/null
  run_skill humanizer:humanizer '| .agent_id = "a1"' >/dev/null
  run_skill superpowers:brainstorming '| .agent_id = "a1" | .agent_type = "humanizer-writer"' >/dev/null
  run_skill humanizer:humanizer '| .agent_id = "a1" | .agent_type = "humanizer-writer" | .session_id = "../x"' \
    >/dev/null
  assert_eq "$(decision 'gh pr create --body-file /tmp/b.md')" "deny" \
    "autre agent, nom approchant, sans agent_type, autre skill, session invalide"
  assert_eq "$(find "$SANDBOX" -name x | wc -l)" "0" "rien écrit hors du dossier"
}
```

Dans `test_humanizer_denies_pr_create_without_passage`, après `assert_contains "$reason" "humanizer:humanizer"` :

```bash
  assert_contains "$reason" "humanizer-writer"
```

- [ ] **Step 2 : constater le rouge**

Run: `bash tests/run.sh 2>&1 | grep -v '^PASS'`
Expected: FAIL `test_humanizer_writer_skill_call_noted` (« passage de l'agent noté » : `deny` au lieu de
`silence`) et `test_humanizer_denies_pr_create_without_passage` (raison sans `humanizer-writer`) ;
`test_humanizer_writer_other_calls_not_noted` passe déjà (rien n'est noté pour un sous-agent).

- [ ] **Step 3 : implémenter**

`global/humanizer-hook.sh` : ajouter `noted_skill_call` avant le corps principal, et la branche `Skill` l'appelle
à la place de la comparaison des l. 90-91 (`-n "$session"` gardé) :

```bash
# noted_skill_call <entrée> : appel du skill par la session principale ou par l'agent humanizer-writer.
noted_skill_call() {
  jq -e '.tool_input.skill == "humanizer:humanizer"
    and ((.agent_id // "") == "" or .agent_type == "humanizer-writer")' <<<"$1" >/dev/null 2>&1
}
```

Raison du refus (`deny`, l. 79) : « Passe le texte par l'agent humanizer-writer (fichier réécrit en place), ou à
défaut par le skill humanizer:humanizer, reprends le texte réécrit, puis relance l'appel. » ; le reste inchangé.

Commentaires : l. 4 et 9 citent l'agent ; l. 89 devient « un autre sous-agent ne relit pas le texte de la session
principale ; humanizer-writer réécrit le fichier qu'elle lui confie » ; l. 54 : « le transcript prend alors le
relais pour le skill direct ; le passage de l'agent n'est pas dans le transcript principal, il se refait ». En
tête, après la l. 10 :

```bash
# shortcut: le passage de humanizer-writer n'est connu que par le fichier noté (le transcript principal n'a que
#   l'appel Agent) ; s'il est effacé, refus et l'agent se relance. Lire le transcript de l'agent si ça gêne.
```

- [ ] **Step 4 : constater le vert**

Run: `shellcheck global/humanizer-hook.sh tests/test_humanizer_hook.sh && bash tests/run.sh 2>&1 | grep -v '^PASS'`
Expected: `0 échec(s)`.

- [ ] **Step 5 : commit**

```bash
git add global/humanizer-hook.sh
git add tests/test_humanizer_hook.sh
git commit -m "✨ humanizer: Passage noté pour l'agent humanizer-writer

Co-Authored-By: <modèle de l'implémenteur>"
```

### Task 2 : l'agent `humanizer-writer`

**Files:**
- Create: `global/agents/humanizer-writer.md`
- Test: `tests/test_humanizer_hook.sh`

**Interfaces:**
- Consumes: Task 1 (`agent_type == "humanizer-writer"` : le `name:` de l'agent doit valoir exactement ça).
- Produces: réponse d'une ligne `Réécrit : <fichier>` ou `Non réécrit : <fichier> — <cause>` (citée par Task 3).

- [ ] **Step 1 : écrire le test en échec**

```bash
test_humanizer_writer_agent_header() {
  local f="$REPO/global/agents/humanizer-writer.md"
  assert_eq "$(sed -n 's/^name: //p' "$f")" "humanizer-writer" "nom = agent_type lu par le hook"
  assert_eq "$(sed -n 's/^model: //p' "$f")" "sonnet" "modèle"
  assert_eq "$(sed -n 's/^tools: //p' "$f")" "Skill, Read, Write, Edit" "outils, sans Bash"
  assert_contains "$(sed -n 's/^description: //p' "$f")" "Lancer avec model sonnet, passé explicitement"
}
```

- [ ] **Step 2 : constater le rouge**

Run: `bash tests/run.sh 2>&1 | grep -v '^PASS'`
Expected: FAIL `test_humanizer_writer_agent_header` (fichier absent : `sed` en erreur, nom vide).

- [ ] **Step 3 : écrire l'agent**

`global/agents/humanizer-writer.md`, en-tête `name`, `description` (rôle : passage humanizer d'un texte publié,
fichier réécrit en place, ne publie rien ; finit par « Lancer avec model sonnet, passé explicitement. »),
`model: sonnet`, `tools: Skill, Read, Write, Edit`. Corps, en français, 30 lignes au plus :
- entrée : un chemin absolu de fichier et la liste de ce qui reste tel quel (gitmoji, préfixe de gravité,
  citations `> …`, code, identifiants, structure du fichier : clés JSON, bloc ` ```suggestion `) ;
- appeler l'outil `Skill` `humanizer:humanizer` en mode fichier sur ce chemin, une seule fois même pour plusieurs
  textes ;
- ne rien publier, ne rien commiter, n'écrire aucun autre fichier ;
- réponse, une ligne seule : `Réécrit : <fichier>`, ou `Non réécrit : <fichier> — <cause>` (fichier absent, skill
  indisponible, passage partiel).

- [ ] **Step 4 : constater le vert**

Run: `bash tests/run.sh 2>&1 | grep -v '^PASS'`
Expected: `0 échec(s)`.

- [ ] **Step 5 : commit**

```bash
git add global/agents/humanizer-writer.md
git add tests/test_humanizer_hook.sh
git commit -m "✨ agents: Rédacteur humanizer en sous-agent

Co-Authored-By: <modèle de l'implémenteur>"
```

### Task 3 : les consignes envoient vers l'agent (doc)

**Files:**
- Modify: `global/CLAUDE.md:17-18`, `global/skills/pr/SKILL.md:136`, `global/skills/pr/comments.md:54,55,58,60,64,69`,
  `global/skills/pr/merge.md:34,40`, `global/skills/pr/push.md:47,53`, `global/skills/pr/review.md:86,91,103`,
  `global/skills/pr/squash.md:11`, `global/skills/bugfix/SKILL.md:37`, `global/skills/release/SKILL.md:28`,
  `docs/reste-a-faire.md:167-171`

**Interfaces:**
- Consumes: Task 2 (nom de l'agent, réponses `Réécrit :` / `Non réécrit :`).

- [ ] **Step 1 : `global/CLAUDE.md`**

Le § Humanizer entier devient le bloc de la spec (R3), repli et issues compris, en 4 lignes (budget de 26 lignes
de `test_instruction_files_within_line_budget`).

- [ ] **Step 2 : skills**

À chaque ligne listée, « passé(e) par `humanizer:humanizer` » devient « passé(e) par l'agent `humanizer-writer` »
(Edit, phrase relue en entier, 120 colonnes). `comments.md` l. 69 garde `# humanizer: déjà relu` et devient
« déjà passée par l'agent `humanizer-writer` ». `review.md` l. 86-91 : le JSON des remarques va dans un fichier
confié à l'agent, gitmoji, préfixe de gravité et bloc ` ```suggestion ` cités comme gardés tels quels.

- [ ] **Step 3 : reste à faire**

Point 24 rayé (`~~…~~`), suivi de « Fait : `agent_id` et `agent_type` présents dans l'entrée d'un appel `Skill`
de sous-agent (sondage du 30/11, spec `2026-11-30-humanizer-writer-design.md`). ».

- [ ] **Step 4 : vérifier**

```bash
git grep -n 'humanizer:humanizer' -- global/skills
git grep -nF '`humanizer:humanizer` skill, then use' -- global/CLAUDE.md
git grep -n 'Non réécrit' -- global/CLAUDE.md
bash tests/run.sh 2>&1 | grep -v '^PASS'
```

Expected : les deux premiers vides ; le troisième non vide (phrase de repli) ; `0 échec(s)`.

- [ ] **Step 5 : commit**

```bash
git add global/CLAUDE.md
git add global/skills/pr/SKILL.md global/skills/pr/comments.md global/skills/pr/merge.md global/skills/pr/push.md
git add global/skills/pr/review.md global/skills/pr/squash.md global/skills/bugfix/SKILL.md
git add global/skills/release/SKILL.md docs/reste-a-faire.md
git commit -m "📝 skills: Passage humanizer par l'agent humanizer-writer

Co-Authored-By: <modèle de l'implémenteur>"
```

## Recette (étape 6)

Jouée depuis la session contrôleur, l'agent neuf étant `humanizer-writer` lui-même (un sous-agent ne lance pas
d'agent), après `bin/claude-config install` (l'agent doit être lié ; la branche est extraite dans le dépôt
principal) : corps de PR jetable dans le scratchpad, appel de `humanizer-writer` (sonnet) ; attendus : réponse
`Réécrit :`, fichier réécrit, l'outil `Skill` reçu malgré la liste `tools:`. Puis le hook, lancé sur une entrée
`gh pr create --body-file <fichier>` avec le `session_id` et le transcript de la session contrôleur, rend le
silence. Le transcript principal ne contient pas « # Humanizer: remove AI writing patterns » après l'appel.
