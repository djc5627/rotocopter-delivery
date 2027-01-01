class_name Sfx
extends RefCounted
## Plays the game's feedback sounds: call Sfx.play(&"whack") from anywhere.
## They aren't positional, since everyone shares one screen. Not an autoload:
## test scripts compile before autoloads exist. Edit SOUNDS to tune them.

const FOLDER := "res://common/audio/sounds/"
## The most sounds playing at once. One more cuts off the oldest.
const POOL_SIZE := 12

## Every sound, by its file name in FOLDER (unless it lists its files). For each:
## - db: its volume, in dB (the files are all equally loud);
## - gap: the shortest time between two plays, in s. A play inside it is skipped;
## - vary: how far each play's pitch is shifted at random, as a share;
## - pitch (optional): how high it plays, 1 as recorded (lower is slower too);
## - files (optional): its files, if it has several. Each play picks one at random.
const SOUNDS := {
	&"count_tick": {"db": 0.0, "gap": 0.05, "vary": 0.0},
	&"go": {"db": 0.0, "gap": 0.05, "vary": 0.0},
	&"bell_rung": {"db": 0.0, "gap": 0.05, "vary": 0.0, "files": [&"go"]},
	&"new_customers": {"db": 0.0, "gap": 0.5, "vary": 0.0},
	&"customer_nag": {"db": -4.0, "gap": 1.0, "vary": 0.08,
			"files": [&"customer_nag", &"customer_nag_whistle"]},
	&"item_moved": {"db": -8.0, "gap": 0.04, "vary": 0.06},
	&"box_packed": {"db": 0.0, "gap": 0.05, "vary": 0.0},
	&"delivery_paid": {"db": 0.0, "gap": 0.05, "vary": 0.0},
	&"fish_cast": {"db": -8.0, "gap": 0.05, "vary": 0.0},
	&"fish_bite": {"db": -6.0, "gap": 0.05, "vary": 0.0},
	&"thief_warning": {"db": 0.0, "gap": 0.05, "vary": 0.0},
	&"thief_grab": {"db": 0.0, "gap": 0.05, "vary": 0.0},
	&"beetle_alert": {"db": 0.0, "gap": 0.3, "vary": 0.06},
	&"beetle_windup": {"db": 0.0, "gap": 0.15, "vary": 0.06},
	&"beetle_dies": {"db": 0.0, "gap": 0.05, "vary": 0.06},
	&"whack": {"db": 0.0, "gap": 0.05, "vary": 0.06},
	# A placeholder, until one is picked.
	&"whack_strong": {"db": 2.0, "gap": 0.05, "vary": 0.04, "pitch": 0.7, "files": [&"whack"]},
	&"saw_log": {"db": -12.0, "gap": 0.05, "vary": 0.06, "files": [&"whack"]},
	&"whack_early": {"db": 0.0, "gap": 0.05, "vary": 0.06},
	&"whack_miss": {"db": -8.0, "gap": 0.05, "vary": 0.06},
	&"elf_hurt": {"db": 0.0, "gap": 0.05, "vary": 0.06},
	&"knocked_out": {"db": 0.0, "gap": 0.05, "vary": 0.0},
	# The crates by the copter, and what they win.
	&"crate_box_in": {"db": 0.0, "gap": 0.05, "vary": 0.0},
	&"crate_burst": {"db": 0.0, "gap": 0.05, "vary": 0.0},
	&"copter_part_slam": {"db": 0.0, "gap": 0.05, "vary": 0.0},
	&"elf_wound_up": {"db": 0.0, "gap": 0.05, "vary": 0.0},
	# The copter's two horns. Stand-ins, until they're picked.
	&"horn_freeze": {"db": 0.0, "gap": 0.05, "vary": 0.0, "files": [&"flight_honk"]},
	&"horn_ready": {"db": 0.0, "gap": 0.05, "vary": 0.0, "files": [&"flight_honk"]},
	# The copter's flight.
	&"flight_start": {"db": 0.0, "gap": 0.05, "vary": 0.0},
	&"kettle_cut": {"db": 0.0, "gap": 0.05, "vary": 0.04},
	&"tree_skip": {"db": -2.0, "gap": 0.05, "vary": 0.06},
	&"lid_clatter": {"db": -2.0, "gap": 0.05, "vary": 0.08},
	&"umbrella_flip": {"db": 0.0, "gap": 0.05, "vary": 0.0},
	&"loop_the_loop": {"db": 0.0, "gap": 0.05, "vary": 0.0},
	# These two at every press of Use: the gap keeps mashing from piling them up.
	&"flight_honk": {"db": 0.0, "gap": 0.25, "vary": 0.02},
	&"flight_clonk": {"db": 0.0, "gap": 0.25, "vary": 0.04},
	&"birds_scatter": {"db": 0.0, "gap": 0.05, "vary": 0.0},
	&"birds_land": {"db": -3.0, "gap": 0.05, "vary": 0.12},
	# The three bounces of the bouncy landing, in order.
	&"copter_bounce": {"db": 0.0, "gap": 0.05, "vary": 0.0},
	&"copter_bounce_2": {"db": -3.0, "gap": 0.05, "vary": 0.0, "files": [&"copter_bounce_small"]},
	&"copter_bounce_3": {"db": -6.0, "gap": 0.05, "vary": 0.0, "pitch": 1.35, "files": [&"copter_bounce_small"]},
	&"copter_crash": {"db": 2.0, "gap": 0.05, "vary": 0.0},
	&"soft_landing": {"db": 0.0, "gap": 0.05, "vary": 0.0},
	&"copter_falls_apart": {"db": 0.0, "gap": 0.05, "vary": 0.0},
	&"place_reached": {"db": 0.0, "gap": 0.05, "vary": 0.0},
	&"day_won": {"db": 0.0, "gap": 0.05, "vary": 0.0},
	&"day_lost": {"db": 0.0, "gap": 0.05, "vary": 0.0},
}

