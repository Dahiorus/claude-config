# Feature : exécution

## Étape 4 — Exécution

`superpowers:subagent-driven-development`. Implémenteur **Sonnet**, dont le brief renvoie à la grille qualité par son
chemin (`~/.claude/grille-qualite.md`, ou grille du projet), sans la recopier. Exception, **Opus** (modèle passé
explicitement) : une tâche que le plan marque « Opus » parce qu'elle touche à la concurrence, à une migration de données
ou à un état partagé entre plusieurs écrans ; et, pour une tâche que Sonnet n'a pas fait passer au contrôle,
l'implémenteur neuf des tours 4-5 du fix loop de `subagent-driven-development` (les tours 1-3 reprennent l'implémenteur
d'origine ; une tâche déjà en Opus reste en Opus, avec un implémenteur neuf comme les autres). Contrôle par tâche
**Haiku** (effort low, de son frontmatter) : compilation + **tests du contexte borné entier** (`tests/<Contexte>`, pas
seulement ceux de la tâche) + présence de chaque test nommé dans le brief et de la preuve du rouge dans le rapport
(sortie ou résumé, voir « Exécution »), rien d'autre ; son brief donne le chemin du paquet `review-*.diff` de la tâche,
à lire avec Read (Haiku reste bloqué sur `git diff`, que le hook réécrit en `rtk git diff`). Un écart de l'implémenteur
au brief, même « pratique », revient au contrôleur, qui amende la spec ou fait corriger : jamais accepté en silence.
Exception : le commentaire que la tâche rend faux, corrigé dans un fichier hors liste et cité au rapport, s'accepte tel
quel. Un
amendement du plan en cours d'exécution (appelant oublié, arbitrage) se reporte dans la spec, dans le même commit. Avant
d'amender, relire `conception.md` (spec) ou `plan.md` (plan). Lot « parallélisable » du plan : contrairement à la règle
de `subagent-driven-development`, ses implémenteurs partent dans un même message, chacun dans un worktree créé par le
contrôleur sur la tête de la branche (`git worktree add -b wt/task-<n> <dossier> HEAD`, `<dossier>` sous le répertoire
de travail pour que le sandbox laisse écrire, avec les fichiers ignorés que le build exige, comme `local.properties`) :
`isolation: "worktree"` part de `main` et disparaît si l'agent s'arrête sans commit. Le brief donne le chemin absolu du
worktree : l'implémenteur y lit, écrit et commite (chemins absolus, `git -C <dossier>`), jamais dans le dépôt principal.
Il rend son rapport dans sa réponse, le contrôleur l'écrit dans le dossier de suivi. Puis leurs commits se reportent sur
la branche dans l'ordre du plan (`cherry-pick`) et le contrôle Haiku passe sur le résultat, tâche par tâche, un seul
agent à la fois (deux contrôles dans le même arbre corrompent les sorties de build) ; son brief
dit que les SHA du rapport de worktree diffèrent après le report et donne le nouveau SHA de chaque tâche. Conflit au
report ou fichier touché hors de sa liste → reprendre les tâches restantes du lot une par une. Dans tous les cas, en fin
de lot : `git worktree remove --force <dossier>` et `git branch -D wt/task-<n>` (le `cherry-pick` change les SHA, `-d`
refuse).
Commentaire devenu faux signalé par un implémenteur du lot : le contrôleur le corrige sur la branche une fois tous les
commits du lot reportés, dans un commit à part.

## Étape 5 — Vérification

