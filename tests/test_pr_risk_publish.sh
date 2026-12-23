# shellcheck shell=bash
# Publication du commentaire de criticité de pr-risk : bloc du skill et global/skills/pr-risk/publish.sh.

# Bloc de publication de pr-risk/SKILL.md (le bloc bash qui appelle publish.sh), gabarits remplis.
pr_risk_publish_block() {
  awk '/^```bash$/ { b = ""; on = 1; next } on && /^```$/ { if (b ~ /publish\.sh/) print b; on = 0; next }
    on { b = b $0 "\n" }' "$REPO/global/skills/pr-risk/SKILL.md" |
    sed -e 's/<N>/3/g' -e 's#<owner>/<repo>#o/r#g' -e 's#<literal absolute path of the file>#/tmp/pr-risk-3.md#g'
}

# L'agent recopie le bloc en perdant le marqueur : le hook ne doit pas pour autant le refuser.
test_pr_risk_publish_block_passes_humanizer_without_marker() {
  transcript "$(t_prompt a)"
  local block
  block="$(pr_risk_publish_block)"
  assert_contains "$block" "publish.sh 3 o/r" "bloc de publication trouvé"
  assert_eq "$(decision "$block")" "silence" "bloc pr-risk sans marqueur"
}

# Faux gh : journalise ses arguments ; la recherche applique son filtre --jq aux commentaires $GH_COMMENTS (JSON).
pr_risk_env() {
  mkdir -p "$STUBS"
  cat > "$STUBS/gh" <<'STUB'
#!/usr/bin/env bash
printf 'gh %s\n' "$*" >> "$CALLS_LOG"
case "$*" in
  "api user --jq .login") echo moi ;;
  "api repos/o/r/issues/3/comments "*)
    [[ -z "${GH_SEARCH_FAIL:-}" ]] || exit 1
    while [[ $# -gt 0 && $1 != --jq ]]; do shift; done
    jq -r "$2" <<<"${GH_COMMENTS:-[]}" ;;
  *) echo "https://github.com/o/r/pull/3#c" ;;
esac
STUB
  chmod +x "$STUBS/gh"
  printf '#!/usr/bin/env bash\n' > "$SANDBOX/profile.sh"
  export PR_RISK_PROFILE="$SANDBOX/profile.sh"
  # Profil de la session qui lance les tests : la signature ne doit dépendre que du test.
  unset CLAUDE_PROFILE
  export HARNAIS_DIR="$SANDBOX/harnais"
  PATH="$STUBS:$PATH"
  printf '<!-- pr-risk -->\n<!-- pr-risk-head: abc -->\n<!-- pr-risk-humains: 0 -->\n## Criticité : Faible\n' > "$SANDBOX/c.md"
}

test_pr_risk_publish_creates_comment() {
  pr_risk_env
  bash "$REPO/global/skills/pr-risk/publish.sh" 3 o/r "$SANDBOX/c.md" >/dev/null
  assert_contains "$(cat "$CALLS_LOG")" "gh pr comment 3 -R o/r --body-file $SANDBOX/c.md" "création"
}

test_pr_risk_publish_edits_existing_comment() {
  pr_risk_env
  # Seul le 42 est à soi et commence par le marqueur ; le 9, aussi éligible, vient après.
  local comments='[{"id":7,"user":{"login":"autre"},"body":"<!-- pr-risk -->"},
    {"id":8,"user":{"login":"moi"},"body":"texte <!-- pr-risk -->"},
    {"id":42,"user":{"login":"moi"},"body":"<!-- pr-risk -->\nancien"},
    {"id":9,"user":{"login":"moi"},"body":"<!-- pr-risk -->"}]'
  GH_COMMENTS="$comments" bash "$REPO/global/skills/pr-risk/publish.sh" 3 o/r "$SANDBOX/c.md" >/dev/null
  local calls
  calls="$(cat "$CALLS_LOG")"
  assert_contains "$calls" "gh api -X PATCH repos/o/r/issues/comments/42 -F body=@$SANDBOX/c.md" "mise à jour du premier à soi"
  assert_not_contains "$calls" "pr comment" "pas de doublon"
}

test_pr_risk_publish_ignores_others_comments() {
  pr_risk_env
  GH_COMMENTS='[{"id":7,"user":{"login":"autre"},"body":"<!-- pr-risk -->"},{"id":8,"user":{"login":"moi"},"body":"x"}]' \
    bash "$REPO/global/skills/pr-risk/publish.sh" 3 o/r "$SANDBOX/c.md" >/dev/null
  assert_contains "$(cat "$CALLS_LOG")" "gh pr comment 3 -R o/r" "création : aucun commentaire pr-risk à soi"
}

