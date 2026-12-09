# Reste à faire

Mis à jour le 2026-12-09.

## Features

1. ~~**Paraphrase en tête de `ddd revue spec`** (repris d'EGM, `agents/comprehension.md` de
   google/elephant-goldfish-model) : le relecteur réécrit d'abord en 2 à 5 phrases « ce que la spec propose » et
   « comment marche l'existant selon elle ». Une paraphrase fausse est un défaut. Elle repère une spec dont chaque
   terme est défini mais dont les parties ne s'enchaînent pas. L'auteur la compare à son intention avant
   Plannotator.~~ (PR #135)
2. ~~**Relecteur YAGNI sur la spec** (EGM, `agents/zoom_out.md`) : à l'étape 1 ou 1b de `feature`, en parallèle de
   `ddd revue`, un agent neuf cherche dans le code un utilitaire qui fait déjà le travail, une option spéculative ou
   une optimisation prématurée. Aujourd'hui, ce contrôle n'existe qu'en fin de feature, sur le code
   (`ponytail-review`).~~ Fait : agent `spec-yagni-checker`, à l'étape 1 de `feature`. Hors périmètre (spec
   `2026-11-20-yagni-spec-design`) : les autres axes d'EGM (contexte insuffisant, détail d'implémentation, impasse
   d'architecture) et le contrôle du plan.
3. ~~**Relecteur en échec = « non lancé »** (EGM, `agents/synthesizer.md`) : un agent de review, de convergence,
   `spec-yagni-checker` ou `ddd revue` qui expire ou ne rend rien est relancé une fois. S'il échoue encore, son
   rapport l'affiche « non lancé », jamais « aucun défaut ». Une phrase dans « Exécution » de `feature`,
   à reporter dans `bugfix`.~~ Fait : paragraphe « non lancé » dans « Exécution » de `feature`, renvoi dans
   `bugfix`. Hors périmètre (spec `2026-11-24-relecteur-non-lance-design`) : les autres agents (`pr-reviewer` de
   `/pr review`, `recette-runner`, `feedback-triager`, `lessons-extractor`, `todo-verifier`, `bug-worker`).
4. ~~**Rapport de dérive doc/code** (EGM, `skills/egm-drift-report`) : confronter `CLAUDE.md`, `docs/domaine.md` et les
   `AGENTS.md` au code, et ne lister que les écarts (champ absent, valeur codée en dur, autre bibliothèque que
   prévu). Un mode de `todo` ou un petit skill, lancé à la demande.~~ Fait : skill `derive` et agent `derive-checker`.
   Hors périmètre (spec `2026-12-09-derive-doc-code-design`) : la logique non documentée hors des points d'entrée des
   dossiers cités, un rapport écrit dans un fichier, le lancement automatique (hook, `/pr push`), la correction des
   documents ou du code, d'autres documents (`README.md`, specs).
5. ~~**Hook qui rappelle `humanizer`** : la consigne du `CLAUDE.md` global (commits finaux d'une PR, description de
   PR, réponse de review) s'oublie. Un hook ajouterait un rappel au contexte, sans réécrire la commande, avant
   `gh pr create`, `gh pr edit` et le commit d'un squash. (mémoire du projet)~~ Fait : `humanizer-hook.sh` refuse
   l'envoi sans passage récent. Hors périmètre (spec `2026-11-20-rappel-humanizer`) : texte publié par le MCP GitHub,
   commande cachée (variable, alias, `eval`), message de commit poussé sans force, option d'écriture après un `|`,
   `;` ou `&` entre guillemets (lecture par motif : passer à l'arbre shfmt de main-guard).
6. **`/pr list toutes` limité à 30 PR** : `gh pr list` s'arrête à 30 par défaut ; passer `-L 100` pour
   `--state all` et `--state closed` (`global/skills/pr/SKILL.md`). (mémoire du projet)
7. **Jamais `git stash` pour voir un test rouge** : le brief de `sdd-implementer` et de `bug-worker`, et le rôle de
   contrôleur de `feature` et `bugfix`, disent d'utiliser `git checkout <rév> -- <fichiers>` (puis remettre) ou un
   worktree sur `main`, comme l'`AGENTS.md` du projet s'il le demande. `git stash` échoue sur les fichiers en
   intention d'ajout et met de côté un test déjà suivi. (leçon d'une session d'un autre projet, revenue sur
   plusieurs de ses PR)
   Le rouge par mutation de `bugfix` (issue de couverture) restaure déjà le code par `git checkout`, sans `git stash`.
