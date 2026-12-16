# shellcheck shell=bash
# shellcheck disable=SC2154

# Dépôt jetable avec le pre-push et un tests/run.sh factice qui note les variables GIT_* qu'il reçoit.
hook_repo() {
  HOOK_REPO="$SANDBOX/hr"
  mkdir -p "$HOOK_REPO/githooks" "$HOOK_REPO/tests"
  cp "$REPO/githooks/pre-push" "$HOOK_REPO/githooks/"
  # shellcheck disable=SC2016 # $SANDBOX se développe dans le script factice (exporté par setup_sandbox)
  printf '%s\n' '#!/usr/bin/env bash' 'env | grep -E "^GIT_(DIR|WORK_TREE|INDEX_FILE|PREFIX|COMMON_DIR)=" >"$SANDBOX/git-env" || true' >"$HOOK_REPO/tests/run.sh"
  git init -q -b main "$HOOK_REPO"
  git -C "$HOOK_REPO" add -A
  git -C "$HOOK_REPO" -c user.name=t -c user.email=t@t commit -q -m init
}

pre_push() {  # <dossier> <sha poussé>
  (cd "$1" && bash githooks/pre-push <<<"refs/heads/x $2 refs/heads/x 0000000000000000000000000000000000000000")
}

test_pre_push_clears_git_env_from_worktree() {
  hook_repo
  git -C "$HOOK_REPO" worktree add -q "$SANDBOX/wt" -b wt
  local gd
  gd="$(git -C "$SANDBOX/wt" rev-parse --absolute-git-dir)"
  # Comme git le fait pour un hook lancé depuis un worktree.
  (export GIT_DIR="$gd" && pre_push "$SANDBOX/wt" "$(git -C "$SANDBOX/wt" rev-parse HEAD)")
  [[ -e "$SANDBOX/git-env" ]] || fail "tests non lancés"
  assert_eq "$(cat "$SANDBOX/git-env")" "" "variables GIT_* reçues par les tests"
}

test_pre_push_refuses_dirty_tree() {
  hook_repo
  echo x >"$HOOK_REPO/README"
  if pre_push "$HOOK_REPO" "$(git -C "$HOOK_REPO" rev-parse HEAD)" 2>/dev/null; then fail "push accepté"; fi
  [[ ! -e "$SANDBOX/git-env" ]] || fail "tests lancés"
}

test_pre_push_refuses_other_branch() {
  hook_repo
  if pre_push "$HOOK_REPO" 1111111111111111111111111111111111111111 2>/dev/null; then fail "push accepté"; fi
}

test_pre_push_skips_branch_deletion() {
  hook_repo
  pre_push "$HOOK_REPO" 0000000000000000000000000000000000000000
  [[ ! -e "$SANDBOX/git-env" ]] || fail "tests lancés"
}

test_install_sets_hooks_path_in_git_repo() {
  git init -q "$REPO"
  "$CLI" install --dry-run --no-deps >/dev/null
  assert_eq "$(git -C "$REPO" config core.hooksPath || true)" "" "après dry-run"
  "$CLI" install --no-deps >/dev/null
  assert_eq "$(git -C "$REPO" config core.hooksPath)" githooks "après install"
}

# Dépôt jetable avec le pre-commit, un tests/run.sh factice et un shellcheck factice (fakebin).
commit_repo() {
  COMMIT_REPO="$SANDBOX/cr"
  mkdir -p "$COMMIT_REPO/githooks" "$COMMIT_REPO/tests" "$SANDBOX/fakebin"
  cp "$REPO/githooks/pre-commit" "$COMMIT_REPO/githooks/"
  # shellcheck disable=SC2016 # développé dans le script factice
  printf '%s\n' '#!/usr/bin/env bash' 'printf "%s\n" "$@" >"$SANDBOX/run-args"' \
    'env | grep -E "^GIT_(DIR|WORK_TREE|INDEX_FILE|PREFIX|COMMON_DIR)=" >"$SANDBOX/git-env" || true' \
    'printf "FAIL x\n"' 'exit "${FAKE_RUN_EXIT:-0}"' >"$COMMIT_REPO/tests/run.sh"
  # shellcheck disable=SC2016
  printf '%s\n' '#!/usr/bin/env bash' 'printf "%s\n" "$@" >"$SANDBOX/sc-args"' 'echo "SC2086 bad"' \
    'exit "${FAKE_SC_EXIT:-0}"' >"$SANDBOX/fakebin/shellcheck"
  chmod +x "$SANDBOX/fakebin/shellcheck"
  git init -q -b main "$COMMIT_REPO"
  git -C "$COMMIT_REPO" add -A
  git -C "$COMMIT_REPO" -c user.name=t -c user.email=t@t commit -q -m init
}

pre_commit() {  # <dossier> ; sortie et code du hook
  (cd "$1" && PATH="$SANDBOX/fakebin:$PATH" bash githooks/pre-commit 2>&1)
}

