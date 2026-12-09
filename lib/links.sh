# shellcheck shell=bash
# Éléments de global/ installés par symlink dans $CLAUDE_HOME.
# Sourcé par bin/claude-config, qui définit REPO_ROOT, CLAUDE_HOME et DRY_RUN.
# shellcheck disable=SC2154

# Chemins relatifs gérés : fichiers de global/ (hors skills/ et agents/), chaque dossier global/skills/*
# (symlink vers un dossier compris), puis chaque fichier global/agents/*.md. Skills et agents sont liés un par un :
# ceux installés par ailleurs dans ~/.claude restent en place. Les entrées cachées (.swp, .DS_Store, .gitkeep…)
# sont ignorées.
managed_links() {
  find "$REPO_ROOT/global" -mindepth 1 -maxdepth 1 ! -name skills ! -name agents ! -name '.*' -printf '%P\n' | sort
  if [[ -d "$REPO_ROOT/global/skills" ]]; then
    find "$REPO_ROOT/global/skills" -mindepth 1 -maxdepth 1 -xtype d ! -name '.*' -printf 'skills/%P\n' | sort
  fi
  if [[ -d "$REPO_ROOT/global/agents" ]]; then
    find "$REPO_ROOT/global/agents" -mindepth 1 -maxdepth 1 -xtype f -name '*.md' ! -name '.*' -printf 'agents/%P\n' | sort
  fi
}

link_item() {
  local rel="$1"
  local src="$REPO_ROOT/global/$rel" dest="$CLAUDE_HOME/$rel"
  if [[ -L "$dest" ]]; then
    if [[ "$(readlink "$dest")" == "$src" ]]; then
      log ok "$rel"
      return 0
    fi
    if [[ "$DRY_RUN" -eq 0 ]]; then
      rm "$dest"
      ln -s "$src" "$dest"
    fi
    log relinked "$rel"
    return 0
  fi
  if [[ -e "$dest" ]]; then
    backup_path "$dest"
  fi
  if [[ "$DRY_RUN" -eq 0 ]]; then
    mkdir -p "$(dirname "$dest")"
    ln -s "$src" "$dest"
  fi
  log linked "$rel"
}

install_links() {
  local rel
  while IFS= read -r rel; do
    link_item "$rel"
  done < <(managed_links)
  remove_orphan_links
}

# Retire les symlinks morts de $CLAUDE_HOME (niveau 1, skills/*, agents/*) qui pointent dans global/, ou dans le
# global/ d'un worktree (<racine>.worktrees/*, <racine>/.claude/worktrees/*) installé puis supprimé : leur source a
# disparu. Un lien vers ailleurs ou un fichier réel reste.
remove_orphan_links() {
  local dest target
  for dest in "$CLAUDE_HOME"/* "$CLAUDE_HOME"/skills/* "$CLAUDE_HOME"/agents/*; do
    [[ -L "$dest" && ! -e "$dest" ]] || continue
    target="$(readlink "$dest")"
    [[ "$target" == "$REPO_ROOT/global/"* || "$target" == "$REPO_ROOT.worktrees/"*/global/* ||
      "$target" == "$REPO_ROOT/.claude/worktrees/"*/global/* ]] || continue
    if [[ "$DRY_RUN" -eq 0 ]]; then
      rm "$dest"
    fi
    log removed "${dest#"$CLAUDE_HOME"/}"
  done
}

# Renvoie 0 si $CLAUDE_HOME/<rel> est le bon symlink, 1 sinon (avec une ligne de diagnostic).
check_link() {
  local rel="$1"
  local src="$REPO_ROOT/global/$rel" dest="$CLAUDE_HOME/$rel"
  if [[ -L "$dest" ]]; then
    if [[ "$(readlink "$dest")" == "$src" ]]; then
      log ok "$rel"
      return 0
    fi
    if [[ -e "$dest" ]]; then
      log drift "$rel -> $(readlink "$dest")"
    else
      log broken "$rel"
    fi
  elif [[ -e "$dest" ]]; then
    log drift "$rel (fichier réel, pas un symlink)"
  else
    log missing "$rel"
  fi
  return 1
}

status_links() {
  local rel rc=0
  while IFS= read -r rel; do
    check_link "$rel" || rc=1
  done < <(managed_links)
  return "$rc"
}
