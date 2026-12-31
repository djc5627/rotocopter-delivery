extends GameTest
## The engine's two versions, as RunBoosts gives them to every elf. Carry six: six boxes or
## items in the arms from the ground, a bin or a net, and no seventh; all set down apart, put
## on a shelf, handed over, thrown or knocked loose; held in two piles, with all six in the
## bubble in two rows. Travel light: faster than walking with one thing or none, a big box
## too, and as ever with two; never past fastest_speed. Both count from part_won, from
## PartOffers and PartCrates alike, and for an elf who joins later; applying twice changes
## nothing. A part won in a version gives none of the old boosts; one won without still does.
##
## A bare world: the elf at the origin facing -Z, driven with touch_grab and touch_use.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const BIN_SCENE := "res://entities/post_office/item_bin.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const FISHING_SCENE := "res://world/props/fishing_spot/fishing_spot.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const COPTER_SCENE := "res://entities/copter/copter.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const LOG := preload("res://data/items/log.tres")
const PARKED := Vector3(20, 0, 20)
const AHEAD := Vector3(0, 0, -1.0)
const ENGINE := &"engine"
const PROPELLER := &"propeller"

var world: Node3D
var boosts: RunBoosts
var elf: Elf


func run() -> void:
	await _six_off_the_ground(true)
	await _six_off_the_ground(false)
	await _six_from_a_bin()
	await _six_from_a_net()
	await _set_down_by_a_wall()
	await _six_on_a_shelf()
	await _six_to_a_customer()
	await _six_thrown()
	await _six_knocked_loose()
	await _two_piles()
	await _six_in_the_bubble()
	await _light_speed()
	await _light_walks_faster()
	await _never_too_fast()
	await _twice()
	await _no_old_boosts()
	await _flags()
	await _joining()
	await _both_say_so()
	await _from_part_crates()
	world.free()
	RunState.reset()


## Seven in reach: one press takes six, and the next sets them down.
func _six_off_the_ground(boxes: bool) -> void:
	var kind := "boxes" if boxes else "items"
	await _build()
	var own := elf.stack_size
	check("%s: without the part there's room for fewer" % kind, own < boosts.six_stack_size, str(own))
	for i in 7:
		_thing(LOG, boxes, AHEAD.rotated(Vector3.UP, TAU * i / 7.0))
	await wait_frames(2)
	await _press()
	check("%s: without the part a press takes as many as ever" % kind, elf.carried_packages().size() == own,
			"%d in the arms" % elf.carried_packages().size())
	await _press()
	_win(ENGINE, &"six")
	await _press()
	check("%s: with it a sixth is taken, and a seventh isn't" % kind, elf.carried_packages().size() == 6
			and boosts.six_stack_size == 6, "%d in the arms" % elf.carried_packages().size())
	check("%s: nor could it be" % kind, not elf.can_stack(_thing(LOG, boxes)) and not elf.can_stack_item())
	check("%s: six are as slow as one" % kind, is_equal_approx(elf.top_speed(), elf.walk_speed * elf.carry_speed_scale),
			"%.2f m/s" % elf.top_speed())
	# On open ground, away from the seventh.
	elf.global_position = Vector3(-15, 0, 0)
	await wait_frames(2)
	await _set_down_and_up("%s, in the open" % kind)


## The six in the arms are set down apart, and the next press takes them all up again.
func _set_down_and_up(label: String) -> void:
	var stack := elf.carried_packages()
	var apart := elf.box_set_down_spacing if stack[0].is_sealed() else elf.set_down_spacing
	await _press()
	check("%s: all six are set down" % label, not elf.is_carrying() and stack.size() == 6 and stack.all(_lies))
	await wait_seconds(0.3)
	check("%s: they lie apart" % label, _nearest(stack) > apart - 0.05, "%.2f m" % _nearest(stack))
	await _press()
	check("%s: the next press takes all six up again" % label, elf.carried_packages().size() == 6,
			"%d in the arms" % elf.carried_packages().size())


