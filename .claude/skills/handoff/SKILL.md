---
name: handoff
description: Write a short handoff so a fresh session can pick up this session's work (or one task from it) without the long history. Use when the context is getting full, before starting a new session on the same work, or to brief a new session on one task. Writes a gitignored file under .claude/handoffs/ and gives the user a one-line prompt to start the next session with.
argument-hint: "[the task the next session should take on; default: carry on with this session's work]"
---

# Hand off to a fresh session

A new session already loads `CLAUDE.md` (layout, conventions, Godot
gotchas, tests, releases), `tests/CLAUDE.md` when it works in `tests/`, and
the memory index. **The handoff holds only what those don't:** the state of
this session's work, what was decided with the user, and what comes next.
Never copy rules or gotchas into it.

**What to hand off:** if the user named a task after the command (e.g.
`/handoff add the mushroom birds`), write a brief for just that task.
Otherwise, hand off everything this session was working on.

## 1. Save what should outlive the handoff

Before writing, check what this session learned that every future session
needs, not just the next one:

- a new Godot or tooling gotcha → propose a line for `CLAUDE.md`
  (or `tests/CLAUDE.md` for test-writing rules);
- a new standing preference of the user's → a memory file;
- a design decision → `docs/project/decisions.md`.

List these for the user and add them only on a yes, as their own commits
(memory files aren't committed). Then the handoff can just point at them.

## 2. Gather the facts from git, not from memory

```sh
git branch --show-current
git status --short
git log --oneline main..HEAD          # commits on this branch
git log --oneline -1 main
git rev-parse --abbrev-ref @{u} && git log --oneline @{u}..HEAD   # pushed?
git describe --tags --abbrev=0 main   # last release
```

- Say whether the branch is pushed and merged.
- Name uncommitted changes that belong to this work. Leave out the known
  noise: `docs/notes.md`, the old `tests/**/*.gd.uid` files, and anything
  else the user said to leave alone; just say "the usual leftovers".
- State test results only if the tests ran this session, after the last
  change. Otherwise write "tests not run since <commit>".

## 3. Write the file

Write `.claude/handoffs/<branch>.md` (slashes in the branch name become
`-`, e.g. `feature-pressures.md`; for a single-task brief, name it after the
task). The folder is gitignored, and the repo is public: no email
addresses, tokens or other private details. Overwrite an older handoff for
the same branch.

Keep it under about 60 lines, in plain words, with this shape:

```markdown
# Handoff: <what the work is>

Written <date> from branch `<branch>` at `<short sha>`.

## Where it stands
- Branch, pushed or not, merged or not; last release.
- What's built so far: one line per commit or piece, with the files and
  key names (classes, signals, exported values) the next session will touch.
- Uncommitted work, and tests (passing, or not run since when).

## Decided with the user
- Each design or approach decision made this session that isn't in
  `docs/project/decisions.md`, with its reason.
- Anything the user asked for that's not done yet, in their words.

## Next
1. The next step, concrete enough to start without asking: files, what
   done looks like, what to check.
2. Then... (stop at whatever needs the user's review or approval).

## Open questions
- Waiting on the user (feedback on a build, a choice between options).
- Things tried that didn't work, so they aren't tried again.
```

Leave out a section that would be empty. For a single-task brief, "Where it
stands" only needs what that task depends on.

## 4. Tell the user

Give the file's path and a prompt to start the next session with, in its own
code block:

```text
Read .claude/handoffs/<file>.md and continue from "Next".
```

Then list anything you weren't sure of (a fact you couldn't check, a step
whose order is a guess). Don't start the new session unless the user asks.
