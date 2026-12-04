#!/usr/bin/env bash
# Ménage des worktrees oubliés : inventaire, classement (règles 1 à 10), retrait, purge et rapport.
# Sortie de `classify` : une ligne TSV par worktree : dépôt, chemin, branche, PR, classe, raison.
# `run` : verrou, ménage, rapport sur la sortie et dans $WORKTREES_STATE/report.shown.
# `session-start` (hook SessionStart) : montre le rapport en attente, lance `background` au plus une fois par 24 h.
set -euo pipefail
shopt -s extglob

WORKTREES_ROOT="${WORKTREES_ROOT:-$HOME/IdeaProjects}"
WORKTREES_STATE="${WORKTREES_STATE:-${XDG_STATE_HOME:-$HOME/.local/state}/claude-config/worktrees}"
WORKTREES_NOW="${WORKTREES_NOW:-$(date +%s)}"
WORKTREES_PROC="${WORKTREES_PROC:-/proc}"
WORKTREES_PROFILE="${WORKTREES_PROFILE:-$HOME/.claude/profile.sh}"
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
# retombe sur le reflog de la branche quand celui de HEAD manque. Reflog vide (`git gc`) : date du commit de HEAD.
reflog_reason() {
  local fichier ligne epoch age
  fichier="$(git -C "$1" rev-parse --path-format=absolute --git-path logs/HEAD)"
  ligne="$(tail -n 1 "$fichier" 2>/dev/null || true)"
  if [[ -n "$ligne" ]]; then
    ligne="${ligne%%$'\t'*}"   # sans le message
    ligne="${ligne% *}"         # sans le fuseau
    epoch="${ligne##* }"
  else
    epoch="$(git -C "$1" log -1 --format=%ct HEAD)"
  fi
  age=$((WORKTREES_NOW - epoch))
  ((age >= SEUIL_VIEUX)) || echo "changé il y a $((age / 86400)) jours"
}

# Worktree de relecture : son reflog ne fait que suivre la PR (création, checkout, pull en avance rapide,
# reset sur HEAD), aucun commit n'y a été écrit. Reflog vide ou absent : non.
relecture() {  # <chemin>
  local fichier msg
  fichier="$(git -C "$1" rev-parse --path-format=absolute --git-path logs/HEAD)"
  [[ -s "$fichier" ]] || return 1
  while IFS=$'\t' read -r _ msg; do
    [[ -z "$msg" || "$msg" == "checkout: "* || "$msg" == "reset: moving to HEAD" \
      || "$msg" =~ ^pull.*:\ Fast-forward$ ]] || return 1
  done <"$fichier"
}

# Un worktree retiré emporterait les worktrees rangés sous lui (dossier ignoré, invisible à `git status`).
contient() {  # <chemin> <candidats TSV>... : raison si un autre worktree est sous <chemin>
  local c
  for c in "${@:2}"; do
    [[ "${c%%$'\t'*}" == "$1/"* ]] && { echo "contient le worktree ${c%%$'\t'*}"; return; }
  done
  return 0
}

# Raison des règles 1 à 4 (la première qui s'applique), vide si aucune.
local_reason() {  # <chemin> <verrouillé 0|1> <dossiers courants>
  local etat
  if [[ "$2" == 1 ]]; then echo "verrouillé"
  elif ! etat="$(git -C "$1" status --porcelain --untracked-files=normal 2>/dev/null)"; then echo "git status en échec"
  elif [[ -n "$etat" ]]; then echo "modifié ou fichier non suivi"
  elif session_ouverte "$1" "$3"; then echo "session ouverte"
  else reflog_reason "$1"
  fi
}

# PR associée : JSON {number,state,baseRefName,headRefOid,mergedAt} sur la sortie, vide si aucune PR.
# Code 2 : gh en échec, la première ligne de l'erreur est sur la sortie.
pr_of() {  # <dépôt> <chemin> <branche|detached>
  local depot="$1" chemin="$2" branche="$3" champs=number,state,baseRefName,headRefOid,mergedAt out
  if [[ "$branche" != detached ]]; then
    out="$(cd "$depot" && gh pr list --head "$branche" --state all --limit 1 --json "$champs" 2>"$ERR_FILE")" \
      || { head -n 1 "$ERR_FILE"; return 2; }
    jq -c '.[0] // empty' <<<"$out"
  elif [[ "$chemin" =~ ^"$depot".worktrees/pr-([0-9]+)$ ]]; then
    out="$(cd "$depot" && gh pr view "${BASH_REMATCH[1]}" --json "$champs" 2>"$ERR_FILE")" || {
      grep -q 'Could not resolve to a PullRequest' "$ERR_FILE" && return 0
      head -n 1 "$ERR_FILE"; return 2
    }
    jq -c . <<<"$out"
  fi
}

