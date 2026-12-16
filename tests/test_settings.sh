# shellcheck shell=bash
# shellcheck disable=SC2154

write_base() {
  printf '%s\n' "$1" > "$REPO/settings/base.json"
}

write_local() {
  printf '%s\n' "$1" > "$REPO/settings/local.json"
}

test_install_writes_base_settings() {
  write_base '{"model":"opus","env":{"A":"1"}}'
  local out
  out="$("$CLI" install --no-deps)"
  assert_has_line "$out" written settings.json
  assert_json_eq "$CLAUDE_HOME/settings.json" '{"model":"opus","env":{"A":"1"}}'
}

test_install_merges_local_settings() {
  write_base '{"model":"opus","env":{"A":"1"},"list":[1,2]}'
  write_local '{"model":"sonnet","env":{"B":"2"},"list":[3]}'
  "$CLI" install --no-deps >/dev/null
  assert_json_eq "$CLAUDE_HOME/settings.json" '{"model":"sonnet","env":{"A":"1","B":"2"},"list":[3]}'
}

test_install_settings_idempotent() {
  write_base '{"model":"opus"}'
  "$CLI" install --no-deps >/dev/null
  local out
  out="$("$CLI" install --no-deps)"
  assert_has_line "$out" ok settings.json
  assert_eq "$(count_backups "$CLAUDE_HOME")" 0 "nombre de sauvegardes"
}

test_install_backs_up_different_settings() {
  write_base '{"model":"opus"}'
  mkdir -p "$CLAUDE_HOME"
  printf '{"x":1}\n' > "$CLAUDE_HOME/settings.json"
  "$CLI" install --no-deps >/dev/null
  local bak
  bak="$(find "$CLAUDE_HOME" -maxdepth 1 -name 'settings.json.bak-*')"
  [[ -n "$bak" ]] || fail "sauvegarde de settings.json absente"
  assert_json_eq "$bak" '{"x":1}'
  assert_json_eq "$CLAUDE_HOME/settings.json" '{"model":"opus"}'
}

test_install_backs_up_invalid_settings() {
  write_base '{"model":"opus"}'
  mkdir -p "$CLAUDE_HOME"
  printf 'pas du json\n' > "$CLAUDE_HOME/settings.json"
  "$CLI" install --no-deps >/dev/null
  assert_eq "$(count_backups "$CLAUDE_HOME")" 1 "nombre de sauvegardes"
  assert_json_eq "$CLAUDE_HOME/settings.json" '{"model":"opus"}'
}

test_install_rejects_invalid_local() {
  write_base '{"model":"opus"}'
  write_local '{'
  local rc=0 out
  out="$("$CLI" install --no-deps 2>&1)" || rc=$?
  [[ "$rc" -ne 0 ]] || fail "install aurait dû échouer"
  assert_contains "$out" "local.json"
  [[ ! -e "$CLAUDE_HOME/settings.json" ]] || fail "settings.json ne doit pas être écrit"
  [[ ! -e "$CLAUDE_HOME/CLAUDE.md" ]] || fail "aucun symlink ne doit être créé"
}

test_status_ignores_key_order() {
  write_base '{"a":1,"b":{"c":2,"d":3}}'
  "$CLI" install --no-deps >/dev/null
  printf '{"b":{"d":3,"c":2},"a":1}\n' > "$CLAUDE_HOME/settings.json"
  "$CLI" status >/dev/null || fail "un simple réordonnancement ne doit pas être un écart"
}

test_status_detects_settings_drift() {
  write_base '{"model":"opus"}'
  "$CLI" install --no-deps >/dev/null
  printf '{"model":"haiku"}\n' > "$CLAUDE_HOME/settings.json"
  local rc=0 out
  out="$("$CLI" status)" || rc=$?
  assert_eq "$rc" 1 "code de sortie"
  assert_has_line "$out" drift settings.json
  assert_contains "$out" "haiku"
}

test_capture_without_local() {
  write_base '{"model":"opus"}'
  "$CLI" install --no-deps >/dev/null
  printf '{"model":"opus","theme":"light"}\n' > "$CLAUDE_HOME/settings.json"
  "$CLI" capture >/dev/null
  assert_json_eq "$REPO/settings/base.json" '{"model":"opus","theme":"light"}'
  "$CLI" status >/dev/null || fail "status devrait être propre après capture"
}

test_capture_keeps_local_overrides_out_of_base() {
  write_base '{"model":"opus","env":{"A":"1"}}'
  write_local '{"model":"sonnet","env":{"B":"2"},"onlyLocal":{"k":true}}'
  "$CLI" install --no-deps >/dev/null
  jq '.theme = "light"' "$CLAUDE_HOME/settings.json" > "$SANDBOX/s.json"
  mv "$SANDBOX/s.json" "$CLAUDE_HOME/settings.json"
  "$CLI" capture >/dev/null
  assert_json_eq "$REPO/settings/base.json" '{"model":"opus","env":{"A":"1"},"theme":"light"}'
}