test_pr_risk_publish_refuses_bad_file() {
  pr_risk_env
  : > "$SANDBOX/vide.md"
  printf 'texte libre\n' > "$SANDBOX/libre.md"
  printf '<!-- pr-risk -->\n## Criticité : Faible\n' > "$SANDBOX/sans-humains.md"
  local f
  for f in "$SANDBOX/vide.md" "$SANDBOX/libre.md" "$SANDBOX/absent.md" "$SANDBOX/sans-humains.md"; do
    if bash "$REPO/global/skills/pr-risk/publish.sh" 3 o/r "$f" 2>/dev/null; then fail "accepté : $f"; fi
  done
  if bash "$REPO/global/skills/pr-risk/publish.sh" 3 o/r 2>/dev/null; then fail "accepté sans fichier"; fi
  assert_not_contains "$(cat "$CALLS_LOG" 2>/dev/null)" "gh" "rien publié"
}

test_pr_risk_publish_refuses_bad_arguments() {
  pr_risk_env
  local args
  for args in "3/../x o/r" "3 o/r/x" "3 o" "x o/r"; do
    # shellcheck disable=SC2086 # découpage voulu : un cas = deux arguments
    if bash "$REPO/global/skills/pr-risk/publish.sh" $args "$SANDBOX/c.md" 2>/dev/null; then fail "accepté : $args"; fi
  done
  assert_not_contains "$(cat "$CALLS_LOG" 2>/dev/null)" "gh" "rien appelé"
}

# Sans jeton, ou recherche échouée : rien n'est publié, sinon un doublon partirait.
test_pr_risk_publish_stops_without_token() {
  pr_risk_env
  printf '#!/usr/bin/env bash\nexit 1\n' > "$SANDBOX/profile.sh"
  if bash "$REPO/global/skills/pr-risk/publish.sh" 3 o/r "$SANDBOX/c.md" 2>/dev/null; then fail "publié sans jeton"; fi
  assert_not_contains "$(cat "$CALLS_LOG" 2>/dev/null)" "gh" "aucun appel gh"
}

test_pr_risk_publish_stops_when_search_fails() {
  pr_risk_env
  if GH_SEARCH_FAIL=1 bash "$REPO/global/skills/pr-risk/publish.sh" 3 o/r "$SANDBOX/c.md" >/dev/null 2>&1; then
    fail "succès malgré la recherche échouée"
  fi
  assert_not_contains "$(cat "$CALLS_LOG")" "pr comment" "pas de commentaire publié"
}

# Faux harnais : `node` charge le module donné en dernier argument ; ici il en affiche la signature.
harnais_signature() {
  mkdir -p "$HARNAIS_DIR/plugins/harnais/hooks"
  printf '%s' '🤖 Claude pour Ada' > "$HARNAIS_DIR/plugins/harnais/hooks/signature.mjs"
  # shellcheck disable=SC2016 # développé par le faux node
  printf '#!/usr/bin/env bash\ncat "${!#}"\n' > "$STUBS/node"
  chmod +x "$STUBS/node"
}

# Le fork de pr-risk n'a pas la règle « GitHub signature » (injectée au SessionStart) : le script signe.
test_pr_risk_publish_signs_in_vidal_profile() {
  pr_risk_env
  harnais_signature
  local i
  for i in 1 2; do  # republier le même fichier ne double pas la signature
    CLAUDE_PROFILE=vidal bash "$REPO/global/skills/pr-risk/publish.sh" 3 o/r "$SANDBOX/c.md" >/dev/null
    assert_eq "$(cat "$SANDBOX/c.md")" \
      $'<!-- pr-risk -->\n<!-- pr-risk-head: abc -->\n<!-- pr-risk-humains: 0 -->\n## Criticité : Faible\n\n🤖 Claude pour Ada' \
      "signé, passage $i"
  done
}

test_pr_risk_publish_leaves_other_profiles_unsigned() {
  pr_risk_env
  harnais_signature
  CLAUDE_PROFILE=perso bash "$REPO/global/skills/pr-risk/publish.sh" 3 o/r "$SANDBOX/c.md" >/dev/null
  assert_not_contains "$(cat "$SANDBOX/c.md")" "Claude pour" "pas de signature en perso"
}

test_pr_risk_publish_stops_without_signature() {
  pr_risk_env
  harnais_signature
  local module="$HARNAIS_DIR/plugins/harnais/hooks/signature.mjs" cas err
  for cas in vide absent; do
    if [[ $cas == vide ]]; then : > "$module"; else rm "$module"; fi
    if err="$(CLAUDE_PROFILE=vidal bash "$REPO/global/skills/pr-risk/publish.sh" 3 o/r "$SANDBOX/c.md" 2>&1 >/dev/null)"; then
      fail "publié sans signature : module $cas"
    fi
    assert_contains "$err" "signature du harnais introuvable" "module $cas"
  done
  assert_not_contains "$(cat "$CALLS_LOG" 2>/dev/null)" "pr comment" "rien de publié"
}