# Commits au-dessus du dernier commit publié : tous fixup!/amend!/squash! d'un commit de son historique.
# shortcut: 100 commits locaux et 500 sujets d'historique au plus, à monter si un cas réel les dépasse.
retouches() {  # <chemin> <oids publiés>
  local c s t sujets base="" cibles=() re='^((fixup|amend|squash)! )+(.*)$'
  while read -r c s; do
    if grep -qxF "$c" <<<"$2"; then base="$c"; break; fi
    [[ "$s" =~ $re ]] || return 1
    cibles+=("${BASH_REMATCH[3]}")
  done < <(git -C "$1" log --format='%H %s' -n 100 HEAD)
  sujets="$(git -C "$1" log --format=%s -n 500 "$base" 2>/dev/null)" || return 1   # aucun commit publié
  for t in "${cibles[@]}"; do grep -qxF -- "$t" <<<"$sujets" || return 1; done
}

# Base d'une PR elle-même mergée, de proche en proche, jusqu'à la branche par défaut (5 niveaux au plus).
# Tout échec (gh, réseau, PR ouverte ou fermée) rend 1 : le worktree reste gardé.
base_mergee() {  # <dépôt> <base> <défaut>
  local b="$2" out _
  for _ in 1 2 3 4 5; do
    out="$(cd "$1" && gh pr list --head "$b" --state all --limit 1 --json state,baseRefName 2>/dev/null)" || return 1
    [[ "$(jq -r '.[0].state // empty' <<<"$out")" == MERGED ]] || return 1
    b="$(jq -r '.[0].baseRefName' <<<"$out")"
    [[ "$b" == "$3" ]] && return 0
  done
  return 1
}

# HEAD publié : ancienne tête (push forcé) ou commit de la PR, ou dans une branche de l'origine encore à ce SHA.
# Tout échec (gh, réseau) rend 1 : le worktree reste gardé.
publie() {  # <dépôt> <chemin> <n° de PR>
  # shellcheck disable=SC2016  # variables GraphQL, pas shell
  local h b oids q='query($owner: String!, $repo: String!, $n: Int!) { repository(owner: $owner, name: $repo) {
    pullRequest(number: $n) { commits(first: 250) { nodes { commit { oid } } }
      timelineItems(first: 100, itemTypes: [HEAD_REF_FORCE_PUSHED_EVENT]) {
        nodes { ... on HeadRefForcePushedEvent { beforeCommit { oid } afterCommit { oid } } } } } } }'
  h="$(git -C "$2" rev-parse HEAD)"
  oids="$(cd "$1" && gh api graphql -F owner='{owner}' -F repo='{repo}' -F n="$3" -f query="$q" --jq '.data.repository
    .pullRequest | (.commits.nodes[].commit.oid), (.timelineItems.nodes[] | .beforeCommit.oid, .afterCommit.oid)' \
    2>/dev/null)" || oids=""
  grep -qxF "$h" <<<"$oids" && return 0
  retouches "$2" "$oids" && return 0
  while read -r b; do
    [[ "$b" == HEAD ]] && continue
    [[ "$(git -C "$1" ls-remote origin "refs/heads/$b" 2>/dev/null | cut -f1)" \
      == "$(git -C "$1" rev-parse "refs/remotes/origin/$b")" ]] && return 0
  done < <(git -C "$1" for-each-ref --contains "$h" --format='%(refname:lstrip=3)' refs/remotes/origin/)
  return 1
}

