# Garde humanizer : un fichier publié doit avoir eu son passage

## 1. Demande initiale

`/bugfix https://github.com/Dahiorus/claude-config/issues/201`, basculé en `/feature #201` (le correctif change la
règle « passage récent » de la spec `2026-11-20-rappel-humanizer-design.md`). L'issue :

> `global/humanizer-hook.sh` note un passage humanizer par session, sans le lier au fichier réécrit. Un seul
> passage, par l'agent `humanizer-writer` ou par le skill `humanizer:humanizer` appelé directement, suffit pour que
> les textes publiés ensuite dans la session passent la garde, même s'ils n'ont jamais été réécrits.
>
> Piste : noter le chemin du fichier réécrit au moment du passage, puis le comparer au fichier publié
> (`--body-file`, `--input`, `-F body=@…`). Un fichier différent est refusé.

## Constat qui oriente la conception

Rejoué le 08/12 dans le code et les transcripts (`~/.claude/projects`) :

- La couverture ne vaut pas pour toute la session : `recent_passage` ne compte qu'un passage postérieur au dernier
  message tapé. Le trou est dans un même tour : `/bugfix` fait passer le message de commit, puis `/pr push` crée la
  PR avec une description jamais passée, et la garde laisse partir.
- Le hook voit l'appel `Skill` (`tool_input.skill`, `tool_input.args`), jamais le prompt donné à l'agent ni le
  fichier qu'il édite. Depuis le 01/12, les appels de l'agent `humanizer-writer` citent leur fichier par chemin
  absolu dans `args` dans 100 % des cas (285 appels, dont 10 qui citent deux fichiers). Les appels sans `args` ou
  avec un texte en ligne sont des appels directs de la session, antérieurs à l'agent.
- L'entrée du hook contient `cwd` (déjà lu par `bash-rewrite-hook.sh` et `main-guard-hook.sh`) : un chemin relatif
  se résout contre lui.

## 2. Portée de chaque règle

### R1 : le passage note ses fichiers

`global/humanizer-hook.sh`, branche `Skill` : la marque de session (`mark_file`) devient une liste. Chaque appel
noté (session principale ou `humanizer-writer`, condition `noted_skill_call` inchangée) **ajoute** une ligne par
chemin absolu cité dans `args` qui désigne un fichier ordinaire existant : `<horodatage> <chemin réel>`
(`realpath`). Un chemin est un mot (séparé par une espace) qui commence par `/` ou `~/`, une fois retirés un
préfixe `clé=` et la ponctuation de début (accent grave, guillemets, `(`) ; la ponctuation finale (`.,:;)`, accent
grave, guillemets) est retirée avant le test de fichier : les transcripts montrent des chemins suivis de `:`, `(` ou
d'un point final, et un agent peut citer le chemin en Markdown (review P1). Un appel qui ne cite aucun fichier ajoute une ligne `<horodatage>` seule : passage sans fichier.

### R2 : un point de publication qui envoie un fichier exige le passage de ce fichier

**Fichier publié** : valeur de `--body-file` ou `-F` d'une commande `gh pr|issue`, de `--input`, ou d'un champ
`<clé>=@<fichier>` de `gh api` (`-F`, `--field`). `-` (entrée standard) n'est pas un fichier publié : il suit la
règle du corps en ligne (R4). Chemin relatif
résolu contre `cwd`, `~/` contre `$HOME`, puis `realpath -m`.

