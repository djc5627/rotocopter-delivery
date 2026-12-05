---
name: rd-build
description: Run the GitHub Build workflow on a branch (the current one unless another is named) for the platforms the user names (web/WebGL, Windows, Linux, Mac, all, or a mix), deploying the web build to GitHub Pages, then report when it's done. Checks for uncommitted or unpushed work first and asks before pushing.
argument-hint: "[web] [windows] [linux] [mac] | all  [branch]"
---

# Build a branch on GitHub

The user wants builds of a branch made by the GitHub Build workflow
(`.github/workflows/build.yml`), and to be told when they're done.

**Which branch:** the current working branch (`git branch --show-current`),
unless the user names another one, e.g. `/rd-build web feature/fog` or
`/rd-build all main`. Any word that isn't a platform is the branch. Check that
it exists on GitHub (`git ls-remote --heads origin <branch>`); if it
doesn't, say so and ask. Never switch the local checkout to build another
branch: the workflow runs on GitHub's copy.

## 0. Which platforms

The user names the platforms after the command, e.g. `/rd-build web`,
`/rd-build windows mac`, `/rd-build all`. Accept these (any case, any mix):

| They say | Means |
|---|---|
| web, webgl, html5, browser, pages | Web, deployed to GitHub Pages |
| windows, win | Windows |
| linux | Linux |
| mac, macos, osx | macOS |
| all, everything | all four |

If they named none, ask which they want before doing anything else: web,
Windows, Linux, Mac, all, or a combination. If a word doesn't match any of
these, ask rather than guess.

Map the answer to the workflow inputs:

- `web_to_pages=true` if web was picked, else `false`. The web build is
  always made and attached to the run (it's quick). Choosing web is what
  deploys it.
- `windows`, `linux`, `macos`: `true` for each one picked, else `false`.

## 1. Check for pending work (ask, don't push on your own)

For the current branch, run `git status --short` and
`git log --oneline @{u}..HEAD` (if the branch has no upstream, every commit
on it is unpushed). For another branch, uncommitted changes in this checkout
don't matter. Run `git fetch origin <branch>`, then, if it also exists
locally, run `git log --oneline origin/<branch>..<branch>` for local commits
that aren't pushed.

The workflow builds what's on GitHub, not the local checkout. So if there are
**uncommitted changes** or **unpushed commits**, stop and tell the user:

- which files are uncommitted, and which commits aren't pushed (one line each);
- that the build will use the last pushed commit unless they push first.

Then ask: push first (committing anything uncommitted they want included), or
build what's already on GitHub? Wait for the answer. Never commit or push
without it. Never include `docs/notes.md` (the user's own notes) in a commit,
even when told to push.

If nothing is pending, carry on without asking.

## 2. Run the workflow

Only `main`, `feature/*` and `bugfix/*` branches can deploy to Pages. If web
was picked on any other branch, say so and ask whether to build without
deploying (`web_to_pages=false`; the web zip is still attached to the run).

```sh
gh workflow run build.yml --ref <branch> \
  -f web_to_pages=<bool> -f windows=<bool> -f linux=<bool> -f macos=<bool>
```

Then find the run that just started. Wait a few seconds for it to show up.

```sh
gh run list --workflow build.yml --branch <branch> --event workflow_dispatch --limit 1 --json databaseId,url,headSha,status
```

Tell the user the run started, with its link, the commit it builds and the
platforms.

## 3. Wait for it

Watch the run in the background, so the wait doesn't block anything:

```sh
gh run watch <id> --exit-status
```

Don't poll in a loop. The tests run first; if they fail, nothing is built.

## 4. Report

**On success:**

- **Web:** say that it's live at https://djc5627.github.io/rotocopter-delivery/.
  The corner stamp in the game should read `<branch> · <short sha>`. Remind
  the user that Pages shows the most recent deploy, so main's version is
  replaced until main deploys again. An installed phone app picks up the new
  build when reopened.
- **Desktop:** the zips are attached to the run for 14 days. List the
  artifact names (`gh run view <id> --json artifacts` or the run page) and
  give the run's link to download them. Offer to download them to `build/`
  with `gh run download <id>`, and only do it if they say yes. Mention
  that the macOS build isn't notarized, so the user may have to right-click
  and choose Open the first time.

**On failure:** name the job and step that failed, summarizing
`gh run view <id> --log-failed`, and give the run's link. Don't retry or fix
anything without asking.
