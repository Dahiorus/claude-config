# `switch`

1. PR déjà extraite dans l'arbre courant → rien à faire : le dire (arbre propre : `git pull --ff-only`, ou en HEAD
   détaché `git fetch origin pull/<n°>/head && git merge --ff-only FETCH_HEAD` ; refus signalé), puis s'arrêter ;
   modifications gardées. PR hors fork : `git branch --show-current` = `headRefName`. PR de fork, dont le nom de
   branche ne prouve rien (`main`) : arbre courant (`git rev-parse --show-toplevel`) =
   `<racine>.worktrees/pr-<n°>` (« Arbre de la PR » de `SKILL.md`), ou `git rev-parse HEAD` = `headRefOid`.
2. Session dans un worktree (entrée par `EnterWorktree`) → d'abord `ExitWorktree` avec `action: "keep"`, pour ne pas
   changer la branche d'un worktree nommé d'après une autre PR. La suite se joue dans le dépôt principal.
3. Branche déjà extraite dans un autre worktree (`git worktree list` ; PR de fork : seulement le worktree
   `<racine>.worktrees/pr-<n°>`, jamais un worktree trouvé par le nom de branche) → `EnterWorktree` avec
   `path: <ce chemin>`.
4. Arbre courant propre (`git status --porcelain` vide) → `gh pr checkout <n°>` (branche locale suivie, PR de fork
   comprises), puis `git pull --ff-only` si la branche existait déjà.
5. Arbre courant pas propre → ne rien stasher. Lister les fichiers en cause et proposer d'ouvrir la PR dans son
   worktree (`EnterWorktree` sur le chemin de « Arbre de la PR », s'il n'est pas l'arbre courant
   (`git rev-parse --show-toplevel`) ; sinon le dire et s'arrêter) ; refus → s'arrêter.

`/pr main switch` : depuis un worktree, `ExitWorktree` avec `action: "keep"` (le worktree reste sur le disque) ; si la
session n'était pas entrée par `EnterWorktree`, donner le chemin du dépôt principal à ouvrir. Dans le dépôt principal
propre : `git switch main && git pull --ff-only` ; pas propre → le dire et s'arrêter.
