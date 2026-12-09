# Rapport de dérive doc/code : plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal :** `/derive` rend, à la demande, le rapport de dérive entre les documents de référence d'un dépôt et son code.

**Architecture :** un skill `global/skills/derive/SKILL.md` (trouver les documents, lancer les agents, assembler le
rapport, envoyer au reste à faire) et un agent en lecture seule `global/agents/derive-checker.md` (un document contre
le code), sur le modèle de `spec-yagni-checker.md`. Pas de script.

**Tech Stack :** Markdown (skills et agents Claude Code), tests bash (`tests/helpers.sh`).

**Spec :** `docs/superpowers/specs/2026-12-09-derive-doc-code-design.md`

## Découpage en PR

Une seule PR : 5 fichiers touchés hors spec et plan (agent, skill, `tests/test_rules.sh`, `tests/test_skills.sh`,
`docs/domaine.md`), plus `docs/reste-a-faire.md` à l'étape 5 de `feature`.

## Contraintes globales

- Lignes de 120 colonnes au plus dans tout Markdown ajouté ou réécrit, hors tableaux, blocs de code et ligne
  `description:` (`md_long_lines`, `tests/test_rules.sh`).
- Chaque phrase citée par un `assert_contains` de ce plan s'écrit **sur une seule ligne** du fichier : le test lit le
  fichier tel quel, une phrase coupée par un retour à la ligne le fait échouer.
- Termes du glossaire (`docs/domaine.md`, contexte « Dérive doc/code ») : document de référence, dérive, fonction
  absente, modèle incomplet, valeur codée en dur, divergence d'architecture, nom introuvable, logique non documentée,
  rapport de dérive. À ne pas dire : écart, drift, bug, raccourci, lien cassé, dette, audit, revue, doc (seule).
- Commit par fichier (`git add <fichier>`), jamais `git add -A` : une autre session peut toucher `global/skills/*`.
- Commits : `Co-Authored-By: <modèle de l'implémenteur>`.
- `bash tests/run.sh` (timeout 580000), sortie lue par `grep -v '^PASS'` : le « contexte borné » est la suite entière.
- Pas de test du comportement des agents ni des skills : les tests figent les phrases dont dépend une garde ; la
  recette (étape 6) juge le comportement.

## Review Focus

1. Chemin hors du dépôt cité par un document (`~/.claude/skills`, chemin absolu, URL), fréquent dans
   `global/CLAUDE.md` : ce n'est pas un nom introuvable. Spec R2 amendée avec ce plan ; phrase figée en Task 1.
2. Document sans aucune affirmation sur le code (que des consignes) : « Aucune dérive », pas une dérive par consigne.
   Figé par « Une consigne de comportement » (Task 1).
3. Glossaire dont la cellule « Dans le code » vaut « — » ou « à créer » : rien à vérifier. Figé en Task 1.
4. Plus de 10 documents : rien ne part sans accord. Figé en Task 2.
5. Agent coupé deux fois : « non lancé », jamais « aucune dérive ». Figé en Task 2.

## Traçabilité

