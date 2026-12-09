# shellcheck shell=bash

PR_SKILL_DIR="$REPO_SRC/global/skills/pr"

test_pr_skill_table_matches_files() {
  local listed files f
  (( $(wc -l < "$PR_SKILL_DIR/SKILL.md") <= 200 )) || fail "pr/SKILL.md dépasse 200 lignes"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  listed="$(grep -oE '^\| `([a-z-]+)` \| `\1\.md` \|' "$PR_SKILL_DIR/SKILL.md" | grep -oE '[a-z-]+\.md' | sort)"
  [[ -n "$listed" ]] || fail "table des fichiers d'action absente de pr/SKILL.md"
  for f in $listed; do
    [[ -f "$PR_SKILL_DIR/$f" ]] || fail "$f cité dans la table mais absent"
  done
  files="$(find "$PR_SKILL_DIR" -maxdepth 1 -name '*.md' ! -name SKILL.md -printf '%f\n' | sort)"
  assert_eq "$files" "$listed" "fichiers d'action présents"
}

test_pr_action_files_read_with_read() {
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$(cat "$PR_SKILL_DIR/SKILL.md")" 'Les actions de cette table se lisent avec `Read` dans leur fichier'
}

test_pr_switch_recognizes_fork_checked_out_here() {
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$(cat "$PR_SKILL_DIR/SKILL.md")" '| `switch` | `switch.md` |'
  local step1
  step1="$(awk '/^2\. /{exit} f||/^1\. /{f=1; print}' "$PR_SKILL_DIR/switch.md")"
  [[ -n "$step1" ]] || fail "switch.md sans étape 1"
  assert_contains "$step1" 'pr-<n°>'
  assert_contains "$step1" 'headRefOid'
  assert_contains "$step1" 'merge --ff-only FETCH_HEAD'
  local step3
  step3="$(awk '/^4\. /{exit} f||/^3\. /{f=1; print}' "$PR_SKILL_DIR/switch.md")"
  assert_contains "$step3" 'pr-<n°>'
  assert_contains "$step3" 'jamais un worktree trouvé par le nom de branche'
  assert_contains "$(cat "$PR_SKILL_DIR/SKILL.md")" 'number,headRefName,headRefOid,isCrossRepository,state'
  assert_contains "$(cat "$PR_SKILL_DIR/SKILL.md")" 'jamais un worktree trouvé par le nom de branche'
  assert_contains "$(cat "$PR_SKILL_DIR/SKILL.md")" 'git -C <chemin> merge --ff-only FETCH_HEAD'
}

test_no_bare_reference_to_pr_action() {
  local hits
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  hits="$(grep -rnE '(§|étapes?[^|]{0,20} de|comme( dans| pour)?|voir) `(switch|push|squash|rebase|recette|merge|review|comments)`' \
    "$REPO_SRC/global" "$REPO_SRC/docs/domaine.md")" || [[ $? -eq 1 ]] || fail "grep en erreur"
  assert_eq "$hits" "" "renvois à une action de pr sans .md"
}

test_no_per_command_token() {
  local hits
  # shellcheck disable=SC2016 # motif littéral, pas d'expansion voulue
  hits="$(grep -rnE '(GH_TOKEN=|t=)\$\(gh auth token' "$REPO_SRC/global/skills" "$REPO_SRC/mods/profile/skills")" \
    || [[ $? -eq 1 ]] || fail "grep en erreur"
  assert_eq "$hits" "" "préfixe de jeton ponctuel dans un skill"
}

test_skills_call_require_token() {
  local skill
  for skill in pr notify release todo pr-risk; do
    grep -qF 'bash ~/.claude/profile.sh require-token' "$REPO_SRC/global/skills/$skill/SKILL.md" \
      || fail "$skill ne lance pas require-token"
  done
}

