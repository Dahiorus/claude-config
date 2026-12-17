# shellcheck shell=bash
# shellcheck disable=SC2154

# Faux scripts superpowers : chacun affiche ses arguments, un par ligne.
sdd() {
  mkdir -p "$SANDBOX/sp"
  local s; for s in task-brief review-package; do printf '%s\n' 'printf "%s\n" "$@"' > "$SANDBOX/sp/$s"; done
  SDD_SCRIPTS="$SANDBOX/sp" bash "$REPO/global/skills/feature/sdd.sh" "$@"
}

test_sdd_task_brief_dossier_gives_file() {
  mkdir -p "$SANDBOX/suivi"
  assert_eq "$(sdd task-brief plan.md 3 "$SANDBOX/suivi")" "$(printf '%s\n' plan.md 3 "$SANDBOX/suivi/task-3-brief.md")"
}

test_sdd_task_brief_keeps_file_and_default() {
  assert_eq "$(sdd task-brief plan.md 3 "$SANDBOX/x.md")" "$(printf '%s\n' plan.md 3 "$SANDBOX/x.md")" "fichier"
  assert_eq "$(sdd task-brief plan.md 3)" "$(printf '%s\n' plan.md 3)" "sans sortie"
}

test_sdd_task_brief_drops_sections_after_task() {
  mkdir -p "$SANDBOX/cut"
  printf '%s\n' '### Task 2: x' texte '```' '## dans un bloc' '```' '#### Détail' fin > "$SANDBOX/cut/attendu"
  { cat "$SANDBOX/cut/attendu"; printf '%s\n' '## Recette' scénario; } > "$SANDBOX/cut/brut"
  printf '%s\n' "cat '$SANDBOX/cut/brut' > \"\$3\"" > "$SANDBOX/cut/task-brief"
  SDD_SCRIPTS="$SANDBOX/cut" bash "$REPO/global/skills/feature/sdd.sh" task-brief plan.md 2 "$SANDBOX/cut/b.md"
  assert_eq "$(cat "$SANDBOX/cut/b.md")" "$(cat "$SANDBOX/cut/attendu")"
}

test_sdd_review_package_dossier_gives_range_file() {
  local r="$SANDBOX/r"; mkdir -p "$r/suivi"; git -C "$r" init -q
  local c; for c in a b; do git -C "$r" -c user.name=t -c user.email=t@t commit -q --allow-empty -m "$c"; done
  local b h; b=$(git -C "$r" rev-parse --short HEAD~1); h=$(git -C "$r" rev-parse --short HEAD)
  assert_eq "$(sdd review-package -C "$r" plan.md HEAD~1 HEAD suivi)" \
    "$(printf '%s\n' plan.md HEAD~1 HEAD "suivi/review-$b..$h.diff")"
}

test_sdd_rejects_unknown_command() {
  local rc=0; sdd sdd-workspace plan.md >/dev/null 2>&1 || rc=$?
  assert_eq "$rc" 2
}

test_sdd_rejects_missing_dossier() {
  local rc=0; sdd task-brief plan.md 3 "$SANDBOX/absent" >/dev/null 2>&1 || rc=$?
  assert_eq "$rc" 2
  [[ ! -e "$SANDBOX/absent" ]] || fail "fichier créé à la place du dossier"
}

test_sdd_reports_missing_superpowers() {
  local rc=0 err
  err=$(env -u SDD_SCRIPTS CLAUDE_CONFIG_DIR="$SANDBOX/vide" bash "$REPO/global/skills/feature/sdd.sh" \
    task-brief plan.md 3 2>&1) || rc=$?
  assert_eq "$rc" 2
  assert_contains "$err" "introuvables"
}

test_sdd_picks_latest_superpowers_in_cache() {
  local c="$SANDBOX/cfg/plugins/cache" v
  for v in mkA/superpowers/7.0.2 mkB/superpowers/7.0.10; do
    mkdir -p "$c/$v/skills/subagent-driven-development/scripts"
    printf '%s\n' "echo $v" > "$c/$v/skills/subagent-driven-development/scripts/task-brief"
  done
  assert_eq "$(env -u SDD_SCRIPTS CLAUDE_CONFIG_DIR="$SANDBOX/cfg" bash "$REPO/global/skills/feature/sdd.sh" \
    task-brief p 1)" "mkB/superpowers/7.0.10"
}
