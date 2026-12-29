# shellcheck shell=bash
# shellcheck disable=SC2154

# Lignes de transcript JSONL.
t_prompt() { jq -nc --arg t "$1" '{type:"user",origin:{kind:"human"},message:{role:"user",content:$t}}'; }
t_humanizer() { jq -nc '{type:"assistant",message:{content:[{type:"tool_use",name:"Skill",input:{skill:"humanizer:humanizer"}}]}}'; }
t_tool_result() { jq -nc '{type:"user",message:{content:[{type:"tool_result",content:"ok"}]}}'; }
t_meta() { jq -nc '{type:"user",isMeta:true,message:{content:[{type:"text",text:"Base directory for this skill"}]}}'; }
t_notification() { jq -nc '{type:"user",origin:{kind:"task-notification"},message:{content:"<task-notification>"}}'; }
# Message tapé pendant que Claude travaille : écrit en pièce jointe, pas en ligne « user ».
t_queued_at() { jq -nc --arg ts "$1" --arg k "${2:-human}" '{type:"attachment",timestamp:$ts,
  attachment:{type:"queued_command",commandMode:"prompt",origin:{kind:$k},prompt:"a"}}'; }
t_compact() { jq -nc '{type:"user",isCompactSummary:true,message:{content:"This session is being continued"}}'; }

# Écrit les lignes données (sorties de t_*) dans le transcript du bac à sable.
transcript() { printf '%s\n' "$@" >"$SANDBOX/t.jsonl"; }

# run_humanizer <commande> : sortie du hook, transcript du bac à sable, session s1.
run_humanizer() {
  local json
  json="$(jq -nc --arg c "$1" --arg t "$SANDBOX/t.jsonl" --arg d "${HOOK_CWD:-/}" \
    '{session_id:"s1",tool_name:"Bash",transcript_path:$t,cwd:$d,tool_input:{command:$c}}')"
  XDG_RUNTIME_DIR="$SANDBOX" bash "$REPO/global/humanizer-hook.sh" <<<"$json"
}

# run_skill <skill> [champs jq ajoutés] : appel du hook sur l'outil Skill, session s1 ; affiche sa sortie.
run_skill() {
  local json
  json="$(jq -nc --arg s "$1" "{session_id:\"s1\",tool_name:\"Skill\",tool_input:{skill:\$s}} ${2:-}")"
  XDG_RUNTIME_DIR="$SANDBOX" bash "$REPO/global/humanizer-hook.sh" <<<"$json"
}

# Message tapé horodaté.
t_prompt_at() { t_prompt "$2" | jq -c --arg ts "$1" '.timestamp = $ts'; }

# Silence = sortie vide : jq n'imprime rien sur une entrée vide, d'où le repli sur {}.
decision() {
  local out
  out="$(run_humanizer "$1")"
  jq -r '.hookSpecificOutput.permissionDecision // "silence"' <<<"${out:-{\}}"
}

test_humanizer_denies_pr_create_without_passage() {
  transcript "$(t_prompt '/pr push')"
  local out
  out="$(run_humanizer 'gh pr create --title "x" --body-file /tmp/b.md')"
  assert_eq "$(jq -r .hookSpecificOutput.permissionDecision <<<"$out")" "deny" "décision"
  local reason
  reason="$(jq -r .hookSpecificOutput.permissionDecisionReason <<<"$out")"
  assert_contains "$reason" "humanizer:humanizer"
  assert_contains "$reason" "humanizer-writer"
  assert_contains "$reason" "# humanizer: sans objet"
  assert_contains "$reason" "# humanizer: déjà relu"
  assert_eq "$(jq -r '.hookSpecificOutput.updatedInput // "absent"' <<<"$out")" "absent" "pas de réécriture"
}

test_humanizer_allows_after_passage() {
  transcript "$(t_prompt '/pr push')" "$(t_humanizer)"
  assert_eq "$(decision 'gh pr create --body-file /tmp/b.md')" "deny" "passage du transcript, fichier jamais passé"
  assert_eq "$(decision 'git push --force-with-lease=b:abc origin b')" "silence" "squash"
}

test_humanizer_passage_before_last_prompt_denied() {
  transcript "$(t_prompt a)" "$(t_humanizer)" "$(t_prompt b)"
  assert_eq "$(decision 'gh pr create --body-file f')" "deny" "passage antérieur au message"
}

# reason <commande> : motif du refus du hook.
reason() { run_humanizer "$1" | jq -r '.hookSpecificOutput.permissionDecisionReason // ""'; }

test_humanizer_deny_names_cause() {
  transcript "$(t_prompt a)"
  assert_contains "$(reason 'gh pr create --body-file f')" "sans aucun passage"
  transcript "$(t_prompt a)" "$(t_humanizer)" "$(t_prompt b)"
  assert_contains "$(reason 'gh pr create --body-file f')" "précède le dernier message"
  transcript "$(t_prompt_at 2026-12-01T10:00:00.000Z b)"
  mkdir -p "$SANDBOX/claude-humanizer" && echo 2026-12-01T09:00:00.000Z >"$SANDBOX/claude-humanizer/s1"
  assert_contains "$(reason 'gh pr create --body-file f')" "précède le dernier message"
}

