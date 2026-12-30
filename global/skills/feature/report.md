# Feature : bilan

## `report` : bilan de la feature

`/feature report` (« fais un bilan de la feature ») décrit la branche `feat/…` courante, à n'importe quelle étape,
sans rien modifier ni commiter. Il tient même après un `/clear`.

**Sources, lues avant d'écrire :** `git log` et `git diff --stat origin/<base>...HEAD` (`<base>` : celle de la PR, la
branche principale du dépôt sans PR ; commits, fichiers, +/−), état poussé/en cours ; la spec et le plan de la branche ;
`final-review.md` et `recette.md` du dossier de suivi (`~/.claude/skills/pr/SKILL.md`, « Dossier de suivi ») ; le reste
à faire ; la PR (`gh` avec le compte du profil du projet ; projet sans profil : compte actif). Le fonctionnel et les
refactorings se confirment dans le diff, pas seulement dans la spec : ce qui n'a pas été relu se dit à la fin.

**Forme** (titres omis s'ils sont vides) :
1. **En une phrase** : ce que la feature apporte et pourquoi, puis l'état de la branche (commits, fichiers, +/−,
   poussée ou non, PR avec lien, dernier SHA). En PR multiples : stories livrées (avec leur PR) et restantes.
2. **Fonctionnel** : tableau orienté utilisateur, *Écran ou objectif | Avant | Après* (ou *Objectif | Livré*),
   libellés réels entre guillemets.
3. **Couche par couche** : tableau *Couche | Apport* (domaine, lecture serveur ou API, base et migration, écrans,
   tests avec leur nombre).
4. **Refactorings** : extractions, déplacements, types introduits, méthodes découpées (avant → après en lignes) ;
   la dette du §7 de la spec, corrigée ou reportée.
5. **Bugs corrigés en route** : chacun avec sa cause en une ligne.
6. **Robustesse** : données existantes (§3 de la spec), compatibilité avec un ancien serveur ou client, mode
   dégradé.
7. **Vérification** : dernier passage des tests et de l'analyse statique, recette faite (tableau scénario | ✅/❌),
   points de review à trancher restants. Rien n'est relancé : dire de quand date le résultat.
8. **Ce qui reste** : liste numérotée (points du reste à faire avec leur numéro, hors périmètre, recette, review,
   squash, merge).

Finir par une ligne sur ce qui n'a pas été vérifié, puis proposer en une ligne de le publier en page.
