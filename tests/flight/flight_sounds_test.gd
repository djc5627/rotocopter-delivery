extends GameTest
## What's heard of the flight (FlightSounds), against what's seen: each moment, fine and scrap,
## and each landing has its own sounds, as the words and the copter show it. The engine's loop
## is silent while the kettle has cut out, and stops as the copter lands. Nothing sounds behind
## the clouds or for a time that's only looked at. A skip ends the loop and the tune, from the
## takeoff too. Mashing the horn is limited. The marsh is heard once, when it's first reached.
## The tune takes the place of the forest's until the landing, and the next board brings the
## forest's back; without a file for it nothing changes. A loop stands in for the tune. The map
## has its own, after a landing, a skip or a skipped takeoff.

const FLIGHT := "res://levels/flight/flight.tscn"
const LOOPS := "res://common/audio/loops/"
const NO_FOLDER := "res://common/audio/flight_sounds_test_none/"
const MUSIC_SAVE := "user://flight_sounds_test_music.cfg"
const SOUND_SAVE := "user://flight_sounds_test_sound.cfg"
const MAP_TUNE := &"recorder_jam"
const FRAME := 1.0 / FPS
## How far off what's seen a sound may be (s).
const CLOSE := 2.5 * FRAME
const PARTS: Array[StringName] = [&"wheels", &"engine", &"propeller", &"horn"]
const HORN: Array[StringName] = [&"flight_clonk", &"flight_honk"]

var flight: Flight
var copter: FlyingCopter
var words: FlightWords
var sounds: FlightSounds
var map: WorldMap
var real_tune := Music.interlude_folder
## When each sound was heard, and when each thing was first seen (s in the flight).
var heard: Dictionary[StringName, Array] = {}
var seen: Dictionary[String, float] = {}
## The copter's height, and whether the loop played and how high, by frame.
var heights: Array[float] = []
var looped: Array[bool] = []
var pitches: Array[float] = []


func run() -> void:
	_clean_up()
	Music.play(&"forest")
	await wait_frames(2)
	_add_flight()
	_check_fine()
	_check_scrap()
	_check_bouncy()
	_check_looking()
	_check_marsh()
	await _check_mashing()
	await _check_skip()
	await _check_on_map()
	flight.free()
	await _check_takeoff()
	await _check_takeoff_skip()
	await _check_no_tune()
	Music.play(Music.OFF)
	Music.set_level(Music.DEFAULT_LEVEL)
	Music.interlude_folder = real_tune
	SoundVolume.apply(SoundVolume.DEFAULT)
	RunState.reset()
	_clean_up()


func _add_flight(on_map := false) -> void:
	flight = (load(FLIGHT) as PackedScene).instantiate() as Flight
	flight.changes_scene = false
	flight.starts_on_map = on_map
	root.add_child(flight)
	flight.set_process(false)
	copter = flight.get_node("Copter") as FlyingCopter
	words = flight.get_node("Words") as FlightWords
	sounds = flight.get_node("Sounds") as FlightSounds
	map = flight.get_node("Ending/Map") as WorldMap


## Starts over with the parts of [param set_of] (a bit for each fine one), behind the clouds.
func _start(set_of: int, from := 0) -> void:
	flight.start(_parts(set_of), [1, 2] as Array[int], from)


func _parts(set_of: int) -> Dictionary[StringName, int]:
	var parts: Dictionary[StringName, int] = {}
	for i in PARTS.size():
		parts[PARTS[i]] = RunState.PART_FINE if set_of & (1 << i) else RunState.PART_SCRAP
	return parts


## Plays all of the flight with the parts of [param set_of] to the map, and notes it down.
func _fly(set_of: int) -> void:
	heard.clear()
	seen.clear()
	heights.clear()
	looped.clear()
	pitches.clear()
	Sfx.reset()
	_start(set_of)
	for i in Flight.WAIT_FRAMES:
		flight._process(FRAME)
	check("%s: nothing is heard behind the clouds" % _name(set_of), Sfx._counts.is_empty()
			and not sounds.loop().playing, str(Sfx._counts))
	_check_gaps()
	var birds: Array[Node] = (flight.get_node("Moments") as FlightMoments).find_children("*", "FlightBird", false, false)
	while not flight.is_on_map():
		flight._process(FRAME)
		var t := flight.time
		for id: StringName in Sfx._counts:
			for i in Sfx.play_count(id):
				heard.get_or_add(id, []).append(t)
		# Its gap goes by real frames, and these all come in one.
		Sfx.reset()
		heights.append(copter.position.y)
		looped.append(sounds.loop().playing)
		pitches.append(sounds.loop().pitch_scale)
		_see(words.word(), t)
		if copter._flipped:
			_see("flipped", t)
		elif seen.has("flipped"):
			_see("flipped back", t)
		if flight.part_at(t) == &"propeller" and copter.crew_figure(1).current_pose() == ElfFigure.Pose.UP:
			_see("hands up", t)
		if (flight.get_node("Moments") as FlightMoments)._leaves[0].visible:
			_see("leaves", t)
		for id in copter._pieces:
			if copter.is_loose(id):
				_see("%s off" % id, t)
		for i in birds.size():
			var bird := birds[i] as Node3D
			# Those that sit facing right turn round as they land; the fine horn's as they leave.
			if flight.part_at(t) == &"horn" and bird.visible and absf(bird.rotation.y) < 0.1:
				_see("bird %d turned" % i, t)