# Règles 6 à 10 : classe et raison, séparées par une tabulation.
pr_reason() {  # <dépôt> <défaut> <chemin> <pr json> <relecture 0|1>
  local depot="$1" defaut="$2" chemin="$3" n state base oid merge
  IFS=$'\t' read -r n state base oid merge < <(jq -r \
    '[.number, .state, .baseRefName, .headRefOid, .mergedAt // "-"] | @tsv' <<<"$4")
  if [[ "$state" == OPEN ]]; then printf 'gardé\tPR ouverte\n'; return; fi
  if [[ "$state" != MERGED ]]; then printf 'gardé\tPR fermée\n'; return; fi
  if [[ "$base" != "${defaut#origin/}" ]] && ! base_mergee "$depot" "$base" "${defaut#origin/}"; then
    printf 'gardé\tmergée sur %s\n' "$base"; return
  fi
  if ! git -C "$chemin" cat-file -e "$oid^{commit}" 2>/dev/null; then
    git -C "$depot" fetch --quiet origin "pull/$n/head" 2>/dev/null || true
    git -C "$chemin" cat-file -e "$oid^{commit}" 2>/dev/null \
      || { printf 'gardé\ttête de la PR #%s introuvable\n' "$n"; return; }
  fi
  if [[ "$(git -C "$chemin" rev-parse 'HEAD^{tree}')" == "$(git -C "$chemin" rev-parse "$oid^{tree}")" ]] \
    || git -C "$chemin" merge-base --is-ancestor HEAD "$oid" \
    || [[ "$(git -C "$chemin" merge-tree --write-tree "$oid" HEAD 2>/dev/null)" \
      == "$(git -C "$chemin" rev-parse "$oid^{tree}")" ]] \
    || [[ "$5" == 1 ]] || publie "$depot" "$chemin" "$n"; then  # rien de local, relecture ou publié ; sinon gardé
    printf 'oublié\tPR #%s mergée le %s\n' "$n" "${merge:0:10}"
  else
    printf 'gardé\tcontenu différent de la PR #%s\n' "$n"
  fi
}

# Classe les worktrees d'un dépôt ; en cas d'erreur de dépôt, une seule ligne « non classé ».
classify_depot() {  # <dépôt> <dossiers courants>
  local depot="$1" dossiers="$2" chemin branche verrou prunable raison defaut compte jeton pr rc rel delai n classe
  local sortie="" candidats=()
  while IFS=$'\t' read -r chemin branche verrou prunable; do
    [[ "$prunable" == 0 ]] && candidats+=("$chemin"$'\t'"$branche"$'\t'"$verrou")
  done < <(worktrees_of "$depot")
  ((${#candidats[@]})) || return 0
  defaut="$(git -C "$depot" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null)" \
    || { printf '%s\t-\t-\t-\tnon classé\torigin/HEAD absent\n' "$depot"; return 0; }
  rc=0; compte="$(bash "$WORKTREES_PROFILE" account "$depot" 2>"$ERR_FILE")" || rc=$?
  if ((rc)); then printf '%s\t-\t-\t-\tnon classé\tprofil : %s\n' "$depot" "$(head -n 1 "$ERR_FILE")"; return 0; fi
  # Jeton exporté, jamais en argument (lisible par ps) : compte du profil, sinon compte actif.
  unset GH_TOKEN
  if [[ -n "$compte" ]]; then
    jeton="$(gh auth token -u "$compte" 2>/dev/null)" \
      || { printf '%s\t-\t-\t-\tnon classé\tcompte gh %s non connecté\n' "$depot" "$compte"; return 0; }
    export GH_TOKEN="$jeton"
  fi
  for chemin in "${candidats[@]}"; do
    IFS=$'\t' read -r chemin branche verrou <<<"$chemin"
    raison="$(contient "$chemin" "${candidats[@]}")"
    [[ -n "$raison" ]] || raison="$(local_reason "$chemin" "$verrou" "$dossiers")"
    rel=0; relecture "$chemin" && rel=1
    delai=""   # relecture récente : le délai de 7 jours ne compte que si la PR n'est pas mergée
    if [[ "$raison" == "changé il y a "* ]] && ((rel)); then delai="$raison"; raison=""; fi
    if [[ -n "$raison" ]]; then
      sortie+="$(printf '%s\t%s\t%s\t-\tgardé\t%s' "$depot" "$chemin" "$branche" "$raison")"$'\n'
      continue
    fi
    rc=0; pr="$(pr_of "$depot" "$chemin" "$branche")" || rc=$?
    if ((rc)); then printf '%s\t-\t-\t-\tnon classé\tgh : %s\n' "$depot" "$pr"; return 0; fi
    if [[ -z "$pr" ]]; then
      n=-; classe="gardé"$'\t'"sans PR ; $(git -C "$chemin" rev-list --count "$defaut..HEAD") commits absents de main"
    else
      n="$(jq -r .number <<<"$pr")"; classe="$(pr_reason "$depot" "$defaut" "$chemin" "$pr" "$rel")"
    fi
    [[ -n "$delai" && "$classe" != oublié* ]] && classe="gardé"$'\t'"$delai"
    sortie+="$(printf '%s\t%s\t%s\t%s\t%s' "$depot" "$chemin" "$branche" "$n" "$classe")"$'\n'
  done
  printf '%s' "$sortie"
}

classify() {
  local depot dossiers
  dossiers="$(dossiers_courants)"
  ERR_FILE="$(mktemp)"
  trap 'rm -f "$ERR_FILE"' EXIT
  while IFS= read -r depot; do
    classify_depot "$depot" "$dossiers" || true
  done < <(depots)
}

# Retire les oubliés, purge les worktrees dont le dossier a disparu, rend le rapport.
menage() {
  local tsv depot chemin branche pr classe raison err nom r=0 p=0 f=0 retires="" refus="" non_classes="" gardes=""
  tsv="$(classify)"
  while IFS=$'\t' read -r depot chemin branche pr classe raison; do
    [[ -n "$depot" ]] || continue
    nom="$(basename "$depot")"
    case "$classe" in
      oublié)
        if err="$(git -C "$depot" worktree remove "$chemin" 2>&1)"; then
          r=$((r + 1)); retires+="Retiré : $nom $chemin ($raison)"$'\n'
        else
          f=$((f + 1)); refus+="Refus : $nom $chemin : $(head -n 1 <<<"$err")"$'\n'
        fi ;;
      "non classé") non_classes+="Non classé : $nom : $raison"$'\n' ;;
      *) gardes+="${raison//+([0-9])/N}"$'\n' ;;
    esac
  done <<<"$tsv"
  while IFS= read -r depot; do
    p=$((p + $(git -C "$depot" worktree prune -v 2>&1 | wc -l)))
  done < <(depots)
  if ((r + p + f)); then echo "Ménage des worktrees : $r retiré(s), $p purgé(s), $f refus."
  else echo "Aucun worktree oublié."; fi
  printf '%s%s%s' "$retires" "$refus" "$non_classes"
  [[ -z "$gardes" ]] || { echo "Gardés :"; printf '%s' "$gardes" | sort | uniq -c | sed -E 's/^ *([0-9]+) /  \1 /'; }
}

