# `comments`

L'invocation vaut demande de corriger, pousser et répondre.

1. Retours en attente de soi (soi : compte du profil), filtrés par auteur si la consigne le dit (« de alice ») :
   - **Fils** : `gh api graphql`, `reviewThreads` avec `isResolved`, `subjectType`, `all: comments { totalCount }`,
     `first: comments(first: 1) { nodes { state author { __typename login } } }`,
     `last: comments(last: 1) { nodes { author { login } } }`,
     `comments(first: 100) { nodes { databaseId path line originalLine body createdAt author { __typename login } } }`,
     lus avant tout push : `line` passe à null quand un push sort la ligne commentée du diff, `originalLine` garde celle
     d'origine (la ligne d'un retour est `line`, sinon `originalLine` ; fil `FILE`, sur un fichier entier : celle que
     cite son texte, `line` y vaut 1 sans rien désigner). Gardés : non résolus, dont le
     dernier commentaire (`last`) n'est pas de soi, ou, sur sa propre PR, fil de soi seul, sans réponse
     (`totalCount` 1 : sa propre review est un retour ; sur la PR d'un autre, c'est l'auteur qui la
     traite). Exclus : fils d'une review en brouillon (`state` `PENDING`) et fils dont le premier commentaire
     (`first`) est d'un auteur de type `Bot`.
     Sauf Copilot (`copilot-pull-request-reviewer`) : ses fils sont des retours comme les autres, chacun reçoit
     sa réponse.
   - **Hors fil** : commentaires de la conversation (`gh api repos/<o/r>/issues/<n°>/comments --paginate`) et `body`
     non vide des reviews (`gh api repos/<o/r>/pulls/<n°>/reviews --paginate`). Exclus : commentaire contenant
     `<!-- pr-risk -->`, review `PENDING`, auteur de type `Bot`, commentaire de conversation de soi
     (c'est une réponse ; seul le `body` d'une review de soi reste un retour, sur sa propre PR seulement). Chacun est
     découpé en points (puce, paragraphe, remarque préfixée
     de `/pr review`) ; un point est traité, donc exclu, quand un commentaire de soi autre que `pr-risk` le cite
     (`> …`, mot pour mot). Rattachement : un point qui cite `fichier:ligne`, un `fichier`, ou un symbole qu'un grep trouve dans
     un seul fichier du diff, est rattaché à ce fichier (et cette ligne) ; sinon il vaut pour toute la PR.
     `body` d'une review de `/pr review` : un titre n'est pas un point ; les points de « Critique de design » valent
     pour l'écran qu'ils jugent ; un point « À vérifier » dont la vérification n'établit pas le déclencheur est écarté
     (« déclencheur non établi »), avec sa réponse proposée. Un point sous le titre « Réserves » rappelle un fil ou un
     point déjà écrit, qu'il lie : il n'est pas un retour.
   - **Issues Sonar**, sur sa propre PR seulement (sur celle d'un autre, son auteur les traite : rien n'est lu, sans
     mention ; une consigne « de alice » les exclut aussi : elles n'ont pas d'auteur relecteur). Contrôle : check run
     `SonarCloud Code Analysis` (app `sonarqubecloud`) du dernier commit (`gh pr view <n°> --json headRefOid`) :
     `gh api 'repos/<o/r>/commits/<headRefOid>/check-runs?check_name=SonarCloud%20Code%20Analysis'` (sans ce
     filtre, 30 check runs par page cacheraient le sien), ou commentaire de `sonarqubecloud[bot]` dans la
     conversation (déjà lue hors fil). `gh api` en erreur → non lues, « issues Sonar non lues : <cause> ».
     Ni l'un ni l'autre : rien, sans mention (dépôt ou PR non analysés).
     L'un des deux : lire `comments-sonar.md` (ligne « Lu »), qui lit les issues ; chaque issue est un retour.
   Aucun retour → « aucun retour en attente », suivi de la mention Sonar s'il y en a une, et s'arrêter.
