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
  # Fichiers de cas (<action>-<cas>.md) : hors table, mais cités par SKILL.md.
  while read -r f; do
    grep -qF "\`$f\`" "$PR_SKILL_DIR/SKILL.md" || fail "$f absent de la liste des fichiers de cas de pr/SKILL.md"
  done < <(grep -E '^(push|merge|comments|review)-[a-z]+\.md$' <<<"$files")
  files="$(grep -vE '^(push|merge|comments|review)-[a-z]+\.md$' <<<"$files")"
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
  hits="$(quality_grid_old_citations "$REPO_SRC/global" "$REPO_SRC/CLAUDE.md" "$REPO_SRC/.claude/rules" "$REPO_SRC/docs/domaine.md")" \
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

# shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
test_conflict_check_before_reviews() {
  local feature bugfix
  feature="$(flat "$FEATURE_DIR/reviews.md")"
  bugfix="$(cat "$REPO_SRC/global/skills/bugfix/SKILL.md")"
  assert_contains "$feature" 'puis `git merge-tree --write-tree HEAD origin/<base>`'
  assert_contains "$feature" 'Conflit : sortie 1 et sortie standard non vide'
  assert_contains "$feature" 'Branche déjà poussée : ne pas la réécrire'
  assert_contains "$bugfix" "D'abord commiter le correctif en \`WIP\`"
  assert_contains "$feature" 'fetch en échec ou autre erreur → la diagnostiquer, sans conclure'
  assert_contains "$feature" 'sans réunir les commits'
  assert_contains "$bugfix" 'Puis le contrôle de conflit avec la base'
  assert_contains "$bugfix" "Dans l'arbre qui porte \`fix/<sujet>\` (plusieurs bugs : \`git -C <worktree>\` à chaque commande)"
  assert_contains "$bugfix" 'seuls les commits non poussés sont refaits'
  assert_contains "$bugfix" 'ne pas faire le `reset`, s'"'"'arrêter et le dire'
}

test_triage_asks_only_on_spec_decision() {
  local f text
  for f in skills/feature/tri.md agents/feedback-triager.md; do
    text="$(cat "$REPO_SRC/global/$f")"
    assert_contains "$text" "décision de la spec (une phrase seulement devenue fausse s'amende d'office"
    assert_not_contains "$text" 'touche la spec'
  done
  assert_not_contains "$(feature_all)" 'touche la spec'
  for f in skills/pr/merge.md agents/feedback-triager.md; do
    assert_contains "$(cat "$REPO_SRC/global/$f")" 'sans effet sur une décision de la spec'
  done
}

test_stale_comments_are_fixed() {
  assert_contains "$(cat "$REPO_SRC/global/grille-qualite.md")" '**Commentaires après un changement**'
  assert_contains "$(cat "$FEATURE_DIR/tri.md")" 'Jamais non plus un commentaire que la branche a rendu faux : il se corrige'
  assert_contains "$(flat "$REPO_SRC/global/skills/pr/comments.md")" 'ni un commentaire ou un passage de doc que la branche a rendu faux'
  assert_contains "$(flat "$REPO_SRC/global/agents/sdd-implementer.md")" 'un commentaire ou docblock que la tâche rend faux se corrige dans son commit, même dans un fichier hors liste'
  assert_contains "$(flat "$FEATURE_DIR/execution.md")" "Exception : le commentaire que la tâche rend faux, corrigé dans un fichier hors liste et cité au rapport, s'accepte tel quel"
  assert_contains "$(flat "$FEATURE_DIR/execution.md")" 'Commentaire devenu faux signalé par un implémenteur du lot : le contrôleur le corrige sur la branche'
}

test_gesture_wiring_is_tested_from_the_screen() {
  assert_contains "$(flat "$FEATURE_DIR/plan.md")" "se teste depuis l'écran ou le point d'entrée réel"
  assert_contains "$(cat "$REPO_SRC/global/skills/bugfix/SKILL.md")" "Cause dans le branchement d'un geste à son effet : le test part de l'écran"
  assert_contains "$(flat "$REPO_SRC/global/agents/sdd-final-reviewer.md")" "depuis l'écran ou le point d'entrée réel si la cause est un branchement"
}

