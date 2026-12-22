#!/usr/bin/env bash
# Retire d'une liste JSON de remarques les `suggestion` dont la plage startLine-line ne tient pas au SHA donné,
# et le `startLine` (< 1 ou ≥ line) d'une remarque sans `suggestion`, que GitHub refuserait aussi.
# Usage (dans un dépôt qui contient le SHA) : suggestions.sh <remarques.json> <sha>
# Stdout : la liste JSON corrigée ; stderr : une ligne « <path>:<line> : <raison> » par retrait.
set -euo pipefail

json_file="${1:?remarques.json}"
sha="${2:?sha}"

# hors de l'arbre de la PR ou SHA absent, chaque `git show` échouerait : tout serait retiré en « fichier illisible »
git cat-file -e "$sha^{commit}" 2>/dev/null || {
  echo "suggestions.sh : SHA $sha absent du dépôt courant (lancer dans l'arbre de la PR ; git fetch origin pull/<n°>/head si besoin)" >&2
  exit 1
}

# arrays : le fichier de la review (objet) au lieu de la liste donnerait une erreur jq illisible
json="$(jq -ce arrays "$json_file")" || {
  echo "suggestions.sh : JSON illisible ou pas un tableau : $json_file (attendu : la liste fusionnée, étape 3b)" >&2
  exit 1
}
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT

# remarque sans suggestion : un startLine hors plage est retiré (start_line part aussi sans bloc)
bad='type == "object" and (has("suggestion") | not) and (.startLine | type == "number") and (.startLine < 1 or .startLine >= .line)'
jq -r ".[] | select($bad) | \"\(.path):\(.line) : \(if .startLine < 1 then \"startLine < 1\" else \"startLine ≥ line\" end)\"" <<<"$json" >&2
json="$(jq -c "map(if $bad then del(.startLine) else . end)" <<<"$json")"

while IFS= read -r i; do
  path="$(jq -r ".[$i].path" <<<"$json")"
  line="$(jq -r ".[$i].line" <<<"$json")"
  start="$(jq -r ".[$i].startLine | if type == \"number\" then . else \"\" end" <<<"$json")"
  # sentinelle : $(…) nu retirerait les \n finaux de la suggestion
  sugg="$(jq -j ".[$i].suggestion" <<<"$json"; printf x)"
  sugg="${sugg%x}"

  reason=
  drop='del(.['"$i"'].suggestion)'
  if [[ -z "$start" ]]; then
    reason='startLine absent'
  elif ((start >= line)); then
    reason='startLine ≥ line'
    drop='del(.['"$i"'].suggestion, .['"$i"'].startLine)'
  elif [[ "$sugg" != *$'\n'* ]]; then
    reason="bloc d'une seule ligne"
  elif ! git show "$sha:$path" > "$tmp" 2> /dev/null; then
    reason='fichier illisible au SHA'
  elif ((line > $(awk 'END{print NR}' "$tmp"))); then
    reason='line au-delà du fichier'
  elif [[ "${sugg%%$'\n'*}" != "$(sed -n "${start}p" "$tmp")" ]]; then
    reason='premier bord différent de la ligne startLine'
  elif [[ "${sugg##*$'\n'}" != "$(sed -n "${line}p" "$tmp")" ]]; then
    reason='dernier bord différent de la ligne line'
  fi

  if [[ -n "$reason" ]]; then
    printf '%s:%s : %s\n' "$path" "$line" "$reason" >&2
    json="$(jq -c "$drop" <<<"$json")"
  fi
done < <(jq -r 'to_entries[] | select(.value | type == "object" and has("suggestion")) | .key' <<<"$json")

printf '%s\n' "$json"
