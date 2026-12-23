---
name: pr-risk
description: Use when deciding how dangerous a pull request is and whether it needs human review — before merging, before opening one, or to triage how much attention a colleague's or agent's PR deserves. Not for code-quality review.
argument-hint: "[PR number|URL|branch]"
context: fork
agent: general-purpose
---

# PR risk

<!-- Version amont : softwarevidal/harnais@92b0ab4 (plugins/harnais/skills/pr-risk), version amont de référence
dans `amont/harnais/pr-risk/SKILL.md`. Mise à jour amont, dans claude-config et sur demande (jamais pendant une
évaluation) : `bash bin/pr-risk-reprise`, puis résoudre les conflits en gardant les ajouts locaux.
Ajouts locaux : compte gh du profil (§ 1) ; vérification de chaque danger (§ 5) ; dossier neuf (`mktemp -d`) pour
le commentaire (§ 7) ; marqueur `pr-risk-humains` lu par `/pr approvals` (§ 7) ; commentaire en français, publié et
signé (profil vidal) par `publish.sh` (§ 7, pas les scripts `gh-pr-*.mjs`, le glossaire ni la demande de
relecteurs). -->

This skill runs in a forked subagent, so the diffs it reads stay out of the
caller's conversation. You see nothing of that conversation: the target is
the argument, or the current branch. Your last message is all the caller
gets: make it the terminal verdict of step 7, complete, then the comment
URL (no-PR mode: the comment body to paste).

Judge what can go wrong once a PR is merged, how bad it is, and how many
humans must review it. This is **not** a code review: never comment on style,
naming, structure or code quality. Never judge CI status.

Write every report in English close to ASD-STE100: short sentences, one idea
per sentence, active voice, common words.

## 1. Find the target

- gh account: the session token that the `profile` plugin exports; run `gh`
  and `git fetch` with no prefix. Before the first of them, and after any `cd`
  to another repository, run `bash ~/.claude/profile.sh require-token`: if it
  fails, report its output and stop. A `cd` changes the token only at the next
  Bash call. No profile account: use the active account.
- Argument is a number, a PR URL or a branch:
  `gh pr view <arg> --json number,title,body,baseRefName,baseRefOid,headRefOid,url,state`.
- No argument: same command without `<arg>`, on the current branch.
- Take `<owner>/<repo>` from the `url` field (`https://github.com/<owner>/<repo>/pull/<N>`).
  Write it literally in every later `gh` command: `-R <owner>/<repo>`,
  `repos/<owner>/<repo>/...`. Shell variables do not survive between tool
  calls, and an empty `-R` makes `gh` act on the current directory's repo. Never
  rely on the current directory to find the repository: a PR URL can point
  to another repository.
- Check whether the current directory is a clone of that repository:
  `gh repo view --json nameWithOwner --jq .nameWithOwner` must print
  `<owner>/<repo>`. Steps 4 and 5 need the answer. In no-PR mode there is no
  `url`: the current directory is the repository.
- Files, with their size, from GitHub (paginated, no 100-file limit):

  ```bash
  gh api "repos/<owner>/<repo>/pulls/<N>/files" --paginate \
    --jq '.[] | "\(.status)\t+\(.additions)/-\(.deletions)\t\(.filename)"'
  ```
- The argument is a number or a URL and `gh pr view` fails: stop and print
  its error. Never fall back to the current directory: it may hold another
  change, and the caller would get a verdict on the wrong one.
- No argument, or a branch, and no PR exists (`gh pr view` fails):
  **no-PR mode**. Base is
  `gh repo view --json defaultBranchRef --jq .defaultBranchRef.name`. Head is
  the branch argument, or `HEAD` when there is none. Files come from
  `git fetch -q origin <base> && git diff --numstat origin/<base>...<head>`.
- `gh` is not authenticated, or no GitHub repository can be resolved: stop
  and say so. Give no partial verdict.
- A merged or closed PR is still judged. Judge the change, not its state.

## 2. Read the context, cheaply

- The PR title and body, from step 1.
- The repo's `CLAUDE.md`: read only a section named "Sensitive zones" if it
  exists. Each entry is a path glob and a reason. No file or no section:
  continue. PR mode: read it at the base, never at the PR head (a PR could
  remove the zone it touches) nor from the current directory:
  `gh api "repos/<owner>/<repo>/contents/CLAUDE.md?ref=<baseRefOid>" --jq .content | base64 -d`.
  No-PR mode: `git show origin/<base>:CLAUDE.md`.

## 3. Sort the files

Put each changed file in one group. Do not read diffs yet.

- **Skip** (count only): tests, docs, ADRs, specs and plans, generated files,
  lockfiles with a matching manifest change, snapshots, assets.
