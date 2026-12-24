extends GameTest
## What the copter's parts do for the team (RunBoosts): each part's value comes
## from the elf's own, fine or scrap, and never piles up, whether it's applied
## twice, two parts are won in turn or the board is built again. An elf that joins
## after a win gets it, and so does everyone there when a part is won. The horn
## counts for a customer already waiting. No parts changes nothing. Then for real:
## elves walk further, with and without a box, and throw further.
## Each part builds its own world: a floor, one Home, a spawner, two elves (the
## second with values of its own), PartOffers and RunBoosts. No camera, so D walks
## toward +X.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const WHEELS := &"wheels"
const ENGINE := &"engine"
const PROPELLER := &"propeller"
const HORN := &"horn"
const STAY := 30.0
## Where the elves start: clear of the home and each other.
const ELF_AT := Vector3(-20, 0, 10)
const OTHER_AT := Vector3(-20, 0, 15)

var world: Node3D
var spawner: CustomerSpawner
var offers: PartOffers
var boosts: RunBoosts
var elf: Elf
## Its exports aren't the scene's, so a boost worked out from those would show.
var other: Elf
var landed_at := Vector3.INF


func run() -> void:
	RunState.reset()
	await _test_no_parts()
	await _test_each_part()
	await _test_in_turn()
	await _test_reload()
	await _test_joining()
	await _test_offers_later()
	await _test_new_run()
	await _test_horn()
	await _test_walking()
	await _test_throwing()
	RunState.reset()


