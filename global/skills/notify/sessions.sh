#!/usr/bin/env bash
# Sessions Claude Code vivantes dont le projet correspond à la cible : « nom<TAB>projet<TAB>dossier » par ligne.
# Le nom d'une session est un titre de conversation (« PR 354 fusion ») : le projet se lit dans son dossier.
# Égalité du projet d'abord, sinon inclusion dans un sens ou dans l'autre ; casse, tirets et soulignés ignorés.
set -euo pipefail

cible="${1:?usage : sessions.sh <projet>}"
dir="${NOTIFY_SESSIONS_DIR:-$HOME/.claude/sessions}"
cible="${cible,,}" cible="${cible//[-_]/}"
egal=() inclus=() lus=0

for f in "$dir"/*.json; do
  [[ -e "$f" ]] || continue
  IFS=$'\t' read -r pid nom cwd < <(jq -r '[.pid, (.name // ""), (.cwd // "")] | @tsv' "$f") || continue
  [[ -n "$pid" && -n "$nom" && -n "$cwd" ]] || continue
  lus=$((lus + 1))
  [[ "$pid" != "${CLAUDE_PID:-}" ]] || continue
  kill -0 "$pid" 2>/dev/null || continue
  racine="${cwd%%/.claude/worktrees/*}"
  projet="${racine##*/}"
  parent="${racine%/*}"
  # Worktree frère : <projet>.worktrees/<nom>
  [[ "$parent" == *.worktrees ]] && projet="${parent##*/}" && projet="${projet%.worktrees}"
  p="${projet,,}" p="${p//[-_]/}"
  [[ -n "$p" ]] || continue  # dossier « / » : un projet vide serait inclus dans toute cible
  ligne="$nom"$'\t'"$projet"$'\t'"$cwd"
  if [[ "$p" == "$cible" ]]; then egal+=("$ligne")
  elif [[ "$p" == *"$cible"* || "$cible" == *"$p"* ]]; then inclus+=("$ligne")
  fi
done

# La session courante a toujours son fichier : aucun fichier lisible = format de Claude Code changé.
if ((lus == 0)); then
  echo "sessions.sh : aucun fichier de session lisible (pid, name, cwd) dans $dir, format de Claude Code changé ?" >&2
  exit 2
fi
if ((${#egal[@]})); then printf '%s\n' "${egal[@]}"
elif ((${#inclus[@]})); then printf '%s\n' "${inclus[@]}"
fi
