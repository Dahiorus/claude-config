# shellcheck shell=bash
# Tests de global/skills/pr/worktrees.sh : inventaire et classement des worktrees oubliés.
SCRIPT="$REPO_SRC/global/skills/pr/worktrees.sh"

wt_env() {
  export WORKTREES_ROOT="$SANDBOX/IdeaProjects" WORKTREES_STATE="$SANDBOX/state" WORKTREES_NOW=1800000000
  export WORKTREES_PROC="$SANDBOX/proc" WORKTREES_PROFILE="$SANDBOX/profile.sh"
  export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
  export GH_PR_FIXTURES="$SANDBOX/pr"
  mkdir -p "$WORKTREES_ROOT" "$WORKTREES_PROC" "$GH_PR_FIXTURES"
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

classe_de_depot() {  # <dépôt> : classe et raison de la ligne « non classé » du dépôt
  bash "$SCRIPT" classify | awk -F'\t' -v d="$1" '$1 == d && $5 == "non classé" { print $5 "|" $6 }'
}

commit_in() {  # <worktree> <n> : n commits qui changent l'arbre, datés comme le reflog du worktree (30 jours)
  local i
  for i in $(seq "$2"); do
    echo "$i" > "$1/c$i"
    git -C "$1" add "c$i"
    GIT_COMMITTER_DATE="@$((WORKTREES_NOW - 30 * 86400)) +0000" git -C "$1" commit -q -m "c$i"
  done
}

wt_pr() {  # <dépôt> <branche|-> <n> <state> <base> <oid> [mergedAt] : fixtures du faux gh
  local d="$GH_PR_FIXTURES/$1" json
  mkdir -p "$d"
  json="$(jq -n --argjson n "$3" --arg s "$4" --arg b "$5" --arg o "$6" --arg m "${7:-}" \
    '{number: $n, state: $s, baseRefName: $b, headRefOid: $o, mergedAt: (if $m == "" then null else $m end)}')"
  echo "$json" > "$d/view-$3.json"
  [[ "$2" == "-" ]] || echo "[$json]" > "$d/list-${2//\//-}.json"
}

wt_profile() {  # <dépôt=compte>... : profil simulé, rien pour un dépôt inconnu
  {
    echo '#!/usr/bin/env bash'
    # shellcheck disable=SC2016  # le $ est pour le profil généré
    echo 'case "$(basename "$2")" in'
    for p in "$@"; do echo "${p%%=*}) echo ${p#*=} ;;"; done
    echo 'esac'
  } > "$WORKTREES_PROFILE"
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
  git -C "$r" config status.showUntrackedFiles no   # le non suivi doit rester visible malgré ce réglage
  assert_eq "$(classe_de "$w/verrou")" "gardé|verrouillé"
  assert_eq "$(classe_de "$w/modif")" "gardé|modifié ou fichier non suivi"   # cas combiné : vieux, non propre
  assert_eq "$(classe_de "$w/nonsuivi")" "gardé|modifié ou fichier non suivi"
  assert_eq "$(classe_de "$w/session")" "gardé|session ouverte"
}

test_worktrees_published_head() {
  # HEAD local absent de la tête mergée mais publié : ancienne tête de la PR, ou branche distante encore là
  wt_env; wt_depot a; local r="$WORKTREES_ROOT/a" w="$WORKTREES_ROOT/a.worktrees" b n=10 m=2026-11-01T10:00:00Z
  for b in ancienne distante supprimee inedit; do
    wt_add "$r" "$w/$b" "$b" 30; echo "$b" > "$w/$b/f"; git -C "$w/$b" add f   # un SHA par worktree
    GIT_COMMITTER_DATE="@$((WORKTREES_NOW - 30 * 86400)) +0000" git -C "$w/$b" commit -q -m "$b"
    wt_pr a "$b" "$n" MERGED main "$(git -C "$w/$b" commit-tree 'HEAD^^{tree}' -p HEAD^ -m autre)" "$m"
    n=$((n + 1))
  done
  git -C "$r" push -q origin distante:ailleurs supprimee:jetee
  git -C "$r" fetch -q origin; git -C "$SANDBOX/origin-a.git" branch -q -D jetee   # origin/jetee reste en local seul
  export GH_GRAPHQL; GH_GRAPHQL="$(git -C "$w/ancienne" rev-parse HEAD)"
  assert_eq "$(classe_de "$w/ancienne")" "oublié|PR #10 mergée le 2026-11-01"
  assert_eq "$(classe_de "$w/distante")" "oublié|PR #11 mergée le 2026-11-01"
  assert_eq "$(classe_de "$w/supprimee")" "gardé|contenu différent de la PR #12"
  assert_eq "$(classe_de "$w/inedit")" "gardé|contenu différent de la PR #13"
}

test_worktrees_chained_base() {
  # PR mergée sur une branche elle-même mergée, de proche en proche, sur main
  wt_env; wt_depot a; local r="$WORKTREES_ROOT/a" w="$WORKTREES_ROOT/a.worktrees" m=2026-11-01T10:00:00Z h
  wt_add "$r" "$w/chaine" chaine 30; commit_in "$w/chaine" 1; h="$(git -C "$w/chaine" rev-parse HEAD)"
  wt_pr a chaine 20 MERGED inter "$h" "$m"
  wt_pr a inter 21 MERGED inter2 "$h" "$m"; wt_pr a inter2 22 MERGED main "$h" "$m"
  wt_add "$r" "$w/ouverte" ouverte 30; commit_in "$w/ouverte" 1
  wt_pr a ouverte 23 MERGED inter3 "$h" "$m"; wt_pr a inter3 24 OPEN main "$h"
  # base mergée sur main avant que la PR y soit mergée : son contenu n'a jamais atteint main
  wt_add "$r" "$w/tardive" tardive 30; commit_in "$w/tardive" 1
  wt_pr a tardive 25 MERGED inter4 "$h" 2026-11-02T10:00:00Z; wt_pr a inter4 26 MERGED main "$h" "$m"
  assert_eq "$(classe_de "$w/chaine")" "oublié|PR #20 mergée le 2026-11-01"
  assert_eq "$(classe_de "$w/ouverte")" "gardé|mergée sur inter3"
  assert_eq "$(classe_de "$w/tardive")" "gardé|mergée sur inter4"
}

test_worktrees_fixup_only() {
  # Commits non publiés, même tous fixup!/amend!/squash! : leur code manque à la PR, le worktree est gardé
  wt_env; wt_depot a; local r="$WORKTREES_ROOT/a" w="$WORKTREES_ROOT/a.worktrees" s
  wt_add "$r" "$w/retouche" retouche 30
  echo retouche > "$w/retouche/f"; git -C "$w/retouche" add f
  GIT_COMMITTER_DATE="@$((WORKTREES_NOW - 30 * 86400)) +0000" git -C "$w/retouche" commit -q -m retouche
  GH_GRAPHQL="$(git -C "$w/retouche" rev-parse HEAD)"; export GH_GRAPHQL
  for s in "fixup! retouche" "amend! fixup! retouche"; do
    echo "$s" >> "$w/retouche/f"
    GIT_COMMITTER_DATE="@$((WORKTREES_NOW - 30 * 86400)) +0000" git -C "$w/retouche" commit -q -am "$s"
  done
  wt_pr a retouche 30 MERGED main "$(git -C "$r" commit-tree 'main^{tree}' -p main -m autre)" 2026-11-01T10:00:00Z
  assert_eq "$(classe_de "$w/retouche")" "gardé|contenu différent de la PR #30"
}

test_worktrees_review_worktree() {
  # Worktree de relecture : reflog sans commit local ; PR mergée → oublié sans délai ni comparaison du contenu
  wt_env; wt_depot a; local r="$WORKTREES_ROOT/a" w="$WORKTREES_ROOT/a.worktrees" n j autre
  echo src > "$r/src"; git -C "$r" add src; git -C "$r" commit -q -m src; git -C "$r" push -q origin HEAD:src
  git -C "$r" reset -q --hard HEAD^; git -C "$r" fetch -q origin
  autre="$(git -C "$r" commit-tree 'main^{tree}' -p main -m autre)"
  # 41 : vieux, pull en avance rapide ; 42 : PR ouverte ; 43 : commit local ; 46 : pull qui crée un merge
  for n in 40 41 42 43 46; do
    j=2; [[ "$n" == 41 ]] && j=30
    wt_add "$r" "$w/pr-$n" --detach "$j"
    export GIT_COMMITTER_DATE="@$((WORKTREES_NOW - j * 86400)) +0000"
    case "$n" in
      41) git -C "$w/pr-$n" checkout -q --detach origin/src^; git -C "$w/pr-$n" pull -q --ff-only origin src ;;
      46) git -C "$w/pr-$n" checkout -q --detach origin/src^; git -C "$w/pr-$n" pull -q --no-ff origin src ;;
      *) git -C "$w/pr-$n" checkout -q --detach origin/src ;;
    esac
    git -C "$w/pr-$n" reset -q --hard HEAD
    unset GIT_COMMITTER_DATE
  done
  # commit écrit sans message de reflog (`update-ref` sans -m) : pas une relecture
  wt_add "$r" "$w/pr-45" --detach 30; echo y > "$w/pr-45/y"; git -C "$w/pr-45" add y
  GIT_COMMITTER_DATE="@$((WORKTREES_NOW - 30 * 86400)) +0000" git -C "$w/pr-45" update-ref HEAD \
    "$(GIT_COMMITTER_DATE="@$((WORKTREES_NOW - 30 * 86400)) +0000" \
      git -C "$w/pr-45" commit-tree "$(git -C "$w/pr-45" write-tree)" -p HEAD -m x)"
  git -C "$SANDBOX/origin-a.git" branch -q -D src   # branche supprimée au merge : HEAD n'est plus publié
  wt_add "$r" "$w/pr-44" --detach 30; commit_in "$w/pr-44" 1   # reflog vidé par `git gc` : pas une relecture
  : > "$(git -C "$w/pr-44" rev-parse --git-dir)/logs/HEAD"
  wt_pr a - 44 MERGED main "$autre" 2026-11-01T10:00:00Z
  wt_pr a - 40 MERGED main "$autre" 2026-11-01T10:00:00Z; wt_pr a - 41 MERGED main "$autre" 2026-11-01T10:00:00Z
  wt_pr a - 42 OPEN main "$autre"; wt_pr a - 43 MERGED main "$autre" 2026-11-01T10:00:00Z
  wt_pr a - 45 MERGED main "$autre" 2026-11-01T10:00:00Z; wt_pr a - 46 MERGED main "$autre" 2026-11-01T10:00:00Z
  echo e > "$w/pr-43/e"; git -C "$w/pr-43" add e
  GIT_COMMITTER_DATE="@$((WORKTREES_NOW - 2 * 86400)) +0000" git -C "$w/pr-43" commit -q -m e
  assert_eq "$(classe_de "$w/pr-40")" "oublié|PR #40 mergée le 2026-11-01"
  assert_eq "$(classe_de "$w/pr-41")" "oublié|PR #41 mergée le 2026-11-01"
  assert_eq "$(classe_de "$w/pr-42")" "gardé|changé il y a 2 jours"
  assert_eq "$(classe_de "$w/pr-43")" "gardé|changé il y a 2 jours"
  assert_eq "$(classe_de "$w/pr-44")" "gardé|contenu différent de la PR #44"
  assert_eq "$(classe_de "$w/pr-45")" "gardé|contenu différent de la PR #45"
  assert_eq "$(classe_de "$w/pr-46")" "gardé|changé il y a 2 jours"
}