- **Read**: everything else — production code, config, SQL, CI and build
  files, dependency manifests, translations and labels shown to users, files
  that match a sensitive zone, deleted production files.

A Read group that is empty: do not read any diff. Go to step 5.

## 4. Read the selected diffs

PR mode — the local checkout can be stale and the base branch can be gone,
so read from GitHub:

```bash
gh api "repos/<owner>/<repo>/pulls/<N>/files" --paginate --jq '.[]
  | select(.filename | IN("<path 1>", "<path 2>"))
  | "### \(.filename)\n\(.patch // "(no patch: binary or too large)")"'
```

A file with no patch is too large for the API: list it under "Not read".
No-PR mode: `git diff origin/<base>...<head> -- <files>`.
Never check out the PR. To read a whole file at the PR head, use
`gh api "repos/<owner>/<repo>/contents/<path>?ref=<headRefOid>" --jq .content | base64 -d`.

Budget: about 1500 changed lines, counted as the sum of `additions` and
`deletions` of the Read group before you read. Over budget, read in this order: SQL and
migrations, sensitive zones, security, clinical code, CI/build/dependencies,
other production code. List every Read-group file you did not read. Unread
production code is itself a risk: it can raise the tier, never lower it.

**Blast radius** — only when a danger already points to Medium or High: find
who uses the changed public symbols (methods, endpoints, config keys,
columns, dependencies). Use codebase-memory `trace_path` if the repo is
indexed, else `git grep -l '<symbol>'`. Stop at two levels. For a dependency bump
that is already Medium (new dependency, major bump), find the code that uses
the library and what happens when it throws. Never run a blast radius search
to look for a reason to raise a Low. Never read upstream changelogs or
release notes of a patch or minor bump.
`git grep` searches the local checkout. If the current directory is not a clone of
the PR's repository (step 1), do not search: add "callers not searched: the PR
is in another repository" to the "Not read" line. If it is a clone but not at
the PR head, add "callers searched at <sha>, not at the PR head".

## 5. Judge each danger

