# shellcheck shell=bash
# shellcheck disable=SC2154
# Règles du CLAUDE.md vérifiées sur la branche courante plutôt qu'écrites en prose.

# Lignes Markdown ajoutées depuis <base> de plus de 120 colonnes, hors tableaux, blocs de code et description de
# frontmatter. Le diff à contexte complet montre tout le fichier, pour suivre les clôtures ``` et ~~~ : un bloc ne
# se ferme que par le même caractère, au moins aussi long, sans texte après (CommonMark).
md_long_lines() {  # <dépôt> <base>
  git -C "$1" diff -U1000000 "$2" -- CLAUDE.md '.claude/rules/*.md' 'global/*.md' 'mods/*.md' docs/domaine.md docs/reste-a-faire.md \
    | LC_ALL=C.UTF-8 awk -v version_amont_reference="$1/amont/harnais/pr-risk/SKILL.md" '
        BEGIN {while ((getline l < version_amont_reference) > 0) amont[l] = 1}
        /^\+\+\+ /{f=substr($0,7); sub(/\t$/, "", f); bloc=""; next}
        /^[ +][[:space:]]*(```|~~~)/{match($0,/```+|~~~+/); m=substr($0,RSTART,RLENGTH)
          if (bloc == "") bloc = m
          else if (index(m, bloc) == 1 && substr($0, RSTART + RLENGTH) ~ /^[[:space:]]*$/) bloc = ""
          next}
        /^\+/ && bloc=="" && length>121 && !/^\+[[:space:]]*\|/ && !/^\+description:/ \
          && !(f == "global/skills/pr-risk/SKILL.md" && substr($0, 2) in amont) {print f": " length-1 " colonnes"}'
}

# Plugins de mods/ modifiés depuis <base> sans montée de version dans leur plugin.json.
plugins_without_bump() {  # <dépôt> <base>
  local p json
  for p in $(git -C "$1" diff --name-only "$2" -- mods | cut -d/ -f2 | sort -u); do
    json="mods/$p/.claude-plugin/plugin.json"
    [[ -f "$1/$json" ]] || continue
    [[ "$(git -C "$1" show "$2:$json" 2>/dev/null | jq -r .version)" != "$(jq -r .version "$1/$json")" ]] || echo "$p"
  done
}

# Fichiers de consignes au-delà de leur budget de lignes. Le budget ne se relève pas pour faire passer une règle :
# une règle ajoutée en retire ou en déplace une autre. Il se baisse à la main quand le fichier rétrécit.
# Exception : global/CLAUDE.md compte les 4 lignes de la section « # graphify » que `graphify install` écrit et
# réécrit ; le budget redescend de 4 si graphify est désinstallé.
line_budget_overruns() {  # <dépôt>
  local f budget lines
  while read -r f budget; do
    [[ -f "$1/$f" ]] || { echo "$f : absent"; continue; }
    lines="$(wc -l <"$1/$f")"
    (( lines <= budget )) || echo "$f : $lines lignes, budget $budget"
  done <<<"CLAUDE.md 31
.claude/rules/hooks.md 21
.claude/rules/skills.md 26
global/CLAUDE.md 30"
}

rules_repo() {
  RULES_REPO="$SANDBOX/rules"
  mkdir -p "$RULES_REPO/global/skills/x" "$RULES_REPO/mods/p/.claude-plugin" "$RULES_REPO/mods/p/scripts"
  printf 'a\n' >"$RULES_REPO/global/skills/x/SKILL.md"
  printf '{"version":"1.0.0"}\n' >"$RULES_REPO/mods/p/.claude-plugin/plugin.json"
  printf 'a\n' >"$RULES_REPO/mods/p/scripts/s.sh"
  printf 'a\n' >"$RULES_REPO/mods/p/README.md"
  git init -q -b main "$RULES_REPO"
  git -C "$RULES_REPO" add -A
  git -C "$RULES_REPO" -c user.name=t -c user.email=t@t commit -q -m init
}