# Le corps d'un heredoc est du texte : un point de publication qu'il cite ne publie rien. La ligne qui ouvre le heredoc
# et celles qui suivent sa fin restent lues.
test_humanizer_heredoc_body_not_read_as_command() {
  transcript "$(t_prompt a)"
  local cite=$'- le hook refuse un `gh api repos/o/r/pulls/1/comments --input $F`\n- et `gh pr create --body-file f`'
  assert_eq "$(decision "cat >>/tmp/lecons.md <<'EOF'"$'\n'"$cite"$'\nEOF')" "silence" "heredoc entre apostrophes"
  assert_eq "$(decision "cat >/tmp/x.md <<EOF"$'\n'"$cite"$'\nEOF\necho fin')" "silence" "heredoc nu, ligne après"
  assert_eq "$(decision $'cat >/tmp/x.md <<-"EOF"\n\tgh pr create --body-file f\n\tEOF')" "silence" "<<- et tabulations"
  assert_eq "$(decision $'cat >/tmp/x.md <<-EOF\n\tx\n\tEOF\ngh pr create --body-file f')" "deny" \
    "publication après la fin d'un <<-"
  assert_eq "$(decision $'gh api repos/o/r/issues/1/comments --input - <<\'EOF\'\n{"body":"x"}\nEOF')" "deny" \
    "la ligne qui ouvre le heredoc publie"
  assert_eq "$(decision $'cat >/tmp/x.md <<EOF\nx\nEOF\ngh pr create --body-file /tmp/x.md')" "deny" \
    "publication après la fin du heredoc"
  assert_eq "$(decision $'cat <<<"x"\ngh pr create --body-file f')" "deny" "<<< n'ouvre pas de heredoc"
  assert_eq "$(decision $'grep -n \'<<EOF\' x.sh\ngh pr create --body-file f')" "deny" \
    "<<EOF cité sans heredoc : la suite reste lue"
  assert_eq "$(decision $'cat <<END-OF >f\nx\nEND-OF\ngh pr create --body-file f')" "deny" \
    "délimiteur avec tiret : la suite reste lue"
}

test_humanizer_deny_without_passage_names_published_file() {   # le JSON publié, pas les .md qui le composent
  transcript "$(t_prompt a)"
  assert_contains "$(reason 'gh api repos/o/r/pulls/1/reviews --input /tmp/review.json')" \
    "Fichier publié à confier à l'agent humanizer-writer : /tmp/review.json"
  transcript "$(t_prompt a)" "$(t_humanizer)" "$(t_prompt b)"
  assert_contains "$(reason 'gh pr comment 1 --body-file /tmp/a.md && gh pr comment 1 --body-file /tmp/b.md')" \
    "humanizer-writer : /tmp/a.md /tmp/b.md"
  assert_not_contains "$(reason 'git push --force-with-lease=b:abc origin b')" "Fichier publié"
  # chemin fait d'une variable : humanizer-writer ne le résout pas, la cause dédiée vient d'abord
  local r
  # shellcheck disable=SC2016 # $D reste littéral : c'est la commande que lit le hook
  r="$(reason 'gh api repos/o/r/pulls/1/reviews -F body=@$D/x.md')"
  assert_contains "$r" "chemin fait d'une variable"
  assert_not_contains "$r" "Fichier publié à confier"
  transcript "$(t_prompt a)"
  # shellcheck disable=SC2016 # backticks littéraux : c'est la commande que lit le hook
  r="$(reason 'gh pr comment 1 --body-file `mktemp`')"
  assert_contains "$r" "chemin fait d'une variable"
  assert_not_contains "$r" "Fichier publié à confier"
  assert_contains "$(cat "$REPO/global/agents/humanizer-writer.md")" "si le texte paraît déjà propre"
}

test_humanizer_non_prompt_entries_are_not_a_bound() {
  transcript "$(t_prompt a)" "$(t_tool_result)" "$(t_meta)" "$(t_humanizer)" "$(t_tool_result)" "$(t_meta)" \
    "$(t_notification)" "$(t_compact)"
  assert_eq "$(decision 'git push --force-with-lease=b:s origin b')" "silence" "seul un message tapé borne"
}

test_humanizer_sidechain_passage_ignored() {
  transcript "$(t_prompt a)" "$(t_humanizer | jq -c '.isSidechain = true')"
  assert_eq "$(decision 'git push --force-with-lease=b:s origin b')" "deny" "passage d'un sous-agent"
}

test_humanizer_pr_edit_body_or_title_only() {
  transcript "$(t_prompt a)"
  assert_eq "$(decision 'rtk gh pr edit 12 --body-file f')" "deny" "--body-file"
  assert_eq "$(decision 'gh pr edit 12 --body "x"')" "deny" "--body"
  assert_eq "$(decision 'gh pr edit 12 -t "Titre"')" "deny" "-t"
  assert_eq "$(decision 'gh pr edit 12 --title "Titre"')" "deny" "--title"
  assert_eq "$(decision 'gh pr edit 12 --add-reviewer bob')" "silence" "--add-reviewer"
}

test_humanizer_denies_review_replies() {
  transcript "$(t_prompt a)"
  assert_eq "$(decision 'gh pr comment 12 --body-file f')" "deny" "comment"
  assert_eq "$(decision 'gh api repos/o/r/pulls/12/comments/34/replies -F body=@f')" "deny" "replies"
  assert_eq "$(decision 'gh api repos/o/r/pulls/12/reviews --input f')" "deny" "reviews --input"
  assert_eq "$(decision 'gh api -X POST repos/o/r/pulls/12/reviews -f event=COMMENT')" "deny" "reviews -X POST"
  assert_eq "$(decision 'gh api -X POST repos/o/r/pulls/12/reviews')" "deny" "reviews -X POST sans champ"
}