test_worktrees_reflog_threshold() {
  wt_env; wt_depot a
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/r3" r3 3
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/r6" r6 6.99   # 6 jours et 23 h
  assert_eq "$(classe_de "$WORKTREES_ROOT/a.worktrees/r3")" "gardé|changé il y a 3 jours"
  assert_eq "$(classe_de "$WORKTREES_ROOT/a.worktrees/r6")" "gardé|changé il y a 6 jours"
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/vide" vide 30
  commit_in "$WORKTREES_ROOT/a.worktrees/vide" 1   # commit daté de 30 jours : l'âge ne dépend pas de l'horloge
  rm "$(git -C "$WORKTREES_ROOT/a.worktrees/vide" rev-parse --git-dir)/logs/HEAD"
  assert_eq "$(classe_de "$WORKTREES_ROOT/a.worktrees/vide")" "gardé|sans PR ; 1 commits absents de main"
}

test_worktrees_empty_reflog_uses_commit_date() {
  # `git gc` vide le reflog d'un worktree inactif depuis 90 jours : la date du commit de HEAD prend le relais
  wt_env; wt_depot a; local w="$WORKTREES_ROOT/a.worktrees/recent"
  wt_add "$WORKTREES_ROOT/a" "$w" recent 30
  echo y > "$w/y"; git -C "$w" add y
  GIT_COMMITTER_DATE="@$((WORKTREES_NOW - 2 * 86400)) +0000" git -C "$w" commit -q -m y
  : > "$(git -C "$w" rev-parse --git-dir)/logs/HEAD"
  assert_eq "$(classe_de "$w")" "gardé|changé il y a 2 jours"
}

