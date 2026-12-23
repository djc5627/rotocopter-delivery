class_name Music
extends RefCounted
## The background music. Every track in the music folder is a choice: add a file
## there and it's in the pause menu. One track loops under the whole game,
## through pauses and board reloads. Static, not an autoload, like Sfx.

## The choice for no music.
const OFF := &"off"
const EXTENSIONS: Array[String] = ["ogg", "mp3", "wav"]
## The volume of a track that isn't in TRACKS, in dB. Right for most finished
## music, which is about -16 LUFS: it ends up at -30, well under the feedback sounds.
const DEFAULT_DB := -14.0
## The music's volume settings, quietest first. For each, share: its share of
## BASE_SHARE. There's no off here, as OFF is a track choice.
const LEVELS := {
	&"low": {"name": "Low", "share": 0.3},
	&"medium": {"name": "Medium", "share": 0.6},
	&"high": {"name": "High", "share": 1.0},
}
const DEFAULT_LEVEL := &"high"
## How loud every track plays at the top level, as a share of its own volume.
const BASE_SHARE := 0.8
## What's known about each track, by its file name. For each:
## - db: its volume, in dB: -30 less its loudness in LUFS;
## - credit: who made it, shown in the pause menu while it plays. A CC BY licence
##   asks for this, so don't leave it out.
const TRACKS := {
	&"forest": {"db": -1.0, "credit": "Music by syncopika (CC BY 3.0)"},
	&"forest_whisper": {"db": 0.0, "credit": "Music by Cleyton Kauffman (CC0)"},
	&"woods": {"db": -16.0, "credit": "Music by Axton Crolley, freevideogamemusic@gmail.com (CC BY 3.0)"},
}
const SECTION := "music"
const KEY := "track"
const LEVEL_KEY := "level"

## Where the tracks are. Tests point it at their own.
static var folder := "res://common/audio/music/"

static var _player: AudioStreamPlayer
static var _current := OFF
static var _level := DEFAULT_LEVEL


## Every choice: OFF, then the tracks' file names (without extension) in
## alphabetical order. Only OFF when the folder has none.
static func choices() -> Array[StringName]:
	var ids: Array[StringName] = [OFF]
	for file in _files():
		ids.append(StringName(file.get_basename()))
	return ids


## [param id] as players read it: "sunny_walk" is "Sunny Walk".
static func title(id: StringName) -> String:
	return String(id).capitalize()


## Who made track [param id], or "" when it isn't in TRACKS.
static func credit(id: StringName) -> String:
	return TRACKS[id].credit if TRACKS.has(id) else ""


## The track playing, or OFF.
static func current() -> StringName:
	return _current


## Plays track [param id] from its start, or stops for OFF. Carries on if it's
## already playing.
static func play(id: StringName) -> void:
	if id == _current and (id == OFF or is_instance_valid(_player)):
		return
	var stream := _load_track(id)
	_current = id if stream else OFF
	if not is_instance_valid(_player):
		if stream == null:
			return
		_player = AudioStreamPlayer.new()
		_player.name = "MusicPlayer"
		# Heard while paused too, as it's chosen in the pause menu.
		_player.process_mode = Node.PROCESS_MODE_ALWAYS
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_player)
	_player.stop()
	_player.stream = stream
	_player.volume_db = volume_db(id)
	if stream:
		# Deferred, as the player may not be in the tree yet.
		_player.play.call_deferred()


## The volume setting in use, one of LEVELS.
static func level() -> StringName:
	return _level


## Sets the volume to level [param id], for the track playing and any after it.
static func set_level(id: StringName) -> void:
	_level = id
	if is_instance_valid(_player):
		_player.volume_db = volume_db(_current)


## How loud track [param id] plays at the level in use, in dB.
static func volume_db(id: StringName) -> float:
	var db: float = TRACKS[id].db if TRACKS.has(id) else DEFAULT_DB
	return db + linear_to_db(BASE_SHARE * LEVELS[_level].share)


## The choice saved at [param path], or the first track when there's none or
## it's gone (OFF without any tracks).
static func load_choice(path: String) -> StringName:
	var ids := choices()
	var first := ids[mini(1, ids.size() - 1)]
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return first
	var id := StringName(str(config.get_value(SECTION, KEY, "")))
	return id if ids.has(id) else first


static func save_choice(path: String, id: StringName) -> void:
	_save(path, KEY, id)


## The volume level saved at [param path], or DEFAULT_LEVEL when there's none or
## it isn't one of LEVELS.
static func load_level(path: String) -> StringName:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return DEFAULT_LEVEL
	var id := StringName(str(config.get_value(SECTION, LEVEL_KEY, "")))
	return id if LEVELS.has(id) else DEFAULT_LEVEL


static func save_level(path: String, id: StringName) -> void:
	_save(path, LEVEL_KEY, id)


## Saves one value at [param path] and keeps the other.
static func _save(path: String, key: String, id: StringName) -> void:
	var config := ConfigFile.new()
	config.load(path)
	config.set_value(SECTION, key, String(id))
	var err := config.save(path)
	if err != OK:
		push_warning("Music: couldn't save the choice to %s (%s)" % [path, error_string(err)])


static func _files() -> Array[String]:
	var files: Array[String] = []
	for file in ResourceLoader.list_directory(folder):
		if EXTENSIONS.has(file.get_extension().to_lower()):
			files.append(file)
	files.sort()
	return files


## Track [param id], set to loop. Null for OFF or a track that isn't there.
static func _load_track(id: StringName) -> AudioStream:
	for file in _files():
		if StringName(file.get_basename()) != id:
			continue
		# A copy, so the file's own resource keeps its settings.
		var stream := (load(folder + file) as AudioStream).duplicate() as AudioStream
		if stream is AudioStreamWAV:
			var wav := stream as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
		else:
			stream.set(&"loop", true)
		return stream
	return null