test_humanizer_denies_pr_review_body() {
  transcript "$(t_prompt a)"
  assert_eq "$(decision 'gh pr review 12 --comment -b "x"')" "deny" "-b"
  assert_eq "$(decision 'gh pr review 12 --approve --body-file f')" "deny" "--body-file"
  assert_eq "$(decision 'gh pr review 12 --approve')" "silence" "sans corps"
}

test_humanizer_denies_force_push_and_merge() {
  transcript "$(t_prompt a)"
  assert_eq "$(decision 'git push --force-with-lease=b:abc origin b')" "deny" "push forcé"
  assert_eq "$(decision 'git -C ../wt push --force-with-lease=b:abc origin b')" "deny" "git -C"
  assert_eq "$(decision 'git -C "../un arbre" -c a=b --no-pager push -f')" "deny" "options de git, -f"
  assert_eq "$(decision 'rtk git push --force origin b')" "deny" "rtk"
  assert_eq "$(decision 'git --git-dir ../d/.git --work-tree ../d push --force-with-lease')" "deny" "--git-dir, --work-tree"
  assert_eq "$(decision 'git -c user.name="A B" push --force-with-lease')" "deny" "valeur entre guillemets avec espace"
  assert_eq "$(decision 'git --git-dir="../d e/.git" push --force')" "deny" "option=valeur avec espace"
  assert_eq "$(decision 'git --namespace n --config-env a=B push -f')" "deny" "--namespace, --config-env"
  # shellcheck disable=SC2016 # la substitution reste dans la commande jugée
  {
    assert_eq "$(decision 'git -C $(git rev-parse --show-toplevel) push --force-with-lease')" "deny" 'valeur $(…)'
    assert_eq "$(decision 'git -C "$(dirname "a b")" push --force-with-lease')" "deny" 'valeur "$(…)", guillemets internes'
    assert_eq "$(decision 'git -C `git rev-parse --show-toplevel` push -f')" "deny" "valeur entre accents graves"
    assert_eq "$(decision 'git -C "`dirname "a b"`" push -f')" "deny" "accents graves, guillemets internes"
    assert_eq "$(decision 'git -C ${D:-a b} push -f')" "deny" 'valeur ${…}'
  }
  assert_eq "$(decision 'git push --force origin b')" "deny" "--force"
  assert_eq "$(decision 'git push origin b --force')" "deny" "--force en fin"
  assert_eq "$(decision 'git push -f origin b')" "deny" "-f"
  assert_eq "$(decision 'git push -uf origin b')" "deny" "-uf"
  assert_eq "$(decision 'git push origin +b')" "deny" "+ref"
  assert_eq "$(decision 'git push origin "+b:b"')" "deny" "+ref entre guillemets"
  assert_eq "$(decision 'gh pr merge 12 --rebase')" "deny" "merge"
  assert_eq "$(decision 'gh api -X PUT repos/o/r/pulls/12/merge-async -f merge_method=rebase')" "deny" "merge-async"
  assert_eq "$(decision 'gh api -X PUT repos/o/r/pulls/12/merge')" "deny" "merge synchrone"
}

test_humanizer_silent_on_non_publication() {
  transcript "$(t_prompt a)"
  assert_eq "$(decision 'git push origin feat/x')" "silence" "push simple"
  assert_eq "$(decision 'git push -u --follow-tags origin fix/force-f')" "silence" "push sans forçage"
  assert_eq "$(decision 'git push -o ci.skip origin feat/x')" "silence" "push -o"
  assert_eq "$(decision 'git -c push.x=1 push origin feat/x')" "silence" "option avant push"
  assert_eq "$(decision 'git stash push -u -m "fix -f"')" "silence" "stash push"
  assert_eq "$(decision 'git stash push -q -- +page.svelte')" "silence" "stash push +fichier"
  assert_eq "$(decision 'git commit -m "doc: push --force interdit, push +ref aussi"')" "silence" "message de commit"
  assert_eq "$(decision 'git fetch origin +main:main')" "silence" "fetch +ref"
  assert_eq "$(decision 'git push origin feat/x && rm -f x')" "silence" "-f d'une autre commande"
  assert_eq "$(decision 'git commit -m wip')" "silence" "commit"
  assert_eq "$(decision 'gh pr view 12')" "silence" "view"
  assert_eq "$(decision 'gh api repos/o/r/pulls/12/comments')" "silence" "lecture comments"
  assert_eq "$(decision 'gh api repos/o/r/pulls/12/merge')" "silence" "lecture merge"
  assert_eq "$(decision 'gh api repos/o/r/pulls/12/reviews --paginate')" "silence" "lecture reviews"
  assert_eq "$(decision "gh api graphql -f query='{ reviewThreads }'")" "silence" "graphql"
  assert_eq "$(decision 'gh api repos/o/r/issues/12/comments --paginate')" "silence" "lecture issues/comments"
  assert_eq "$(decision 'gh pr close 12')" "silence" "close sans commentaire"
  assert_eq "$(decision 'gh pr close 12 -d')" "silence" "close -d"
  assert_eq "$(decision "gh api repos/o/r/pulls/12/comments --paginate --jq '.[].id' | cut -f1")" "silence" "lecture | cut -f"
  assert_eq "$(decision "gh api repos/o/r/issues/12/comments --paginate --jq '.[].body' | grep -F x")" "silence" "lecture | grep -F"
}