Suite complète de tests + analyse statique, sortie lue. Une erreur d'environnement (base injoignable, port) se
diagnostique, elle ne s'ignore pas. Le projet a un reste à faire → le mettre à jour et le commiter ici, avant les
reviews : rayer ce que la branche règle, ajouter le hors périmètre de la spec que « Report » de `tri.md` retient (les
points non retenus en review, définis au même endroit, s'y ajoutent à `/pr push`)

## Étape 5b — Convergence

Vérification au vert : un agent `convergence-checker` neuf (**Sonnet**, modèle passé explicitement) confronte le code à
la spec et au plan, sans la conversation : chaque ligne de la table de traçabilité, chaque critère d'acceptation, chaque
fichier de la portée ; en PR multiples, seulement ceux des tâches communes et des stories de cette PR (les suivantes
sont ignorées). Il ne touche ni au code ni à la spec : chaque exigence absente ou partielle devient une tâche ajoutée à
la fin de la story en cours (en fin de plan pour une PR unique), sous « Convergence N » (N : numéro du tour), titrée
`### Task <N> : …` à la suite de la numérotation du plan (`plan.md`, étape 2), avec le § de spec et le test attendu,
et reçoit sa ligne dans la table de traçabilité ; le contrôleur commite les deux.
Ce test échoue sans le code qu'il couvre, ou, pour un retrait, quand on remet l'élément (voir **Plan** dans `plan.md`).
Tâche de doc : « — » à la place du §, « rouge attendu : aucun (doc) » à la place du test. Avant d'écrire ces tâches,
relire `plan.md`.
Tâches ajoutées → retour à l'étape 4 pour elles seules, puis 5 et 5b. Rien à ajouter → « convergé », plan inchangé.
Toujours pas convergé après 3 tours → s'arrêter et rapporter les écarts restants. Sa sortie va dans `convergence-N.md`
du dossier de suivi (skill `pr`, « Dossier de suivi »). Seul le plan amendé se commite : l'agent rend sortie et tâches
dans sa réponse, le contrôleur les écrit et commite le plan

## Étape 6 — Recette

Si le plan en prévoit une : la faire soi-même dans le navigateur (Playwright), les données de chaque scénario
vérifiées, puis un appel par scénario, comme dans `/pr recette` (`~/.claude/skills/pr/recette.md`, étapes 1 et 3)
mais sans l'agent `recette-runner`, application lancée et arrêtée comme à ses étapes 2 et 6, résultat dans
`recette.md` du dossier de suivi (skill `pr`, « Dossier de suivi »).
Skill ou agent modifié : la
recette est un agent neuf qui l'exécute sur un cas réel, et elle se
relance sur le texte final après les correctifs de review, avant `/pr push`. Avant la review, un skill modifié passe
aussi une recette à blanc : un agent neuf dit ce qu'il ferait dans chaque situation de la spec, sans rien pousser ; son
brief donne le chemin du `SKILL.md` de la branche (le skill installé peut venir d'une autre) et ne souffle pas la règle
visée. Skill découpé en fichiers : une situation par moment, reprise après `/clear` comprise, avec les fichiers lus.
Un agent modifié se recette dans une session neuve (`claude -p`) : la session ouverte peut garder son ancienne
définition, rien ne se conclut d'elle. Prompt que le code envoie à un agent, et dont l'effet fait doute : le jouer avec
un agent neuf sur une copie jetable du fichier réel que ce prompt fait lire ou modifier, sans rien commiter, pousser ni
publier. Application native sans navigateur : jouer le substitut prévu au plan (étape 2) ; la recette visuelle est notée
« à faire par l'utilisateur » dans `recette.md` du dossier de suivi, d'où `/pr push` la reporte. Après plusieurs tours
de correctifs, confronter la taille de la règle et le nombre de décisions qu'elle remonte au besoin d'origine de la
spec, pas seulement aux copies. Si la spec renvoie à une maquette ou une planche, la recette la confronte aussi à
l'écran, état par état (couleur d'icône, survol, bordures) : un style absent de la spec ou de la planche passe les
tests, seul l'œil le voit. Chaque attendu de scénario vient de la spec ; les éléments qu'il cite (boutons,
confirmations, libellés) se lisent dans le code de l'écran concerné, jamais de mémoire, et un écart entre les deux est
un point de recette. Chaque attendu nomme l'écran où il s'observe (page, onglet, étape). Recette à blanc : chaque
hésitation de l'agent (phrases qui se recouvrent, cas sans réponse) est un écart, corrigé avant l'étape 7, sinon les
reviews la retrouvent. Écart trouvé par la recette : lire `tri.md` avant de le classer. Une observation notée en
passant qui contredit un critère de la spec est un écart : elle se trie tout de suite (texte ou code).

## PR multiples, briefs et paquets de review

En PR multiples, chaque PR suivante part de `main` après le merge de la précédente, sur `feat/<sujet>-p<n>`, et refait
les étapes 3 à 8 pour sa story (relance : `/feature implémente @<chemin du plan>`, qui reprend la première story non
marquée « livrée » ; `/feature report` liste les stories livrées et restantes). Chaque PR, unique, première ou suivante,
met ses briefs et paquets de review dans le dossier de suivi de sa branche (skill `pr`, « Dossier de suivi » : lister
l'existant avant de le créer). Les deux scripts se lancent par
`bash ~/.claude/skills/feature/sdd.sh task-brief|review-package <arguments> <ce dossier>`, qui en déduit le nom du
fichier (un paquet de review par plage : une re-review n'écrase pas la précédente). `task-brief` imprime « wrote
<chemin>: N lines », pas le chemin seul : ne pas le capturer par `$(…)`, lire le chemin déjà connu. Le ledger
`progress.md` reste dans le dossier nommé d'après le plan, partagé entre les stories.

## Règles de l'exécution

**Exécution** — avant d'écrire le code, l'implémenteur prouve le rouge dans son rapport : la sortie du test qui échoue,
ou un résumé qui nomme chaque test en échec avec son assertion ou son erreur. Le résumé vaut pour les tests ajoutés
comme pour les tests existants modifiés, et le contrôle l'accepte. Un échec de compilation (symbole encore absent) prévu
par le plan vaut rouge : le brief de l'implémenteur et celui du contrôle le disent, et le contrôle ne le refuse pas. De
même, le brief du contrôle recopie toute décision du plan qui ferait croire à un test absent ou non conforme : test
volontairement écrit autrement (chaîne plutôt qu'enum), cas portés par un fournisseur de données (nommer la méthode et
les clés attendues). L'implémenteur lance les tests du contexte borné entier avant de commiter. Le brief lui fait
remplacer `<modèle de l'implémenteur>` par son propre modèle dans chaque commit. `task-brief` n'extrait que la section
de la tâche : le contrôleur ajoute en tête de chaque brief les contraintes globales du plan (en-tête, conventions,
décisions de relecture déjà prises) qu'elle applique. Ce que le brief ne dit pas ne s'invente pas : NEEDS_CONTEXT. Un
test existant modifié est signalé avec sa raison : la preuve du rouge vaut s'il change d'attendu, sinon il reste vert.
Une tâche de doc (« rouge attendu : aucun (doc) ») n'a ni test ni rouge : le contrôle ne la refuse pas pour cela. Il
en va de même d'un retrait sans effet visible (« rouge attendu : aucun (retrait sans effet visible) »). Un test qui ne
contient que des assertions négatives (« ne contient pas », « n'appelle pas », sortie vide attendue) passe avant le
code : le plan l'écrit « rouge attendu : par mutation (<code à casser>) », et le brief de l'implémenteur et celui du
contrôle la citent comme rouge acceptée. Ce rouge se prouve après le code : la mutation casse le code que la tâche
vient d'écrire, puis l'édition inverse la défait (ni `git checkout` du fichier, qui efface le code non commité, ni
`git stash`). Test d'un retrait : voir **Plan** dans `plan.md` ; retrait déjà fait, la mutation remet l'élément, puis
les éditions inverses le retirent. Pendant qu'un implémenteur travaille, le contrôleur ne commite pas ; si c'est
indispensable, `git commit -- <chemin>` (`git add <chemin>` avant, pour un fichier nouveau). Le fichier de sortie de
chaque sous-agent est à un chemin absolu, hors de tout worktree qui sera supprimé. L'implémenteur l'écrit lui-même,
sauf en lot
parallélisable (étape 4 : rapport dans sa réponse), et son brief le dit : « fichier de sortie à écrire avant de répondre
». À son retour, le contrôleur vérifie que le fichier existe ; s'il manque, il l'écrit à partir de la réponse, sauf la
preuve du rouge, qu'on redemande à l'implémenteur avant le contrôle.

## Excuses et réalité

| Excuse | Réalité |
|---|---|
| « Les tests DB échouent, c'est l'environnement » | Diagnostiquer (port, conteneur) et relancer jusqu'au vert. |
| « Haiku peut aussi juger la qualité » | Non : compilation et tests seulement. La qualité, c'est Opus à la fin. |
| « Petit écart pratique au plan, je le signale » | Pas d'écart. On amende la spec. |
| « Les tests passent, tout le plan est implémenté » | La convergence (5b) compare le code à la spec ; tant qu'elle ajoute des tâches, ce n'est pas fini. |
| « Les tests du plan passent, la tâche est finie » | Le contexte borné entier passe, et le rouge a été vu avant le code. |
| « Tests et code écrits d'un jet, c'est pareil » | Non : sans rouge constaté, le test ne prouve rien. |

## Signaux d'alarme

- Lancer en parallèle des tâches que le plan n'a pas marquées « parallélisable », ou sans worktree isolé.
