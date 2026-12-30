---
name: spec
description: Plan a gameplay feature with the user as a short spec (goal, rules and numbers, where it fits, steps with tests) in docs/project/specs/, then build it step by step with godot-implementer subagents. Use for a feature of about 3 or more steps, before writing any code.
argument-hint: "<feature, e.g. mushroom birds>"
---

The spec is where the design thinking happens, with the user; building is
handed to the cheaper `godot-implementer` subagent one step at a time. Write
it so an agent with no other context can build any step from it.

## 1. Read just enough

The feature's entry in `docs/design/` (often `cast.md`), its roadmap item,
`docs/project/decisions.md`, `docs/built/mechanics.md`, and the code it will
hook into (base classes, signals, groups, scoring). Stop when you can name
the files each step touches.

## 2. Ask the design questions, in rounds

Ask with the AskUserQuestion tool (up to 4 questions per call), not as prose.
Put your suggested answer first in each question, marked "(Recommended)".
Before you suggest anything, check it against the code (input map, layers,
existing exports), so you don't suggest something that's already taken.

**Mock what they need to see or try.** When a question is about how something
looks, where things stand or how a timing feels, make a page with `/mock`
before asking it, rather than describing the options in words.

1. **First round:** the questions that most change what gets built, at most
   about five. Don't ask for numbers that playtesting will settle: pick a
   default and mark it as a starting value.
2. **Confidence check:** after each round, give a confidence score out of 10
   for how clear the feature's direction is, and list in one line each what
   still feels uncertain, and which of it is worth a mock. Then ask with AskUserQuestion: write the spec now,
   or another round of questions. Recommend "more questions" while real
   design choices are still open, and "write the spec" once only details are
   left that the spec can set as defaults.
3. **Further rounds:** ask about what you listed as uncertain, plus anything
   the user's answers opened up, such as a new idea of theirs. Then do the
   confidence check again.
4. **Keep going** until the user chooses to write the spec. Never skip the
   check and start writing on your own.

## 3. Write `docs/project/specs/<feature>.md`

```markdown
# Spec: <feature>
Status: draft | approved | built. Branch: `feature/<name>`.

## Goal
What the player sees and does, in a few sentences. Design refs by path.

## Rules
Behaviour in plain words. Each tunable as `@export name = default` (unit).

## Look
Only if players see something new: each new thing's shape, colours and what
makes it recognisable from the camera, per `docs/design/visual-style.md`.
Mark placeholders, and the step that replaces them (or the roadmap item).
If it was mocked: the still of the chosen look (`specs/<feature>/`), and the
numbers the user picked as the defaults.

## Where it fits
Folders and files (per CLAUDE.md layout), scene trees, class_names,
signals, groups, and the existing code it calls or extends.

## Steps
### 1. <name> (implementer | main session) [after: -]
- Files: every file created or edited.
- Done when: observable result.
- Tests: `tests/<feature>/<x>_test.gd`, each check and how it could fail.

## Out of scope / open questions

## Log
| Step | Built by | Tokens / tool calls | Review fixes |
```

Rules for steps:
- A step that adds something visible is done when a picture from the game's
  camera matches `docs/design/visual-style.md`, on Forward+ and Compatibility.
  The main session takes and judges that picture when reviewing the step.
- One commit each, about 200 lines of change at most.
- Mark a step **main session** if it edits a shared scene (`levels/`,
  `entities/post_office/post_office.tscn`), `project.godot` or the input map, or needs tricky physics
  (ragdolls, joints, chain reactions). Everything else is **implementer**.
- `[after: n]` lists the steps it depends on; steps with no overlap in
  files or dependencies may run in parallel.
- If a test adds nodes to the level that a later step adds for real (e.g.
  a group node in the chunk), say how the test should cope once they exist.

## 4. Get approval

Show the user the spec and wait for a yes. Commit it as the branch's first
commit, with Status: approved.

## 5. Build

For each step in order:
1. Implementer steps: run the `godot-implementer` subagent with the spec
   path and step number. Main-session steps: do them yourself.
2. Review the actual diff, not the report: does it match the spec, follow
   CLAUDE.md, and would each test fail if the behaviour broke? Reload any
   `.tscn` it wrote that's open in the editor. Run the `test-runner`.
3. Fix small things yourself; send bigger problems back to the same
   implementer (SendMessage) once, then take over.
4. Fill in the step's Log row (tokens and tool calls from the agent's
   usage, what you had to fix), commit, and pause for review.

When all steps are done, set Status: built and run the docs-keeper.