static var _pool: Pool
## Plays preview()s: outside the pool, as it keeps going while the game is paused.
static var _preview: AudioStreamPlayer
## The physics frame each sound last played on, by id.
static var _last := {}
static var _counts := {}
## Its own, so sounds never shift the level's random rolls.
static var _rng := RandomNumberGenerator.new()


## Plays sound [param id], unless it played less than its gap ago.
static func play(id: StringName) -> void:
	if not SOUNDS.has(id):
		push_error("Sfx: no sound called \"%s\"" % id)
		return
	var sound: Dictionary = SOUNDS[id]
	var now := Engine.get_physics_frames()
	if _last.has(id) and now - _last[id] < roundi(sound.gap * Engine.physics_ticks_per_second):
		return
	_last[id] = now
	_counts[id] = play_count(id) + 1
	# Deferred, as the caller may be inside _ready, when the root can't take children.
	_players().start.call_deferred(pick_file(id), sound.db, sound.get("pitch", 1.0) + _rng.randf_range(-sound.vary, sound.vary))


## A file of sound [param id], at random if it has several.
static func pick_file(id: StringName) -> StringName:
	var files := files_of(id)
	return files[_rng.randi() % files.size()]


## Every file of sound [param id], by name.
static func files_of(id: StringName) -> Array:
	return SOUNDS[id].get("files", [id])


## Plays sound [param id] even while the game is paused, for the volume setting.
## It has no gap (a new preview cuts off the last) and isn't in play_count().
static func preview(id: StringName) -> void:
	if not SOUNDS.has(id):
		push_error("Sfx: no sound called \"%s\"" % id)
		return
	if not is_instance_valid(_preview):
		_preview = AudioStreamPlayer.new()
		_preview.name = "SfxPreview"
		_preview.process_mode = Node.PROCESS_MODE_ALWAYS
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_preview)
	_preview.stream = load(FOLDER + pick_file(id) + ".wav")
	_preview.volume_db = SOUNDS[id].db
	_preview.play.call_deferred()


## How many times [param id] has played since reset(), without skipped plays.
static func play_count(id: StringName) -> int:
	return _counts.get(id, 0)


## Forgets every count and gap (for tests).
static func reset() -> void:
	_last.clear()
	_counts.clear()


## The pool, under the root so a sound carries on when the board reloads.
static func _players() -> Pool:
	if not is_instance_valid(_pool):
		_pool = Pool.new()
		_pool.name = "SfxPlayers"
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_pool)
	return _pool


## The players, and the loaded sounds.
class Pool extends Node:
	## By file.
	var _streams := {}
	## Oldest play first.
	var _order: Array[AudioStreamPlayer] = []

	func _init() -> void:
		for id: StringName in SOUNDS:
			for file: StringName in Sfx.files_of(id):
				_streams[file] = load(FOLDER + file + ".wav")
		for i in POOL_SIZE:
			var player := AudioStreamPlayer.new()
			add_child(player)
			_order.append(player)

	func start(file: StringName, db: float, pitch: float) -> void:
		var player := _order[0]
		for candidate in _order:
			if not candidate.playing:
				player = candidate
				break
		_order.erase(player)
		_order.append(player)
		player.stream = _streams[file]
		player.volume_db = db
		player.pitch_scale = pitch
		player.play()
