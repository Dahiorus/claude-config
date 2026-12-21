# `pr-risk` suit harnais, nos ajouts par-dessus

## 1. Demande initiale

> Point 13 sur pr-risk, mon skill doit récupérer les mises à jour du harnais et ajouter mes customisations par dessus

> mise à jour de pr-risk en récupérant les updates du harnais

Origine : point 13 de `docs/reste-a-faire.md`, réécrit le 2026-12-21 (PR #261) ; il remplace l'ancienne piste
« reporter nos divergences dans harnais ».

## Contexte

`global/skills/pr-risk/SKILL.md` est une copie de `softwarevidal/harnais@36c6033`
(`plugins/harnais/skills/pr-risk/SKILL.md`), avec des ajouts locaux : compte gh du profil (§ 1), vérification de
chaque danger (§ 5), `rm -f` avant d'écrire le commentaire, commentaire en français, `publish.sh` au lieu de
`gh-pr-upsert-comment.mjs`, marqueur `pr-risk-humains` (§ 7), sans glossaire en infobulles, signature ni demande de
relecteurs. Rien ne prévient d'une mise à jour amont : la copie vieillit sans qu'on le voie.

Faits vérifiés le 2026-12-21 :

- Le marketplace `harnais` est installé dans tous les profils (README, « `humanizer` et `impeccable` viennent de la
  marketplace `harnais` ») et se met à jour seul (`autoUpdate: true` dans `known_marketplaces.json`). Son clone,
  `~/.claude/plugins/marketplaces/harnais`, est superficiel : une seule révision, `36c6033` n'y est plus lisible.
- La version amont du 2026-12-21 (`92b0ab4`) est identique à celle de `36c6033` : aucune mise à jour à reprendre
  aujourd'hui.
- `git merge-file <local> <version amont de référence> <nouvelle version amont>` rejoué sur des copies : un
  changement amont hors de nos ajouts (§ 0, « Never judge CI status. ») se réapplique sans conflit (code 0) ; un
  changement amont dans un passage que nous avons réécrit (§ 7, « Post without asking. ») laisse un conflit marqué
  `<<<<<<<` (code 1).
- La version amont a 10 lignes de plus de 120 colonnes, et `md_long_lines` (`tests/test_rules.sh`, lancé au
  pre-commit) vise `global/*.md`, sous-dossiers compris.

Vocabulaire : contexte « Skill repris d'un plugin » de `docs/domaine.md` (version amont, révision de référence, version
amont de référence, ajout local, reprise).

## Approches

| Approche | Principe | Pour | Contre |
|---|---|---|---|
| A. Référence versionnée et fusion à trois voies | Le dépôt garde une copie de la version amont de référence. Une reprise fusionne (`git merge-file`) notre `SKILL.md` avec la nouvelle version amont, depuis cette version amont de référence | Un changement amont hors de nos ajouts passe seul ; un conflit est marqué à l'endroit exact ; notre `SKILL.md` reste un fichier complet, lisible et lié tel quel | Une copie de plus dans le dépôt |
| B. Patch de nos ajouts | Le dépôt garde `ajouts.patch` ; `install` applique le patch à la version amont du clone | Pas de copie de référence | Un patch rejoué sur une nouvelle amont échoue en bloc (pas de marqueurs) ; le skill installé n'existe plus dans le dépôt, donc les tests sur `SKILL.md` (`Not read:`, bloc `publish.sh`) ne lisent plus ce qui tourne |
| C. Surcouche à l'exécution | Notre skill dit « lis le skill amont, puis applique ces changements » | Aucune copie | Le modèle concilie deux textes contradictoires à chaque appel ; rien de testable |

Recommandation : A. B perd les tests du skill réel, C rend le comportement imprévisible.

Décision (2026-12-21) : approche A, version amont de référence versionnée et fusion à trois voies.

## Conception (approche A)

- `amont/harnais/pr-risk/SKILL.md` (nouveau) : copie octet pour octet de la version amont de référence, hors de
  `global/` (ni liée dans `~/.claude`, ni soumise aux 120 colonnes).