# Fichiers qui citent la grille qualité par son ancien emplacement.
quality_grid_old_citations() {  # <chemin>…
  # -z : un fichier par enregistrement, [[:space:]]+ attrape aussi une citation repliée sur deux lignes.
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  grep -rlzE -e '«[[:space:]]+Grille[[:space:]]+qualité[[:space:]]+»[[:space:]]+de' \
    -e 'grille[[:space:]]+(qualité[[:space:]]+)?de[[:space:]]+`feature`' \
    -e 'grille[[:space:]]+qualité[[:space:]]+du[[:space:]]+skill' \
    -e 'grille[[:space:]]+qualité[[:space:]]+\(ci-dessous\)' \
    -e 'tri[[:space:]]+des[[:space:]]+retours[[:space:]]+et[[:space:]]+la[[:space:]]+grille[[:space:]]+qualité' \
    -e '§ « Grille qualité » \|' "$@"
}

test_quality_grid_cited_by_path() {
  local hits
  [[ -f "$REPO_SRC/global/grille-qualite.md" ]] || fail "global/grille-qualite.md absent"
  hits="$(quality_grid_old_citations "$REPO_SRC/global" "$REPO_SRC/CLAUDE.md" "$REPO_SRC/docs/domaine.md")" \
    || [[ $? -eq 1 ]] || fail "grep en erreur"
  assert_eq "$hits" "" "grille qualité citée par l'ancien emplacement"
}

test_quality_grid_guard_catches_folded_citation() {
  local dir
  dir="$(mktemp -d)"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  printf 'la grille\nde `feature`\n' >"$dir/a.md"
  printf 'la « Grille\nqualité » de feature\n' >"$dir/b.md"
  printf 'a|b § « Grille qualité » b\n' >"$dir/c.md"
  assert_eq "$(quality_grid_old_citations "$dir" | sort)" "$(printf '%s\n' "$dir/a.md" "$dir/b.md")" \
    "citations repliées détectées, | hors tableau ignoré"
  rm -rf "$dir"
}

test_triage_rates_relevance() {
  local skill tri comments
  skill="$(cat "$REPO_SRC/global/skills/feature/SKILL.md")"
  comments="$(cat "$REPO_SRC/global/skills/pr/comments.md")"
  tri="$(sed -n '/^## Tri des retours/,/^## Grille qualité/p' "$REPO_SRC/global/skills/feature/SKILL.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$tri" '`Pertinence : <probabilité>, <impact>, correctif <coût> — <quand ça arrive>`'
  assert_contains "$tri" '**courant** (un usage normal y passe)'
  assert_contains "$tri" 'Elle se juge dans le contexte du projet'
  assert_contains "$tri" '« non vérifié » tient lieu de probabilité ; « quand ça arrive » dit le chemin supposé'
  assert_contains "$tri" 'sinon « non vérifié », classé comme **rare**, sauf'
  assert_contains "$tri" '- Reproduction : elle ne change pas la classe'
  assert_not_contains "$tri" 'elle, il est **rare**'
  assert_contains "$tri" 'Courant × cassé n'"'"'y suffit qu'"'"'avec le défaut constaté'
  local repro='Un **courant** ou un **cassé** sans reproduction lancée (test, commande, scénario) ne compte pas'
  local f
  for f in agents/pr-reviewer.md agents/sdd-final-reviewer.md agents/frontend-reviewer.md skills/pr/review.md; do
    assert_contains "$(cat "$REPO_SRC/global/$f")" '« Gravité des reviews »'
    assert_not_contains "$(cat "$REPO_SRC/global/$f")" "$repro"
    assert_contains "$(cat "$REPO_SRC/global/$f")" '(sauf impact données ou cassé : « non vérifié », voir « Gravité des reviews »)'
  done
  assert_contains "$tri" '**Gravité des reviews**'
  assert_not_contains "$tri" "$repro"
  assert_not_contains "$tri" 'la lancer soi-même'
  assert_contains "$tri" 'Le relecteur ne lance pas de reproduction'
  assert_contains "$tri" 'Lancer un test existant ou la vérification de sa grille reste permis'
  assert_contains "$tri" 'Un impact **données** ou **cassé** au chemin non établi se remonte quand même'
  assert_contains "$tri" 'Le test de non-régression absent d'"'"'un correctif reste'
  assert_contains "$tri" '**théorique** (aucun usage'
  assert_contains "$tri" '**données** (perte, corruption, fuite, sécurité)'
  assert_contains "$tri" '**trivial** (quelques lignes, ni branche ni test ajoutés)'
  assert_contains "$tri" '- **À trancher** : case « à trancher », « non vérifié » d'"'"'impact **données**, ou case'
  assert_not_contains "$tri" '« non vérifié » de gêne ou cosmétique'
  assert_contains "$tri" 'puis une ligne pour tous les cas limites'
  assert_contains "$comments" 'une ligne pour tous les cas limites écartés (leurs ids)'
  assert_contains "$tri" '**courant** (le bug est arrivé), toujours « à corriger » quels que soient l'"'"'impact et le coût, jamais un cas limite.'
  assert_contains "$tri" '| **courant** | corriger | corriger | corriger si trivial ou petit, sinon à trancher | corriger si trivial, sinon cas limite |'
  assert_contains "$tri" '| **rare** | corriger | corriger si trivial, sinon à trancher | cas limite | cas limite |'
  assert_contains "$tri" '| **théorique** | à trancher | cas limite | cas limite | cas limite |'
  assert_contains "$tri" 'trivial et dans une fonction que la branche touche (section, pour un texte), sinon cas limite'
  assert_contains "$tri" "demande n'est jamais un cas limite"
  assert_contains "$tri" 'ne donne que l'"'"'impact'
  assert_contains "$tri" 'même au correctif facile'
  assert_contains "$tri" '**Point non retenu**'
  assert_contains "$tri" 'ni reste à faire ni issue'
  assert_contains "$tri" 'une ligne par point corrigé d'"'"'office (id, pertinence, coût, SHA)'
  assert_contains "$tri" 'sauf cas limite établi'
  assert_not_contains "$tri" '2-3 lignes : impact concret, options, recommandation'
  assert_contains "$skill" '| « Le correctif est facile, je le fais » |'
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$tri" '(`Pertinence : <impact>, correctif <coût> — <où>`) ; un faux positif'
}