## No sound comes so soon after itself that Sfx would skip it: _fly() can't tell.
func _check_gaps() -> void:
	var last: Dictionary[StringName, float] = {}
	var skipped: Array[String] = []
	var cues := sounds.cues().duplicate()
	cues.sort_custom(func(a: FlightSounds.Cue, b: FlightSounds.Cue) -> bool: return a.at < b.at)
	for cue: FlightSounds.Cue in cues:
		if cue.at - last.get(cue.id, -INF) < Sfx.SOUNDS[cue.id].gap + FRAME:
			skipped.append("%s at %.2f" % [cue.id, cue.at])
		last[cue.id] = cue.at
	check("none is lost to its gap", skipped.is_empty() and not cues.is_empty(), str(skipped))


func _see(what: String, t: float) -> void:
	if not seen.has(what):
		seen[what] = t


func _name(set_of: int) -> String:
	return "fine %s" % [PARTS.filter(func(id: StringName) -> bool: return set_of & (1 << PARTS.find(id)))]


## [param id] was heard as each of [param times], and no more.
func _check_heard(id: StringName, times: Array, within := CLOSE) -> void:
	var at: Array = heard.get(id, [])
	var ok := at.size() == times.size() and not times.has(-1.0)
	for i in mini(at.size(), times.size()):
		ok = ok and absf(at[i] - times[i]) <= within
	check("%s is heard %d times, as it's seen" % [id, times.size()], ok, "heard %s, seen %s" % [at, times])


## Nothing was heard but [param ids].
func _check_only(ids: Array[StringName]) -> void:
	var others := heard.keys().filter(func(id: StringName) -> bool: return not ids.has(id))
	check("and nothing of another kind", others.is_empty(), str(others))


func _at(what: String) -> float:
	return seen.get(what, -1.0)


## When the copter was at its lowest, from [param from] to [param to] (s).
func _lowest(from: float, to: float) -> float:
	var best := _frame(from)
	for i in range(best, _frame(to)):
		if heights[i] < heights[best]:
			best = i
	return (best + 1) * FRAME


## The frame shown [param t] seconds in.
func _frame(t: float) -> int:
	return clampi(roundi(t / FRAME) - 1, 0, heights.size() - 1)


func _check_fine() -> void:
	_fly(15)
	var moment := flight.moment_time
	var wheels := flight.opening_time
	# The second dip only grazes the treetops, at its lowest.
	_check_heard(&"tree_skip", [_at("leaves"), _lowest(wheels + moment * 0.6, wheels + moment)], 0.1)
	# The arms go up just after.
	_check_heard(&"loop_the_loop", [_at("hands up")], 0.4)
	check("before the arms go up", heard[&"loop_the_loop"][0] < _at("hands up"))
	_check_heard(&"flight_honk", [_at("HONK!")])
	_check_heard(&"birds_scatter", [_at("bird 0 turned")])
	_check_heard(&"soft_landing", [_at("Perfect landing!")])
	_check_heard(&"copter_falls_apart", [_at("wheels off")])
	_check_only([&"tree_skip", &"loop_the_loop", &"flight_honk", &"birds_scatter", &"soft_landing", &"copter_falls_apart"])
	var climb := pitches.slice(_frame(wheels + moment), _frame(wheels + moment * 2.0))
	check("the fine engine hums higher as it climbs, and back", climb.max() > 1.05 and pitches[_frame(1.0)] == 1.0
			and is_equal_approx(climb[-1], 1.0), "%.2f" % climb.max())
	check("its loop plays from the first frame to the landing", looped.slice(0, _frame(_at("Perfect landing!"))).all(
			func(on: bool) -> bool: return on))
	check("it's the engine's", sounds.loop().stream == FlightSounds.ENGINE)
	var hit := _frame(_at("Perfect landing!"))
	var bits := _frame(_at("wheels off"))
	check("it winds down after the touchdown", looped[hit + 20] and pitches[hit + 60] < pitches[hit + 20])
	check("and is out by the time it falls to bits", not looped[bits + 1] and not looped[-1])