test_worktrees_pr_lookup() {
  wt_env; wt_depot a; local r="$WORKTREES_ROOT/a" w="$WORKTREES_ROOT/a.worktrees" h="$HOME/.herdr/worktrees/a"
  wt_add "$r" "$w/pr-12" --detach 30
  wt_pr a - 12 MERGED main "$(git -C "$w/pr-12" rev-parse HEAD)" 2026-11-01T10:00:00Z
  wt_add "$r" "$h/feat-x" feat-x 30                                    # Herdr pr-agents, branche de la PR 40
  wt_pr a feat-x 40 MERGED main "$(git -C "$h/feat-x" rev-parse HEAD)" 2026-11-01T10:00:00Z
  wt_depot b; wt_add "$WORKTREES_ROOT/b" "$WORKTREES_ROOT/b.worktrees/pr-50" --detach 30
  mkdir -p "$GH_PR_FIXTURES/b"; echo "HTTP 502" > "$GH_PR_FIXTURES/b/view-50.err"   # panne, pas PR introuvable
  wt_add "$r" "$w/pr-60" --detach 30                 # pas de view-60.json : PR introuvable
  wt_add "$r" "$h/pr-257" pr-257 30; commit_in "$h/pr-257" 7          # 7 commits absents de main
  wt_pr a - 257 MERGED main 0000000 2026-11-01T10:00:00Z               # la PR 257 existe, autre tête
  wt_add "$r" "$w/pr-30" fermee 30                                     # branche à PR fermée sous pr-<n°>
  wt_pr a fermee 31 CLOSED main "$(git -C "$w/pr-30" rev-parse HEAD)"
  wt_pr a - 30 MERGED main "$(git -C "$w/pr-30" rev-parse HEAD)" 2026-11-01T10:00:00Z
  assert_eq "$(classe_de "$w/pr-12")" "oublié|PR #12 mergée le 2026-11-01"
  assert_eq "$(classe_de "$h/pr-257")" "gardé|sans PR ; 7 commits absents de main"
  assert_eq "$(classe_de "$w/pr-30")" "gardé|PR fermée"
  assert_eq "$(classe_de "$h/feat-x")" "oublié|PR #40 mergée le 2026-11-01"
  assert_eq "$(classe_de "$w/pr-60")" "gardé|sans PR ; 0 commits absents de main"
  wt_line "$(bash "$SCRIPT" classify | cut -f1,5,6)" "$WORKTREES_ROOT/b"$'\tnon classé\tgh : HTTP 502'
}

