#!/usr/bin/env bash
# Appelle task-brief ou review-package de superpowers (subagent-driven-development) en acceptant le dossier de
# suivi comme dernier argument : le nom du fichier s'en déduit, comme le ferait la sortie par défaut du script.
# Usage : sdd.sh task-brief [-C DIR] PLAN N [DOSSIER|FICHIER]
#         sdd.sh review-package [-C DIR] PLAN BASE HEAD [DOSSIER|FICHIER]
set -euo pipefail

cmd=${1:-}
case "$cmd" in
  task-brief | review-package) shift ;;
  *) echo "usage: sdd.sh task-brief|review-package [-C DIR] ARGS… [DOSSIER|FICHIER]" >&2; exit 2 ;;
esac

if [[ -z "${SDD_SCRIPTS:-}" ]]; then
  # Copie de superpowers la plus récente du cache des plugins, quelle que soit sa marketplace.
  SDD_SCRIPTS=$(find "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/cache" -path '*/superpowers/*/skills/subagent-driven-development/scripts' \
    -type d 2>/dev/null | awk -F/ '{ print $(NF-3) "\t" $0 }' | sort -V | tail -n 1 | cut -f2) || true
  [[ -n "$SDD_SCRIPTS" ]] || { echo "sdd.sh : scripts de superpowers introuvables dans le cache des plugins" >&2; exit 2; }
fi

args=("$@")
if [[ "${args[0]:-}" == "-C" ]]; then
  cd "${args[1]:?sdd.sh : -C sans dossier}"
  args=("${args[@]:2}")
fi

last=${args[${#args[@]}-1]:-}
if [[ -d "$last" ]]; then
  if [[ "$cmd" == task-brief && ${#args[@]} -eq 3 ]]; then
    args[2]="$last/task-${args[1]}-brief.md"
  elif [[ "$cmd" == review-package && ${#args[@]} -eq 4 ]]; then
    args[3]="$last/review-$(git rev-parse --short "${args[1]}")..$(git rev-parse --short "${args[2]}").diff"
  fi
elif [[ ( "$cmd" == task-brief && ${#args[@]} -eq 3 && "$last" != *.md ) ||
        ( "$cmd" == review-package && ${#args[@]} -eq 4 && "$last" != *.diff ) ]]; then
  # Sans cette garde, superpowers écrirait le brief dans un fichier portant le nom du dossier.
  echo "sdd.sh : dossier de suivi absent : $last (le créer d'abord)" >&2; exit 2
fi

bash "$SDD_SCRIPTS/$cmd" "${args[@]}"

# La dernière tâche d'un plan s'étend jusqu'à la fin du fichier : on coupe avant la première section de même rang
# ou plus haut qui n'est pas une tâche (« ## Recette »), que l'implémenteur n'a pas à lire.
if [[ "$cmd" == task-brief && ${#args[@]} -eq 3 && -f "${args[2]}" ]]; then
  awk 'NR == 1 { match($0, /^#+/); lvl = RLENGTH }
    /^```/ { fence = !fence }
    !fence && NR > 1 && /^#+[ \t]/ { match($0, /^#+/); if (RLENGTH <= lvl && $0 !~ /^#+[ \t]+Task[ \t]/) exit }
    { print }' "${args[2]}" > "${args[2]}.cut"
  mv "${args[2]}.cut" "${args[2]}"
fi
