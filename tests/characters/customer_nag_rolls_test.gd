extends GameTest
## Nagging (CustomerNag) rolls no random numbers: the board's rolls from the same
## seed are the same with nagging customers and with theirs taken away.


func run() -> void:
	# Until the first frame a new node isn't ready at once.
	await wait_frames(1)
	seed(TEST_SEED)
	var first := [randf(), randf()]
	seed(TEST_SEED)
	var made := [randf()]
	var nag := CustomerNag.new()
	root.add_child(nag)
	made.append(randf())
	nag.free()
	check("making a nag rolls nothing", made == first)
	# The first board also starts the run and makes what boards share, which takes rolls.
	var first_board := load_level()
	await wait_frames(3)
	first_board.queue_free()
	await wait_frames(2)
	var with_nags := await _board_rolls(true)
	var without := await _board_rolls(false)
	check("the board's customers nagged in one run only", with_nags[0] > 0 and without[0] == 0,
			"%d and %d nags" % [with_nags[0], without[0]])
	check("the board's rolls are the same with and without", with_nags[1] == without[1],
			"%s and %s" % [with_nags[1], without[1]])


## [nags, the next roll at each half second] of a board that's just started.
func _board_rolls(with_nags: bool) -> Array:
	seed(TEST_SEED)
	var count := [0]
	var level := load_level()
	await wait_frames(3)
	var board_spawner := level.find_children("*", "CustomerSpawner", true, false)[0] as CustomerSpawner
	board_spawner.wave_times[0] = 0.0
	board_spawner.customer_spawned.connect(func(customer: Character, _home: Home) -> void:
		if with_nags:
			customer.nag._left = 0.3
			customer.nag.nagged.connect(func() -> void: count[0] += 1)
		else:
			customer.nag.free())
	(level.find_children("*", "Day", true, false)[0] as Day).start_now()
	var rolls: Array[float] = []
	for i in 5:
		await wait_seconds(0.5)
		rolls.append(randf())
	level.queue_free()
	await wait_frames(2)
	return [count[0], rolls]