8. ~~**Collecte des leçons sans règle qui grossit** (audit de `lecons.md` et du `CLAUDE.md`, 2026-11-21) : sur ~135
   leçons, ~35 % sont ponctuelles, ~20 % déjà couvertes, et 8 groupes de frictions sur 10 sont revenus malgré leur
   règle. À faire avec `/feature` (touche `merge.md` étape 2, `lessons-extractor`, `tests/`) : étiquette `méca`,
   `jugement` ou `ponctuel` sur chaque ligne de `lecons.md` (un `ponctuel` ne produit pas de règle) ; une friction
   mécanisable devient un test, un hook ou un script, jamais une phrase ; une récidive met la règle en cause au lieu de
   la reformuler ; budget de lignes du `CLAUDE.md` vérifié par un test ; règle citée dans `lecons.md` quand la
   friction revient, pour retirer celles qu'on ne cite plus.~~ Fait : leçons étiquetées, tri et récidive dans
   `lessons-extractor`, test `line_budget_overruns`. Hors périmètre (spec) : hook de format des leçons, nettoyage des
   dossiers de suivi, budget d'un autre projet. Écarté (spec, R3) : retirer les règles qu'on ne cite plus, car une
   règle qui marche n'est jamais citée ; la citation sert à repérer les récidives. (#180)
9. ~~**Récidive d'une règle globale entre projets** (question en revue de #184, 2026-11-23) : `lessons-extractor` ne
   lit que les dossiers de suivi de son dépôt. Une règle d'un skill ou d'un agent global citée une fois dans un projet
   et une fois dans un autre n'est jamais vue comme citée deux fois, alors que la deuxième citation impose de mécaniser
   ou de retirer. Piste : pour une règle globale, l'extracteur de `claude-config` lit aussi les `lecons.md` des
   autres dépôts (`~/IdeaProjects/*/.superpowers/sdd/*/`, liste à fixer). Écarté : demander aux sessions des projets
   d'analyser leurs leçons à la main (le merge de chaque projet le fait déjà, réponses à fusionner sans règle).
   À vérifier : que tous les projets vivent sous `~/IdeaProjects`.~~ Fait : tout extracteur cherche le fragment
   d'une règle globale dans les `lecons.md` de tous les projets (`find ~`), sans rien d'un autre projet dans un texte
   publié. Hors périmètre (spec `2026-11-23-recidive-entre-projets-design`) : dédoublonner deux
   `notify` reçus pour la même règle, normaliser le chemin du format de citation, lire les `final-review.md` des
   autres projets.