test_md_long_lines_flags_prose_only() {
  rules_repo
  local long
  long="$(printf 'é%.0s' {1..121})"
  printf '%s\n| %s |\ndescription: %s\n%s\n' "$(printf 'é%.0s' {1..120})" "$long" "$long" "$long" \
    >>"$RULES_REPO/global/skills/x/SKILL.md"
  printf '%s\n' "$long" >>"$RULES_REPO/mods/p/README.md"
  assert_eq "$(md_long_lines "$RULES_REPO" HEAD)" \
    "$(printf 'global/skills/x/SKILL.md: 121 colonnes\nmods/p/README.md: 121 colonnes')" "lignes signalées"
}

test_md_long_lines_skips_code_blocks() {
  rules_repo
  local long f="$RULES_REPO/global/skills/x/SKILL.md"
  long="$(printf 'é%.0s' {1..121})"
  printf '```bash\nx\n' >>"$f"
  git -C "$RULES_REPO" -c user.name=t -c user.email=t@t commit -qam bloc
  # Bloc ouvert hors du diff, puis bloc ~~~ ajouté, puis prose.
  printf '%s\n```\n~~~\n%s\n~~~\n%s\n' "$long" "$long" "$long" >>"$f"
  assert_eq "$(md_long_lines "$RULES_REPO" HEAD)" "global/skills/x/SKILL.md: 121 colonnes" "seule la prose est signalée"
  # Bloc ```` qui contient ``` et ```bash : seule une clôture du même marqueur, sans texte, le ferme.
  git -C "$RULES_REPO" -c user.name=t -c user.email=t@t commit -qam prose
  # shellcheck disable=SC2016
  printf '````md\n```\n%s\n```bash\n%s\n````\n%s\n' "$long" "$long" "$long" >>"$f"
  assert_eq "$(md_long_lines "$RULES_REPO" HEAD)" "global/skills/x/SKILL.md: 121 colonnes" 'bloc à 4 accents qui en contient 3'
}

test_md_long_lines_keeps_path_with_space() {
  rules_repo
  printf '%s\n' "$(printf 'é%.0s' {1..121})" >"$RULES_REPO/global/sp ace.md"
  git -C "$RULES_REPO" add -A
  assert_eq "$(md_long_lines "$RULES_REPO" HEAD)" "global/sp ace.md: 121 colonnes" "chemin avec espace"
}

test_md_long_lines_exempte_lignes_amont_pr_risk() {
  rules_repo
  local amont nous
  amont="amont $(printf 'é%.0s' {1..121})"
  nous="nous $(printf 'é%.0s' {1..121})"
  mkdir -p "$RULES_REPO/amont/harnais/pr-risk" "$RULES_REPO/global/skills/pr-risk"
  printf '%s\n' "$amont" >"$RULES_REPO/amont/harnais/pr-risk/SKILL.md"
  printf '%s\n%s\n' "$amont" "$nous" >"$RULES_REPO/global/skills/pr-risk/SKILL.md"
  printf '%s\n' "$amont" >>"$RULES_REPO/global/skills/x/SKILL.md"
  git -C "$RULES_REPO" add -A
  assert_eq "$(md_long_lines "$RULES_REPO" HEAD)" \
    "$(printf 'global/skills/pr-risk/SKILL.md: 126 colonnes\nglobal/skills/x/SKILL.md: 127 colonnes')" \
    "ligne amont exemptée dans pr-risk seulement"
}

test_plugins_without_bump() {
  rules_repo
  printf 'b\n' >>"$RULES_REPO/mods/p/scripts/s.sh"
  assert_eq "$(plugins_without_bump "$RULES_REPO" HEAD)" p "plugin modifié sans version"
  printf '{"version":"1.0.1"}\n' >"$RULES_REPO/mods/p/.claude-plugin/plugin.json"
  assert_eq "$(plugins_without_bump "$RULES_REPO" HEAD)" "" "version montée"
}

