extends GameTest
## When RunBoosts gives the team what the copter's parts do (engine_parts_test has what that
## is). Scrap parts and good ones without a version change nothing: not how the elves walk,
## carry and throw, nor how long the day is. A version won counts from part_won, whichever
## comes into the tree first, for an elf who was away too. Between those times nothing is set
## again. It's still there on the next board, and gone in a new run. A box slows an elf down.
## A bare world: a Day and two elves, the second with values of its own. No camera, so D walks
## toward +X.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const ENGINE := &"engine"
const DAY_LENGTH := 200.0
const ELF_AT := Vector3(-20, 0, 10)
const OTHER_AT := Vector3(-20, 0, 15)
## The second elf's own walk_speed, carry_speed_scale, free_throw_distance and stack_size.
const OTHER := [2.0, 0.95, 5.0, 2]

var world: Node3D
var day: Day
var crates: PartCrates
var boosts: RunBoosts
var elf: Elf
var other: Elf


func run() -> void:
	RunState.reset()
	await _test_no_versions()
	await _test_won()
	await _test_next_board()
	await _test_crates_later()
	await _test_away()
	await _test_new_run()
	await _test_walking()
	world.free()
	RunState.reset()


func _test_no_versions() -> void:
	RunState.start_new_run(1)
	await _build()
	var scene_elf := (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	check("a copter of scrap: an elf is as its scene has it", _values(elf) == _values(scene_elf), str(_values(elf)))
	scene_elf.free()
	check("a copter of scrap: an elf keeps values of its own", _values(other) == OTHER, str(_values(other)))
	var own := [_values(elf), _values(other)]
	for part in CopterBook.book().parts:
		RunState.win_part(part.id)
	boosts.apply()
	check("good parts without a version: nothing changes", [_values(elf), _values(other)] == own
			and day.day_length == DAY_LENGTH, "%s, %.0f s" % [_values(elf), day.day_length])


func _test_won() -> void:
	RunState.start_new_run(1)
	await _build()
	RunState.win_part(ENGINE, &"six")
	await wait_frames(3)
	check("won, but not on yet: nothing", elf.stack_size < boosts.six_stack_size)
	_say_won()
	check("part_won: everyone has it", elf.stack_size == boosts.six_stack_size
			and other.stack_size == boosts.six_stack_size)
	boosts.apply()
	check("and nothing else changes", _values(other).slice(0, 3) == OTHER.slice(0, 3), str(_values(other)))
	# Set by hand (inspector, other tests): left alone until the next win.
	elf.stack_size = 1
	await wait_frames(5)
	check("nothing is set again every frame", elf.stack_size == 1, "%d" % elf.stack_size)


func _test_next_board() -> void:
	RunState.start_new_run(1)
	RunState.win_part(ENGINE, &"six")
	await _build()
	check("the next board has it from the start", elf.stack_size == boosts.six_stack_size)
	# Another RunBoosts, on elves that have theirs already.
	boosts.free()
	boosts = RunBoosts.new()
	world.add_child(boosts)
	await wait_frames(3)
	RunState.versions.clear()
	boosts.apply()
	check("a new RunBoosts still knows their own", other.stack_size == OTHER[3] and elf.stack_size > OTHER[3],
			"%d and %d" % [elf.stack_size, other.stack_size])


func _test_crates_later() -> void:
	RunState.start_new_run(1)
	await _build()
	crates.free()
	await wait_frames(3)
	crates = PartCrates.new()
	world.add_child(crates)
	await wait_frames(3)
	RunState.win_part(ENGINE, &"light")
	_say_won()
	check("PartCrates came later: it's heard all the same", elf.runs_light and other.runs_light)


func _test_away() -> void:
	RunState.start_new_run(1)
	await _build()
	world.remove_child(other)
	await wait_frames(3)
	RunState.win_part(ENGINE, &"light")
	_say_won()
	check("setup: not while away", not other.runs_light)
	world.add_child(other)
	other.add_to_group(&"players")
	await wait_frames(3)
	check("an elf who was away has it on coming back", other.runs_light)


## RunBoosts before a Run that starts a new run: last run's versions don't count.
func _test_new_run() -> void:
	RunState.start_new_run(1)
	RunState.win_part(ENGINE, &"six")
	RunState.running = false
	await _build(true)
	check("a new run: last run's part does nothing", RunState.running and RunState.versions.is_empty()
			and _values(other) == OTHER, str(_values(other)))


func _test_walking() -> void:
	RunState.start_new_run(1)
	await _build()
	var empty := await _walk()
	var carrying := await _walk(true)
	check("a box slows an elf down", carrying > 0.5 and carrying < empty - 0.3,
			"%.2f m, empty-handed %.2f" % [carrying, empty])


func _values(of: Elf) -> Array:
	return [of.walk_speed, of.carry_speed_scale, of.free_throw_distance, of.stack_size]


func _say_won() -> void:
	var engine := CopterBook.book().part(ENGINE)
	crates.part_won.emit(engine, engine.version(RunState.versions[ENGINE]))


## How far the elf walks in a second with D held, from a standstill, carrying a
## packed lamp if [param carrying].
func _walk(carrying := false) -> float:
	elf.global_position = ELF_AT
	if carrying:
		var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
		package.item = load(LAMP) as DeliveryItem
		package.packed = true
		elf._pick_up(package)
	await wait_frames(5)
	var from := elf.global_position
	_key(KEY_D, true)
	await wait_seconds(1.0)
	var walked := flat(elf.global_position - from).length()
	_key(KEY_D, false)
	await wait_seconds(0.5)
	return walked


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


## A fresh world. RunBoosts comes first, before anything it needs; with
## [param with_run] it comes after them all, just before a Run.
func _build(with_run := false) -> void:
	if is_instance_valid(world):
		world.free()
	world = make_world()
	boosts = RunBoosts.new()
	if not with_run:
		world.add_child(boosts)
	crates = PartCrates.new()
	world.add_child(crates)
	day = Day.new()
	day.day_length = DAY_LENGTH
	world.add_child(day)
	elf = add_scene(ELF_SCENE, ELF_AT, world) as Elf
	other = (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	other.player_index = 2
	other.position = OTHER_AT
	other.walk_speed = OTHER[0]
	other.carry_speed_scale = OTHER[1]
	other.free_throw_distance = OTHER[2]
	other.stack_size = OTHER[3]
	world.add_child(other)
	if with_run:
		world.add_child(boosts)
		var board_run := Run.new()
		board_run.plan = RunPlan.new()
		board_run.plan.days.append(DayPlan.new())
		world.add_child(board_run)
	await wait_frames(3)