func _check_scrap() -> void:
	_fly(0)
	var moment := flight.moment_time
	var wheels := flight.opening_time
	# Each hard hit is a lowest point.
	var hits: Array = []
	for i in range(_frame(wheels + moment * 0.25), _frame(wheels + moment * 0.82)):
		if heights[i] < heights[i - 1] and heights[i] <= heights[i + 1]:
			hits.append((i + 1) * FRAME)
	_check_heard(&"lid_clatter", hits, 0.06)
	check("setup: there are hard hits", hits.size() > 2, "%d" % hits.size())
	var cuts: Array = heard.get(&"kettle_cut", [])
	check("the kettle cuts out twice", cuts.size() == 2, str(cuts))
	for cut: float in cuts:
		check("the copter falls from then", heights[_frame(cut + 0.3)] < heights[_frame(cut)] - 0.3
				and heights[_frame(cut)] > heights[_frame(cut - 0.1)] - 0.1)
		var catches := _lowest(cut, cut + moment * 0.3)
		check("its loop is silent all the way down", looped[_frame(cut - 0.05)]
				and not looped.slice(_frame(cut + 0.1), _frame(catches - 0.1)).has(true) and catches > cut + 0.3,
				"down for %.2f s" % (catches - cut))
		check("and catches again as it climbs", looped[_frame(catches + 0.1)])
	check("it's the kettle's", sounds.loop().stream == FlightSounds.KETTLE)
	_check_heard(&"umbrella_flip", [_at("flipped"), _at("flipped back")])
	var clonk := _at("clonk clonk")
	_check_heard(&"flight_clonk", [clonk, clonk + sounds.clonk_gap])
	var landed: Array = heard.get(&"birds_land", [])
	check("five birds are heard landing", landed.size() == 5, str(landed))
	for i: int in FlightMoments.FACE_RIGHT:
		check("bird %d as it's seen to" % i, landed.size() == 5 and absf(landed[i] - _at("bird %d turned" % i)) <= CLOSE)
	_check_heard(&"copter_crash", [_at("BOOM")])
	_check_only([&"lid_clatter", &"kettle_cut", &"umbrella_flip", &"flight_clonk", &"birds_land", &"copter_crash"])
	var boom := _frame(_at("BOOM"))
	check("the loop stops at the BOOM", looped[boom - 2] and not looped.slice(boom + 6).has(true))


func _check_bouncy() -> void:
	# The first keeps its engine till the end; the second loses it at the first bounce.
	for set_of: int in [3, 9]:
		_fly(set_of)
		_check_heard(&"copter_bounce", [_at("BOING")])
		_check_heard(&"copter_bounce_2", [_at("Boing")])
		_check_heard(&"copter_bounce_3", [_at("boing")])
		_check_heard(&"copter_falls_apart", [_at("frame off")])
		var off := _frame(_at("engine off"))
		check("the loop stops with the engine", looped[off - 2] and not looped.slice(off + 6).has(true),
				"%.2f s" % _at("engine off"))


## Times that are only looked at, and the frame after a jump.
func _check_looking() -> void:
	_start(0)
	for i in Flight.WAIT_FRAMES + 1:
		flight._process(FRAME)
	Sfx.reset()
	for i in 270:
		flight.show_at(i * 0.1)
	check("looking at every time plays nothing", Sfx._counts.is_empty(), str(Sfx._counts))
	flight.show_at(flight.opening_time + flight.moment_time * 3.0 - 0.5)
	flight._process(FRAME)
	check("nor does what a jump went past", Sfx._counts.is_empty(), str(Sfx._counts))


func _check_marsh() -> void:
	for case: Array in [[0, 40, 0], [40, 40, 1], [0, 100, 1], [80, 40, 0]]:
		map.show_flight(case[0], case[1], "")
		map.show_at(map.map_time + 1.0)
		map.show_at(0.0)
		Sfx.reset()
		var early := 0
		while map.time < map.map_time + 1.0:
			if not map.has_stopped():
				early = Sfx.play_count(&"place_reached")
			map._process(0.05)
		check("%d miles on top of %d: a new place is heard %d times" % [case[1], case[0], case[2]],
				Sfx.play_count(&"place_reached") == case[2] and early == 0, "%d" % Sfx.play_count(&"place_reached"))
	map.hide()


