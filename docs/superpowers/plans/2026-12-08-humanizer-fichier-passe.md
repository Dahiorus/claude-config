# Garde humanizer : fichier publié lié à son passage — plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** un fichier publié vers GitHub ne part que s'il a eu son propre passage humanizer depuis le dernier
message tapé, et un corps écrit dans la commande est refusé.

**Architecture:** la branche `Skill` de `global/humanizer-hook.sh` ajoute à la marque de session une ligne
`<horodatage> <chemin réel>` par fichier cité dans `args` ; la branche `Bash` garde la règle actuelle (passage
récent quelconque), puis refuse un corps en ligne et un fichier publié sans ligne de marque postérieure au dernier
message tapé. Les consignes (agent, `CLAUDE.md`, `comments.md`, `merge.md`, `review.md`) publient par fichier.

**Tech Stack:** bash, jq, coreutils (`realpath`) ; tests `tests/run.sh` (shellcheck compris).

**Spec:** `docs/superpowers/specs/2026-12-08-humanizer-fichier-passe-design.md`

## Découpage en PR

Une seule PR : 9 fichiers hors tests, spec et plan (`global/humanizer-hook.sh`, `global/agents/humanizer-writer.md`,
`global/CLAUDE.md`, `global/RTK.md`, `global/skills/pr/comments.md`, `merge.md`, `review.md`, `docs/domaine.md`,
`docs/reste-a-faire.md`), une seule story (P1).

## Global Constraints

- Prose Markdown ajoutée : 120 colonnes au plus (`test_branch_respects_rules`).
- Texte français ou Markdown : Edit/Write, jamais `sed -i`, `printf` ni `echo`.
- Commits : gitmoji + portée `humanizer`, `Co-Authored-By: <modèle de l'implémenteur>`, fichier par fichier
  (`git commit -- <fichiers>`), jamais `git add -A`.
- `bash tests/run.sh` avec `timeout: 580000`, sortie lue par `grep -v '^PASS'` ; un seul test :
  `bash tests/run.sh test_humanizer_hook` si le runner l'accepte, sinon la suite entière.
- `global/` est relié à `~/.claude` : le hook modifié est actif dans toutes les sessions dès qu'il est écrit.
  Une commande de la session qui cite un point de publication dans son texte (heredoc, script) est refusée par le
  hook : passer par un fichier (Write) puis `python3 -I <fichier>` ou `bash <fichier>`.
- Le bac à sable des tests (`$SANDBOX`) a des espaces dans son chemin ; la garde ne lit pas un chemin avec espace
  (spec R1, `shortcut:`). Les fichiers passés des tests vont dans un dossier sans espace : `nospace_dir` (Task 2).
- Ordre des contrôles de la branche `Bash`, après marqueur : corps en ligne (R4), puis transcript illisible →
  silence, puis `recent_passage` (R3, causes 1 et 3 inchangées), puis fichiers publiés (R2).

Décision : un corps en ligne est refusé même quand le transcript est illisible ; ce contrôle ne lit que la
commande. L'invariant « transcript illisible → l'appel passe » devient « sauf corps en ligne » (glossaire, Task 6,
et spec R4).

## Review Focus

- `args` multiligne (texte du skill direct) : chaque ligne est lue (Task 2, `test_humanizer_mark_lists_passed_files`,
  cas multiligne).
- Chemin cité entre guillemets dans la commande (`--body-file "/d/f.md"`) : guillemets retirés (Task 3,
  `test_humanizer_published_file_forms`).
- `-F` de `gh api` (champ) confondu avec `-F` de `gh pr|issue` (fichier) : `gh api … -F event=COMMENT` n'est pas un
  fichier publié (Task 3, même test).
- `gh pr review --comment` (type de review, pas un corps) avec `--body-file` passé → silence (Task 4,
  `test_humanizer_inline_body_denied`).
- Dernier message tapé sans horodatage : aucun fichier publié ne passe (borne `~`) (Task 3,
  `test_humanizer_file_passage_before_prompt_denied`).

## Traçabilité

