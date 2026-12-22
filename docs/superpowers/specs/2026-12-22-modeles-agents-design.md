# Modèles et effort des agents après la génération 5.5

## 1. Demande initiale

> j'ai besoin d'une évolution des modèles utilisés par mes différents agents en fonction de la dernière mise à jour
> de Claude. Notamment pour les skills /feature et /pr et les skills appelés par ces deux là

Ajout en cours d'exécution (22/12, proposition d'une session renoshield, que l'utilisateur fait traiter « dans cette
session ») : implémenteur Opus pour les seules tâches délicates, Sonnet par défaut. Mesure jointe : 360 tâches Sonnet
à ≈ 0,35 $ et 15 tours, 7 tâches Opus à ≈ 0,75 $ et 17 tours ; tout passer en Opus n'est pas justifié.

## Constat (rejoué le 22/12/2026)

- Claude Code 2.1.355. Les agents nomment leur modèle par **alias de modèle** (`haiku`, `sonnet`, `opus`), jamais
  par identifiant : ils suivent seuls les sorties d'une famille.
- Modèles réellement servis à ce compte (comptage des transcripts de `~/.claude/projects`) : `claude-opus-5-5`,
  `claude-sonnet-5-5`, `claude-haiku-5-5`, `claude-fable-5-2`. La doc de Claude Code (`model-config`) annonce que
  `opus` et `sonnet` résolvent vers Opus 5.6 et Sonnet 5.6 sur l'API Anthropic depuis la 2.1.354, mais aucune
  requête de ce compte n'y est partie : l'organisation ne les sert pas encore.
- Effort : sur Fable 5.2, Opus 5.5 et suivants, Sonnet 5.5 et suivants et Haiku 5.5, le défaut de Claude Code est
  `medium` (doc `model-config`). Un agent sans `effort:` prend l'effort de la session s'il tourne sur le même modèle
  qu'elle, sinon ce défaut. Aucun réglage d'effort n'existe dans `settings/base.json` : **tous les agents tournent à
  `medium`**, reviews comprises, sauf `sdd-task-reviewer` (`effort: low`).
- Ce que la génération change (guide de migration du skill `claude-api`) : Opus 5.5 à `medium` égale ou dépasse
  Opus 5 à `high` en code et en review, à prix plus bas ; Haiku 5.5 coûte 0,10 $/0,50 $ par million de tokens (dix
  fois moins que Haiku 4.5) et accepte l'effort ; Fable 5.2 (8 $/40 $) est le plus capable, au double du prix
  d'Opus 5.5, et délègue volontiers à des sous-agents.

L'évolution porte donc sur l'**effort** et la **répartition des rôles**, pas sur les noms de modèles.

## 2. Portée de chaque règle

### R1 — Les reviews de fin de développement réfléchissent à `high`

