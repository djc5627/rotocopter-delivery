extends GameTest
## Sfx: every sound has a file and every file a sound, the gap skips plays that
## come too soon, the pool never grows, and sounds leave the level's random
## rolls alone.


func run() -> void:
	var missing: Array[String] = []
	for id: StringName in Sfx.SOUNDS:
		if not load(Sfx.FOLDER + id + ".wav") is AudioStreamWAV:
			missing.append(id)
	check("every sound has a file", missing.is_empty(), str(missing))
	var spare: Array[String] = []
	for file in ResourceLoader.list_directory(Sfx.FOLDER):
		if not Sfx.SOUNDS.has(StringName(file.get_basename())):
			spare.append(file)
	check("every file is a sound", spare.is_empty(), str(spare))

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

	seed(7)
	var quiet := [randf(), randf()]
	seed(7)
	var first := randf()
	Sfx.reset()
	Sfx.play(&"whack")
	await wait_frames(2)
	check("sounds don't shift the random rolls", quiet == [first, randf()])


func _wait_physics(count: int) -> void:
	for i in count:
		await physics_frame