test_humanizer_denies_pr_close_comment() {
  transcript "$(t_prompt a)"
  assert_eq "$(decision 'gh pr close 12 --comment "x"')" "deny" "--comment"
  assert_eq "$(decision 'gh pr close 12 -c "x"')" "deny" "-c"
}

test_humanizer_denies_issue_comment() {
  transcript "$(t_prompt a)"
  assert_eq "$(decision 'gh issue comment 167 --body-file f')" "deny" "issue comment"
  assert_eq "$(decision 'rtk gh issue close 167 --comment "x"')" "deny" "issue close --comment"
  assert_eq "$(decision 'gh issue close 167 -c "x"')" "deny" "issue close -c"
  assert_eq "$(decision 'gh issue close 167 -r completed')" "silence" "issue close sans commentaire"
  assert_eq "$(decision 'gh issue view 167 --comments')" "silence" "issue view --comments"
}

test_humanizer_denies_issue_create_edit_with_body() {
  transcript "$(t_prompt a)"
  assert_eq "$(decision 'gh issue create --title "x" --body-file f')" "deny" "create --body-file"
  assert_eq "$(decision 'rtk gh issue create -t x --body "y"')" "deny" "create --body"
  assert_eq "$(decision 'gh issue create -t x -F f')" "deny" "create -F"
  assert_eq "$(decision 'gh issue create -t x -b "y"')" "deny" "create -b"
  assert_eq "$(decision 'gh issue edit 172 --body-file f')" "deny" "edit --body-file"
  assert_eq "$(decision 'gh issue edit 172 -b "y"')" "deny" "edit -b"
  assert_eq "$(decision 'gh issue edit 172 --add-label bug')" "silence" "edit sans corps"
  assert_eq "$(decision 'gh issue create -t x -l bug')" "silence" "create sans corps"
  assert_eq "$(decision 'gh issue list --search "body"')" "silence" "list"
}

test_humanizer_denies_api_comments() {
  transcript "$(t_prompt a)"
  assert_eq "$(decision 'gh api repos/o/r/pulls/12/comments -f body=x')" "deny" "pulls/N/comments"
  assert_eq "$(decision 'gh api repos/o/r/issues/12/comments -F body=@f')" "deny" "issues/N/comments"
  assert_eq "$(decision 'gh api -X PATCH repos/o/r/issues/comments/9 -F body=@f')" "deny" "PATCH issues/comments/id"
  # shellcheck disable=SC2016 # $ID est du texte de commande, pas à développer
  assert_eq "$(decision 'gh api -X PATCH "repos/o/r/issues/comments/$ID" -F body=@f')" "deny" "id en variable"
  assert_eq "$(decision 'gh api repos/o/r/pulls/12/comments?per_page=1 -f body=x')" "deny" "chaîne de requête"
}

test_humanizer_denies_glued_short_options() {
  transcript "$(t_prompt a)"
  assert_eq "$(decision 'gh pr edit 12 -b"x"')" "deny" "edit -b collé"
  assert_eq "$(decision 'gh pr edit 12 -tTitre')" "deny" "edit -t collé"
  assert_eq "$(decision 'gh pr review 12 -cb "x"')" "deny" "review groupé"
  assert_eq "$(decision 'gh pr review 12 -Ff')" "deny" "review -F collé"
  assert_eq "$(decision 'gh pr close 12 -dc "x"')" "deny" "close groupé"
  assert_eq "$(decision 'gh api repos/o/r/pulls/12/comments -fbody=x')" "deny" "api -f collé"
  assert_eq "$(decision 'gh api -XPOST repos/o/r/pulls/12/reviews')" "deny" "api -X collé"
  assert_eq "$(decision 'gh pr review 12 -a')" "silence" "review -a sans corps"
}

test_humanizer_compound_call_denied() {
  transcript "$(t_prompt a)"
  assert_eq "$(decision 'git add f && git commit -m x && git push --force-with-lease=b:s origin b')" "deny" "un point suffit"
}

test_humanizer_line_continuation_denied() {
  transcript "$(t_prompt a)"
  assert_eq "$(decision $'gh pr edit 12 \\\n  --body-file f')" "deny" "option sur la ligne suivante"
}

test_humanizer_markers() {
  transcript "$(t_prompt a)"
  assert_eq "$(decision 'gh pr create --body-file f # humanizer: sans objet')" "silence" "sans objet"
  assert_eq "$(decision 'git push --force-with-lease=b:s origin b # humanizer: sans objet')" "silence" "rebase"
  assert_eq "$(decision 'gh pr comment 12 --body-file f # humanizer: déjà relu')" "silence" "déjà relu"
  assert_eq "$(decision 'gh pr comment 12 --body-file f # humanizer: plus tard')" "deny" "marqueur inconnu"
}

test_humanizer_approved_text_needs_marker() {
  transcript "$(t_prompt a)" "$(t_humanizer)" "$(t_prompt ok)"
  assert_eq "$(decision 'gh pr comment 12 --body-file f # humanizer: déjà relu')" "silence" "approuvé, marqué"
  assert_eq "$(decision 'gh pr comment 12 --body-file f')" "deny" "approuvé, sans marqueur"
}

