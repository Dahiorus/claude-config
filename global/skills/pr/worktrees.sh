#!/usr/bin/env bash
# Ménage des worktrees oubliés : inventaire et classement (règles locales 1 à 4).
# Sortie de `classify` : une ligne TSV par worktree : dépôt, chemin, branche, PR, classe, raison.
set -euo pipefail

WORKTREES_ROOT="${WORKTREES_ROOT:-$HOME/IdeaProjects}"
WORKTREES_NOW="${WORKTREES_NOW:-$(date +%s)}"
WORKTREES_PROC="${WORKTREES_PROC:-/proc}"
SEUIL_VIEUX=$((7 * 86400))

# Un dépôt principal par ligne : un worktree a un fichier .git, pas un dossier.
depots() {
  local dossier
  for dossier in "$WORKTREES_ROOT"/*/; do
    [[ -d "${dossier}.git" ]] && printf '%s\n' "${dossier%/}"
  done
  return 0
}

# TSV chemin, branche|detached, verrouillé 0|1, prunable 0|1 ; le dépôt principal (1er enregistrement) est sauté.
worktrees_of() {
  local champ chemin="" branche="" verrou=0 prunable=0 premier=1
  while IFS= read -r -d '' champ; do
    case "$champ" in
      "worktree "*) chemin="${champ#worktree }" ;;
      "branch refs/heads/"*) branche="${champ#branch refs/heads/}" ;;
      detached) branche=detached ;;
      locked*) verrou=1 ;;
      prunable*) prunable=1 ;;
      "")
        ((premier)) || printf '%s\t%s\t%s\t%s\n' "$chemin" "$branche" "$verrou" "$prunable"
        premier=0 chemin="" branche="" verrou=0 prunable=0 ;;
    esac
  done < <(git -C "$1" worktree list --porcelain -z)
}

# Dossiers courants des processus, lus une fois par classify.
dossiers_courants() {
  readlink "$WORKTREES_PROC"/[0-9]*/cwd 2>/dev/null || true
}

session_ouverte() {  # <chemin> <dossiers courants>
  local cwd
  while IFS= read -r cwd; do
    [[ "$cwd" == "$1" || "$cwd" == "$1/"* ]] && return 0
  done <<<"$2"
  return 1
}

# Règle 4 : dernière entrée du reflog de HEAD à moins de 7 jours. Lue dans le fichier : `git log -g HEAD`
# retombe sur le reflog de la branche quand celui de HEAD manque.
reflog_reason() {
  local fichier ligne epoch age
  fichier="$(git -C "$1" rev-parse --path-format=absolute --git-path logs/HEAD)"
  ligne="$(tail -n 1 "$fichier" 2>/dev/null || true)"
  [[ -n "$ligne" ]] || { echo "reflog absent"; return; }
  ligne="${ligne%%$'\t'*}"   # sans le message
  ligne="${ligne% *}"         # sans le fuseau
  epoch="${ligne##* }"
  age=$((WORKTREES_NOW - epoch))
  ((age >= SEUIL_VIEUX)) || echo "changé il y a $((age / 86400)) jours"
}

# Raison des règles 1 à 4 (la première qui s'applique), vide si aucune.
local_reason() {  # <chemin> <verrouillé 0|1> <dossiers courants>
  if [[ "$2" == 1 ]]; then echo "verrouillé"
  elif [[ -n "$(git -C "$1" status --porcelain)" ]]; then echo "modifié ou fichier non suivi"
  elif session_ouverte "$1" "$3"; then echo "session ouverte"
  else reflog_reason "$1"
  fi
}

classify() {
  local depot chemin branche verrou prunable raison dossiers defaut
  dossiers="$(dossiers_courants)"
  while IFS= read -r depot; do
    while IFS=$'\t' read -r chemin branche verrou prunable; do
      [[ "$prunable" == 0 ]] || continue
      raison="$(local_reason "$chemin" "$verrou" "$dossiers")"
      if [[ -n "$raison" ]]; then
        printf '%s\t%s\t%s\t-\tgardé\t%s\n' "$depot" "$chemin" "$branche" "$raison"
        continue
      fi
      defaut="$(git -C "$depot" symbolic-ref --short refs/remotes/origin/HEAD)"
      printf '%s\t%s\t%s\t-\tgardé\tsans PR ; %s commits absents de main\n' "$depot" "$chemin" "$branche" \
        "$(git -C "$chemin" rev-list --count "$defaut..HEAD")"
    done < <(worktrees_of "$depot")
  done < <(depots)
}

case "${1:-}" in
  classify) classify ;;
  *) echo "usage : worktrees.sh classify" >&2; exit 2 ;;
esac