- `bin/pr-risk-reprise` (nouveau, bash) : la reprise.
  1. Lit la version amont dans `${HARNAIS_DIR:-$HOME/.claude/plugins/marketplaces/harnais}`, fichier
     `plugins/harnais/skills/pr-risk/SKILL.md`, et sa révision (`git -C <clone> rev-parse --short HEAD`). Fichier
     absent → message sur stderr, code 2, rien de modifié.
  2. Version amont identique à la version amont de référence → « pr-risk à jour (harnais@<révision>) », code 0,
     rien de modifié.
  3. Sinon : `git merge-file` de `global/skills/pr-risk/SKILL.md` avec la version amont de référence et la
     nouvelle version amont ; la version amont de référence devient la nouvelle ; la révision de référence du
     commentaire de tête devient `<révision>`.
     Fusion propre → résumé (lignes amont ajoutées et retirées), code 0. Conflits → leur nombre et la consigne
     « résoudre les marqueurs dans global/skills/pr-risk/SKILL.md », code 1. Le commit reste à faire à la main.
- Signal : `test_pr_risk_amont_a_jour` (nouveau test, dans la suite complète, donc au pre-push et non au
  pre-commit) compare la version amont du clone réel (`$REAL_HOME/.claude/plugins/marketplaces/harnais`, comme
  `test_external_controls_keep_end_markers` : `setup_sandbox` remplace `HOME`) à la version amont de référence.
  Clone absent → test sauté sans échec. Différence → échec « harnais a changé pr-risk : bash bin/pr-risk-reprise ».

Décision : `bin/pr-risk-reprise` et `test_pr_risk_amont_a_jour` refusent un `SKILL.md` qui contient des marqueurs
de conflit (`^<<<<<<< `, `^=======$`, `^>>>>>>> `) : la reprise sort en 1 sans rien fusionner, le test échoue avec
« conflits non résolus dans global/skills/pr-risk/SKILL.md ».

Décision : risque accepté. Entre une reprise en conflit et sa résolution, les sessions lisent les marqueurs ;
la fenêtre est courte et surveillée par la personne qui a lancé la reprise, qui résout avant tout autre travail.

Décision : échec du test au pre-push tant que la mise à jour amont n'est pas reprise ; `install` ne lance pas la
reprise.

Raison : un avertissement se perd dans la sortie de `tests/run.sh`, et une reprise lancée seule
par `install` laisserait des marqueurs de conflit dans le skill lié sans personne pour les résoudre.

- Commentaire de tête du `SKILL.md` local réécrit : « Version amont : softwarevidal/harnais@<révision>
  (plugins/harnais/skills/pr-risk), référence dans `amont/harnais/pr-risk/SKILL.md`. Ajouts locaux : <liste>.
  Mise à jour amont, dans claude-config et sur demande (jamais pendant une évaluation) : `bash bin/pr-risk-reprise`,
  puis résoudre les conflits en gardant les ajouts locaux. » Il perd « les évolutions se font là-bas » et
  « Divergences locales, à garder à la recopie ».
- Lignes longues : une reprise ajoute à notre `SKILL.md` les lignes amont telles quelles, parfois au-delà de
  120 colonnes ; les replier créerait un conflit à chaque reprise suivante.

Décision : `md_long_lines` exempte une ligne de `global/skills/pr-risk/SKILL.md` qui figure telle quelle dans la
version amont de référence ; une ligne longue que nous ajoutons reste signalée.

## 2. Portée

| Endroit | Ce qu'il devient |
|---|---|
| `global/skills/pr-risk/SKILL.md` | commentaire de tête réécrit (ci-dessus) ; corps inchangé |
| `amont/harnais/pr-risk/SKILL.md` | nouveau, copie de la version amont `92b0ab4` (identique à `36c6033`) |
| `bin/pr-risk-reprise` | nouveau |
| `tests/test_pr_risk_reprise.sh` | nouveau : tests du script, sur un faux clone (`HARNAIS_DIR`), et `test_pr_risk_amont_a_jour` |
| `tests/run.sh` | inchangé : `bin/*` est déjà dans le motif de shellcheck (ligne 56) |
| `tests/test_rules.sh`, `md_long_lines` | exemption des lignes amont (lignes identiques à la version amont de référence) |
| `tests/test_rules.sh`, `test_external_controls_keep_end_markers` | inchangé : il lit toujours `Not read:` dans notre `SKILL.md`, qui reste le skill exécuté |
| `tests/test_pr_risk_publish.sh` | inchangé : le bloc `publish.sh` reste dans notre `SKILL.md` |
| `githooks/pre-commit` | inchangé : il ne lance pas le nouveau test (amont changé ≠ commit fautif) |
| `bin/claude-config install` | inchangé (la reprise reste manuelle) : le lien `~/.claude/skills/pr-risk` vise toujours `global/skills/pr-risk` |
| `docs/domaine.md`, contexte « Skill repris d'un plugin » | « Dans le code » complété : version amont de référence et script |
| `README.md` | une ligne sur `bin/pr-risk-reprise` sous la table des skills (`pr-risk`) |
| `docs/reste-a-faire.md`, point 13 | le mécanisme rayé ; ses deux « Reste » (`pr-risk-head` dans `push.md`, signature en profil vidal) restent ouverts |
| Appelants de `pr-risk` (`pr/*.md`, `feature`, `bugfix`, `feedback-triager`) | inchangés : le skill garde son nom, son verdict et sa ligne `Not read:` |