func _six_from_a_bin() -> void:
	await _build([&"six"])
	var bin := (load(BIN_SCENE) as PackedScene).instantiate() as ItemBin
	bin.item = LAMP
	bin.stored = true
	bin.start_stock = 8
	bin.position = AHEAD
	world.add_child(bin)
	await wait_frames(2)
	for i in 6:
		await _press()
	check("a bin: six presses take six", elf.carried_packages().size() == 6 and bin.stock() == 2,
			"%d in the arms, %d left" % [elf.carried_packages().size(), bin.stock()])


## With two in the arms, a net of five: four come, one stays.
func _six_from_a_net() -> void:
	await _build([&"six"])
	var spot := (load(FISHING_SCENE) as PackedScene).instantiate() as FishingSpot
	spot.net_size = 5
	spot.position = AHEAD
	world.add_child(spot)
	await wait_frames(2)
	spot._state = FishingSpot.State.OUT
	for i in 5:
		spot._swim_in(1.0)
	for i in 2:
		elf._pick_up(_thing(LOG, false))
	spot.pull_in(elf)
	check("a net: as many fish as fit six come in", elf.carried_packages().size() == 6 and spot._count == 1,
			"%d in the arms, %d left" % [elf.carried_packages().size(), spot._count])


func _set_down_by_a_wall() -> void:
	await _build([&"six"])
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(8, 2, 0.4)
	wall.add_child(shape)
	wall.position = Vector3(0, 1, -0.9)
	world.add_child(wall)
	var stack := await _give(6, true)
	await _press()
	check("by a wall: all six are set down on the elf's side", not elf.is_carrying() and stack.all(func(each: Package) -> bool:
			return _lies(each) and each.global_position.z > -0.7))
	await wait_seconds(0.3)
	check("by a wall: they lie apart", _nearest(stack) > elf.box_set_down_spacing - 0.05, "%.2f m" % _nearest(stack))


func _six_on_a_shelf() -> void:
	await _build([&"six"])
	var shelf := (load(COUNTER_SCENE) as PackedScene).instantiate() as PackageCounter
	shelf.slot_count = 5
	shelf.slot_spacing = 0.9
	shelf.position = AHEAD
	world.add_child(shelf)
	var stack := await _give(6, true)
	await _press()
	check("a shelf of five takes five, and the bottom one stays", elf.carried_packages() == stack.slice(0, 1)
			and shelf.things().all(func(each: Package) -> bool: return stack.has(each)), str(shelf.things()))


## Theirs is the third of six.
func _six_to_a_customer() -> void:
	await _build([&"six"])
	var stack := await _give_one_other()
	var customer := (load(CHARACTER_SCENE) as PackedScene).instantiate() as Character
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.wanted_item = LAMP
	customer.position = AHEAD * 1.6
	world.add_child(customer)
	await wait_seconds(0.2)
	await _press()
	stack.remove_at(2)
	check("a customer gets theirs out of six, and five stay in order", customer.carried_package() != null
			and customer.carried_package().item == LAMP and elf.carried_packages() == stack,
			"%d in the arms" % elf.carried_packages().size())


func _six_thrown() -> void:
	await _build([&"six"])
	var stack := await _give_one_other()
	var customer := (load(CHARACTER_SCENE) as PackedScene).instantiate() as Character
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.wanted_item = LAMP
	customer.position = AHEAD * (elf.hand_over_range + 1.0)
	world.add_child(customer)
	await wait_seconds(0.2)
	var thrown: Array[Package] = []
	elf.package_thrown.connect(func(package: Package, _target: Dictionary) -> void: thrown.append(package))
	await _press_use()
	check("of six, theirs is thrown at a customer in front", thrown.size() == 1 and thrown[0] == stack[2]
			and elf.carried_packages().size() == 5, str(thrown))
	customer.free()
	await _press_use()
	check("and with nobody there the top one", thrown.back() == stack[5], str(thrown))


func _six_knocked_loose() -> void:
	for down: bool in [false, true]:
		await _build([&"six"])
		var stack := await _give(6, true)
		elf.hearts().hit(elf.hearts().max_hearts if down else 1, Vector3.RIGHT)
		await wait_seconds(1.5)
		var label := "a knock-out" if down else "a hit"
		check("%s: all six lie loose, none lost" % label, not elf.is_carrying() and stack.all(_lies))
		check("%s: not on each other" % label, _nearest(stack) > 0.6, "%.2f m apart" % _nearest(stack))