test_worktrees_pr_rules() {
  wt_env; wt_depot a; local r="$WORKTREES_ROOT/a" w="$WORKTREES_ROOT/a.worktrees" b oid m=2026-11-01T10:00:00Z
  for b in ouverte dev identique ancetre different reecrit; do wt_add "$r" "$w/$b" "$b" 30; done
  wt_add "$r" "$w/recent" recent 2
  wt_add "$r" "$w/borne" borne 7
  oid() { git -C "$w/$1" rev-parse HEAD; }
  wt_pr a ouverte 1 OPEN main "$(oid ouverte)"
  wt_pr a dev 2 MERGED develop "$(oid dev)" "$m"
  wt_pr a identique 3 MERGED main "$(git -C "$w/identique" commit-tree 'HEAD^{tree}' -m autre)" "$m"
  commit_in "$w/ancetre" 1; oid="$(oid ancetre)"
  GIT_COMMITTER_DATE="@$((WORKTREES_NOW - 30 * 86400)) +0000" git -C "$w/ancetre" reset -q --hard HEAD^
  wt_pr a ancetre 4 MERGED main "$oid" "$m"
  commit_in "$w/different" 1
  wt_pr a different 5 MERGED main "$(git -C "$w/different" rev-parse HEAD^)" "$m"
  # PR squashée puis complétée : commit local réécrit (autre SHA, même contenu) et un commit de plus
  commit_in "$w/reecrit" 1
  local t p; t="$({ git -C "$w/reecrit" ls-tree HEAD
    printf '100644 blob %s\textra\n' "$(echo x | git -C "$w/reecrit" hash-object -w --stdin)"; } | git -C "$w/reecrit" mktree)"
  p="$(git -C "$w/reecrit" commit-tree 'HEAD^{tree}' -p HEAD^ -m c1-reecrit)"
  wt_pr a reecrit 8 MERGED main "$(git -C "$w/reecrit" commit-tree "$t" -p "$p" -m extra)" "$m"
  echo r > "$w/recent/r"; git -C "$w/recent" add r   # commit local : pas une relecture, le délai compte
  GIT_COMMITTER_DATE="@$((WORKTREES_NOW - 2 * 86400)) +0000" git -C "$w/recent" commit -q -m r
  wt_pr a recent 6 MERGED main "$(oid recent)" "$m"
  wt_pr a borne 7 MERGED main "$(oid borne)" "$m"
  assert_eq "$(classe_de "$w/ouverte")" "gardé|PR ouverte"
  assert_eq "$(classe_de "$w/dev")" "gardé|mergée sur develop"
  assert_eq "$(classe_de "$w/identique")" "oublié|PR #3 mergée le 2026-11-01"
  assert_eq "$(classe_de "$w/ancetre")" "oublié|PR #4 mergée le 2026-11-01"
  assert_eq "$(classe_de "$w/different")" "gardé|contenu différent de la PR #5"
  assert_eq "$(classe_de "$w/reecrit")" "oublié|PR #8 mergée le 2026-11-01"
  assert_eq "$(classe_de "$w/recent")" "gardé|changé il y a 2 jours"
  assert_eq "$(classe_de "$w/borne")" "oublié|PR #7 mergée le 2026-11-01"
}

