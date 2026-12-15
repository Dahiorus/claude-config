# shellcheck shell=bash
# Attente de la revue Copilot de /pr review : global/skills/pr/copilot.sh.

COPILOT_SHA=0123456789abcdef0123456789abcdef01234567

# Faux gh : journalise ses arguments ; `api <chemin> … --jq <f>` applique <f> au JSON de $GH_REVIEWS, $GH_PENDING
# ou $GH_COMMENTS selon le chemin.
copilot_env() {
  mkdir -p "$STUBS"
  cat > "$STUBS/gh" <<'STUB'
#!/usr/bin/env bash
printf 'gh %s\n' "$*" >> "$CALLS_LOG"
path="$2"
while [[ $# -gt 0 && $1 != --jq ]]; do shift; done
case "$path" in
  */reviews)
    # n-ième lecture : `[]` jusqu'à GH_REVIEWS_AFTER, échec à GH_REVIEWS_FAIL_AT, $GH_REVIEWS ensuite
    c="${0%/*}/n"; n=$(($(cat "$c" 2>/dev/null || echo 0) + 1)); echo "$n" > "$c"
    [[ $n == "${GH_REVIEWS_FAIL_AT:-}" ]] && { echo "gh: HTTP 502" >&2; exit 1; }
    if ((n <= ${GH_REVIEWS_AFTER:-0})); then data='[]'; else data="${GH_REVIEWS:-[]}"; fi ;;
  */requested_reviewers) data="${GH_PENDING:-{\"users\":[]\}}" ;;
  */comments) data="${GH_COMMENTS:-[]}" ;;
esac
jq -r "$2" <<<"$data"
STUB
  chmod +x "$STUBS/gh"
  PATH="$STUBS:$PATH"
}

copilot() { bash "$REPO/global/skills/pr/copilot.sh" "$@"; }

COPILOT_REVIEWS='[{"id":4,"user":{"login":"copilot-pull-request-reviewer[bot]"},"commit_id":"autre"},
  {"id":5,"user":{"login":"copilot-pull-request-reviewer[bot]"},"commit_id":"'"$COPILOT_SHA"'"}]'
# Le 12 répond au 11, le 13 vient de la revue 4 (autre SHA).
COPILOT_COMMENTS='[{"id":11,"pull_request_review_id":5,"in_reply_to_id":null,"path":"a.ts","line":3,"side":"RIGHT","body":"x","html_url":"u11"},
  {"id":12,"pull_request_review_id":5,"in_reply_to_id":11,"path":"a.ts","line":3,"side":"RIGHT","body":"y"},
  {"id":13,"pull_request_review_id":4,"in_reply_to_id":null,"path":"b.ts","line":1,"side":"RIGHT","body":"z"},
  {"id":14,"pull_request_review_id":5,"in_reply_to_id":null,"path":"c.ts","line":null,"original_line":7,"side":"RIGHT","body":"w","html_url":"u14"}]'

test_pr_copilot_prints_top_level_comments_of_head_review() {
  copilot_env
  local out
  out="$(GH_REVIEWS="$COPILOT_REVIEWS" GH_COMMENTS="$COPILOT_COMMENTS" copilot o/r 3 "$COPILOT_SHA")"
  assert_eq "$(jq -c . <<<"$out")" \
    '[{"path":"a.ts","line":3,"side":"RIGHT","body":"x","url":"u11"},{"path":"c.ts","line":7,"side":"RIGHT","body":"w","url":"u14"}]' \
    "commentaires de la revue de tête, ligne d'origine si sortie du diff"
  assert_not_contains "$(cat "$CALLS_LOG")" "requested_reviewers" "revue présente : pas de demande lue"
}

test_pr_copilot_not_requested_prints_empty_list() {
  copilot_env
  local out
  out="$(GH_COMMENTS="$COPILOT_COMMENTS" copilot o/r 3 "$COPILOT_SHA" 2>/dev/null)"
  assert_eq "$out" "[]" "rien à attendre"
}

test_pr_copilot_requested_times_out_with_3() {
  copilot_env
  local code=0
  GH_PENDING='{"users":[{"login":"Copilot"}]}' COPILOT_POLL=0 copilot o/r 3 "$COPILOT_SHA" 0 2>/dev/null || code=$?
  assert_eq "$code" 3 "échéance"
}

test_pr_copilot_requested_waits_for_review() {
  copilot_env
  local out
  out="$(GH_REVIEWS_AFTER=2 GH_REVIEWS="$COPILOT_REVIEWS" GH_COMMENTS="$COPILOT_COMMENTS" \
    GH_PENDING='{"users":[{"login":"Copilot"}]}' COPILOT_POLL=0 copilot o/r 3 "$COPILOT_SHA" 5)"
  assert_eq "$(jq -r 'length' <<<"$out")" 2 "revue arrivée au 3e tour"
}

test_pr_copilot_retries_failed_read() {
  copilot_env
  local out
  out="$(GH_REVIEWS_AFTER=1 GH_REVIEWS_FAIL_AT=2 GH_REVIEWS="$COPILOT_REVIEWS" GH_COMMENTS="$COPILOT_COMMENTS" \
    GH_PENDING='{"users":[{"login":"Copilot"}]}' COPILOT_POLL=0 copilot o/r 3 "$COPILOT_SHA" 5)"
  assert_eq "$(jq -r 'length' <<<"$out")" 2 "lecture en échec réessayée"
}

test_pr_copilot_rejects_short_sha() {
  copilot_env
  local code=0
  copilot o/r 3 0123abc 2>/dev/null || code=$?
  assert_eq "$code" 2 "SHA court refusé"
}
