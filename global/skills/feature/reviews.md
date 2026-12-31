# Feature : reviews

## Étape 7 — Reviews

**Automatiques**, sans attendre de demande, dès la vérification (et la recette) au vert : `ponytail:ponytail-review` et
review complète par **Opus** (`sdd-final-reviewer`, modèle passé explicitement) sur toute la branche, en parallèle, plus
les angles que `pr-risk` ajoute selon le risque, `frontend-reviewer` si le diff touche Angular et l'audit `impeccable`
s'il touche un fichier de rendu (« Dosage des reviews », ci-dessous). Leur brief dit de rejouer dans un dépôt jetable ou
un `git worktree add`, dans un dossier neuf par relecteur (`mktemp -d`), jamais par `git switch` ni édition dans le
dépôt de travail. Spec ou plan décrivant un changement
livré par un autre dépôt : relire le diff de sa PR avant de lancer les reviews, et aligner spec et plan sur ce qu'il
livre. La review Opus vérifie d'abord la fidélité (demande initiale → spec → plan → code, ci-dessous) puis applique la
grille qualité. Grille du projet ou non, elle cherche aussi les erreurs avalées et les tests absents, avec les règles de
`/pr review` (`~/.claude/skills/pr/review.md`, étape 2) ; ses gravités deviennent I pour bloquant (C si l'échec perd ou
corrompt des données), M pour non-bloquant, M rédigé en question pour question. Écrire les deux dans `final-review.md`
du dossier de suivi (skill `pr`, « Dossier de suivi », qui définit `<sujet>` et fait réutiliser un dossier existant :
celui de `feat/<sujet>-p<n>` pour les PR suivantes d'une feature en PR multiples, un fichier par story), avec en tête,
une fois le verdict d'Opus rendu, `Relue par Opus : <SHA complet du commit relu>` (`push-suite.md` du skill `pr` la lit
pour ne pas relire deux fois ; sans verdict, pas de ligne), numérotées une
fois pour toutes (`P1…` pour ponytail, `C1…`, `I1…`, `M1…` par gravité pour Opus), puis **trier les points** (`tri.md`)
une fois toutes les reviews lancées rendues (aucun commit de correctif pendant que l'une d'elles tourne : elle relit les
commits en route) : corriger d'office les « à corriger », rapporter comme `tri.md` (« à trancher », corrigés d'office,
cas limites), puis corriger ce que l'utilisateur retient (« corrige 1 et M3 », « corrige tout » = suivre les
recommandations, y compris après un `/clear` : relire `final-review.md`) ; chaque point corrigé y reçoit son SHA. Avant
de corriger, relire `execution.md` (« Règles de l'exécution »). Skill ou agent modifié : après les correctifs, relancer
la recette sur le texte final, avant `/pr push` (`execution.md`, étape 6).
Une fois tous les correctifs faits, relancer aussi la vérification (étape 5) et, hors skill ou agent, rejouer les
scénarios de la recette qu'ils touchent. Le rapport complet de chaque review va dans
`ponytail-review.md` et `opus-review.md` du même dossier, écrits par le contrôleur à partir de la réponse des agents
(`~/.claude/skills/feature/SKILL.md`, « Interdits des agents de contrôle »). Une décision qui change en cours de plan ou
de correctif (comportement, choix de conception, critère, § de la spec), ou une phrase de la spec ou du plan devenue
fausse, même sans changement de comportement, amende la spec, puis le plan et sa table de traçabilité, dans le commit
qui change le code ; avant d'amender, relire `conception.md` (spec) ou `plan.md` (plan).
Spec amendée après la réponse à un « à trancher » : elle ne repasse pas dans Plannotator si la réponse dit quoi faire ;
si l'amendement change le comportement ou la portée au-delà de la réponse, la rouvrir (`--gate`) avant
d'écrire le code, comme à l'étape 1b.
Le plan amendé après son approbation, lui, ne repasse pas dans Plannotator.
Les points non retenus
(`tri.md`) restent dans `final-review.md` : `/pr push` ne reporte au reste à faire et en issues que ceux que « Report »
de `tri.md` retient. Enfin, noter les leçons de la session dans `lecons.md`, avec leur étiquette (format : skill `pr`,
« Dossier de suivi »)

**Review finale** — avant la grille qualité, Opus vérifie la chaîne : chaque phrase de la demande initiale est couverte
par la spec, chaque exigence de la spec (en PR multiples : celles des tâches communes et des stories livrées jusqu'à
cette PR) par du code et un test, qui échoue quand on retire le code qu'il couvre (garde, branche, branchement d'un
geste à son effet : voir **Plan** dans `plan.md`) ou, pour un retrait visible, quand on remet l'élément (retrait sans
effet visible : pas de test propre), et le diff ne contient rien que la spec ne demande, hors la tâche de mise à jour de
la doc (voir **Plan** dans `plan.md`) et les commentaires que la branche a rendus faux.
Un écart (ajout, omission, règle appliquée à une partie seulement de sa portée) est au moins Important.