N'est plus lu : rien. `glossary.md` et les scripts `.mjs` de l'amont ne sont pas suivis : nos ajouts les remplacent
(`publish.sh`, pas d'infobulles). Un nouveau fichier amont n'est pas signalé (hors périmètre, § 6).

## 3. Données existantes

Aucune donnée en base. La version amont de référence part de la version amont du jour, égale à `36c6033` : le
premier passage du test est vert, sans reprise.

## 4. Critères d'acceptation

**P1 — Reprendre une mise à jour amont** (une seule story)

- Amont identique à la version amont de référence : `bin/pr-risk-reprise` répond « à jour », code 0, aucun fichier
  modifié ; le test passe.
- Amont changé hors de nos ajouts : le test échoue avec la commande à lancer ; la reprise fusionne sans conflit
  (code 0), notre `SKILL.md` contient le changement amont et tous nos ajouts, et garde `<!-- pr-risk-humains -->`
  et la ligne `Not read:` ; la version amont de référence égale la nouvelle version amont, le commentaire de tête
  porte la nouvelle révision.
- Amont changé dans un passage que nous avons réécrit : code 1, marqueurs de conflit dans notre `SKILL.md`, nombre
  de conflits affiché ; la version amont de référence et la révision sont quand même mises à jour (la fusion est
  faite, il reste à la résoudre).
- Conflit non résolu : notre `SKILL.md` contient encore un marqueur de conflit → la reprise sort en 1 sans rien
  fusionner, même amont « à jour », et le test échoue avec « conflits non résolus », même clone absent.
- Clone présent sans le fichier `pr-risk` (retiré ou renommé dans harnais) : la reprise sort en 2 ; le test échoue
  avec « harnais n'a plus pr-risk (<chemin>) : garder le skill sans version amont ou le retirer » (décision du
  2026-12-21, relecture du plan).
- Clone absent : la reprise sort en 2 avec un message, rien de modifié ; le test est sauté.
- Combinés : amont changé à la fois hors de nos ajouts et dans un passage réécrit → le changement hors ajouts est
  appliqué et le conflit marqué, code 1 ; reprise relancée après une reprise réussie → « à jour ».
- Après une reprise, `md_long_lines` ne signale pas une ligne longue venue de l'amont, mais signale toujours une
  ligne longue que nous ajoutons.

## 5. Filet sur l'existant

`md_long_lines` est couvert par `tests/test_rules.sh` (lignes longues, tableaux, `description:`) : l'exemption
ajoute ses propres cas. Le commentaire de tête de `SKILL.md` n'est lu par aucun test : rien à figer.

## 6. Origine

- Traité : point 13 de `docs/reste-a-faire.md` (défaut ancien : copie sans suivi depuis l'import de `pr-risk`).
- Hors périmètre de cette spec : les deux « Reste » du point 13 ; le suivi des autres fichiers de l'amont
  (`glossary.md`, scripts `.mjs`, nouveau fichier) ; un autre skill repris d'un plugin (aucun aujourd'hui).

## 7. Dette du code touché

`md_long_lines` (`tests/test_rules.sh`) : une fonction awk de 8 lignes, sans écart à la grille ; l'exemption s'y
ajoute sans la réécrire. Les autres fichiers touchés sont nouveaux.