test_humanizer_marker_inside_script() {
  transcript "$(t_prompt a)"
  local script
  local head=$'bash ~/.claude/profile.sh require-token || exit 1\n'
  script=$'F=/tmp/pr-risk-3.md\nID=$(gh api "repos/o/r/issues/3/comments" --paginate \\\n  --jq ".[] | .id" | head -1)\nif [ -n "$ID" ]; then\n  gh api -X PATCH "repos/o/r/issues/comments/$ID" -F body=@"$F"\nelse\n  gh pr comment 3 -R o/r --body-file "$F"\nfi'
  assert_eq "$(decision "$head$script")" "deny" "script pr-risk sans marqueur"
  assert_eq "$(decision "$head"$'# humanizer: sans objet\n'"$script")" "silence" "marqueur en 2e ligne"
}

test_humanizer_skill_call_noted_before_transcript() {
  transcript "$(t_prompt_at 2000-01-01T00:00:00.000Z a)"
  assert_eq "$(decision 'gh pr merge 12 --rebase')" "deny" "rien de noté"
  assert_eq "$(run_skill humanizer:humanizer)" "" "Skill laissé passer"
  assert_eq "$(decision 'gh pr merge 12 --rebase')" "silence" "passage noté, transcript en retard"
  transcript "$(t_prompt_at 2999-01-01T00:00:00.000Z b)"
  assert_eq "$(decision 'gh pr merge 12 --rebase')" "deny" "message tapé après le passage noté"
  transcript "$(t_prompt b)"
  assert_eq "$(decision 'gh pr merge 12 --rebase')" "deny" "message sans horodatage"
}

test_humanizer_skill_call_not_noted() {
  transcript "$(t_prompt_at 2000-01-01T00:00:00.000Z a)"
  run_skill superpowers:brainstorming >/dev/null
  run_skill humanizer:humanizer '| .agent_id = "a1"' >/dev/null
  run_skill humanizer:humanizer '| .session_id = "../x"' >/dev/null
  assert_eq "$(decision 'gh pr merge 12 --rebase')" "deny" "autre skill, sous-agent, session invalide"
  assert_eq "$(find "$SANDBOX" -name x | wc -l)" "0" "rien écrit hors du dossier"
}

test_humanizer_writer_skill_call_noted() {
  local d
  d="$(nospace_dir)"
  touch "$d/f.md"
  transcript "$(t_prompt_at 2000-01-01T00:00:00.000Z a)"
  assert_eq "$(run_skill humanizer:humanizer "| .agent_id = \"a1\" | .agent_type = \"humanizer-writer\"
    | .tool_input.args = \"$d/f.md\"")" "" "Skill laissé passer"
  assert_eq "$(decision "gh pr create --body-file $d/f.md")" "silence" "passage de l'agent noté"
  transcript "$(t_prompt_at 2999-01-01T00:00:00.000Z b)"
  assert_eq "$(decision "gh pr create --body-file $d/f.md")" "deny" "message tapé après le passage de l'agent"
  rm -rf "$d"
}

test_humanizer_writer_other_calls_not_noted() {
  transcript "$(t_prompt_at 2000-01-01T00:00:00.000Z a)"
  run_skill humanizer:humanizer '| .agent_id = "a1" | .agent_type = "general-purpose"' >/dev/null
  run_skill humanizer:humanizer '| .agent_id = "a1" | .agent_type = "x-humanizer-writer"' >/dev/null
  run_skill humanizer:humanizer '| .agent_id = "a1"' >/dev/null
  run_skill superpowers:brainstorming '| .agent_id = "a1" | .agent_type = "humanizer-writer"' >/dev/null
  run_skill humanizer:humanizer '| .agent_id = "a1" | .agent_type = "humanizer-writer" | .session_id = "../x"' \
    >/dev/null
  assert_eq "$(decision 'gh pr merge 12 --rebase')" "deny" \
    "autre agent, nom approchant, sans agent_type, autre skill, session invalide"
  assert_eq "$(find "$SANDBOX" -name x | wc -l)" "0" "rien écrit hors du dossier"
}

# nospace_dir : dossier jetable sans espace (la garde ne lit pas un chemin avec espace, spec R1).
nospace_dir() { mktemp -d "${TMPDIR:-/tmp}/humanizer-test.XXXXXX"; }

# mark_lines : lignes de la marque de la session s1.
mark_lines() { cat "$SANDBOX/claude-humanizer/s1"; }

test_humanizer_mark_lists_passed_files() {
  local d
  d="$(nospace_dir)"
  touch "$d/f.md" "$d/g.md" "$HOME/h.md"
  run_skill humanizer:humanizer "| .tool_input.args = \"$d/f.md et $d/g.md\"" >/dev/null
  run_skill humanizer:humanizer "| .tool_input.args = \"réécris $d/f.md. puis\\n$d/g.md\`: ~/h.md)\"" >/dev/null
  run_skill humanizer:humanizer "| .tool_input.args = \"\`$d/f.md\` (\\\"$d/g.md\\\") '~/h.md' fichier=$d/f.md\"" \
    >/dev/null
  run_skill humanizer:humanizer '| .tool_input.args = "texte en ligne /nulle/part.md"' >/dev/null
  run_skill humanizer:humanizer >/dev/null
  local ts='[0-9-]+T[0-9:.]+Z'
  assert_eq "$(mark_lines | head -n 9 | sed -E "s/^$ts //")" "$d/f.md
$d/g.md
$d/f.md
$d/g.md
$HOME/h.md
$d/f.md
$d/g.md
$HOME/h.md
$d/f.md" "un chemin par ligne, ponctuation de début et de fin et clé= retirées, ~/ développé"
  assert_eq "$(mark_lines | tail -n +10 | grep -cE "^$ts$")" "2" "sans fichier : horodatage seul"
  assert_eq "$(mark_lines | wc -l)" "11" "une ligne par fichier ou par passage sans fichier"
  rm -rf "$d"
}

