#!/usr/bin/env bash
# Revue GitHub Copilot d'une PR, pour `/pr review` (étape 3b) : la revue se demande sur GitHub, le script l'attend.
# Usage : copilot.sh <owner/repo> <n°> <sha> [secondes, 300]
#   Écrit les commentaires en ligne de la revue Copilot de <sha>, JSON [{path, line, side, body, url}] : tout de suite
#   si elle existe, après l'avoir attendue si Copilot est relecteur demandé, `[]` sinon (rien à attendre).
#   Code 3 si la revue demandée n'est pas venue à temps. COPILOT_POLL : secondes entre deux lectures (20).
set -euo pipefail

usage() { echo "usage : copilot.sh <owner/repo> <n°> <sha> [secondes]" >&2; exit 2; }
[[ $# -ge 3 ]] || usage
repo="$1" pr="$2" sha="$3" secs="${4:-300}"
[[ $sha =~ ^[0-9a-f]{40}$ ]] || { echo "copilot.sh : SHA complet attendu : $sha" >&2; exit 2; }
[[ $pr =~ ^[0-9]+$ && $secs =~ ^[0-9]+$ ]] || usage

bot='copilot-pull-request-reviewer[bot]'
# Id de la dernière revue Copilot de <sha>, vide s'il n'en a pas.
review_id() {
  gh api "repos/$repo/pulls/$pr/reviews" --paginate \
    --jq ".[] | select(.user.login == \"$bot\" and .commit_id == \"$sha\") | .id" | tail -n1
}

id="$(review_id)"
if [[ -z $id ]]; then
  pending="$(gh api "repos/$repo/pulls/$pr/requested_reviewers" --jq '.users[].login')"
  if ! grep -qiE '^copilot($|-pull-request-reviewer)' <<<"$pending"; then
    echo "copilot.sh : aucune revue Copilot demandée sur ${sha:0:8}" >&2
    echo '[]'
    exit 0
  fi
  err="$(mktemp)"
  trap 'rm -f "$err"' EXIT
  end=$((SECONDS + secs))
  # une lecture ratée (502, quota) n'est pas encore une revue : réessayer, citer la dernière erreur à l'échéance
  until id="$(review_id 2>"$err")" && [[ -n $id ]]; do
    if ((SECONDS >= end)); then
      echo "copilot.sh : aucune revue Copilot de ${sha:0:8} après ${secs} s $(cat "$err")" >&2
      exit 3
    fi
    sleep "${COPILOT_POLL:-20}"
  done
fi
gh api "repos/$repo/pulls/$pr/comments" --paginate \
  --jq ".[] | select(.pull_request_review_id == $id and .in_reply_to_id == null)
    | {path, line: (.line // .original_line), side, body, url: .html_url}" |
  jq -s .
