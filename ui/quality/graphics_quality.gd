class_name GraphicsQuality
extends RefCounted
## The graphics presets (High, Medium, Low) and what each one changes. Edit
## PRESETS to tune them. Only the 3D picture changes: text and menus are always
## drawn at full size.

## Best first. For each preset:
## - msaa: edge smoothing (a Viewport.MSAA value);
## - scale: the size the 3D picture is drawn at, as a share of the screen's;
## - shadow_map: the sun's shadow map, in pixels across;
## - shadows: whether the sun casts shadows at all.
## None goes above what the project settings ask for.
const PRESETS := {
	&"high": {"name": "High", "msaa": Viewport.MSAA_4X, "scale": 1.0, "shadow_map": 4096, "shadows": true},
	&"medium": {"name": "Medium", "msaa": Viewport.MSAA_2X, "scale": 0.85, "shadow_map": 2048, "shadows": true},
	&"low": {"name": "Low", "msaa": Viewport.MSAA_DISABLED, "scale": 0.7, "shadow_map": 2048, "shadows": false},
}
const SECTION := "graphics"
const KEY := "preset"


## Switches [param viewport] (the game's window) and every Sun to preset
## [param id].
static func apply(id: StringName, viewport: Viewport) -> void:
	var preset: Dictionary = PRESETS[id]
	viewport.msaa_3d = mini(preset.msaa,
			ProjectSettings.get_setting_with_override("rendering/anti_aliasing/quality/msaa_3d")) as Viewport.MSAA
	viewport.scaling_3d_scale = preset.scale
	RenderingServer.directional_shadow_atlas_set_size(mini(preset.shadow_map,
			ProjectSettings.get_setting_with_override("rendering/lights_and_shadows/directional_shadow/size")),
			ProjectSettings.get_setting_with_override("rendering/lights_and_shadows/directional_shadow/16_bits"))
	Sun.set_shadows_wanted(preset.shadows, viewport.get_tree())


## The preset saved at [param path], or [param fallback] when there's none or
## it isn't one of PRESETS.
static func load_choice(path: String, fallback: StringName) -> StringName:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return fallback
	var id := StringName(str(config.get_value(SECTION, KEY, "")))
	return id if PRESETS.has(id) else fallback


static func save_choice(path: String, id: StringName) -> void:
	var config := ConfigFile.new()
	config.set_value(SECTION, KEY, String(id))
	var err := config.save(path)
	if err != OK:
		push_warning("GraphicsQuality: couldn't save the choice to %s (%s)" % [path, error_string(err)])