## Up to three stand in one pile at the hands. From four on there are two, side by side, and the
## last one is as high as any.
func _two_piles() -> void:
	await _build([&"six"])
	for count in range(1, 7):
		elf._pick_up(_thing(LOG, true))
		await wait_frames(2)
		var stack := elf.carried_packages()
		var left := stack.filter(func(each: Package) -> bool: return each.position.x < -0.2)
		var right := stack.filter(func(each: Package) -> bool: return each.position.x > 0.2)
		if count <= elf.max_pile_height:
			check("%d in one pile" % count, left.is_empty() and right.is_empty() and elf.tops_of_load() == stack.slice(-1))
			continue
		check("%d in two piles" % count, left.size() == ceili(count / 2.0) and right.size() == floori(count / 2.0)
				and elf.tops_of_load().front() == left.back() and elf.tops_of_load().back() == right.back(),
				"%d and %d" % [left.size(), right.size()])
		check("%d: the last one is in the top row" % count, stack.all(func(each: Package) -> bool:
				return each.position.y < stack.back().position.y + 0.05))
		check("%d: the piles don't touch" % count,
				right[0].position.x - left[0].position.x >= stack[0].box_size().x + elf.pile_gap - 0.001)
		check("%d: the hands are at their sides" % count, is_equal_approx(elf._load_reach,
				right[0].position.x + stack[0].box_size().x * 0.5), "%.2f" % elf._load_reach)


func _six_in_the_bubble() -> void:
	await _build([&"six"])
	var camera := Camera3D.new()
	camera.position = Vector3(0, 12, 8)
	camera.rotation_degrees.x = -55.0
	world.add_child(camera)
	camera.make_current()
	var overlay := BoxBubbles.new()
	world.add_child(overlay)
	await _give(3, true)
	var three := overlay.bubble_for(elf.carried_package()).rect().size
	check("three are in one row", is_equal_approx(three.y, overlay.bubble_size + overlay.border_width * 2.0), str(three))
	await _give_more(3)
	var bubble := overlay.bubble_for(elf.carried_package())
	check("the bubble over six shows all six", bubble != null and bubble.pictures.size() == 6
			and overlay.bubbles().size() == 1)
	var six := bubble.rect().size
	check("in two rows, no wider than three", is_equal_approx(six.x, three.x)
			and is_equal_approx(six.y, three.y + overlay.row_spacing), "%s, three %s" % [six, three])
	for turn in 4:
		elf.rotation.y = turn * PI * 0.5
		await wait_frames(3)
		var over := INF
		for top in elf.tops_of_load():
			over = minf(over, camera.unproject_position(top.global_position + Vector3.UP * top.box_size().y * 0.5).y)
		check("clear of both piles, facing %d°" % (turn * 90), bubble.rect().end.y < over,
				"bottom %.1f, piles %.1f" % [bubble.rect().end.y, over])


func _light_speed() -> void:
	await _build()
	var walk := elf.walk_speed
	for part: bool in [false, true]:
		if part:
			_win(ENGINE, &"light")
		var label := "with the part" if part else "without"
		var one := walk * (elf.light_speed_scale if part else elf.carry_speed_scale)
		_drop()
		_speed_is("%s, nothing" % label, walk * (elf.light_speed_scale if part else 1.0))
		for boxes: bool in [true, false]:
			_drop()
			elf._pick_up(_thing(LOG, boxes))
			_speed_is("%s, one (box: %s)" % [label, boxes], one)
			elf._pick_up(_thing(LOG, boxes))
			_speed_is("%s, two (box: %s)" % [label, boxes], walk * elf.carry_speed_scale)
		_drop()
		elf._pick_up(_thing(make_big_item(), true))
		check("setup: a big box", elf.is_carrying_big())
		_speed_is("%s, a big box" % label, walk * (elf.light_speed_scale if part else elf.big_carry_speed_scale))
	check("walk_speed is as it was", elf.walk_speed == walk)
	check("light is faster than walking", elf.light_speed_scale > 1.0)