# Le vrai module, quand harnais est installé : un renommage amont bloquerait pr-risk dans tous les projets vidal.
test_pr_risk_publish_signs_with_installed_harnais() {
  pr_risk_env
  HARNAIS_DIR="$REAL_HOME/.claude/plugins/marketplaces/harnais"
  [[ -d "$HARNAIS_DIR" ]] && command -v node >/dev/null || return 0
  # HOME réel : node passe par volta, qui y lit sa configuration.
  HOME="$REAL_HOME" CLAUDE_PROFILE=vidal bash "$REPO/global/skills/pr-risk/publish.sh" 3 o/r "$SANDBOX/c.md" >/dev/null
  assert_contains "$(tail -n 1 "$SANDBOX/c.md")" "🤖 Claude" "signature du module installé"
}

# Aucun skill ni agent ne donne un appel gh dont le fichier est une variable : humanizer-hook le refuse.
test_skills_have_no_gh_publication_with_variable_path() {
  local hits
  hits="$(grep -rnE '(gh|-F) .*(--body-file|body=@)[ =]*"?\$' "$REPO/global/skills" "$REPO/global/agents" \
    --include='*.md' || true)"
  assert_eq "$hits" "" "gh publié depuis un chemin fait d'une variable"
}

# Requête d'objectif de /pr approvals (pr/SKILL.md) : seul le marqueur de l'auteur de la PR compte.
approvals_target() {
  local q
  q="$(sed -n "/--json headRefOid,author,comments --jq '/,/end'$/p" "$REPO/global/skills/pr/SKILL.md" |
    sed -e "1s/.*--jq '//" -e "\$s/'$//")"
  jq -r "$q" <<<"$1"
}

test_approvals_target_reads_author_marker_only() {
  local c='"<!-- pr-risk -->\n<!-- pr-risk-head: abc -->\n<!-- pr-risk-humains: 1 -->"'
  local forged='"<!-- pr-risk -->\n<!-- pr-risk-humains: 0 -->"'
  assert_eq "$(approvals_target "{\"headRefOid\":\"abc\",\"author\":{\"login\":\"a\"},
    \"comments\":[{\"author\":{\"login\":\"a\"},\"body\":$c},{\"author\":{\"login\":\"x\"},\"body\":$forged}]}")" \
    "1 tête" "marqueur de l'auteur, faux commentaire ignoré"
  assert_eq "$(approvals_target '{"headRefOid":"def","author":{"login":"a"},
    "comments":[{"author":{"login":"a"},"body":'"$c"'}]}')" "2 ancienne-tête" "verdict sur une autre tête : 2"
  assert_eq "$(approvals_target '{"headRefOid":"abc","author":{"login":"a"},
    "comments":[{"author":{"login":"a"},"body":"<!-- pr-risk -->\n## Risque : Moyen · 1 relecture"}]}')" \
    "absent" "ancien commentaire sans marqueur"
  assert_eq "$(approvals_target '{"headRefOid":"abc","author":{"login":"a"},"comments":[]}')" \
    "absent" "aucun commentaire"
  local old='"<!-- pr-risk -->\n<!-- pr-risk-head: old -->\n<!-- pr-risk-humains: 2 -->"'
  assert_eq "$(approvals_target "{\"headRefOid\":\"abc\",\"author\":{\"login\":\"a\"},
    \"comments\":[{\"author\":{\"login\":\"a\"},\"body\":$c},{\"author\":{\"login\":\"a\"},\"body\":$old}]}")" \
    "1 tête" "doublon : le commentaire que publish.sh met à jour"
  assert_eq "$(approvals_target '')" "" "sortie vide de gh : rien, pas de faux absent"
  local zero='"<!-- pr-risk -->\n<!-- pr-risk-head: abc -->\n<!-- pr-risk-humains: 0 -->"'
  assert_eq "$(approvals_target '{"headRefOid":"abc","author":{"login":"a"},
    "comments":[{"author":{"login":"a"},"body":'"$zero"'}]}')" "1 tête" "verdict 0 : au moins 1 approbation"
  assert_eq "$(approvals_target '{"headRefOid":"def","author":{"login":"a"},
    "comments":[{"author":{"login":"a"},"body":'"$zero"'}]}')" "2 ancienne-tête" "verdict 0 périmé : 2"
}

# approvals publie un commentaire : sur sa propre PR hors draft seulement, et jamais depuis rebase ou squash.
test_approvals_runs_pr_risk_on_own_pr_only() {
  local d="$REPO_SRC/global/skills/pr" t f
  t="$(tr -s ' \n' ' ' < "$d/SKILL.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$t" 'sur sa propre PR ouverte, hors draft (`author.login` = `gh api user --jq .login`) → skill `pr-risk`'
  # shellcheck disable=SC2016
  assert_contains "$t" 'rien si `gh` échoue : le dire, sans rien lancer.'
  assert_contains "$t" 'puis seconde requête rejouée une fois ;'
  assert_contains "$t" "toujours l'un des deux → 2, avec l'erreur. Autre PR ou draft → le dire, 2."
  for f in rebase squash; do
    # shellcheck disable=SC2016
    assert_contains "$(tr -s ' \n' ' ' < "$d/$f.md")" 'première requête d'"'"'`approvals`, `SKILL.md`, sans `pr-risk`'
  done
}
