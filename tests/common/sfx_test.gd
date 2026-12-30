extends GameTest
## Sfx: every sound has a file and every file a sound, the gap skips plays that
## come too soon, the pool never grows, and sounds leave the level's random
## rolls alone. The files in loops/ are set to repeat.

const LOOPS := "res://common/audio/loops/"


func run() -> void:
	var missing: Array[String] = []
	var files: Array[StringName] = []
	for id: StringName in Sfx.SOUNDS:
		for name: StringName in Sfx.files_of(id):
			files.append(name)
			if not load(Sfx.FOLDER + name + ".wav") is AudioStreamWAV:
				missing.append(name)
	check("every sound has a file", missing.is_empty(), str(missing))
	var spare: Array[String] = []
	for file in ResourceLoader.list_directory(Sfx.FOLDER):
		if not files.has(StringName(file.get_basename())):
			spare.append(file)
	check("every file is a sound", spare.is_empty(), str(spare))
	for file in ResourceLoader.list_directory(LOOPS):
		var loop := load(LOOPS + file) as AudioStreamWAV
		check("%s repeats, to its end" % file, loop != null and loop.loop_mode == AudioStreamWAV.LOOP_FORWARD
				and loop.loop_end > loop.get_length() * loop.mix_rate * 0.99)

	Sfx.reset()
	Sfx.play(&"new_customers")
	Sfx.play(&"new_customers")
	check("a second play at once is skipped", Sfx.play_count(&"new_customers") == 1,
			"%d plays" % Sfx.play_count(&"new_customers"))
	await _wait_physics(roundi(Sfx.SOUNDS[&"new_customers"].gap * Engine.physics_ticks_per_second) - 2)
	Sfx.play(&"new_customers")
	check("a play just inside the gap is skipped", Sfx.play_count(&"new_customers") == 1,
			"%d plays" % Sfx.play_count(&"new_customers"))
	await _wait_physics(3)
	Sfx.play(&"new_customers")
	check("a play after the gap counts", Sfx.play_count(&"new_customers") == 2,
			"%d plays" % Sfx.play_count(&"new_customers"))

	Sfx.reset()
	for id: StringName in Sfx.SOUNDS:
		Sfx.play(id)
	await wait_frames(2)
	var pool := root.get_node_or_null(^"SfxPlayers")
	var players := pool.get_children() if pool else []
	var playing := players.filter(func(p: AudioStreamPlayer) -> bool: return p.playing)
	check("%d sounds at once fill the pool and no more" % Sfx.SOUNDS.size(),
			players.size() == Sfx.POOL_SIZE and playing.size() == Sfx.POOL_SIZE,
			"%d of %d players playing" % [playing.size(), players.size()])
	var newest: AudioStream = load(Sfx.FOLDER + "day_lost.wav")
	check("the newest sound is one of them",
			playing.any(func(p: AudioStreamPlayer) -> bool: return p.stream == newest))

	var picked := {}
	for i in 60:
		var file := Sfx.pick_file(&"customer_nag")
		picked[file] = picked.get(file, 0) + 1
	check("a nag is the voice or the whistle, both often", picked.size() == 2
			and picked.get(&"customer_nag", 0) > 10 and picked.get(&"customer_nag_whistle", 0) > 10, str(picked))

	seed(7)
	var quiet := [randf(), randf()]
	seed(7)
	var first := randf()
	Sfx.reset()
	Sfx.play(&"whack")
	Sfx.play(&"customer_nag")
	await wait_frames(2)
	check("sounds don't shift the random rolls", quiet == [first, randf()])


func _wait_physics(count: int) -> void:
	for i in count:
		await physics_frame
