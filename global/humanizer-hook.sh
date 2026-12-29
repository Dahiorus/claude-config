#!/usr/bin/env bash
# PreToolUse Bash : refuse un appel qui publie du texte vers GitHub (PR, issue, commentaire de PR ou d'issue, relecture,
# push forcé, merge)
# si le skill humanizer:humanizer n'est pas passé (par la session ou l'agent humanizer-writer) depuis le dernier
# message tapé par l'utilisateur (sans message tapé : depuis le début de la session), et si un fichier publié n'a
# pas eu son propre passage.
# shortcut: lecture par motif du texte de l'appel ; une commande cachée (variable, alias, eval) n'est pas vue,
#   un texte hors heredoc (echo "…") qui cite un point de publication fait un faux refus. Passer à l'arbre shfmt de
#   main-guard si un cas réel le demande.
#   Un | ; & entre guillemets coupe la commande (option d'écriture après un --jq '…|…' non vue).
#   Une substitution imbriquée avant un push forcé (git -C $(dirname $(pwd) x) push -f) n'est pas lue en entier : il passe.
# shortcut: un fichier réécrit à la main après son passage passe encore (même chemin) ; une empreinte casserait
#   review.md, qui ajoute la signature après le passage.
# shortcut: chemin avec espace mal lu : refus, le fichier semble non passé. Option collée (`-Ff`) non lue : son
#   fichier n'est pas contrôlé, l'appel passe après un passage quelconque. Claude n'écrit aucune des deux formes.
# Appelé aussi sur l'outil Skill : il y note le passage par humanizer, par la session ou par l'agent humanizer-writer
# (voir mark_file).
# shortcut: /humanizer:humanizer tapé par l'utilisateur ne compte pas, seul l'outil Skill est lu.
# shortcut: le passage de humanizer-writer n'est connu que par le fichier noté (le transcript principal n'a que
#   l'appel Agent) ; s'il est effacé, refus et l'agent se relance. Lire le transcript de l'agent si ça gêne.
set -uo pipefail
LC_COLLATE=C  # ~ doit trier après les chiffres dans les comparaisons de chaînes

W='(^|[^[:alnum:]_-])'    # début de mot, tirets compris
SP='[[:space:]]'
END='(=|[[:space:]]|$)'   # fin d'une option entière
SHORT="${SP}-[[:alpha:]]*"  # option courte, seule, groupée (-cb) ou collée à sa valeur (-b"x") : suivie de sa lettre
BODY_OPTS="${SP}(--body|--body-file)${END}|${SHORT}[bF]"
EDIT_OPTS="${SP}(--body|--body-file|--title)${END}|${SHORT}[bFt]"
CLOSE_OPTS="${SP}--comment${END}|${SHORT}c"
API_PATH='/(reviews|replies|comments)(/[^/[:space:]"'"'"'?]+)?([?)[:space:]"'"'"']|$)'
MERGE_PATH='/pulls/[^/[:space:]]+/merge(-async)?([?)[:space:]"'"'"']|$)'  # merge d'une pile par l'API
API_WRITE="${SP}(--field|--raw-field|--input)${END}|${SHORT}[fF]|${SP}(-X|--method)(${SP}+|=)?(POST|PUT)"
# seules des options séparent git de push : « git stash push -f » ou un message de commit qui cite « push -f » sans git
# n'en sont pas un
# un mot : espaces entre guillemets (user.name="A B") ou dans $(…), `…` et ${…} compris
WORD="(\"\\$\([^)]*\)\"|\\$\([^)]*\)|\"\`[^\`]*\`\"|\`[^\`]*\`|\\$\{[^}]*\}|\"[^\"]*\"|'[^']*'|[^[:space:]])+"
GIT_PUSH="${W}git(${SP}+(-[Cc]|--(git-dir|work-tree|namespace|config-env))${SP}+${WORD}|${SP}+-${WORD})*${SP}+push"
FORCE_OPT="${SP}[\"']?(--force|-[46dnquv]*f|[+][^[:space:]])"  # --force-with-lease compris, options courtes groupées, +<ref>
INLINE_BODY="${SP}--body${END}|${SHORT}b"
STDIN_BODY="${SP}(--body-file|--input|-F)(${SP}+|=)-([)\"]|${SP}|$)"  # - suivi de ) ou " : dans $(…), bash -c "…"
API_INLINE_BODY="${SP}(-f|-F|--field|--raw-field)(${SP}+|=)?[\"']?body=([^@]|@-)"  # body=@- : entrée standard

