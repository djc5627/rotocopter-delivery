extends GameTest
## The week's crew (RunState.who_played()): Run notes each elf whose player walks it, or
## presses Grab or Use, while the day runs. Nobody yet is player 1. An elf a beetle knocks
## about, whose stick drifts inside its deadzone, or whose button has been held since before
## the day, isn't played. The crew lasts over the
## week's days, in player order, and a new run, start_over() too, starts with none. Builds
## its own worlds: two elves, a Day and a Run on a two-day plan.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const SEED := 1357
## A controller nobody has plugged in.
const PAD := 6

var world: Node3D
var elves: Array[Elf] = []
var day: Day
var board_run: Run
var plan := RunPlan.new()


func run() -> void:
	RunState.reset()
	for i in 2:
		plan.days.append(DayPlan.new())
	await _test_not_playing()
	await _test_each_way()
	await _test_held()
	await _test_week()
	world.free()
	RunState.reset()


func _test_not_playing() -> void:
	await _start_day()
	await wait_frames(5)
	check("nobody has played: player 1", RunState.crew.is_empty() and RunState.who_played() == ([1] as Array[int]),
			str(RunState.crew))
	var from := elves[1].global_position
	check("setup: a beetle's hit lands", elves[1].hearts().hit(1, Vector3.RIGHT))
	await wait_seconds(elves[1].hearts().knockback_time + 0.1)
	var moved := flat(elves[1].global_position - from).length()
	check("setup: and knocks the elf back", moved > elves[1].hearts().knockback_distance * 0.5, "%.2f m" % moved)
	check("knocked back isn't playing", RunState.crew.is_empty(), str(RunState.crew))

	elves[1].joypad_id = PAD
	await _stick(elves[1].stick_deadzone * 0.8)
	check("setup: the stick drifts", not is_zero_approx(Input.get_joy_axis(PAD, JOY_AXIS_LEFT_X)))
	check("a drifting stick isn't playing", RunState.crew.is_empty(), str(RunState.crew))
	await _stick(0.9)
	check("a pushed one is", RunState.crew == ([2] as Array[int]), str(RunState.crew))
	await _stick(0.0)


## Every key by itself, on a new run each.
func _test_each_way() -> void:
	var keys := {KEY_D: 1, KEY_SPACE: 1, KEY_F: 1, KEY_LEFT: 2, KEY_ENTER: 2}
	for key: Key in keys:
		await _start_day()
		await _press(key)
		check("%s: player %d plays, and nobody else" % [OS.get_keycode_string(key), keys[key]],
				RunState.who_played() == ([keys[key]] as Array[int]) and RunState.crew.size() == 1,
				str(RunState.crew))
	await _start_day()
	elves[1].touch_use = true
	await wait_frames(3)
	check("player 2's Use", RunState.crew == ([2] as Array[int]), str(RunState.crew))


## Enter, held since the results screen before: player 2's Grab too.
func _test_held() -> void:
	RunState.start_new_run(SEED)
	_key(KEY_ENTER, true)
	await _build_world()
	check("setup: player 2's Grab is held", elves[1].grab_held() and elves[1].grab_presses > 0)
	day.start_now()
	await wait_frames(5)
	check("held since before the day isn't playing", RunState.crew.is_empty(), str(RunState.crew))
	_key(KEY_ENTER, false)
	await wait_frames(3)
	await _press(KEY_ENTER)
	check("pressed again it is", RunState.crew == ([2] as Array[int]), str(RunState.crew))


## Player 2 on the first day, player 1 on the second.
func _test_week() -> void:
	await _start_day()
	await _press(KEY_LEFT)
	day.end_day(true)
	await _press(KEY_D)
	check("walking once the day is over isn't playing", RunState.crew == ([2] as Array[int]), str(RunState.crew))
	RunState.advance()
	await _build_world()
	check("the crew lasts to the next day", RunState.crew == ([2] as Array[int]), str(RunState.crew))
	day.start_now()
	await _press(KEY_D)
	check("both, in player order", RunState.who_played() == ([1, 2] as Array[int]), str(RunState.crew))
	RunState.who_played().append(9)
	check("what it gives is a copy", RunState.crew == ([1, 2] as Array[int]), str(RunState.crew))

	# The day still runs until the board reloads.
	await _press(KEY_SPACE)
	board_run.start_over()
	await wait_frames(5)
	check("setup: the old day still runs", day.state == Day.State.RUNNING)
	check("starting over: no crew", RunState.crew.is_empty(), str(RunState.crew))


## A new run, with its first day running.
func _start_day() -> void:
	RunState.start_new_run(SEED)
	await _build_world()
	day.start_now()
	await wait_frames(2)


func _build_world() -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	world = make_world()
	elves.clear()
	for i in 2:
		var elf := (load(ELF_SCENE) as PackedScene).instantiate() as Elf
		elf.player_index = i + 1
		elf.position = Vector3(i * 5.0, 0.0, 0.0)
		world.add_child(elf)
		elves.append(elf)
	day = Day.new()
	world.add_child(day)
	board_run = Run.new()
	board_run.plan = plan
	board_run.day = day
	board_run.new_run_seed = SEED
	board_run.reload_on_start_over = false
	world.add_child(board_run)
	await wait_frames(3)


func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		_key(key, pressed)
		await wait_frames(3)


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _stick(value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = PAD
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = value
	Input.parse_input_event(event)
	await wait_frames(3)