| Exigence (spec) | Tâche | Preuve |
|---|---|---|
| R1 documents : `CLAUDE.md`, `AGENTS.md`, glossaire désigné par `ddd`, exclusion `templates/` | Task 2 | `test_derive_skill_states_its_guards` : « `templates/` », « glossaire que désigne le skill `ddd` » |
| R1 hors dépôt git ou aucun document : arrêt sans agent | Task 2 | idem : « Hors dépôt git, ou aucun document » |
| R1 `CLAUDE.md` global versionné lu | Task 2 | idem : « `CLAUDE.md` « global » versionné » |
| R2 seules les affirmations sur le code ; consigne non vérifiée ; cellule « — » ; « À ne pas dire » ; chemin hors dépôt | Task 1 | `test_derive_checker_states_its_rules` |
| R3 six catégories, frontière nom introuvable / divergence | Task 1 | idem : « même si son équivalent existe ailleurs » et les six noms |
| R3 logique non documentée bornée aux points d'entrée des dossiers cités | Task 1 | idem : « Un point d'entrée hors des dossiers cités n'est pas lu » |
| R4 preuve double, sans preuve pas de dérive, preuve relue | Task 1 (relue : correctif de review I4) | idem : « Sans preuve, ce n'est pas une dérive », « Relis chaque `fichier:ligne` » |
| R5 arbre de travail, en-tête branche, SHA, « arbre modifié », rien modifié | Task 2 | idem : « arbre modifié » |
| R6 un agent Sonnet par document, même message, brief, lecture seule, `git -C <racine>` | Task 1, Task 2 | `disallowedTools`, `git -C <racine> grep -n --untracked` (Task 1) ; `derive-checker`, « modèle **Sonnet** » (Task 2) ; `test_agents_with_root_run_git_from_it` |
| R6 ligne `Verdict :` finale | Task 1 | `test_controls_define_final_verdict_line` (liste étendue) |
| R6 plus de 10 documents : demander | Task 2 | « Plus de 10 documents », « sans accord, rien ne part » |
| R7 relance une fois, puis « non lancé » | Task 2 | « relancée une fois », « jamais « aucune dérive » » |
| R8 rapport : sections, `D1…`, ligne « Aucune dérive », proposition, dédoublonnage, rien de ce qui concorde | Task 2 | « Rien de ce qui concorde n'apparaît », « ne compte qu'une fois », « dans l'ordre de `git ls-files` » (review M1), « sans proposition » |
| R9 `todo add`, « Corrections », « doc ou code à aligner », sans réponse rien | Task 2 | « « Corrections » », « doc ou code à aligner », « Sans réponse, rien n'est écrit » |
| §2 glossaire : « Dans le code », « Verdict », « Contrôle non lancé » | Task 3 (—) | `git grep -n "derive-checker" -- docs/domaine.md` : lignes du contexte, de « Verdict » et de « Contrôle non lancé » ; `git grep -nF "(à créer)" -- docs/domaine.md` vide |
| §2 reste à faire, point 4 rayé | Étape 5 de `feature` | `docs/reste-a-faire.md` |
| §4 critères d'acceptation, sur un cas réel | Recette (étape 6) | agent neuf, dépôt d'essai de la spec §4 |

## Recette (étape 6)

Chaque critère de la spec §4 est joué par un agent neuf sur un montage (décision prise dans Plannotator), dans des
dépôts jetables du scratchpad (`git init`, un commit). Seul l'agent coupé deux fois se juge à la lecture du skill.

| Critère (spec §4) | Montage | Attendu |
|---|---|---|
| Modèle incomplet | `AGENTS.md` cite un champ `Order.discount` ; `src/order.py` n'a pas ce champ | une dérive, `AGENTS.md:<l>` et `src/order.py:<l>` |
| Divergence d'architecture | `AGENTS.md` annonce `requests` ; le code importe `httpx` | une dérive, avec l'import réel |
| Valeur codée en dur | `AGENTS.md` dit le délai configurable ; le code fixe `TIMEOUT = 30` | une dérive |
| Nom introuvable | `AGENTS.md` cite `scripts/old.sh`, absent ; `scripts/new.sh` existe | une dérive, recherche vide |
| Fonction absente | `AGENTS.md` décrit une commande `make lint` ; aucune cible `lint` | une dérive, recherche vide |
| Logique non documentée | `AGENTS.md` cite `scripts/` ; `scripts/deploy.sh` exécutable, nommé par aucun document | une dérive |
| Point d'entrée hors dossiers cités, ou mentionné ailleurs | `tools/x.sh` hors dossiers cités ; `scripts/new.sh` nommé par `CLAUDE.md` | rien pour les deux |
| Dossier cité par deux documents | `CLAUDE.md` et `AGENTS.md` citent `scripts/` | `scripts/deploy.sh` une seule fois, dans la section du premier |
| Consigne de comportement | `CLAUDE.md` : « commiter fichier par fichier » | rien |
| Glossaire « — » et « À ne pas dire » | `docs/domaine.md` : cellule « — », terme interdit absent du code | rien |
| Glossaire désigné par `ddd` | `CONTEXT.md` à la place de `docs/domaine.md`, avec un nom introuvable | `CONTEXT.md` lu, une dérive |
| Gabarit | `templates/x/CLAUDE.md` qui cite un chemin absent | non lu |
| Chemin hors dépôt | `CLAUDE.md` cite `~/.claude/skills` | rien |
| Aucune dérive dans un document | troisième document exact | ligne « Aucune dérive : … », pas de section |
| Aucune dérive nulle part | dépôt dont les documents sont exacts | en-tête et « Aucune dérive : … » seuls, sans proposition |
| Numérotation continue | deux documents qui dérivent | `D1…` en continu entre les sections |
| Plafond | 11 `AGENTS.md` ; réponse « non » | nombre donné, question posée, aucun agent lancé |
| Hors dépôt git | dossier sans `.git` | message d'arrêt, aucun agent |
| Aucun document | dépôt sans `CLAUDE.md`, `AGENTS.md` ni glossaire | message d'arrêt, aucun agent |
| Arbre modifié | fichier modifié non commité | « arbre modifié » dans l'en-tête, code de l'arbre lu |
| Vers le reste à faire | réponse « D2 » ; puis un second rapport sans réponse | un point en « Corrections », « doc ou code à aligner » ; puis fichier inchangé |
| Lecture seule | `git status --short` avant et après | identique (hors point ajouté sur « D2 ») |
| Agent coupé deux fois | lecture de la section « Sans verdict » du skill | « non lancé » avec la cause |