test_leftovers_drop_edge_cases() {
  local comments push merge triager
  comments="$(sed -n '/^2\. Pour chaque retour/,/^3\. /p' "$PR_SKILL_DIR/comments.md")"
  push="$(cat "$PR_SKILL_DIR/push.md")"
  merge="$(cat "$PR_SKILL_DIR/merge.md")"
  triager="$(cat "$REPO_SRC/global/agents/feedback-triager.md")"
  assert_contains "$comments" 'sur sa propre PR comme sur celle d'"'"'un autre'
  assert_contains "$comments" 'écarté « cas limite », non corrigé'
  assert_contains "$comments" 'réponse proposée qui cite sa ligne de pertinence'
  assert_contains "$push" 'avec leur ligne de pertinence'
  assert_contains "$push" 'point non retenu de faible pertinence ne va ni au reste à faire ni en issue'
  assert_contains "$merge" 'reliquat de faible pertinence (cas limite) → ni fait ni reporté'
  assert_contains "$triager" '| reliquats | **cas limite** |'
  assert_contains "$triager" '| id | Classe | Pertinence | Preuve |'
  assert_contains "$triager" 'à trancher (cas limite compris) avec sa pertinence'
  assert_contains "$triager" 'sauf cas limite établi'
  assert_not_contains "$triager" 'à trancher : impact, options, recommandation |'
  assert_contains "$triager" '| retours | **à corriger** | case « corriger » du tri'
  assert_contains "$triager" 'case « corriger » du tri ou écart à la demande, défaut confirmé dans le code'
  assert_contains "$(cat "$REPO_SRC/global/skills/feature/SKILL.md")" 'défaut confirmé dans le code (« non'
  assert_contains "$(cat "$REPO_SRC/global/skills/feature/SKILL.md")" '- **À corriger** : case « corriger » ou écart de fidélité ou de conformité'
  assert_contains "$triager" 'sans effet sur le comportement voulu par la spec ni sur la portée'
  assert_contains "$triager" '| reliquats | **faisable ici** | ni cas limite ni « à trancher » du tri'
  assert_contains "$comments" 'jamais un écart'
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$push" '(faible pertinence : cas limite du tri de `feature`, jamais un « à trancher »)'
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$comments" 'faible pertinence (cas limite du tri de `feature`)'
  assert_contains "$triager" 'ou cas limite (défini dans le § « Tri des retours ») |'
  local f
  for f in "$push" "$comments" "$triager" "$(cat "$REPO_SRC/docs/domaine.md")"; do
    assert_not_contains "$f" 'remarque sans probabilité non triviale'
  done
  assert_contains "$triager" 'Chaque point, sauf faux positif, reçoit sa ligne de pertinence'
  assert_contains "$(cat "$REPO_SRC/global/skills/feature/SKILL.md")" 'Seule définition : agents et skills y renvoient'
  assert_contains "$(cat "$REPO_SRC/global/skills/feature/SKILL.md")" 'ou sort de ce que la branche touche. Jamais un impact **données**.'
  assert_contains "$(cat "$REPO_SRC/global/skills/feature/SKILL.md")" '(copie de règle qui la contredit comprise)'
  assert_contains "$triager" '| retours | **à trancher** | « à trancher » du tri'
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$comments" '« à trancher » du tri de `feature`'
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$comments" '- « à corriger » (« à corriger » du tri de `feature`)'
  assert_not_contains "$comments" 'case « corriger » du tri'
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$(cat "$PR_SKILL_DIR/comments.md")" 'Issue Sonar écartée « cas limite » : statut `accept`'
}

