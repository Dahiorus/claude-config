#!/usr/bin/env bash
# Publie le commentaire de criticité de pr-risk, ou met à jour le sien s'il existe : jamais de doublon.
# Usage : publish.sh <N> <owner/repo> <fichier>. Le fichier commence par <!-- pr-risk -->, qui sert à le retrouver.
# Script plutôt que bloc à recopier : recopié, le bloc perdait son marqueur humanizer et le hook le refusait.
set -euo pipefail

(($# == 3)) || { echo "usage : publish.sh <N> <owner/repo> <fichier>" >&2; exit 2; }
n=$1 repo=$2 f=$3
[[ $n =~ ^[0-9]+$ && $repo =~ ^[^/]+/[^/]+$ ]] || { echo "pr-risk: n° ou dépôt invalide : $n $repo" >&2; exit 2; }
[[ "$(head -1 "$f" 2>/dev/null)" == "<!-- pr-risk -->" ]] ||
  { echo "pr-risk: $f absent, vide ou sans <!-- pr-risk --> en tête (Write échoué ?)" >&2; exit 1; }
# /pr approvals lit son objectif dans ce marqueur : sans lui, il retomberait sur 2 en silence.
grep -qxE '<!-- pr-risk-humains: [0-2] -->' "$f" ||
  { echo "pr-risk: $f sans ligne <!-- pr-risk-humains: <0|1|2> -->" >&2; exit 1; }

# Jeton absent ou d'un autre compte : la recherche ne trouverait pas le commentaire et en publierait un second.
bash "${PR_RISK_PROFILE:-$HOME/.claude/profile.sh}" require-token
# Règle « GitHub signature » du harnais : le fork de pr-risk ne la reçoit pas (injectée au SessionStart), on signe ici.
# shortcut: l'option github_signature du plugin n'arrive qu'aux hooks, à lire dans les réglages si on la renseigne.
if [[ "${CLAUDE_PROFILE:-}" == vidal ]]; then
  module="${HARNAIS_DIR:-$HOME/.claude/plugins/marketplaces/harnais}/plugins/harnais/hooks/signature.mjs"
  sig=$(node --input-type=module -e 'process.stdout.write((await import(process.argv[1])).signature())' "$module") &&
    [[ -n "$sig" ]] || { echo "pr-risk: signature du harnais introuvable : $module" >&2; exit 1; }
  body=$(<"$f")
  [[ "${body##*$'\n'}" == "$sig" ]] || printf '%s\n\n%s\n' "$body" "$sig" > "$f"
fi
me=$(gh api user --jq .login)
id=$(gh api "repos/$repo/issues/$n/comments" --paginate \
  --jq ".[] | select(.user.login == \"$me\" and (.body | startswith(\"<!-- pr-risk -->\"))) | .id" | awk 'NR == 1')
if [[ -n "$id" ]]; then
  gh api -X PATCH "repos/$repo/issues/comments/$id" -F body=@"$f" --jq .html_url
else
  gh pr comment "$n" -R "$repo" --body-file "$f"
fi