test_capture_rejects_invalid_settings() {
  write_base '{"model":"opus"}'
  "$CLI" install --no-deps >/dev/null
  printf 'oops\n' > "$CLAUDE_HOME/settings.json"
  local rc=0
  "$CLI" capture >/dev/null 2>&1 || rc=$?
  [[ "$rc" -ne 0 ]] || fail "capture aurait dû échouer"
  assert_json_eq "$REPO/settings/base.json" '{"model":"opus"}'
}

test_status_rejects_invalid_local() {
  write_base '{"model":"opus"}'
  "$CLI" install --no-deps >/dev/null
  write_local '{'
  local rc=0 out
  out="$("$CLI" status 2>&1)" || rc=$?
  [[ "$rc" -ne 0 ]] || fail "status aurait dû échouer"
  assert_contains "$out" "local.json"
  assert_not_contains "$out" "drift"
}

test_capture_restores_base_scalar_overridden_by_local_object() {
  write_base '{"a":1}'
  write_local '{"a":{"b":2}}'
  "$CLI" install --no-deps >/dev/null
  "$CLI" capture >/dev/null
  assert_json_eq "$REPO/settings/base.json" '{"a":1}'
}

test_capture_drops_empty_object_only_in_local() {
  write_base '{"a":1}'
  write_local '{"x":{}}'
  "$CLI" install --no-deps >/dev/null
  "$CLI" capture >/dev/null
  assert_json_eq "$REPO/settings/base.json" '{"a":1}'
}

test_capture_rejects_invalid_local() {
  write_base '{"model":"opus"}'
  "$CLI" install --no-deps >/dev/null
  write_local '{'
  local rc=0
  "$CLI" capture >/dev/null 2>&1 || rc=$?
  [[ "$rc" -ne 0 ]] || fail "capture aurait dû échouer"
  assert_json_eq "$REPO/settings/base.json" '{"model":"opus"}'
}

test_capture_treats_arrays_as_leaves() {
  write_base '{"l":[1,2]}'
  write_local '{"l":[3]}'
  "$CLI" install --no-deps >/dev/null
  jq '.theme = "light"' "$CLAUDE_HOME/settings.json" > "$SANDBOX/s.json"
  mv "$SANDBOX/s.json" "$CLAUDE_HOME/settings.json"
  "$CLI" capture >/dev/null
  assert_json_eq "$REPO/settings/base.json" '{"l":[1,2],"theme":"light"}'
}

test_capture_prunes_nested_local_only_objects() {
  write_base '{"a":1,"p":{"keep":true}}'
  write_local '{"p":{"q":{"r":1}},"z":{"y":{"x":1}}}'
  "$CLI" install --no-deps >/dev/null
  "$CLI" capture >/dev/null
  assert_json_eq "$REPO/settings/base.json" '{"a":1,"p":{"keep":true}}'
}

test_base_settings_profile_hook() {
  local b="$REPO/settings/base.json"
  assert_not_contains "$(jq -r '.hooks.SessionStart[].hooks[].command' "$b")" "profile.sh"
  assert_eq "$(jq -r '.hooks.CwdChanged[].hooks[].command' "$b")" "bash ~/.claude/profile.sh cwd-changed" "cwd"
  assert_eq "$(jq -r '.enabledPlugins["profile@claude-config"]' "$b")" "true" "plugin"
  assert_contains "$(jq -r '.hooks.SessionStart[].hooks[].command' "$b")" "dirty-skills-hook.sh"
  assert_eq "$(jq -r '.enabledPlugins["github@claude-plugins-official"]' "$b")" "false" "github"
  assert_eq "$(jq -r '.enabledPlugins["jdtls-lsp@claude-plugins-official"]' "$b")" "true" "jdtls"
  assert_contains "$(jq -r '.hooks.PreToolUse[].hooks[].command' "$b")" "pretool-secrets.sh"
  assert_contains "$(jq -r '.hooks.UserPromptSubmit[].hooks[].command' "$b")" "prompt-secrets.sh"
}

test_base_settings_humanizer_hook() {
  local b="$REPO/settings/base.json"
  assert_eq "$(jq -r '[.hooks.PreToolUse[] | select(.matcher == "Bash") | .hooks[].command] | join("|")' "$b")" \
    "bash ~/.claude/bash-rewrite-hook.sh|bash ~/.claude/main-guard-hook.sh|bash ~/.claude/humanizer-hook.sh" "ordre"
  assert_eq "$(jq -r '[.hooks.PreToolUse[] | select(.matcher == "Skill") | .hooks[].command] | join("|")' "$b")" \
    "bash ~/.claude/humanizer-hook.sh" "passage noté sur Skill"
}

