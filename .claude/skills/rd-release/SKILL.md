---
name: rd-release
description: Publish a GitHub Release of main (versioned v0.MINOR.PATCH) with player-facing notes, built by the same CI run as the main push. Use after merging a branch into main when the user wants a release, or to release a commit already on main. Always asks before tagging.
argument-hint: "[version, e.g. 0.2.0]"
---

# Release main

The rules are in the "Releases" section of `CLAUDE.md`; read it first.
In short:

- Versions are `v0.MINOR.PATCH`. The major version stays 0 until the user
  says otherwise.
- A merged `feature/*` branch bumps the minor version (`0.1.0` → `0.2.0`).
  A merged `bugfix/*` branch bumps the patch (`0.1.0` → `0.1.1`), unless a
  feature has merged since the last release; then it's a minor bump.
- After every merge into main, ask whether to release. Never tag or publish
  without a yes.

## 1. Work out what's being released

- `git fetch --tags origin`. The last release is the highest `v*` tag
  (`git tag --list 'v*' --sort=-v:refname | head -1`). If there's none, this
  is the first release: `v0.1.0`.
- List what changed since then: `git log --oneline <last tag>..main`, or the
  whole history for the first release, and which branches merged (their
  commits). Check what they touched (`git diff --stat <last tag>..main`).
- **No gameplay changes?** If everything since the last release is in
  `.github/`, `.claude/`, `docs/`, `tests/`, `README.md` or `CLAUDE.md`,
  say so and suggest not releasing. The user decides.
- Suggest the next version by the rules above. If the user gave a version
  (`/rd-release 0.3.0`), use that, but say so if it breaks the rules
  (for example a patch bump over a feature).

## 2. Draft the notes and ask

Write short, player-facing release notes in Markdown: what's new or
different when you play, not how it was built. Start from the commit
messages and the roadmap. For example:

```markdown
## New
- You now have a limited supply of packages (shown at the top of the
  screen). Ride over a miss to pick it back up, or grab a bundle of 3 on
  the road.
- Mischief: knock bystanders over for points.

## Changed
- Bystanders wear their own hats, so customers (red mushroom caps) stand out.
```

Leave out tests, CI and docs unless they change something for players. Show the user:

- the version, the commit (`git rev-parse --short main`), and what's in it;
- the draft notes.

Then ask: release with these notes, edit them, or no release. Wait for the
answer.

## 3. Tag and push (only after a yes)

Write the approved notes to a temporary file in the scratchpad, then make an
**annotated** tag on main's tip. The tag message is the notes:

```sh
git tag -a v0.2.0 -F <notes file> main
```

- **main not pushed yet** (the usual case, right after a merge): push both
  at once so one build does everything:
  `git push --atomic origin main v0.2.0`
- **main already pushed** (releasing later): push the tag, then build it by
  hand. Pushing a tag alone doesn't start a build. Pages only deploys from
  branches, so turn it off:
  `git push origin v0.2.0`, then
  `gh workflow run build.yml --ref v0.2.0 -f web_to_pages=false`

## 4. Wait and report

Find the run (`gh run list --workflow build.yml --limit 3`): the main push,
or the manual run on the tag. Watch it in the background
(`gh run watch <id> --exit-status`) instead of polling.

- **Success:** give the release link (`gh release view v0.2.0 --json url`)
  and list the attached zips. The game's corner stamp reads
  `v0.2.0 · <sha>`.
- **Failure:** say which job and step failed (`gh run view <id> --log-failed`,
  summarized). If no release was published, offer to delete the tag
  (`git push --delete origin v0.2.0` and `git tag -d v0.2.0`), fix the
  problem and tag again with the same version. Never reuse a version that
  was published. Don't delete or retry anything without asking.