func _test_no_parts() -> void:
	RunState.start_new_run(1)
	await _build()
	var scene_elf := (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	check("no parts: an elf is as its scene has it", _values(elf) == _values(scene_elf), str(_values(elf)))
	scene_elf.free()
	check("no parts: an elf keeps values of its own", _values(other) == _other_values(), str(_values(other)))
	check("no parts: customers stay no longer", spawner.stay_bonus == 0.0, "%.1f s" % spawner.stay_bonus)


func _test_each_part() -> void:
	for level: int in [RunState.PART_SCRAP, RunState.PART_FINE]:
		for part in CopterBook.book().parts:
			RunState.start_new_run(1)
			await _build()
			var own := [_values(elf), _values(other)]
			RunState.parts[part.id] = level
			var label := "%s %s" % ["fine" if level == RunState.PART_FINE else "scrap", part.id]
			boosts.apply()
			_check_boosted(label, own, [part.id])
			boosts.apply()
			boosts.apply()
			_check_boosted(label + ", applied again", own, [part.id])


## Won one after the other, through part_won; then a scrap part made fine.
func _test_in_turn() -> void:
	RunState.start_new_run(1)
	await _build()
	var own := [_values(elf), _values(other)]
	var won: Array[StringName] = []
	for id: StringName in [WHEELS, PROPELLER, ENGINE, HORN]:
		_win(id)
		won.append(id)
		_check_boosted("won %s" % ", ".join(won), own, won)
	RunState.start_new_run(1)
	await _build()
	RunState.parts[WHEELS] = RunState.PART_SCRAP
	boosts.apply()
	var scrap := elf.walk_speed
	_win(WHEELS)
	check("fine wheels replace scrap ones", elf.walk_speed > scrap, "%.2f, was %.2f" % [elf.walk_speed, scrap])
	_check_boosted("fine wheels after scrap", own, [WHEELS])


func _test_reload() -> void:
	RunState.start_new_run(1)
	await _build()
	var own := [_values(elf), _values(other)]
	_win(WHEELS)
	_win(PROPELLER)
	for i in 2:
		await _build()
		_check_boosted("board built again (%d)" % (i + 1), own, [WHEELS, PROPELLER])
	# Another RunBoosts, on elves that are already boosted.
	boosts.free()
	boosts = RunBoosts.new()
	world.add_child(boosts)
	await wait_frames(3)
	_check_boosted("a new RunBoosts for the same elves", own, [WHEELS, PROPELLER])


func _test_joining() -> void:
	RunState.start_new_run(1)
	await _build()
	var own := [_values(elf), _values(other)]
	var early := _add_elf(ELF_AT + Vector3(0, 0, 10))
	await wait_frames(3)
	check("an elf who joins before a win is as its scene has it", _values(early) == own[0], str(_values(early)))
	_win(WHEELS)
	check("and gets it when the part is won", _values(early) == _expected(own[0], [WHEELS])
			and _values(early) != own[0], str(_values(early)))
	var late := _add_elf(ELF_AT + Vector3(0, 0, 14))
	await wait_frames(3)
	check("an elf who joins after the win gets it", _values(late) == _expected(own[0], [WHEELS])
			and _values(late) != own[0], str(_values(late)))
	_win(PROPELLER)
	check("and the next one too", _values(late) == _expected(own[0], [WHEELS, PROPELLER]), str(_values(late)))
	# Away while a part is won.
	world.remove_child(late)
	await wait_frames(3)
	_win(ENGINE)
	world.add_child(late)
	late.add_to_group(&"players")
	await wait_frames(3)
	check("an elf who was away gets it on coming back",
			_values(late) == _expected(own[0], [WHEELS, PROPELLER, ENGINE]), str(_values(late)))
	# Set by hand (inspector, other tests): left alone until the next win.
	elf.walk_speed = 9.0
	await wait_frames(5)
	check("nothing is set again every frame", elf.walk_speed == 9.0, "%.2f" % elf.walk_speed)


## PartOffers and the spawner come into the tree after RunBoosts.
func _test_offers_later() -> void:
	RunState.start_new_run(1)
	await _build()
	var own := [_values(elf), _values(other)]
	offers.free()
	await wait_frames(3)
	offers = PartOffers.new()
	world.add_child(offers)
	await wait_frames(3)
	_win(HORN)
	_win(WHEELS)
	_check_boosted("PartOffers came later", own, [HORN, WHEELS])
	spawner.free()
	await wait_frames(3)
	_add_spawner()
	await wait_frames(3)
	_check_boosted("a spawner came later", own, [HORN, WHEELS])


## RunBoosts between the elves and a Run that starts a new run: last run's parts don't count.
func _test_new_run() -> void:
	RunState.start_new_run(1)
	RunState.win_part(WHEELS)
	RunState.win_part(HORN)
	RunState.running = false
	await _build(true)
	check("a new run began", RunState.running and RunState.parts.is_empty(), str(RunState.parts))
	check("a new run: last run's parts do nothing", _values(other) == _other_values()
			and spawner.stay_bonus == 0.0, "%s, %.1f s" % [_values(other), spawner.stay_bonus])


func _test_horn() -> void:
	RunState.start_new_run(1)
	await _build()
	var out := await until(func() -> bool: return spawner.waiting_customers().size() == 1, 1.0)
	var customer := spawner.waiting_customers()[0]
	await wait_seconds(customer.come_out_time + 1.0)
	var before := spawner.stay_left(customer)
	_win(HORN)
	var after := spawner.stay_left(customer)
	var amount := CopterBook.book().part(HORN).fine_amount
	check("the horn: someone already waiting stays longer", out and before < STAY and amount > 0.0
			and is_equal_approx(after - before, amount), "%.2f s left, was %.2f" % [after, before])


func _test_walking() -> void:
	RunState.start_new_run(1)
	await _build()
	var empty := await _walk()
	var carrying := await _walk(true)
	check("a box slows an elf down", carrying > 0.5 and carrying < empty - 0.3,
			"%.2f m, empty-handed %.2f" % [carrying, empty])
	_win(ENGINE)
	var with_engine := await _walk(true)
	check("the engine: a box no longer slows them", with_engine > carrying + 0.3
			and absf(with_engine - empty) < 0.05, "%.2f m, was %.2f" % [with_engine, carrying])
	_win(WHEELS)
	var with_wheels := await _walk()
	check("the wheels: they walk further in a second", with_wheels > empty + 0.3,
			"%.2f m, was %.2f" % [with_wheels, empty])


func _test_throwing() -> void:
	RunState.start_new_run(1)
	await _build()
	var before := await _throw()
	_win(PROPELLER)
	var after := await _throw()
	var amount := CopterBook.book().part(PROPELLER).fine_amount
	check("the propeller: a throw lands further off", amount > 0.5 and absf(after - before - amount) < 0.3,
			"%.2f m, was %.2f" % [after, before])


## Checks both elves' values and the spawner's against the parts [param ids] on
## top of [param own] (the elves' own values), and that they did change.
func _check_boosted(label: String, own: Array, ids: Array[StringName]) -> void:
	check("%s: each value from the elf's own" % label, _values(elf) == _expected(own[0], ids)
			and _values(other) == _expected(own[1], ids),
			"%s and %s, own %s and %s" % [_values(elf), _values(other), own[0], own[1]])
	var stay := 0.0
	for id in ids:
		if id == HORN:
			stay = _amount(id)
	check("%s: customers stay as much longer as they should" % label, spawner.stay_bonus == stay,
			"%.1f s, want %.1f" % [spawner.stay_bonus, stay])
	check("%s: something changed" % label, _values(elf) != own[0] or spawner.stay_bonus > 0.0)


## [param own] (from _values()) with the parts [param ids], as good as the run has
## them.
func _expected(own: Array, ids: Array[StringName]) -> Array:
	var result := own.duplicate()
	for id in ids:
		match id:
			WHEELS:
				result[0] = own[0] * _amount(id)
			ENGINE:
				result[1] = maxf(own[1], _amount(id))
			PROPELLER:
				result[2] = own[2] + _amount(id)
	return result


func _amount(id: StringName) -> float:
	var part := CopterBook.book().part(id)
	return part.fine_amount if RunState.part_level(id) == RunState.PART_FINE else part.scrap_amount


func _values(of: Elf) -> Array:
	return [of.walk_speed, of.carry_speed_scale, of.free_throw_distance]


## The second elf's own values. It carries better than a scrap engine would let it.
func _other_values() -> Array:
	return [2.0, 0.95, 5.0]


## Wins the part as PartOffers does: RunState first, then the signal.
func _win(id: StringName) -> void:
	RunState.win_part(id)
	offers.part_won.emit(CopterBook.book().part(id), Vector3.ZERO)


## How far the elf walks in a second with D held, from a standstill, carrying a
## packed lamp if [param carrying].
func _walk(carrying := false) -> float:
	elf.global_position = ELF_AT
	if carrying:
		elf._pick_up(_package())
	await wait_frames(5)
	var from := elf.global_position
	_key(KEY_D, true)
	await wait_seconds(1.0)
	var walked := flat(elf.global_position - from).length()
	_key(KEY_D, false)
	await wait_seconds(0.5)
	if carrying:
		elf.carried_package().free()
	return walked


## How far ahead the elf's throw lands (m).
func _throw() -> float:
	elf.global_position = ELF_AT
	var package := _package()
	elf._pick_up(package)
	await wait_frames(5)
	landed_at = Vector3.INF
	package.landed.connect(func(at: Vector3, _collider: Object) -> void: landed_at = at, CONNECT_ONE_SHOT)
	var from := elf.global_position
	_key(KEY_F, true)
	await wait_frames(2)
	_key(KEY_F, false)
	await until(func() -> bool: return landed_at != Vector3.INF, 3.0)
	if is_instance_valid(package):
		package.free()
	return flat(landed_at - from).length()


func _package() -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = load(LAMP) as DeliveryItem
	package.packed = true
	return package


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _add_elf(at: Vector3) -> Elf:
	return add_scene(ELF_SCENE, at, world) as Elf


func _add_spawner() -> void:
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = 4321
	spawner.wave_times = PackedFloat32Array([0.0])
	spawner.wave_sizes = PackedInt32Array([1])
	spawner.items = [load(LAMP) as DeliveryItem]
	spawner.stay_time = STAY
	world.add_child(spawner)


## A fresh world, in place of the last one. RunBoosts comes first, before anything
## it needs; with [param with_run] it comes after them all, just before a Run.
func _build(with_run := false) -> void:
	if is_instance_valid(world):
		world.free()
	world = make_world()
	boosts = RunBoosts.new()
	if not with_run:
		world.add_child(boosts)
	world.add_child((load(HOME_SCENE) as PackedScene).instantiate())
	offers = PartOffers.new()
	world.add_child(offers)
	_add_spawner()
	elf = _add_elf(ELF_AT)
	other = (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	other.player_index = 2
	other.position = OTHER_AT
	other.walk_speed = _other_values()[0]
	other.carry_speed_scale = _other_values()[1]
	other.free_throw_distance = _other_values()[2]
	world.add_child(other)
	if with_run:
		world.add_child(boosts)
		var board_run := Run.new()
		board_run.plan = RunPlan.new()
		board_run.plan.days.append(DayPlan.new())
		world.add_child(board_run)
	await wait_frames(3)
