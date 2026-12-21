# shellcheck shell=bash
# bin/pr-risk-reprise et signal d'une mise à jour de pr-risk dans harnais non reprise.

PR_RISK_AMONT=plugins/harnais/skills/pr-risk/SKILL.md

# Une ligne par écart entre le clone de harnais et la version amont de référence du dépôt ; rien si tout va bien.
pr_risk_amont_ecart() {  # <clone> <dépôt>
  local clone="$1" depot="$2" f="$1/$PR_RISK_AMONT"
  if grep -qE '^(<<<<<<< |=======$|>>>>>>> )' "$depot/global/skills/pr-risk/SKILL.md"; then
    echo "conflits non résolus dans global/skills/pr-risk/SKILL.md"
  fi
  [[ -d "$clone" ]] || return 0
  if [[ ! -f "$f" ]]; then
    echo "harnais n'a plus pr-risk ($f) : garder le skill sans version amont ou le retirer"
  elif ! cmp -s "$f" "$depot/amont/harnais/pr-risk/SKILL.md"; then
    echo "harnais a changé pr-risk : bash bin/pr-risk-reprise"
  fi
}

faux_clone() {  # <contenu de la version amont> : dépôt git jetable dans $SANDBOX/harnais
  local c="$SANDBOX/harnais"
  mkdir -p "$c/$(dirname "$PR_RISK_AMONT")"
  printf '%s' "$1" >"$c/$PR_RISK_AMONT"
  git init -q "$c" && git -C "$c" add -A && git -C "$c" -c user.name=t -c user.email=t@t commit -qm v
}

test_pr_risk_amont_ecart_signale_mise_a_jour() {
  faux_clone "$(cat "$REPO/amont/harnais/pr-risk/SKILL.md")"$'\n'
  assert_eq "$(pr_risk_amont_ecart "$SANDBOX/harnais" "$REPO")" "" "amont identique"
  printf 'ajout amont\n' >>"$SANDBOX/harnais/$PR_RISK_AMONT"
  assert_eq "$(pr_risk_amont_ecart "$SANDBOX/harnais" "$REPO")" \
    "harnais a changé pr-risk : bash bin/pr-risk-reprise" "amont changé"
  rm "$SANDBOX/harnais/$PR_RISK_AMONT"
  assert_eq "$(pr_risk_amont_ecart "$SANDBOX/harnais" "$REPO")" \
    "harnais n'a plus pr-risk ($SANDBOX/harnais/$PR_RISK_AMONT) : garder le skill sans version amont ou le retirer" \
    "fichier amont retiré"
}

test_pr_risk_amont_ecart_sans_clone() {
  assert_eq "$(pr_risk_amont_ecart "$SANDBOX/absent" "$REPO")" "" "clone absent : sauté"
}

test_pr_risk_amont_ecart_refuse_marqueurs() {
  printf '<<<<<<< global/skills/pr-risk/SKILL.md\n' >>"$REPO/global/skills/pr-risk/SKILL.md"
  assert_eq "$(pr_risk_amont_ecart "$SANDBOX/absent" "$REPO")" \
    "conflits non résolus dans global/skills/pr-risk/SKILL.md" "marqueur, clone absent"
}

test_pr_risk_entete_nomme_revision_et_reprise() {
  local f="$REPO/global/skills/pr-risk/SKILL.md"
  grep -qE '^<!-- Version amont : softwarevidal/harnais@[0-9a-f]{7,}' "$f" || fail "révision de référence absente"
  assert_contains "$(cat "$f")" 'bash bin/pr-risk-reprise'
  assert_contains "$(cat "$f")" 'amont/harnais/pr-risk/SKILL.md'
}

# Signal réel : le clone du marketplace du poste ($REAL_HOME, setup_sandbox remplace HOME).
test_pr_risk_amont_a_jour() {
  assert_eq "$(pr_risk_amont_ecart "$REAL_HOME/.claude/plugins/marketplaces/harnais" "$REPO_SRC")" "" \
    "pr-risk et harnais"
}

reprise() {  # lance la reprise depuis $SANDBOX sur le faux clone ; sortie et code dans OUT et RC
  RC=0
  OUT="$(cd "$SANDBOX" && HARNAIS_DIR="$SANDBOX/harnais" "$REPO/bin/pr-risk-reprise" 2>&1)" || RC=$?
}

amont_modifie() {  # <motif sed> ... : version amont de référence modifiée, dans le faux clone
  local args=() m
  for m in "$@"; do args+=(-e "$m"); done
  faux_clone "$(sed "${args[@]}" "$REPO/amont/harnais/pr-risk/SKILL.md")"$'\n'
}

empreinte() { sha256sum "$REPO/global/skills/pr-risk/SKILL.md" "$REPO/amont/harnais/pr-risk/SKILL.md"; }

CI='s/Never judge CI status\./Never judge CI status, even red./'
POST='s/^Post without asking\. The script edits/Post at once. The script edits/'

test_pr_risk_reprise_a_jour() {
  faux_clone "$(cat "$REPO/amont/harnais/pr-risk/SKILL.md")"$'\n'
  local avant; avant="$(empreinte)"
  reprise
  assert_eq "$RC" 0 "code"
  assert_eq "$OUT" "pr-risk à jour (harnais@$(git -C "$SANDBOX/harnais" rev-parse --short HEAD))" "sortie"
  assert_eq "$(empreinte)" "$avant" "rien modifié"
}