2. Pour chaque retour : vérifier le commentaire dans le code, puis le trier comme dans `~/.claude/skills/feature/tri.md`
   (« Tri des retours »). Plus de 3 retours (fils, points hors fil et issues Sonar) : la vérification et le tri passent
   par l'agent `feedback-triager` (mode `retours`, modèle `sonnet` passé explicitement), qui reçoit les retours (id,
   `path`, `line`, texte ; pour un point hors fil, son origine, commentaire ou review et id, et son rattachement), les
   critères du tri ci-dessous, le chemin de la grille du projet, la base de la PR (`baseRefName`) et la description de
   la PR (spec liée comprise), et rend, pour chacun, son tri, la preuve (`fichier:ligne`) et la correction envisagée ;
   la session corrige.
   Les issues Sonar comptent dans ce seuil ; l'agent reçoit pour chacune sa `key`, l'origine « issue Sonar », son
   rattachement et son texte.
   Tri :
   - « à corriger » (« à corriger » du tri de `feature`) → corrigé (règle générale plutôt que cas, comme pour
     l'action `recette` (`recette.md` du skill `pr`)). Fichier de rendu dans un projet qui a `PRODUCT.md`,
     `DESIGN.md` ou `.impeccable/` → skill `impeccable`, comme dans `feature` (« Interface »).
   - « écarté » (faux ou hors règle du projet) → raison, qui relit d'abord la source qu'elle invoque (issue, schéma,
     `origin/<base>`, avis de `pr-risk` ; `gh issue view <n>`, `git show origin/<base>:<fichier>`,
     `gh pr view <n°> --comments` pour le commentaire `<!-- pr-risk -->`) et cite ce qu'elle y a lu. Un retour de
     faible pertinence (cas limite du tri de `feature`), sur sa propre PR comme sur celle d'un autre,
     est écarté « cas limite », non corrigé, avec une réponse proposée qui cite sa ligne de pertinence ;
     jamais un écart de conformité à la demande, ni un point cosmétique qui viole une règle écrite du projet
     (« Écarté » du tri de `feature`), ni une régression courante ou rare que la spec ne demande pas, ni un
     commentaire ou un passage de doc que la branche a rendu faux (« Cas limite » du même tri).
   - « à trancher » (« à trancher » du tri de `feature`, ambigu, changement de comportement non prévu par la spec)
     → sa ligne de pertinence, puis options et recommandation ; rien n'est corrigé avant l'accord. La recommandation
     n'est une décision qu'après l'accord de l'utilisateur : avant, aucun fichier ni réponse ne la présente comme
     tranchée.
3. Relire les retours (requêtes de l'étape 1, hors Sonar) : d'autres arrivent entre la review et le push ; un retour
   nouveau passe par l'étape 2 et entre dans ce push. Puis contrôle des copies d'une règle changée (étape 1 de
   `push.md`) et vérification du projet ; rouge → ne pas pousser. Commits au format de `CONTRIBUTING.md`,
   `push` simple.
   Correctif qui change ce que la description annonce (règle, chiffre, option retenue) : la mettre à jour
   (`update-desc`, `SKILL.md`) et la relire contre le diff comme à l'étape 4 de `push.md`, avant la review du tour
   suivant ; titre resté sur l'ancienne règle : `gh pr edit <n°> --title`, que `update-desc` ne touche pas.
   Un commit plus ancien de la PR dont le message annonce l'ancienne règle
   ne se réécrit pas (`push` simple) : le noter dans `final-review.md`, c'est `squash` qui en réécrit le message.
4. Répondre à chaque fil corrigé
   (`gh api repos/<owner/repo>/pulls/<n°>/comments/<databaseId>/replies -F body=@<fichier>`) :
   ce qui a changé, le SHA et le sujet du commit (un `squash` qui suit efface le SHA). Ne pas résoudre les fils :
   c'est au relecteur. Fils non corrigés : réponse proposée, montrée dans le rapport et dans `final-review.md`,
   publiée après accord.
   Chaque réponse de l'étape (fils corrigés ou non, points hors fil, raisons Sonar) s'écrit dans son propre fichier
   (Write) ; tous les fichiers de l'étape sont confiés une fois à l'agent `humanizer-writer`, avant d'être montrés ou
   publiés (il garde les citations telles quelles). Règle « GitHub
   signature » du harnais dans le contexte (profil vidal) : chaque réponse publiée sur GitHub (pas les raisons Sonar)
   finit par une ligne vide puis la signature, ajoutée après le passage, dans un appel Bash à part de la publication
   (la garde lit le fichier avant que la commande tourne).
   Chaque appel `gh api` ou `gh pr comment` publie le fichier passé, sans copie : une copie n'a pas eu de passage, la
   garde la refuse. Son chemin absolu s'écrit en clair dans la commande, sans variable ni boucle : refusées aussi.
   Points hors fil corrigés : un seul commentaire de conversation (`gh pr comment <n°> --body-file <fichier>`) qui
   cite chaque point (`> …`, mot pour mot) avec ce qui a changé, le SHA et le sujet du commit. Points non corrigés :
   comme les fils ; tant qu'aucune réponse ne les cite, ils restent en attente.
   Issues Sonar : « Réponse » de `comments-sonar.md`.
   Réponse approuvée telle quelle, déjà passée par l'agent `humanizer-writer` : marqueur `# humanizer: déjà relu`
   en fin d'appel, sinon le hook `humanizer-hook.sh` la refuse et un second passage changerait le texte approuvé.
   Réponse modifiée à la demande de l'utilisateur : nouveau passage, montrée de nouveau.
   Réponses publiées : redemander la relecture à l'auteur du premier commentaire de chaque fil qui en a reçu une, et
   de la review ou du commentaire d'où vient chaque point hors fil qui en a reçu une
   (`gh pr edit <n°> --add-reviewer <login1>,<login2>`), hors soi, l'auteur de la PR et les auteurs de type `Bot`.
   Relecteur qui a déjà approuvé (dernier avis décisif `APPROVED`, filtré comme `approvals` de `SKILL.md`, dont on
   garde `submittedAt` : la requête d'`approvals` ne rend que les logins) : seulement si l'un des retours répondus
   porte un commentaire de lui, bloquant et publié après son approbation. Dans un fil, chacun de ses commentaires
   compte, pas seulement le premier (`author.login` et `createdAt` de `comments(first: 100)`) ; hors fil, la date
   est le `created_at` du commentaire ou le `submitted_at` de la review ; jamais la date de la réponse. Bloquant :
   préfixe `**[bloquant]**` ; sans préfixe, ce que l'étape 2 de `review.md` et la grille rendent bloquant (résultat
   faux, faille de sécurité, perte de données, objet de la PR ou critère d'acceptation non atteint, test de
   non-régression absent d'un correctif). Sinon pas de demande, le rapport le dit.
   Ce « bloquant sans préfixe » suit le plafond de pertinence de l'étape 2 de `review.md`.
   Échec (un login non collaborateur fait refuser toute la liste, 422) : un appel par login, le rapport cite l'erreur
   de chaque échec. Réponse publiée plus tard, après accord : même demande pour son auteur, même règle d'approbation.
5. Tri, SHA et, pour chaque point hors fil, origine et rattachement dans `final-review.md`, leçons dans `lecons.md`.
   Rapport : décompte corrigés (SHA) / écartés, une ligne pour tous les cas limites écartés (leurs ids),
   que l'utilisateur peut reprendre, puis seuls les « à trancher » détaillés, lien de la PR.
   Le rapport et `final-review.md` ajoutent « relecture redemandée à <logins> » (ou l'erreur de la demande),
   et « non redemandée à <logins> (approuvé, aucun bloquant répondu publié depuis) ».
   Issues Sonar : « Rapport » de `comments-sonar.md`.
6. **Boucle**, sur sa propre PR seulement (sur celle d'un autre, c'est l'auteur qui corrige : une seule paire). Un
   tour est une paire `review` puis `comments` ; le premier est celui de l'invocation. Un tour en lance un autre si
   sa review a publié au moins une remarque `**[bloquant]**` nouvelle et que son `comments` a poussé un correctif.
   La review relancée ne relit que les correctifs (périmètre de l'étape 0 de `review.md`) ; le `comments` relancé ne
   traite que les remarques qu'elle vient de publier, les retours non corrigés des tours précédents gardent leur tri.
   Arrêt : review qui ne publie aucune bloquante (ou rien), aucun correctif poussé, « à trancher » en attente
   d'accord, vérification rouge, ou 3 tours, le premier compris. Le rapport dit le nombre de tours et ce qui reste
   ouvert : « à trancher », réponses en attente d'accord, réserves que la review rapporte. Les
   non-bloquantes de la review qui arrête la boucle restent en attente : le rapport les liste, un `comments`
   ultérieur les traite.