Usages vérifiés à l'étape 1b : skill et agent sont neufs (`git grep -n "derive" -- . ':!docs/superpowers'` ne
trouve que le contexte du glossaire). `test_controls_define_final_verdict_line` (`tests/test_rules.sh:137-147`)
reçoit l'agent ; `test_agents_with_root_run_git_from_it` (l. 126-135) le couvre par le motif `<racine>`, inchangé.
`lib/links.sh:12-16` lie skills et agents par motif (inchangé). `todo` (`add`, l. 67-70), `ddd` (l. 17-18) et
`feature` (« non lancé ») sont lus, pas modifiés. Noms de premier niveau de `tests/test_skills.sh` relus :
aucun `test_derive_*` n'existe.

---

### Task 1 : Agent `derive-checker`

§ R2, R3, R4, R6 (agent).

**Files:**
- Create: `global/agents/derive-checker.md`
- Modify: `tests/test_rules.sh:139-141` (liste de `test_controls_define_final_verdict_line`)
- Modify: `tests/test_rules.sh` (nouveau test à la fin du fichier)

**Interfaces:**
- Produces : agent `derive-checker`, entrée (brief) = chemin du document, liste de tous les documents de référence,
  racine du dépôt ; réponse = une ligne par dérive `<catégorie> | <document>:<ligne> | <ce que dit le document> |
  <ce que fait le code> | <preuve>`, puis dernière ligne `Verdict : <n> dérive(s)` ou `Verdict : aucune dérive`.

- [ ] **Step 1 : tests rouges**

`tests/test_rules.sh`, ajouter `global/agents/derive-checker.md` à la liste de
`test_controls_define_final_verdict_line`, puis ce test en fin de fichier :

```bash
# Gardes du rapport de dérive : ce que l'agent ne compte pas comme dérive (spec 2026-12-09-derive-doc-code, R2-R4).
test_derive_checker_states_its_rules() {
  local f="$REPO_SRC/global/agents/derive-checker.md" t
  [[ -f "$f" ]] || fail "derive-checker.md absent"
  t="$(cat "$f")"
  assert_contains "$t" 'model: sonnet'
  assert_contains "$t" 'disallowedTools: Edit, Write, NotebookEdit'
  # shellcheck disable=SC2016 # les accents graves sont ceux du Markdown
  assert_contains "$t" 'git -C <racine> grep -n --untracked'
  assert_contains "$t" 'Une consigne de comportement'
  assert_contains "$t" "n'est jamais un nom introuvable"
  assert_contains "$t" "Un chemin hors du dépôt"
  assert_contains "$t" "Sans preuve, ce n'est pas une dérive"
  assert_contains "$t" 'même si son équivalent existe ailleurs'
  assert_contains "$t" "Un point d'entrée hors des dossiers cités n'est pas lu"
  local c
  for c in 'fonction absente' 'modèle incomplet' 'valeur codée en dur' "divergence d'architecture" \
    'nom introuvable' 'logique non documentée'; do
    assert_contains "${t,,}" "$c"
  done
  # shellcheck disable=SC2016
  assert_contains "$t" '`Verdict : aucune dérive`'
}
```