| Exigence (spec) | Tâche | Test |
|---|---|---|
| §7 : lecture de la marque extraite de `recent_passage` | 1 | tests existants, verts sans changement |
| R1 : une ligne par fichier cité, ponctuation de début et de fin et `clé=` retirées, `~/` | 2 | `test_humanizer_mark_lists_passed_files` |
| R1 : appel sans fichier → horodatage seul | 2 | `test_humanizer_mark_lists_passed_files` |
| R1 : la marque s'ajoute ; `recent_passage` lit la dernière ligne | 2 | `test_humanizer_mark_appends_last_line_counts` |
| R2 : fichier passé publié → silence ; autre fichier → refus qui le nomme | 3 | `test_humanizer_file_needs_its_passage` |
| R2 : deux passages, deux publications | 3 | `test_humanizer_file_needs_its_passage` |
| R2 : formes `--body-file`, `=`, `-F`, `--input`, `-F body=@`, `--field body=@`, relatif, guillemets, titre | 3 | `test_humanizer_published_file_forms` |
| R2 : passage antérieur au message tapé → refus | 3 | `test_humanizer_file_passage_before_prompt_denied` |
| R2 : passage sans fichier (ou transcript seul) ne couvre pas un fichier | 3 | `test_humanizer_fileless_passage_not_for_file`, `test_humanizer_allows_after_passage` |
| R2 cas combiné : deux fichiers publiés, un seul passé | 3 | `test_humanizer_file_needs_its_passage` |
| R2 : chemin fait d'une variable → refus, cause dédiée (correctif après review) | — | `test_humanizer_file_needs_its_passage` |
| R3 : push forcé et merge sans fichier après passage sans fichier → silence ; sans passage → refus | 3 | `test_humanizer_fileless_passage_not_for_file`, `test_humanizer_denies_force_push_and_merge` (inchangé) |
| §3 : marque à l'ancien format = passage sans fichier | 3 | `test_humanizer_old_mark_format` |
| Marqueurs inchangés, fichier jamais passé | 3 | `test_humanizer_markers` (inchangé) |
| R4 : corps en ligne refusé (10 formes, `body=@-` compris), cause dédiée | 4 | `test_humanizer_inline_body_denied` |
| R4 : `--body-file -` jugé corps en ligne | 4 | `test_humanizer_inline_body_denied` |
| R4 : corps en ligne + `déjà relu` → silence ; titre + corps en ligne → refus ; merge-async → R3 | 4 | `test_humanizer_inline_body_denied` |
| R5 : agent à plusieurs fichiers, `description`, une réponse par fichier | 5 | `test_humanizer_writer_agent_header` (asserts ajoutés) ; recette |
| R5 : repli du `CLAUDE.md` en mode fichier | 5 | `test_humanizer_writer_agent_header` (assert ajouté) |
| R5 : `CLAUDE.md` tient son budget de 26 lignes (§ « Navigation dans le code » resserré) | 5 | `tests/test_rules.sh` |
| R6 : `comments.md` un fichier par réponse | 5 | `git grep` de la tâche 5 |
| R4 : `merge.md` et `review.md` par `--body-file` | 5 | `git grep` de la tâche 5 |
| Mise à jour de la doc (reste à faire, point 27 ; glossaire) | — (6) | `git grep` des termes retirés |

Usages vérifiés à l'étape 1b : `mark_file`, `recent_passage`, `noted_skill_call` n'existent que dans le hook ;
`settings/base.json` (matchers `Bash` et `Skill`) et `tests/test_settings.sh` inchangés. Aucun skill de `global/` ne
publie aujourd'hui de corps en ligne (`git grep` de `--body "`, `--comment "`, `-b "`, `-f body=`, `--body-file -`,
`--input -` : vide) ; `pr-risk/SKILL.md` publie `-F body=@"$F"` sous `# humanizer: sans objet` (inchangé).

Tests existants rendus faux ou vides de sens, nommés dans leur tâche : Task 3 (`…_allows_after_passage`,
`…_non_prompt_entries_are_not_a_bound`, `…_sidechain_passage_ignored`, `…_writer_skill_call_noted`,
`…_writer_other_calls_not_noted`, `…_fail_open`), Task 4 (`…_skill_call_noted_before_transcript`,
`…_skill_call_not_noted`).

---

### Task 1 : lecture de la marque extraite (refacto, §7)

**Files:**
- Modify: `global/humanizer-hook.sh:62-83` (`recent_passage`)

**Interfaces:**
- Produces: `last_mark <session>` → imprime l'horodatage du dernier passage noté, rien si marque absente ou
  session vide. Dans cette tâche, contenu entier du fichier (une ligne, format actuel) ; Task 2 la change en
  « premier champ de la dernière ligne ».

