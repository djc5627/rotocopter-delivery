// PostToolUse hook: reminds Claude of the Godot gotchas in CLAUDE.md right
// when they apply, instead of hoping it remembers them.
//  - A hand-edited .tscn: the open editor will save its own copy over it, and
//    exported NodePaths need node_paths=PackedStringArray(...).
//  - project.godot after an edit or a godot-ai input map change: joypad
//    events must use "device":-1, not 0.
// Prints nothing (and exits 0) when no reminder applies.
const fs = require("fs");
const path = require("path");

let raw = "";
process.stdin.on("data", (chunk) => (raw += chunk));
process.stdin.on("end", () => {
	let payload;
	try {
		payload = JSON.parse(raw);
	} catch {
		return;
	}
	const tool = payload.tool_name || "";
	const input = payload.tool_input || {};
	const filePath = String(input.file_path || "").replace(/\\/g, "/");
	const root = payload.cwd || process.env.CLAUDE_PROJECT_DIR || ".";
	const notes = [];

	if (filePath.endsWith(".tscn")) {
		const name = path.basename(filePath);
		notes.push(
			`You hand-edited ${name}. If the Godot editor is open, call godot-ai ` +
				`scene_open(path, force_reload=true) on it until it returns ` +
				`reloaded_from_disk: true, or the editor will save its old copy over ` +
				`your edit. Any exported NodePath you set must also be listed in that ` +
				`node's node_paths=PackedStringArray(...).`
		);
	}

	const touchesProject =
		filePath.endsWith("/project.godot") || filePath === "project.godot" ||
		tool === "mcp__godot-ai__input_map_manage";
	if (touchesProject) {
		try {
			const text = fs.readFileSync(path.join(root, "project.godot"), "utf8");
			const count = (text.match(/"device":0\b/g) || []).length;
			if (count > 0) {
				notes.push(
					`project.godot has ${count} input event(s) with "device":0. ` +
						`Change them to "device":-1 (any controller) by hand, then ` +
						`check git diff project.godot.`
				);
			}
		} catch {
			// No project.godot here: nothing to check.
		}
	}

	if (notes.length === 0) return;
	process.stdout.write(
		JSON.stringify({
			hookSpecificOutput: {
				hookEventName: "PostToolUse",
				additionalContext: notes.join("\n"),
			},
		})
	);
});
