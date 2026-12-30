# shellcheck shell=bash
# Outils partagés par les tests : bac à sable, assertions, stubs.
# Les variables définies ici sont utilisées par les fichiers test_*.sh.
# shellcheck disable=SC2034

FEATURE_DIR="$REPO_SRC/global/skills/feature"

# Texte sur une ligne : une phrase recoupée à 120 colonnes reste trouvable.
flat() { tr -s '\n ' ' ' <"$1"; }
feature_all() { cat "$FEATURE_DIR"/*.md | tr -s '\n ' ' '; }

# Crée un bac à sable jetable (chemin avec espaces) contenant une copie du repo.
setup_sandbox() {
  # Lancés par un hook git (pre-push), les tests héritent de GIT_DIR : leurs dépôts jetables viseraient le vrai.
  unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_PREFIX GIT_COMMON_DIR CLAUDE_CONFIG_DIR CLAUDE_ENV_FILE
  SANDBOX="$(mktemp -d "${TMPDIR:-/tmp}/claude config test.XXXXXX")"
  SANDBOX="$(cd "$SANDBOX" && pwd -P)"
  export SANDBOX
  # le sous-processus de `cached` (statusline) écrit encore dans le bac : attendre son verrou avant de le supprimer
  trap 'for _ in $(seq 50); do compgen -G "$SANDBOX/cache/claude-statusline/*.lock" >/dev/null || break; sleep 0.1; done
    rm -rf "$SANDBOX"' EXIT
  REPO="$SANDBOX/repo"
  mkdir -p "$REPO" "$SANDBOX/home"
  tar -C "$REPO_SRC" --exclude=./.git --exclude=./graphify-out --exclude=./settings/local.json -cf - . | tar -C "$REPO" -xf -
  REAL_HOME="$HOME"  # lecture seule : plugins installés sur le poste
  export HOME="$SANDBOX/home"
  export CLAUDE_HOME="$HOME/.claude"
  export CALLS_LOG="$SANDBOX/calls.log"
  STUBS="$SANDBOX/stubs"
  CLI="$REPO/bin/claude-config"
}

repo_with_origin() {  # <dossier> <url>
  mkdir -p "$1" && git -C "$1" init -q && git -C "$1" remote add origin "$2"
}

fail() {
  printf 'ÉCHEC : %s\n' "$*" >&2
  exit 1
}

assert_eq() {
  [[ "$1" == "$2" ]] || fail "${3:-valeur} : attendu [$2], obtenu [$1]"
}

# Un fragment coupé par un retour à la ligne (prose Markdown) compte : lignes et retraits repliés en une espace.
assert_contains() {
  [[ "$1" == *"$2"* || "$(tr '\n' ' ' <<<"$1" | tr -s ' ')" == *"$2"* ]] || fail "${3:+$3 : }[$2] absent de : $1"
}

assert_not_contains() {
  [[ "$1" != *"$2"* ]] || fail "${3:+$3 : }[$2] présent dans : $1"
}

# Vérifie qu'une ligne « <statut> <message> » figure dans la sortie (espacement ignoré).
assert_has_line() {
  sed -E 's/^([a-z-]+) +/\1 /' <<<"$1" | grep -qxF -- "$2 $3" || fail "ligne [$2 $3] absente de : $1"
}

assert_symlink_to() {
  [[ -L "$1" ]] || fail "$1 n'est pas un symlink"
  assert_eq "$(readlink "$1")" "$2" "cible de $1"
}

assert_json_eq() {
  assert_eq "$(jq -S . "$1")" "$(jq -S . <<<"$2")" "contenu JSON de $1"
}

count_backups() {
  find "$1" -name '*.bak-*' | wc -l
}

# Empreinte d'une arborescence : chemins, types, cibles de liens et contenus.
snapshot() {
  (cd "$1" && find . -printf '%p|%y|%l|%m\n' | sort && find . -type f -exec md5sum {} + | sort)
}

# Crée un faux exécutable qui journalise son appel dans $CALLS_LOG et sort avec <code_sortie>.
make_stub() {
  local name="$1" code="${2:-0}"
  mkdir -p "$STUBS"
  {
    printf '#!/usr/bin/env bash\n'
    # Le stub doit développer $* et $CALLS_LOG à son exécution, pas ici.
    # shellcheck disable=SC2016
    printf 'printf "%%s\\n" "%s $*" >> "$CALLS_LOG"\n' "$name"
    printf 'exit %s\n' "$code"
  } > "$STUBS/$name"
  chmod +x "$STUBS/$name"
}

# Faux gh : comptes connectés $GH_ACCOUNTS, compte actif $GH_ACTIVE, compte qui voit le dépôt $GH_SEES, comptes non connectés $GH_MISSING,
# autre échec de « gh auth token » $GH_TOKEN_ERROR, échec de « gh api user » $GH_API_USER_ERROR.
make_gh_stub() {
  mkdir -p "$STUBS"
  cat > "$STUBS/gh" <<'STUB'
#!/usr/bin/env bash
printf 'GH_TOKEN=%s gh %s\n' "${GH_TOKEN:-}" "$*" >> "$CALLS_LOG"
case "$1 $2" in
  "auth status") for a in ${GH_ACCOUNTS:-}; do echo "  ✓ Logged in to github.com account $a (keyring)"; done ;;
  "auth token")
    [[ -z "${GH_TOKEN_ERROR:-}" ]] || { echo "$GH_TOKEN_ERROR" >&2; exit 1; }
    [[ " ${GH_MISSING:-} " != *" $4 "* ]] || { echo "no oauth token found for github.com account $4" >&2; exit 1; }
    echo "tok-$4" ;;
  "pr list")
    [[ -z "${GH_SLEEP:-}" ]] || sleep "$GH_SLEEP"
    [[ -z "${GH_STDERR_NOISE:-}" ]] || echo "$GH_STDERR_NOISE" >&2
    [[ -z "${GH_PR_ERROR:-}" ]] || { echo "$GH_PR_ERROR" >&2; exit 1; }
    f="$GH_PR_FIXTURES/$(basename "$PWD")/list-${4//\//-}.json"
    if [[ -f "$f" ]]; then cat "$f"; else echo '[]'; fi ;;
  "pr view")
    [[ -z "${GH_STDERR_NOISE:-}" ]] || echo "$GH_STDERR_NOISE" >&2
    d="$GH_PR_FIXTURES/$(basename "$PWD")"
    if [[ -f "$d/view-$3.json" ]]; then cat "$d/view-$3.json"
    elif [[ -f "$d/view-$3.err" ]]; then cat "$d/view-$3.err" >&2; exit 1
    else echo "GraphQL: Could not resolve to a PullRequest with the number of $3." >&2; exit 1; fi ;;
  "api graphql") printf '%s' "${GH_GRAPHQL:-}" ;;
  "api user")
    [[ -z "${GH_API_USER_ERROR:-}" ]] || { echo "$GH_API_USER_ERROR" >&2; exit 1; }
    echo "${GH_TOKEN#tok-}" ;;
  "api repos/"*) [[ "${GH_TOKEN:-tok-${GH_ACTIVE:-}}" == "tok-${GH_SEES:-}" ]] ;;  # sans jeton : compte actif
esac
STUB
  chmod +x "$STUBS/gh"
}
