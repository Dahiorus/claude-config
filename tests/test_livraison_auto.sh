# shellcheck shell=bash
# Livraison automatique (spec 2026-12-07-livraison-auto) : phrases de garde de push.md, feature et bugfix.

# push.md et ses fichiers de cas (push-draft.md, push-suite.md)
LIVRAISON_PUSH="$REPO_SRC/global/skills/pr"
# Gardes qui doivent rester dans push.md : un fichier de cas ne se lit que si elles laissent passer.
LIVRAISON_PUSH_MAIN="$LIVRAISON_PUSH/push.md"

test_livraison_auto_push_conditions() {
  local t
  t="$(cat "$LIVRAISON_PUSH_MAIN")"
  assert_contains "$t" "## Push automatique"
  assert_contains "$t" "quel que soit le niveau de criticité (\`pr-risk\`)"
  assert_contains "$t" "Une condition manque → arrêt, rapport avec \`/pr push\` prêt à copier"
  assert_contains "$t" "le push part sans redemander"
  assert_contains "$t" "aucun « à trancher » en attente dans \`final-review.md\`"
  assert_contains "$t" "pas de PR en draft pour la branche"
  assert_contains "$t" "\`/pr push draft\` n'est jamais automatique"
  assert_contains "$t" "Issues proposées à l'étape 2 : arrêt et accord attendu"
  assert_contains "$t" "puis reprise à l'étape 3"
  # Un correctif choisi à l'étape 2 arrive après la vérification de l'étape 1 : elle se rejoue avant le push.
  assert_contains "$t" "puis l'étape 1 rejouée (vérification au vert comprise)"
  assert_contains "$t" "correctifs choisis faits et vérifiés (étape 2)"
  assert_contains "$t" "notée « à faire par l'utilisateur »"
  assert_contains "$t" "le lancement par \`feature\` ou \`bugfix\` aux conditions du § « Push automatique » aussi"
}

test_livraison_auto_pr_risk_on_existing_pr() {
  local t
  t="$(cat "$LIVRAISON_PUSH_MAIN")"
  assert_contains "$t" "PR créée, ou existante non draft → skill \`pr-risk\`"
  assert_contains "$t" "ou le push automatique, vaut accord"
}

test_livraison_auto_suite_steps() {
  local t
  t="$(cat "$LIVRAISON_PUSH"/push*.md)"
  assert_contains "$t" "## Suite sans relecture humaine"
  assert_contains "$t" "CI attendue comme à l'étape 4 de \`merge.md\` (critère, attente, délais)"
  assert_contains "$t" "avec le « Rejeu » ci-dessous entre deux tours"
  # Les arrêts de la suite renvoient à ceux de la boucle de comments.md, où la liste doit exister.
  assert_contains "$t" "tout ce que l'étape 6 de \`comments.md\` (« Arrêt ») rapporte comme resté ouvert, un statut Sonar qui"
  assert_contains "$t" "attend l'accord, ou des issues Sonar non lues"
  local c
  c="$(cat "$REPO_SRC/global/skills/pr/comments.md")"
  assert_contains "$c" "« à trancher » en attente"
  assert_contains "$c" "réponses en attente d'accord"
  assert_contains "$c" "réserves que la review rapporte"
  assert_contains "$c" "non-bloquantes de la review qui arrête la boucle restent en attente"
  assert_contains "$c" "ou 3 tours, le premier compris"
  assert_contains "$t" "ou écart trié « à trancher »"
  assert_contains "$t" "Dépôt qui ne déploie pas ses PR : rien, dit au rapport"
  assert_contains "$t" "\`/pr N recette\` après la 3"
  assert_contains "$t" "\`/pr N merge\` après un arrêt de niveau"
  assert_contains "$t" "\`review comments\` sur la PR, en boucle"
  assert_contains "$t" "attendre le lien de la PR, ~15 min au plus"
  assert_contains "$t" "La suite ne merge jamais"
  assert_contains "$t" "relance \`pr-risk\`, puis l'étape 1"
  assert_contains "$t" "avant le tour ou l'étape suivante"
  assert_contains "$t" "sauf si la suite a joué la recette"
  assert_contains "$t" "arrêt à la première en échec"
  assert_contains "$t" "Niveau plus haut que Faible (étape 5 de \`push.md\`) → arrêt"
  assert_contains "$t" "puis l'étape 1 de la suite"
  assert_contains "$t" "dans la description d'une PR récente"
  assert_contains "$t" "Déploiement déclenché par le titre (\`[DEPLOY_PR]\`) : rien, dit au rapport"
  assert_contains "$t" "\`review\` y saute son étape 3"
  assert_contains "$t" "aucun scénario prévu (plan, \`recette.md\`) : rien"
  assert_contains "$t" "après un push automatique (recette locale conforme"
  assert_contains "$t" "--json title,body"
  assert_contains "$t" "Correctif de \`recette\`, ou correctif lourd de \`comments\` seul, poussé : un tour de \`review comments\`"
  assert_contains "$(cat "$REPO_SRC/global/skills/pr/review.md")" "Sautée dans la suite sans relecture humaine"
}

test_livraison_auto_suite_skips() {
  local t m
  m="$(cat "$LIVRAISON_PUSH_MAIN")"
  t="$(cat "$LIVRAISON_PUSH"/push*.md)"
  assert_contains "$m" "invocation par \`release\`"
  assert_contains "$m" "action nommée après \`push\`"
  assert_contains "$m" "d'une autre action (\`comments\`, \`recette\`"
  assert_contains "$m" "Moyen, Élevé ou « non lancé » (vaut Moyen) → pas de suite"
  assert_contains "$t" "la commande qui reprend"
  assert_contains "$t" "\`/pr N review comments\` après l'étape 1 (CI corrigée et verte) ou la 2"
  assert_contains "$t" "étape 5 : sautée, pas de suite"
}

test_livraison_auto_feature_bugfix_point_to_push() {
  local feature bugfix
  feature="$(flat "$FEATURE_DIR/SKILL.md")"
  bugfix="$(cat "$REPO_SRC/global/skills/bugfix/SKILL.md")"
  assert_contains "$feature" "« Push automatique » de \`pr/push.md\`"
  assert_contains "$feature" "merger attend toujours une demande explicite"
  assert_not_contains "$(feature_all)" "attendent toujours une demande explicite"
  assert_contains "$bugfix" "« Push automatique » de \`pr/push.md\`"
  assert_contains "$bugfix" "ou merger sans demande explicite"
  assert_contains "$bugfix" "puis, sans « à trancher » en attente, le commit de l'étape 9 et le"
  assert_not_contains "$bugfix" "- Pousser ou merger sans demande explicite."
}

test_livraison_auto_pr_skill_names_suite() {
  local t
  t="$(cat "$REPO_SRC/global/skills/pr/SKILL.md")"
  assert_contains "$t" "jamais déduites, hors la suite sans relecture humaine de \`push.md\`"
  assert_contains "$t" "puis \`pr-risk\` et, en Faible, la suite sans relecture humaine"
}