test_pr_risk_reprise_fusion_propre() {
  amont_modifie "$CI"
  local f="$REPO/global/skills/pr-risk/SKILL.md" rev
  rev="$(git -C "$SANDBOX/harnais" rev-parse --short HEAD)"
  reprise
  assert_eq "$RC" 0 "code"
  assert_eq "$OUT" "pr-risk repris de harnais@$rev : +1/-1 lignes amont" "sortie"
  assert_contains "$(cat "$f")" "Never judge CI status, even red."
  assert_contains "$(cat "$f")" "<!-- pr-risk-humains: <0|1|2> -->"
  grep -q '^Not read:' "$f" || fail "Not read: perdu"
  grep -q 'bash ~/.claude/skills/pr-risk/publish.sh' "$f" || fail "ajout local publish.sh perdu"
  grep -q "^<!-- Version amont : softwarevidal/harnais@$rev " "$f" || fail "révision non mise à jour"
  cmp -s "$REPO/amont/harnais/pr-risk/SKILL.md" "$SANDBOX/harnais/$PR_RISK_AMONT" || fail "version amont de référence non avancée"
  reprise
  assert_eq "$OUT" "pr-risk à jour (harnais@$rev)" "relance"
}

test_pr_risk_reprise_retrait_seul() {
  amont_modifie '/Never judge CI status\.$/d'
  local rev; rev="$(git -C "$SANDBOX/harnais" rev-parse --short HEAD)"
  reprise
  assert_eq "$RC" 0 "code"
  assert_eq "$OUT" "pr-risk repris de harnais@$rev : +0/-1 lignes amont" "sortie"
  ! grep -q 'Never judge CI status\.$' "$REPO/global/skills/pr-risk/SKILL.md" || fail "ligne retirée par l'amont restée"
}

test_pr_risk_reprise_conflit() {
  amont_modifie "$POST"
  local f="$REPO/global/skills/pr-risk/SKILL.md" rev
  rev="$(git -C "$SANDBOX/harnais" rev-parse --short HEAD)"
  reprise
  assert_eq "$RC" 1 "code"
  assert_eq "$OUT" "pr-risk repris de harnais@$rev : 1 conflit(s), résoudre les marqueurs dans global/skills/pr-risk/SKILL.md" "sortie"
  grep -q '^<<<<<<< ' "$f" || fail "marqueur absent"
  grep -q "^<!-- Version amont : softwarevidal/harnais@$rev " "$f" || fail "révision non mise à jour"
  cmp -s "$REPO/amont/harnais/pr-risk/SKILL.md" "$SANDBOX/harnais/$PR_RISK_AMONT" || fail "version amont de référence non avancée"
}

test_pr_risk_reprise_combine() {
  amont_modifie "$CI" "$POST"
  reprise
  assert_eq "$RC" 1 "code"
  assert_contains "$(cat "$REPO/global/skills/pr-risk/SKILL.md")" "Never judge CI status, even red."
  grep -q '^<<<<<<< ' "$REPO/global/skills/pr-risk/SKILL.md" || fail "marqueur absent"
}

test_pr_risk_reprise_refuse_marqueurs() {
  faux_clone "$(cat "$REPO/amont/harnais/pr-risk/SKILL.md")"$'\n'
  printf '=======\n' >>"$REPO/global/skills/pr-risk/SKILL.md"
  local avant; avant="$(empreinte)"
  reprise
  assert_eq "$RC" 1 "code"
  assert_eq "$OUT" "conflits non résolus dans global/skills/pr-risk/SKILL.md" "sortie"
  assert_eq "$(empreinte)" "$avant" "rien modifié"
}

test_pr_risk_reprise_sans_clone() {
  local avant; avant="$(empreinte)"
  reprise
  assert_eq "$RC" 2 "code"
  assert_contains "$OUT" "version amont introuvable : $SANDBOX/harnais/$PR_RISK_AMONT"
  assert_eq "$(empreinte)" "$avant" "rien modifié"
  mkdir -p "$SANDBOX/harnais/$(dirname "$PR_RISK_AMONT")"
  cp "$REPO/amont/harnais/pr-risk/SKILL.md" "$SANDBOX/harnais/$PR_RISK_AMONT"  # fichier sans dépôt git
  reprise
  assert_eq "$RC" 2 "code sans git"
  assert_eq "$(empreinte)" "$avant" "rien modifié sans git"
}

test_pr_risk_reprise_fusion_impossible() {
  amont_modifie "$CI"
  rm "$REPO/amont/harnais/pr-risk/SKILL.md"
  local avant; avant="$(sha256sum "$REPO/global/skills/pr-risk/SKILL.md")"
  reprise
  assert_eq "$RC" 2 "code"
  assert_contains "$OUT" "fusion impossible"
  assert_eq "$(sha256sum "$REPO/global/skills/pr-risk/SKILL.md")" "$avant" "skill local inchangé"
  [[ ! -e "$REPO/amont/harnais/pr-risk/SKILL.md" ]] || fail "version amont de référence copiée"
}