test_triage_rates_relevance() {
  local skill tri comments
  skill="$(cat "$FEATURE_DIR/conception.md")"
  comments="$(cat "$REPO_SRC/global/skills/pr/comments.md")"
  tri="$(cat "$FEATURE_DIR/tri.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$tri" '`Pertinence : <probabilité>, <impact>, correctif <coût> — <quand ça arrive>`'
  assert_contains "$tri" '**courant** (un usage normal y passe)'
  assert_contains "$tri" 'Un code qui le permet ne suffit pas : la probabilité se juge dans le contexte du projet (utilisateurs, organisation réelle,'
  assert_contains "$tri" '« non vérifié » tient lieu de probabilité ; « quand ça arrive » dit le chemin supposé'
  assert_contains "$tri" 'sinon « non vérifié », classé comme **rare**, sauf'
  assert_contains "$skill" 'dire ce que montre le champ pendant la lecture, après un échec et quand la source change'
  assert_contains "$tri" "Un chemin n'est établi qu'avec le gabarit ou la fonction lus en entier"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$skill" 'dossier de specs que fixent les consignes du projet (à défaut `docs/superpowers/specs/`)'
  assert_contains "$tri" '- Reproduction : elle ne change pas la classe'
  assert_contains "$tri" 'Jamais non plus un point cosmétique qui viole une règle écrite du projet.'
  assert_contains "$tri" 'Jamais non plus une régression **courante** ou **rare** que la spec ne demande pas'
  assert_contains "$comments" 'ni une régression courante ou rare'
  assert_contains "$(flat "$FEATURE_DIR/tri.md")" 'le point est « à corriger » (case « corriger », ou correctif trivial ou petit) ou « à trancher » (lourd hors case « corriger », ou condition de « À corriger » non remplie), même si sa case dit autre chose. Une régression **théorique** suit la grille.'
  assert_contains "$(flat "$REPO_SRC/global/agents/feedback-triager.md")" "une régression courante ou rare que la spec ne demande pas n'en est jamais un"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$(cat "$REPO_SRC/global/agents/feedback-triager.md")" '- La base de la PR (`baseRefName`)'
  assert_contains "$(cat "$REPO_SRC/docs/domaine.md")" 'un commentaire ou un passage de doc que la branche a rendu faux ni une régression courante ou rare que la spec ne demande pas'
  assert_contains "$tri" "ne s'écarte qu'après un grep de sa notion dans toutes les règles écrites du projet"
  assert_contains "$comments" 'ni un point cosmétique qui viole une règle écrite du projet'
  assert_contains "$(cat "$REPO_SRC/global/agents/feedback-triager.md")" '- Un point cosmétique ne s'"'"'écarte, ni ne se classe « cas limite »'
  assert_not_contains "$(feature_all)" 'elle, il est **rare**'
  assert_contains "$tri" 'Courant × cassé n'"'"'y suffit qu'"'"'avec le défaut constaté'
  local repro='Un **courant** ou un **cassé** sans reproduction lancée (test, commande, scénario) ne compte pas'
  local f
  for f in agents/pr-reviewer.md agents/sdd-final-reviewer.md agents/frontend-reviewer.md skills/pr/review.md; do
    assert_contains "$(cat "$REPO_SRC/global/$f")" '« Gravité des reviews »'
    assert_not_contains "$(cat "$REPO_SRC/global/$f")" "$repro"
  done
  for f in agents/sdd-final-reviewer.md agents/frontend-reviewer.md; do
    assert_contains "$(cat "$REPO_SRC/global/$f")" '(sauf impact données ou cassé : « non vérifié », voir « Gravité des reviews »)'
  done
  # /pr review garde la remarque au déclencheur non établi, publiée sous « À vérifier »
  for f in agents/pr-reviewer.md skills/pr/review.md; do
    # shellcheck disable=SC2016
    assert_contains "$(cat "$REPO_SRC/global/$f")" '`confirme: false`, pertinence « non vérifié », non-bloquant'
  done
  assert_contains "$tri" '**Gravité des reviews**'
  assert_contains "$tri" 'publié sous
« À vérifier »'
  # l'agent ne voit pas les fils Copilot : sa bloquante sur le même point reste (étape 3b)
  assert_contains "$(cat "$REPO_SRC/global/skills/pr/review.md")" 'faites, hors fils Copilot (l'"'"'étape 3b les applique)'
  assert_not_contains "$(feature_all)" "$repro"
  assert_not_contains "$(feature_all)" 'la lancer soi-même'
  assert_contains "$tri" 'Le relecteur ne lance pas de reproduction'
  assert_contains "$tri" 'Lancer un test existant ou la vérification de sa grille reste permis'
  assert_contains "$tri" 'Un impact **données** ou **cassé** au chemin non établi se remonte quand même'
  assert_contains "$tri" 'Le test de non-régression absent d'"'"'un correctif reste'
  assert_contains "$tri" '**théorique** (aucun usage'
  assert_contains "$tri" '**données** (perte, saisie non enregistrée comprise, corruption, fuite, sécurité)'
  assert_contains "$tri" '**trivial** (quelques lignes, ni branche ni test ajoutés)'
  assert_contains "$tri" '- **À trancher** : case « à trancher », « non vérifié » d'"'"'impact **données**, ou case'
  assert_not_contains "$(feature_all)" '« non vérifié » de gêne ou cosmétique'
  assert_contains "$tri" 'puis une ligne pour tous les cas limites'
  assert_contains "$comments" 'une ligne pour tous les cas limites écartés (leurs ids)'
  assert_contains "$tri" '**courant** (le bug est arrivé), toujours « à corriger » quels que soient l'"'"'impact et le coût, jamais un cas limite.'
  assert_contains "$tri" '| **courant** | corriger | corriger | corriger si trivial ou petit, sinon à trancher | cas limite |'
  assert_contains "$tri" '| **rare** | corriger | corriger si trivial, sinon à trancher | cas limite | cas limite |'
  assert_contains "$tri" '| **théorique** | à trancher | cas limite | cas limite | cas limite |'
  assert_contains "$tri" 'un écart à la grille qualité se corrige si le correctif est trivial et dans une fonction que la branche touche (section, pour un texte), sinon cas limite'
  assert_contains "$tri" 'toute autre remarque (lisibilité, formulation, doc) est un cas limite, même au correctif trivial'
  assert_contains "$tri" "demande n'est jamais un cas limite"
  assert_contains "$tri" 'ne donne que l'"'"'impact'
  assert_contains "$tri" 'même au correctif facile'
  assert_contains "$tri" '**Point non retenu**'
  assert_contains "$tri" 'ni reste à faire ni issue'
  assert_contains "$tri" 'une ligne par point corrigé d'"'"'office (id, pertinence, coût, SHA)'
  assert_contains "$tri" 'sauf cas limite établi'
  assert_not_contains "$(feature_all)" '2-3 lignes : impact concret, options, recommandation'
  assert_contains "$tri" '| « Le correctif est facile, je le fais » |'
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
  assert_contains "$push" 'Un point que « Report » du même fichier ne retient pas ne va ni au reste à faire ni en issue et n'"'"'est pas proposé'
  assert_contains "$push" 'chaque point que la branche ajoute ou reformule, commité avant ce push compris'
  assert_contains "$push" 'affirme du code ou d'"'"'un service tiers se vérifie'
  assert_contains "$(cat "$REPO_SRC/global/skills/todo/SKILL.md")" 'dans son aide officielle, la doc du dépôt ne suffisant pas'
  assert_contains "$(cat "$REPO_SRC/global/skills/todo/SKILL.md")" 'ou porté dans une issue, quelle que soit l'"'"'action : ce que Claude y affirme du code se vérifie dans le code (écritures et lectures, pas un nom)'
  assert_contains "$push" 'ce qu'"'"'il affirme de plus que le point contrôlé se vérifie comme lui'
  assert_contains "$push" 'aux specs du dépôt et aux issues ouvertes (dépôt aux issues activées)'
  assert_contains "$push" 'en double d'"'"'un autre point → le corriger ou le retirer'
  assert_contains "$push" 'suivi par une issue ouverte → le garder, avec renvoi'
  assert_contains "$push" 'Puis commiter le fichier avec la PR, corrections du contrôle comprises'
  assert_contains "$push" 'Point contredit par une spec (étape 2) : même arrêt'
  assert_contains "$push" 'contredit par une spec → demander ce qui fait foi'
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$merge" 'reliquat de faible pertinence (cas limite) ou que « Report » de `tri.md` ne retient pas → ni fait ni reporté'
  assert_contains "$triager" '| reliquats | **cas limite** |'
  assert_contains "$triager" '| id | Classe | Pertinence | Preuve |'
  assert_contains "$triager" 'à trancher (cas limite compris) avec sa pertinence'
  assert_contains "$triager" 'sauf cas limite établi'
  assert_not_contains "$triager" 'à trancher : impact, options, recommandation |'
  assert_contains "$triager" '| retours | **à corriger** | case « corriger » du tri'
  assert_contains "$triager" 'case « corriger » du tri ou écart à la demande, défaut confirmé dans le code'
  assert_contains "$(cat "$FEATURE_DIR/tri.md")" 'défaut confirmé dans le code (« non'
  assert_contains "$(cat "$FEATURE_DIR/tri.md")" '- **À corriger** : case « corriger » ou écart de fidélité ou de conformité'
  assert_contains "$triager" 'sans effet sur le comportement voulu par la spec ni sur la portée'
  assert_contains "$triager" '| reliquats | **faisable ici** | ni cas limite ni « à trancher » du tri'
  assert_contains "$comments" 'jamais un écart'
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$comments" 'faible pertinence (cas limite du tri de `feature`)'
  assert_contains "$triager" 'ou cas limite (défini dans le § « Tri des retours ») |'
  local f
  for f in "$push" "$comments" "$triager" "$(cat "$REPO_SRC/docs/domaine.md")"; do
    assert_not_contains "$f" 'remarque sans probabilité non triviale'
  done
  assert_contains "$triager" 'Chaque point, sauf faux positif, reçoit sa ligne de pertinence'
  assert_contains "$(cat "$FEATURE_DIR/tri.md")" 'Seule définition : agents et skills y renvoient'
  assert_contains "$(cat "$FEATURE_DIR/tri.md")" 'en correction. Jamais un impact **données**.'
  assert_contains "$(cat "$FEATURE_DIR/tri.md")" '(copie de règle qui la contredit comprise)'
  assert_contains "$triager" '| retours | **à trancher** | « à trancher » du tri'
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$comments" '« à trancher » du tri de `feature`'
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$comments" '- « à corriger » (« à corriger » du tri de `feature`)'
  assert_not_contains "$comments" 'case « corriger » du tri'
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$(cat "$PR_SKILL_DIR"/comments*.md)" 'Issue Sonar écartée « cas limite » : statut `accept`'
}