- [ ] **Step 1 : extraire** la ligne `[[ -n "$2" && -r "$(mark_file "$2")" ]] && mark="$(<"$(mark_file "$2")")"` en
  `last_mark()`, déclarée sous `mark_file`, avec un commentaire d'une ligne ; `recent_passage` fait
  `mark="$(last_mark "$2")"`.
- [ ] **Step 2 : vérifier** `bash tests/run.sh` : tout vert, aucun test modifié.
- [ ] **Step 3 : commit**

```bash
git commit -m "♻️ humanizer: Lecture de la marque dans sa fonction

Co-Authored-By: <modèle de l'implémenteur>" -- global/humanizer-hook.sh
```

### Task 2 : le passage note ses fichiers (R1)

**Files:**
- Modify: `global/humanizer-hook.sh` (branche `Skill`, l. 104-113 ; `last_mark`)
- Test: `tests/test_humanizer_hook.sh`

**Interfaces:**
- Consumes: `last_mark` (Task 1), `noted_skill_call`, `mark_file`.
- Produces: `passed_files <args>` → chemins réels (un par ligne) des fichiers ordinaires cités ;
  `note_passage <session> <args>` → ajoute à la marque une ligne `<horodatage> <chemin réel>` par fichier, ou
  `<horodatage>` seul ; format de marque lu par Task 3. Helper de test `nospace_dir` (dossier jetable sans espace).

- [ ] **Step 1 : tests rouges.** Ajouter à `tests/test_humanizer_hook.sh` :

```bash
# nospace_dir : dossier jetable sans espace (la garde ne lit pas un chemin avec espace, spec R1).
nospace_dir() { mktemp -d "${TMPDIR:-/tmp}/humanizer-test.XXXXXX"; }

# mark_lines : lignes de la marque de la session s1.
mark_lines() { cat "$SANDBOX/claude-humanizer/s1"; }

test_humanizer_mark_lists_passed_files() {
  local d
  d="$(nospace_dir)"
  touch "$d/f.md" "$d/g.md" "$HOME/h.md"
  run_skill humanizer:humanizer "| .tool_input.args = \"$d/f.md et $d/g.md\"" >/dev/null
  run_skill humanizer:humanizer "| .tool_input.args = \"réécris $d/f.md. puis\\n$d/g.md\`: ~/h.md)\"" >/dev/null
  run_skill humanizer:humanizer '| .tool_input.args = "texte en ligne /nulle/part.md"' >/dev/null
  run_skill humanizer:humanizer >/dev/null
  local ts='[0-9-]+T[0-9:.]+Z'
  assert_eq "$(mark_lines | head -n 5 | sed -E "s/^$ts //")" "$d/f.md
$d/g.md
$d/f.md
$d/g.md
$HOME/h.md" "un chemin par ligne, ponctuation finale retirée, ~/ développé"
  assert_eq "$(mark_lines | tail -n +6 | grep -cE "^$ts$")" "2" "sans fichier : horodatage seul"
  assert_eq "$(mark_lines | wc -l)" "7" "une ligne par fichier ou par passage sans fichier"
  rm -rf "$d"
}

test_humanizer_mark_appends_last_line_counts() {
  local d
  d="$(nospace_dir)"
  touch "$d/f.md"
  mkdir -p "$SANDBOX/claude-humanizer"
  printf '2026-12-01T09:00:00.000Z %s\n2026-12-01T11:00:00.000Z\n' "$d/f.md" >"$SANDBOX/claude-humanizer/s1"
  transcript "$(t_prompt_at 2026-12-01T10:00:00.000Z a)"
  assert_eq "$(decision 'git push --force-with-lease=b:s origin b')" "silence" "dernière ligne postérieure"
  run_skill humanizer:humanizer "| .tool_input.args = \"$d/f.md\"" >/dev/null
  assert_eq "$(mark_lines | wc -l)" "3" "la marque s'ajoute"
  rm -rf "$d"
}
```

Rouge attendu : la marque actuelle est écrasée à chaque appel (une ligne, sans chemin).

