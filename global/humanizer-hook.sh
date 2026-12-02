#!/usr/bin/env bash
# PreToolUse Bash : refuse un appel qui publie du texte vers GitHub (PR, issue, commentaire de PR ou d'issue, relecture,
# push forcé, merge)
# si le skill humanizer:humanizer n'est pas passé (par la session ou l'agent humanizer-writer) depuis le dernier
# message tapé par l'utilisateur.
# shortcut: lecture par motif du texte de l'appel ; une commande cachée (variable, alias, eval) n'est pas vue,
#   un corps de texte qui cite un point de publication fait un faux refus. Passer à l'arbre shfmt de main-guard si
#   un cas réel le demande.
#   Un | ; & entre guillemets coupe la commande (option d'écriture après un --jq '…|…' non vue).
# Appelé aussi sur l'outil Skill : il y note le passage par humanizer, par la session ou par l'agent humanizer-writer
# (voir mark_file).
# shortcut: /humanizer:humanizer tapé par l'utilisateur ne compte pas, seul l'outil Skill est lu.
# shortcut: le passage de humanizer-writer n'est connu que par le fichier noté (le transcript principal n'a que
#   l'appel Agent) ; s'il est effacé, refus et l'agent se relance. Lire le transcript de l'agent si ça gêne.
set -uo pipefail

W='(^|[^[:alnum:]_-])'    # début de mot, tirets compris
SP='[[:space:]]'
END='(=|[[:space:]]|$)'   # fin d'une option entière
SHORT="${SP}-[[:alpha:]]*"  # option courte, seule, groupée (-cb) ou collée à sa valeur (-b"x") : suivie de sa lettre
BODY_OPTS="${SP}(--body|--body-file)${END}|${SHORT}[bF]"
EDIT_OPTS="${SP}(--body|--body-file|--title)${END}|${SHORT}[bFt]"
CLOSE_OPTS="${SP}--comment${END}|${SHORT}c"
API_PATH='/(reviews|replies|comments)(/[^/[:space:]"'"'"'?]+)?([?[:space:]"'"'"']|$)'
MERGE_PATH='/pulls/[^/[:space:]]+/merge(-async)?([?[:space:]"'"'"']|$)'  # merge d'une pile par l'API
API_WRITE="${SP}(--field|--raw-field|--input)${END}|${SHORT}[fF]|${SP}(-X|--method)(${SP}+|=)?(POST|PUT)"

# line_is_publication <ligne> : la ligne (continuations déjà jointes) est un point de publication.
line_is_publication() {
  local l="$1"
  [[ "$l" =~ ${W}gh${SP}+pr${SP}+(create|comment|merge)${END} ]] && return 0
  [[ "$l" =~ ${W}gh${SP}+issue${SP}+comment${END} ]] && return 0
  [[ "$l" =~ ${W}gh${SP}+pr${SP}+edit${END} && "$l" =~ $EDIT_OPTS ]] && return 0
  [[ "$l" =~ ${W}gh${SP}+pr${SP}+review${END} && "$l" =~ $BODY_OPTS ]] && return 0
  [[ "$l" =~ ${W}gh${SP}+issue${SP}+(create|edit)${END} && "$l" =~ $BODY_OPTS ]] && return 0
  [[ "$l" =~ ${W}gh${SP}+(pr|issue)${SP}+close${END} && "$l" =~ $CLOSE_OPTS ]] && return 0
  [[ "$l" =~ ${W}gh${SP}+api${END} && "$l" =~ $API_PATH && "$l" =~ $API_WRITE ]] && return 0
  [[ "$l" =~ ${W}gh${SP}+api${END} && "$l" =~ $MERGE_PATH && "$l" =~ $API_WRITE ]] && return 0
  [[ "$l" =~ ${W}git${SP}+(.*${SP})?push${SP}.*--force-with-lease ]] && return 0
  return 1
}

is_publication() {
  local joined="${1//$'\\\n'/ }" line
  while IFS= read -r line; do
    line_is_publication "$line" && return 0
  done <<<"${joined//[|;&]/$'\n'}"  # une commande par ligne : cut -f ou grep -F d'un pipeline ne comptent pas
  return 1
}

has_marker() {
  [[ "$1" =~ '#'${SP}*humanizer:${SP}*(sans\ objet|déjà\ relu) ]]
}

# Claude Code écrit le transcript en différé : un appel Skill fait quelques secondes avant n'y est pas encore. Le hook,
# appelé aussi sur Skill, horodate donc chaque passage dans ce fichier, propre à la session.
# Dossier propre à l'utilisateur (XDG_RUNTIME_DIR en 700) : un /tmp partagé laisserait un autre compte le piéger.
# shortcut: XDG_RUNTIME_DIR s'efface à la déconnexion ; le transcript prend alors le relais pour le skill direct ;
#   le passage de l'agent n'est pas dans le transcript principal, il se refait.
mark_file() { printf '%s/claude-humanizer/%s' "${XDG_RUNTIME_DIR:-$HOME/.cache}" "$1"; }

