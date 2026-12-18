#!/usr/bin/env bash
# Ajoute des commentaires de fichier à une review en brouillon, pour `/pr review` (`review-fichier.md`) : l'API REST
# des reviews ne prend que des commentaires de ligne.
# Usage : fichiers.sh <node_id de la review> <fichiers.json>, tableau JSON [{path, body}]
#   Code non nul dès le premier commentaire refusé, cité sur stderr : la review n'est pas à envoyer.
set -euo pipefail

[[ $# -eq 2 ]] || { echo "usage : fichiers.sh <node_id> <fichiers.json>" >&2; exit 2; }
review="$1" file="$2"
jq -e 'type == "array" and length > 0 and all(.[]; (.path | type == "string") and (.body | type == "string"))' \
  "$file" > /dev/null || { echo "fichiers.sh : tableau [{path, body}] attendu : $file" >&2; exit 2; }

# shellcheck disable=SC2016 # variables GraphQL
query='mutation($review: ID!, $path: String!, $body: String!) {
  addPullRequestReviewThread(input: {pullRequestReviewId: $review, path: $path, body: $body, subjectType: FILE}) {
    thread { id } } }'
n="$(jq length "$file")"
for ((i = 0; i < n; i++)); do
  path="$(jq -r ".[$i].path" "$file")"
  body="$(jq -r ".[$i].body" "$file")"
  id="$(gh api graphql -f query="$query" -f review="$review" -f path="$path" -f body="$body" \
    --jq '.data.addPullRequestReviewThread.thread.id // empty')" || { echo "fichiers.sh : échec sur $path" >&2; exit 1; }
  # fichier hors du diff : GitHub répond sans erreur, avec un fil nul
  [[ -n $id ]] || { echo "fichiers.sh : $path refusé par GitHub (hors du diff ?)" >&2; exit 1; }
done
echo "$n commentaire(s) de fichier ajouté(s)"