run() {
  local rapport
  mkdir -p "$WORKTREES_STATE"
  exec 9>>"$WORKTREES_STATE/last-run"
  flock -w 300 9 || { echo "verrou du ménage non obtenu" >&2; exit 1; }   # sous le plafond de 580 s de l'outil Bash
  echo "$WORKTREES_NOW" > "$WORKTREES_STATE/last-run"
  rapport="$(menage)"
  printf '%s\n' "$rapport" > "$WORKTREES_STATE/report.shown"
  rm -f "$WORKTREES_STATE/report"
  printf '%s\n' "$rapport"
}

# Ménage détaché : le verrou est tenu pendant tout le ménage, le rapport n'apparaît qu'une fois complet.
background() {
  mkdir -p "$WORKTREES_STATE"
  exec 9>>"$WORKTREES_STATE/last-run"
  flock -w 600 9 || exit 1
  menage > "$WORKTREES_STATE/report.tmp"
  mv "$WORKTREES_STATE/report.tmp" "$WORKTREES_STATE/report"
}

# Rend toujours 0 : un hook en échec gênerait l'ouverture de la session.
session_start() {
  local rapport derniere
  if [[ -f "$WORKTREES_STATE/report" ]]; then
    rapport="$(cat "$WORKTREES_STATE/report")"
    mv "$WORKTREES_STATE/report" "$WORKTREES_STATE/report.shown"
    [[ "$rapport" == "Aucun worktree oublié."* && "$rapport" != *"Non classé : "* ]] || jq -n --arg m "$rapport" '{systemMessage: $m}'
  fi
  mkdir -p "$WORKTREES_STATE"
  exec 9>>"$WORKTREES_STATE/last-run"
  flock -n 9 || return 0
  derniere="$(cat "$WORKTREES_STATE/last-run")"
  [[ "$derniere" =~ ^[0-9]+$ ]] || derniere=0
  ((WORKTREES_NOW - derniere >= 86400)) || return 0
  echo "$WORKTREES_NOW" > "$WORKTREES_STATE/last-run"
  # 9>&- : le ménage détaché ne doit pas hériter du verrou qu'il va demander
  # WORKTREES_SPAWN est une seule commande (son chemin peut contenir une espace)
  "${WORKTREES_SPAWN:-setsid}" bash "$0" background </dev/null >/dev/null 2>&1 9>&- &
}

case "${1:-}" in
  classify) classify ;;
  run) run ;;
  background) background ;;
  session-start) session_start || true ;;
  *) echo "usage : worktrees.sh classify|run|session-start|background" >&2; exit 2 ;;
esac