# inline_body <ligne> : la ligne publie un texte écrit dans la commande (ou lu sur l'entrée standard).
inline_body() {
  local l="$1" u
  [[ "$l" =~ $STDIN_BODY ]] && return 0
  if [[ "$l" =~ ${W}gh${SP}+api${END} ]]; then
    [[ "$l" =~ $API_INLINE_BODY ]]
    return
  fi
  # valeurs entre guillemets vidées : un titre qui cite -b ou --body n'est pas un corps
  # lue aussi sans le guillemet qui ouvre "$(…)" : il s'apparierait avec celui de --body "…"
  # shortcut: du texte avant $(…) dans les guillemets (echo "PR: $(gh … --body "x")") cache encore le corps
  u="$(sed -E "s/\"[^\"]*\"|'[^']*'/''/g" <<<"$l"$'\n'"${l//\"\$(/\$(}")"
  [[ "$u" =~ $INLINE_BODY ]] && return 0
  # le --comment/-c de gh pr review est un type de review, pas un corps
  [[ "$u" =~ ${W}gh${SP}+(pr|issue)${SP}+close${END} && "$u" =~ $CLOSE_OPTS ]]
}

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
  [[ "$l" =~ ${GIT_PUSH}(${SP}.*)?$FORCE_OPT ]] && return 0
  return 1
}

# without_heredoc_bodies <commande> : la commande sans le corps de ses heredocs, du texte qui ne publie rien ; la ligne
# qui ouvre le heredoc reste (gh api --input - <<EOF).
# shortcut: un seul heredoc par ligne est suivi, et un heredoc donné à un shell (bash <<EOF) n'est plus lu ; Claude
#   n'écrit pas ces formes pour publier. Un <<MOT hors heredoc (grep '<<EOF') suivi plus loin d'une ligne MOT cache
#   les lignes entre les deux.
without_heredoc_bodies() {
  local line l delim="" tabs="" body="" re="<<(-?)[[:space:]]*[\"']?([A-Za-z_][A-Za-z0-9_]*)[\"']?"
  while IFS= read -r line; do
    if [[ -n "$delim" ]]; then
      l="$line"
      [[ -n "$tabs" ]] && l="${line#"${line%%[!$'\t']*}"}"  # <<- : tabulations de tête ignorées
      if [[ "$l" == "$delim" ]]; then delim="" body=""; else body+="$line"$'\n'; fi
      continue
    fi
    printf '%s\n' "$line"
    # <<< (chaîne) n'ouvre pas de heredoc : retiré avant la recherche
    [[ "${line//<<</}" =~ $re ]] && delim="${BASH_REMATCH[2]}" tabs="${BASH_REMATCH[1]}"
  done <<<"$1"
  # jamais fermé : le <<MOT n'ouvrait pas de heredoc (chaîne citée, commentaire, (( a << b ))) ; tout reste lu
  [[ -n "$delim" ]] && printf '%s' "$body"
  return 0
}

# publication_lines <commande> : les lignes (continuations jointes) qui sont des points de publication.
publication_lines() {
  local body joined line
  body="$(without_heredoc_bodies "$1")"
  joined="${body//$'\\\n'/ }"
  while IFS= read -r line; do
    line_is_publication "$line" && printf '%s\n' "$line"
  done <<<"${joined//[|;&]/$'\n'}"  # une commande par ligne : cut -f ou grep -F d'un pipeline ne comptent pas
  return 0
}