test_worktrees_fetches_missing_pr_head() {
  # tête poussée seulement en refs/pull/7/head de l'origine, absente du clone
  # puis PR 8 dont la tête n'existe nulle part
  wt_env; wt_depot a; local r="$WORKTREES_ROOT/a" w="$WORKTREES_ROOT/a.worktrees" tete m=2026-11-01T10:00:00Z
  wt_add "$r" "$w/b7" b7 30; wt_add "$r" "$w/b8" b8 30
  git clone -q "$SANDBOX/origin-a.git" "$SANDBOX/autre"
  commit_in "$SANDBOX/autre" 1
  tete="$(git -C "$SANDBOX/autre" rev-parse HEAD)"
  git -C "$SANDBOX/autre" push -q origin "$tete:refs/pull/7/head"
  git -C "$r" cat-file -e "$tete^{commit}" 2>/dev/null && fail "la tête $tete est déjà dans le clone"
  wt_pr a b7 7 MERGED main "$tete" "$m"
  wt_pr a b8 8 MERGED main 1111111111111111111111111111111111111111 "$m"
  assert_eq "$(classe_de "$w/b7")" "oublié|PR #7 mergée le 2026-11-01"
  assert_eq "$(classe_de "$w/b8")" "gardé|tête de la PR #8 introuvable"
}

test_worktrees_accounts() {
  # dépôt a : profil « compte-a » connecté ; dépôt b : profil « compte-b » absent de gh (GH_MISSING=compte-b)
  wt_env; wt_depot a; wt_depot b; export GH_MISSING=compte-b
  wt_profile a=compte-a b=compte-b
  local w="$WORKTREES_ROOT/a.worktrees"
  wt_add "$WORKTREES_ROOT/a" "$w/x" x 30
  wt_add "$WORKTREES_ROOT/b" "$WORKTREES_ROOT/b.worktrees/x" x 30
  wt_pr a x 1 MERGED main "$(git -C "$w/x" rev-parse HEAD)" 2026-11-01T10:00:00Z
  bash "$SCRIPT" classify > /dev/null
  assert_contains "$(grep 'pr list' "$CALLS_LOG")" "GH_TOKEN=tok-compte-a gh pr list"
  wt_line "$(bash "$SCRIPT" classify | cut -f1,5)" "$WORKTREES_ROOT/b"$'\tnon classé'
  assert_eq "$(classe_de "$w/x")" "oublié|PR #1 mergée le 2026-11-01"  # a traité
}

test_worktrees_token_reset_between_repos() {
  # dépôt a avec compte, dépôt b sans profil : b ne garde pas le jeton de a ; aucun jeton dans les arguments d'env
  wt_env; wt_depot a; wt_depot b; wt_profile a=compte-a
  # shellcheck disable=SC2016  # les $ sont pour le faux env généré
  printf '%s\n' '#!/usr/bin/env bash' 'printf "env %s\n" "$*" >> "$CALLS_LOG"' 'exec /usr/bin/env "$@"' > "$STUBS/env"
  chmod +x "$STUBS/env"
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/x" x 30
  wt_add "$WORKTREES_ROOT/b" "$WORKTREES_ROOT/b.worktrees/y" y 30
  GH_TOKEN=tok-session bash "$SCRIPT" classify > /dev/null
  wt_line "$(grep 'pr list' "$CALLS_LOG")" "GH_TOKEN= gh pr list --head y --state all --limit 1 --json number,state,baseRefName,headRefOid,mergedAt"
  assert_not_contains "$(grep '^env ' "$CALLS_LOG")" "tok-"
}

test_worktrees_unprofiled_repo_drops_session_token() {
  # profil qui ne rend rien pour le dépôt, GH_TOKEN=tok-session exporté par le test
  wt_env; wt_depot a; local w="$WORKTREES_ROOT/a.worktrees"
  wt_profile
  wt_add "$WORKTREES_ROOT/a" "$w/x" x 30
  wt_pr a x 1 MERGED main "$(git -C "$w/x" rev-parse HEAD)" 2026-11-01T10:00:00Z
  GH_TOKEN=tok-session bash "$SCRIPT" classify > /dev/null
  assert_contains "$(grep 'pr list' "$CALLS_LOG")" "GH_TOKEN= gh pr list"
}

