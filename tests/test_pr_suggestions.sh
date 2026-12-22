# shellcheck shell=bash
# Tests de global/skills/pr/suggestions.sh : retrait des corrections proposées dont la plage ne tient pas.
SG_SCRIPT="$REPO_SRC/global/skills/pr/suggestions.sh"

sg_repo() {  # dépôt jetable « $SANDBOX/pr tree » avec src/a.txt (lignes l1..l6) commité ; imprime le SHA
  local d="$SANDBOX/pr tree"
  git init -q "$d"
  mkdir -p "$d/src"
  printf 'l1\nl2\nl3\nl4\nl5\nl6\n' > "$d/src/a.txt"
  git -C "$d" add src/a.txt
  git -C "$d" -c user.name=t -c user.email=t@t commit -q -m init
  git -C "$d" rev-parse HEAD
}

sg_run() {  # <json> <sha> : lance le script dans le dépôt, stdout seul ; stderr dans $SANDBOX/err
  printf '%s' "$1" > "$SANDBOX/r.json"
  (cd "$SANDBOX/pr tree" && bash "$SG_SCRIPT" "$SANDBOX/r.json" "$2" 2> "$SANDBOX/err")
}

sg_remark() {  # <path> <startLine|""> <line> <suggestion> : une remarque JSON
  jq -nc --arg p "$1" --arg s "$2" --argjson l "$3" --arg g "$4" \
    '{path:$p,line:$l,suggestion:$g} + (if $s == "" then {} else {startLine:($s|tonumber)} end)'
}

sg_kept() {  # <json> <sha> : 0 si la suggestion de la première remarque survit
  [[ "$(sg_run "$1" "$2" | jq '.[0] | has("suggestion")')" == true ]]
}

sg_dropped() {  # <json> <sha> <raison> : suggestion retirée, raison sur stderr
  local out
  out="$(sg_run "$1" "$2")"
  assert_eq "$(jq '.[0] | has("suggestion")' <<<"$out")" false "suggestion présente"
  assert_contains "$(cat "$SANDBOX/err")" ": $3"
}

test_suggestions_keeps_anchored_range() {
  local sha out; sha="$(sg_repo)"
  out="$(sg_run "[$(sg_remark src/a.txt 2 4 $'l2\nX\nl4')]" "$sha")"
  assert_eq "$(jq -r '.[0].suggestion' <<<"$out")" $'l2\nX\nl4' suggestion
  assert_eq "$(jq '.[0].startLine' <<<"$out")" 2 startLine
}

test_suggestions_keeps_inner_rewrite() {
  local sha; sha="$(sg_repo)"
  sg_kept "[$(sg_remark src/a.txt 2 5 $'l2\nA\nB\nC\nl5')]" "$sha" || fail "réécriture interne retirée"
}

test_suggestions_drops_shifted_range() {
  local sha out; sha="$(sg_repo)"
  out="$(sg_run "[$(sg_remark src/a.txt 1 4 $'l2\nX\nl4')]" "$sha")"
  assert_eq "$(jq '.[0] | has("suggestion")' <<<"$out")" false suggestion
  assert_eq "$(jq '.[0].startLine' <<<"$out")" 1 startLine
  assert_contains "$(cat "$SANDBOX/err")" 'src/a.txt:4 : premier bord différent de la ligne startLine'
}

test_suggestions_drops_missing_first_line() {
  local sha; sha="$(sg_repo)"
  sg_dropped "[$(sg_remark src/a.txt 2 4 $'X\nl4')]" "$sha" 'premier bord différent de la ligne startLine'
}

test_suggestions_drops_missing_last_line() {
  local sha; sha="$(sg_repo)"
  sg_dropped "[$(sg_remark src/a.txt 2 4 $'l2\nX')]" "$sha" 'dernier bord différent de la ligne line'
}

test_suggestions_drops_one_wrong_edge() {
  local sha; sha="$(sg_repo)"
  sg_dropped "[$(sg_remark src/a.txt 2 4 $'l2\nX\nl9')]" "$sha" 'dernier bord différent de la ligne line'
  sg_dropped "[$(sg_remark src/a.txt 2 4 $'l9\nX\nl4')]" "$sha" 'premier bord différent de la ligne startLine'
}