test_humanizer_mark_appends_last_line_counts() {
  local d
  d="$(nospace_dir)"
  touch "$d/f.md"
  mkdir -p "$SANDBOX/claude-humanizer"
  printf '2026-12-01T09:00:00.000Z %s\n2026-12-01T11:00:00.000Z\n' "$d/f.md" >"$SANDBOX/claude-humanizer/s1"
  transcript "$(t_prompt_at 2026-12-01T10:00:00.000Z a)"
  assert_eq "$(decision 'git push --force-with-lease=b:s origin b')" "silence" "dernière ligne postérieure"
  run_skill humanizer:humanizer "| .tool_input.args = \"$d/f.md\"" >/dev/null
  assert_eq "$(mark_lines | wc -l)" "3" "la marque s'ajoute"
  rm -rf "$d"
}

test_humanizer_fail_open() {
  local out code=0
  out="$(bash "$REPO/global/humanizer-hook.sh" <<<'pas du json')" || code=$?
  assert_eq "$out|$code" "|0" "entrée invalide"
  out="$(bash "$REPO/global/humanizer-hook.sh" <<<'{"tool_input":{"command":"gh pr create --body-file f"}}')" || code=$?
  assert_eq "$out|$code" "|0" "sans transcript_path"
  mkdir -m 500 "$SANDBOX/ro"
  out="$(XDG_RUNTIME_DIR="$SANDBOX/ro" bash "$REPO/global/humanizer-hook.sh" 2>/dev/null \
    <<<'{"session_id":"s1","tool_name":"Skill","tool_input":{"skill":"humanizer:humanizer"}}')" || code=$?
  assert_eq "$out|$code" "|0" "Skill, dossier non inscriptible"
  chmod 700 "$SANDBOX/ro"
  rm -f "$SANDBOX/t.jsonl"
  assert_eq "$(decision 'gh pr create --body-file f')" "silence" "transcript absent"
  transcript "$(t_prompt a)" 'ligne {cassée' "$(t_humanizer)"
  assert_eq "$(decision 'git push --force-with-lease=b:s origin b')" "silence" "ligne invalide sautée"
  transcript "$(t_prompt a)" '123' '"x"'
  assert_eq "$(decision 'gh pr create --body-file f')" "deny" "ligne non objet sautée, jugement tenu"
}

test_humanizer_writer_agent_header() {
  local f="$REPO/global/agents/humanizer-writer.md"
  assert_eq "$(sed -n 's/^name: //p' "$f")" "humanizer-writer" "nom = agent_type lu par le hook"
  assert_eq "$(sed -n 's/^model: //p' "$f")" "sonnet" "modèle"
  assert_eq "$(sed -n 's/^tools: //p' "$f")" "Skill, Read, Write, Edit, Glob" "outils, sans Bash"
  assert_contains "$(sed -n 's/^description: //p' "$f")" "Lancer avec model sonnet, passé explicitement"
  # repli du CLAUDE.md global : le passage est déjà noté quand l'agent répond Non réécrit
  assert_contains "$(cat "$REPO/global/CLAUDE.md")" \
    "answers \`Non réécrit\`, run the text through the \`humanizer:humanizer\` skill instead"
  assert_contains "$(sed -n 's/^description: //p' "$f")" "le ou les fichiers donnés"
  assert_contains "$(cat "$f")" "chemin absolu de chaque fichier dans les args"
  assert_contains "$(cat "$f")" "contenir que des textes à publier"
  assert_contains "$(cat "$REPO/global/CLAUDE.md")" "with the file's absolute path as the skill's args"
  # sans statut à lui, un fichier relu et laissé tel quel était annoncé « Réécrit » (ou « Non réécrit », repli inutile)
  assert_contains "$(cat "$f")" "\`Inchangé : <fichier> — relu, rien à corriger\` : lu en entier après l'appel du skill"
  assert_contains "$(cat "$f")" "\`Réécrit : <fichier>\` : passage complet, un \`Write\` ou un \`Edit\` réussi"
  assert_contains "$(cat "$f")" "\`Non réécrit : <fichier> — <cause>\` : le passage a échoué"
  assert_contains "$(cat "$f")" "ce qui est arrivé à ce fichier, même si le brief demande de le réécrire"
}

# run_skill_on <fichier…> : passage de humanizer-writer qui cite ces fichiers dans ses args.
run_skill_on() {
  run_skill humanizer:humanizer "| .agent_id = \"a1\" | .agent_type = \"humanizer-writer\"
    | .tool_input.args = \"$*\"" >/dev/null
}

