# shellcheck shell=bash
# bin/rule-copies : occurrences de chaque fragment d'une règle sur le périmètre des règles.

test_rule_copies_lists_each_fragment_and_fails_on_missing() {
  rm -rf "$REPO/tests"  # ce fichier, copié dans le bac, contient tous les fragments
  mkdir -p "$REPO/global/skills/demo" "$REPO/docs" "$REPO/lib"
  printf 'intro\nfragment unique ici\n' >"$REPO/global/skills/demo/SKILL.md"
  printf 'fragment unique aussi\n' >"$REPO/docs/plan-demo.md"
  printf 'fragment unique hors périmètre\n' >"$REPO/lib/hors.sh"
  printf 'fragment unique hook\n' >"$REPO/global/demo-hook.sh"
  local out rc=0
  out="$(cd "$SANDBOX" && "$REPO/bin/rule-copies" 'fragment unique' 'zzz introuvable' 2>&1)" || rc=$?
  assert_eq "$rc" 1 "code de sortie"
  assert_contains "$out" "global/skills/demo/SKILL.md:2:fragment unique ici"
  assert_contains "$out" "docs/plan-demo.md:1:fragment unique aussi"
  assert_contains "$out" "global/demo-hook.sh:1:fragment unique hook"
  assert_not_contains "$out" "lib/hors.sh"
  assert_contains "$out" "== zzz introuvable"$'\n'"AUCUNE occurrence"
}

test_rule_copies_succeeds_when_every_fragment_is_found() {
  rm -rf "$REPO/tests"  # ce fichier, copié dans le bac, contient le fragment
  mkdir -p "$REPO/.claude/rules"
  printf 'garde trouvée\n' >"$REPO/.claude/rules/demo.md"
  local out
  out="$("$REPO/bin/rule-copies" 'garde trouvée')" || fail "code non nul alors que le fragment existe"
  assert_contains "$out" ".claude/rules/demo.md:1:garde trouvée"
}

test_rule_copies_rejects_empty_or_multiline_fragment() {
  local rc=0
  "$REPO/bin/rule-copies" '' 2>/dev/null || rc=$?
  assert_eq "$rc" 2 "fragment vide"
  rc=0
  "$REPO/bin/rule-copies" $'a\nb' 2>/dev/null || rc=$?
  assert_eq "$rc" 2 "fragment multiligne"
}