# Dette sans effet et cas rares : ni issue ni reste à faire, le tri en est la seule définition.
test_report_filters_debt_without_effect() {
  local tri
  tri="$(flat "$FEATURE_DIR/tri.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  {
    assert_contains "$tri" 'si « Report » le retient ; sinon il reste dans `final-review.md`'
    assert_contains "$tri" '- un impact **données** courant, rare ou « non vérifié » ;'
    assert_contains "$tri" '- un problème **courant** d'"'"'impact **cassé** ou **gêne**, ressenti par l'"'"'utilisateur du projet ;'
    assert_contains "$tri" '- une régression courante ou rare que la spec ne demande pas ;'
    assert_contains "$tri" 'au reste à faire seulement, sans issue : une évolution fonctionnelle'
    assert_contains "$tri" '- un point que l'"'"'utilisateur demande lui-même de reporter.'
    assert_contains "$tri" 'Tout le reste n'"'"'est ni reporté ni proposé : dette sans effet pour l'"'"'utilisateur'
    assert_contains "$(flat "$PR_SKILL_DIR/push.md")" 'chaque point ajouté qui est un problème retenu par « Report »'
    assert_contains "$(flat "$PR_SKILL_DIR/merge.md")" 'déjà au reste à faire avant la PR, ou noté « reporté à la demande de l'"'"'utilisateur » dans `final-review.md`, il y reste'
    assert_contains "$(flat "$PR_SKILL_DIR/merge.md")" 'un problème retenu par « Report » de `tri.md`, ou un point que l'"'"'utilisateur demande de reporter, devient une issue'
    assert_contains "$(flat "$FEATURE_DIR/reviews.md")" 'ne reporte au reste à faire et en issues que ceux que « Report » de `tri.md` retient'
    assert_contains "$(flat "$FEATURE_DIR/conception.md")" '*laissé* (ni reste à faire ni issue, sauf si « Report » de `tri.md` le retient)'
    assert_contains "$(flat "$FEATURE_DIR/execution.md")" 'le hors périmètre de la spec que « Report » de `tri.md` retient'
    assert_contains "$(flat "$REPO_SRC/global/agents/feedback-triager.md")" '| reliquats | **non reporté** | le reste, si « Report » ne le retient pas'
    assert_contains "$tri" '(projet sans reste à faire : citée au rapport)'
    assert_contains "$tri" 'jamais un écarté, sauf si l'"'"'utilisateur demande de le reporter'
    assert_contains "$tri" 'Un passage de la doc du projet (AGENTS.md, README, glossaire) que la branche a rendu faux suit la même règle'
    assert_contains "$(flat "$REPO_SRC/docs/domaine.md")" 'sinon un problème retenu par « Report » de `tri.md`, ou un point'
    assert_contains "$(flat "$FEATURE_DIR/plan.md")" 'fichier déjà au-delà avant la branche exclus'
    assert_contains "$(flat "$REPO_SRC/global/agents/feedback-triager.md")" 'sauf point noté « reporté à la demande de l'"'"'utilisateur »'
    assert_contains "$(flat "$REPO_SRC/global/agents/feedback-triager.md")" 'sauf cas limite établi ou dette sans effet pour l'"'"'utilisateur'
    assert_contains "$(flat "$REPO_SRC/global/agents/feedback-triager.md")" '« faisable ici », sinon « non reporté », en mode `reliquats`'
    assert_contains "$(flat "$REPO_SRC/global/agents/lessons-extractor.md")" 'sauf garde qui ne protège que d'"'"'une dette sans effet pour l'"'"'utilisateur'
    assert_contains "$(flat "$REPO_SRC/global/agents/frontend-reviewer.md")" 'comme hors périmètre (« Report » de'
    assert_contains "$(flat "$REPO_SRC/global/skills/todo/SKILL.md")" 'si « Report » de `~/.claude/skills/feature/tri.md` les retient'
  }
  assert_contains "$(flat "$REPO_SRC/global/grille-qualite.md")" 'un fichier déjà au-delà avant la branche ne se signale pas, même s'"'"'il grossit'
}

# Risque Faible : une branche déjà relue par Opus n'est relue sur la PR que si autre chose que ses correctifs a changé.
test_suite_skips_second_review() {
  local suite review
  suite="$(flat "$PR_SKILL_DIR/push-suite.md")"
  review="$(flat "$PR_SKILL_DIR/review.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  {
    assert_contains "$(flat "$FEATURE_DIR/reviews.md")" '`Relue par Opus : <SHA complet du commit relu>`'
    assert_contains "$(flat "$FEATURE_DIR/reviews.md")" 'sans verdict, pas de ligne'
    assert_contains "$(cat "$REPO_SRC/global/skills/bugfix/SKILL.md")" 'ligne `Relue par Opus` (Opus lancé seulement)'
    assert_contains "$suite" 'Branche déjà relue → `comments` seul, sans `review`'
    assert_contains "$suite" '`git -C <arbre> diff <sha> HEAD` ne montre que des correctifs que ce fichier liste, de coût trivial ou petit'
    assert_contains "$suite" 'Ligne absente, SHA introuvable, correctif lourd ou changement non listé (rebase compris) → `review comments`'
    assert_contains "$suite" 'aucune review sur la PR : ses seuls commits, en consigne'
    assert_contains "$suite" 'du reste à faire et des documents de suivi sont permis sans être listés'
    assert_contains "$suite" 'ou correctif lourd de `comments` seul, poussé : un tour de `review comments`'
    assert_contains "$suite" '`/pr N comments` si la condition « Branche déjà relue » de l'"'"'étape 2 tient encore'
    assert_contains "$review" 'est laissé de côté, son nombre seul au rapport'
    assert_contains "$review" 'Seuls y vont les défauts que la PR introduit ou aggrave'
  }
}

test_review_remarks_carry_relevance() {
  local review reviewer final
  review="$(cat "$PR_SKILL_DIR/review.md")"
  reviewer="$(cat "$REPO_SRC/global/agents/pr-reviewer.md")"
  final="$(cat "$REPO_SRC/global/agents/sdd-final-reviewer.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$reviewer" '`texte` commence par sa ligne de pertinence'
  local tri
  tri="$(flat "$FEATURE_DIR/tri.md")"
  assert_contains "$tri" 'C ou I exigent un impact **données**, une probabilité **courant** avec un impact **cassé**, ou un écart à la demande'
  assert_contains "$tri" 'Le test de non-régression absent d'"'"'un correctif reste'
  assert_contains "$review" 'la ligne de pertinence'
  assert_contains "$final" 'un écart de fidélité du §1, copie de règle du §2 comprise, y est un écart à la demande'
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$(cat "$REPO_SRC/global/agents/humanizer-writer.md")" 'Une ligne `Pertinence : …` reste aussi telle quelle.'
}

# Après un push forcé, la relecture repart de ce qui a changé (range-diff), pas du diff complet.
# shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
test_review_rewritten_pr_uses_range_diff() {
  local review reviewer domaine
  review="$(cat "$PR_SKILL_DIR/review.md")"
  reviewer="$(cat "$REPO_SRC/global/agents/pr-reviewer.md")"
  domaine="$(cat "$REPO_SRC/docs/domaine.md")"
  assert_contains "$review" 'git range-diff'
  assert_contains "$review" 'git fetch origin <baseRefName> <commit_id>'
  assert_contains "$review" 'git rev-list --merges --first-parent origin/<baseRefName>..HEAD'
  assert_contains "$review" 'git rev-list --count origin/<baseRefName>..HEAD'
  assert_contains "$review" 'les `fichier:ligne` des remarques viennent toujours de `git diff origin/<baseRefName>...HEAD`'
  assert_contains "$review" 'git diff <commit_id> HEAD'
  assert_contains "$reviewer" 'git diff <commit_id> HEAD'
  assert_contains "$reviewer" 'git range-diff` entre l'"'"'ancienne série et la nouvelle'
  assert_contains "$reviewer" 'les `fichier:ligne` viennent toujours de `git diff origin/<baseRefName>...HEAD`'
  assert_not_contains "$reviewer" 'la sortie de `git range-diff`'
  assert_contains "$domaine" 'git diff <commit_id> HEAD'
  assert_contains "$domaine" 'git rev-list --merges --first-parent origin/<base>..HEAD'
  assert_not_contains "$domaine" 'sinon diff complet contre la base'
  assert_contains "$domaine" 'git range-diff'
  assert_contains "$review" 'Un commit non apparié'
  assert_contains "$reviewer" 'commit non apparié'
  assert_contains "$domaine" 'commit non apparié'
}