# Branche courante contre origin/main : rien à vérifier sur main ou sans origin/main.
test_branch_respects_rules() {
  local base
  base="$(git -C "$REPO_SRC" merge-base HEAD origin/main 2>/dev/null)" || return 0
  assert_eq "$(md_long_lines "$REPO_SRC" "$base")" "" "lignes Markdown de plus de 120 colonnes (ligne déjà longue : ne pas la réécrire, écrire dessous ; tableaux, blocs de code, description: et lignes amont de pr-risk exemptés)"
  assert_eq "$(plugins_without_bump "$REPO_SRC" "$base")" "" "plugin modifié sans montée de version (sinon claude plugin update garde l'ancien code)"
}

test_line_budget_overruns_names_each_file() {
  local repo="$SANDBOX/budget"
  mkdir -p "$repo/global" "$repo/.claude/rules"
  seq 21 >"$repo/.claude/rules/hooks.md"
  seq 26 >"$repo/.claude/rules/skills.md"
  seq 31 >"$repo/CLAUDE.md"
  seq 30 >"$repo/global/CLAUDE.md"
  assert_eq "$(line_budget_overruns "$repo")" "" "fichiers au budget"
  seq 32 >"$repo/CLAUDE.md"
  assert_eq "$(line_budget_overruns "$repo")" "CLAUDE.md : 32 lignes, budget 31" "CLAUDE.md au-delà"
  seq 31 >"$repo/global/CLAUDE.md"
  assert_eq "$(line_budget_overruns "$repo")" \
    "$(printf 'CLAUDE.md : 32 lignes, budget 31\nglobal/CLAUDE.md : 31 lignes, budget 30')" "les deux au-delà"
  seq 31 >"$repo/CLAUDE.md"
  assert_eq "$(line_budget_overruns "$repo")" "global/CLAUDE.md : 31 lignes, budget 30" "global/CLAUDE.md au-delà"
  seq 30 >"$repo/global/CLAUDE.md"
  seq 27 >"$repo/.claude/rules/skills.md"
  assert_eq "$(line_budget_overruns "$repo")" ".claude/rules/skills.md : 27 lignes, budget 26" "règle ciblée au-delà"
  rm "$repo/CLAUDE.md"
  assert_contains "$(line_budget_overruns "$repo")" "CLAUDE.md : absent" "fichier absent"
}

test_instruction_files_within_line_budget() {
  assert_eq "$(line_budget_overruns "$REPO_SRC")" "" "budget de lignes des fichiers de consignes"
}