## For real, and it gets there and stops as quickly as at a walk.
func _light_walks_faster() -> void:
	await _build([&"light"])
	elf.touch_move = Vector2.RIGHT
	var frames := ceili(elf.walk_speed / elf.acceleration * FPS) + 1
	await wait_frames(frames)
	var speed := flat(elf.velocity).length()
	check("up to its speed as soon as a walk is", is_equal_approx(speed, elf.walk_speed * elf.light_speed_scale),
			"%.2f m/s" % speed)
	var from := elf.global_position
	await wait_seconds(0.5)
	var went := flat(elf.global_position - from).length() / 0.5
	check("it goes that fast", absf(went - elf.top_speed()) < 0.1, "%.2f m/s" % went)
	elf.touch_move = Vector2.ZERO
	await wait_frames(frames)
	check("and stops as soon", flat(elf.velocity).length() < 0.01, "%.2f m/s" % flat(elf.velocity).length())


func _never_too_fast() -> void:
	await _build([&"light"])
	elf.walk_speed = elf.fastest_speed / elf.light_speed_scale + 0.5
	_speed_is("never past fastest_speed", elf.fastest_speed)


func _twice() -> void:
	for version: StringName in [&"six", &"light"]:
		await _build([version])
		var once := _values(elf)
		boosts.apply()
		boosts.apply()
		check("%s: applying it again changes nothing" % version, _values(elf) == once, "%s, was %s" % [_values(elf), once])
	# A new run on the same elf.
	RunState.start_new_run(1)
	boosts.apply()
	check("without the part it's as its scene has it", _values(elf) == _own_values(), str(_values(elf)))


func _no_old_boosts() -> void:
	await _build()
	RunState.parts[ENGINE] = RunState.PART_SCRAP
	boosts.apply()
	check("setup: a scrap engine helps the old way", elf.carry_speed_scale > _own_values()[1], str(_values(elf)))
	_win(ENGINE, &"light")
	check("with a version the old boost is gone", elf.carry_speed_scale == _own_values()[1], str(_values(elf)))
	_win(PROPELLER, &"lob")
	check("a propeller with a version throws no further", elf.free_throw_distance == _own_values()[2], str(_values(elf)))
	_win(ENGINE)
	_win(PROPELLER)
	check("without versions both still help", elf.carry_speed_scale > _own_values()[1]
			and elf.free_throw_distance > _own_values()[2] and not elf.runs_light and not elf.can_lob, str(_values(elf)))


func _flags() -> void:
	for version: StringName in [&"six", &"light", &"lob", &"wind"]:
		await _build()
		_win(ENGINE if version in [&"six", &"light"] else PROPELLER, version)
		check("%s turns on only its own" % version, [elf.stack_size > _own_values()[3], elf.runs_light, elf.can_lob, elf.winds_up]
				== [version == &"six", version == &"light", version == &"lob", version == &"wind"], str(_values(elf)))