test_base_settings_bash_output_cap() {
  local b="$REPO/settings/base.json"
  assert_eq "$(jq -r '.env.BASH_MAX_OUTPUT_LENGTH' "$b")" "12000" "plafond de sortie Bash"
  assert_eq "$(jq -r '.env | has("CLAUDE_CODE_FILE_READ_MAX_OUTPUT_TOKENS")' "$b")" "false" "Read non plafonné"
}

graphify_hook_cmd() {
  jq -r '.hooks.SessionStart[].hooks[].command | select(contains("graphify update"))' "$REPO/settings/base.json"
}

# Hook SessionStart de graphify : lancé dans <projet>, avec un faux uvx ; attend la fin du processus détaché.
run_graphify_hook() {
  local cmd err
  cmd="$(graphify_hook_cmd)"
  [[ -n "$cmd" ]] || fail "hook graphify absent"
  make_stub uvx
  err="$(CLAUDE_PROJECT_DIR="$1" PATH="$STUBS:/usr/bin:/bin" bash -c "$cmd" 2>&1 >/dev/null)" || fail "code de sortie $?"
  assert_eq "$err" "" "stderr du hook"
  [[ -d "$1/graphify-out" ]] || return 0  # rien de détaché à attendre
  for _ in $(seq 50); do [[ -s "$CALLS_LOG" ]] && break; sleep 0.1; done
}

test_graphify_hook_skips_project_without_graph() {
  mkdir -p "$SANDBOX/projet"
  run_graphify_hook "$SANDBOX/projet"
  assert_eq "$(calls_or_empty)" "" "appels"
  [[ ! -e "$SANDBOX/projet/graphify-out" ]] || fail "graphify-out créé"
}

test_graphify_hook_updates_existing_graph() {
  mkdir -p "$SANDBOX/projet avec espace/graphify-out"
  run_graphify_hook "$SANDBOX/projet avec espace"
  assert_eq "$(calls_or_empty)" "uvx --from graphifyy==0.9.128 graphify update ." "appel"
  [[ -f "$SANDBOX/projet avec espace/graphify-out/update.log" ]] || fail "update.log absent"
}

# Sous bash, un & sur toute la liste garderait la sortie du hook ouverte jusqu'à la fin de uvx.
test_graphify_hook_returns_before_update_ends() {
  mkdir -p "$SANDBOX/projet/graphify-out" "$STUBS"
  printf '#!/usr/bin/env bash\nsleep 3\n' > "$STUBS/uvx"
  chmod +x "$STUBS/uvx"
  local start=$SECONDS
  CLAUDE_PROJECT_DIR="$SANDBOX/projet" PATH="$STUBS:/usr/bin:/bin" bash -c "$(graphify_hook_cmd)" | cat
  (( SECONDS - start < 2 )) || fail "le hook garde sa sortie ouverte pendant la mise à jour"
}

calls_or_empty() {
  cat "$CALLS_LOG" 2>/dev/null || true
}

# tests/run.sh et git push dépassent le délai par défaut de 120 s.
test_project_bash_timeout_covers_test_suite() {
  assert_eq "$(jq -r '.env.BASH_DEFAULT_TIMEOUT_MS' "$REPO_SRC/.claude/settings.json")" 580000 "délai Bash du projet"
}

test_deny_rules_guard_add_all_and_pgrep() {
  local project base r
  project="$(jq -r '.permissions.deny[]' "$REPO/.claude/settings.json")"
  base="$(jq -r '.permissions.deny[]' "$REPO/settings/base.json")"
  for r in 'Bash(git add -A*)' 'Bash(git add --all*)' 'Bash(git add .)' 'Bash(git add . *)'; do
    grep -qxF -- "$r" <<<"$project" || fail "deny projet absent : $r"
  done
  for r in 'Bash(pgrep -a*)' 'Bash(pgrep -fa*)' 'Bash(pgrep --list-full*)' ReportFindings; do
    grep -qxF -- "$r" <<<"$base" || fail "deny base absent : $r"
  done
  # pgrep -f sans -a n'affiche que des PID
  [[ "$base" != *'Bash(pgrep -f*)'* ]] || fail "deny trop large sur pgrep -f"
  # la règle sur « . » est exacte : git add .claude/x reste permis
  [[ "$project" != *'Bash(git add .*)'* ]] || fail "deny trop large sur git add ."
}