test_suggestions_drops_without_start_line() {
  local sha; sha="$(sg_repo)"
  sg_dropped "[$(sg_remark src/a.txt '' 4 l4)]" "$sha" 'startLine absent'
}

test_suggestions_drops_start_not_before_line() {
  local sha out; sha="$(sg_repo)"
  out="$(sg_run "[$(sg_remark src/a.txt 4 4 l4)]" "$sha")"
  assert_eq "$(jq '.[0] | has("suggestion")' <<<"$out")" false suggestion
  assert_eq "$(jq '.[0] | has("startLine")' <<<"$out")" false startLine
  assert_contains "$(cat "$SANDBOX/err")" 'startLine ≥ line'
}

test_suggestions_drops_line_past_end() {
  local sha; sha="$(sg_repo)"
  sg_dropped "[$(sg_remark src/a.txt 5 9 $'l5\nX')]" "$sha" 'line au-delà du fichier'
}

test_suggestions_unreadable_file_keeps_going() {
  local sha out; sha="$(sg_repo)"
  out="$(sg_run "[$(sg_remark absent.txt 2 4 $'l2\nX\nl4'),$(sg_remark src/a.txt 2 4 $'l2\nX\nl4')]" "$sha")"
  assert_eq "$(jq '.[0] | has("suggestion")' <<<"$out")" false première
  assert_eq "$(jq '.[1] | has("suggestion")' <<<"$out")" true seconde
  assert_contains "$(cat "$SANDBOX/err")" 'absent.txt:4 : fichier illisible au SHA'
}

test_suggestions_refuses_unknown_sha() {
  sg_repo >/dev/null
  printf '%s' "[$(sg_remark src/a.txt 2 4 $'l2\nX\nl4')]" >"$SANDBOX/r.json"
  if (cd "$SANDBOX/pr tree" && bash "$SG_SCRIPT" "$SANDBOX/r.json" deadbeef >"$SANDBOX/out" 2>"$SANDBOX/err"); then
    fail "SHA absent : code 0"
  fi
  assert_contains "$(cat "$SANDBOX/err")" 'absent du dépôt courant'
  assert_eq "$(cat "$SANDBOX/out")" "" "rien sur stdout"
}

test_suggestions_drops_only_the_wrong_one() {
  local sha in out; sha="$(sg_repo)"
  in='[{"path":"src/a.txt","line":4,"startLine":2,"side":"RIGHT","inDiff":true,"nature":"bug","gravite":"I","texte":"t1","suggestion":"l2\nX\nl4"},
{"path":"src/a.txt","line":4,"startLine":1,"side":"RIGHT","inDiff":true,"nature":"bug","gravite":"M","texte":"t2","suggestion":"l2\nX\nl4"}]'
  out="$(sg_run "$in" "$sha")"
  assert_eq "$(jq -S '.[0]' <<<"$out")" "$(jq -S '.[0]' <<<"$in")" juste
  assert_eq "$(jq -S '.[1]' <<<"$out")" "$(jq -S '.[1] | del(.suggestion)' <<<"$in")" fausse
}

test_suggestions_passes_plain_remarks() {
  local sha in out; sha="$(sg_repo)"
  in='[{"path":"src/a.txt","line":4,"side":"RIGHT","inDiff":true,"nature":"bug","gravite":"I","texte":"t"}]'
  out="$(sg_run "$in" "$sha")"
  assert_eq "$(jq -S . <<<"$out")" "$(jq -S . <<<"$in")" sortie
}

test_suggestions_empty_and_invalid() {
  local sha out rc=0; sha="$(sg_repo)"
  assert_eq "$(sg_run '[]' "$sha" | jq -c .)" '[]' vide
  out="$(sg_run '{' "$sha")" || rc=$?
  assert_eq "$out" '' stdout
  ((rc != 0)) || fail "JSON illisible : code 0"
  rc=0
  sg_run '{"comments":[]}' "$sha" > /dev/null || rc=$?
  ((rc != 0)) || fail "objet : code 0"
  assert_contains "$(cat "$SANDBOX/err")" 'pas un tableau'
}