test_worktrees_repo_without_origin_head() {
  # dépôt a sans origin/HEAD (git remote set-head origin -d), dépôt b normal avec un oublié
  wt_env; wt_depot a; wt_depot b
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/x" x 30
  git -C "$WORKTREES_ROOT/a" remote set-head origin -d > /dev/null
  wt_add "$WORKTREES_ROOT/b" "$WORKTREES_ROOT/b.worktrees/x" x 30
  wt_pr b x 1 MERGED main "$(git -C "$WORKTREES_ROOT/b.worktrees/x" rev-parse HEAD)" 2026-11-01T10:00:00Z
  assert_contains "$(classe_de_depot "$WORKTREES_ROOT/a")" "non classé|origin/HEAD absent"
  assert_eq "$(classe_de "$WORKTREES_ROOT/b.worktrees/x")" "oublié|PR #1 mergée le 2026-11-01"
}

test_worktrees_profile_failure() {
  # profil simulé qui échoue pour le dépôt a (code 1, message sur stderr), dépôt b normal avec un oublié
  wt_env; wt_depot a; wt_depot b
  # shellcheck disable=SC2016  # le $ est pour le profil généré
  printf '%s\n' '#!/usr/bin/env bash' '[[ "$(basename "$2")" != a ]] || { echo "profil cassé" >&2; exit 1; }' \
    > "$WORKTREES_PROFILE"
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/x" x 30
  wt_add "$WORKTREES_ROOT/b" "$WORKTREES_ROOT/b.worktrees/x" x 30
  wt_pr b x 1 MERGED main "$(git -C "$WORKTREES_ROOT/b.worktrees/x" rev-parse HEAD)" 2026-11-01T10:00:00Z
  assert_eq "$(classe_de_depot "$WORKTREES_ROOT/a")" "non classé|profil : profil cassé"
  assert_eq "$(classe_de "$WORKTREES_ROOT/b.worktrees/x")" "oublié|PR #1 mergée le 2026-11-01"
}

test_worktrees_profile_default_path() {
  # sans WORKTREES_PROFILE (cas du hook et de /pr worktrees), le script lit ~/.claude/profile.sh
  wt_env; wt_depot a
  mkdir -p "$HOME/.claude"
  printf '%s\n' '#!/usr/bin/env bash' 'echo "profil par défaut" >&2; exit 1' > "$HOME/.claude/profile.sh"
  wt_add "$WORKTREES_ROOT/a" "$WORKTREES_ROOT/a.worktrees/x" x 30
  unset WORKTREES_PROFILE
  assert_eq "$(classe_de_depot "$WORKTREES_ROOT/a")" "non classé|profil : profil par défaut"
}

test_worktrees_gh_stderr_noise() {
  # gh et le profil écrivent sur stderr même en succès (avis de nouvelle version) : le JSON et le compte restent intacts
  wt_env; wt_depot a; local w="$WORKTREES_ROOT/a.worktrees"
  printf '%s\n' '#!/usr/bin/env bash' 'echo "avis du profil" >&2' 'echo compte-a' > "$WORKTREES_PROFILE"
  wt_add "$WORKTREES_ROOT/a" "$w/x" x 30
  wt_pr a x 1 MERGED main "$(git -C "$w/x" rev-parse HEAD)" 2026-11-01T10:00:00Z
  local -x GH_STDERR_NOISE="A new release of gh is available"
  assert_eq "$(classe_de "$w/x")" "oublié|PR #1 mergée le 2026-11-01"
  assert_contains "$(grep 'pr list' "$CALLS_LOG")" "GH_TOKEN=tok-compte-a gh pr list"
}

wt_oublie() {  # <dépôt> <branche> <n> : worktree vieux dont la PR <n> est mergée sur main (chemin : $w/<branche>)
  local w="$WORKTREES_ROOT/$1.worktrees"
  wt_add "$WORKTREES_ROOT/$1" "$w/$2" "$2" 30
  wt_pr "$1" "$2" "$3" MERGED main "$(git -C "$w/$2" rev-parse HEAD)" 2026-11-01T10:00:00Z
}

wt_tracked() {  # <dépôt> <fichier> : fichier commité dans main et poussé, avant les worktrees
  local r="$WORKTREES_ROOT/$1"
  mkdir -p "$(dirname "$r/$2")"; echo x > "$r/$2"
  git -C "$r" add "$2"; git -C "$r" commit -q -m "ajoute $2"; git -C "$r" push -q origin main
}

