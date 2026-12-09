# shellcheck shell=bash
# shellcheck disable=SC2154

add_skill_fixture() {
  mkdir -p "$REPO/global/skills/my-skill"
  printf -- '---\nname: my-skill\n---\n' > "$REPO/global/skills/my-skill/SKILL.md"
}

test_install_links_on_empty_home() {
  add_skill_fixture
  "$CLI" install --no-deps >/dev/null
  local f
  for f in CLAUDE.md RTK.md statusline-command.sh; do
    assert_symlink_to "$CLAUDE_HOME/$f" "$REPO/global/$f"
  done
  assert_symlink_to "$CLAUDE_HOME/skills/my-skill" "$REPO/global/skills/my-skill"
  [[ ! -e "$CLAUDE_HOME/skills/.gitkeep" ]] || fail ".gitkeep ne doit pas être lié"
}

test_install_links_agents_one_by_one() {
  rm -rf "$REPO"/global/agents/*
  printf -- '---\nname: my-agent\n---\n' > "$REPO/global/agents/my-agent.md"
  printf 'x' > "$REPO/global/agents/.gitkeep"
  mkdir -p "$CLAUDE_HOME/agents"
  printf 'autre\n' > "$CLAUDE_HOME/agents/other.md"
  local out
  out="$("$CLI" install --no-deps)"
  assert_has_line "$out" linked agents/my-agent.md
  assert_symlink_to "$CLAUDE_HOME/agents/my-agent.md" "$REPO/global/agents/my-agent.md"
  [[ ! -L "$CLAUDE_HOME/agents" ]] || fail "agents/ ne doit pas être lié en bloc"
  [[ ! -e "$CLAUDE_HOME/agents/.gitkeep" ]] || fail ".gitkeep ne doit pas être lié"
  assert_eq "$(cat "$CLAUDE_HOME/agents/other.md")" "autre" "agent étranger"
  out="$("$CLI" status)" || fail "status signale un écart après install"
  assert_has_line "$out" ok agents/my-agent.md
}

test_install_links_idempotent() {
  add_skill_fixture
  "$CLI" install --no-deps >/dev/null
  local out
  out="$("$CLI" install --no-deps)"
  assert_not_contains "$out" "linked"
  assert_not_contains "$out" "backup"
  assert_has_line "$out" ok CLAUDE.md
  assert_has_line "$out" ok skills/my-skill
  assert_eq "$(count_backups "$CLAUDE_HOME")" 0 "nombre de sauvegardes"
}

test_install_backs_up_real_file() {
  mkdir -p "$CLAUDE_HOME"
  printf 'ancien\n' > "$CLAUDE_HOME/CLAUDE.md"
  local out bak
  out="$("$CLI" install --no-deps)"
  assert_has_line "$out" linked CLAUDE.md
  assert_symlink_to "$CLAUDE_HOME/CLAUDE.md" "$REPO/global/CLAUDE.md"
  bak="$(find "$CLAUDE_HOME" -maxdepth 1 -name 'CLAUDE.md.bak-*')"
  [[ -n "$bak" ]] || fail "sauvegarde de CLAUDE.md absente"
  assert_eq "$(cat "$bak")" "ancien" "contenu sauvegardé"
}

test_install_relinks_foreign_symlink() {
  mkdir -p "$CLAUDE_HOME"
  ln -s /nonexistent "$CLAUDE_HOME/RTK.md"
  local out
  out="$("$CLI" install --no-deps)"
  assert_has_line "$out" relinked RTK.md
  assert_symlink_to "$CLAUDE_HOME/RTK.md" "$REPO/global/RTK.md"
  assert_eq "$(count_backups "$CLAUDE_HOME")" 0 "nombre de sauvegardes"
}

test_install_keeps_foreign_entries() {
  # Les skills du dépôt seraient liés par install : on n'observe que les entrées étrangères.
  rm -rf "$REPO"/global/skills/*
  mkdir -p "$CLAUDE_HOME/skills/synced/abc" "$CLAUDE_HOME/skills/other" "$SANDBOX/agents/angular-developer"
  printf 'x' > "$CLAUDE_HOME/skills/other/SKILL.md"
  ln -s "$SANDBOX/agents/angular-developer" "$CLAUDE_HOME/skills/angular-developer"
  local before
  before="$(snapshot "$CLAUDE_HOME/skills")"
  "$CLI" install --no-deps >/dev/null
  assert_eq "$(snapshot "$CLAUDE_HOME/skills")" "$before" "contenu de skills/"
}

test_install_removes_orphan_links_into_repo() {
  mkdir -p "$CLAUDE_HOME/skills" "$CLAUDE_HOME/agents"
  ln -s "$REPO/global/skills/gone" "$CLAUDE_HOME/skills/gone"
  ln -s "$REPO/global/agents/gone.md" "$CLAUDE_HOME/agents/gone.md"
  ln -s "$REPO/global/gone.md" "$CLAUDE_HOME/gone.md"
  ln -s "$SANDBOX/elsewhere/gone" "$CLAUDE_HOME/skills/foreign"
  printf 'x' > "$CLAUDE_HOME/agents/real.md"
  local out
  out="$("$CLI" install --dry-run --no-deps)"
  assert_has_line "$out" removed skills/gone
  [[ -L "$CLAUDE_HOME/skills/gone" && -L "$CLAUDE_HOME/agents/gone.md" && -L "$CLAUDE_HOME/gone.md" ]] ||
    fail "dry-run ne doit rien retirer"
  out="$("$CLI" install --no-deps)"
  assert_has_line "$out" removed skills/gone
  assert_has_line "$out" removed agents/gone.md
  assert_has_line "$out" removed gone.md
  [[ ! -L "$CLAUDE_HOME/skills/gone" ]] || fail "skill orphelin resté"
  [[ ! -L "$CLAUDE_HOME/agents/gone.md" ]] || fail "agent orphelin resté"
  [[ ! -L "$CLAUDE_HOME/gone.md" ]] || fail "fichier orphelin resté"
  [[ -L "$CLAUDE_HOME/skills/foreign" ]] || fail "lien mort étranger retiré"
  assert_eq "$(cat "$CLAUDE_HOME/agents/real.md")" "x" "fichier réel"
}

test_install_removes_orphan_links_into_deleted_worktree() {
  mkdir -p "$CLAUDE_HOME/skills" "$CLAUDE_HOME/agents"
  ln -s "$REPO.worktrees/x/global/skills/gone" "$CLAUDE_HOME/skills/gone"
  ln -s "$REPO/.claude/worktrees/y/global/agents/gone.md" "$CLAUDE_HOME/agents/gone.md"
  ln -s "$REPO-bis.worktrees/x/global/skills/foreign" "$CLAUDE_HOME/skills/foreign"
  ln -s "$REPO.worktrees/x/autre/skills/hors-global" "$CLAUDE_HOME/skills/hors-global"
  local out
  out="$("$CLI" install --no-deps)"
  assert_has_line "$out" removed skills/gone
  assert_has_line "$out" removed agents/gone.md
  [[ ! -L "$CLAUDE_HOME/skills/gone" && ! -L "$CLAUDE_HOME/agents/gone.md" ]] || fail "lien orphelin resté"
  [[ -L "$CLAUDE_HOME/skills/foreign" ]] || fail "lien mort vers le worktree d'un autre dépôt retiré"
  [[ -L "$CLAUDE_HOME/skills/hors-global" ]] || fail "lien mort hors global/ retiré"
}

test_install_via_symlinked_cli() {
  mkdir -p "$SANDBOX/bin"
  ln -s "$CLI" "$SANDBOX/bin/claude-config"
  "$SANDBOX/bin/claude-config" install --no-deps >/dev/null
  assert_symlink_to "$CLAUDE_HOME/CLAUDE.md" "$REPO/global/CLAUDE.md"
}

test_install_dry_run_changes_nothing() {
  mkdir -p "$CLAUDE_HOME"
  printf 'ancien\n' > "$CLAUDE_HOME/CLAUDE.md"
  printf '{"x":1}\n' > "$CLAUDE_HOME/settings.json"
  local before out
  before="$(snapshot "$SANDBOX")"
  out="$("$CLI" install --dry-run --no-deps)"
  assert_eq "$(snapshot "$SANDBOX")" "$before" "arborescence"
  assert_has_line "$out" linked CLAUDE.md
}

test_install_dry_run_on_missing_home() {
  "$CLI" install --dry-run --no-deps >/dev/null
  [[ ! -e "$CLAUDE_HOME" ]] || fail "dry-run ne doit pas créer $CLAUDE_HOME"
}

test_install_rejects_unknown_option() {
  local rc=0 out
  out="$("$CLI" install --frobnicate 2>&1)" || rc=$?
  assert_eq "$rc" 2 "code de sortie"
  assert_contains "$out" "option inconnue"
}

test_status_clean_after_install() {
  "$CLI" install --no-deps >/dev/null
  "$CLI" status >/dev/null || fail "status devrait renvoyer 0 juste après install"
}

test_status_reports_link_problems() {
  "$CLI" install --no-deps >/dev/null
  rm "$CLAUDE_HOME/CLAUDE.md"
  rm "$CLAUDE_HOME/RTK.md"
  printf 'x' > "$CLAUDE_HOME/RTK.md"
  rm "$CLAUDE_HOME/statusline-command.sh"
  ln -s /nonexistent "$CLAUDE_HOME/statusline-command.sh"
  local rc=0 out
  out="$("$CLI" status)" || rc=$?
  assert_eq "$rc" 1 "code de sortie"
  assert_has_line "$out" missing CLAUDE.md
  assert_has_line "$out" drift "RTK.md (fichier réel, pas un symlink)"
  assert_has_line "$out" broken statusline-command.sh
}

test_install_skips_hidden_files_and_links_symlinked_skills() {
  printf 'x' > "$REPO/global/.CLAUDE.md.swp"
  mkdir -p "$SANDBOX/ext-skill"
  ln -s "$SANDBOX/ext-skill" "$REPO/global/skills/linked-skill"
  "$CLI" install --no-deps >/dev/null
  [[ ! -e "$CLAUDE_HOME/.CLAUDE.md.swp" && ! -L "$CLAUDE_HOME/.CLAUDE.md.swp" ]] || fail "fichier caché lié"
  assert_symlink_to "$CLAUDE_HOME/skills/linked-skill" "$REPO/global/skills/linked-skill"
}
