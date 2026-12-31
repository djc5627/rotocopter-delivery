# Rotocopter Delivery

3D roguelike delivery game in Godot 4.7 (Forward+, Jolt Physics). Docs live in `docs/` (start with `docs/README.md`): `design/` is what the game is meant to be, `project/` holds the roadmap, decisions, playtest notes and ideas, and `built/mechanics.md` says how the game works today. The current milestone is Version 1 in `docs/project/roadmap.md`.

## Folder structure

Organize **by feature**, not by file type. A scene's scripts, models, materials and animations live in the same folder as the scene.

```
res://
├── addons/            # plugins only
├── autoloads/         # global singletons (run state, seed, event bus); keep short
├── common/            # anything shared by 2+ unrelated features
│   ├── components/    # reusable child-node scenes/scripts (hitbox, bobbing)
│   ├── utils/         # class_name scripts with only static funcs (projectile math)
│   ├── base/          # base classes other scripts extend (Hazard)
│   ├── materials/
│   └── shaders/
├── entities/          # elf/, hazards/<name>/, characters/, post_office/
├── world/             # neighbourhood/, environment/
├── systems/           # non-visual gameplay logic (spawners, scoring, the run)
├── camera/            # camera rig
├── ui/                # hud/, results/, ...
├── data/              # .tres data resources (perks, recipes, tuning)
├── levels/            # playable top-level scenes
├── tests/             # headless *_test.gd per feature (player/, characters/, ...); not exported
└── docs/              # .gdignore'd docs: design/, project/, built/
```

- Create folders only when a feature needs them. Inside an entity folder, stay flat until it gets crowded, then add `models/`, `animations/`, `materials/` subfolders.
- **Start local, promote when shared:** a file lives with the one feature that uses it. When a second, unrelated feature needs it, move it into `common/` (components / utils / base by role).
- Give reusable scripts a `class_name` so code references them by name, not path.

## Conventions

- `snake_case` for all files and folders (`package_counter.tscn`, `elf_throw.gd`).
- Move or rename files through Godot (editor FileSystem dock or the godot-ai tools), not the OS, so references update. If a script is moved outside the editor, move its `.uid` file with it.
- Commit `.import` and `.uid` files; never commit `.godot/`.
- The godot-ai MCP tools only work while the Godot editor is open with the Godot AI plugin enabled. Update the addon with the dock's Update button; never extract over `addons/godot_ai/`.
- Put a `.gdignore` in folders Godot shouldn't import (docs, raw `.blend`/`.psd` source).
- Tunable feel values are `@export` vars so they can be adjusted in the inspector.
- Remove a folder's `.gitkeep` once it holds real files.
- Keep the docs current as features land: tick `docs/project/roadmap.md`, update `docs/built/mechanics.md` when a mechanic or default changes, and log design decisions in `docs/project/decisions.md`.
- When a feature or bugfix branch's work is done, before asking to merge, run the `docs-keeper` subagent (`.claude/agents/docs-keeper.md`) on the branch. Pass it any design decisions made along the way. Review its `git diff`, fix anything wrong, and commit it as the branch's docs step. This is a standing request to use it; skip it for branches that only touch `tests/`, `.claude/` or `.github/`.
- For a feature of about 3 or more steps, plan it with `/spec` before writing code, then build each step the spec marks "implementer" with the `godot-implementer` subagent and review its diff before committing. This is a standing request to use it.
- When a choice depends on how something looks or how a timing feels, make a page of mocks with `/mock` before building it, with or without a spec: pictures from the game's camera, sliders for the numbers, and a button that copies the choices back. This is a standing request to use it.
- When context gets long, suggest the user run `/handoff` (only they can start it). It writes the work's state, decisions and next steps to the gitignored `.claude/handoffs/` for a fresh session.
- Several sessions often work in this folder at once. Run `git status` and `git log` before editing, switching branch, or offering to do a piece of work: another session may have changed, merged or released it already.

## Visual style

Anything players see follows `docs/design/visual-style.md`: a handmade toy diorama. Read it, and look at its pictures, before making or changing a model, character, effect or UI.

- Build models from `ToyPart`s with a `ToyModel` root, at the level of detail of the post office props. No plain boxes, detailed textures, shine or dark outlines on objects.
- Before calling it done, look at a picture of it from the game's own camera, on Forward+ and on Compatibility (the web build).
- A placeholder is fine while testing an idea: say so in the report and list it in the roadmap.

## Godot gotchas