## Dosage des reviews (étape 7)

Le code est généré : la relecture est l'étape où la dépense vaut le plus. Elle se dose sur le risque de la branche.

- Avant de lancer les reviews : `git fetch origin <base>` (compte du profil ; `<base>` : `baseRefName` de la PR, sans PR
  la branche principale du dépôt), puis `git merge-tree --write-tree HEAD origin/<base>`.
  Conflit : sortie 1 et sortie standard non vide ;
  fetch en échec ou autre erreur → la diagnostiquer, sans conclure.
  Conflit, branche jamais poussée → noter le SHA local, puis `git rebase origin/<base>`, sans réunir les commits. À
  chaque arrêt, l'agent `rebase-resolver` propose (modèle `opus` passé explicitement), la session applique ; intention
  ambiguë → attendre la décision ; abandon → `git rebase --abort`. Puis les noms que la base a renommés (étape 4 de
  `~/.claude/skills/pr/rebase.md`, depuis le SHA noté), vérification refaite, et recette si elle a joué un
  fichier en conflit : les reviews jugent le code qui sera mergé.
  Branche déjà poussée : ne pas la réécrire ; noter le conflit en tête de `final-review.md` et au rapport, il se règle
  par `/pr <n°> rebase` ou à `merge`.
- Dans le message qui lance ponytail et Opus, la session invoque aussi `pr-risk` sans argument : il juge la branche
  courante contre sa base. Sans PR sur la branche (cas normal à ce stade), il ne publie rien ; si une PR existe (reviews
  relancées après `/pr push`), il poste ou met à jour son commentaire, ce n'est pas un défaut. Son verdict (niveau,
  dangers) va en tête de `final-review.md`. Une PR existe et `git rev-list --count @{u}..HEAD` donne plus de 0, ou
  échoue (pas d'amont) : il jugerait la PR poussée, pas ces commits, et publierait à côté. Ne pas l'invoquer : `pr-risk`
  est « non lancé » (commits non poussés), donc niveau Moyen et dangers inconnus
  (`~/.claude/skills/feature/SKILL.md`, « Contrôle sans verdict ») ;
  la session ne juge pas le risque elle-même. Recette faite : en citer le verdict et ses trous, tels quels, dans le
  brief de `pr-risk`, de `code-review` et des autres reviews (ils ne lisent pas `recette.md`), sinon ils rapportent
  comme dangers ce qu'elle a déjà réfuté et redécouvrent ses trous. Diff de tests seuls (aucun correctif de prod
  commité) : le dire dans son brief, sinon il suppose un correctif manquant. Chaque danger qu'il rapporte est vérifié
  dans le code (appelants, `git show origin/<base>:<fichier>`, schéma SQL) avant d'être relayé dans la description ou
  `final-review.md` : il déduit parfois d'un docblock ou d'un alias sans lire le SQL.
  Une absence (« seul appelant », « aucune occurrence ») ne se prouve pas sur une sortie coupée (par exemple `head`,
  `tail`, `rtk`, aperçu d'une sortie trop longue) : relancer la recherche sans `rtk` et la lire en
  entier, dans le fichier enregistré si elle est encore coupée.
- **Faible** : rien de plus.
- **Moyen** : en plus, `code-review` avec `high <branche>` (chasse aux bugs).
- **Élevé** : `code-review` avec `xhigh <branche>`.
- Danger « Security » cité, quel que soit le niveau : en plus, `security-review` sur la branche.
- Diff qui touche une app Angular (fichier sous un dossier qui contient `angular.json`), quel que soit le niveau :
  en plus, l'agent `frontend-reviewer` (**Sonnet**, modèle passé explicitement), lancé avec ponytail et Opus. Son
  brief donne la plage, les fichiers front touchés et la spec (le constat pour un bugfix).
- Diff qui touche un fichier de rendu (`*.html`, `*.twig`, `*.css`, `*.scss`, gabarit de composant,
  composable Compose, `res/layout/*.xml`), quel que soit le niveau, bugfix compris : en plus, un agent
  `general-purpose` (**Sonnet**, effort `high`, passés explicitement), lancé avec ponytail et Opus, qui charge le skill
  `impeccable` et suit sa référence
  `audit` (`audit.native` pour une app mobile ou native) sur ces fichiers. Son brief donne la plage, ces fichiers,
  la plateforme et la spec (le constat pour un bugfix). Il lui interdit d'écrire où que ce soit (ni édition, ni
  commit, ni switch, ni dossier de suivi, ni `.impeccable/`) : pas de « Save the Report » (le rapport partirait chez
  Impeccable), ni `shot`, ni lancement de l'app ; `impeccable context` se lance, ses directives init ou doctor
  s'ignorent ; sur ces fichiers, s'ils sont web (Electron et WebView compris), `impeccable detect --json` aussi (il
  n'écrit rien ; code 0 = rien, 2 = constats, chacun classé P0 à P3 comme ceux de l'audit, 1 = cible non lue, à
  citer dans le rapport).
  Il ne rend que les défauts introduits par la branche, avec `fichier:ligne`, sans score ni commandes
  recommandées ; sur une app Angular, il laisse réactivité, templates et tests à `frontend-reviewer`. P0 et P1
  deviennent I s'ils passent le plafond du § « Gravité des reviews » de `tri.md`, M sinon ; P2 et P3 M ; jamais C.
  Son brief exige une dernière ligne `Verdict : <n> points` (`Verdict : aucun point` sinon) : sans elle, l'audit
  est coupé (`~/.claude/skills/feature/SKILL.md`, « Contrôle sans verdict »).