# Un motif de `paths:` qui ne vise plus aucun fichier (renommage) : la règle ne se chargerait plus, sans erreur.
test_rule_paths_match_tracked_files() {
  local f p n=0
  for f in "$REPO_SRC"/.claude/rules/*.md; do
    while IFS= read -r p; do
      n=$((n + 1))
      [[ -n "$(git -C "$REPO_SRC" ls-files --cached --others --exclude-standard -- ":(glob)$p")" ]] ||
        fail "$(basename "$f") : aucun fichier pour « $p »"
    done < <(sed -n '/^paths:$/,/^---$/s/^  - "\(.*\)"$/\1/p' "$f")
  done
  ((n >= 9)) || fail "motifs lus : $n, attendu au moins 9"
}

# Un agent qui nomme la racine (<racine>) ou l'arbre (<arbre>) de la PR lance git et gh depuis ce dossier : sans
# `git -C <…>` ni `cd <…>`, la commande part du dossier de la session.
# shortcut: une commande coupée sur deux lignes échappe au test, à revoir si un cas réel le demande.
test_agents_with_root_run_git_from_it() {
  local f bad
  while IFS= read -r f; do
    bad="$(grep -nE 'git (grep|diff|log|show)|gh pr' "$REPO_SRC/$f" | grep -vE 'git -C <|cd <' || true)"
    assert_eq "$bad" "" "$f : commande git ou gh sans dossier"
  done < <(git -C "$REPO_SRC" grep -lE '<racine>|<arbre>' -- 'global/agents/*.md')
}

# Un contrôle finit sa réponse par une ligne `Verdict :` : sans elle, le contrôleur la tient pour coupée, la relance
# puis l'écrit « non lancé » (feature, « Contrôle sans verdict »).
# shortcut: vérifie la présence de « dernière ligne » et de `Verdict : `, pas leur lien, à revoir sur un cas réel.
test_controls_define_final_verdict_line() {
  local f
  for f in global/agents/sdd-final-reviewer.md global/agents/frontend-reviewer.md \
    global/agents/spec-yagni-checker.md global/agents/sdd-task-reviewer.md \
    global/agents/convergence-checker.md global/agents/derive-checker.md global/skills/ddd/SKILL.md; do
    { grep -qi 'dernière ligne' "$REPO_SRC/$f" && grep -q '`Verdict : ' "$REPO_SRC/$f"; } ||
      fail "$f : pas de ligne Verdict finale"
  done
}

# feature (« Contrôle sans verdict ») tient pour coupée une réponse de pr-risk sans `Not read:`, et de ponytail-review sans
# `Verdict:` ni `Looks good. Ship.` : un skill qui change sa formule de fin donnerait des « non lancé » à tort (#190).
# shortcut: ponytail se lit dans le cache du plugin installé, au lancement des tests (pre-push) et non à
# `claude plugin update` ; plugin absent du poste, seul pr-risk est vérifié. Vérif dans `update` si un cas le demande.
test_external_controls_keep_end_markers() {
  local dir dirs f json="$REAL_HOME/.claude/plugins/installed_plugins.json"
  grep -q '^Not read:' "$REPO_SRC/global/skills/pr-risk/SKILL.md" || fail "pr-risk : ligne Not read: absente"
  [[ -f "$json" ]] || return 0
  # Affectation, pas < <(…) : un JSON illisible doit faire échouer le test. Une entrée par portée (user, local…).
  dirs="$(jq -r '.plugins["ponytail@ponytail"][]?.installPath' "$json" | sort -u)"
  while IFS= read -r dir; do
    [[ -n "$dir" ]] || continue
    f="$dir/skills/ponytail-review/SKILL.md"
    { grep -qF 'Verdict:' "$f" && grep -qF 'Looks good. Ship.' "$f"; } ||
      fail "$f : Verdict: ou Looks good. Ship. absent, revoir feature (« Contrôle sans verdict ») et docs/domaine.md"
  done <<<"$dirs"
}

# Un githook qui lance les tests ou crée des dépôts hérite de GIT_DIR quand il part d'un worktree.
test_githooks_unset_git_env() {
  local f
  for f in "$REPO_SRC"/githooks/*; do
    grep -qE 'tests/run\.sh|git init' "$f" || continue
    awk '/^[[:space:]]*#/ {next} /unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_PREFIX GIT_COMMON_DIR/ {u=1}
      /tests\/run\.sh|git init/ && !u {exit 1}' "$f" \
      || fail "$(basename "$f") lance des tests avant unset GIT_DIR…"
  done
}

# Tout script shell suivi passe dans shellcheck (motif de tests/run.sh).
test_shell_scripts_in_shellcheck_scope() {
  local f
  while IFS= read -r f; do
    case "$f" in *.sh | bin/* | githooks/*) continue ;; esac
    if head -n1 "$REPO_SRC/$f" | grep -qE '^#!.*[/ ](ba)?sh([[:space:]]|$)'; then
      fail "$f : script shell hors du motif shellcheck de tests/run.sh"
    fi
  done < <(git -C "$REPO_SRC" ls-files)
}

# jq qui lit des lignes brutes (fromjson?) : une ligne non objet ne doit pas faire planter le select.
test_jq_fromjson_selects_objects() {
  local bad
  bad="$(git -C "$REPO_SRC" grep -n 'fromjson?' -- '*.sh' 'bin/*' 'githooks/*' ':!tests/test_rules.sh' \
    | grep -v 'type == "object"' || true)"
  assert_eq "$bad" "" "fromjson? sans select(type == \"object\" …)"
}

# Un test donne son entrée à un script en here-string (<<<"$json"), pas par un pipe : un hook qui sort sans la lire
# tue le producteur (SIGPIPE, 141 sous pipefail).
# shortcut: une fonction d'aide qui lance le script (sauf profile) échappe au test, à ajouter si un cas réel le demande.
# Lignes où un pipe alimente un script ; une ligne finie par « \ » ou « | » se joint à la suivante.
pipes_to_script() {
  awk '
    /\\$/ { if (!buf) start = FNR; buf = buf substr($0, 1, length($0) - 1) " "; next }
    /\|[[:space:]]*$/ { if (!buf) start = FNR; buf = buf $0 " "; next }
    { line = buf $0; n = buf ? start : FNR; buf = ""
      if (line ~ /(^|[[:space:]])\|[[:space:]]*([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*("\$BASH"|bash|sh|python3|profile)[[:space:]]/)
        print FILENAME ":" n }' "$@"
}

test_tests_feed_scripts_by_here_string() {
  local bad
  bad="$(cd "$REPO_SRC" && pipes_to_script tests/*.sh)"
  assert_eq "$bad" "" "pipe vers un script dans un test"
}

test_pipes_to_script_reports_each_form() {
  local p='|' f="$SANDBOX/t.sh"   # pipe en variable : ce fichier ne se signale pas lui-même
  printf '%s\n' "jq x $p bash h.sh" "jq x \\" "  $p PATH=y \"\$BASH\" h.sh" "jq x $p" "  python3 h.py" \
    "x $p$p bash h.sh" > "$f"
  assert_eq "$(pipes_to_script "$f")" "$(printf '%s\n' "$f:1" "$f:2" "$f:4")" "pipes vers un script"
}

# run.sh source tous les tests/test_*.sh dans un même shell : une variable de tête commune s'écrase d'un fichier
# à l'autre, et un `trap` remplace le nettoyage du bac à sable posé par setup_sandbox.
test_tests_share_no_top_level_var_nor_trap() {
  local dup trap_lines
  dup="$(cd "$REPO_SRC" && grep -HoE '^[A-Z_][A-Z0-9_]*=' tests/test_*.sh | sed 's/^[^:]*://' | sort | uniq -d)"
  assert_eq "$dup" "" "variable de tête définie dans plusieurs tests (préfixer par fichier)"
  trap_lines="$(cd "$REPO_SRC" && grep -nE '^[[:space:]]*trap[[:space:]]' tests/test_*.sh || true)"
  assert_eq "$trap_lines" "" "trap dans un test (remplace celui de setup_sandbox)"
}

# Gardes du rapport de dérive : ce que l'agent ne compte pas comme dérive (spec 2026-12-09-derive-doc-code, R2-R4).
test_derive_checker_states_its_rules() {
  local f="$REPO_SRC/global/agents/derive-checker.md" t
  [[ -f "$f" ]] || fail "derive-checker.md absent"
  t="$(cat "$f")"
  assert_contains "$t" 'model: haiku'
  assert_contains "$t" 'disallowedTools: Edit, Write, NotebookEdit'
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$t" 'git -C <racine> grep -n --untracked'
  assert_contains "$t" 'Une consigne de comportement'
  assert_contains "$t" "n'est jamais un nom introuvable"
  assert_contains "$t" "Un chemin hors du dépôt"
  assert_contains "$t" "Sans preuve, ce n'est pas une dérive"
  assert_contains "$t" 'même si son équivalent existe ailleurs'
  assert_contains "$t" 'Dans un glossaire, une cellule « Dans le code » vide'
  assert_contains "$t" 'dans tous les documents de la liste'
  # shellcheck disable=SC2016
  assert_contains "$t" 'Relis chaque `fichier:ligne` cité avant de le rendre'
  # shellcheck disable=SC2016
  assert_contains "$t" '`<catégorie> | <document>:<ligne> |'
  assert_contains "$t" "Un point d'entrée hors des dossiers cités n'est pas lu"
  local c
  for c in 'fonction absente' 'modèle incomplet' 'valeur codée en dur' "divergence d'architecture" \
    'nom introuvable' 'logique non documentée'; do
    assert_contains "${t,,}" "$c"
  done
  # shellcheck disable=SC2016
  assert_contains "$t" '`Verdict : aucune dérive`'
}

# Un motif `paths:` dit quand charger la règle, pas ce que fait le code (spec 2026-12-17-derive-regles-ciblees, R2).
test_derive_checker_ignores_rule_paths() {
  local t
  t="$(cat "$REPO_SRC/global/agents/derive-checker.md")"
  assert_contains "$t" '(CLAUDE.md, AGENTS.md, fichier de règles, glossaire)'
  assert_contains "$t" "un motif de \`paths:\` n'affirme rien : ni nom introuvable, ni dossier cité."
}

# Un point d'entrée documenté ailleurs n'est pas une dérive (même spec, R5 : 5 signalements sur 6 retirés ici).
# shellcheck disable=SC2016 # backticks Markdown littéraux
test_derive_checker_accepts_docs_elsewhere() {
  local t
  t="$(cat "$REPO_SRC/global/agents/derive-checker.md")"
  assert_contains "$t" 'nommé dans un `README.md` versionné'
  assert_contains "$t" 'skill dont le `SKILL.md` a une `description`'
  assert_contains "$t" "script que cite un fichier de son skill"
  assert_contains "$t" "Le README n'est pas contrôlé pour autant"
  assert_contains "$t" 'dans tous les documents de la liste, puis dans les'
}

# Les agents qui explorent le code localisent par graphify avant grep (sessions du 10 au 14/12 : 7 appels graphify pour
# ~6 200 grep et lectures). Le paragraphe est le même partout : une copie corrigée seule se verrait ici.
test_exploring_agents_locate_with_graphify() {
  local f ref="" refname="" block
  for f in pr-reviewer sdd-final-reviewer feedback-triager convergence-checker frontend-reviewer derive-checker \
    spec-yagni-checker todo-verifier bug-worker sdd-implementer rebase-resolver diff-explainer; do
    block="$(sed -n '/^Localiser (définition/,/^$/p' "$REPO_SRC/global/agents/$f.md")"
    [[ "$block" == *--git-common-dir* ]] || fail "$f : paragraphe graphify absent"
    [[ -n "$ref" ]] || { ref="$block"; refname="$f"; }
    assert_eq "$block" "$ref" "$f : paragraphe graphify différent de celui de $refname"
  done
}

# Dans un projet configuré pour impeccable, l'interface s'édite skill chargé (35 sessions sur 35 l'avaient sauté du 10
# au 14/12) et les audits lancent `context`, plus `detect` sur le web (1 audit sur 6 lançait `context`, aucun `detect`).
# shellcheck disable=SC2016 # backticks Markdown littéraux
test_impeccable_reaches_ui_edits_and_audits() {
  local f t
  for f in global/skills/feature/SKILL.md global/agents/sdd-implementer.md; do
    t="$(flat "$REPO_SRC/$f")"
    grep -q 'craft-floor.md` lu juste avant' <<<"$t" || fail "$f : craft-floor avant l'édition d'interface absent"
    grep -q '`impeccable context` une fois' <<<"$t" || fail "$f : impeccable context avant l'édition absent"
    grep -q 'PRODUCT.md`, `DESIGN.md` ou `.impeccable/`' <<<"$t" || fail "$f : condition projet impeccable absente"
  done
  for f in global/skills/bugfix/SKILL.md global/skills/pr/comments.md global/skills/pr/recette.md; do
    grep -q 'skill `impeccable`, comme dans `feature` (« Interface »)' "$REPO_SRC/$f" ||
      fail "$f : renvoi à « Interface » de feature absent"
    grep -q '`DESIGN.md` ou `.impeccable/` → skill `impeccable`' "$REPO_SRC/$f" ||
      fail "$f : condition projet impeccable absente du renvoi"
  done
  local pat
  for pat in '`*.html`' '`*.twig`' '`*.css`' '`*.scss`' 'gabarit de composant' 'composable Compose' '`res/layout/*.xml`'; do
    { grep -qF "$pat" <<<"$(flat "$FEATURE_DIR/reviews.md")" &&
      grep -qF "$pat" "$REPO_SRC/global/agents/sdd-implementer.md"; } ||
      fail "fichier de rendu $pat absent de la liste de feature ou de sdd-implementer"
  done
  for f in global/skills/feature/reviews.md global/skills/pr/review.md; do
    grep -q '`impeccable context` se lance' <<<"$(flat "$REPO_SRC/$f")" || fail "$f : impeccable context absent de l'audit"
    grep -q '`impeccable detect --json`' <<<"$(flat "$REPO_SRC/$f")" || fail "$f : impeccable detect absent de l'audit web"
  done
}

# Modèle et effort de chaque agent (spec 2026-12-22-modeles-agents) : un changement de modèle ou d'effort se voit ici.
test_agents_model_and_effort() {
  local line name model effort f
  local -a expected=(
    'bug-worker sonnet -' 'convergence-checker sonnet -' 'derive-checker haiku -' 'diff-explainer sonnet -'
    'feedback-triager sonnet -' 'frontend-reviewer sonnet high' 'humanizer-writer sonnet -'
    'lessons-extractor sonnet -' 'pr-reviewer opus -' 'rebase-resolver opus high' 'recette-runner haiku -'
    'sdd-final-reviewer opus high' 'sdd-implementer sonnet -' 'sdd-task-reviewer haiku low' 'spec-yagni-checker sonnet -'
    'todo-verifier haiku -'
  )
  assert_eq "$(find "$REPO_SRC/global/agents" -name '*.md' | wc -l)" "${#expected[@]}" "nombre d'agents"
  for line in "${expected[@]}"; do
    read -r name model effort <<<"$line"
    f="$REPO_SRC/global/agents/$name.md"
    [[ -f "$f" ]] || fail "$name.md absent"
    assert_eq "$(sed -n '2,/^---$/s/^model: //p' "$f")" "$model" "$name : modèle"
    assert_eq "$(sed -n '2,/^---$/s/^effort: //p' "$f")" "${effort/#-/}" "$name : effort"
    assert_contains "$(sed -n 's/^description: //p' "$f")" "model $model, passé explicitement" "$name : description"
  done
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$(cat "$REPO_SRC/global/skills/pr/recette.md")" \
    '`recette-runner` (modèle `haiku` passé explicitement)'
  # shellcheck disable=SC2016 # idem
  assert_contains "$(cat "$REPO_SRC/global/skills/pr/merge-deploiement.md")" \
    '`recette-runner`, modèle `haiku` passé explicitement'
  assert_contains "$(cat "$REPO_SRC/global/skills/pr/recette.md")" \
    '« non joué, rôle absent » ; créer un compte ou accorder un droit demande l'"'"'accord'
  assert_contains "$(cat "$REPO_SRC/global/agents/recette-runner.md")" 'scénario « non joué, rôle absent », jamais conforme'
  for f in global/agents/recette-runner.md global/skills/pr/recette.md; do
    assert_contains "$(flat "$REPO_SRC/$f")" "se joue par clics et saisies, jamais par un appel d'API"
    assert_contains "$(flat "$REPO_SRC/$f")" 'introuvable → « non conforme »'
    assert_contains "$(flat "$REPO_SRC/$f")" 'ni terminé ni verrouillé s'
    assert_contains "$(flat "$REPO_SRC/$f")" '« non joué, données absentes », jamais conforme'
  done
}

# Les reviews de fin de développement prennent leur effort dans le frontmatter et pr-reviewer n'en reçoit aucun ; seul
# l'audit impeccable, sans fichier d'agent, le reçoit à l'appel (spec 2026-12-22-modeles-agents, R1).
test_end_reviews_get_effort_only_from_frontmatter() {
  local hits
  # shellcheck disable=SC2016 # motif de grep, backticks littéraux
  hits="$(git -C "$REPO_SRC" grep -nE \
    '(sdd-final-reviewer|frontend-reviewer|rebase-resolver|pr-reviewer)[^|]*effort[ `:"]*(medium|high|xhigh|max)|effort[ `:"]*(medium|high|xhigh|max)[^|]*(sdd-final-reviewer|frontend-reviewer|rebase-resolver|pr-reviewer)' \
    -- global/skills || true)"
  assert_eq "$hits" "" "effort passé à l'appel d'une review de fin de développement"
  # Même garde sur les phrases coupées par la recoupe à 120 colonnes : une ligne par paragraphe ou par puce.
  # shellcheck disable=SC2016 # idem
  hits="$(awk 'FNR == 1 || /^$/ || /^- / || /^\|/ { print "" } { printf "%s ", $0 }' "$FEATURE_DIR"/*.md | grep -E \
    '(sdd-final-reviewer|frontend-reviewer|rebase-resolver|pr-reviewer)[^|.]*effort[ `:"]*(medium|high|xhigh|max)|effort[ `:"]*(medium|high|xhigh|max)[^|.]*(sdd-final-reviewer|frontend-reviewer|rebase-resolver|pr-reviewer)' \
    || true)"
  assert_eq "$hits" "" "effort passé à l'appel d'une review, phrase sur plusieurs lignes"
  # shellcheck disable=SC2016 # backticks littéraux du Markdown
  assert_contains "$(flat "$FEATURE_DIR/reviews.md")" \
    '`general-purpose` (**Sonnet**, effort `high`, passés explicitement)'
  assert_contains "$(flat "$FEATURE_DIR/SKILL.md")" \
    "l'effort, jamais : il vient du frontmatter de l'agent"
  assert_contains "$(cat "$REPO_SRC/global/skills/bugfix/SKILL.md")" \
    "l'effort jamais : il vient du frontmatter"
}

# Implémenteur Sonnet, Opus pour une tâche marquée « Opus » ou aux tours 4-5 du fix loop (spec 2026-12-22-modeles-agents, R5).
test_implementer_opus_for_delicate_tasks() {
  local t
  t="$(flat "$FEATURE_DIR/execution.md")"
  assert_contains "$t" 'Exception, **Opus** (modèle passé explicitement) : une tâche que le plan marque « Opus »'
  # shellcheck disable=SC2016 # accents graves du Markdown
  assert_contains "$t" 'l'"'"'implémenteur neuf des tours 4-5 du fix loop de `subagent-driven-development` (les tours 1-3 reprennent'
  # shellcheck disable=SC2016 # accents graves du Markdown
  assert_contains "$(flat "$FEATURE_DIR/plan.md")" 'ligne `**Modèle :** Opus — <raison>` sous son titre : `task-brief` la recopie dans le brief'
  assert_contains "$(sed -n 's/^description: //p' "$REPO_SRC/global/agents/sdd-implementer.md")" \
    'opus pour une tâche marquée « Opus » ou aux tours 4-5 du fix loop'
}

# Marqueur de la tâche de doc : écrit par le plan et la convergence, lu par l'implémenteur et le contrôle, qui sans lui
# refuse la tâche faute de preuve du rouge.
test_doc_task_marker_shared() {
  local f
  for f in global/skills/feature/plan.md global/skills/feature/execution.md global/agents/convergence-checker.md \
    global/agents/sdd-implementer.md global/agents/sdd-task-reviewer.md; do
    assert_contains "$(flat "$REPO_SRC/$f")" '« rouge attendu : aucun (doc) »'
  done
}