Décision (réponse à la question « Quels agents sont des juges ? ») : pour des reviews plus efficaces en fin de
feature, chaque agent de review lancé à l'étape 7 de `feature` (étape 8 de `bugfix`, qui reprend son « Dosage des
reviews ») tourne à l'effort `high` au lieu de `medium`. Une **review de fin de développement** est un tel agent ;
le terme remplace « juge ». La résolution de rebase y est ajoutée (réponse « high » à la question sur l'effort) :
une mauvaise résolution perd du code. L'effort se fixe dans le frontmatter (`effort: high`), qui prime sur l'effort
de la session ; pour un agent sans fichier propre (`general-purpose`), le skill demande le paramètre `effort` de
l'appel `Agent`.

`pr-reviewer` (relecture d'une PR par `/pr review`) reste à `medium` pour économiser du contexte (réponse à la
question posée sur cet agent).

| Endroit | Devient |
|---|---|
| `global/agents/sdd-final-reviewer.md` (opus) | `effort: high` : review finale de `feature` (étape 7) et `bugfix` (étape 8) |
| `global/agents/frontend-reviewer.md` (sonnet) | `effort: high` : review Angular de l'étape 7 |
| `global/skills/feature/SKILL.md:271`, audit `impeccable` (`general-purpose`, Sonnet) | « effort `high` passé explicitement » ajouté au modèle passé |
| `global/agents/rebase-resolver.md` (opus) | `effort: high` |
| `global/agents/pr-reviewer.md` (opus) | inchangé : `medium`, pas de champ `effort:` |
| `ponytail:ponytail-review` (skill lancé dans la session), `code-review` (niveau en argument), `pr-risk` (skill du plugin `harnais`) | inchangés : aucun frontmatter d'agent à régler ici, `code-review` porte déjà son niveau |
| `global/agents/sdd-task-reviewer.md` (haiku, `low`) | inchangé : contrôle mécanique, jamais de jugement |
| `global/agents/sdd-implementer.md`, `convergence-checker.md`, `spec-yagni-checker.md`, `feedback-triager.md`, `lessons-extractor.md`, `humanizer-writer.md`, `bug-worker.md`, `diff-explainer.md` (sonnet) | inchangés : `medium`, le point de départ recommandé pour le code agentique sur Sonnet 5.5 |
| `global/agents/todo-verifier.md` (haiku) | inchangé : `medium` ; à `low`, Haiku 5.5 saute plus volontiers une vérification |
| Skill `ddd` (`model: opus`, frontmatter) | inchangé : il tourne en Opus (frontmatter) et prend l'effort de la session |
| Skills `pr`, `todo`, `notify`, `explain-diff` (`model: sonnet`) | inchangés |
| Autres mentions « modèle X passé explicitement » (`feature`, `pr/*.md`, `bugfix`, `todo`) | inchangées : l'effort vient du frontmatter, le paramètre `effort` n'est passé qu'à l'audit `impeccable`. L'étape 4 de `feature` le dit après « Toujours passer le modèle explicitement », l'étape 8 de `bugfix` à sa mention de `sdd-final-reviewer` (ajouté après la recette à blanc, qui hésitait sur ce point) |
| `settings/base.json` (`model: opus`, `CLAUDE_CODE_SUBAGENT_MODEL: sonnet`) | inchangé |
| `docs/domaine.md`, contexte « Choix du modèle » | terme **Review de fin de développement** (à la place de « Juge ») et son invariant |

### R2 — Haiku pour la recette et le contrôle de dérive

Décision : `recette-runner` (joue les scénarios dans le navigateur, rend conforme / non conforme) et
`derive-checker` (compare un document de référence au code) passent de Sonnet à Haiku 5.5, effort par défaut
(`medium`). Ils lisent et comparent sans trancher.

| Endroit | Devient |
|---|---|
| `global/agents/recette-runner.md` | `model: haiku`, description « Lancer avec model haiku, passé explicitement » |
| `global/skills/pr/recette.md:23` | « modèle `haiku` passé explicitement » |
| `global/skills/pr/merge-deploiement.md:19` | « modèle `haiku` passé explicitement » |
| `global/skills/pr/SKILL.md:29-36` (agents du skill) | inchangé : la phrase « modèle `sonnet` passé explicitement » vise les étapes de jugement, et la liste nomme `recette-runner` sans son modèle |
| `global/agents/derive-checker.md` | `model: haiku`, description « Lancer avec model haiku, passé explicitement » |
| `global/skills/derive/SKILL.md:33` | « modèle **Haiku** passé » |
| `tests/test_rules.sh:276` | `assert_contains "$t" 'model: haiku'` |
| `tests/test_skills.sh:360` | motif `'modèle **Haiku**'` |
| `docs/domaine.md` (contexte dérive, lignes 256 et 314-328) | inchangé : il nomme l'agent, pas son modèle |

### R3 — Fable 5.2

Décision : aucun agent ne passe en Fable ; les reviews restent en Opus.

### R4 — Opus et Sonnet 5.6

Décision : rien maintenant. Au reste à faire : ajouter `claude-opus-5-6` et `claude-sonnet-5-6` à `modelSettings`
(`autoCompactWindow: 250000`) quand un transcript montre la 5.6 servie à ce compte.

### R5 — Implémenteur Opus pour les tâches délicates

Décision : l'implémenteur reste en Sonnet ; Opus (modèle passé explicitement) pour une tâche que le plan marque
« Opus » (concurrence, migration de données, état partagé entre plusieurs écrans) et, pour une tâche que Sonnet n'a
pas fait passer au contrôle, pour l'implémenteur neuf des tours 4-5 du fix loop de `subagent-driven-development`. Les
tours 1-3 reprennent l'implémenteur d'origine, dans son modèle ; une tâche déjà en Opus reste en Opus, avec un implémenteur neuf aux tours 4-5 (R3 : pas de Fable).
Précisé après la review Opus (M1) et la recette à blanc, qui hésitaient sur le sens de « relance ».

| Endroit | Devient |
|---|---|
| `feature/SKILL.md`, étape 2 (Plan) | une tâche de ces trois natures porte sous son titre la ligne `**Modèle :** Opus — <raison>`, que `task-brief` recopie dans le brief |
| `feature/SKILL.md`, étape 4 (Exécution) | exception Opus après « Implémenteur **Sonnet** » |
| `global/agents/sdd-implementer.md`, `description:` | « Lancer avec model sonnet, passé explicitement (opus pour une tâche marquée « Opus » ou aux tours 4-5 du fix loop) » ; frontmatter `model: sonnet` inchangé |
| `docs/domaine.md`, contexte « Choix du modèle » | invariant : implémenteur Sonnet, Opus pour une tâche marquée ou aux tours 4-5 du fix loop |
| `bugfix` | inchangé : il n'a ni plan à tâches ni `sdd-implementer` |

### Ce qui n'est plus lu

Rien : aucune règle ne réduit ce qu'un agent lit.

## 3. Données existantes

Aucune donnée en base. Une session déjà ouverte garde l'ancienne définition des agents jusqu'à son redémarrage ; un
agent de projet de même nom prime sur l'agent global et ne reçoit pas l'effort.

## 4. Critères d'acceptation

### P1 — Les reviews de fin de développement réfléchissent plus

1. `sdd-final-reviewer`, `frontend-reviewer` et `rebase-resolver` portent `effort: high` dans leur frontmatter et
   gardent leur `model:` ; `pr-reviewer` n'a pas de champ `effort:` (`medium`).
2. La ligne de l'audit `impeccable` (`feature`, « Dosage des reviews ») demande le modèle `sonnet` **et** l'effort
   `high` passés explicitement.
3. Aucun autre agent ne change d'effort ; `sdd-task-reviewer` garde `effort: low`.
4. Preuve que le frontmatter atteint l'agent : la doc de Claude Code (`sub-agents`, tableau des champs) dit du champ
   `effort` : « Effort level when this subagent is active. Overrides the session effort level, but not the
   `CLAUDE_CODE_EFFORT_LEVEL` environment variable. » et du paramètre de l'outil Agent : « The parameter overrides
   the `effort` field and stays in effect when the subagent is resumed. » Le paramètre `model` n'y touche pas.
   Recette : une session neuve (`claude -p`) lance `sdd-final-reviewer` ; si son transcript porte l'effort, il vaut
   `high`, sinon la recette le note « non vérifiable » et la doc tient lieu de preuve.
5. Cas combiné : un appel `Agent` qui passe `model: "opus"` sans `effort` garde l'effort du frontmatter (même
   preuve).