test_worktrees_run_removes_forgotten() {
  wt_env; wt_depot a; local r="$WORKTREES_ROOT/a" w="$WORKTREES_ROOT/a.worktrees" out
  wt_tracked a .gitignore; echo ".env" > "$r/.gitignore"
  git -C "$r" commit -q -am ignore; git -C "$r" push -q origin main
  wt_oublie a x 1
  echo secret > "$w/x/.env"
  out="$(bash "$SCRIPT" run)"
  assert_not_contains "$(git -C "$r" worktree list)" "$w/x"
  [[ ! -e "$w/x" ]] || fail "dossier encore là"
  git -C "$r" show-ref --verify --quiet refs/heads/x || fail "branche supprimée"
  assert_contains "$out" "Retiré : a $w/x (PR #1 mergée le 2026-11-01)"
  assert_eq "$(cat "$WORKTREES_STATE/last-run")" "$WORKTREES_NOW"
}

test_worktrees_keeps_worktree_containing_another() {
  # session isolée lancée depuis un worktree : son worktree, ignoré, vit sous .claude/worktrees du premier
  wt_env; wt_depot a; local r="$WORKTREES_ROOT/a" w="$WORKTREES_ROOT/a.worktrees" out
  echo ".claude/worktrees/" >> "$r/.git/info/exclude"
  wt_oublie a x 1
  wt_add "$r" "$w/x/.claude/worktrees/in" in 30
  echo notes > "$w/x/.claude/worktrees/in/notes.txt"
  assert_eq "$(classe_de "$w/x")" "gardé|contient le worktree $w/x/.claude/worktrees/in"
  out="$(bash "$SCRIPT" run)"
  [[ -f "$w/x/.claude/worktrees/in/notes.txt" ]] || fail "worktree imbriqué effacé : $out"
}

test_worktrees_run_reports_refusal() {
  # sous-dossier suivi en lecture seule : git ne peut pas vider le worktree
  wt_env; wt_depot a; local r="$WORKTREES_ROOT/a" w="$WORKTREES_ROOT/a.worktrees" out
  wt_tracked a sous/f; wt_oublie a x 1
  chmod a-w "$w/x/sous"
  out="$(bash "$SCRIPT" run)"; chmod u+w "$w/x/sous"
  assert_contains "$out" "1 refus"
  assert_contains "$out" "Refus : a $w/x : "
  [[ -d "$w/x" ]] || fail "worktree refusé disparu"
}

test_worktrees_run_prunes() {
  wt_env; wt_depot a; local r="$WORKTREES_ROOT/a" w="$WORKTREES_ROOT/a.worktrees" out
  wt_add "$r" "$w/parti" parti 30
  rm -rf "$w/parti"
  out="$(bash "$SCRIPT" run)"
  assert_contains "$out" "1 purgé(s)"
  assert_not_contains "$(git -C "$r" worktree list --porcelain)" "prunable"
}

test_worktrees_report_format() {
  # trois gardés (PR ouverte x2, changé il y a 3 jours), rien à retirer ni à purger
  wt_env; wt_depot a; local r="$WORKTREES_ROOT/a" w="$WORKTREES_ROOT/a.worktrees" out b
  for b in o1 o2; do
    wt_add "$r" "$w/$b" "$b" 30
    wt_pr a "$b" "${b#o}" OPEN main "$(git -C "$w/$b" rev-parse HEAD)"
  done
  wt_add "$r" "$w/recent" recent 3
  out="$(bash "$SCRIPT" run)"
  assert_eq "$(head -1 <<<"$out")" "Aucun worktree oublié."
  wt_line "$out" "Gardés :"
  wt_line "$out" "  2 PR ouverte"
  wt_line "$out" "  1 changé il y a N jours"
}

test_worktrees_run_marks_report_shown() {
  wt_env; wt_depot a
  mkdir -p "$WORKTREES_STATE"
  echo "vieux" > "$WORKTREES_STATE/report"
  bash "$SCRIPT" run >/dev/null
  [[ ! -e "$WORKTREES_STATE/report" ]] || fail "rapport en attente gardé"
  [[ -s "$WORKTREES_STATE/report.shown" ]] || fail "rapport non marqué affiché"
}

wt_wait_spawn() {  # <n> : attend (2 s au plus) que le lancement détaché ait journalisé <n> appels
  for _ in $(seq 20); do (( $(cat "$CALLS_LOG" 2>/dev/null | grep -c '^spawn') >= $1 )) && return; sleep 0.1; done
}

test_worktrees_session_start_first_run() {
  wt_env; rm -rf "$WORKTREES_STATE"; make_stub spawn; export WORKTREES_SPAWN="$STUBS/spawn"
  bash "$SCRIPT" session-start; wt_wait_spawn 1
  assert_contains "$(cat "$CALLS_LOG")" "spawn bash"
  assert_eq "$(cat "$WORKTREES_STATE/last-run")" "$WORKTREES_NOW"
}

