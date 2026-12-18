# shellcheck shell=bash
# Commentaires de fichier de /pr review : global/skills/pr/fichiers.sh.

# Faux gh : journalise ses arguments ; fil nul pour un path « hors… », échec pour « panne… ».
fichiers_env() {
  mkdir -p "$STUBS"
  cat > "$STUBS/gh" <<'STUB'
#!/usr/bin/env bash
printf 'gh %s\n' "$*" >> "$CALLS_LOG"
data='{"data":{"addPullRequestReviewThread":{"thread":{"id":"T1"}}}}'
[[ "$*" == *"path=hors"* ]] && data='{"data":{"addPullRequestReviewThread":{"thread":null}}}'
[[ "$*" == *"path=panne"* ]] && { echo "gh: HTTP 502" >&2; exit 1; }
while [[ $# -gt 0 && $1 != --jq ]]; do shift; done
jq -r "$2" <<<"$data"
STUB
  chmod +x "$STUBS/gh"
  PATH="$STUBS:$PATH"
}

# fichiers <json> : lance le script sur ce contenu, sorties mêlées, code dans la dernière ligne
fichiers() {
  local code=0
  printf '%s' "$1" > "$STUBS/in.json"
  bash "$REPO/global/skills/pr/fichiers.sh" PRR_1 "$STUBS/in.json" 2>&1 || code=$?
  echo "code $code"
}

test_pr_fichiers_adds_one_file_thread_per_remark() {
  fichiers_env
  local out calls
  out="$(fichiers '[{"path":"a.ts","body":"un « x »\ny"},{"path":"b.ts","body":"deux"}]')"
  calls="$(cat "$CALLS_LOG")"
  assert_contains "$out" "2 commentaire(s) de fichier ajouté(s)"
  assert_contains "$out" "code 0"
  assert_contains "$calls" "subjectType: FILE"
  assert_contains "$calls" "review=PRR_1 -f path=a.ts -f body=un « x »"
  assert_contains "$calls" "path=b.ts -f body=deux"
}

test_pr_fichiers_null_thread_is_a_failure() {
  fichiers_env
  local out
  out="$(fichiers '[{"path":"hors.ts","body":"x"},{"path":"b.ts","body":"y"}]')"
  assert_contains "$out" "hors.ts refusé par GitHub"
  assert_contains "$out" "code 1"
  assert_not_contains "$(cat "$CALLS_LOG")" "path=b.ts" "arrêt au premier refus"
}

test_pr_fichiers_relays_gh_error() {
  fichiers_env
  local out
  out="$(fichiers '[{"path":"panne.ts","body":"x"}]')"
  assert_contains "$out" "HTTP 502"
  assert_contains "$out" "échec sur panne.ts"
  assert_contains "$out" "code 1"
}

test_pr_fichiers_rejects_bad_input() {
  fichiers_env
  assert_contains "$(fichiers '[]')" "code 2"
  assert_contains "$(fichiers '[{"path":"a.ts"}]')" "code 2"
  assert_contains "$(fichiers '')" "code 2"
}