# resolve_path <chemin> : chemin réel, sans guillemets, ~/ développé, relatif au cwd de l'entrée.
resolve_path() {
  local p="${1//[\"\']/}"
  [[ "$p" == *'$'* || "$p" == *'`'* ]] && { printf '%s\n' "$p"; return; } # rendu tel quel : cause dédiée de deny 4
  [[ "$p" == \~/* ]] && p="$HOME/${p#\~/}"
  [[ "$p" == /* ]] || p="${CWD:-$PWD}/$p"
  realpath -m -- "$p"
}

# published_files <ligne> : chemins réels des fichiers que la ligne envoie (valeur de --body-file, --input, -F de
# gh pr|issue, --body-file=, --input=, ou après =@). La valeur - (entrée standard) est laissée à un autre contrôle.
published_files() {
  local -a w
  local i v gh_text=0
  read -ra w <<<"$1"
  [[ "$1" =~ ${W}gh${SP}+(pr|issue)${END} ]] && gh_text=1
  for i in "${!w[@]}"; do
    v=""
    case "${w[i]}" in
      --body-file | --input) v="${w[i + 1]:-}" ;;
      -F) ((gh_text)) && v="${w[i + 1]:-}" ;;
      --body-file=* | --input=*) v="${w[i]#*=}" ;;
      *=@*) v="${w[i]#*=@}" ;;
    esac
    # shortcut: fin de $(…) collée au chemin ; un nom qui finit par ) n'est lu entier qu'entre apostrophes
    while [[ "$v" == *[\)\"] ]]; do v="${v%?}"; done
    [[ -n "$v" && "$v" != - ]] && resolve_path "$v"
  done
  return 0
}

# file_passed <session> <borne> <chemin réel> : 0 si la marque a ce chemin avec un horodatage postérieur à la borne.
file_passed() {
  local ts p
  [[ -n "$1" && -r "$(mark_file "$1")" ]] || return 1
  while read -r ts p; do
    [[ "$p" == "$3" && "$ts" > "$2" ]] && return 0
  done <"$(mark_file "$1")"
  return 1
}

has_marker() {
  [[ "$1" =~ '#'${SP}*humanizer:${SP}*(sans\ objet|déjà\ relu) ]]
}

# Claude Code écrit le transcript en différé : un appel Skill fait quelques secondes avant n'y est pas encore. Le hook,
# appelé aussi sur Skill, horodate donc chaque passage dans ce fichier, propre à la session.
# Dossier propre à l'utilisateur (XDG_RUNTIME_DIR en 700) : un /tmp partagé laisserait un autre compte le piéger.
# shortcut: XDG_RUNTIME_DIR s'efface à la déconnexion ; le transcript prend alors le relais pour le skill direct ;
#   le passage de l'agent n'est pas dans le transcript principal, il se refait. Un fichier publié est refusé
#   jusqu'à son passage suivant, qui recrée la marque.
# Une ligne par passage : horodatage, puis chemin réel du fichier passé s'il y en a un.
mark_file() { printf '%s/claude-humanizer/%s' "${XDG_RUNTIME_DIR:-$HOME/.cache}" "$1"; }

# last_mark <session> : horodatage du dernier passage noté par le hook, rien si marque absente ou session vide.
last_mark() {
  local l
  [[ -n "$1" && -r "$(mark_file "$1")" ]] || return 0
  l="$(tail -n 1 "$(mark_file "$1")")"
  printf '%s\n' "${l%% *}"
}

# passed_files <args> : chemins réels (un par ligne) des fichiers ordinaires cités dans les args du skill.
# shortcut: mots séparés par tout blanc, un chemin avec espace n'est pas lu ; à revoir si un cas réel le demande.
passed_files() {
  local w
  while IFS= read -r w; do
    [[ "$w" =~ ^[A-Za-z_][A-Za-z0-9_-]*= ]] && w="${w#*=}"
    while [[ "$w" =~ ^[\`\"\'\(] ]]; do w="${w#?}"; done
    [[ "$w" == /* || "$w" == \~/* ]] || continue
    while [[ "$w" =~ [.,:\;\)\`\"\']$ ]]; do w="${w%?}"; done
    w="$(resolve_path "$w")"
    [[ -f "$w" ]] && printf '%s\n' "$w"
  done < <(tr -s '[:space:]' '\n' <<<"$1")
}

# note_passage <session> <args> : ajoute à la marque une ligne par fichier passé, ou l'horodatage seul.
note_passage() {
  local ts f
  ts="$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)"
  # Sans fichier, <<< donne une ligne vide : horodatage seul.
  while IFS= read -r f; do printf '%s%s\n' "$ts" "${f:+ $f}"; done <<<"$(passed_files "$2")" >>"$(mark_file "$1")"
}

# recent_passage <transcript> <session> : 0 si la dernière entrée retenue est un passage, ou si le passage noté par
# le hook suit le dernier message tapé ou s'il n'y a aucun message tapé ; 3 si le seul passage
# précède ce message, 1 s'il n'y a aucun passage, 2 si jq échoue.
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
      elif .type == "attachment" and .attachment.type == "queued_command"
         and .attachment.commandMode == "prompt" and .attachment.origin.kind == "human"
      then "H \(.timestamp // "")"
      else empty end' "$1")" || return 2
  last="${all##*$'\n'}"
  # borne des fichiers : dernier message tapé ; ~ (après tout chiffre) s'il n'a pas d'horodatage
  BOUND="$(grep '^H ' <<<"$all" | tail -n 1)"
  [[ -n "$BOUND" ]] && { BOUND="${BOUND#H }"; BOUND="${BOUND:-"~"}"; }
  [[ "$last" == "S" ]] && return 0
  mark="$(last_mark "$2")"
  # horodatages ISO 8601 en UTC, même format : l'ordre des chaînes est celui du temps
  [[ "$last" == H\ ?* && -n "$mark" && "$mark" > "${last#H }" ]] && return 0
  # session lancée par une autre session : aucun message tapé, tout passage noté compte
  [[ -z "$all" && -n "$mark" ]] && return 0
  [[ -n "$mark" || $'\n'"$all"$'\n' == *$'\nS\n'* ]] && return 3
  return 1
}

# noted_skill_call <entrée> : appel du skill par la session principale ou par l'agent humanizer-writer.
noted_skill_call() {
  jq -e '.tool_input.skill == "humanizer:humanizer"
    and ((.agent_id // "") == "" or .agent_type == "humanizer-writer")' <<<"$1" >/dev/null 2>&1
}

# deny <cause> [fichier(s)] : 1 aucun passage, 3 passage antérieur au dernier message tapé, 4 fichier sans passage
# (chemin fait d'une variable ou d'une substitution : cause dédiée), 5 corps écrit dans la commande.
deny() {
  local cause="Texte publié vers GitHub sans aucun passage par le skill humanizer:humanizer dans cette session (consigne « Humanizer » du CLAUDE.md global) : le hook ne voit aucun lancement du skill, ni par la session ni par l'agent humanizer-writer (marque absente ou effacée) ; un humanizer-writer qui juge le texte bon sans lancer le skill ne compte pas. Relance l'agent humanizer-writer en exigeant le passage par le skill, ou à défaut lance le skill humanizer:humanizer toi-même, reprends le texte réécrit, puis relance l'appel."
  [[ "$1" == 3 ]] && cause="Texte publié vers GitHub alors que le dernier passage par humanizer précède le dernier message de l'utilisateur (consigne « Humanizer » du CLAUDE.md global) : ce passage ne compte plus. Repasse le texte par l'agent humanizer-writer (fichier réécrit en place), ou à défaut par le skill humanizer:humanizer, après ce message, reprends le texte réécrit, puis relance l'appel."
  [[ "$1" == 4 ]] && cause="Texte publié vers GitHub depuis un fichier qui n'a pas eu son propre passage humanizer depuis le dernier message de l'utilisateur : $2 (consigne « Humanizer » du CLAUDE.md global). Un passage sur un autre fichier, ou un passage sans fichier, ne le couvre pas. Confie ce fichier à l'agent humanizer-writer, ou à défaut lance le skill humanizer:humanizer avec son chemin absolu en args, puis relance l'appel."
  [[ "$1" == 4 && "$2" == *[\$\`]* ]] && cause="Texte publié vers GitHub depuis un chemin fait d'une variable ou d'une substitution du shell : $2 (consigne « Humanizer » du CLAUDE.md global). Le hook lit la commande avant le shell et ne sait pas quel fichier part. Écris le chemin absolu en clair, celui que humanizer a réécrit, puis relance l'appel."
  [[ "$1" == 5 ]] && cause="Texte publié vers GitHub écrit dans la commande elle-même (--body, -b, --comment, body=…, entrée standard) : la garde ne peut pas savoir s'il est passé par humanizer (consigne « Humanizer » du CLAUDE.md global). Écris-le dans un fichier, confie ce fichier à l'agent humanizer-writer, puis publie-le par --body-file, --input ou -F body=@<fichier>."
  # 1 et 3 : fichiers publiés nommés, le JSON d'une review plutôt que les .md qui le composent ; un chemin fait
  # d'une variable reçoit d'abord sa cause dédiée (4), humanizer-writer ne saurait pas le résoudre
  [[ "$1" != 4 && -n "${2:-}" ]] && cause+=" Fichier publié à confier à l'agent humanizer-writer : $2."
  local reason="$cause Marqueurs, en commentaire dans l'appel : « # humanizer: sans objet » si l'appel n'envoie pas de prose (titre fait d'un identifiant, push forcé d'un rebase) ; « # humanizer: déjà relu » si le texte, déjà passé par humanizer, a été approuvé tel quel par l'utilisateur, ou si le message du commit à merger n'a pas changé depuis son passage."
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
      note_passage "$session" "$(jq -r '.tool_input.args // empty' <<<"$input")"
  fi
  exit 0
fi
command_text="$(jq -r '.tool_input.command // empty' <<<"$input" 2>/dev/null)" || exit 0
[[ -n "$command_text" ]] || exit 0
CWD="$(jq -r '.cwd // empty' <<<"$input" 2>/dev/null)"
pubs="$(publication_lines "$command_text")"
[[ -n "$pubs" ]] || exit 0
has_marker "$command_text" && exit 0
while IFS= read -r line; do
  inline_body "$line" && deny 5 && exit 0
done <<<"$pubs"
transcript="$(jq -r '.transcript_path // empty' <<<"$input" 2>/dev/null)" || exit 0
[[ -n "$transcript" && -r "$transcript" ]] || exit 0
recent_passage "$transcript" "$session"
rc=$?
case $rc in
  1 | 3)
    files="$(while IFS= read -r line; do published_files "$line"; done <<<"$pubs")"
    var="$(grep -m 1 '[$`]' <<<"$files")"
    [[ -n "$var" ]] && deny 4 "$var" && exit 0
    deny "$rc" "$(paste -sd ' ' <<<"$files")"
    ;;
  0)
    while IFS= read -r line; do
      while IFS= read -r f; do
        ! file_passed "$session" "$BOUND" "$f" && deny 4 "$f" && exit 0
      done < <(published_files "$line")
    done <<<"$pubs"
    ;;
esac
exit 0