# Relecture demandée : une review part toujours, et une réserve d'un autre relecteur retient l'approbation.
# shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
test_review_requested_always_publishes() {
  local review reviewer domaine
  review="$(cat "$PR_SKILL_DIR/review.md")"
  reviewer="$(cat "$REPO_SRC/global/agents/pr-reviewer.md")"
  domaine="$(cat "$REPO_SRC/docs/domaine.md")"
  assert_contains "$review" 'une review part toujours'
  assert_contains "$review" '| non | oui | review `COMMENT` sans `comments`'
  assert_contains "$review" '| non | non | `APPROVE`'
  assert_contains "$review" 'gh pr list --search "review-requested:@me"'
  assert_contains "$review" '4b. **Réponses aux fils**'
  assert_contains "$review" 'Ne résoudre aucun fil.'
  assert_not_contains "$review" 'bloquante de soi'
  assert_not_contains "$review" 'memberships'
  assert_contains "$reviewer" 'Pour chaque point ouvert'
  assert_contains "$reviewer" "retient l'approbation : oui | non"
  assert_contains "$domaine" '| Réserve |'
  assert_not_contains "$domaine" 'bloquante de soi ouverte'
  # point ouvert : pas le commentaire pr-risk, pas le rappel d'une réserve
  assert_contains "$review" '`<!-- pr-risk -->`, `Bot` et Copilot.'
  assert_contains "$review" 'sous le titre « Réserves »'
  assert_contains "$(cat "$PR_SKILL_DIR/comments.md")" 'Un point sous le titre « Réserves »'
  # réponses : écrites avant la review, jamais deux fois, échec rapporté
  assert_contains "$review" "Les réponses s'écrivent avant de publier la review"
  assert_contains "$review" 'que ni un commentaire ni une review de soi ne'
  assert_contains "$review" 'Réponse en échec : publier les suivantes'
  assert_contains "$review" 'répond encore `true`'
  assert_contains "$review" "la session en juge d'après sa ligne de"
  assert_contains "$review" 'Sans réponse, ce point retiendra'
}

# Ligne que GitHub ne sait pas commenter : commentaire du fichier, pas un paragraphe du body sans fil.
test_review_comments_the_file_when_line_is_out_of_hunks() {
  local review fichier
  review="$(cat "$PR_SKILL_DIR/review.md")"
  fichier="$(cat "$PR_SKILL_DIR/review-fichier.md")"
  assert_contains "$review" 'fichier du diff → commentaire du fichier, lire'
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$review" 'fichier absent du diff → dans le `body`'
  # shellcheck disable=SC2016 # idem
  assert_contains "$fichier" 'sans la clé `event`'
  assert_contains "$fichier" '/events -f event=COMMENT'
  assert_contains "$fichier" 'supprimer le brouillon'
  # shellcheck disable=SC2016 # idem
  assert_contains "$(cat "$PR_SKILL_DIR/comments.md")" '`subjectType`'
  # plage à cheval sur deux hunks : la ligne reste commentable
  # shellcheck disable=SC2016 # idem
  assert_contains "$review" 'commentaire de ligne sur `line`, sans `start_line`'
  # envoi en échec : pas de brouillon orphelin, qui bloquerait la relance
  # shellcheck disable=SC2016 # idem
  assert_contains "$fichier" "Échec de l'envoi : relire d'abord \`state\`"
  # review sans commentaire de ligne : jq ne doit pas échouer sur `comments` absent
  assert_contains "$review" '.comments[]?.body +='
  assert_contains "$review" '[.body, .comments[]?.body]'
  # commentaires de fichier : envoyés par fichiers.sh, que la garde de signature ne voit pas
  # shellcheck disable=SC2016 # variable jq
  assert_contains "$fichier" 'all(.[].body; endswith($s))'
}

# GitHub montre à leur auteur les fils d'une review en brouillon : ni déjà faits, ni retours.
test_pr_ignores_pending_review_threads() {
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$(cat "$PR_SKILL_DIR/review.md")" 'fil dont le premier commentaire est `PENDING`'
  # shellcheck disable=SC2016 # idem
  assert_contains "$(cat "$PR_SKILL_DIR/comments.md")" 'nodes { state author { __typename login } }'
  # shellcheck disable=SC2016 # idem
  assert_contains "$(cat "$PR_SKILL_DIR/comments.md")" 'review en brouillon (`state` `PENDING`)'
}

# Fil résolu sans correction : sa bloquante retrouvée repart, sinon la review approuverait le défaut (issue 255).
test_review_republishes_blocker_of_thread_resolved_unfixed() {
  local review domaine
  review="$(cat "$PR_SKILL_DIR/review.md")"
  domaine="$(cat "$REPO_SRC/docs/domaine.md")"
  assert_not_contains "$review" 'résolue ou non ; une remarque résolue dont le code a régressé est nouvelle'
  # agent (étape 2) et fusion avec code-review (étape 3b)
  assert_contains "$review" 'bloquante dont le fil le plus récent sur ce point est résolu'
  assert_contains "$review" 'Sauf aussi contre un fil résolu, le plus récent sur ce point'
  # une réponse qui tient lève le point : sans cette clause, chaque relecture republierait la remarque
  assert_contains "$review" 'dans un fil de ce point le lève'
  assert_contains "$review" 'un fil de ce point qui le lève'
  # après une republication, le fil le plus récent prime : sinon l'ancien fil résolu la ferait repartir sans fin
  assert_contains "$review" 'même point, non résolu, prime'
  # l'agent juge la réponse d'un fil résolu : il doit la recevoir
  assert_contains "$review" 'pour un fil résolu, tous ses commentaires'
  assert_contains "$domaine" 'une bloquante dont le fil a été résolu sans correction'
  assert_contains "$domaine" 'résolue ou non ; exceptions dans les invariants'
  # fil résolu sans toucher au code : sa ligne sort du périmètre incrémental, l'agent le vérifie quand même
  assert_contains "$review" 'fils résolus qui seraient bloquants, même hors périmètre'
  assert_contains "$(cat "$REPO_SRC/global/agents/pr-reviewer.md")" 'fils résolus qui seraient bloquants, même hors périmètre'
  assert_contains "$domaine" 'même hors du périmètre incrémental'
  # code-review retrouve aussi ce fil : le filtre de périmètre de l'étape 3b ne l'écarte pas
  assert_contains "$review" "(ou sur le point d'un fil résolu qui serait bloquant, exception de l'étape 1)"
}

