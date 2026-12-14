# `comments` : issues Sonar

Lu depuis l'étape 1 de `comments.md`, sur sa propre PR, quand son contrôle trouve Sonar (check run ou commentaire du
bot).

## Lecture (étape 1)

Le `details_url` du check run du contrôle donne la clé du projet (`id=`) et le n° de PR (`pullRequest=`) ;
puis MCP `search_sonar_issues_in_projects` (`projectKeys` cette clé,
`pullRequest` ce n°, `issueStatuses` `OPEN`, `CONFIRMED`, `pageSize` 500), toutes sévérités et tous types.
Chaque issue est un retour : sa `key`, rattachée à `component` sans le préfixe `<clé>:` et à
`textRange.startLine` (sans `textRange`, au fichier seul), texte `<rule> (<severity>) : <message>`.
Pas de check run Sonar : un commentaire de `sonarqubecloud[bot]` dans la conversation (déjà lue hors fil) →
non lues, « aucune analyse Sonar sur <sha7> » (analyse pas encore publiée).
Check run pas `completed` → non lues, « analyse Sonar en cours sur <sha7> » (les
issues d'un commit plus ancien seraient périmées). `completed` avec une `conclusion` autre que `success`,
`failure` ou `neutral` (`cancelled`, `skipped`, `timed_out`…) → non lues, « analyse Sonar non aboutie sur
<sha7> ». `gh api`, MCP `sonarqube` absent ou en erreur → non lues, « issues Sonar non lues : <cause> ».

## Réponse (étape 4)

Aucune réponse sur la PR. Corrigée → rien d'autre, l'analyse du commit poussé la ferme. Écartée →
statut proposé, `falsepositive` (la règle se trompe sur ce code) ou `accept` (écart voulu : imposé par le
framework, hors règle du projet), avec la raison passée par l'agent `humanizer-writer`, montré dans le rapport et
appliqué après accord par `change_sonar_issue_status` (`key`, `status`, `comment` : la raison) ; sans accord,
rien n'est écrit dans Sonar et l'issue revient au `/pr comments` suivant ; un échec est cité dans le rapport pour
cette issue, les autres continuent. La sévérité `BLOCKER` n'est pas `**[bloquant]**` : elle ne fait ni redemander
de relecture ni relancer la boucle (étape 6).
Issue Sonar écartée « cas limite » : statut `accept`, sa ligne de pertinence en tête de la raison.

## Rapport (étape 5)

Les issues Sonar y figurent avec leur `key`, leur règle, leur rattachement, le SHA du correctif ou le statut
proposé et sa raison, et la mention Sonar de l'étape 1 le cas échéant (« aucune analyse Sonar sur <sha7> »,
« analyse Sonar en cours sur <sha7> », « analyse Sonar non aboutie sur <sha7> » ou « issues Sonar non lues :
<cause> »).