test_suggestions_byte_exact_edges() {
  local sha d="$SANDBOX/pr tree"; sha="$(sg_repo)"
  printf '  a  \n\nmid\nz' > "$d/src/b.txt"
  git -C "$d" add src/b.txt
  git -C "$d" -c user.name=t -c user.email=t@t commit -q -m b
  sha="$(git -C "$d" rev-parse HEAD)"
  sg_kept "[$(sg_remark src/b.txt 1 4 $'  a  \nX\nz')]" "$sha" || fail "espaces de bord : retirée"
  sg_dropped "[$(sg_remark src/b.txt 1 4 $'  a\nX\nz')]" "$sha" 'premier bord différent de la ligne startLine'
  sg_dropped "[$(sg_remark src/b.txt 1 4 $'  a  \nX\nz\n')]" "$sha" 'dernier bord différent de la ligne line'
  sg_kept "[$(sg_remark src/b.txt 2 3 $'\nY\nmid')]" "$sha" || fail "ligne vide en bord : retirée"
}

test_suggestions_drops_single_line_block() {
  local sha d="$SANDBOX/pr tree"; sha="$(sg_repo)"
  printf 'a\n\nx\ny\n\nb\n' > "$d/src/c.txt"
  printf '{\n}\nz\n}\n' > "$d/src/d.txt"
  git -C "$d" add src/c.txt src/d.txt
  git -C "$d" -c user.name=t -c user.email=t@t commit -q -m c
  sha="$(git -C "$d" rev-parse HEAD)"
  sg_dropped "[$(sg_remark src/c.txt 2 5 '')]" "$sha" "bloc d'une seule ligne"
  sg_dropped "[$(sg_remark src/d.txt 2 4 '}')]" "$sha" "bloc d'une seule ligne"
  assert_eq "$(sg_run "[$(sg_remark src/d.txt 2 4 '}')]" "$sha" | jq '.[0].startLine')" 2 startLine
  assert_contains "$(cat "$SANDBOX/err")" "src/d.txt:4 : bloc d'une seule ligne"
}

test_suggestions_drops_bad_start_line_without_block() {
  local sha out err; sha="$(sg_repo)"
  out="$(sg_run '[{"path":"src/a.txt","line":4,"startLine":4,"texte":"a"},{"path":"src/a.txt","line":4,"startLine":0,"texte":"b"},{"path":"src/a.txt","line":4,"startLine":2,"texte":"c"}]' "$sha")"
  err="$(cat "$SANDBOX/err")"
  assert_eq "$(jq '.[0] | has("startLine")' <<<"$out")" false "startLine = line"
  assert_eq "$(jq '.[1] | has("startLine")' <<<"$out")" false "startLine 0"
  assert_eq "$(jq '.[2].startLine' <<<"$out")" 2 "startLine gardé"
  assert_eq "$(jq -c '[.[0].texte, .[1].texte, .[2].texte, .[0].line]' <<<"$out")" '["a","b","c",4]' "reste inchangé"
  assert_contains "$err" 'src/a.txt:4 : startLine ≥ line'
  assert_contains "$err" 'src/a.txt:4 : startLine < 1'
}

test_review_texts_state_anchored_range() {
  local reviewer review
  reviewer="$(cat "$REPO_SRC/global/agents/pr-reviewer.md")"
  review="$(cat "$REPO_SRC/global/skills/pr/review.md")"
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  {
    assert_contains "$reviewer" 'seulement avec `startLine` < `line`'
    assert_contains "$reviewer" 'recopient telles quelles les lignes `startLine` et `line`'
    assert_contains "$reviewer" 'suggestions.sh'
    assert_not_contains "$reviewer" '(absent : `line`)'
    assert_contains "$review" '`startLine` obligatoire avec `suggestion`'
    assert_contains "$review" 'bash ~/.claude/skills/pr/suggestions.sh'
    assert_contains "$review" 'headRefOid'
    assert_contains "$review" 'git fetch origin pull/<n°>/head'
    assert_contains "$review" '`startLine` hors du hunk de `line`'
    assert_contains "$review" 'toute remarque qui garde `startLine`'
    assert_contains "$review" 'reste en commentaire en ligne'
    assert_contains "$review" 'corrections proposées retirées'
  }
}