- [ ] **Step 2 : constater le rouge**

Run : `bash tests/run.sh 2>&1 | grep -v '^PASS'`
Expected : FAIL de `test_controls_define_final_verdict_line` (« derive-checker.md : pas de ligne Verdict finale ») et
de `test_derive_checker_states_its_rules` (« derive-checker.md absent »).

- [ ] **Step 3 : écrire `global/agents/derive-checker.md`**

Frontmatter :

```yaml
name: derive-checker
description: Contrôle d'un document de référence (CLAUDE.md, AGENTS.md, glossaire) contre le code du dépôt (skill derive) — rend chaque dérive prouvée (fonction absente, modèle incomplet, valeur codée en dur, divergence d'architecture, nom introuvable, logique non documentée), sans rien modifier. Lancer avec model sonnet, passé explicitement.
model: sonnet
disallowedTools: Edit, Write, NotebookEdit
```

Sections, dans l'ordre de `spec-yagni-checker.md` : rôle (un document contre le code, sans la conversation ; ne dit
pas qui a raison) ; **Entrée** (chemin du document, liste de tous les documents de référence, racine) ; **Ce qui se
vérifie** (R2 entier, plus la phrase du Review Focus 1 : « Un chemin hors du dépôt (`~/…`, chemin absolu, URL) n'est
pas une affirmation sur le code du dépôt. ») ; **Catégories** (R3, frontière et bornage de la logique non
documentée, recherche par `git -C <racine> grep -n --untracked` sur tout le dépôt) ; **Preuve** (R4) ;
**Interdits** (éditer, commiter, changer de branche, écrire ailleurs que dans la réponse) ; **Réponse** (format de l'Interfaces ;
« dernière ligne » `Verdict : <n> dérive(s)` ou `Verdict : aucune dérive` ; sans elle, la session tient la réponse
pour coupée et la relance). Chaque phrase du Step 1 tient sur une ligne. Toute commande `git` du fichier passe par
`git -C <racine>` (`test_agents_with_root_run_git_from_it`).

- [ ] **Step 4 : constater le vert**

Run : `bash tests/run.sh 2>&1 | grep -v '^PASS'`
Expected : aucun FAIL.

- [ ] **Step 5 : commit**

```bash
git add global/agents/derive-checker.md
git add tests/test_rules.sh
git commit -m "✨ derive: Agent derive-checker, un document de référence contre le code

Co-Authored-By: <modèle de l'implémenteur>"
```

### Task 2 : Skill `derive`

§ R1, R5, R6 (lancement), R7, R8, R9.

**Files:**
- Create: `global/skills/derive/SKILL.md`
- Modify: `tests/test_skills.sh` (nouveau test en fin de fichier)

**Interfaces:**
- Consumes : agent `derive-checker` (Task 1), son entrée et sa réponse.
- Consumes : action `add` du skill `todo`, telle quelle.

- [ ] **Step 1 : test rouge**

`tests/test_skills.sh`, en fin de fichier :

```bash
# Gardes du skill derive (spec 2026-12-09-derive-doc-code, R1, R6-R9).
test_derive_skill_states_its_guards() {
  local f="$REPO_SRC/global/skills/derive/SKILL.md" t p
  [[ -f "$f" ]] || fail "derive/SKILL.md absent"
  t="$(cat "$f")"
  for p in 'name: derive' 'templates/' 'glossaire que désigne le skill `ddd`' \
    'Hors dépôt git, ou aucun document' '`CLAUDE.md` « global » versionné' 'arbre modifié' \
    'derive-checker' 'modèle **Sonnet**' 'Plus de 10 documents' 'sans accord, rien ne part' \
    'relancée une fois' 'jamais « aucune dérive »' "Rien de ce qui concorde n'apparaît" \
    "ne compte qu'une fois" 'sans proposition' '« Corrections »' 'doc ou code à aligner' \
    "Sans réponse, rien n'est écrit"; do
    assert_contains "$t" "$p"
  done
}
```