- **Hand-written `.tscn` node exports:** a line like `counter = NodePath("../Counter")` only resolves if that node's header also lists it in `node_paths=PackedStringArray("counter")`. Without it the export silently loads as null, with no error. Check the export isn't null after editing.
- **The open editor overwrites hand-edited scenes.** It keeps its own copy of every open scene and saves that copy over the file when the game runs. After editing a `.tscn` by hand while the editor is open, call godot-ai `scene_open(path, force_reload=true)` until it returns `reloaded_from_disk: true` (usually two calls), for every edited scene. If the game breaks at startup for no clear reason, check `git diff` on scenes for a silent overwrite first.
- **The editor re-saves `.tres` files too,** and drops exported values that equal the script's default. The game plays the same, but the diff looks like the numbers were deleted: check the defaults before treating it as a tuning change.
- **Overrides on an instanced scene's children** (a hand-written `[node name="LampBin" parent="PostOffice"]` with changed properties) are dropped the next time the editor saves, unless the file also has `[editable path="PostOffice"]` (Editable Children). Inherited scenes don't need it.
- **New `class_name` scripts:** run godot-ai `filesystem_manage` scan (or a headless `--import`) before using the class. `node_create` can't make custom class types: create the base type, then `script_attach`.
- **Input map:** use godot-ai `input_map_manage` `ensure_binding` (`bind_event` fails). It writes joypad events with `"device": 0`; change them to `-1` (any device) by hand. Deadzones are edited in `project.godot` by hand. Always check `git diff project.godot` afterwards.
- **Godot binary on this machine:** `E:/Godot/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe` (the `.exe` in the middle is a folder). Use the `_console` binary for headless runs.
- **Editing files with scripts:** a Python or sed edit passed through a bash heredoc can drop backslashes. Write the script to a file with the Write tool and run that instead.
- **Nodes placed by a `@tool` script** (e.g. anything a layout builder places in the editor) must be `@tool` too, or the editor errors calling them. Guard them like `Character`: in the editor, no groups, motion or animation.
- **Picturing a changed layout** (mocks) without editing its file: load the layout, move its nodes, pack it into a new `PackedScene`, call `take_over_path()` with the layout's path and keep a reference to it, all before loading the board. Nodes moved after the board has loaded leave the ground drawn for the old layout.
- **Random numbers in `_ready`:** tests use a fixed seed, so a new node that calls `randf()` shifts every later random roll in the level. If an unrelated test starts failing after adding one, check whether it only passed on a lucky roll before treating it as a real failure.

## Tests

- Run `tests/run_tests.sh` (set `GODOT` to the console binary; on Windows use Git Bash). Tests run in parallel (about 20 s for the suite), so each must stand alone: see `tests/CLAUDE.md`. CI runs it on every push and blocks the `main` build and web deploy on failure.
- Run the tests through the `test-runner` subagent (`.claude/agents/test-runner.md`) rather than in the main conversation: it returns the totals and a short diagnosis per failure, keeping Godot's logs out of context. This is a standing request to use it. To dig into a failure yourself, run `tests/run_tests.sh <filter>` directly; `--quiet` prints only failures and the totals.
- New behaviour gets a test: a `*_test.gd` in `tests/<feature>/` extending `GameTest` (`tests/test_base.gd`). Tests run at a fixed 60 fps with a fixed seed: wait with `wait_seconds()` / `wait_frames()`, never wall-clock time.
- When a test fails after a deliberate tuning or design change, update the test to the new intent (read tuned values from the node rather than hard-coding them); if it looks like a real bug, report it instead of loosening the check.

## Releases

- Versions are `v0.MINOR.PATCH` (semantic versioning). The major version stays 0 until the user says otherwise.
- Merging a `feature/*` branch into `main` bumps the minor version (`0.1.0` → `0.2.0`). Merging a `bugfix/*` branch bumps the patch (`0.1.0` → `0.1.1`), unless a feature has merged since the last release: then it's a minor bump.
- **After every merge into `main`, before pushing, ask the user whether to release.** Suggest the version, and suggest no release if nothing gameplay-related changed (only `.github/`, `.claude/`, `docs/`, `tests/`, README, CLAUDE.md). Never tag or publish without a yes.
- Release notes are short and player-facing (what's new or different when you play). Draft them and get the user's approval before tagging.
- A release is an annotated `v*` tag on `main` whose message is the notes, pushed with `main` in one go (`git push --atomic origin main v0.2.0`). The main build then stamps the version into the game and publishes the GitHub Release with its zips, so nothing is built twice. `/release` (`.claude/skills/release/`) does all of this.
- Never reuse a published version. If a release build fails before publishing, the tag can be deleted and made again.