## Both sound the horn as fast as they can for a second, in real frames.
func _check_mashing() -> void:
	for set_of: int in [0, 15]:
		_start(set_of)
		flight.set_process(true)
		await wait_frames(Flight.WAIT_FRAMES + 2)
		Sfx.reset()
		var presses: Array[int] = []
		var count := func(player: int) -> void: presses.append(player)
		flight.honked.connect(count)
		for i in 30:
			flight._honk(1)
			flight._honk(2)
			await wait_frames(2)
		flight.honked.disconnect(count)
		var plays := Sfx.play_count(HORN[mini(set_of, 1)])
		check("60 presses in a second: only a few are heard", presses.size() == 60 and plays >= 3 and plays <= 5,
				"%d presses, %d heard" % [presses.size(), plays])
		check("only the copter's own horn", Sfx.play_count(HORN[1 - mini(set_of, 1)]) == 0)
		flight.set_process(false)


## Skipped with the loop and the tune on, just before the scrap engine's moment.
func _check_skip() -> void:
	Music.interlude_folder = LOOPS
	Music.play_interlude()
	_start(0)
	flight.set_process(true)
	await wait_frames(Flight.WAIT_FRAMES + 5)
	flight.show_at(flight.opening_time + flight.moment_time - 0.2)
	await wait_frames(3)
	var player := _player()
	check("setup: the loop and the tune play", sounds.loop().playing and player.playing and Music.interlude() == &"engine_loop")
	Sfx.reset()
	flight.skip()
	await wait_frames(3)
	check("a skip fades the loop", sounds.loop().playing and sounds.loop().volume_db < sounds.loop_db - 1.0,
			"%.1f dB" % sounds.loop().volume_db)
	await wait_seconds(sounds.tune_fade_time + 0.1)
	check("then neither plays, on the map, but the map's own tune does", flight.is_on_map() and not sounds.loop().playing
			and player.playing and Music.interlude() == MAP_TUNE
			and is_equal_approx(player.volume_db, Music.volume_db(MAP_TUNE)))
	await wait_seconds(1.0)
	check("nor anything of the rest", Sfx._counts.is_empty(), str(Sfx._counts))
	check("the map's tune plays on, looping", player.playing and player.stream.get(&"loop") == true)
	check("the choice is still the forest's", Music.current() == &"forest")
	_next_board()
	await wait_frames(2)
	check("the next board brings its track back", player.playing and Music.interlude().is_empty()
			and is_equal_approx(player.volume_db, Music.volume_db(&"forest")) and player.stream is AudioStreamOggVorbis)
	flight.set_process(false)


func _check_on_map() -> void:
	flight.free()
	Music.play(&"forest")
	Sfx.reset()
	_add_flight(true)
	flight.set_process(true)
	await wait_frames(20)
	check("straight to the map: no loop, and no sounds", flight.is_on_map() and not sounds.loop().playing
			and Sfx._counts.is_empty(), str(Sfx._counts))
	check("but its tune", _player().playing and Music.interlude() == MAP_TUNE)
	Music.play(&"forest")


## A takeoff by itself, on no board.
func _add_takeoff() -> Takeoff:
	RunState.reset()
	RunState.parts.assign(_parts(15))
	Sfx.reset()
	var takeoff := Takeoff.new()
	takeoff.change_scene = false
	root.add_child(takeoff)
	takeoff.play()
	return takeoff