(`# shellcheck disable=SC2016` au-dessus de la boucle : les accents graves sont ceux du Markdown.)

- [ ] **Step 2 : constater le rouge**

Run : `bash tests/run.sh 2>&1 | grep -v '^PASS'`
Expected : FAIL de `test_derive_skill_states_its_guards` (« derive/SKILL.md absent »).

- [ ] **Step 3 : écrire `global/skills/derive/SKILL.md`**

Frontmatter, sans `argument-hint` (aucun argument) :

```yaml
name: derive
description: Use when the user invokes /derive, or asks whether the project's CLAUDE.md, AGENTS.md or glossary (docs/domaine.md) still match the code (« rapport de dérive », « la doc est-elle à jour ? », documentation drift).
```

Sections : **Documents de référence** (R1 : `git ls-files` à la racine, motifs `(^|/)CLAUDE\.md$`,
`(^|/)AGENTS\.md$`, le glossaire que désigne le skill `ddd` ; exclusions ; phrase « Hors dépôt git, ou aucun
document : le dire et s'arrêter, sans agent. » ; le `CLAUDE.md` « global » versionné lu) ; **Lecture** (R5,
en-tête : branche, SHA de `HEAD`, « arbre modifié ») ; **Agents** (R6 : un `derive-checker` par document, tous dans
un même message, modèle **Sonnet** passé explicitement, agent du projet de même nom prioritaire, brief ; « Plus de 10
documents : donner leur nombre et demander avant de lancer ; sans accord, rien ne part. ») ; **Sans verdict** (R7) ;
**Rapport** (R8 en entier, dédoublonnage compris) ; **Vers le reste à faire** (R9) ; **Signaux d'alarme** (corriger un
document ou le code ; dire qui a raison ; lister ce qui concorde ; écrire au reste à faire sans réponse). Chaque
phrase du Step 1 tient sur une ligne.

- [ ] **Step 4 : constater le vert**

Run : `bash tests/run.sh 2>&1 | grep -v '^PASS'`
Expected : aucun FAIL.

- [ ] **Step 5 : commit**

```bash
git add global/skills/derive/SKILL.md
git add tests/test_skills.sh
git commit -m "✨ derive: Skill derive, rapport de dérive doc/code à la demande

Co-Authored-By: <modèle de l'implémenteur>"
```

### Task 3 : Glossaire

— (mise à jour de la doc ; spec §2, ligne `docs/domaine.md`).

**Files:**
- Modify: `docs/domaine.md` (contexte « Dérive doc/code », lignes « Contrôle non lancé » et « Verdict »)

- [ ] **Step 1 : constater l'état à changer**

Run : `git grep -nF "(à créer)" -- docs/domaine.md`
Expected : une ligne, celle du contexte « Dérive doc/code ».

- [ ] **Step 2 : éditer**

- Contexte : « Dans le code : — (à créer) » → « Dans le code : `global/skills/derive/`,
  `global/agents/derive-checker.md` ».
- Colonne « Dans le code » : « Document de référence » et « Rapport de dérive » → skill `derive` ; les six
  catégories et « Dérive » → réponse de `derive-checker`.
- « Contrôle non lancé » : la liste entre parenthèses gagne « contrôle d'un document de référence
  (`derive-checker`) ».
- « Verdict » : « « aucune dérive » ou « N dérive(s) » (`derive-checker`) » dans la définition, et
  `derive-checker` dans la liste des lignes `Verdict :` finales.

- [ ] **Step 3 : vérifier**

Run : `git grep -nF "(à créer)" -- docs/domaine.md ; git grep -n "derive-checker" -- docs/domaine.md`
Expected : premier grep vide ; le second trouve au moins trois lignes : le contexte, « Contrôle non lancé » et
« Verdict ». Puis `bash tests/run.sh 2>&1 | grep -v '^PASS'` sans FAIL.

- [ ] **Step 4 : commit**

```bash
git add docs/domaine.md
git commit -m "📝 derive: Glossaire relié au skill et à l'agent

Co-Authored-By: <modèle de l'implémenteur>"
```