# Gardes du skill derive (spec 2026-12-09-derive-doc-code, R1, R6-R9).
test_derive_skill_states_its_guards() {
  local f="$REPO_SRC/global/skills/derive/SKILL.md" t p
  [[ -f "$f" ]] || fail "derive/SKILL.md absent"
  t="$(cat "$f")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  for p in 'name: derive' 'templates/' 'glossaire que désigne le skill `ddd`' \
    'Hors dépôt git, ou aucun document' '`CLAUDE.md` « global » versionné' 'arbre modifié' \
    'derive-checker' 'modèle **Haiku**' 'Plus de 10 documents' 'sans accord, rien ne part' \
    'relancée une fois' 'jamais « aucune dérive »' "Rien de ce qui concorde n'apparaît" \
    "ne compte qu'une fois" 'sans proposition' '« Corrections »' 'doc ou code à aligner' \
    "Sans réponse, rien n'est écrit" 'tous lancés dans un même message' \
    "L'agent du projet de même nom prime" 'Brief, rien de la conversation' 'Aucune dérive : ' \
    'lesquelles ? D1, D3' "Le code lu est l'arbre de travail" 'rapport de dérive du <date>' \
    "dans l'ordre de \`git ls-files\`" \
    'AGENTS.md, rule files (.claude/rules/)' '`(^|/)\.claude/rules/.*\.md$`'; do
    assert_contains "$t" "$p"
  done
}

# Chemin de la pile GitHub de merge.md, figé avant refacto (spec 2026-12-09-repointer-pr-suivante, § 5).
test_merge_stack_path_kept() {
  local t p
  t="$(cat "$PR_SKILL_DIR"/merge*.md)"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  for p in 'merger de bas en haut' '« part of a stack »' '-f merge_method=rebase -f merge_action=direct_merge' \
    'GitHub rebase et repointe lui-même la' 'suivante repointée sur main (`gh pr view <suivante> --json baseRefName`)'; do
    assert_contains "$t" "$p"
  done
}

# Le cas de la pile vit dans sa section (spec 2026-12-09-repointer-pr-suivante, § 7).
test_merge_stack_section_extracted() {
  local t
  t="$(cat "$PR_SKILL_DIR"/merge*.md)"
  assert_contains "$t" '## PR empilées'
  assert_contains "$t" 'merger de bas en haut'
}

# La suite sans relecture humaine ne part que si la tête de la PR est jugée Faible par notre pr-risk (push-suite.md).
judged_head() {  # <tête> <commentaire JSON…>
  local q t="$1"
  shift
  q="$(sed -n "/--json headRefOid,comments --jq '/,/ \$t'$/p" "$PR_SKILL_DIR/push-suite.md" |
    sed -e "1s/.*--jq '//" -e "\$s/'$//")"
  [[ -n "$q" ]] || fail "requête de la tête jugée introuvable"
  jq -n --arg t "$t" '{headRefOid: $t, comments: $ARGS.positional}' --jsonargs "$@" | jq -r "$q"
}

risk_comment() {  # <sha> <relectures> [à soi]
  jq -n --arg b $'<!-- pr-risk -->\n<!-- pr-risk-head: '"$1"$' -->\n<!-- pr-risk-humains: '"$2"' -->' \
    --argjson me "${3:-true}" '{viewerDidAuthor: $me, body: $b}'
}

test_pr_suite_compares_judged_head() {
  assert_eq "$(judged_head abc "$(risk_comment abc 0)")" "abc" "tête jugée Faible"
  assert_eq "$(judged_head def "$(risk_comment abc 0)")" "" "verdict sur une autre tête"
  assert_eq "$(judged_head abc "$(risk_comment abc 1)")" "" "tête jugée Moyen"
  assert_eq "$(judged_head abc "$(risk_comment abc 0 false)")" "" "commentaire d'un autre"
  assert_eq "$(judged_head abc)" "" "aucun commentaire"
  local suite
  suite="$(cat "$PR_SKILL_DIR/push-suite.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  {
    assert_contains "$suite" 'avant l'"'"'étape 1 (celle d'"'"'un « Rejeu » comprise) et avant la Fin'
    assert_contains "$suite" 'doit être celui de `git -C <arbre> rev-parse HEAD`'
    assert_contains "$suite" 'Autre SHA, sortie vide ou `gh` en échec → arrêt'
    assert_contains "$suite" 'sinon l'"'"'erreur de `publish.sh` si `pr-risk` n'"'"'a pas publié'
    assert_contains "$suite" '4. **Fin** — tête jugée vérifiée'
    assert_contains "$suite" 'à toute étape : erreur de `gh` ou de `publish.sh` corrigée s'"'"'il y en a une, `git -C <arbre> pull --ff-only`, puis `/pr N push`'
  }
}

# Le cwd peut être le dépôt principal : la tête d'une PR se lit dans son arbre (switch.md vise l'arbre courant).
test_pr_skill_reads_head_in_pr_tree() {
  local hits
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  hits="$(grep -n '`git rev-parse HEAD`' "$PR_SKILL_DIR"/*.md | grep -v '/switch\.md:' || true)"
  assert_eq "$hits" "" 'tête lue hors de l'"'"'arbre de la PR : écrire git -C <arbre>'
}

# Chaque fichier de cas est cité, avec sa condition de lecture, dans le fichier principal seul (pas le glob).
test_pr_case_files_cited_with_condition() {
  local push merge comments
  push="$(cat "$PR_SKILL_DIR/push.md")"
  merge="$(cat "$PR_SKILL_DIR/merge.md")"
  comments="$(cat "$PR_SKILL_DIR/comments.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  {
    assert_contains "$push" '`/pr push draft` (« pousse en draft ») : lire `push-draft.md`'
    assert_contains "$push" 'Faible (0 relecture humaine) sur le commit en tête → lire `push-suite.md`'
    assert_contains "$merge" 'liste gardée pour le rapport) : lire `merge-pile.md` avant l'"'"'étape 1'
    assert_contains "$merge" 'PR du dessus listée en tête de `merge.md`, repointée ou signalée au nettoyage (PR intégrée comprise) : lire'
    assert_contains "$merge" "« Rapport d'une pile » de \`merge-pile.md\` (ligne « Lu »)"
    assert_contains "$comments" 'Issues Sonar : « Réponse » de `comments-sonar.md`.'
    assert_contains "$comments" 'Issues Sonar : « Rapport » de `comments-sonar.md`.'
    assert_contains "$(cat "$PR_SKILL_DIR/recette.md")" 'section « Jenkinsfile » de `merge-deploiement.md`'
    assert_contains "$merge" 'ou si un push sur main déploie : lire'
    assert_contains "$merge" '`merge-deploiement.md` (ligne « Lu ») avant de merger'
    assert_contains "$comments" "L'un des deux : lire \`comments-sonar.md\`"
  }
}

# merge-async seulement pour une pile GitHub (spec R1).
test_merge_async_only_for_github_stack() {
  local t p
  t="$(cat "$PR_SKILL_DIR"/merge*.md)"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  for p in 'Pile GitHub : `gh api repos/<owner/repo>/pulls/<n°> --jq .stack` non nul.' \
    'Seule une PR de pile GitHub passe par `merge-async`' \
    "même si sa base n'est pas main ou qu'une PR ouverte la vise" \
    'merge-async tant qu'"'"'elle est dans une pile' \
    '--state open --json number,author` non vide, liste gardée pour le rapport'; do
    assert_contains "$t" "$p"
  done
  assert_not_contains "$t" "merge-async tant qu'une PR ouverte la vise"
  assert_not_contains "$t" "liste gardée pour le nettoyage et le rapport"
}

# PR du dessus repointée ou signalée au nettoyage, citée au rapport (spec R2, R3).
# Le nettoyage se lit dans merge.md seul : une règle déplacée dans un fichier lu sous condition ne serait pas lue.
test_merge_cleanup_repoints_upper_prs() {
  local t p
  t="$(cat "$PR_SKILL_DIR/merge.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  for p in 'relire `gh pr list --base <branche> --state open`' \
    '`git ls-remote --exit-code origin <branche>` en échec, revérifié toutes les 10 s pendant 1 min au plus' \
    'Toujours là après 1 min : PR du dessus signalées avec leur commande, branche laissée.' \
    'signalée avec `gh pr edit <n°> --base <base>` prête' \
    'quel que soit son auteur, est d'"'"'abord repointée sur la base de la PR dont la branche est supprimée' \
    'Repointage refusé : branche gardée, PR signalée avec la commande.' \
    '(`<base>` : `baseRefName` de la PR mergée)' \
    'relue ici (jamais la liste' 'prise en tête de `merge.md`) :' 'main pour la PR du bas' \
    'le « sauf si » ci-dessous garde cette autre branche, aucune PR repointée' \
    'fermée sans merge au contenu déjà dans main' \
    'supprime pas, hors PR fermée sans merge au contenu absent de main (voir plus haut)' \
    'la question cite les PR ouvertes qui la visent, jamais repointées'; do
    assert_contains "$t" "$p"
  done
  # Le rapport d'une pile vit dans merge-pile.md.
  t="$(cat "$PR_SKILL_DIR/merge-pile.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  for p in 'Chaque PR du dessus listée en tête de `merge.md`, repointée ou signalée au nettoyage (PR intégrée comprise) a sa ligne' \
    'base avant et après, repointée par GitHub, par le skill, ou signalée' \
    'proposer `/pr <n°> rebase`, sans le lancer' \
    'se relit par `gh pr view <n°> --json state,baseRefName` pour chaque PR de la ligne ; une PR fermée y est dite fermée'; do
    assert_contains "$t" "$p"
  done
}