func _joining() -> void:
	await _build()
	var other := (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	other.stack_size = 2
	other.position = PARKED
	world.add_child(other)
	await wait_frames(3)
	check("one who joins before it's won has their own", other.stack_size == 2)
	_win(ENGINE, &"six")
	check("then both have six", elf.stack_size == 6 and other.stack_size == 6)
	var late := add_scene(ELF_SCENE, PARKED + Vector3(3, 0, 0), world) as Elf
	await wait_frames(3)
	check("one who joins later has six too", late.stack_size == 6, str(late.stack_size))
	RunState.versions[ENGINE] = &"light"
	boosts.apply()
	check("each goes back to their own", other.stack_size == 2 and late.stack_size == _own_values()[3]
			and other.runs_light and late.runs_light, "%d and %d" % [other.stack_size, late.stack_size])


## PartOffers and PartCrates on one board, whichever comes first, and after RunBoosts.
func _both_say_so() -> void:
	for crates_first: bool in [false, true]:
		await _build()
		var offers := PartOffers.new()
		var crates := PartCrates.new()
		for node: Node in ([crates, offers] if crates_first else [offers, crates]):
			world.add_child(node)
			await wait_frames(3)
		var label := "crates first" if crates_first else "offers first"
		var engine := CopterBook.book().part(ENGINE)
		RunState.win_part(ENGINE, &"six")
		await wait_frames(3)
		check("%s: not before part_won" % label, elf.stack_size < 6, str(elf.stack_size))
		crates.part_won.emit(engine, engine.version(&"six"))
		check("%s: PartCrates' counts" % label, elf.stack_size == 6, str(elf.stack_size))
		RunState.win_part(ENGINE, &"light")
		offers.part_won.emit(engine, Vector3.ZERO)
		check("%s: PartOffers' counts" % label, elf.runs_light and elf.stack_size < 6, str(_values(elf)))


## A crate filled for real: the ability comes with the slam.
func _from_part_crates() -> void:
	await _build()
	var spawner := CustomerSpawner.new()
	spawner.auto_start = false
	spawner.wave_times = PackedFloat32Array([0.0, 60.0])
	spawner.wave_sizes = PackedInt32Array([0, 1])
	add_scene(COPTER_SCENE, Vector3(3, 0, 9), world)
	var crates := PartCrates.new()
	world.add_child(crates)
	world.add_child(spawner)
	spawner.start()
	await until(func() -> bool: return crates.crates().size() == 2 and crates.crates()[0].is_open(), 6.0)
	if crates.crates().is_empty():
		check("the crates came", false)
		return
	var before := _values(elf)
	var crate := crates.crates()[0]
	while crate.is_open():
		crate.take(_thing(crate.item, true))
	await until(func() -> bool: return crates.show_elapsed() >= crates.slam_time - 0.1, 5.0)
	check("a full crate: nothing before the slam", RunState.has_version(crates.won_version().id)
			and _values(elf) == before, str(_values(elf)))
	await until(func() -> bool: return crates.show_elapsed() >= crates.slam_time + 0.05, 5.0)
	check("and the ability at it", _values(elf) != before, "%s: %s" % [crates.won_version().id, _values(elf)])


func _speed_is(label: String, wanted: float) -> void:
	check(label, is_equal_approx(elf.top_speed(), wanted), "%.2f m/s, want %.2f" % [elf.top_speed(), wanted])


## What RunBoosts may change on [param of].
func _values(of: Elf) -> Array:
	return [of.walk_speed, of.carry_speed_scale, of.free_throw_distance, of.stack_size, of.runs_light, of.can_lob, of.winds_up]


## The same, as the elf's scene has it.
func _own_values() -> Array:
	var scene_elf := (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	var own := _values(scene_elf)
	scene_elf.free()
	return own


## Wins the part for the run and has RunBoosts see it.
func _win(id: StringName, version: StringName = &"") -> void:
	RunState.win_part(id, version)
	boosts.apply()


## [param count] things in the arms, the bottom one first.
func _give(count: int, boxes: bool) -> Array[Package]:
	for i in count:
		elf._pick_up(_thing(LOG, boxes))
	await wait_frames(3)
	return elf.carried_packages()


func _give_more(count: int) -> void:
	await _give(count, true)


## Six boxes, of which only the third from the bottom is a lamp.
func _give_one_other() -> Array[Package]:
	for i in 6:
		elf._pick_up(_thing(LAMP if i == 2 else LOG, true))
	await wait_frames(3)
	return elf.carried_packages()


func _drop() -> void:
	for each in elf.carried_packages():
		each.free()


func _lies(each: Package) -> bool:
	return is_instance_valid(each) and not each.in_arms and each.loose_time() >= 0.0 and each.global_position.y < 0.6


## The least distance between any two of [param things] (m, flat).
func _nearest(things: Array[Package]) -> float:
	var nearest := INF
	for i in things.size():
		for k in i:
			nearest = minf(nearest, flat(things[i].global_position - things[k].global_position).length())
	return nearest


func _press() -> void:
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(2)
	await after_grab()


func _press_use() -> void:
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	await wait_frames(2)


## A sealed box of [param item], or a loose one, lying at [param at].
func _thing(item: DeliveryItem, box: bool, at := PARKED) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = item
	package.packed = box
	package.lifetime = 0.0
	package.position = at + Vector3.UP * 0.3
	world.add_child(package)
	package.release()
	return package


## A fresh world with a new run that has won [param versions] of the engine: RunBoosts, and an
## elf at the origin facing -Z.
func _build(versions: Array[StringName] = []) -> void:
	if is_instance_valid(world):
		world.free()
	RunState.start_new_run(1)
	for version in versions:
		RunState.win_part(ENGINE, version)
	world = make_world()
	boosts = RunBoosts.new()
	world.add_child(boosts)
	elf = add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	await wait_frames(3)
