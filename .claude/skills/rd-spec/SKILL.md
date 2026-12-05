---
name: rd-spec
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

## 2. Ask the design questions

Ask only what changes what gets built, at most about five, each with your
suggested answer. Don't ask for numbers that playtesting will settle: pick a
default and mark it as a starting value.

## 3. Write `docs/project/specs/<feature>.md`

```markdown
# Spec: <feature>
Status: draft | approved | built. Branch: `feature/<name>`.

## Goal
What the player sees and does, in a few sentences. Design refs by path.

## Rules
Behaviour in plain words. Each tunable as `@export name = default` (unit).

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
- One commit each, about 200 lines of change at most.
- Mark a step **main session** if it edits a shared scene (`levels/`,
  `cart.tscn`), `project.godot` or the input map, or needs tricky physics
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
