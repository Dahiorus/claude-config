# `review` : commentaires de fichier

Lu depuis l'étape 4 de `review.md`, quand au moins une remarque confirmée vise un fichier du diff
(`gh pr diff <n°> --name-only`) sur une ligne que GitHub ne sait pas commenter (`line` hors des hunks). Elle
devient un commentaire du fichier, avec son fil : l'auteur peut y répondre et le résoudre.

1. Texte : celui de l'étape 4 (gitmoji, gravité, `texte`), avec `fichier:ligne` juste après la gravité, car GitHub
   n'affiche pas de ligne. Ni bloc `suggestion` ni `start_line` : le code de la correction va en bloc de code.
   Ces textes vont dans `<fichiers.json>`, `[{"path": …, "body": …}]`, confié à l'agent `humanizer-writer` en même
   temps que le fichier de la review, vérifié par `jq empty` et signé comme lui (`.[].body`), puis contrôlé avant
   l'étape 3 : `jq -e --arg s '<signature>' 'all(.[].body; endswith($s))' <fichiers.json>`.
2. Fichier de la review sans la clé `event` : le même `gh api …/reviews --input <chemin absolu en clair>` crée alors un
   brouillon, visible de soi seul. Garder `id` et `node_id` de la réponse. Refus parce qu'un brouillon de soi existe
   déjà : ne pas y toucher, c'est le travail de l'utilisateur ; s'arrêter et le dire.
3. `bash ~/.claude/skills/pr/fichiers.sh <node_id> <fichiers.json>`. Code non nul : supprimer le brouillon créé à
   l'étape 2 (`gh api -X DELETE repos/<owner/repo>/pulls/<n°>/reviews/<id>`), reporter ces remarques dans le `body`
   avec les remarques hors diff, avant « À vérifier », sans leur signature (le `body` garde la sienne, en fin, seule),
   remettre `event: "COMMENT"` et publier comme à l'étape 4 ; le rapport cite l'erreur.
   Suppression en échec : ne pas republier, GitHub refuserait une seconde review tant que le brouillon existe ;
   publication en échec, et le rapport donne l'`id` du brouillon et la commande pour le supprimer.
4. Envoyer : `gh api repos/<owner/repo>/pulls/<n°>/reviews/<id>/events -f event=COMMENT`. Puis relire
   `gh api repos/<owner/repo>/pulls/<n°>/reviews/<id> --jq '{state, body}'` : `state` vaut `COMMENTED` et le `body`
   est là, sinon le rapport cite la réponse (review partie sans sa synthèse).
   Échec de l'envoi : relire d'abord `state`. `COMMENTED` : la review est partie, continuer. `PENDING` :
   supprimer le brouillon comme à l'étape 3, sinon la relance s'arrêterait dessus à l'étape 2, puis publication en
   échec (étape 4 de `review.md`).
