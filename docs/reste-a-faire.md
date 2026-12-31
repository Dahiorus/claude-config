# Reste à faire

Mis à jour le 2026-12-31.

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
7. ~~**Jamais `git stash` pour voir un test rouge**~~ Fait : `sdd-implementer` (mutation, ni `git checkout` ni
   `git stash`), contrôleur de `feature`, `bugfix` étape 4 (que suit `bug-worker`).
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
10. ~~**Repointer une PR posée sur une branche sans être une pile GitHub** (une pile, GitHub la repointe au
    merge-async, `merge.md` étape 4) : `/pr merge` (étape 5, `merge.md`) supprime la branche
    distante sans toucher aux PR ouvertes qui la visent ; `gh pr edit --base main` reste à la main. `rebase.md`
    (étape 2) sait déjà rebaser une PR repointée. Plusieurs façons (repointer avant la suppression, ou seulement
    avertir), et une écriture sur la PR d'un autre auteur. (« Limites » de la PR #186)
    Cas voisin (review de #187) : la condition « visée par une PR ouverte » de `merge.md` étape 4 envoie en
    merge-async une PR visée hors pile GitHub, et le nettoyage attendrait un repointage qui n'arrive pas. À trancher
    par un essai GitHub (`merge-async` accepte-t-il ce cas ?). Il ajoute un garde (toujours sur `<headRefName>` une
    minute après `MERGED` : ne pas supprimer la branche, signaler la PR suivante) ou restreint la condition, avec
    l'item corrigé.~~ Fait : `merge-async` réservé à la pile GitHub (`.stack`), PR du dessus repointée ou
    signalée au nettoyage (spec `2026-12-09-repointer-pr-suivante-design`).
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
14. ~~**Nettoyage du `CLAUDE.md` du dépôt** : il est à son budget (71/71 lignes), et une leçon de la PR 248 (recette
    d'un agent modifié dans une session neuve) n'a pas pu y entrer. Passer chaque règle en revue : celles qu'un
    programme peut vérifier deviennent un hook ou un test (règle de tête du fichier), les autres se condensent, se
    déplacent dans le skill qui les applique, ou partent si elles ne servent plus. (PR 248, leçons)~~ Fait :
    71 → 31 lignes. Règles des hooks et des skills dans `.claude/rules/`, chargées selon le fichier touché. Hook
    git `pre-commit` (shellcheck des scripts du commit, colonnes, budgets), permissions `deny` sur `git add -A`
    et `pgrep -a`/`-fa`/`--list-full`, recette à blanc et leçon de la PR 248 dans `feature` et `bugfix`
    (spec `2026-12-15-nettoyage-claude-md-design`).
15. ~~**`/derive` ignore `.claude/rules/`** : les règles ciblées ne sont pas contrôlées contre le code, alors qu'elles
    l'étaient dans `CLAUDE.md`. Ajouter ces fichiers aux documents de référence (`derive/SKILL.md`, sa
    `description`, `derive-checker`, `docs/domaine.md`). Pertinence : rare, gêne, correctif petit. (PR #249,
    review)~~ Fait : chaque fichier de règles versionné est un document de référence, ses motifs `paths:` n'y
    affirment rien. Un point d'entrée nommé dans un README, un skill avec `description` ou un script cité par son
    skill n'est plus une logique non documentée. Hors périmètre (spec
    `2026-12-17-derive-regles-ciblees-design`) : motifs `paths:` sans fichier
    visé, `CLAUDE.local.md` et fichiers importés par `@`.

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
13. ~~**`pr-risk` suit harnais, nos ajouts par-dessus**~~ (décision du 2026-12-21, remplace « divergences à reporter
    dans harnais ») : ~~le skill local doit reprendre les mises à jour de `plugins/harnais/skills/pr-risk` puis
    réappliquer nos ajouts ; mécanisme à concevoir, test qui signale une mise à jour amont non reprise.~~ Fait :
    `bin/pr-risk-reprise` (fusion à trois voies avec `amont/harnais/pr-risk/SKILL.md`) et test
    `test_pr_risk_amont_a_jour`. Hors périmètre (spec `2026-12-21-pr-risk-suit-harnais-design`) : les autres
    fichiers de l'amont (`glossary.md`, scripts `.mjs`, nouveau fichier) ne sont pas suivis. ~~Ce passage n'a pas été
    rejoué sur une PR qui avait déjà un commentaire de `pr-risk`. (mémoire du projet)~~ Fait : commentaire de #272
    mis à jour par un second passage.
    ~~Reste : `push.md` ne compare pas encore `<!-- pr-risk-head: … -->` à la tête de la PR avant la suite sans
    relecture humaine. (relecture de cette PR)~~ Fait : « Tête jugée » de `push-suite.md`.
    ~~Reste aussi, en profil vidal : le commentaire de `pr-risk` part sans la signature de la règle « GitHub
    signature » du harnais : signer le fichier, ou trancher que la divergence tient. (relecture de #239)~~ Fait :
    `publish.sh` signe en profil vidal. La garde de harnais laisse passer l'appel (rejouée sur le bloc).
14. ~~**Chemins `assets/vendor/` et `vendor/` du brief de `bug-worker`** (`bugfix`, « Plusieurs bugs en parallèle »,
    `agents/bug-worker.md` et `agents/sdd-implementer.md`) : repris tels quels d'un autre projet. À généraliser en
    « dossiers ignorés par git dont les tests ont besoin », et à vérifier que la copie depuis le dépôt principal
    n'est pas refusée dans le worktree. (reliquat de cette PR)~~ Fait : le contrôleur cite les dossiers dans le brief ;
    `cp -a` est accepté dans le worktree isolé, `git -C <dépôt principal>` y est refusé.
15. **Règle `pr-risk` de `feature` (« Dosage des reviews » de `~/.claude/skills/feature/reviews.md`), reçue d'un autre
    projet par `/notify`** : appliquée telle quelle, avec trois écarts à la grille. ~~Vocabulaire d'un projet PHP/SQL
    (« docblock », « alias », « schéma SQL ») à généraliser~~ : c'est celui de `pr-reviewer`, `sdd-final-reviewer` et
    `pr/review.md`, gardé ; « le dire dans son brief » alors que `pr-risk` se lance sans argument
    (« Dosage des reviews » de `~/.claude/skills/feature/reviews.md`, première puce) : dire comment lui passer
    l'information ; la vérification des dangers avant de les relayer manque aussi à `pr/push.md` (étape 4) et à
    `pr/review.md` (étape 3), qui lancent aussi `pr-risk`. (relecture de cette PR)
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
22. ~~**`Recommended:` désigné par sa lettre dans les `:::question`** : Plannotator ne reconnaît que le libellé entier
    du choix (skill `plannotator`, « Asking the reviewer questions ») ; « Recommended: A. » s'affiche comme une option
    de plus « A. » marquée Recommended, et « Accept recommended » choisit cette option vide. Règle à ajouter dans
    `~/.claude/skills/feature/conception.md` (étape 1) : recopier le libellé, jamais la lettre ; garde possible (test ou
    hook) sur un `Recommended:` qui ne reprend aucun `- [ ]` du bloc. (défaut ancien, vu en recette Plannotator le
    2026-11-24)~~ Fait : règle à l'étape 1 de `conception.md` ; garde non écrite, une seule phrase demande ce bloc.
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
25. ~~**Sorties Bash : 43 % de la croissance de contexte** (analyse du 30/11) : plafond `BASH_MAX_OUTPUT_LENGTH` à
    12 000 posé (#202). Reste : mesurer le gain net (`mesure2.py`, dossier de suivi non versionné
    `.superpowers/sdd/2026-12-01-sorties-bash-read/`), dû depuis le 2026-12-09, puis rayer ce point. Retiré : « avec
    `Read` » dans les agents de review, aucun ne lit un fichier de skill de plus de 12 000 caractères.~~
    Fait : mesuré le 2026-12-30 sur les transcripts depuis le 2026-12-02 (`gain.py` : caractères évités ;
    `part-bash.py` : part de Bash ; les deux dans ce dossier de suivi). Sessions principales : 14 M de caractères
    évités, relectures déduites (environ 5 % de la croissance). La part de Bash n'a pas baissé : 51 % avant et après,
    mesurés depuis le 2026-11-25, sur un autre échantillon que les 43 % du titre.
27. ~~**Hook humanizer : un passage noté couvre toute la session** (`global/humanizer-hook.sh`) : la marque est unique
    par session et sans lien avec le fichier réécrit. Un seul passage, de l'agent `humanizer-writer` ou du skill
    direct, laisse partir les textes publiés ensuite sans qu'ils soient passés. Piste : noter le chemin du fichier
    réécrit et le comparer à `--body-file` ou `--input`. (#201, review non retenue de la PR `humanizer-writer`, R2)~~
    Fait : fichier publié lié à son passage (#201).
29. ~~**Liens orphelins vers un worktree supprimé** (`lib/links.sh`, `remove_orphan_links`) : `install` lancé dans un
    worktree relie `~/.claude` à son `global/` ; une fois le worktree supprimé, un lien dont la source a aussi
    disparu du dépôt principal pointe hors du `REPO_ROOT` courant et n'est pas retiré. Le retrait reste borné à
    `$REPO_ROOT/global/` pour ne pas toucher aux liens d'autres dépôts. (#214 ; #197, review ponytail M2)~~ Fait :
    cibles sous `<racine>.worktrees/*/global/` et `<racine>/.claude/worktrees/*/global/` reconnues.
33. ~~**Hook humanizer : faux refus d'un Bash local qui cite un point de publication** (`global/humanizer-hook.sh`) :
    un heredoc vers le scratchpad ou le dossier de suivi qui contient `gh pr comment … --body-file` avec un chemin
    en backticks est lu comme une publication et refusé. Contournement : Write, ou `# humanizer: sans objet` en fin
    d'appel. Limite déjà notée en `shortcut:` en tête du hook, sans test. Piste : passer à l'arbre `shfmt` de
    main-guard pour ne lire que les commandes exécutées, avec un test qui échoue avant le correctif (heredoc qui
    cite `gh pr comment --body-file` entre backticks → silence) et un autre qui garde le refus d'un vrai
    `gh pr comment --body-file f`. Pertinence : utile, gêne (un tour de refus), correctif moyen. (PR 229, leçons)~~
    Fait : le corps d'un heredoc n'est plus lu, sa ligne d'ouverture et les lignes après sa fin le restent.
34. **PR du dessus hors de `/pr merge`** (hors périmètre de la spec `2026-12-09-repointer-pr-suivante-design`) :
    repointer une PR du dessus d'une branche supprimée ailleurs que par `/pr merge` ; rebaser d'office la PR
    repointée ; PR du dessus dans un fork ; branches des PR intégrées puis fermées que `delete_branch_on_merge` ne
    supprime pas (défaut ancien, la branche reste). Pertinence : rare, gêne, correctif moyen. (PR 234, revues)
35. ~~**Plage des suggestions multi-lignes de `/pr review` non vérifiée** (`global/skills/pr/review.md` l. 75-76 et
    95-99, `global/agents/pr-reviewer.md` l. 62) : un bloc `suggestion` de `start_line` à `line` a été publié sans la
    première ligne de sa plage ; appliqué, il supprimait une ligne de spec. Deuxième récidive malgré les deux phrases.
    Garde attendue (script ou étape de `review.md`, avant `gh api`) : comparer la première et la dernière ligne de la
    suggestion à `sed -n '<start>,<line>p'` du fichier de la PR, et refuser la suggestion en cas d'écart (la passer
    dans le texte). Une fois la garde en place, réduire la phrase de `pr-reviewer.md` à un renvoi. Pertinence :
    utile, risque de perte de ligne chez l'auteur, correctif petit. (MtgCollection PR 200, `/notify`)~~
    Fait : bords ancrés et `global/skills/pr/suggestions.sh`, appelé à l'étape 4 de `review.md`. Hors périmètre (spec
    `2026-12-10-plage-suggestions-design.md` § 6) : réparer la plage d'office, correction côté `LEFT`, autres outils
    qui publient des lignes (`comments.md`, Sonar).
36. **`copilot.sh` jamais lancé contre GitHub** (`global/skills/pr/copilot.sh` l. 15, 19 et 24-25) : le login
    `copilot-pull-request-reviewer[bot]`, la forme de Copilot dans `requested_reviewers` et le commit qu'il relit
    après un push ne sont vérifiés que sur des réponses simulées. Un écart fait rendre `[]` (revue ignorée) ou
    attendre 5 min pour rien. À vérifier sur les PR de renoshield où Copilot est demandé, puis ajuster le motif et
    le stub de `tests/test_pr_copilot.sh`. Pertinence : non vérifié (classé rare), cassé, correctif petit.
    (PR 247, limites)
37. ~~**`/pr review` approuve une bloquante dont le fil a été résolu sans correction** (`global/skills/pr/review.md`
    l. 87 et 149-150, `docs/domaine.md` l. 63 et 73) : retrouvée dans le code, elle est écartée comme déjà faite,
    sans réserve ni remarque nouvelle, et la review part en `APPROVE`. Le trou existait avant la PR 253. Choisir
    entre la republier et en faire une réserve, dire quelle réponse la lève, puis aligner l'invariant de
    `docs/domaine.md`. Pertinence : rare, cassé, correctif petit. (PR 253, review, #255)~~
    Fait : la bloquante repart en remarque nouvelle qui cite le fil résolu ; son nouveau fil se lève comme tout
    point ouvert (`review.md` étapes 2 et 3b).

38. ~~**Opus et Sonnet 5.6 sans `autoCompactWindow`** (`settings/base.json`, `modelSettings`) : la doc de Claude Code
    fait résoudre `opus` et `sonnet` vers la 5.6 depuis la 2.1.354 ; les transcripts du 2026-12-22 montrent
    `claude-opus-5-6` et `claude-sonnet-5-6`. Reste à ajouter leurs clés avec `autoCompactWindow: 250000`.
    Pertinence : courant, gêne, correctif trivial — toute session ou agent en 5.6.
    (hors périmètre de la spec `2026-12-22-modeles-agents-design.md`, R4)~~
    Fait : les deux clés sont dans `settings/base.json`.

39. **`recette-runner` en Haiku jamais joué sur un cas réel** (`global/agents/recette-runner.md`) : la recette
    réelle est « à faire par l'utilisateur » à la prochaine `/pr recette` d'un projet web ; un faux « conforme »
    ramène l'agent à Sonnet. Décision de l'utilisateur le 2026-12-22 (option a). Origine : review Opus M1 de la
    branche `feat/modeles-agents` (pertinence : non vérifié, cassé, correctif petit — un scénario non
    conforme jugé conforme laisse passer un défaut).

40. **`derive-checker` en Haiku jamais joué sur un cas réel** (`global/agents/derive-checker.md`) : la recette
    `claude -p` a vérifié qu'il rend un verdict en Haiku, pas que ce verdict est juste. Au premier `/derive` réel,
    relire dans le code la preuve de chaque dérive rendue, et y vérifier soi-même des affirmations du document que
    le rapport ne cite pas : une dérive manquée ou inventée ramène l'agent à Sonnet. Décision de l'utilisateur le
    2026-12-22. Origine : review de la PR #263, question sur `derive-checker.md:4`, d'abord écartée (pertinence :
    non vérifié, gêne, correctif trivial — une dérive manquée laisse un document périmé passer pour à jour).

41. **`tests/run.sh` lance les tests un par un** : la suite dépasse 2 min à chaque push. Par fichier, 8 à la fois
    (`xargs -P 8`), elle a pris 1 min 24 avec le même total. Lancer les tests en parallèle dans `run.sh`, avec un test
    du chemin d'échec dans `tests/test_runner.sh`, et mettre à jour la durée citée dans `CLAUDE.md`. Avant de
    commiter, relancer la suite plusieurs fois : les tests de la statusline et du hook graphify (limite de 2 s) peuvent
    devenir instables sous charge. Pertinence : courant, gêne, correctif petit. (PR #265, leçons)

42. **`publish.sh` de `pr-risk` jamais joué en profil vidal** (`global/skills/pr-risk/publish.sh`) : la recette a pris
    le vrai module de signature, mais un faux `gh`. Au premier `pr-risk` d'un projet vidal, vérifier que le
    commentaire est publié et signé ; une garde de harnais qui refuserait l'appel bloquerait `pr-risk` dans ces
    projets. Pertinence : rare, cassé, correctif petit — `node`, le module ou la garde bloque la publication.
    (PR #272, recette)

43. **Hook humanizer : faux refus d'une commande `gh` citée en donnée** (`global/humanizer-hook.sh`) : un `sed` ou un
    `printf` de cas de test qui cite `gh pr comment --body-file` hors heredoc est lu comme une publication et refusé.
    Contournement : écrire les cas avec Write, ou `# humanizer: sans objet`. Piste : ne lire que les commandes
    exécutées (arbre `shfmt` de main-guard), avec un test qui échoue avant le correctif et un autre qui garde le refus
    d'une vraie publication. Pertinence : utile, gêne (un tour de refus), correctif moyen. (PR #280, leçons)

44. **Skills écrits pour `main` seulement** : `/pr push` marche depuis `master`, mais `merge` et `switch` de `pr`,
    `bugfix`, `release`, `todo` et `explain-diff` citent encore `main` ou `origin/main` en dur
    (`global/skills/pr/merge.md`
    étapes 5 et « Nettoyage des branches », `merge-deploiement.md`, `switch.md`). Sur un dépôt resté sur `master`, une
    PR ordinaire est prise pour une PR empilée et le run de déploiement n'est pas trouvé. Piste : `<principale>`, comme
    à l'étape 0 de `push.md`. Pertinence : rare, cassé, correctif lourd. (PR #287, « Limites »)

45. **Merge avec CI jamais joué en vrai** (`global/skills/pr/merge.md` étape 4, `merge-deploiement.md`) : l'attente de
    la CI et du déploiement en arrière-plan, et `--match-head-commit`. Au premier `/pr merge` d'un dépôt qui a une CI,
    vérifier que le merge attend le code 0 et porte sur le SHA suivi, puis que chaque run de déploiement est suivi.
    Pertinence : rare, cassé, correctif trivial. (PR #287, recette à blanc)

46. **`bugfix/SKILL.md` et `pr/review.md` encore denses** : cellules de tableau de plusieurs centaines de mots dans le
    premier, 264 lignes dans le second (seuil 200). Piste : le même découpage que `feature`, un fichier par moment.
    Pertinence : gêne, correctif lourd — règles moins bien suivies une fois le contexte compacté. (dette ancienne,
    § 7 de la spec `2026-12-29-decoupage-skill-feature-design`)

47. ~~**Cas sans réponse dans `feature` et `bugfix`** (textes anciens, repris tels quels par le découpage). Pertinence :
    courant, gêne, correctif petit — l'agent devine, en général juste. (recette à blanc du découpage de `feature`)~~
    Fait (décisions du 2026-12-30) :
    - Après les correctifs de review : vérification relancée, et scénarios de recette touchés rejoués
      (`feature/reviews.md`, `bugfix` étape 8).
    - Étapes 6 et 7 : la session corrige ; un correctif lourd devient une tâche de `sdd-implementer`
      (`feature/tri.md`). La session joue aussi la recette (`feature/execution.md`, étape 6).
    - Spec amendée après un « à trancher » : Plannotator seulement si l'amendement dépasse la réponse
      (`feature/reviews.md`).
    - Spec commitée sur `feat/<sujet>` ; corrections de `ddd revue` sur le plan commitées avant l'ouverture
      (`feature/conception.md`).
    - Tâche de convergence : une ligne dans la table de traçabilité (`feature/execution.md`, étape 5b).
    - `progress.md` et les briefs, rapport de `bugfix` avant le push : faux positifs. Agent dont seul un renvoi change :
      recette en session neuve, comme tout agent modifié.

48. **`pr/SKILL.md` au plafond de 200 lignes** : un renvoi allongé oblige à recouper tout le paragraphe, et un rebase
    le fait passer à 201 (commit refusé). Piste : sortir une section dans son fichier (`## Aide`). Pertinence :
    courant, gêne, correctif petit. (leçons de plusieurs PR depuis le 24/11)

49. **`todo sync` : points ouverts listés à la main avant les lots** (`global/skills/todo/SKILL.md`, `sync`) : un point
    ouvert a été oublié dans les lots des `todo-verifier`. Piste : un script du skill, avec son test, qui rend les
    points ouverts (un point rayé en partie compris), lancé avant de répartir ; `show` s'en sert aussi. Pertinence :
    limité, gêne, correctif petit. (leçon de la PR #292)

50. **Règles de recette écrites deux fois** (`feature/execution.md` étape 6 et `pr/recette.md`) : une règle ajoutée à
    l'une manque à l'autre jusqu'à la review. Piste : une seule définition dans `pr/recette.md`, à laquelle
    `feature` étape 6 et `bugfix` étape 7 renvoient par étape. Pertinence : courant, gêne, correctif moyen.
    (leçons de plusieurs PR, dont la #298)
