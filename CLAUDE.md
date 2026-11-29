# Rotocopter Delivery

3D roguelike delivery game in Godot 4.7 (Forward+, Jolt Physics). Design docs live in `docs/planning/` (start with `README.md` there); the current milestone is Version 1 in `docs/planning/roadmap.md`.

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
├── entities/          # player/, hazards/<name>/, homes/
├── world/             # chunks/, props/, environment/
├── systems/           # non-visual gameplay logic (route builder, scoring)
├── camera/            # camera rig
├── ui/                # hud/, results/, ...
├── data/              # .tres data resources (perks, recipes, tuning)
├── levels/            # playable top-level scenes
└── docs/              # .gdignore'd planning docs
```

- Create folders only when a feature needs them. Inside an entity folder, stay flat until it gets crowded, then add `models/`, `animations/`, `materials/` subfolders.
- **Start local, promote when shared:** a file lives with the one feature that uses it. When a second, unrelated feature needs it, move it into `common/` (components / utils / base by role).
- Give reusable scripts a `class_name` so code references them by name, not path.

## Conventions

- `snake_case` for all files and folders (`mushroom_bird.tscn`, `cart_controller.gd`).
- Move or rename files through Godot (editor FileSystem dock or the godot-ai tools), not the OS, so references update. If a script is moved outside the editor, move its `.uid` file with it.
- Commit `.import` and `.uid` files; never commit `.godot/`.
- The godot-ai MCP tools only work while the Godot editor is open with the Godot AI plugin enabled. Update the addon with the dock's Update button; never extract over `addons/godot_ai/`.
- Put a `.gdignore` in folders Godot shouldn't import (docs, raw `.blend`/`.psd` source).
- Tunable feel values are `@export` vars so they can be adjusted in the inspector.
- Remove a folder's `.gitkeep` once it holds real files.
