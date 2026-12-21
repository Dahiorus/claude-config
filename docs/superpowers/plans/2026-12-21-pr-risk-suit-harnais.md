# `pr-risk` suit harnais — plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal :** notre `pr-risk` reprend les mises à jour de harnais par une fusion à trois voies, et un test signale une
mise à jour amont non reprise.

**Architecture :** une copie versionnée de la version amont de référence (`amont/harnais/pr-risk/SKILL.md`), un
script `bin/pr-risk-reprise` qui fait `git merge-file`, un test de la suite complète qui compare le clone du
marketplace à cette copie, et une exemption de `md_long_lines` pour les lignes venues de l'amont.

**Tech Stack :** bash, `git merge-file`, awk ; tests par `tests/run.sh` (`assert_eq`, `assert_contains` de
`tests/helpers.sh`).

**Spec :** `docs/superpowers/specs/2026-12-21-pr-risk-suit-harnais-design.md`

## Découpage en PR

Une seule PR : 6 fichiers hors tests, spec et plan (`amont/harnais/pr-risk/SKILL.md`, `bin/pr-risk-reprise`,
`global/skills/pr-risk/SKILL.md`, `README.md`, `docs/domaine.md`, `docs/reste-a-faire.md`).

## Global Constraints

- Prose Markdown de 120 colonnes au plus (`md_long_lines`), sauf les lignes exemptées par la Task 1.
- Vocabulaire du contexte « Skill repris d'un plugin » de `docs/domaine.md` : version amont, révision de référence,
  version amont de référence, ajout local, reprise ; jamais « original », « source », « recopie », « synchro »,
  « divergence », ni « référence » seul, dans les messages du script et des tests comme dans les noms de
  variables.
- Chemin du clone : `${HARNAIS_DIR:-$HOME/.claude/plugins/marketplaces/harnais}`, fichier
  `plugins/harnais/skills/pr-risk/SKILL.md`.
- Marqueurs de conflit reconnus : une ligne `^<<<<<<< `, `^=======$` ou `^>>>>>>> `.
- Commits : `git add <fichier>` un par un, jamais `git add -A` ; `Co-Authored-By: <modèle de l'implémenteur>`.
- `git commit` et `bash tests/run.sh` partent seuls dans leur appel Bash.
- Un test ajouté à `tests/test_rules.sh` ne redéclare aucune fonction de ce fichier (`rules_repo`, `md_long_lines`,
  `plugins_without_bump`…).

## Review Focus

