# `merge` : Jenkinsfile et déploiement

Lu depuis l'étape 4 de `merge.md` : « Jenkinsfile » quand le dépôt en a un à la racine, avant de merger ;
« Déploiement » quand un push sur main déploie, après le merge.

## Jenkinsfile

Dépôt avec un `Jenkinsfile` à la racine : le statut `continuous-integration/jenkins/pr-head` n'apparaît
qu'une fois le build lancé, et rien côté GitHub n'empêche de merger sans lui. Ne merger que lorsqu'il est `SUCCESS`
sur le SHA poussé (`gh pr view --json headRefOid,statusCheckRollup`). Absent ou `PENDING` : attendre et revérifier
toutes les quelques minutes, sans timeout plus court que celui du `Jenkinsfile`. `FAILURE`/`ERROR`, ou toujours
absent après ~15 min : ne pas merger, rapporter avec le lien Jenkins (`targetUrl`).

## Déploiement

Si un push sur main déploie : lister les runs du commit mergé par `gh run list --branch main --commit <sha>` (`<sha>` :
`mergeCommit.oid` de `gh pr view <n°> --json mergeCommit`, un merge en rebase change le SHA), jamais filtrés sur un nom
de workflow accentué. Aucun run : revérifier toutes les 10 s, et toujours rien après ~2 min → le rapporter. Suivre
chaque run listé (`gh run watch <id> --exit-status` en arrière-plan, `run_in_background`) jusqu'au succès ou à l'échec,
et le rapporter. Tous en succès → rejouer un ou deux scénarios de recette sur l'environnement déployé (agent
`recette-runner`, modèle `haiku` passé explicitement, comme l'action `recette` du skill `pr`, `recette.md`). Écart
→ le relire soi-même (étape 4 de `recette.md`), puis le rapporter s'il tient, sans revenir en arrière seul.