10. **Repointer une PR posée sur une branche sans être une pile GitHub** (une pile, GitHub la repointe au
    merge-async, `merge.md` étape 4) : `/pr merge` (étape 5, `merge.md`) supprime la branche
    distante sans toucher aux PR ouvertes qui la visent ; `gh pr edit --base main` reste à la main. `rebase.md`
    (étape 2) sait déjà rebaser une PR repointée. Plusieurs façons (repointer avant la suppression, ou seulement
    avertir), et une écriture sur la PR d'un autre auteur. (« Limites » de la PR #186)
    Cas voisin (review de #187) : la condition « visée par une PR ouverte » de `merge.md` étape 4 envoie en
    merge-async une PR visée hors pile GitHub, et le nettoyage attendrait un repointage qui n'arrive pas. À trancher
    par un essai GitHub (`merge-async` accepte-t-il ce cas ?). Il ajoute un garde (toujours sur `<headRefName>` une
    minute après `MERGED` : ne pas supprimer la branche, signaler la PR suivante) ou restreint la condition, avec
    l'item corrigé.
11. **Hook humanizer : deux écritures d'API de relecture non vues** (`global/humanizer-hook.sh`) : `gh api -X put`
    en minuscules (`API_WRITE` ne lit que `POST|PUT`, à vérifier : `gh` accepte-t-il la casse ?) et
    `-X PUT …/reviews/<id>/dismissals -f message=…`, qui publie du texte sans contrôle (`API_PATH` ne connaît pas
    `/dismissals`). Chaque garde reçoit son test qui échoue avant le correctif. (Hors périmètre de #187, relecture)
12. ~~**Nettoyer les worktrees oubliés** (agent, skill ou plugin) : ceux de Herdr et des projets. Un worktree se
    supprime quand trois conditions sont réunies : aucun changement depuis 7 jours, contenu identique à la PR
    associée, PR mergée sur main. Aujourd'hui, seul `/pr merge` (`merge.md`, « Nettoyage des branches ») retire
    les worktrees de la branche qu'il merge ; ceux d'une PR mergée ailleurs ou d'une session abandonnée
    restent.~~ Fait : `global/skills/pr/worktrees.sh`, lancé par un hook `SessionStart` une fois par 24 heures et
    par `/pr worktrees`. Hors périmètre (spec `2026-12-04-worktrees-oublies-design`) : branches locale et
    distante d'un worktree retiré ; dossiers vides hors registre ; dépôts hors de `~/IdeaProjects` ; recherche
    de la PR par SHA ; retrait au choix des worktrees gardés.
13. ~~**Pertinence des retours de review** (`feature`, « Tri des retours », et `/pr review`) : les bugs et les points
    hors périmètre trouvés sont souvent des cas limites trop pointus. Les corriger mène à la surqualité, et les
    correctifs retardent les nouvelles features. Chaque retour doit porter une évaluation courte de sa pertinence
    (probabilité, impact réel) : l'explication actuelle est trop verbeuse, le développeur ne la juge pas et
    accepte sans réfléchir.~~ Fait : ligne `Pertinence :` et grille probabilité × impact au tri de `feature`,
    gravités plafonnées. Hors périmètre (spec `2026-12-03-pertinence-retours-design`) : la sortie des plugins
    `ponytail-review`, `pr-risk` et `code-review`.

## Corrections

1. ~~**Dossier de suivi : `feature` et `pr` à aligner** : `feature` réutilise le dossier existant et prend la
   définition de `<sujet>` du skill `pr`.~~ (PR #134)
2. ~~**Briefs et paquets de review hors du dossier de suivi** en PR unique ou en P1 : `feature` les met dans le
   dossier de suivi de `pr` pour toute PR.~~ (PR #134)
3. ~~**Télémétrie des projets déjà en vidal** : le hook de démarrage n'applique un profil qu'aux projets qui n'en ont
   pas (`profile.sh`, `session_start`) ; un projet passé en vidal avant la PR #136 attend `/profile vidal`.~~ (#137)
   Décision (#144) : pas de réapplication au démarrage ; `/profile <profil>` à la main dans chaque dépôt déjà
   profilé, pour la coupure perso et le retrait du jeton vidal.
4. ~~**Endpoint Exploradora en `http://`** (`settings/local.json`, réglages utilisateur) : en-tête Bearer et nom du
   dépôt en clair ; à vérifier côté Exploradora (réseau interne ou `https://`).~~ (#138) Risque accepté : collecteur
   docker interne à Vidal (IP privée, absent du DNS public), sans TLS sur le 443.
5. ~~**Jeton Exploradora recopié dans chaque `settings.local.json`** : piste `otelHeadersHelper` qui lit
   `~/.claude/exploradora.token`.~~ (#139) Caduc : le profil ne pose plus le jeton et `apply` le retire. (#144)
6. ~~**Préfixe `GH_TOKEN=$(gh auth token -u …)` des skills** (`pr`, `notify`, `release`, `todo`, `pr-risk`,
   `CLAUDE.md`) : à retirer une fois le hook du plugin `profile` éprouvé, il sert encore quand le hook n'a pas
   tourné. (spec 2026-11-17-profile-plugin) (#140)~~ Fait : jeton de session (spec 2026-11-18-jeton-session-skills).
7. ~~**Découper `mods/profile/scripts/profile.sh`** (260 lignes depuis `require_token`, seuil 200). (spec
   2026-11-17-profile-plugin, § 7) (#141)~~ Caduc : la grille de `feature` ne fixe plus de seuil de fichier aux
   scripts shell ; `profile.sh` n'a qu'un rôle, le profil du projet.
8. ~~**Code non nul de `profile.sh account` dans les skills** (`pr`, `notify`, `release`, `todo`, `pr-risk`) : ils
   ne disent que « vide sans profil : compte actif » ; depuis la validation, `account` peut échouer (code 1,
   message) et le skill devrait s'arrêter. (review finale de feat/profile-plugin, M7) (#142)~~ Fait : règle R1
   (spec 2026-11-18-jeton-session-skills).
9. ~~**Variables OTEL des profils ignorées** : Claude Code refuse la télémétrie d'un `settings.local.json` ; elle part
   de `~/.claude/settings.json`, dépôts perso compris. Retirer OTEL et `secretEnv` du profil vidal, couper en perso
   par `OTEL_METRICS_EXPORTER=none`, adapter `/profile`. Après #143. (session krema, recette de #143)~~ (#144)
10. ~~**Clés de télémétrie dupliquées** : les cinq clés que retire `apply` sont écrites dans `merge_profile`
    (`profile.sh`) et dans le skill `/profile`, sans test qui compare les deux listes. (reliquats de #145)~~ Fait :
    `test_profile_skill_lists_merge_telemetry_keys` (#146).
11. ~~**`GH_TOKEN` hérité du shell** : compte du profil non connecté, `session-start` n'exporte rien et un `GH_TOKEN`
    du shell passe le test des skills ; fermer en comparant `gh api user --jq .login` au compte. (spec
    2026-11-18-jeton-session-skills, R7)~~ Fait : `profile.sh require-token` (spec 2026-11-18-jeton-session-skills,
    R8).
12. **Jeton d'un `cd` annulé** : un `cd` hors des répertoires de travail est annulé par Claude Code, mais
    `cwd_changed` (`profile.sh`) a déjà posé le jeton du dossier cible ; `gh` hors skills part avec le mauvais
    compte. Les skills sont gardés par `require-token`. (recette de feat/jeton-session, R-1) Reste après le
    correctif de `fix/profile-cwd-reset` (un dossier hors dépôt, `/tmp` ou scratchpad, garde le compte du dossier
    quitté) : le `cd` annulé vers un dépôt, d'un autre profil ou sans profil, laisse son jeton au retour
    (`shortcut:` de `cwd_changed`). Gardé aussi (décision de la PR #160) : un `cd` qui tient d'un dossier hors
    dépôt vers un autre, ajouté par `/add-dir`, vide le jeton, l'ancien dossier n'ayant pas de compte.
13. **Divergences de `pr-risk` à reporter dans harnais** : la copie locale (softwarevidal/harnais@36c6033) garde le
    compte gh du profil (`require-token` avant la recherche de son commentaire), la vérification de chaque danger
    dans le code (§ 5), le `rm -f` du fichier avant d'écrire le commentaire (§ 7) et un commentaire en français
    publié par un bloc bash, sans les scripts `gh-pr-*.mjs`. Ce
    passage n'a pas été rejoué sur une PR qui avait déjà un commentaire de `pr-risk`. (mémoire du projet)
    Reste : `push.md` ne compare pas encore `<!-- pr-risk-head: … -->` à la tête de la PR avant la suite sans
    relecture humaine. (relecture de cette PR)
14. **Chemins `assets/vendor/` et `vendor/` du brief de `bug-worker`** (`bugfix`, « Plusieurs bugs en parallèle », et
    `agents/bug-worker.md`) : repris tels quels d'un autre projet. À généraliser en « dossiers ignorés par git dont
    les tests ont besoin », et à vérifier que la copie depuis le dépôt principal n'est pas refusée dans le
    worktree. (reliquat de cette PR)
15. **Règle `pr-risk` de `feature` (« Dosage des reviews »), reçue d'un autre projet par `/notify`** : appliquée telle
    quelle, avec trois écarts à la grille. ~~Vocabulaire d'un projet PHP/SQL (« docblock », « alias », « schéma
    SQL ») à généraliser~~ : c'est celui de `pr-reviewer`, `sdd-final-reviewer` et `pr/review.md`, gardé ; « le dire
    dans son brief » alors que `pr-risk` se lance sans argument (« Dosage des reviews », première puce) : dire comment
    lui passer l'information ; la vérification des dangers avant de les relayer manque aussi à `pr/push.md`
    (étape 4) et à `pr/review.md` (étape 3), qui lancent aussi `pr-risk`. (relecture de cette PR)
16. ~~**Règles de l'audit du `CLAUDE.md` restées en prose** (2026-11-21) : deux contrôles proposés n'ont pas été
    écrits. Agents qui citent `git grep` sans `git -C <racine>` : trois exceptions (`todo-verifier` et
    `sdd-task-reviewer` cherchent dans une révision ; le brief de `sdd-final-reviewer` ne donne pas de racine, sa
    review rejoue dans un dépôt jetable). `jq … | hook` dans un test : `guard_raw` (`tests/test_main_guard.sh`) passe
    par un pipe vers un hook qui lit son entrée, donc le motif signalerait un cas sûr. Les règles restent en une ligne
    du `CLAUDE.md`. Le troisième, `fromjson?` sans `type == "object"`, est `test_jq_fromjson_selects_objects`.~~
    Fait : `test_agents_with_root_run_git_from_it` (#180) ; les tests passent leur entrée à un script en here-string,
    `test_tests_feed_scripts_by_here_string`. (#181)
17. ~~**`md_long_lines` compte les lignes longues d'un bloc de code** (`tests/test_rules.sh`) : `git diff -U0` ne dit
    pas si la ligne est dans un bloc. À lire le fichier entier si un cas réel gêne. Les tableaux et la ligne
    `description:` du frontmatter sont exemptés : 8 des 15 derniers commits en ajoutaient.~~ Fait : diff à contexte
    complet, clôtures ``` et ~~~ suivies. (#182)
18. ~~**Écritures git réécrites par `bash-rewrite-hook.sh`** : le mode auto refuse `git add` devenu `rtk git add`. Le
    hook laisserait les écritures git intactes, puis les phrases « Refus du mode auto » partiraient. (leçons de #188,
    #189)~~ Fait : le hook ne réécrit plus rien en mode auto (76e6070), les phrases « Refus du mode auto » sont
    retirées des agents et de `feature`. (#189)
19. ~~**Marques de fin de `ponytail-review` et `pr-risk` en dur dans `feature`** (`Verdict:`, `Looks good. Ship.`,
    `Not read:`) : à revérifier à chaque montée de version du plugin, sinon faux « non lancé ». (reliquat de #188)~~
    Fait : `test_external_controls_keep_end_markers` lit le skill `pr-risk` et le cache de ponytail, vérifié au
    lancement des tests. (#190)
20. **Issues Sonar : suites hors périmètre** de `/pr comments` : security hotspots ;
    SonarQube Server (autre que Cloud) ; compteur de la statusline. (hors périmètre de la spec
    `2026-11-24-pr-comments-sonar-design.md`)
21. **Recette réelle des issues Sonar : correctif poussé sans réponse, statut `accept` posé dans Sonar.** Jouée en
    partie sur renoshield PR 324 (lecture des issues, doublon review/comments trouvé et corrigé) ; ces deux étapes
    n'ont pas été confirmées. À rejouer au premier `/pr <n°> comments` sur une PR de soi analysée par Sonar. (recette
    de la PR des issues Sonar)
22. **`Recommended:` désigné par sa lettre dans les `:::question`** : Plannotator ne reconnaît que le libellé entier
    du choix (skill `plannotator`, « Asking the reviewer questions ») ; « Recommended: A. » s'affiche comme une
    option de plus « A. » marquée Recommended, et « Accept recommended » choisit cette option vide. Règle à ajouter
    dans `feature` (étape 1, ligne 20) : recopier le libellé, jamais la lettre ; garde possible (test ou hook) sur un
    `Recommended:` qui ne reprend aucun `- [ ]` du bloc. (défaut ancien, vu en recette Plannotator le 2026-11-24)
23. ~~**`install` ne retire pas les liens orphelins de `~/.claude`** : après un revert ou la suppression d'un fichier
    de `global/`, le lien mort se retire à la main. Vu pour le skill `profile` et pour le retour arrière de la grille
    qualité.~~ (#197, leçons de la PR de la grille qualité)
    Fait : `install` retire les liens morts qui pointent dans `global/` (`remove_orphan_links`, `lib/links.sh`).
24. ~~**Hook humanizer : `agent_id` d'un appel `Skill` de sous-agent non vérifié** (`global/humanizer-hook.sh`) : le
    hook ne note que les passages sans `agent_id`, supposé présent dans l'entrée d'un sous-agent. À confirmer par un
    appel `Skill` lancé dans un agent, une fois `install` rejoué ; sans `agent_id`, un passage de sous-agent compterait
    pour la session principale. Le fichier de passage vit aussi dans `$XDG_RUNTIME_DIR` : une déconnexion l'efface,
    le transcript prend alors le relais.~~ (PR du passage noté à l'appel du skill)
    Fait : `agent_id` et `agent_type` présents dans l'entrée d'un appel `Skill` de sous-agent (sondage du 30/11,
    spec `2026-11-30-humanizer-writer-design.md`).
25. **Sorties Bash : 43 % de la croissance de contexte** (analyse du 30/11, sessions du 25 au 30/11) : `cat`, `grep`,
    `sed -n`, `gh pr view` et `git diff` pèsent 4,35 M tokens sur 10,2 M. Pistes : `Read` avec plage, `LSP` ou agent
    `Explore` à la place de `cat` et `sed -n` ; `gh … --json` avec `--jq` ; `git diff --stat` d'abord ; hook
    PreToolUse qui avertit, sans refuser, sur un `cat` ou un `sed -n` de plus de 300 lignes. (hors périmètre de la
    spec `2026-11-30-humanizer-writer-design.md`, défaut ancien)
    En cours : plafond `BASH_MAX_OUTPUT_LENGTH` à 12 000 (spec `2026-12-01-sorties-bash-read-design.md`), gain net à
    mesurer une semaine après le merge (`mesure2.py`, dans le dossier de suivi non versionné
    `.superpowers/sdd/2026-12-01-sorties-bash-read/`) avant de rayer ce point. Fichier de skill lu par un agent qui
    dépasse 12 000 caractères (`pr/comments.md` en est à 11 226) : écrire « avec `Read` » dans ces agents
    (`pr-reviewer`, `sdd-final-reviewer`, `frontend-reviewer`). (review non retenue de la PR du plafond, M3 option b)
26. **Relectures après compaction : 9 % de la croissance de contexte** : une même spec relue 16 fois (185 k tokens),
    `pr/review.md` 11 fois. Pistes : résumé court de la spec relu après compaction (comme `progress.md`), consignes
    de compaction (à vérifier dans la doc de Claude Code), `pr/review.md` allégé (~4 k, cas rares à part), signal au
    deuxième compactage. Remesurer avec la même méthode pour chiffrer le gain de `humanizer-writer`. (hors périmètre
    de la spec `2026-11-30-humanizer-writer-design.md`, défaut ancien)
27. ~~**Hook humanizer : un passage noté couvre toute la session** (`global/humanizer-hook.sh`) : la marque est unique
    par session et sans lien avec le fichier réécrit. Un seul passage, de l'agent `humanizer-writer` ou du skill
    direct, laisse partir les textes publiés ensuite sans qu'ils soient passés. Piste : noter le chemin du fichier
    réécrit et le comparer à `--body-file` ou `--input`. (#201, review non retenue de la PR `humanizer-writer`, R2)~~
    Fait : fichier publié lié à son passage (#201).
28. **Lignes courtes laissées par un repli à 120 colonnes** (`tests/test_rules.sh`) : un repli au milieu d'un
    paragraphe laisse une ligne de moins de 40 colonnes suivie d'une ligne de la même phrase, sans effet au rendu.
    Piste : un `md_short_lines` sur les lignes ajoutées, comme `md_long_lines` (hors listes, tableaux, blocs de
    code), branché dans `test_branch_respects_rules`. (leçons des PR `grille-qualite` et `humanizer-writer`)
29. ~~**Liens orphelins vers un worktree supprimé** (`lib/links.sh`, `remove_orphan_links`) : `install` lancé dans un
    worktree relie `~/.claude` à son `global/` ; une fois le worktree supprimé, un lien dont la source a aussi
    disparu du dépôt principal pointe hors du `REPO_ROOT` courant et n'est pas retiré. Le retrait reste borné à
    `$REPO_ROOT/global/` pour ne pas toucher aux liens d'autres dépôts. (#214 ; #197, review ponytail M2)~~ Fait :
    cibles sous `<racine>.worktrees/*/global/` et `<racine>/.claude/worktrees/*/global/` reconnues.
30. **Hook humanizer : fichier réécrit à la main après son passage** (`global/humanizer-hook.sh`, `file_passed`) : le
    passage est lié au chemin, pas au contenu ; un fichier modifié après son passage se publie encore. Une empreinte
    du contenu casserait `pr/review.md`, qui ajoute un bloc `suggestion` après le passage. Piste : empreinte prise
    hors des blocs `suggestion`, si un cas réel le demande. Annuler le passage sur Write ou Edit de la session,
    essayé, est écarté : la correction d'un sens inversé après relecture et la réparation d'un JSON invalide
    (`pr/review.md`) imposeraient un nouveau passage, qui peut réinverser le sens. Pertinence : rare, gêne (texte
    non relu publié), correctif moyen. (hors périmètre de la spec `2026-12-08-humanizer-fichier-passe-design.md`,
    `shortcut:`)
31. **Hooks du plugin graphify non éprouvés** : leurs hooks `PreToolUse` (Bash, Grep, Read, Glob) lancent `uvx` à
    chaque appel, jusqu'à 10 s. Mesuré (`uvx` en cache) : ~80 ms par appel, sans sortie hors d'un projet à graphe ;
    dans un projet à graphe, Bash et Grep reçoivent un `additionalContext` qui ne réécrit pas la commande. Pas
    vérifié : le premier appel d'une version de `graphifyy` (téléchargement), l'interaction en session avec le hook
    rtk et avec la navigation LSP, ni ce que `/graphify` envoie au modèle pour les documents, PDF et images d'un
    projet Vidal. Piste : désactiver les hooks ou borner le plugin au profil perso si l'un de ces points gêne.
    (PR `chores/add-graphify`)
32. **Recette contre la maquette jamais jouée en vrai** (`global/skills/pr/recette.md` étapes 1 et 3,
    `global/agents/recette-runner.md`) : la capture de chaque état et la planche lue avec Read ne sont vérifiées que
    par une recette à blanc. Piste : rejouer `/pr recette` à la prochaine PR frontend dont la spec renvoie à une
    planche, et vérifier que le runner ouvre la planche et capture chaque état. Pertinence : utile, ne bloque rien,
    un runner qui n'ouvre pas la planche se verrait au premier usage. (PR `chore/regles-rouge-maquette`, recette)
33. **Hook humanizer : faux refus d'un Bash local qui cite un point de publication** (`global/humanizer-hook.sh`) :
    un heredoc vers le scratchpad ou le dossier de suivi qui contient `gh pr comment … --body-file` avec un chemin
    en backticks est lu comme une publication et refusé. Contournement : Write, ou `# humanizer: sans objet` en fin
    d'appel. Limite déjà notée en `shortcut:` en tête du hook, sans test. Piste : passer à l'arbre `shfmt` de
    main-guard pour ne lire que les commandes exécutées, avec un test qui échoue avant le correctif (heredoc qui
    cite `gh pr comment --body-file` entre backticks → silence) et un autre qui garde le refus d'un vrai
    `gh pr comment --body-file f`. Pertinence : utile, gêne (un tour de refus), correctif moyen. (PR 229, leçons)
34. **Garde : toute phrase de garde annoncée figée par un plan a son `assert_contains`** (`tests/test_skills.sh`,
    `tests/test_rules.sh`) : trois PR de suite, une phrase que le plan disait figée n'avait pas d'assert (mutation :
    0 FAIL), vue seulement en review Opus. Les plans notent « Figé en Task N » sans citer la phrase : un test ne
    peut pas la retrouver. Piste : la règle de `feature` fait écrire `Figé : « <fragment> » (Task N)`, et un test
    vérifie que chaque fragment cité par les plans de la branche apparaît dans un `assert_contains` de `tests/`
    (anciens plans exclus). Une fois la garde en place, retirer de `global/skills/feature/SKILL.md` la phrase « Une
    phrase de consigne dont dépend la sûreté d'une garde (repli, refus) reçoit son `assert_contains` dans le plan »
    et la reporter dans `bugfix`. Pertinence : utile, gêne (un tour de review), correctif moyen. (PR 231, leçons)