- Clone présent mais sans le fichier `pr-risk` (harnais l'a retiré ou renommé) : la reprise sort en 2, le test
  échoue avec son propre message plutôt que de se taire (Task 2 et 3, cas « fichier amont absent »).
- Clone sans git lisible (`rev-parse` en échec) : la reprise sort en 2 avant toute écriture (Task 3).
- Ligne amont longue recopiée dans un autre fichier que `pr-risk` : toujours signalée (Task 1).
- Version amont de référence absente du dépôt jetable des tests : `md_long_lines` se comporte comme avant (Task 1,
  tests existants).
- Reprise lancée depuis un autre dossier que la racine : le script se place à la racine du dépôt (Task 3, lancée
  depuis `$SANDBOX`).

## Traçabilité

| Exigence (§ spec) | Task | Test |
|---|---|---|
| Conception, version amont de référence hors de `global/` | 2 | `test_pr_risk_amont_a_jour` (compare au clone réel) |
| Conception, signal : clone réel ≠ version amont de référence → échec | 2 | `test_pr_risk_amont_ecart_signale_mise_a_jour` |
| Conception, clone absent → test sauté | 2 | `test_pr_risk_amont_ecart_sans_clone` |
| § 4, fichier amont retiré d'un clone présent → échec à part | 2 | `test_pr_risk_amont_ecart_signale_mise_a_jour` (3e cas) |
| Décision (marqueurs de conflit), test refuse les marqueurs, même clone absent | 2 | `test_pr_risk_amont_ecart_refuse_marqueurs` |
| Conception, commentaire de tête réécrit | 2 | `test_pr_risk_entete_nomme_revision_et_reprise` |
| § 4, amont identique → « à jour », code 0, rien modifié | 3 | `test_pr_risk_reprise_a_jour` |
| § 4, changement hors ajouts → fusion, ajouts, `pr-risk-humains`, `Not read:`, version amont de référence, révision | 3 | `test_pr_risk_reprise_fusion_propre` |
| § 4, changement dans un passage réécrit → code 1, marqueurs, nombre, version amont de référence et révision avancées | 3 | `test_pr_risk_reprise_conflit` |
| § 4, combinés : les deux changements | 3 | `test_pr_risk_reprise_combine` |
| § 4, combinés : relance après reprise réussie → « à jour » | 3 | `test_pr_risk_reprise_fusion_propre` (2e appel) |
| § 4 et décision (marqueurs de conflit), marqueurs présents → code 1 sans fusion, même amont « à jour » | 3 | `test_pr_risk_reprise_refuse_marqueurs` |
| § 4, clone absent → code 2, rien modifié | 3 | `test_pr_risk_reprise_sans_clone` |
| § 4 et décision (`md_long_lines` exempte les lignes amont), ligne longue venue de l'amont exemptée, la nôtre signalée | 1 | `test_md_long_lines_exempte_lignes_amont_pr_risk` |
| § 2, README | 4 | relecture |
| § 2, `docs/domaine.md` « Dans le code » | 4 | `git grep -nF 'harnais@36c6033' -- . ':!docs/superpowers'` vide (hors `docs/reste-a-faire.md`, réécrit à l'étape 5) |
| § 2, reste à faire point 13 | étape 5 du cycle, par le contrôleur | — |
| — Doc du projet | 4 | relecture |

**Usages vérifiés (étape 1b)**, par `git grep` sur tout le dépôt :

| Usage | Ce qu'il devient |
|---|---|
| `global/skills/pr-risk/SKILL.md:11-16`, commentaire de tête | Réécrit (Task 2) |
| `docs/domaine.md:345`, « `softwarevidal/harnais@36c6033` » | Passe à `<révision>`, tenue par le commentaire de tête (Task 4) |
| `docs/reste-a-faire.md:139`, point 13 | Mécanisme rayé à l'étape 5 ; les deux « Reste » demeurent |
| `global/profiles.json:8`, `harnais@harnais` | Inchangé : active le plugin, pas notre skill |
| `tests/test_rules.sh`, `test_external_controls_keep_end_markers` | Inchangé : lit `Not read:` dans notre `SKILL.md`, que la Task 2 garde |
| `tests/test_pr_risk_publish.sh` | Inchangé : le bloc `publish.sh` n'est pas touché |
| `tests/run.sh:56`, motif shellcheck `bin/*` | Inchangé : couvre `bin/pr-risk-reprise` |

---

### Task 1 : `md_long_lines` exempte les lignes de la version amont de référence

**Files :**
- Modify : `tests/test_rules.sh:8-16` (`md_long_lines`)
- Test : `tests/test_rules.sh` (après `test_md_long_lines_keeps_path_with_space`)

**Interfaces :**
- Produces : `md_long_lines <dépôt> <base>` ignore, dans `global/skills/pr-risk/SKILL.md` seulement, une ligne
  ajoutée identique à une ligne de `<dépôt>/amont/harnais/pr-risk/SKILL.md` ; fichier absent → comportement actuel.

- [ ] **Step 1 : écrire le test**

```bash
test_md_long_lines_exempte_lignes_amont_pr_risk() {
  rules_repo
  local amont nous
  amont="amont $(printf 'é%.0s' {1..121})"
  nous="nous $(printf 'é%.0s' {1..121})"
  mkdir -p "$RULES_REPO/amont/harnais/pr-risk" "$RULES_REPO/global/skills/pr-risk"
  printf '%s\n' "$amont" >"$RULES_REPO/amont/harnais/pr-risk/SKILL.md"
  printf '%s\n%s\n' "$amont" "$nous" >"$RULES_REPO/global/skills/pr-risk/SKILL.md"
  printf '%s\n' "$amont" >>"$RULES_REPO/global/skills/x/SKILL.md"
  git -C "$RULES_REPO" add -A
  assert_eq "$(md_long_lines "$RULES_REPO" HEAD)" \
    "$(printf 'global/skills/pr-risk/SKILL.md: 126 colonnes\nglobal/skills/x/SKILL.md: 127 colonnes')" \
    "ligne amont exemptée dans pr-risk seulement"
}
```

(« amont » + espace + 121 = 127 colonnes ; « nous » + espace + 121 = 126.)

- [ ] **Step 2 : le lancer, rouge attendu**

Run : `bash tests/run.sh test_md_long_lines_exempte_lignes_amont_pr_risk`
Expected : FAIL, la sortie obtenue contient en plus `global/skills/pr-risk/SKILL.md: 127 colonnes`.

- [ ] **Step 3 : implémenter**

Dans `md_long_lines`, passer à awk `-v version_amont_ref="$1/amont/harnais/pr-risk/SKILL.md"` ; dans un bloc `BEGIN`, lire ce
fichier par `getline` s'il existe (`(getline l < version_amont_ref) > 0`) dans un tableau `amont[l]` ; dans la règle qui
signale, ajouter la condition `!(f == "global/skills/pr-risk/SKILL.md" && substr($0, 2) in amont)`. Compléter le
message de `test_branch_respects_rules` : « … tableaux, blocs de code, description: et lignes amont de pr-risk
exemptés ».

- [ ] **Step 4 : vert, et les tests voisins**

Run : `bash tests/run.sh md_long_lines`
Expected : 0 échec.

- [ ] **Step 5 : commit**

```bash
git add tests/test_rules.sh
git commit -F <message> -- tests/test_rules.sh
```

Message : `✅ rules: md_long_lines exempte les lignes amont de pr-risk`.

### Task 2 : version amont de référence, commentaire de tête et test du signal

**Files :**
- Create : `amont/harnais/pr-risk/SKILL.md`
- Modify : `global/skills/pr-risk/SKILL.md:11-16`
- Create : `tests/test_pr_risk_reprise.sh`

**Interfaces :**
- Produces : `pr_risk_amont_ecart <clone> <dépôt>` (dans `tests/test_pr_risk_reprise.sh`) : affiche une ligne par
  écart, rien si tout va bien.
  - `<dépôt>/global/skills/pr-risk/SKILL.md` contient un marqueur → `conflits non résolus dans
    global/skills/pr-risk/SKILL.md` (vérifié en premier, clone absent ou non) ;
  - `<clone>` absent (dossier) → rien de plus ;
  - fichier amont différent de `<dépôt>/amont/harnais/pr-risk/SKILL.md` →
    `harnais a changé pr-risk : bash bin/pr-risk-reprise` ;
  - fichier amont absent d'un clone présent → `harnais n'a plus pr-risk (<clone>/plugins/harnais/skills/pr-risk/SKILL.md) :
    garder le skill sans version amont ou le retirer` (décision du 2026-12-21 : la reprise n'y peut rien).

- [ ] **Step 1 : écrire les tests**

```bash
# shellcheck shell=bash
# bin/pr-risk-reprise et signal d'une mise à jour de pr-risk dans harnais non reprise.

PR_RISK_AMONT=plugins/harnais/skills/pr-risk/SKILL.md

faux_clone() {  # <contenu de la version amont> : dépôt git jetable dans $SANDBOX/harnais
  local c="$SANDBOX/harnais"
  mkdir -p "$c/$(dirname "$PR_RISK_AMONT")"
  printf '%s' "$1" >"$c/$PR_RISK_AMONT"
  git init -q "$c" && git -C "$c" add -A && git -C "$c" -c user.name=t -c user.email=t@t commit -qm v
}

test_pr_risk_amont_ecart_signale_mise_a_jour() {
  faux_clone "$(cat "$REPO/amont/harnais/pr-risk/SKILL.md")"$'\n'
  assert_eq "$(pr_risk_amont_ecart "$SANDBOX/harnais" "$REPO")" "" "amont identique"
  printf 'ajout amont\n' >>"$SANDBOX/harnais/$PR_RISK_AMONT"
  assert_eq "$(pr_risk_amont_ecart "$SANDBOX/harnais" "$REPO")" \
    "harnais a changé pr-risk : bash bin/pr-risk-reprise" "amont changé"
  rm "$SANDBOX/harnais/$PR_RISK_AMONT"
  assert_eq "$(pr_risk_amont_ecart "$SANDBOX/harnais" "$REPO")" \
    "harnais n'a plus pr-risk ($SANDBOX/harnais/$PR_RISK_AMONT) : garder le skill sans version amont ou le retirer" \
    "fichier amont retiré"
}

test_pr_risk_amont_ecart_sans_clone() {
  assert_eq "$(pr_risk_amont_ecart "$SANDBOX/absent" "$REPO")" "" "clone absent : sauté"
}

test_pr_risk_amont_ecart_refuse_marqueurs() {
  printf '<<<<<<< global/skills/pr-risk/SKILL.md\n' >>"$REPO/global/skills/pr-risk/SKILL.md"
  assert_eq "$(pr_risk_amont_ecart "$SANDBOX/absent" "$REPO")" \
    "conflits non résolus dans global/skills/pr-risk/SKILL.md" "marqueur, clone absent"
}

test_pr_risk_entete_nomme_revision_et_reprise() {
  local f="$REPO/global/skills/pr-risk/SKILL.md"
  grep -qE '^<!-- Version amont : softwarevidal/harnais@[0-9a-f]{7,}' "$f" || fail "révision de référence absente"
  assert_contains "$(cat "$f")" 'bash bin/pr-risk-reprise'
  assert_contains "$(cat "$f")" 'amont/harnais/pr-risk/SKILL.md'
}

# Signal réel : le clone du marketplace du poste ($REAL_HOME, setup_sandbox remplace HOME).
test_pr_risk_amont_a_jour() {
  assert_eq "$(pr_risk_amont_ecart "$REAL_HOME/.claude/plugins/marketplaces/harnais" "$REPO_SRC")" "" \
    "pr-risk et harnais"
}
```

`faux_clone` reçoit le contenu par `$(cat …)` puis `$'\n'` : la substitution retire le saut de ligne final.

- [ ] **Step 2 : rouge**

Run : `bash tests/run.sh test_pr_risk_reprise`
Expected : FAIL, `pr_risk_amont_ecart: command not found` puis `cat: …/amont/harnais/pr-risk/SKILL.md` absent ;
`test_pr_risk_entete_nomme_revision_et_reprise` en échec « révision de référence absente ». Rouge attendu : symbole
absent. `test_pr_risk_amont_ecart_sans_clone` et `test_pr_risk_amont_a_jour` n'attendent qu'une sortie vide :
rouge attendu : par mutation (garde `[[ -d "$clone" ]]` retirée ; ligne ajoutée à la version amont de référence).

- [ ] **Step 3 : implémenter**

1. `amont/harnais/pr-risk/SKILL.md` : copie octet pour octet de
   `~/.claude/plugins/marketplaces/harnais/plugins/harnais/skills/pr-risk/SKILL.md` (révision `92b0ab4`), par `cp`,
   puis `cmp` contre `~/.claude/plugins/cache/harnais/harnais/36c603332d07/skills/pr-risk/SKILL.md` : identiques.
2. `global/skills/pr-risk/SKILL.md:11-16` : remplacer le commentaire par

```markdown
<!-- Version amont : softwarevidal/harnais@92b0ab4 (plugins/harnais/skills/pr-risk), version amont de référence
dans `amont/harnais/pr-risk/SKILL.md`. Mise à jour amont, dans claude-config et sur demande (jamais pendant une
évaluation) : `bash bin/pr-risk-reprise`, puis résoudre les conflits en gardant les ajouts locaux.
Ajouts locaux : compte gh du profil (§ 1) ; vérification de chaque danger (§ 5) ; `rm -f` avant d'écrire le
commentaire (§ 7) ; marqueur `pr-risk-humains` lu par `/pr approvals` (§ 7) ; commentaire en français, publié par
`publish.sh` (§ 7, pas les scripts `gh-pr-*.mjs`, le glossaire, la signature ni la demande de relecteurs). -->
```

3. `pr_risk_amont_ecart` en tête de `tests/test_pr_risk_reprise.sh`, selon le bloc Interfaces (`cmp -s`,
   `grep -qE '^(<<<<<<< |=======$|>>>>>>> )'`).

- [ ] **Step 4 : vert**

Run : `bash tests/run.sh test_pr_risk_reprise test_external_controls_keep_end_markers test_pr_risk_publish`
Expected : 0 échec.

- [ ] **Step 5 : commit** (trois fichiers, `git add` de chacun ; message
  `✨ pr-risk: Version amont de référence et signal d'une mise à jour de harnais`)

### Task 3 : `bin/pr-risk-reprise`

**Files :**
- Create : `bin/pr-risk-reprise` (exécutable)
- Test : `tests/test_pr_risk_reprise.sh`

**Interfaces :**
- Consumes : `faux_clone`, `PR_RISK_AMONT` (Task 2).
- Produces : `bin/pr-risk-reprise`, sans argument, lancé de n'importe quel dossier (il se place à la racine par
  `readlink -f` de son chemin, comme `bin/rule-copies`). Codes et sorties :

| Cas | Code | Sortie | Fichiers |
|---|---|---|---|
| `SKILL.md` local avec un marqueur | 1 | stderr `conflits non résolus dans global/skills/pr-risk/SKILL.md` | aucun touché |
| fichier amont absent ou `rev-parse` en échec | 2 | stderr `version amont introuvable : <chemin>` | aucun touché |
| amont = version amont de référence | 0 | `pr-risk à jour (harnais@<rév>)` | aucun touché |
| fusion sans conflit | 0 | `pr-risk repris de harnais@<rév> : +<a>/-<r> lignes amont` | local fusionné, version amont de référence = version amont, révision |
| fusion avec conflits | 1 | `pr-risk repris de harnais@<rév> : <n> conflit(s), résoudre les marqueurs dans global/skills/pr-risk/SKILL.md` | idem, marqueurs dans le local |

`<rév>` : `git -C <clone> rev-parse --short HEAD`. `<n>` lignes : `diff <version amont de référence> <version amont> | grep -c '^>'`.
`<n>` conflits : code de retour de `git merge-file` (positif). Révision : `sed -i` qui remplace
`softwarevidal/harnais@[0-9a-f]*` par `softwarevidal/harnais@<rév>` dans la seule ligne `^<!-- Version amont :`.
Ordre : marqueurs, clone, comparaison, `git merge-file <local> <version amont de référence> <version amont>`
(code < 0 → sortie 2 sans copier), `cp` de la version amont vers la version amont de référence, révision, message.

- [ ] **Step 1 : écrire les tests** (dans `tests/test_pr_risk_reprise.sh`, après ceux de la Task 2)

```bash
reprise() {  # lance la reprise depuis $SANDBOX sur le faux clone ; sortie et code dans OUT et RC
  RC=0
  OUT="$(cd "$SANDBOX" && HARNAIS_DIR="$SANDBOX/harnais" "$REPO/bin/pr-risk-reprise" 2>&1)" || RC=$?
}

amont_modifie() {  # <motif sed> ... : version amont de référence modifiée, dans le faux clone
  local args=() m
  for m in "$@"; do args+=(-e "$m"); done
  faux_clone "$(sed "${args[@]}" "$REPO/amont/harnais/pr-risk/SKILL.md")"$'\n'
}

empreinte() { sha256sum "$REPO/global/skills/pr-risk/SKILL.md" "$REPO/amont/harnais/pr-risk/SKILL.md"; }

CI='s/Never judge CI status\./Never judge CI status, even red./'
POST='s/^Post without asking\. The script edits/Post at once. The script edits/'

test_pr_risk_reprise_a_jour() {
  faux_clone "$(cat "$REPO/amont/harnais/pr-risk/SKILL.md")"$'\n'
  local avant; avant="$(empreinte)"
  reprise
  assert_eq "$RC" 0 "code"
  assert_eq "$OUT" "pr-risk à jour (harnais@$(git -C "$SANDBOX/harnais" rev-parse --short HEAD))" "sortie"
  assert_eq "$(empreinte)" "$avant" "rien modifié"
}

test_pr_risk_reprise_fusion_propre() {
  amont_modifie "$CI"
  local f="$REPO/global/skills/pr-risk/SKILL.md" rev
  rev="$(git -C "$SANDBOX/harnais" rev-parse --short HEAD)"
  reprise
  assert_eq "$RC" 0 "code"
  assert_eq "$OUT" "pr-risk repris de harnais@$rev : +1/-1 lignes amont" "sortie"
  assert_contains "$(cat "$f")" "Never judge CI status, even red."
  assert_contains "$(cat "$f")" "<!-- pr-risk-humains: <0|1|2> -->"
  grep -q '^Not read:' "$f" || fail "Not read: perdu"
  grep -q 'bash ~/.claude/skills/pr-risk/publish.sh' "$f" || fail "ajout local publish.sh perdu"
  grep -q "^<!-- Version amont : softwarevidal/harnais@$rev " "$f" || fail "révision non mise à jour"
  cmp -s "$REPO/amont/harnais/pr-risk/SKILL.md" "$SANDBOX/harnais/$PR_RISK_AMONT" || fail "version amont de référence non avancée"
  reprise
  assert_eq "$OUT" "pr-risk à jour (harnais@$rev)" "relance"
}

test_pr_risk_reprise_conflit() {
  amont_modifie "$POST"
  local f="$REPO/global/skills/pr-risk/SKILL.md" rev
  rev="$(git -C "$SANDBOX/harnais" rev-parse --short HEAD)"
  reprise
  assert_eq "$RC" 1 "code"
  assert_eq "$OUT" "pr-risk repris de harnais@$rev : 1 conflit(s), résoudre les marqueurs dans global/skills/pr-risk/SKILL.md" "sortie"
  grep -q '^<<<<<<< ' "$f" || fail "marqueur absent"
  grep -q "^<!-- Version amont : softwarevidal/harnais@$rev " "$f" || fail "révision non mise à jour"
  cmp -s "$REPO/amont/harnais/pr-risk/SKILL.md" "$SANDBOX/harnais/$PR_RISK_AMONT" || fail "version amont de référence non avancée"
}

test_pr_risk_reprise_combine() {
  amont_modifie "$CI" "$POST"
  reprise
  assert_eq "$RC" 1 "code"
  assert_contains "$(cat "$REPO/global/skills/pr-risk/SKILL.md")" "Never judge CI status, even red."
  grep -q '^<<<<<<< ' "$REPO/global/skills/pr-risk/SKILL.md" || fail "marqueur absent"
}

test_pr_risk_reprise_refuse_marqueurs() {
  faux_clone "$(cat "$REPO/amont/harnais/pr-risk/SKILL.md")"$'\n'
  printf '=======\n' >>"$REPO/global/skills/pr-risk/SKILL.md"
  local avant; avant="$(empreinte)"
  reprise
  assert_eq "$RC" 1 "code"
  assert_eq "$OUT" "conflits non résolus dans global/skills/pr-risk/SKILL.md" "sortie"
  assert_eq "$(empreinte)" "$avant" "rien modifié"
}

test_pr_risk_reprise_sans_clone() {
  local avant; avant="$(empreinte)"
  reprise
  assert_eq "$RC" 2 "code"
  assert_contains "$OUT" "version amont introuvable : $SANDBOX/harnais/$PR_RISK_AMONT"
  assert_eq "$(empreinte)" "$avant" "rien modifié"
  mkdir -p "$SANDBOX/harnais/$(dirname "$PR_RISK_AMONT")"
  cp "$REPO/amont/harnais/pr-risk/SKILL.md" "$SANDBOX/harnais/$PR_RISK_AMONT"  # fichier sans dépôt git
  reprise
  assert_eq "$RC" 2 "code sans git"
  assert_eq "$(empreinte)" "$avant" "rien modifié sans git"
}
```

Le résumé compte à part les lignes `>` et `<` de `diff` (« +1/-1 ») : un retrait seul ne donne pas « 0 ». La ligne
`POST` modifiée est celle que notre § 7 a réécrite : un seul conflit.

- [ ] **Step 2 : rouge**

Run : `bash tests/run.sh test_pr_risk_reprise`
Expected : les 6 nouveaux tests en FAIL, `…/bin/pr-risk-reprise: No such file or directory` ; ceux de la Task 2
restent verts. Rouge attendu : script absent.

- [ ] **Step 3 : implémenter `bin/pr-risk-reprise`** (bash, `set -euo pipefail`, en-tête de deux lignes qui dit ce
  qu'il fait, selon la table des Interfaces ; `chmod +x`).

- [ ] **Step 4 : vert, puis la suite complète**

Run : `bash tests/run.sh test_pr_risk_reprise`, puis `bash tests/run.sh` (shellcheck compris)
Expected : 0 échec.

- [ ] **Step 5 : commit** (`git add` des deux fichiers ; message
  `✨ pr-risk: bin/pr-risk-reprise fusionne une mise à jour de harnais`)

### Task 4 : documentation

**Files :**
- Modify : `README.md:42` (table des skills), `docs/domaine.md:341-349` (contexte « Skill repris d'un plugin »)

- [ ] **Step 1 :** `README.md`, ligne `pr-risk` de la table : ajouter « ; suit harnais, mise à jour par
  `bash bin/pr-risk-reprise` ».
- [ ] **Step 2 :** `docs/domaine.md` : « Révision de référence », colonne « Dans le code » →
  `softwarevidal/harnais@<révision>` (commentaire en tête du `SKILL.md` local, mis à jour par `bin/pr-risk-reprise`) ; « Reprise », colonne « Dans le code » → `bin/pr-risk-reprise`, test
  `test_pr_risk_amont_a_jour`.
- [ ] **Step 3 : vérifier**

Run : `git grep -nF 'harnais@36c6033' -- . ':!docs/superpowers'`
Expected : seule `docs/reste-a-faire.md` (réécrit à l'étape 5).
Run : `bash tests/run.sh test_branch_respects_rules test_instruction_files`
Expected : 0 échec.

- [ ] **Step 4 : commit** (`git add` de chaque fichier ; message `📝 pr-risk: README et glossaire de la reprise`)
