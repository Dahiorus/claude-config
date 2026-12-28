# shellcheck shell=bash
# Tests de global/skills/notify/sessions.sh : sessions vivantes dont le projet correspond à la cible.
NOTIFY_SCRIPT="$REPO_SRC/global/skills/notify/sessions.sh"

notify_session() {  # <pid> <nom> <cwd> : fichier de session comme Claude Code l'écrit
  printf '{"pid":%s,"name":"%s","nameSource":"auto","cwd":"%s"}\n' "$1" "$2" "$3" \
    > "$NOTIFY_SESSIONS_DIR/$1.json"
}

notify_env() {
  export NOTIFY_SESSIONS_DIR="$SANDBOX/sessions" CLAUDE_PID=1
  mkdir -p "$NOTIFY_SESSIONS_DIR"
  # pids vivants le temps du test ; pas de trap EXIT, qui remplacerait le nettoyage du bac à sable
  sleep 30 >/dev/null 2>&1 & VIVANT1=$!
  sleep 30 >/dev/null 2>&1 & VIVANT2=$!
  sleep 30 >/dev/null 2>&1 & VIVANT3=$!
  sleep 30 >/dev/null 2>&1 & VIVANT4=$!
}

test_notify_trouve_le_projet_par_le_dossier_et_non_par_le_titre() {
  notify_env
  notify_session "$VIVANT1" "Analyse de leçon" "/home/u/IdeaProjects/claude-config"
  notify_session "$VIVANT2" "PR 354 fusion" "/home/u/IdeaProjects/GECCO"
  notify_session "$VIVANT3" "Commentaires de la PR 423" "/home/u/IdeaProjects/renoshield/.claude/worktrees/agent-a00b"
  notify_session "$VIVANT4" "Correctif pr" "/home/u/IdeaProjects/claude-config.worktrees/fix-pr"
  assert_eq "$(bash "$NOTIFY_SCRIPT" claude-config | cut -f1 | sort | paste -sd'|')" "Analyse de leçon|Correctif pr"
  assert_eq "$(bash "$NOTIFY_SCRIPT" renoshield | cut -f1)" "Commentaires de la PR 423"
  assert_eq "$(bash "$NOTIFY_SCRIPT" GECCO-php | cut -f1)" "PR 354 fusion"
}

test_notify_egalite_avant_inclusion() {
  notify_env
  notify_session "$VIVANT1" "Recette" "/home/u/IdeaProjects/gecco"
  notify_session "$VIVANT2" "Écran" "/home/u/IdeaProjects/geccoandroid"
  assert_eq "$(bash "$NOTIFY_SCRIPT" gecco | cut -f1)" "Recette"
  assert_eq "$(bash "$NOTIFY_SCRIPT" android | cut -f1)" "Écran"
}

test_notify_ignore_les_tirets_de_la_cible() {
  notify_env
  notify_session "$VIVANT1" "Web" "/home/u/IdeaProjects/monprojet"
  notify_session "$VIVANT2" "Mobile" "/home/u/IdeaProjects/MonProjetMobile"
  assert_eq "$(bash "$NOTIFY_SCRIPT" monprojet-mobile | cut -f1)" "Mobile"
}

test_notify_ignore_la_session_courante_et_les_morts() {
  notify_env
  notify_session "$VIVANT1" "Moi" "/home/u/IdeaProjects/claude-config"
  notify_session 999999999 "Fermée" "/home/u/IdeaProjects/claude-config"
  export CLAUDE_PID="$VIVANT1"
  assert_eq "$(bash "$NOTIFY_SCRIPT" claude-config)" ""
}

test_notify_ignore_une_session_lancee_a_la_racine() {
  notify_env
  notify_session "$VIVANT1" "Racine" "/"
  assert_eq "$(bash "$NOTIFY_SCRIPT" claude-config)" ""
}

test_notify_signale_un_format_de_session_inconnu() {
  notify_env
  printf '{"pid":%s,"title":"x","workdir":"/a/claude-config"}\n' "$VIVANT1" > "$NOTIFY_SESSIONS_DIR/$VIVANT1.json"
  local code=0
  bash "$NOTIFY_SCRIPT" claude-config 2>"$SANDBOX/err" || code=$?
  assert_eq "$code" "2"
  assert_contains "$(cat "$SANDBOX/err")" "format de Claude Code changé"
  code=0
  NOTIFY_SESSIONS_DIR="$SANDBOX/absent" bash "$NOTIFY_SCRIPT" claude-config 2>/dev/null || code=$?
  assert_eq "$code" "2"
}