- [ ] **Step 2 : lancer** les deux tests : échec sur l'attendu des lignes (marque écrasée, une seule ligne).
- [ ] **Step 3 : implémenter** dans `global/humanizer-hook.sh` :
  - `passed_files <args>` : mots séparés par tout blanc (`tr -s '[:space:]' '\n'`), retenus s'ils commencent par `/`
    ou `~/` après retrait d'un préfixe `clé=` et de la ponctuation de début (accent grave, guillemets, `(`) ;
    ponctuation finale retirée en boucle (`.`, `,`, `:`, `;`, `)`, accent grave, guillemets) ; `~/` → `$HOME/` ;
    `[[ -f ]]` puis `realpath --`.
  - `note_passage <session> <args>` : un seul horodatage (`date -u +%Y-%m-%dT%H:%M:%S.%3NZ`), `>>` vers la marque,
    `printf '%s %s\n'` par fichier, sinon `printf '%s\n'`.
  - branche `Skill` : `note_passage "$session" "$(jq -r '.tool_input.args // empty' <<<"$input")"` à la place du
    `date … >` ; `mkdir -p` gardé, échec → `exit 0` (test `…_fail_open`, dossier non inscriptible).
  - `last_mark` : premier champ de la dernière ligne (`tail -n 1`, puis `${l%% *}`).
  - commentaire de `mark_file` : « une ligne par passage : horodatage, puis chemin réel du fichier passé s'il y en a
    un ».
- [ ] **Step 4 : vérifier** `bash tests/run.sh` : tout vert.
- [ ] **Step 5 : commit**

```bash
git commit -m "✨ humanizer: Le passage note les fichiers cités dans ses args

Co-Authored-By: <modèle de l'implémenteur>" -- global/humanizer-hook.sh tests/test_humanizer_hook.sh
```

### Task 3 : un fichier publié exige son propre passage (R2, R3, §3)