test_pre_commit_runs_rule_tests() {
  commit_repo
  echo x >"$COMMIT_REPO/a.md"
  git -C "$COMMIT_REPO" add a.md
  pre_commit "$COMMIT_REPO" >/dev/null
  assert_eq "$(cat "$SANDBOX/run-args")" "test_branch_respects_rules
test_instruction_files_within_line_budget
test_pr_skill_table_matches_files" "arguments des tests"
}

test_pre_commit_skips_shellcheck_without_scripts() {
  commit_repo
  echo x >"$COMMIT_REPO/a.md"
  git -C "$COMMIT_REPO" add a.md
  pre_commit "$COMMIT_REPO" >/dev/null
  [[ ! -e "$SANDBOX/sc-args" ]] || fail "shellcheck lancé"
}

test_pre_commit_refuses_failing_shellcheck() {
  commit_repo
  echo x >"$COMMIT_REPO/a.sh"
  git -C "$COMMIT_REPO" add a.sh
  local out
  if out="$(FAKE_SC_EXIT=1 pre_commit "$COMMIT_REPO")"; then fail "commit accepté"; fi
  assert_contains "$out" "SC2086 bad" "sortie"
  assert_contains "$(cat "$SANDBOX/sc-args")" "a.sh" "arguments de shellcheck"
}

test_pre_commit_without_shellcheck_runs_rule_tests() {
  commit_repo
  echo x >"$COMMIT_REPO/a.sh"
  git -C "$COMMIT_REPO" add a.sh
  mkdir "$SANDBOX/nosc"
  local c
  for c in git bash grep env cat dirname; do ln -s "$(command -v "$c")" "$SANDBOX/nosc/$c"; done
  (cd "$COMMIT_REPO" && PATH="$SANDBOX/nosc" bash githooks/pre-commit >/dev/null 2>&1)
  [[ -e "$SANDBOX/run-args" ]] || fail "tests non lancés"
  [[ ! -e "$SANDBOX/sc-args" ]] || fail "shellcheck lancé"
}

test_pre_commit_refuses_failing_rule_tests() {
  commit_repo
  local out
  if out="$(FAKE_RUN_EXIT=1 pre_commit "$COMMIT_REPO")"; then fail "commit accepté"; fi
  assert_contains "$out" "FAIL x" "sortie"
  assert_contains "$out" "arbre de travail" "sortie"
  assert_contains "$out" "--no-verify" "sortie"
}

test_pre_commit_reports_both_failures() {
  commit_repo
  echo x >"$COMMIT_REPO/a.sh"
  git -C "$COMMIT_REPO" add a.sh
  local out
  if out="$(FAKE_SC_EXIT=1 FAKE_RUN_EXIT=1 pre_commit "$COMMIT_REPO")"; then fail "commit accepté"; fi
  assert_contains "$out" "SC2086 bad" "sortie"
  assert_contains "$out" "FAIL x" "sortie"
}

test_pre_commit_clears_git_env_from_worktree() {
  commit_repo
  git -C "$COMMIT_REPO" worktree add -q "$SANDBOX/cwt" -b cwt
  echo x >"$SANDBOX/cwt/a.sh"
  git -C "$SANDBOX/cwt" add a.sh
  local gd
  gd="$(git -C "$SANDBOX/cwt" rev-parse --absolute-git-dir)"
  # Comme git le fait pour un hook lancé depuis un worktree.
  GIT_DIR="$gd" pre_commit "$SANDBOX/cwt" >/dev/null
  [[ -e "$SANDBOX/git-env" ]] || fail "tests non lancés"
  assert_eq "$(cat "$SANDBOX/git-env")" "" "variables GIT_* reçues par les tests"
  assert_contains "$(cat "$SANDBOX/sc-args")" "a.sh" "arguments de shellcheck"
}

test_pre_commit_script_paths() {
  commit_repo
  echo x >"$COMMIT_REPO/old.sh"
  git -C "$COMMIT_REPO" add old.sh
  git -C "$COMMIT_REPO" -c user.name=t -c user.email=t@t commit -q -m old
  git -C "$COMMIT_REPO" rm -q old.sh
  # Contenu distinct de old.sh : sinon git voit un renommage et ne liste pas la suppression.
  echo y >"$COMMIT_REPO/b c.sh"
  git -C "$COMMIT_REPO" add "b c.sh"
  pre_commit "$COMMIT_REPO" >/dev/null
  assert_eq "$(grep -c . "$SANDBOX/sc-args")" "2" "lignes de sc-args"
  grep -qxF -- "b c.sh" "$SANDBOX/sc-args" || fail "nom avec espace coupé"
  assert_not_contains "$(cat "$SANDBOX/sc-args")" "old.sh" "arguments de shellcheck"
}