# shellcheck disable=SC2016
test_humanizer_reads_path_in_command_substitution() {
  local d
  d="$(nospace_dir)"
  touch "$d/f.md" "$d/g.md"
  transcript "$(t_prompt_at 2000-01-01T00:00:00.000Z a)"
  run_skill_on "$d/f.md"
  local form cmd
  for form in 'u="$(gh issue create --title x --body-file %s)"' 'u=$(gh issue create --title x --body-file %s)' \
    'u="$(gh issue create --title x --body-file "%s")"' 'u="$(gh issue create --title x --body-file=%s)"' \
    'u="$(gh api repos/o/r/issues/1/comments -F body=@%s)"' 'echo "$(echo $(gh pr comment 1 --body-file %s))"'; do
    # shellcheck disable=SC2059
    printf -v cmd "$form" "$d/f.md"
    assert_eq "$(decision "$cmd")" "silence" "fichier passé : $form"
    # shellcheck disable=SC2059
    printf -v cmd "$form" "$d/g.md"
    assert_eq "$(decision "$cmd")" "deny" "fichier non passé : $form"
  done
  assert_eq "$(decision 'u="$(gh pr comment 1 --body-file -)"')" "deny" "entrée standard dans \$(…)"
  assert_eq "$(decision 'bash -c "gh pr comment 1 --body-file -"')" "deny" "entrée standard dans bash -c"
  assert_eq "$(decision 'u="$(gh pr create --title "x" --body "texte")"')" "deny" "corps écrit dans \"\$(…)\""
  assert_eq "$(decision 'u="$(gh pr comment 1 -b "texte")"')" "deny" "-b dans \"\$(…)\""
  assert_eq "$(decision "gh pr create --title \"\$(cat t)\" --body-file $d/f.md")" "silence" "titre en \"\$(…)\""
  assert_contains "$(reason "gh pr comment 1 --body-file '$d/f.md)'")" "$d/f.md)"
  rm -rf "$d"
}

# shellcheck disable=SC2016
test_humanizer_api_path_last_in_command_substitution() {
  transcript "$(t_prompt a)"
  assert_eq "$(decision 'u=$(gh api -X POST -F body=@/tmp/g.md repos/o/r/issues/1/comments)')" "deny" "commentaire"
  assert_eq "$(decision 'u=$(gh api -X PUT repos/o/r/pulls/1/merge)')" "deny" "merge"
}

test_humanizer_file_needs_its_passage() {
  local d
  d="$(nospace_dir)"
  touch "$d/f.md" "$d/g.md"
  transcript "$(t_prompt_at 2000-01-01T00:00:00.000Z a)"
  run_skill_on "$d/f.md"
  assert_eq "$(decision "gh pr create --body-file $d/f.md")" "silence" "fichier passé"
  assert_eq "$(decision "gh issue comment 3 --body-file $d/g.md")" "deny" "autre fichier (#201)"
  assert_contains "$(reason "gh issue comment 3 --body-file $d/g.md")" "$d/g.md"
  assert_contains "$(reason "gh issue comment 3 --body-file $d/g.md")" "propre passage"
  assert_eq "$(decision "gh pr create --body-file $d/f.md && gh pr comment 1 --body-file $d/g.md")" "deny" \
    "deux fichiers publiés, un seul passé"
  run_skill_on "$d/g.md"
  assert_eq "$(decision "gh pr comment 1 --body-file $d/f.md && gh pr comment 1 --body-file $d/g.md")" \
    "silence" "deux passages, deux publications"
  # Le hook lit la commande avant le shell : chemin fait d'une variable refusé, la raison demande le chemin clair.
  local cmd="S=$d; gh pr create --body-file \"\$S/f.md\""
  assert_eq "$(decision "$cmd")" "deny" "chemin fait d'une variable"
  assert_contains "$(reason "$cmd")" ": \$S/f.md (" # tel qu'écrit, sans le cwd devant
  assert_contains "$(reason "$cmd")" "chemin absolu en clair"
  assert_not_contains "$(reason "$cmd")" "propre passage"
  rm -rf "$d"
}

# Session lancée par une autre session : aucun message tapé, le passage de l'agent n'est pas dans le transcript.
test_humanizer_passage_without_typed_prompt() {
  local d
  d="$(nospace_dir)"
  touch "$d/f.md" "$d/g.md"
  transcript "$(t_meta)"
  assert_eq "$(decision "gh pr create --body-file $d/f.md")" "deny" "aucun passage"
  assert_eq "$(decision 'gh pr merge 12 --rebase')" "deny" "aucun passage, publication sans fichier"
  run_skill_on "$d/f.md"
  assert_eq "$(decision "gh pr create --body-file $d/f.md")" "silence" "fichier passé"
  assert_eq "$(decision "gh pr create --body-file $d/g.md")" "deny" "autre fichier"
  assert_contains "$(reason "gh pr create --body-file $d/g.md")" "propre passage"
  transcript "$(t_meta)" "$(t_prompt a)"
  assert_eq "$(decision "gh pr create --body-file $d/f.md")" "deny" "message tapé sans horodatage"
  transcript "$(t_meta)" "$(t_queued_at 2099-01-01T00:00:00.000Z)"
  assert_eq "$(decision "gh pr create --body-file $d/f.md")" "deny" "message tapé pendant un tour, après le passage"
  transcript "$(t_meta)" "$(t_queued_at 2099-01-01T00:00:00.000Z peer)"
  assert_eq "$(decision "gh pr create --body-file $d/f.md")" "silence" "message d'une autre session"
  rm -rf "$d"
}