# La branche d'une PR fermée sans merge, contenu absent de main, ne fait repointer aucune PR (spec R2, critère 6).
test_merge_closed_unmerged_never_repointed() {
  local t
  t="$(cat "$PR_SKILL_DIR/merge.md")"
  # Une seule copie de la règle (intro de « Nettoyage des branches »), plus de puce qui la répète.
  assert_contains "$t" "n'est repointée, même après accord de suppression : la question cite les PR ouvertes qui la visent, jamais repointées"
  assert_not_contains "$t" "PR fermée sans merge, contenu absent de main : aucune PR du dessus repointée"
  assert_not_contains "$t" "Branche d'une PR fermée sans merge : aucune PR du dessus repointée"
  assert_contains "$t" "Elle dit aussi qu'une fois la suppression acceptée, GitHub les ferme ; le rapport les cite fermées."
}

# Session lancée dans le worktree : ExitWorktree n'en sort pas, worktree et branche locale gardés.
test_merge_cleanup_keeps_launch_worktree() {
  local t
  t="$(cat "$PR_SKILL_DIR/merge.md")"
  assert_contains "$t" "S'il répond « No-op », la session a été lancée"
  assert_contains "$t" 'ne pas le retirer ni supprimer la branche locale'
  assert_contains "$t" 'git worktree remove <chemin> && git branch -D <branche>'
}

# PR laissée sur une base déjà mergée : repointée avant son merge (spec R1, critère 9).
test_merge_repoints_merged_base_before_merge() {
  local t p
  t="$(cat "$PR_SKILL_DIR/merge-pile.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  for p in 'Base ≠ main dont la PR est déjà mergée (`gh pr list --head <base> --state merged --json baseRefName,mergedAt`,' \
    "la plus récente) et qu'aucune PR ouverte n'a pour tête (\`gh pr list --head <base> --state open\` vide) :" \
    "repointer d'abord sur la base de cette PR (\`gh pr edit <n°> --base <sa base>\`), avant le squash (étape 3)," \
    "repointage refusé → s'arrêter et le dire." \
    'Base protégée (`gh api repos/<owner/repo>/branches/<base> --jq .protected` vrai, branche longue comme `develop`) :' \
    "demander avant de repointer, refus → s'arrêter."; do
    assert_contains "$t" "$p"
  done
  assert_not_contains "$t" 'Base dont la PR est déjà mergée'
  # Le squash (merge.md) repointe d'abord la PR posée sur une base déjà mergée.
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$(cat "$PR_SKILL_DIR/merge.md")" \
    'PR posée sur une base déjà mergée (section « PR empilées » de `merge-pile.md`) : la repointer'
}

# Base de repointage dans le lot supprimé : première base de la chaîne gardée (spec R2, critère 10).
test_merge_repoint_base_outside_deleted_batch() {
  local t
  t="$(cat "$PR_SKILL_DIR/merge.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$t" 'Base elle-même dans le lot supprimé : remonter sa chaîne `baseRefName` jusqu'"'"'à une branche gardée, main au bout.'
}

# Le push automatique suit les correctifs de review : sans ces phrases, il partirait sur un code non revérifié.
# shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
test_review_fixes_are_reverified() {
  local reviews; reviews="$(flat "$FEATURE_DIR/reviews.md")"
  assert_contains "$reviews" 'Une fois tous les correctifs faits, relancer aussi la vérification (étape 5)'
  assert_contains "$reviews" 'au-delà de la réponse, la rouvrir (`--gate`)'
  assert_contains "$(flat "$REPO_SRC/global/skills/bugfix/SKILL.md")" \
    'une fois tous les correctifs faits, relancer la vérification (étape 6)'
}

# Le contrôleur et l'agent lisent chacun leur fichier : la consigne du dossier neuf vit dans les quatre.
test_reviewers_replay_in_a_fresh_dir() {
  local f
  for f in skills/feature/reviews.md agents/sdd-final-reviewer.md agents/frontend-reviewer.md agents/pr-reviewer.md; do
    # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
    assert_contains "$(flat "$REPO_SRC/global/$f")" 'dans un dossier neuf'
    # shellcheck disable=SC2016
    assert_contains "$(flat "$REPO_SRC/global/$f")" '(`mktemp -d`)'
  done
  assert_contains "$(flat "$REPO_SRC/global/agents/pr-reviewer.md")" 'La mutation vise le chemin absolu de cette copie'
}

# Deux contrôles dans le même arbre corrompent les sorties de build.
test_task_controls_run_one_at_a_time() {
  assert_contains "$(flat "$REPO_SRC/global/skills/feature/execution.md")" 'un seul agent à la fois'
}

# Le glossaire garde toutes les stories (feature/plan.md) : les deux agents qui le relisent contre le code le savent.
test_glossary_ahead_of_code_is_not_a_gap() {
  local f
  for f in sdd-final-reviewer convergence-checker; do
    assert_contains "$(flat "$REPO_SRC/global/agents/$f.md")" "dit d'une story d'une PR suivante n'est pas un"
  done
}

# La spec affirme une couverture avant que le plan ne la contrôle : la preuve se fait dès la conception.
test_spec_proves_existing_coverage() {
  assert_contains "$(flat "$FEATURE_DIR/conception.md")" \
    "n'écrit « déjà couvert » qu'après mutation du code visé, un test rougissant à chaque fois (corps envoyé : champ par champ)"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$(flat "$FEATURE_DIR/conception.md")" \
    'La mutation se défait par l'"'"'édition inverse, comme à l'"'"'étape 4 d'"'"'`execution.md`.'
}

# Un défaut de mise en page peut n'apparaître que sur le plus petit volume.
test_recette_plays_the_smallest_volume() {
  assert_contains "$(flat "$REPO_SRC/global/skills/pr/recette.md")" \
    "dépend d'un volume (lignes, pages, taille d'un tableau) : jouer aussi le plus petit cas, pas seulement le plus gros"
}

# Un constat qui contredit la spec se trie, il ne reste pas une simple note de recette.
test_recette_observation_against_spec_is_a_gap() {
  assert_contains "$(flat "$FEATURE_DIR/execution.md")" \
    "Une observation notée en passant qui contredit un critère de la spec est un écart : elle se trie tout de suite (texte ou code)"
  assert_contains "$(flat "$REPO_SRC/global/skills/pr/recette.md")" \
    "Observation faite en passant qui contredit la spec : un écart, trié de même."
}

# Une largeur forcée fige la page dans la fenêtre de l'utilisateur ; l'émulation se retire dans l'appel qui l'a posée.
test_recette_emulates_mobile_width() {
  local runner
  runner="$(flat "$REPO_SRC/global/agents/recette-runner.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$runner" 'jamais `browser_resize` ni `setViewportSize`'
  assert_contains "$runner" "Emulation.setDeviceMetricsOverride"
  assert_contains "$runner" "Emulation.setTouchEmulationEnabled', { enabled: true }); // puis charger la page"
  # shellcheck disable=SC2016
  assert_contains "$runner" 'Captures et snapshots se prennent dans cet appel, avant `detach`, même quand une étape échoue'
  assert_contains "$runner" "différente de 390, la capture ne compte pas"
  assert_contains "$runner" "} finally { await cdp.detach();"
  # shellcheck disable=SC2016
  assert_contains "$(flat "$REPO_SRC/global/skills/pr/recette.md")" \
    'recette jouée sans l'"'"'agent comprise : « Largeur mobile » de `~/.claude/agents/recette-runner.md`'
}

