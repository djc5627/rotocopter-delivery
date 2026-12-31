class_name Music
extends RefCounted
## The background music. Every track in the music folder is a choice: add a file
## there and it's in the pause menu. One track loops under the whole game,
## through pauses and board reloads. Static, not an autoload, like Sfx.
##
## An interlude is a tune that takes the chosen track's place for a while, as the copter's
## flight and the map after it do (play_interlude()). It's never a choice, and leaves the choice as it was.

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
## - credit: who made it, shown in the pause menu while it plays, or always for the
##   flight's interlude. A CC BY licence asks for this, so don't leave it out.
const TRACKS := {
	&"forest": {"db": -1.0, "credit": "Music by syncopika (CC BY 3.0)"},
	&"forest_whisper": {"db": 0.0, "credit": "Music by Cleyton Kauffman (CC0)"},
	&"woods": {"db": -16.0, "credit": "Music by Axton Crolley, freevideogamemusic@gmail.com (CC BY 3.0)"},
	# The flight's. Louder than -30: it's what the flight is seen to, over the engine.
	&"jumping_jamboree": {"db": -2.0, "credit": "Music by tcarisland (CC BY 4.0)"},
	# The map's.
	&"recorder_jam": {"db": -10.5, "credit": "Music by Of Far Different Nature (CC0)"},
}
const SECTION := "music"
const KEY := "track"
const LEVEL_KEY := "level"

## Where the tracks are. Tests point it at their own.
static var folder := "res://common/audio/music/"
## Where the flight's interlude is, and the map's: the first file in each. Tests point them
## at their own.
static var interlude_folder := "res://common/audio/music/flight/"
static var map_folder := "res://common/audio/music/map/"

static var _player: AudioStreamPlayer
static var _current := OFF
## The interlude standing in for the chosen track, or &"". It still does so once it has faded
## out, so nothing plays then.
static var _interlude := &""
static var _fade: Tween
static var _level := DEFAULT_LEVEL


## Every choice: OFF, then the tracks' file names (without extension) in
## alphabetical order. Only OFF when the folder has none.
static func choices() -> Array[StringName]:
	var ids: Array[StringName] = [OFF]
	for file in _files(folder):
		ids.append(StringName(file.get_basename()))
	return ids


## [param id] as players read it: "sunny_walk" is "Sunny Walk".
static func title(id: StringName) -> String:
	return String(id).capitalize()


## Who made track [param id], or "" when it isn't in TRACKS.
static func credit(id: StringName) -> String:
	return TRACKS[id].credit if TRACKS.has(id) else ""


## The track playing, or OFF. During an interlude, the one that comes back after it.
static func current() -> StringName:
	return _current


## Plays track [param id] from its start, or stops for OFF. Carries on if it's
## already playing. Ends an interlude.
static func play(id: StringName) -> void:
	if id == _current and _interlude.is_empty() and (id == OFF or is_instance_valid(_player)):
		return
	var stream := _load_track(folder, id)
	_current = id if stream else OFF
	_interlude = &""
	_start(stream, id)


## Plays the interlude in the folder [param from] instead of the chosen track or another
## interlude, from its start, till end_interlude() or play(). Does nothing without a file for
## it, or with the music off.
static func play_interlude(from := interlude_folder) -> void:
	var files := _files(from)
	if _current == OFF or files.is_empty():
		return
	_interlude = StringName(files[0].get_basename())
	_start(_load_track(from, _interlude), _interlude)


## Fades the interlude out over [param seconds], and leaves it quiet till the chosen track is
## brought back. Does nothing if there's no interlude, or it's fading already.
static func fade_interlude(seconds: float) -> void:
	if _interlude.is_empty() or _fade or not is_instance_valid(_player):
		return
	# The player's own, so it goes on through a change of scene.
	_fade = _player.create_tween()
	_fade.tween_property(_player, ^"volume_linear", 0.0, seconds)
	_fade.tween_callback(_player.stop)


## Ends the interlude and plays the chosen track again, from its start. Does nothing if there's
## no interlude.
static func end_interlude() -> void:
	if not _interlude.is_empty():
		play(_current)


## Who made the flight's interlude, or "" for none.
static func interlude_credit() -> String:
	var files := _files(interlude_folder)
	return "" if files.is_empty() else credit(StringName(files[0].get_basename()))


## The interlude standing in for the chosen track, faded out or not, or &"".
static func interlude() -> StringName:
	return _interlude


## Has the player play [param stream], which is track [param id], or nothing for null.
static func _start(stream: AudioStream, id: StringName) -> void:
	if _fade:
		_fade.kill()
		_fade = null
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


## Sets the volume to level [param id], for the track or interlude playing and any after it.
static func set_level(id: StringName) -> void:
	_level = id
	if is_instance_valid(_player):
		_player.volume_db = volume_db(_current if _interlude.is_empty() else _interlude)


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


static func _files(from: String) -> Array[String]:
	var files: Array[String] = []
	for file in ResourceLoader.list_directory(from):
		if EXTENSIONS.has(file.get_extension().to_lower()):
			files.append(file)
	files.sort()
	return files


## Track [param id] of the folder [param from], set to loop. Null for OFF or a track that isn't there.
static func _load_track(from: String, id: StringName) -> AudioStream:
	for file in _files(from):
		if StringName(file.get_basename()) != id:
			continue
		# A copy, so the file's own resource keeps its settings.
		var stream := (load(from + file) as AudioStream).duplicate() as AudioStream
		if stream is AudioStreamWAV:
			var wav := stream as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
		else:
			stream.set(&"loop", true)
		return stream
	return null