6. Aucun skill ne passe le paramètre `effort` à `sdd-final-reviewer`, `frontend-reviewer`, `rebase-resolver` ni
   `pr-reviewer`.

### P2 — Recette et contrôle de dérive en Haiku

1. `recette-runner` et `derive-checker` portent `model: haiku`, et leur description dit « Lancer avec model haiku,
   passé explicitement ».
2. `pr/recette.md`, `pr/merge-deploiement.md` et `derive/SKILL.md` demandent le modèle Haiku ; plus aucune mention
   « `sonnet` » ou « **Sonnet** » ne reste pour ces deux agents (`git grep` sur tout le dépôt, hors
   `docs/superpowers`).
3. Recette : une session neuve lance `derive-checker` sur un document réel du dépôt et rend son verdict ; le
   transcript du sous-agent montre `claude-haiku-5-5`.
4. Tant que P2 n'est pas livrée, rien ne change pour l'utilisateur : les deux agents restent en Sonnet.

### P3 — Implémenteur Opus pour les tâches délicates

1. L'étape 2 de `feature` fait marquer « Opus » les tâches de concurrence, de migration de données ou d'état partagé
   entre plusieurs écrans, par une ligne du corps de la tâche, recopiée par `task-brief`.
2. L'étape 4 lance ces tâches, et l'implémenteur neuf des tours 4-5 du fix loop d'une tâche Sonnet, en Opus passé
   explicitement ; les autres, et les tours 1-3, en Sonnet.
3. `sdd-implementer` garde `model: sonnet` ; sa description cite l'exception.

## 5. Filet sur l'existant

Aucun test ne fige le `model:` ni l'`effort:` des agents, hors `derive-checker` (`tests/test_rules.sh:276`) et
`humanizer-writer` (`tests/test_humanizer_hook.sh:377-379`). Caractérisation à écrire avant la modification : pour
chaque fichier de `global/agents/`, `model:` vaut l'alias actuel, et seul `sdd-task-reviewer` porte `effort:`
(`low`). Les tâches de P1 et P2 mettent ensuite à jour les lignes de ce test qu'elles changent.

## 6. Origine

Demande nouvelle, née de la génération 5.5 (Opus, Sonnet, Haiku) et de Fable 5.2 ; ni régression ni défaut ancien.
Hors périmètre : la 5.6 dans `modelSettings` (R4), au reste à faire. R5 : proposition d'une session renoshield,
mesurée sur les transcripts depuis le 23/11.

## 7. Dette du code touché

Les agents ne gagnent ou ne changent qu'une ligne de frontmatter et de description, les skills qu'un mot ou une
phrase (étapes 2 et 4 de `feature`, étape 8 de `bugfix`) : aucune fonction modifiée, aucun écart à la grille.
