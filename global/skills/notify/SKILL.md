---
name: notify
description: Use when the user invokes /notify, or asks to warn, notify or tell another Claude session or project (« préviens la session android », « notifie claude-config », « dis à la session gecco de… », « transmets à android »).
model: sonnet
argument-hint: "<projet|session> <message>"
---

# Notify

La session qui reçoit n'a aucun contexte : le message doit se comprendre seul.

1. **Trouver la session** — une session porte le titre de sa conversation (« PR 354 fusion »), pas le nom de son
   projet : ne jamais chercher la cible dans les noms. Lancer `bash ~/.claude/skills/notify/sessions.sh <cible>` :
   il rend `nom<TAB>projet<TAB>dossier` des sessions vivantes dont le projet (dossier, worktrees compris)
   correspond à la cible, égalité d'abord (`gecco` → `gecco`, pas `geccoandroid`), sinon inclusion ; casse, tirets et
   soulignés ignorés ; la session courante n'y est jamais. Puis `ListAgents` (le charger par `ToolSearch`, comme
   `SendMessage`, s'il est différé) : garder les noms rendus qui y figurent ; deux lignes du même nom → `to` avec
   son ` [ref]`. Plusieurs candidates → demander laquelle, avec nom et dossier. Aucune, `ListAgents` indisponible ou
   script en échec (sa sortie d'erreur dit pourquoi) → le dire et afficher le message prêt à coller dans la session,
   sans rien envoyer.
2. **Rédiger** — le message de la demande ; sans message (`/notify <projet>` seul), le déduire de ce que la
   conversation vient de proposer pour ce projet, ou le demander si rien n'en ressort. En français, dans cet ordre :
   - **De** : le nom de cette session, son projet et sa branche.
   - **Fait** : ce qui a changé (PR mergée ou déployée, contrat d'API, spec approuvée), avec les liens des PR et les
     chemins **absolus** des fichiers cités (spec, plan). Rien n'a changé (simple demande) → omettre la ligne.
   - **Attendu** : ce que la session doit faire, ou « pour information, rien à faire ». Demande sur un format que
     du code lit ou écrit : joindre un diff ou un exemple réel de ce que ce code lit ou écrit, pas sa seule
     description.
   - **Réponse** : si une action est attendue, « confirme par `SendMessage` à `<nom de cette session>` une fois
     fait ».

   Pour lire une PR, le compte gh vient du profil du projet par le jeton de session que le plugin `profile` exporte :
   les commandes `gh`, `git push`, `git fetch` et `git pull` partent sans préfixe. Avant la première d'entre elles,
   et après tout `cd` vers un autre dépôt, lancer `bash ~/.claude/profile.sh require-token` : s'il échoue, rapporter
   sa sortie et s'arrêter. Un `cd` ne change le jeton qu'à l'appel Bash suivant. Projet sans profil : compte actif.
   Jamais `gh auth switch`.
3. **Envoyer** avec `SendMessage` (`to` = nom exact de la ligne), puis rapport : la session visée et le message
   envoyé.

Une condition dans la demande (« quand la PR est mergée », « une fois le plan approuvé ») se respecte : envoyer
seulement quand elle est remplie, pas avant.
