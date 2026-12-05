# AI tooling

The Claude Code agents, skills and settings in this repo: what each is for and
how it's meant to be used. The aim throughout is to keep the main session's
context small and its judgement on what matters (design, review), and to hand
mechanical or noisy work to cheaper or narrower agents.

Each entry ends with **Notes**: improvements and issues seen in use.

## How they fit together

A feature goes: `/rd-spec` (you and the main session plan it) → `godot-implementer`
builds each step → the main session reviews the diff, runs `test-runner`,
commits → you playtest → `docs-keeper` updates the docs → merge → `/rd-release`
if it's player-facing. `/rd-handoff` moves the work to a fresh session when the
context gets long.

## Subagents (`.claude/agents/`)

Subagents load only when a session starts, and can't start other subagents.
`CLAUDE.md` holds a "standing request" line for each, so sessions use them
without asking.

### test-runner (Haiku, read-only)
- **Why:** Godot's test output is long; running it in the main session fills
  its context with logs.
- **Use:** after code changes. Runs `tests/run_tests.sh --quiet` and replies
  with the totals, plus a short diagnosis (check, values, likely cause as
  `file:line`) for each failure. Never edits.
- **Notes:** about 15k tokens and 40 s per full run.

### docs-keeper (Haiku, edits `docs/` and the README status only)
- **Why:** keeping `mechanics.md`, the roadmap and the decision log current by
  hand gets skipped.
- **Use:** at the end of a feature or bugfix branch, before asking to merge,
  with any design decisions made along the way. It cites a source for every
  number; the main session reviews its diff and commits it. Also has an
  audit mode (check `mechanics.md` against the code).
- **Notes:** an audit cost about 80k tokens. It writes the "Why" of a
  decision itself when none was given: check it.

### godot-implementer (Opus, edits code, doesn't commit)
- **Why:** building a step in the main session costs it 45–60k tokens of
  context; reviewing a step someone else built costs 5–15k.
- **Use:** one step of an approved spec, by spec path and step number. It
  touches only the step's files, never shared scenes (`levels/`,
  `cart.tscn`) or `project.godot`, runs the tests, breaks each new test once
  to see it fail, and reports in 12 lines. Can work in a git worktree.
- **Notes:** trialled against Sonnet on the mushroom birds (see the Log in
  `docs/project/specs/mushroom_birds.md` on `feature/mushroom-birds`, and branch `trial/birds-sonnet`).
  About the same tokens (~235k vs ~226k for four steps), but Opus needed no
  review fixes where Sonnet needed four and a send-back, and Opus flagged
  spec and tuning problems on its own. Sonnet's tests didn't catch its own
  bugs.

## Skills (`.claude/skills/`)

### /rd-spec
- **Why:** the planning and design questions are where the main model and
  your input matter; a written spec lets a narrow agent build from it.
- **Use:** for a feature of about three or more steps, before any code. Reads
  just enough, asks up to ~5 design questions, writes
  `docs/project/specs/<feature>.md` (goal, rules with `@export` defaults,
  where it fits, steps with files, "done when" and tests, and a Log of tokens
  and review fixes). Steps are marked implementer or main session.
- **Notes:** where the spec was precise, both models wrote near-identical
  code; problems came from what it left open (editor details, feel).

### /rd-handoff (only you can start it)
- **Why:** a long session's context is expensive and gets compacted; a short
  handoff starts a fresh one cleanly.
- **Use:** writes `.claude/handoffs/<branch>.md` (gitignored): state from git,
  decisions, next steps, open questions, suggested skills. Saves lasting
  lessons to `CLAUDE.md` or memory first, with your OK.
- **Notes:** based on a generic skill from GitHub, plus checks from a first
  version. Trialled once; both versions oriented a fresh agent equally well.

### /rd-build and /rd-release
- **Why:** run the GitHub Build workflow for chosen platforms, and publish a
  versioned release with approved notes, without repeating the steps by hand.
- **Use:** `/rd-build web`, `/rd-build all feature/x`; `/rd-release` after a merge to
  `main` when you say yes to releasing.

## Settings and instructions

- **`CLAUDE.md`:** project layout, conventions, Godot gotchas, test and
  release rules, and the standing requests above. Loaded every session.
- **`tests/CLAUDE.md`:** test-writing rules; loads only when working in
  `tests/`.
- **`.claude/settings.json`:** allows read-only tools without a prompt (godot-ai
  screenshots, logs, editor state, node properties; `gh run watch`;
  `tasklist`). Anything that can run code or write stays prompted. Committed,
  and the repo is public.
- **`tests/run_tests.sh --quiet`:** prints only failures and totals.
- **Memory** (outside the repo): your standing preferences, such as step-by-step
  review and asking before a release.
