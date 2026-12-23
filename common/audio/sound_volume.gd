class_name SoundVolume
extends RefCounted
## The sound levels (Off, Low, Medium, High) and how loud each one is. Edit
## LEVELS to tune them. A level applies to the Master bus, so to every sound.

## Quietest first. For each level, share: its share of full volume (0 mutes).
const LEVELS := {
	&"off": {"name": "Off", "share": 0.0},
	&"low": {"name": "Low", "share": 0.3},
	&"medium": {"name": "Medium", "share": 0.6},
	&"high": {"name": "High", "share": 1.0},
}
const DEFAULT := &"high"
const BUS := &"Master"
const SECTION := "sound"
const KEY := "level"


## Sets the game's volume to level [param id].
static func apply(id: StringName) -> void:
	var share: float = LEVELS[id].share
	var bus := AudioServer.get_bus_index(BUS)
	AudioServer.set_bus_mute(bus, share <= 0.0)
	if share > 0.0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(share))


## The level saved at [param path], or [param fallback] when there's none or
## it isn't one of LEVELS.
static func load_choice(path: String, fallback := DEFAULT) -> StringName:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return fallback
	var id := StringName(str(config.get_value(SECTION, KEY, "")))
	return id if LEVELS.has(id) else fallback


static func save_choice(path: String, id: StringName) -> void:
	var config := ConfigFile.new()
	config.set_value(SECTION, KEY, String(id))
	var err := config.save(path)
	if err != OK:
		push_warning("SoundVolume: couldn't save the choice to %s (%s)" % [path, error_string(err)])