# Le navigateur d'une autre session ne se ferme pas : la recette se joue à côté.
test_recette_leaves_a_busy_browser_alone() {
  local runner
  runner="$(flat "$REPO_SRC/global/agents/recette-runner.md")"
  assert_contains "$runner" "(« Browser is already in use ») : une autre session le tient, ne pas le fermer"
  assert_contains "$runner" "compte non donné → « non joué, compte absent », jamais « non conforme »"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$(flat "$REPO_SRC/global/skills/pr/recette.md")" \
    'recette jouée sans l'"'"'agent comprise : « Navigateur occupé » de `~/.claude/agents/recette-runner.md`'
}

# Un retrait ne laisse aucun code à enlever : plan, convergence et review finale exigent un test qui voie son retour.
test_visible_removal_needs_a_test() {
  local convergence final plan execution f
  convergence="$(flat "$REPO_SRC/global/agents/convergence-checker.md")"
  final="$(flat "$REPO_SRC/global/agents/sdd-final-reviewer.md")"
  plan="$(flat "$FEATURE_DIR/plan.md")"
  execution="$(flat "$FEATURE_DIR/execution.md")"
  assert_contains "$plan" "a un test qui échoue tant que l'élément est là"
  assert_contains "$convergence" "remettre l'élément retiré, gabarit compris"
  assert_contains "$final" "un test devient rouge quand on remet l'élément"
  # Un rouge sans rapport (compilation, dépendance absente) ne prouve pas que l'élément est gardé.
  assert_contains "$convergence" "aucun test rouge sur une assertion qui vise cet élément (un échec de compilation ou d'environnement ne compte pas) → partiel"
  assert_contains "$final" "sur une assertion qui vise cet élément (un échec de compilation ou d'environnement ne compte pas)"
  assert_contains "$final" "Aucun test rouge : omission"
  for f in "$plan" "$convergence" "$final"; do
    assert_contains "$f" "etrait sans effet visible (par exemple code mort)"
  done
  # Retrait déjà fait : le test ajouté après coup est vert dès l'écriture, son rouge vient d'une mutation.
  assert_contains "$plan" "par mutation (remettre <élément>, gabarit compris)"
  assert_contains "$convergence" "par mutation (remettre <élément>, gabarit compris)"
  assert_contains "$execution" "déjà fait, la mutation remet l'élément"
  for f in sdd-implementer sdd-task-reviewer; do
    assert_contains "$(flat "$REPO_SRC/global/agents/$f.md")" "ou le test d'un retrait déjà fait"
  done
  # La mutation d'un retrait peut toucher plusieurs fichiers ; un rouge de compilation ne prouve rien.
  assert_contains "$(flat "$REPO_SRC/global/agents/sdd-implementer.md")" "la mutation remet l'élément, gabarit compris, en autant d'éditions qu'il faut"
  assert_contains "$(flat "$REPO_SRC/global/agents/sdd-implementer.md")" "un échec de compilation ou d'environnement ne compte pas"
  assert_contains "$(flat "$REPO_SRC/global/agents/sdd-task-reviewer.md")" "retrait déjà fait : sur une assertion, pas sur un échec de compilation"
  # Sans marqueur, le contrôle de la tâche refuse un retrait sans test.
  for f in "$plan" "$execution" "$convergence" "$(flat "$REPO_SRC/global/agents/sdd-implementer.md")" \
    "$(flat "$REPO_SRC/global/agents/sdd-task-reviewer.md")"; do
    assert_contains "$f" "rouge attendu : aucun (retrait sans effet visible)"
  done
  assert_contains "$(flat "$REPO_SRC/global/agents/sdd-task-reviewer.md")" "tâche de doc, retrait sans effet visible) : preuve manquante"
  # Le marqueur dispense toute la tâche : une garde ajoutée à côté du retrait passerait sans test.
  assert_contains "$plan" "la tâche qui ne fait que ce retrait l'écrit"
}

test_impeccable_audit_has_verdict_line() {
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$(flat "$FEATURE_DIR/reviews.md")" \
    'Son brief exige une dernière ligne `Verdict : <n> points`'
}

test_recette_rules_in_feature_and_bugfix() {
  local f
  for f in feature/execution.md bugfix/SKILL.md; do
    assert_contains "$(flat "$REPO_SRC/global/skills/$f")" \
      "un skill modifié passe aussi une recette à blanc : un agent neuf dit ce qu'il ferait"
    # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
    assert_contains "$(flat "$REPO_SRC/global/skills/$f")" \
      'Un agent modifié se recette dans une session neuve (`claude -p`)'
  done
}

test_lessons_extractor_judges_relevance() {
  local agent
  agent="$(cat "$REPO_SRC/global/agents/lessons-extractor.md")"
  assert_contains "$agent" "Pertinence, avant tout diff : lire chaque cible à l'étape où l'action a lieu"
  assert_contains "$agent" "| # | Leçon (une ligne) | Étiquette | Pertinence | Proposition |"
  assert_contains "$(cat "$REPO_SRC/global/skills/pr/merge.md")" "avec la pertinence de chaque"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$(cat "$REPO_SRC/global/skills/bugfix/SKILL.md")" \
    'Toujours aussi `pr-risk`, invoqué par la session (depuis un agent, son fork ne publie rien)'
}

test_lecons_pr423_bugfix_et_signature() {
  local bugfix
  bugfix="$(cat "$REPO_SRC/global/skills/bugfix/SKILL.md")"
  assert_contains "$bugfix" 'Plusieurs bugs dans la demande → « Plusieurs bugs en parallèle » avant tout'
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$bugfix" 'un agent `bug-worker` par cause, jamais par lot (deux symptômes d'"'"'une même cause connue : un seul agent).'
  assert_contains "$bugfix" "et décider pour chaque appelant s'il garde l'ancien comportement"
  assert_contains "$bugfix" 'change aussi les appelants hors du constat, ce que la description de la PR dit'
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$(cat "$REPO_SRC/global/skills/pr/comments.md")" \
    'ne se réécrit pas (`push` simple) : le noter dans `final-review.md`, c'"'"'est `squash` qui en réécrit le message.'
  assert_contains "$(cat "$REPO_SRC/global/skills/pr/comments.md")" \
    'dans un appel Bash à part de la publication'
  assert_contains "$(cat "$REPO_SRC/global/skills/pr/comments.md")" \
    '(la garde lit le fichier avant que la commande tourne)'
  assert_contains "$(cat "$REPO_SRC/global/skills/pr/review.md")" \
    'mv <fichier>.tmp <fichier>` : on publie le fichier rendu par l'"'"'agent, jamais une copie.'
  assert_contains "$(cat "$REPO_SRC/global/skills/pr/review.md")" \
    "écrit dans le JSON avant le passage par l'agent, qui le garde tel quel"
  assert_contains "$(cat "$REPO_SRC/global/skills/pr/review.md")" '<fichier> > <fichier>.tmp &&'
  assert_not_contains "$(cat "$REPO_SRC/global/skills/pr/review.md")" 'après le passage par l'"'"'agent et les blocs'
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$bugfix" 'Un agent `bug-worker` par cause (`~/.claude/agents`'
  assert_contains "$(cat "$REPO_SRC/global/grille-qualite.md")" \
    'revenir (identifiant, plage, position), vérifie chaque usage de cette clé, gabarit compris'
  assert_contains "$(cat "$REPO_SRC/docs/domaine.md")" 'état gardé sur une clé, commentaires après un changement, règles du texte'
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$(cat "$REPO_SRC/global/skills/pr/squash.md")" 'Un message que `final-review.md` note périmé'
  assert_contains "$(cat "$REPO_SRC/global/skills/pr/squash.md")" "après le rebase, pas celui d'avant)"
  assert_contains "$(cat "$REPO_SRC/global/skills/pr/rebase.md")" \
    "ou commit ajouté à l'étape 4 : leur message est un texte publié, pousser sans"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$(cat "$REPO_SRC/global/skills/pr/review.md")" 'signé comme la review `COMMENT`, dans un appel Bash à part'
  assert_contains "$(cat "$REPO_SRC/global/skills/pr/review.md")" 'elle, dans un appel Bash à part de la publication'
}