test_worktrees_session_start_throttle() {
  wt_env; make_stub spawn; export WORKTREES_SPAWN="$STUBS/spawn"; mkdir -p "$WORKTREES_STATE"
  echo $((WORKTREES_NOW - 86399)) > "$WORKTREES_STATE/last-run"
  bash "$SCRIPT" session-start
  assert_not_contains "$(cat "$CALLS_LOG" 2>/dev/null)" "spawn"
  echo $((WORKTREES_NOW - 86400)) > "$WORKTREES_STATE/last-run"
  bash "$SCRIPT" session-start; wt_wait_spawn 1
  assert_contains "$(cat "$CALLS_LOG")" "spawn"
}

test_worktrees_session_start_lock() {
  wt_env; make_stub spawn; export WORKTREES_SPAWN="$STUBS/spawn"
  bash "$SCRIPT" session-start & bash "$SCRIPT" session-start & wait
  wt_wait_spawn 1; sleep 0.3
  assert_eq "$(grep -c '^spawn' "$CALLS_LOG")" "1"
}

test_worktrees_session_start_returns_without_waiting() {
  # WORKTREES_SPAWN par défaut (setsid), un oublié et un gh qui dort 5 s (GH_SLEEP)
  wt_env; wt_depot a; wt_oublie a x 1; unset WORKTREES_SPAWN; export GH_SLEEP=5
  local start out
  start=$(date +%s); out="$(bash "$SCRIPT" session-start)"; (( $(date +%s) - start < 2 )) || fail "hook bloqué"
  for _ in $(seq 100); do [[ -e "$WORKTREES_STATE/report" ]] && break; sleep 0.1; done
  assert_contains "$(cat "$WORKTREES_STATE/report")" "1 retiré(s)"
}

test_worktrees_session_start_shows_report_once() {
  wt_env; mkdir -p "$WORKTREES_STATE"; echo "$WORKTREES_NOW" > "$WORKTREES_STATE/last-run"
  printf 'Ménage des worktrees : 1 retiré(s), 0 purgé(s), 0 refus.\n' > "$WORKTREES_STATE/report"
  assert_contains "$(bash "$SCRIPT" session-start | jq -r .systemMessage)" "1 retiré(s)"
  assert_eq "$(bash "$SCRIPT" session-start)" ""
  printf 'Aucun worktree oublié.\n' > "$WORKTREES_STATE/report"
  assert_eq "$(bash "$SCRIPT" session-start)" ""
  printf 'Aucun worktree oublié.\nNon classé : a : gh : HTTP 401\n' > "$WORKTREES_STATE/report"
  assert_contains "$(bash "$SCRIPT" session-start | jq -r .systemMessage)" "Non classé : a : gh : HTTP 401"
}

test_worktrees_session_start_after_run() {
  wt_env; make_stub spawn; export WORKTREES_SPAWN="$STUBS/spawn"
  bash "$SCRIPT" run >/dev/null
  assert_eq "$(bash "$SCRIPT" session-start)" ""
  assert_not_contains "$(cat "$CALLS_LOG" 2>/dev/null)" "spawn"
}

test_worktrees_hook_in_base_settings() {
  assert_eq "$(jq -r '.hooks.SessionStart[] | select(.matcher == "startup") | .hooks[].command' \
    "$REPO_SRC/settings/base.json" | grep -c 'worktrees.sh session-start')" "1"
}

test_worktrees_session_start_always_exits_zero() {
  wt_env; make_stub jq 1; make_stub spawn; export WORKTREES_SPAWN="$STUBS/spawn"; mkdir -p "$WORKTREES_STATE"
  printf 'Ménage des worktrees : 1 retiré(s), 0 purgé(s), 0 refus.\n' > "$WORKTREES_STATE/report"
  bash "$SCRIPT" session-start >/dev/null || fail "code de sortie $?"
  # dossier d'état impossible à créer
  touch "$SANDBOX/fichier"; WORKTREES_STATE="$SANDBOX/fichier/etat" bash "$SCRIPT" session-start >/dev/null 2>&1 \
    || fail "code de sortie $?"
}

test_pr_worktrees_action_documented() {
  local skill; skill="$(cat "$PR_SKILL_DIR/SKILL.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$skill" '| `worktrees` | `worktrees.md` |'
  assert_contains "$skill" 'retire les worktrees oubliés de tous les dépôts (sans n°)'
  assert_contains "$skill" '/pr worktrees'
  assert_contains "$(sed -n '1,6p' "$PR_SKILL_DIR/SKILL.md")" 'worktrees'
  assert_contains "$(cat "$PR_SKILL_DIR/worktrees.md")" 'bash ~/.claude/skills/pr/worktrees.sh run'
}