Un point de publication qui envoie au moins un fichier publié passe seulement si **chacun** a une ligne de la marque
postérieure au dernier message tapé (n'importe laquelle sans message tapé), avec le même chemin réel. Sinon : refus,
nouvelle cause « fichier publié sans passage », qui nomme le fichier. Chemin fait d'une variable ou d'une substitution
du shell (`"$S/pr.md"`) : le hook lit la commande avant le shell, le fichier est inconnu ; refus, cause dédiée qui
cite le chemin tel qu'écrit et demande le chemin absolu en clair (leçon de la PR GECCO #326).

Le transcript ne compte pas pour un fichier publié (il ne garde pas l'ordre exact avec la marque) : marque effacée
(`XDG_RUNTIME_DIR` vidé à la déconnexion) → refus, le passage se refait. Même limite qu'aujourd'hui pour l'agent.

### R3 : un point de publication sans fichier garde la règle actuelle

`git push --force-with-lease` et `gh pr merge` sans `--body-file` ne citent aucun texte : le message de commit est
passé avant, par `git commit -F`, que la garde ne lit pas. Ils restent jugés par `recent_passage` : un passage
quelconque (avec ou sans fichier, marque ou transcript) postérieur au dernier message tapé. Le titre (`--title`,
`-t`) est un texte en ligne accepté : il accompagne un corps, et un titre fait d'un identifiant n'est pas de la
prose.

### R4 : le corps en ligne

**Corps en ligne** : texte publié écrit dans la commande elle-même : `--body`/`-b`, `--comment`/`-c`, champ
`body=…` de `gh api` sans `@`, et entrée standard (`--body-file -`, `--input -` avec un heredoc), où le texte est
aussi écrit dans la commande.

Décision : un point de publication qui contient un corps en ligne est refusé, même après un passage, sauf
marqueur. C'est le même trou que #201 par une autre porte : `gh pr comment --body "…"` écrit après le passage d'un
autre fichier partirait sans avoir été réécrit, et la consigne demande déjà d'écrire le texte dans un fichier.
Nouvelle cause de refus « corps en ligne », qui demande de passer par un fichier. Ce contrôle ne lit que la commande : il
refuse aussi quand le transcript est illisible, seul cas où la garde ne laisse plus passer sa propre panne. Deux skills écrivent donc leur
commande : `merge.md` (fermer une issue « avec un commentaire » : `gh issue comment --body-file`, puis
`gh issue close`, car `--comment` n'a pas d'option fichier) et `review.md` (corps de l'`APPROVE` :
`gh pr review --approve --body-file`). Le contrôle YAGNI recommandait de garder la règle actuelle (l'issue ne vise
que le fichier publié) ; option non retenue.

### R5 : l'agent et le repli disent les chemins dans `args`

- `global/agents/humanizer-writer.md` : le brief peut donner plusieurs fichiers ; l'appel `Skill` cite chacun par
  son chemin absolu dans `args`, une seule fois pour tous. La réponse donne une ligne `Réécrit :`, `Inchangé :`
  ou `Non réécrit :` par fichier. Sa `description` devient « réécrit en place le ou les fichiers donnés ».
- `global/CLAUDE.md`, § Humanizer : le repli sur le skill direct (agent absent ou `Non réécrit`) appelle le skill
  en mode fichier, le chemin absolu du fichier dans `args`. Un repli sur un texte en ligne note un passage sans
  fichier, qui ne couvre aucun fichier publié.

### R6 : les réponses de `comments.md`

`global/skills/pr/comments.md`, étape 4 : aujourd'hui, toutes les réponses vont dans un seul fichier confié à
l'agent, puis chacune est recopiée dans son propre fichier pour son appel `gh api` ou `gh pr comment`. Avec R2,
chaque copie serait refusée : R6 est imposé par R2, et le brief à plusieurs fichiers de R5 n'existe que pour lui.

Décision : chaque réponse s'écrit dans son propre fichier dès le départ, et tous ces fichiers sont confiés à un
seul agent `humanizer-writer`, qui les cite tous dans un appel au skill (R5). Chaque appel `gh api` ou
`gh pr comment` publie le fichier passé, sans copie. Option non retenue : garder le fichier unique et faire
reconnaître ses extraits par la garde, ce qui demanderait de comparer des contenus.

### Endroits touchés

| Endroit | Ce qu'il devient |
|---|---|
| `global/humanizer-hook.sh`, branche `Skill` | R1 : ajoute une ligne par fichier cité |
| `global/humanizer-hook.sh`, `recent_passage` | lit la dernière ligne de la marque (horodatage seul ou suivi d'un chemin) ; règle inchangée (R3) |
| `global/humanizer-hook.sh`, nouvelle lecture des fichiers publiés | R2 et R4 |
| `global/humanizer-hook.sh`, `deny` | causes « fichier publié sans passage », qui nomme le fichier, et « corps en ligne » |
| `global/humanizer-hook.sh`, `shortcut:` d'en-tête | limite : fichier réécrit à la main après son passage, chemin avec espace non lu |
| `tests/test_humanizer_hook.sh` | cas de R1 à R4 ; les tests qui publient `--body-file /tmp/b.md` après un passage sans fichier passent un fichier dans `args` |
| `global/agents/humanizer-writer.md` | R5 |
| `global/CLAUDE.md`, § Humanizer | R5 |
| `global/CLAUDE.md`, § Navigation dans le code | resserré à 2 lignes : le repli de R5 dépasserait le budget de 26 lignes |
| `global/skills/pr/comments.md`, étape 4 | R6 |
| `global/skills/pr/merge.md`, étape 4 | R4 : commentaire de fermeture par `gh issue comment --body-file`, puis `gh issue close` |
| `global/skills/pr/review.md`, étape 4 | R4 : `APPROVE` par `gh pr review <n°> --approve --body-file <fichier>` |
| `docs/domaine.md`, Garde humanizer | termes « Fichier passé », « Fichier publié », « Corps en ligne » ; « Refus » étendu au fichier publié sans passage |
| `docs/reste-a-faire.md` | point 27 rayé |

Inchangés : `push.md`, `review.md` (hors `APPROVE`), `squash.md`, `update-desc`, `release`, `bugfix` (ils publient déjà par
`--body-file` ou `--input` le fichier passé par l'agent ; `review.md` ajoute un bloc `suggestion` dans le même
fichier, même chemin) ; les marqueurs `# humanizer: sans objet` et `# humanizer: déjà relu`, qui dispensent de tout
contrôle, fichier compris.

## 3. Données existantes

Les marques déjà écrites (un horodatage seul, sur une ligne) se lisent comme un passage sans fichier : elles
couvrent encore les points de publication sans fichier jusqu'au prochain message tapé, jamais un fichier publié.
Rien d'autre n'est stocké.

## 4. Critères d'acceptation

Une seule story, P1 : un texte publié par fichier part seulement si ce fichier a eu son passage.

- Passage de l'agent sur `F`, puis `gh pr create --body-file F` → laissé passer.
- Passage sur `F`, puis `gh issue comment --body-file G` → refus qui nomme `G` (cas de #201).
- Passage sur `F` puis sur `G`, puis publication de `F` puis de `G` → les deux passent (la marque s'ajoute).
- `args` qui citent deux fichiers → les deux sont notés.
- `args` = « réécris …/F. puis …/G : » → `F` et `G` notés (ponctuation finale retirée).
- Chemin relatif (`--body-file b.md`, `cwd` = dossier de `F`) et `--body-file=F`, `-F F`, `--input F`,
  `-F body=@F`, `--field body=@F` → reconnus comme `F`.
- Passage sur `F`, puis message tapé, puis publication de `F` → refus (passage antérieur).
- Passage sans fichier (skill direct sur texte en ligne), puis `--body-file F` → refus.
- Passage sans fichier, puis `git push --force-with-lease` ou `gh pr merge` sans fichier → laissé passer (R3).
- Aucun passage, puis `git push --force-with-lease` → refus (inchangé).
- `--body-file -` → pas un fichier publié, jugé comme un corps en ligne.
- Marqueur `# humanizer: sans objet` ou `déjà relu` avec un fichier jamais passé → laissé passer (inchangé).
- Marque à l'ancien format (horodatage seul) → passage sans fichier.
- Cas combiné : `gh pr create --title "x" --body-file F` avec `F` passé → laissé passer (titre en ligne accepté).
- Cas combiné : deux fichiers publiés dans un appel, un seul passé → refus qui nomme l'autre.
- Corps en ligne (`--body "…"`, `-b "…"`, `-c "…"`, `-f body=…`, `-F body=texte`, `--body-file -`) après un
  passage → refus « corps en ligne ».
- Corps en ligne avec `# humanizer: déjà relu` → laissé passer (inchangé).
- Cas combiné : `gh pr create --title "x" --body "y"` avec un passage → refus (le titre seul ne suffit pas).
- `gh api …/merge-async -f merge_method=rebase` → pas un corps en ligne, jugé par R3.
- Recette (skill et agent modifiés) : depuis la session contrôleur, sur un cas réel, deux fichiers confiés à
  `humanizer-writer` en un brief → deux lignes notées ; publication simulée du premier laissée passer, d'un troisième
  fichier refusée.

## 5. Filet sur l'existant

`tests/test_humanizer_hook.sh` couvre la règle actuelle (passage avant ou après le dernier message, marque, agent,
marqueurs, points de publication) : pas de caractérisation à ajouter. Les tests qui publient un fichier après un
passage sans fichier changent de sens avec R2 : chacun est nommé dans le plan et reçoit un fichier passé.

## 6. Origine

- #201, point 27 de `docs/reste-a-faire.md` : *défaut ancien*, relevé en review de la PR #200 (`humanizer-writer`,
  point écarté R2), présent depuis la spec `2026-11-20-rappel-humanizer-design.md`.
- Hors périmètre : un fichier réécrit à la main après son passage (même chemin) passe encore ; une empreinte du
  contenu casserait `review.md`, qui ajoute un bloc `suggestion` après le passage. Noté en `shortcut:`.

## 7. Dette du code touché

- `recent_passage` (20 lignes) : jq du transcript et lecture de la marque mêlés. La lecture de la marque sort dans
  une fonction réutilisée par R2. Proposé : corrigé dans cette PR.
- Bloc principal du hook (l. 104-128) : la nouvelle lecture des fichiers publiés va dans une fonction, pas en ligne.