# Un main local en retard ferait relire les commits d'autres PR.
test_review_range_reads_remote_base() {
  local hits
  hits="$(cd "$REPO_SRC" && grep -rnE '(^|[^/[:alnum:]_-])(main|<base>)\.\.\.?HEAD' global || true)"
  assert_eq "$hits" "" "plage de review sur le main local"
}

# Formulations tenues pour sûres au merge : CI attendue hors du délai Bash, build sans tube, marqueur du merge.
test_merge_waits_ci_in_background_and_names_marker() {
  local f
  for f in pr/merge.md pr/merge-deploiement.md release/SKILL.md; do
    assert_contains "$(cat "$REPO_SRC/global/skills/$f")" 'run_in_background' "$f"
  done
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  {
    assert_contains "$(cat "$PR_SKILL_DIR/merge.md")" 'relancer avec le marqueur `# humanizer: déjà relu`'
    assert_contains "$(cat "$PR_SKILL_DIR/merge.md")" 'code 0 → merger, sinon rapporter sans merger'
    assert_contains "$(cat "$PR_SKILL_DIR/merge.md")" '`pull_request_target` ou un `push` sur la branche de la PR'
    assert_contains "$(cat "$PR_SKILL_DIR/merge.md")" 'un déploiement sur push main seul n'"'"'en est pas'
    assert_contains "$(cat "$PR_SKILL_DIR/merge.md")" 'Toujours aucun check, ou un autre `headRefOid`, après ~2 min'
    assert_contains "$(cat "$PR_SKILL_DIR/merge.md")" '`gh pr merge <n°> --rebase --match-head-commit <SHA>`'
    assert_contains "$(cat "$PR_SKILL_DIR/merge.md")" 'attendre la CI du nouveau SHA avant de relancer'
    assert_contains "$(cat "$PR_SKILL_DIR/merge-deploiement.md")" 'toujours rien après ~2 min → le rapporter'
    assert_contains "$(cat "$PR_SKILL_DIR/squash.md")" '`git rebase --abort`, corriger le découpage'
    assert_contains "$(cat "$PR_SKILL_DIR/push.md")" 'ou `master` sur un dépôt pas encore migré'
    assert_contains "$(cat "$PR_SKILL_DIR/merge-deploiement.md")" '`gh run watch <id> --exit-status`'
    assert_contains "$(cat "$PR_SKILL_DIR/merge-pile.md")" 'dont la règle du refus par la garde humanizer vaut aussi ici'
    assert_contains "$(cat "$PR_SKILL_DIR/squash.md")" 'sans tube dans `<build>`'
  }
}

test_feature_cycle_matches_files() {
  local listed files
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  listed="$(grep -E '^\| [0-9]+b? \||^`/feature report` →' "$FEATURE_DIR/SKILL.md" | sed 's/.*| \([^|]*\) |$/\1/' |
    grep -oE '`[a-z]+\.md`' | tr -d '`' | sort -u)"
  files="$(find "$FEATURE_DIR" -maxdepth 1 -name '*.md' ! -name SKILL.md -printf '%f\n' | sort)"
  assert_eq "$listed" "$files" "colonne « Lire » et fichiers du dossier"
}

test_feature_skill_stays_short() {
  local f
  (( $(wc -c <"$FEATURE_DIR/SKILL.md") <= 14000 )) || fail "feature/SKILL.md dépasse 14 000 octets"
  for f in "$FEATURE_DIR"/*.md; do
    (( $(wc -l <"$f") <= 200 )) || fail "$f dépasse 200 lignes"
  done
}

# shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
test_feature_step_files_read_with_read() {
  local t; t="$(flat "$FEATURE_DIR/SKILL.md")"
  assert_contains "$t" 'se lit en entier, par `Read`, jamais par `cat`, avant sa première action'
  assert_contains "$t" 'relire celui de l'"'"'étape en cours, jamais agir de mémoire'
  assert_contains "$t" 'Fichier introuvable → le dire et s'"'"'arrêter.'
}

# shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
test_feature_internal_references_name_their_file() {
  assert_contains "$(flat "$FEATURE_DIR/execution.md")" 'Avant d'"'"'écrire ces tâches, relire `plan.md`.'
  assert_contains "$(flat "$FEATURE_DIR/execution.md")" 'Avant d'"'"'amender, relire `conception.md` (spec) ou `plan.md` (plan).'
  assert_contains "$(flat "$FEATURE_DIR/reviews.md")" 'avant d'"'"'amender, relire `conception.md` (spec) ou `plan.md` (plan).'
  assert_contains "$(flat "$FEATURE_DIR/report.md")" 'du dossier de suivi (`~/.claude/skills/pr/SKILL.md`, « Dossier de suivi »)'
  assert_contains "$(flat "$FEATURE_DIR/reviews.md")" '**trier les points** (`tri.md`)'
  assert_contains "$(flat "$FEATURE_DIR/reviews.md")" 'est coupé (`~/.claude/skills/feature/SKILL.md`, « Contrôle sans verdict »)'
  # Session relancée par « corrige … » : elle ne lit pas execution.md, où vit la règle de la recette relancée.
  assert_contains "$(flat "$FEATURE_DIR/reviews.md")" 'Skill ou agent modifié : après les correctifs, relancer la recette sur le texte final, avant `/pr push` (`execution.md`, étape 6).'
  assert_contains "$(flat "$FEATURE_DIR/reviews.md")" 'y compris après un `/clear` : relire `final-review.md`)'
  assert_contains "$(flat "$FEATURE_DIR/reviews.md")" 'Avant de corriger, relire `execution.md` (« Règles de l'"'"'exécution »).'
  assert_contains "$(flat "$FEATURE_DIR/execution.md")" 'Écart trouvé par la recette : lire `tri.md` avant de le classer.'
  assert_contains "$(flat "$FEATURE_DIR/plan.md")" 'relire `conception.md`, « Validation fonctionnelle », avant de la lancer'
  assert_contains "$(flat "$FEATURE_DIR/SKILL.md")" '(liste du § « Dosage des reviews » de `reviews.md`)'
}

# Une section partie de feature/SKILL.md se cite par le chemin de son fichier, sinon le lecteur ne la trouve pas.
# shortcut: un renvoi coupé par un retour à la ligne échappe au test, à revoir si un cas réel le demande.
test_feature_no_stale_reference() {
  local hits
  # shellcheck disable=SC2016 # motif de grep, accents graves littéraux
  hits="$(git -C "$REPO_SRC" grep -nE \
    '`feature`?[^|`]{0,12}« ?(Exécution|Tri des retours|Dosage des reviews)|(Tri des retours|Dosage des reviews) ?»[^|]{0,8}`(~/\.claude/skills/)?feature(/SKILL\.md)?`|feature \(« Exécution' \
    -- global tests docs/domaine.md ':!tests/test_skills.sh' || true)"
  assert_eq "$hits" "" "renvoi vers une section partie de feature/SKILL.md"
}

test_pr_comments_queries_read_nodes() {
  local bad flat
  # Une connexion GraphQL n'expose ses champs que sous nodes : sans lui, l'API refuse toute la requête.
  flat="$(tr '\n' ' ' < "$PR_SKILL_DIR/comments.md")"
  bad="$(grep -oE 'comments *(\([^)]*\))? *\{ *[A-Za-z_]*' <<< "$flat" | grep -vE '\{ *(nodes|totalCount)$' || true)"
  assert_eq "$bad" "" "connexions comments sans nodes"
}