test_humanizer_inline_body_denied() {
  local d
  d="$(nospace_dir)"
  touch "$d/f.md"
  transcript "$(t_prompt_at 2000-01-01T00:00:00.000Z a)"
  run_skill_on "$d/f.md"
  local c
  for c in 'gh pr comment 1 --body "y"' 'gh issue create -t x -b "y"' 'gh pr close 1 -c "x"' \
    'gh issue close 1 --comment "x"' 'gh api repos/o/r/issues/1/comments -f body=x' \
    "gh api repos/o/r/issues/1/comments -F 'body=texte'" 'gh pr comment 1 --body-file -' \
    'gh api repos/o/r/pulls/1/reviews --input -' 'gh api repos/o/r/issues/1/comments -F body=@-' \
    'gh pr create --title "x" --body "y"' 'gh pr comment 1 -b"x"'; do
    assert_eq "$(decision "$c")" "deny" "$c"
  done
  assert_eq "$(decision "gh pr create --title \"Fix -verbose flag\" --body-file $d/f.md")" "silence" \
    "titre qui cite une option en b"
  assert_eq "$(decision "gh pr create --title 'a --body b' --body-file $d/f.md")" "silence" \
    "titre qui cite --body"
  assert_contains "$(reason 'gh pr comment 1 --body "y"')" "écrit dans la commande"
  assert_eq "$(decision 'gh pr comment 1 --body "y" # humanizer: déjà relu')" "silence" "déjà relu"
  assert_eq "$(decision 'gh api -X PUT repos/o/r/pulls/1/merge-async -f merge_method=rebase')" "silence" \
    "merge-async (R3)"
  assert_eq "$(decision "gh pr review 1 --comment --body-file $d/f.md")" "silence" "--comment de review"
  rm -f "$SANDBOX/t.jsonl"
  assert_eq "$(decision 'gh pr comment 1 --body "y"')" "deny" "transcript illisible"
  rm -rf "$d"
}

test_humanizer_published_file_forms() {
  local d
  d="$(nospace_dir)"
  touch "$d/f.md"
  transcript "$(t_prompt_at 2000-01-01T00:00:00.000Z a)"
  run_skill_on "$d/f.md"
  assert_eq "$(decision "gh pr create --title \"x\" --body-file \"$d/f.md\"")" "silence" "titre, guillemets"
  assert_eq "$(decision "gh pr edit 1 --body-file=$d/f.md")" "silence" "--body-file="
  assert_eq "$(decision "gh issue create -t x -F $d/f.md")" "silence" "-F de gh issue"
  assert_eq "$(decision "gh api repos/o/r/pulls/1/reviews --input $d/f.md -F event=COMMENT")" "silence" \
    "--input, -F champ sans @"
  assert_eq "$(decision "gh api repos/o/r/issues/1/comments -F body=@$d/f.md")" "silence" "-F body=@"
  assert_eq "$(decision "gh api repos/o/r/issues/1/comments --field body=@$d/f.md")" "silence" "--field body=@"
  assert_eq "$(HOOK_CWD="$d" decision 'gh pr comment 1 --body-file f.md')" "silence" "relatif au cwd"
  assert_eq "$(HOOK_CWD=/ decision 'gh pr comment 1 --body-file f.md')" "deny" "relatif, autre cwd"
  touch "$d/g.md"
  local cmd
  for cmd in "gh api repos/o/r/pulls/1/reviews --input $d/g.md" "gh issue create -t x -F $d/g.md" \
    "gh pr edit 1 --body-file=$d/g.md" "gh api repos/o/r/issues/1/comments -F body=@$d/g.md"; do
    assert_eq "$(decision "$cmd")" "deny" "non passé : $cmd"
    assert_contains "$(reason "$cmd")" "$d/g.md"
  done
  rm -rf "$d"
}

test_humanizer_file_passage_before_prompt_denied() {
  local d
  d="$(nospace_dir)"
  touch "$d/f.md"
  transcript "$(t_prompt_at 2000-01-01T00:00:00.000Z a)"
  run_skill_on "$d/f.md"
  transcript "$(t_prompt_at 2000-01-01T00:00:00.000Z a)" "$(t_humanizer)" "$(t_prompt_at 2999-01-01T00:00:00.000Z b)" \
    "$(t_humanizer)"
  assert_eq "$(decision "gh pr create --body-file $d/f.md")" "deny" "passage du fichier antérieur au message"
  transcript "$(t_prompt b)" "$(t_humanizer)"
  assert_eq "$(decision "gh pr create --body-file $d/f.md")" "deny" "message sans horodatage"
  rm -rf "$d"
}

test_humanizer_fileless_passage_not_for_file() {
  local d
  d="$(nospace_dir)"
  touch "$d/f.md"
  transcript "$(t_prompt_at 2000-01-01T00:00:00.000Z a)"
  run_skill humanizer:humanizer '| .tool_input.args = "texte en ligne"' >/dev/null
  assert_eq "$(decision "gh pr create --body-file $d/f.md")" "deny" "passage sans fichier"
  assert_eq "$(decision 'git push --force-with-lease=b:s origin b')" "silence" "push forcé (R3)"
  assert_eq "$(decision 'gh pr merge 12 --rebase')" "silence" "merge sans fichier (R3)"
  rm -rf "$d"
}

test_humanizer_old_mark_format() {
  local d
  d="$(nospace_dir)"
  touch "$d/f.md"
  transcript "$(t_prompt_at 2026-12-01T10:00:00.000Z a)"
  mkdir -p "$SANDBOX/claude-humanizer" && echo 2026-12-01T11:00:00.000Z >"$SANDBOX/claude-humanizer/s1"
  assert_eq "$(decision 'gh pr merge 12 --rebase')" "silence" "ancienne marque : passage sans fichier"
  assert_eq "$(decision "gh pr create --body-file $d/f.md")" "deny" "ancienne marque : aucun fichier"
  rm -rf "$d"
}