- `code-review` et `security-review` partent dès le verdict rendu, depuis la session (`code-review` lance ses propres
  agents), `frontend-reviewer` et l'audit `impeccable` sans l'attendre ; jamais avec `--comment` ni `--fix`. Aucun
  ne voit les points des autres. Numérotation : `R1…` pour `code-review`, `S1…` pour `security-review`, `F1…` pour
  `frontend-reviewer`, `U1…` pour l'audit `impeccable` ; rapport complet dans `code-review.md`,
  `security-review.md`, `frontend-review.md` et `impeccable-review.md` du dossier de suivi.
- Le tri attend toutes les reviews lancées. Un point trouvé par plusieurs reviews garde un seul numéro et cite les
  autres (`I2, aussi R1`) : sur quelques features, ces renvois disent quel angle trouve ce que les autres ratent. Un
  angle qui n'apporte rien de propre se retire de ce dosage.

## Excuses et réalité

| Excuse | Réalité |
|---|---|
| « Pas le temps, je fais une review courte » | Review complète, ou on dit que ce n'est pas prêt. |
| « Les retours de review sont dans le chat, ça suffit » | Ils vont dans `final-review.md` : le `/clear` les efface du chat. |
| « Je demande si l'utilisateur veut une review » | Non : ponytail-review et Opus se lancent seuls à la fin du développement. |