test_review_remarks_carry_relevance() {
  local review reviewer final
  review="$(cat "$PR_SKILL_DIR/review.md")"
  reviewer="$(cat "$REPO_SRC/global/agents/pr-reviewer.md")"
  final="$(cat "$REPO_SRC/global/agents/sdd-final-reviewer.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$reviewer" '`texte` commence par sa ligne de pertinence'
  local tri
  tri="$(sed -n '/^## Tri des retours/,/^## Grille qualité/p' "$REPO_SRC/global/skills/feature/SKILL.md")"
  assert_contains "$tri" 'C ou I exigent un impact **données**, une probabilité **courant** avec un impact **cassé**, ou un écart à la demande'
  assert_contains "$tri" 'Le test de non-régression absent d'"'"'un correctif reste'
  assert_contains "$review" 'la ligne de pertinence'
  assert_contains "$final" 'un écart de fidélité du §1, copie de règle du §2 comprise, y est un écart à la demande'
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$(cat "$REPO_SRC/global/agents/humanizer-writer.md")" 'Une ligne `Pertinence : …` reste aussi telle quelle.'
}

# Gardes du skill derive (spec 2026-12-09-derive-doc-code, R1, R6-R9).
test_derive_skill_states_its_guards() {
  local f="$REPO_SRC/global/skills/derive/SKILL.md" t p
  [[ -f "$f" ]] || fail "derive/SKILL.md absent"
  t="$(cat "$f")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  for p in 'name: derive' 'templates/' 'glossaire que désigne le skill `ddd`' \
    'Hors dépôt git, ou aucun document' '`CLAUDE.md` « global » versionné' 'arbre modifié' \
    'derive-checker' 'modèle **Sonnet**' 'Plus de 10 documents' 'sans accord, rien ne part' \
    'relancée une fois' 'jamais « aucune dérive »' "Rien de ce qui concorde n'apparaît" \
    "ne compte qu'une fois" 'sans proposition' '« Corrections »' 'doc ou code à aligner' \
    "Sans réponse, rien n'est écrit" 'tous lancés dans un même message' \
    "L'agent du projet de même nom prime" 'Brief, rien de la conversation' 'Aucune dérive : ' \
    'lesquelles ? D1, D3' "Le code lu est l'arbre de travail" 'rapport de dérive du <date>' \
    "dans l'ordre de \`git ls-files\`"; do
    assert_contains "$t" "$p"
  done
}