## All of it, then the landing in the flight's scene, with the tune through both.
func _check_takeoff() -> void:
	var forest := _player().stream
	var takeoff := _add_takeoff()
	var loop := (takeoff.get_node("Sounds") as FlightSounds).loop()
	await wait_frames(2)
	var player := _player()
	check("the tune plays from the start of the takeoff", player.playing and player.stream != forest
			and Music.interlude() == &"engine_loop")
	await until(func() -> bool: return takeoff.time >= Takeoff.REVS_FROM * takeoff.takeoff_time - 0.1, 3.0)
	check("nothing before it revs", Sfx._counts.is_empty() and not loop.playing and takeoff.copter().spin == 0.0)
	await until(func() -> bool: return takeoff.copter().spin > 0.0, 1.0)
	await wait_frames(4)
	check("it starts as it revs", Sfx.play_count(&"flight_start") == 1 and loop.playing)
	var low := loop.pitch_scale
	var quiet := loop.volume_db
	await until(func() -> bool: return takeoff.time >= Takeoff.REVS_TO * takeoff.takeoff_time, 3.0)
	check("the loop rises to full under it", low < 0.8 and quiet < loop.volume_db - 6.0
			and loop.pitch_scale == 1.0, "pitch %.2f, %.1f dB" % [low, quiet])
	takeoff._honk(1)
	check("Use sounds the horn", Sfx.play_count(&"flight_honk") == 1)
	check("the start is heard once", Sfx.play_count(&"flight_start") == 1)
	takeoff.free()

	_add_flight()
	_start(15)
	flight.set_process(true)
	await wait_frames(Flight.WAIT_FRAMES + 2)
	check("the tune goes on in the flight's scene", player.playing and Music.interlude() == &"engine_loop")
	var full := player.volume_db
	Music.set_level(&"low")
	check("it follows the music's volume", player.volume_db < full - 6.0
			and is_equal_approx(player.volume_db, Music.volume_db(&"engine_loop")))
	Music.set_level(&"high")
	SoundVolume.apply(&"off")
	check("the loop follows the sound's", AudioServer.is_bus_mute(AudioServer.get_bus_index(sounds.loop().bus)))
	SoundVolume.apply(&"high")
	flight.show_at(flight.plan.start_of(FlightPlan.Phase.LANDING) + FlightLanding.SOFT_HIT * flight.landing_time - 0.1)
	await wait_frames(4)
	check("it's as loud till the copter lands", player.playing and is_equal_approx(player.volume_db, full))
	await until(func() -> bool: return words.word() == "Perfect landing!", 0.5)
	await wait_seconds(sounds.tune_fade_time + 0.1)
	check("and gone soon after", not player.playing and not flight.is_on_map())
	flight.free()
	_next_board()
	await wait_frames(2)
	check("the forest's is back on Monday", player.playing and Music.interlude().is_empty())


func _check_takeoff_skip() -> void:
	var takeoff := _add_takeoff()
	var loop := (takeoff.get_node("Sounds") as FlightSounds).loop()
	takeoff.set_process(false)
	var lefts: Array[bool] = []
	takeoff.left.connect(func(to_map: bool) -> void: lefts.append(to_map and not loop.playing))
	await wait_frames(2)
	takeoff.show_at(Takeoff.REVS_FROM * takeoff.takeoff_time + 0.5)
	takeoff.set_process(true)
	await wait_frames(4)
	check("setup: its loop and the tune play", loop.playing and _player().playing and Music.interlude() != &"")
	Sfx.reset()
	takeoff.skip()
	await until(func() -> bool: return not lefts.is_empty(), 1.0)
	check("a skipped takeoff: its loop is out before the scene goes", lefts == ([true] as Array[bool]))
	var fade := (takeoff.get_node("Sounds") as FlightSounds).tune_fade_time
	takeoff.free()
	await wait_seconds(fade)
	check("and the tune fades, though the takeoff is gone", not _player().playing and Sfx._counts.is_empty())
	Music.end_interlude()
	await wait_frames(2)
	check("ending it brings the forest's back", _player().playing and Music.interlude().is_empty())


## Without a file for it, or with the music off.
func _check_no_tune() -> void:
	Music.interlude_folder = NO_FOLDER
	var forest := _player().stream
	var takeoff := _add_takeoff()
	await wait_frames(2)
	takeoff.skip()
	await wait_seconds(0.6)
	check("without a tune the forest's plays on", _player().playing and _player().stream == forest
			and is_equal_approx(_player().volume_db, Music.volume_db(&"forest")))
	takeoff.free()
	Music.interlude_folder = LOOPS
	Music.play(Music.OFF)
	Music.play_interlude()
	await wait_frames(2)
	check("with the music off there's no tune", not _player().playing and Music.interlude().is_empty())
	check("the pause menu doesn't list the tune's folder", not Music.choices().any(
			func(id: StringName) -> bool: return String(id).contains("flight")), str(Music.choices()))


## What a new board does about the music: its pause menu plays the player's choice.
func _next_board() -> void:
	Music.save_choice(MUSIC_SAVE, &"forest")
	var menu := PauseMenu.new()
	menu.sound_path = SOUND_SAVE
	menu.music_path = MUSIC_SAVE
	root.add_child(menu)
	menu.free()


func _player() -> AudioStreamPlayer:
	return root.get_node(^"MusicPlayer") as AudioStreamPlayer


func _clean_up() -> void:
	DirAccess.remove_absolute(MUSIC_SAVE)
	DirAccess.remove_absolute(SOUND_SAVE)
