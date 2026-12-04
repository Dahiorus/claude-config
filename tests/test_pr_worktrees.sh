# shellcheck shell=bash
# Tests de global/skills/pr/worktrees.sh : inventaire et classement des worktrees oubliés.
SCRIPT="$REPO_SRC/global/skills/pr/worktrees.sh"

wt_env() {
  export WORKTREES_ROOT="$SANDBOX/IdeaProjects" WORKTREES_STATE="$SANDBOX/state" WORKTREES_NOW=1800000000
  export WORKTREES_PROC="$SANDBOX/proc" WORKTREES_PROFILE="$SANDBOX/profile.sh"
  export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
  mkdir -p "$WORKTREES_ROOT" "$WORKTREES_PROC"
  printf '#!/usr/bin/env bash\n' > "$WORKTREES_PROFILE"
  make_gh_stub
  PATH="$STUBS:$PATH"
}

wt_depot() {  # <nom> : origine nue avec un commit sur main, clonée sous $WORKTREES_ROOT
  local origin="$SANDBOX/origin-$1.git" tmp="$SANDBOX/init-$1"
  git init -q --bare -b main "$origin"
  git init -q -b main "$tmp"
  echo x > "$tmp/README.md"
  git -C "$tmp" add README.md
  git -C "$tmp" commit -q -m init
  git -C "$tmp" push -q "$origin" main
  git clone -q "$origin" "$WORKTREES_ROOT/$1"
}

wt_add() {  # <dépôt> <chemin> <branche|--detach> <jours> : le reflog du worktree date de <jours> jours
  local date
  date="@$(awk -v n="$WORKTREES_NOW" -v j="$4" 'BEGIN { printf "%d", n - j * 86400 }') +0000"
  if [[ "$3" == "--detach" ]]; then
    GIT_COMMITTER_DATE="$date" git -C "$1" worktree add -q --detach "$2"
  else
    GIT_COMMITTER_DATE="$date" git -C "$1" worktree add -q -b "$3" "$2"
  fi
}

classe_de() {  # <chemin> : classe et raison de classify, jointes par une barre
  bash "$SCRIPT" classify | awk -F'\t' -v p="$1" '$2 == p { print $5 "|" $6 }'
}

wt_line() {  # <sortie> <ligne> : la ligne exacte figure dans la sortie
  grep -qxF -- "$2" <<<"$1" || fail "ligne [$2] absente de : $1"
}

test_worktrees_inventory() {
  wt_env; wt_depot a; mkdir -p "$WORKTREES_ROOT/pas-un-depot"
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/x" x 30
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/parti" parti 30
  rm -rf "$WORKTREES_ROOT/a.worktrees/parti"
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/wt-direct" d 30   # fichier .git : pas un dépôt principal
  local out; out="$(bash "$SCRIPT" classify)"
  assert_not_contains "$(cut -f1 <<<"$out")" "wt-direct"
  assert_eq "$(grep -c "a.worktrees/x" <<<"$out")" "1"            # classé une seule fois
  assert_not_contains "$out" $'\t'"$WORKTREES_ROOT/a"$'\t'   # dépôt principal jamais candidat
  assert_not_contains "$out" "parti"                          # prunable non classé
  assert_contains "$out" "$WORKTREES_ROOT/a.worktrees/x"
  assert_not_contains "$out" "pas-un-depot"
}

test_worktrees_porcelain_hostile_paths() {
  wt_env; wt_depot a
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/avec espace" b1 30
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/v" b2 30
  git -C "$WORKTREES_ROOT/a" worktree lock --reason $'piège\nbranch refs/heads/faux' "$WORKTREES_ROOT/a.worktrees/v"
  assert_eq "$(classe_de "$WORKTREES_ROOT/a.worktrees/v")" "gardé|verrouillé"
  wt_line "$(bash "$SCRIPT" classify | cut -f2,3)" "$WORKTREES_ROOT/a.worktrees/avec espace"$'\tb1'
  assert_not_contains "$(bash "$SCRIPT" classify | cut -f3)" "faux"
}

test_worktrees_local_rules() {
  wt_env; wt_depot a; local r="$WORKTREES_ROOT/a" w="$WORKTREES_ROOT/a.worktrees"
  for n in verrou modif nonsuivi session; do wt_add "$r" "$w/$n" "$n" 30; done
  git -C "$r" worktree lock "$w/verrou"
  echo x >> "$w/modif/README.md"
  touch "$w/nonsuivi/nouveau"
  mkdir -p "$w/session/sous" "$WORKTREES_PROC/4242"; ln -s "$w/session/sous" "$WORKTREES_PROC/4242/cwd"
  assert_eq "$(classe_de "$w/verrou")" "gardé|verrouillé"
  assert_eq "$(classe_de "$w/modif")" "gardé|modifié ou fichier non suivi"   # cas combiné : vieux, non propre
  assert_eq "$(classe_de "$w/nonsuivi")" "gardé|modifié ou fichier non suivi"
  assert_eq "$(classe_de "$w/session")" "gardé|session ouverte"
}

test_worktrees_reflog_threshold() {
  wt_env; wt_depot a
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/r3" r3 3
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/r6" r6 6.99   # 6 jours et 23 h
  assert_eq "$(classe_de "$WORKTREES_ROOT/a.worktrees/r3")" "gardé|changé il y a 3 jours"
  assert_eq "$(classe_de "$WORKTREES_ROOT/a.worktrees/r6")" "gardé|changé il y a 6 jours"
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/vide" vide 30
  rm "$(git -C "$WORKTREES_ROOT/a.worktrees/vide" rev-parse --git-dir)/logs/HEAD"
  assert_eq "$(classe_de "$WORKTREES_ROOT/a.worktrees/vide")" "gardé|reflog absent"
}