# recent_passage <transcript> <session> : 0 si la dernière entrée retenue est un passage, ou si le passage noté par
# le hook suit le dernier message tapé ; 3 si le seul passage précède ce message, 1 s'il n'y en a aucun, 2 si jq échoue.
recent_passage() {
  local all last mark=""
  all="$(jq -Rr 'fromjson? | select(type == "object" and .isSidechain != true)
    | if .type == "assistant"
         and any(.message.content[]?; .type == "tool_use" and .name == "Skill"
                 and .input.skill == "humanizer:humanizer")
      then "S"
      elif .type == "user" and (.isMeta != true)
         and ((.origin.kind // "human") == "human") and (.isCompactSummary != true)
         and (.message.content | type == "string" or all(.[]; .type != "tool_result"))
      then "H \(.timestamp // "")"
      else empty end' "$1")" || return 2
  last="${all##*$'\n'}"
  [[ "$last" == "S" ]] && return 0
  [[ -n "$2" && -r "$(mark_file "$2")" ]] && mark="$(<"$(mark_file "$2")")"
  # horodatages ISO 8601 en UTC, même format : l'ordre des chaînes est celui du temps
  [[ "$last" == H\ ?* && -n "$mark" && "$mark" > "${last#H }" ]] && return 0
  [[ -n "$mark" || $'\n'"$all"$'\n' == *$'\nS\n'* ]] && return 3
  return 1
}

# noted_skill_call <entrée> : appel du skill par la session principale ou par l'agent humanizer-writer.
noted_skill_call() {
  jq -e '.tool_input.skill == "humanizer:humanizer"
    and ((.agent_id // "") == "" or .agent_type == "humanizer-writer")' <<<"$1" >/dev/null 2>&1
}

# deny <cause> : 1 aucun passage, 3 passage antérieur au dernier message tapé.
deny() {
  local cause="Texte publié vers GitHub sans aucun passage par le skill humanizer:humanizer dans cette session (consigne « Humanizer » du CLAUDE.md global) : le hook ne voit aucun lancement du skill, ni par la session ni par l'agent humanizer-writer (marque absente ou effacée) ; un humanizer-writer qui juge le texte bon sans lancer le skill ne compte pas. Relance l'agent humanizer-writer en exigeant le passage par le skill, ou à défaut lance le skill humanizer:humanizer toi-même, reprends le texte réécrit, puis relance l'appel."
  [[ "$1" == 3 ]] && cause="Texte publié vers GitHub alors que le dernier passage par humanizer précède le dernier message de l'utilisateur (consigne « Humanizer » du CLAUDE.md global) : ce passage ne compte plus. Repasse le texte par l'agent humanizer-writer (fichier réécrit en place), ou à défaut par le skill humanizer:humanizer, après ce message, reprends le texte réécrit, puis relance l'appel."
  local reason="$cause Marqueurs, en commentaire dans l'appel : « # humanizer: sans objet » si l'appel n'envoie pas de prose (titre fait d'un identifiant, push forcé d'un rebase) ; « # humanizer: déjà relu » si le texte, déjà passé par humanizer, a été approuvé tel quel par l'utilisateur."
  jq -n --arg r "$reason" \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
}

command -v jq >/dev/null 2>&1 || exit 0
input="$(cat)"
session="$(jq -r '.session_id // empty' <<<"$input" 2>/dev/null)"
[[ "$session" =~ ^[[:alnum:]_-]+$ ]] || session=""
if [[ "$(jq -r '.tool_name // empty' <<<"$input" 2>/dev/null)" == "Skill" ]]; then
  # un autre sous-agent ne relit pas le texte de la session principale ; humanizer-writer réécrit le fichier
  # qu'elle lui confie
  if [[ -n "$session" ]] && noted_skill_call "$input"; then
    mkdir -p "$(dirname "$(mark_file "$session")")" &&
      date -u +%Y-%m-%dT%H:%M:%S.%3NZ >"$(mark_file "$session")"
  fi
  exit 0
fi
command_text="$(jq -r '.tool_input.command // empty' <<<"$input" 2>/dev/null)" || exit 0
[[ -n "$command_text" ]] || exit 0
is_publication "$command_text" || exit 0
has_marker "$command_text" && exit 0
transcript="$(jq -r '.transcript_path // empty' <<<"$input" 2>/dev/null)" || exit 0
[[ -n "$transcript" && -r "$transcript" ]] || exit 0
recent_passage "$transcript" "$session"
rc=$?
case $rc in
  1 | 3) deny "$rc" ;;
esac
exit 0