**Files:**
- Modify: `global/humanizer-hook.sh` (`recent_passage`, `is_publication`, `deny`, bloc principal, `shortcut:`
  d'en-tête)
- Test: `tests/test_humanizer_hook.sh` (`run_humanizer` ; tests nommés ci-dessous)

**Interfaces:**
- Consumes: format de marque et `nospace_dir`, `mark_lines` (Task 2).
- Produces: `publication_lines <commande>` → lignes (continuations jointes, coupées sur `|;&`) qui sont des points
  de publication (remplace `is_publication`, réutilisée par Task 4) ; `published_files <ligne>` → chemins réels
  publiés ; `resolve_path <chemin>` ; `file_passed <session> <borne> <chemin réel>` → 0 si une ligne de marque a ce
  chemin et un horodatage `>` borne ; global `BOUND` posé par `recent_passage` ; `deny 4 <fichier>`.

- [ ] **Step 1 : adapter `run_humanizer`** : l'entrée gagne `cwd: ${HOOK_CWD:-/}` (`--arg d`), pour les chemins
  relatifs.
- [ ] **Step 2 : tests rouges.** Ajouter :

```bash
# run_skill_on <fichier…> : passage de humanizer-writer qui cite ces fichiers dans ses args.
run_skill_on() {
  run_skill humanizer:humanizer "| .agent_id = \"a1\" | .agent_type = \"humanizer-writer\"
    | .tool_input.args = \"$*\"" >/dev/null
}

test_humanizer_file_needs_its_passage() {
  local d
  d="$(nospace_dir)"
  touch "$d/f.md" "$d/g.md"
  transcript "$(t_prompt_at 2000-01-01T00:00:00.000Z a)"
  run_skill_on "$d/f.md"
  assert_eq "$(decision "gh pr create --body-file $d/f.md")" "silence" "fichier passé"
  assert_eq "$(decision "gh issue comment 3 --body-file $d/g.md")" "deny" "autre fichier (#201)"
  assert_contains "$(reason "gh issue comment 3 --body-file $d/g.md")" "$d/g.md"
  assert_contains "$(reason "gh issue comment 3 --body-file $d/g.md")" "propre passage"
  assert_eq "$(decision "gh pr create --body-file $d/f.md && gh pr comment 1 --body-file $d/g.md")" "deny" \
    "deux fichiers publiés, un seul passé"
  run_skill_on "$d/g.md"
  assert_eq "$(decision "gh pr comment 1 --body-file $d/f.md && gh pr comment 1 --body-file $d/g.md")" \
    "silence" "deux passages, deux publications"
  rm -rf "$d"
}

test_humanizer_published_file_forms() {
  local d
  d="$(nospace_dir)"
  touch "$d/f.md"
  transcript "$(t_prompt_at 2000-01-01T00:00:00.000Z a)"
  run_skill_on "$d/f.md"
  assert_eq "$(decision "gh pr create --title \"x\" --body-file \"$d/f.md\"")" "silence" "titre, guillemets"
  assert_eq "$(decision "gh pr edit 1 --body-file=$d/f.md")" "silence" "--body-file="
  assert_eq "$(decision "gh issue create -t x -F $d/f.md")" "silence" "-F de gh issue"
  assert_eq "$(decision "gh api repos/o/r/pulls/1/reviews --input $d/f.md -F event=COMMENT")" "silence" \
    "--input, -F champ sans @"
  assert_eq "$(decision "gh api repos/o/r/issues/1/comments -F body=@$d/f.md")" "silence" "-F body=@"
  assert_eq "$(decision "gh api repos/o/r/issues/1/comments --field body=@$d/f.md")" "silence" "--field body=@"
  assert_eq "$(HOOK_CWD="$d" decision 'gh pr comment 1 --body-file f.md')" "silence" "relatif au cwd"
  assert_eq "$(HOOK_CWD=/ decision 'gh pr comment 1 --body-file f.md')" "deny" "relatif, autre cwd"
  rm -rf "$d"
}

test_humanizer_file_passage_before_prompt_denied() {
  local d
  d="$(nospace_dir)"
  touch "$d/f.md"
  transcript "$(t_prompt_at 2000-01-01T00:00:00.000Z a)"
  run_skill_on "$d/f.md"
  transcript "$(t_prompt_at 2000-01-01T00:00:00.000Z a)" "$(t_humanizer)" "$(t_prompt_at 2999-01-01T00:00:00.000Z b)" \
    "$(t_humanizer)"
  assert_eq "$(decision "gh pr create --body-file $d/f.md")" "deny" "passage du fichier antérieur au message"
  transcript "$(t_prompt b)" "$(t_humanizer)"
  assert_eq "$(decision "gh pr create --body-file $d/f.md")" "deny" "message sans horodatage"
  rm -rf "$d"
}

test_humanizer_fileless_passage_not_for_file() {
  local d
  d="$(nospace_dir)"
  touch "$d/f.md"
  transcript "$(t_prompt_at 2000-01-01T00:00:00.000Z a)"
  run_skill humanizer:humanizer '| .tool_input.args = "texte en ligne"' >/dev/null
  assert_eq "$(decision "gh pr create --body-file $d/f.md")" "deny" "passage sans fichier"
  assert_eq "$(decision 'git push --force-with-lease=b:s origin b')" "silence" "push forcé (R3)"
  assert_eq "$(decision 'gh pr merge 12 --rebase')" "silence" "merge sans fichier (R3)"
  rm -rf "$d"
}

test_humanizer_old_mark_format() {
  local d
  d="$(nospace_dir)"
  touch "$d/f.md"
  transcript "$(t_prompt_at 2026-12-01T10:00:00.000Z a)"
  mkdir -p "$SANDBOX/claude-humanizer" && echo 2026-12-01T11:00:00.000Z >"$SANDBOX/claude-humanizer/s1"
  assert_eq "$(decision 'gh pr merge 12 --rebase')" "silence" "ancienne marque : passage sans fichier"
  assert_eq "$(decision "gh pr create --body-file $d/f.md")" "deny" "ancienne marque : aucun fichier"
  rm -rf "$d"
}
```

  Tests existants modifiés (raison : un passage sans fichier ne couvre plus un fichier publié, R2) :
  - `test_humanizer_allows_after_passage` : garde l'assert du push forcé (silence) ; l'assert `gh pr create
    --body-file /tmp/b.md` attend désormais `deny` (« passage du transcript, fichier jamais passé »).
  - `test_humanizer_non_prompt_entries_are_not_a_bound`, `test_humanizer_sidechain_passage_ignored` et l'assert
    « ligne invalide sautée » de `test_humanizer_fail_open` : `gh pr create --body-file f` →
    `git push --force-with-lease=b:s origin b` (même attendu), sinon le refus du fichier masque ce qu'ils testent.
  - `test_humanizer_writer_skill_call_noted` : le passage cite un fichier de `nospace_dir` (`run_skill_on`, appel
    gardé tel quel pour l'assert « Skill laissé passer » avec `.tool_input.args` ajouté), et la publication porte
    ce fichier.
  - `test_humanizer_writer_other_calls_not_noted` : publication `gh pr merge 12 --rebase` (un passage noté à tort
    serait sinon masqué par le refus du fichier).
- [ ] **Step 3 : lancer** les tests : les nouveaux échouent sur les attendus `deny` (aujourd'hui tout passage
  couvre tout) et sur `old_mark_format`/`file_passage_before_prompt` ; `…_allows_after_passage` modifié échoue.
- [ ] **Step 4 : implémenter** dans `global/humanizer-hook.sh` :
  - `recent_passage` pose `BOUND` : horodatage du dernier message tapé, `""` s'il n'y en a aucun, `~` s'il n'a pas
    d'horodatage (`~` trie après les chiffres : aucun passage noté ne le dépasse). Codes de retour inchangés.
  - `publication_lines <commande>` : le corps actuel de `is_publication`, qui imprime chaque ligne retenue au lieu
    de `return 0` ; le bloc principal teste sa sortie vide à la place de `is_publication`.
  - `resolve_path <chemin>` : guillemets `"` et `'` retirés, `~/` → `$HOME/`, relatif → `$CWD/` (`cwd` de l'entrée,
    `$PWD` à défaut), puis `realpath -m --`.
  - `published_files <ligne>` : mots de la ligne (`read -ra`) ; valeur suivante de `--body-file`, `--input`, de `-F`
    seulement si la ligne est une commande `gh pr|issue` ; valeur après `=` de `--body-file=`/`--input=` ; partie
    après `=@` d'un mot qui en contient ; valeur `-` ignorée (Task 4 la juge) ; chaque valeur par `resolve_path`.
  - `file_passed <session> <borne> <chemin>` : `while read -r ts p` sur la marque.
  - bloc principal, après `recent_passage` (rc 0) : pour chaque fichier de chaque ligne de publication, sinon
    `file_passed` → `deny 4 "$f"`.
  - `deny 4 <fichier>` : cause « Texte publié vers GitHub depuis un fichier qui n'a pas eu son propre passage
    humanizer depuis le dernier message de l'utilisateur : <fichier> (consigne « Humanizer » du CLAUDE.md global).
    Un passage sur un autre fichier, ou un passage sans fichier, ne le couvre pas. Confie ce fichier à l'agent
    humanizer-writer, ou à défaut lance le skill humanizer:humanizer avec son chemin absolu en args, puis relance
    l'appel. » (suffixe des marqueurs inchangé).
  - `shortcut:` d'en-tête : « un fichier réécrit à la main après son passage passe encore (même chemin) ; une
    empreinte casserait review.md, qui ajoute un bloc suggestion après le passage » et « chemin avec espace, ou
    option collée (`-Ff`), non lu : refus, le fichier semble non passé ». Commentaire d'en-tête (l. 2-4) : le
    fichier publié doit avoir eu son propre passage.
- [ ] **Step 5 : vérifier** `bash tests/run.sh` : tout vert.
- [ ] **Step 6 : commit**

```bash
git commit -m "✨ humanizer: Un fichier publié exige son propre passage

Co-Authored-By: <modèle de l'implémenteur>" -- global/humanizer-hook.sh tests/test_humanizer_hook.sh
```

### Task 4 : corps en ligne refusé (R4)

**Files:**
- Modify: `global/humanizer-hook.sh` (constantes d'options, `deny`, bloc principal)
- Test: `tests/test_humanizer_hook.sh`

**Interfaces:**
- Consumes: `publication_lines`, `run_skill_on`, `nospace_dir` (Tasks 2-3).
- Produces: `inline_body <ligne>` → 0 si la ligne publie un corps en ligne ; `deny 5`.

- [ ] **Step 1 : test rouge.**

```bash
test_humanizer_inline_body_denied() {
  local d
  d="$(nospace_dir)"
  touch "$d/f.md"
  transcript "$(t_prompt_at 2000-01-01T00:00:00.000Z a)"
  run_skill_on "$d/f.md"
  local c
  for c in 'gh pr comment 1 --body "y"' 'gh issue create -t x -b "y"' 'gh pr close 1 -c "x"' \
    'gh issue close 1 --comment "x"' 'gh api repos/o/r/issues/1/comments -f body=x' \
    "gh api repos/o/r/issues/1/comments -F 'body=texte'" 'gh pr comment 1 --body-file -' \
    'gh api repos/o/r/pulls/1/reviews --input -' 'gh api repos/o/r/issues/1/comments -F body=@-' \
    'gh pr create --title "x" --body "y"'; do
    assert_eq "$(decision "$c")" "deny" "$c"
  done
  assert_contains "$(reason 'gh pr comment 1 --body "y"')" "écrit dans la commande"
  assert_eq "$(decision 'gh pr comment 1 --body "y" # humanizer: déjà relu')" "silence" "déjà relu"
  assert_eq "$(decision 'gh api -X PUT repos/o/r/pulls/1/merge-async -f merge_method=rebase')" "silence" \
    "merge-async (R3)"
  assert_eq "$(decision "gh pr review 1 --comment --body-file $d/f.md")" "silence" "--comment de review"
  rm -f "$SANDBOX/t.jsonl"
  assert_eq "$(decision 'gh pr comment 1 --body "y"')" "deny" "transcript illisible"
  rm -rf "$d"
}
```

  Tests existants modifiés (raison : leur publication `gh pr review 12 --approve --body "x"` est désormais
  refusée comme corps en ligne, ce qui masquerait ce qu'ils testent) : `test_humanizer_skill_call_noted_before_transcript`
  et `test_humanizer_skill_call_not_noted` publient `gh pr merge 12 --rebase` (mêmes attendus).
- [ ] **Step 2 : lancer** : échec sur les dix formes après passage (aujourd'hui `silence`) ; le cas
  `--comment de review` passe déjà (garde de non-régression de la Task 3).
- [ ] **Step 3 : implémenter** :
  - constantes : `INLINE_BODY="${SP}--body${END}|${SHORT}b"`, `STDIN_BODY="${SP}(--body-file|--input|-F)(${SP}+|=)-(${SP}|$)"`,
    `API_INLINE_BODY="${SP}(-f|-F|--field|--raw-field)(${SP}+|=)?[\"']?body=([^@]|@-)"` (`body=@-` : entrée
    standard).
  - `inline_body <ligne>` : `STDIN_BODY` toujours ; ligne `gh api` → `API_INLINE_BODY` ; sinon `INLINE_BODY`, et
    `CLOSE_OPTS` pour `gh pr|issue close` (le `--comment`/`-c` de `gh pr review` est un type de review, pas un
    corps).
  - bloc principal, après le marqueur et avant la lecture du transcript : une ligne de publication `inline_body` →
    `deny 5`.
  - `deny 5` : cause « Texte publié vers GitHub écrit dans la commande elle-même (--body, -b, --comment, body=…,
    entrée standard) : la garde ne peut pas savoir s'il est passé par humanizer (consigne « Humanizer » du
    CLAUDE.md global). Écris-le dans un fichier, confie ce fichier à l'agent humanizer-writer, puis publie-le par
    --body-file, --input ou -F body=@<fichier>. » (suffixe des marqueurs inchangé).
- [ ] **Step 4 : vérifier** `bash tests/run.sh` : tout vert.
- [ ] **Step 5 : commit**

```bash
git commit -m "✨ humanizer: Refuser un corps écrit dans la commande

Co-Authored-By: <modèle de l'implémenteur>" -- global/humanizer-hook.sh tests/test_humanizer_hook.sh
```

### Task 5 : les consignes publient par fichier (R4, R5, R6)

**Files:**
- Modify: `global/agents/humanizer-writer.md`, `global/CLAUDE.md` (§ Humanizer), `global/RTK.md` (l. 30),
  `global/skills/pr/comments.md`
  (étape 4, l. 59-73), `global/skills/pr/merge.md` (étape 4, l. 41-42), `global/skills/pr/review.md` (étape 4,
  l. 104-108)
- Test: `tests/test_humanizer_hook.sh` (`test_humanizer_writer_agent_header`)

**Interfaces:**
- Consumes: le hook lit chaque chemin absolu cité dans `args` (Task 2).

- [ ] **Step 1 : test rouge.** Dans `test_humanizer_writer_agent_header`, ajouter :

```bash
  assert_contains "$(sed -n 's/^description: //p' "$f")" "le ou les fichiers donnés"
  assert_contains "$(cat "$f")" "chemin absolu de chaque fichier dans les args"
  assert_contains "$(cat "$REPO/global/CLAUDE.md")" "with the file's absolute path as the skill's args"
```

  Rouge attendu : les trois phrases sont absentes.
- [ ] **Step 2 : écrire** :
  - agent : `description` « … — réécrit en place le ou les fichiers donnés, sans rien publier ni commiter. … » ;
    Entrée : un ou plusieurs chemins absolus ; étape 1 : « Appeler l'outil `Skill` `humanizer:humanizer` une seule
    fois pour tous les fichiers, en mode fichier, avec le chemin absolu de chaque fichier dans les args (la garde
    ne reconnaît un fichier publié que par ce chemin) » ; Réponse : une ligne `Réécrit :` ou `Non réécrit :` par
    fichier.
  - `CLAUDE.md` : dernière phrase → « If the agent is missing or answers `Non réécrit`, run the text through the
    `humanizer:humanizer` skill instead, in file mode, with the file's absolute path as the skill's args. »
  - `comments.md` étape 4 : chaque réponse s'écrit dans son propre fichier (Write) ; tous les fichiers de l'étape
    sont confiés une fois à l'agent `humanizer-writer` ; chaque appel `gh api` ou `gh pr comment` publie le fichier
    passé, sans copie (une copie n'a pas eu de passage : la garde la refuse).
  - `merge.md` étape 4 : issue non fermée → commentaire par `gh issue comment <n> --body-file <fichier>` (passé par
    l'agent), puis `gh issue close <n>` (`--comment` écrit le texte dans la commande : refusé par la garde).
  - `review.md` étape 4 : `APPROVE` par `gh pr review <n°> --approve --body-file <fichier>`.
  - `RTK.md` l. 30 : l'exemple `gh issue close --comment …` (refusé par R4) devient `gh issue comment --body-file …`.
- [ ] **Step 3 : vérifier** `bash tests/run.sh` : tout vert ; puis

```bash
git grep -nF "recopiée dans son propre fichier" -- . ':!docs/superpowers'
git grep -nF "issue close --comment" -- . ':!docs/superpowers' ':!tests'
```

  Attendu : vide pour les deux.
- [ ] **Step 4 : commit**

```bash
git commit -m "📝 humanizer: Les consignes publient le fichier passé

Co-Authored-By: <modèle de l'implémenteur>" -- global/agents/humanizer-writer.md global/CLAUDE.md global/RTK.md \
  global/skills/pr/comments.md global/skills/pr/merge.md global/skills/pr/review.md tests/test_humanizer_hook.sh
```

### Task 6 : reste à faire et glossaire (doc)

**Files:**
- Modify: `docs/reste-a-faire.md` (point 27, date de mise à jour), `docs/domaine.md` (contexte Garde humanizer)

- [ ] **Step 1 :** rayer le point 27 (`~~…~~`, suivi de « Fait : fichier publié lié à son passage (#201). »), date
  « Mis à jour le 2026-12-08. ».
- [ ] **Step 1b :** `docs/domaine.md`, contexte Garde humanizer : « Corps en ligne » gagne l'entrée standard
  (`--body-file -`, `--input -`, `body=@-`) ; « Fichier publié » : `-` n'en est pas un ; « Refus » : ajoute le
  corps en ligne ; « Marqueur » : dispense de tout contrôle (passage récent, fichier publié, corps en ligne) ;
  « Rédacteur humanizer » : « le ou les fichiers qu'on lui confie » ; « Passage récent » : le hook note l'heure et
  le chemin réel de chaque fichier passé ; terme ajouté « Passage sans fichier » (passage dont les `args` ne citent
  aucun fichier existant : couvre un point de publication sans fichier, jamais un fichier publié) ; l'invariant
  « transcript illisible → l'appel passe » gagne « sauf corps en ligne, qui se juge sur la seule commande ».
- [ ] **Step 2 : vérifier**

```bash
git grep -nF "un passage noté couvre toute la session" -- . ':!docs/superpowers'
git grep -nF "la marque est unique" -- . ':!docs/superpowers'
```

  Attendu : seulement la ligne rayée du point 27.
- [ ] **Step 3 : commit**

```bash
git commit -m "📝 humanizer: Point 27 du reste à faire réglé

Co-Authored-By: <modèle de l'implémenteur>" -- docs/reste-a-faire.md docs/domaine.md
```

## Recette (étape 6)

Jouée par un agent neuf depuis la session contrôleur (un sous-agent ne lance pas d'agent : le contrôleur lance
`humanizer-writer`), sur un cas réel : deux fichiers de prose jetables dans le scratchpad confiés en un brief →
deux lignes `Réécrit :`, deux lignes de marque ; puis l'entrée du hook simulée (`bash global/humanizer-hook.sh`
avec la vraie `session_id`) pour `gh pr comment 1 --body-file <premier>` → silence, et pour un troisième fichier →
refus qui le nomme.