| # | Danger | Question |
|---|---|---|
| 1 | Irreversible | Does a `git revert` undo everything? (migration, data deletion, external write, published message, files deleted on users' machines) |
| 2 | Blast radius | How many things depend on what changes? (shared library, config default, widely called code, all API clients) |
| 3 | Silent failure | If it is wrong, will anyone notice? (defaults, swallowed errors, cache, timeouts, rounding, dates, `finally` cleanup) |
| 4 | Contract break | Does an external consumer break? (public API, DTO, OpenAPI, event format, renamed column, alert ids or labels) |
| 5 | Security | Does a trust boundary move? (auth, input validation, secrets, permissions, deserialization) |
| 6 | Build chain | Does what builds or ships the code change? (CI, Jenkinsfile, Gradle, dependencies) |
| 7 | Test gap | Is the changed behavior verified? (production change with no matching test, tests deleted or disabled, only stubs where real data matters) |
| 8 | Intent mismatch | Does the diff do more than, or other than, the title and body say? |
| 9 | Clinical correctness | Can a clinical output (dose, interaction, contraindication, alert, indicator, rule) change with no error raised? |

Rules:
- Judge from the diff, not from the title. A title that says "refactor" or
  "chore" proves nothing.
- Check each danger in the code before reporting it: the base version
  (`git show origin/<base>:<file>`, is the contract really changed?), the SQL
  schema or migrations (a column's type), the callers (is a fallback such as
  a COALESCE already there?). A docblock, a name or the PR body proves
  nothing. No proof, no danger, in the report as in the PR description.
- Danger 8: compare each claim in the body with the diff. A claim that the
  diff contradicts ("X is unchanged" while X changes) is a mismatch. A commit
  that only aligns the branch with its base (the same change is already on
  the default branch) is not a mismatch. Empty body: write "No description:
  intent not checked." and raise nothing from danger 8.
- Danger 9 applies when the repo handles clinical content. Provisional or
  hand-made clinical data counts, even behind a flag, if the artifact that
  carries it ships to production or the data reaches any client.
- Report only dangers that are present. Each gets: file, one sentence on what
  can go wrong, one thing a reviewer must check.

## 6. Set the tier

The tier sets the number of humans. Never give one without the other, and
never change one alone.

| Tier | Humans | When |
|---|---|---|
| Low | 0 | No danger, or only a minor test gap. Docs, tests, additive change behind a flag, covered internal refactor, patch or minor bump of an existing dependency with no other change |
| Medium | 1 | At least one of dangers 2–7 present and contained |
| High | 2 | Danger 1; or a major danger with no test coverage; or a significant change in a sensitive zone |

Floors — apply after the table, they only raise:
- **At least Medium**: any migration (schema or data), any SQL that writes
  data; security code;
  a sensitive zone; intent mismatch; CI/build/dependency change **that moves
  trust** — secret exposed or permission widened in CI, a check/test/quality
  step removed, disabled or bypassed (`skip`, `|| true`,
  `continue-on-error`), a publish or deploy step changed, a **new**
  dependency, a **major** version bump.
- Other CI/build/dependency changes (task reorganized) get no floor. Judge
  them like any change; they are often Low.
- **Clinical**: Medium when a clinical output can change; High when no test
  pins the expected values on real data and the output reaches all clients.

Last question: *"Ignore the tier. Must a human see this specific change?"*
If yes, raise the tier and its human count together, and say why. Never
lower it. A Low verdict means 0 humans: if you want "a quick look", the
answer to this question is yes, so the tier is Medium. Skip this question
for a patch or minor bump of an existing dependency with no other change: it
stays Low, so two runs on the same bump give the same tier.

**Rollback**: say whether a `git revert` is enough. If not, say what else is
needed (data restore, two-step migration, consumer coordination, flag off).

## 7. Report

Keep both outputs short. Do not explain the method. Do not list commands.

Terminal, always:

```
PR #<N> · <TIER> · <0|1|2> human review(s)
Reason: <one sentence>
Dangers:
  1. [<Danger>] <file>: <what can go wrong>.
Intent: <matches the description | mismatch: <what> | No description: intent not checked.>
Rollback: <revert is enough | what else is needed>.
Not read: <files or "nothing">.
```

No-PR mode: print the terminal verdict, then the comment body below without
its three marker lines, titled "Risque", for the user to paste into the PR description.
Post nothing.

PR mode: make a new directory for the comment body, because two runs can share
the scratchpad. Run `mktemp -d "<session scratchpad>/pr-risk-XXXXXX"`, or
`mktemp -d /tmp/pr-risk-XXXXXX` when there is no scratchpad. Write the comment
body to `comment.md` in the directory it prints, then post it. Write that path
as a literal absolute path, never a variable such as `$TMPDIR`: the Write tool
does not expand it. Put the path in double quotes in the command.
Its second line is the full `headRefOid` read in step 1, the head you
assessed: a verdict holds only while that commit is the PR's head. Its third
line records the human review count, which `/pr approvals` reads as its target.

The comment is in French. Tiers: Low → Faible, Medium → Moyen, High → Élevé.
Dangers: 1 Irréversible, 2 Rayon d'impact, 3 Échec silencieux, 4 Rupture de
contrat, 5 Sécurité, 6 Chaîne de build, 7 Trou de tests, 8 Écart d'intention,
9 Justesse clinique.

````
<!-- pr-risk -->
<!-- pr-risk-head: <sha complet de la tête> -->
<!-- pr-risk-humains: <0|1|2> -->
## Risque de la PR : <NIVEAU> · <0|1|2> relecture(s) humaine(s)
**Raison :** <une phrase>

### Dangers

**1. <Danger>** · `<fichier>`
<ce qui peut mal tourner et pourquoi c'est important, 1–2 phrases>
→ **À vérifier :** <une chose que le relecteur doit vérifier>

**2. <Danger>** · `<fichier>`
...

**Intention :** <conforme à la description | écart : <quoi> | Pas de description : intention non vérifiée.>

### Rayon d'impact
```mermaid
graph LR
  A["symbole modifié"] --> B["appelant"] --> C["point d'entrée"]
```

### Retour arrière
<un revert suffit | ce qu'il faut en plus>

<sub>Évaluation du risque, pas une revue de code. Non lu : <fichiers ou « rien »>.</sub>
````

- Low with no danger: replace the "Dangers" section with "Aucun danger trouvé."
- No table for dangers: long cells make GitHub columns too narrow to read.
  Keep the line breaks: GitHub shows each one in a comment.
- "Rayon d'impact" only for Medium and High, and only with callers you found.
  Keep it under 10 nodes. Quote every node label.

Post without asking. Edit the existing comment, never add a second one: auto mode
refuses to delete a duplicate. Publish with this script, alone in its Bash call: it checks the session token, finds
your existing comment and edits it, or posts a new one. It also adds the GitHub signature in the vidal
profile: never write it in the file. Never write the `gh` calls yourself: the humanizer hook refuses them.

```bash
bash ~/.claude/skills/pr-risk/publish.sh <N> <owner>/<repo> "<literal absolute path of the file>"
```
Print the comment URL. If the script fails, print its error instead: nothing was published.
