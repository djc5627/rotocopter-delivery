extends GameTest
## Being wound up by a hand-over, with the part "Wind up" (ElfWound). Only the elf who gave a
## box by hand is: to a customer, to a whole household once, into a crate or in a mailbox. A
## throw winds nobody, nor does a box that hops into a crate off the ground, the press before
## the part works, or having the part. Another hand-over starts the time again and never adds
## to it. Meanwhile it walks faster whatever it holds, up to fastest_speed; packing, harvesting
## and hauling take half the time, each elf adding their own share, and a tree half the hits on
## the same beat, but the bell as long as ever. It ends with the time, when it's knocked out
## and with the part, and not with a hit. The key comes, turns slower and slower, and goes.
##
## A bare world, made anew for each case: the elf at the origin facing -Z and a second one far
## off, driven with touch_grab and touch_use, with the part given by RunBoosts.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const CRATE_SCENE := "res://entities/copter/part_crate.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const BELL_SCENE := "res://entities/post_office/day_bell.tscn"
const PATCH_SCENE := "res://world/props/spore_patch/spore_patch.tscn"
const FISHING_SCENE := "res://world/props/fishing_spot/fishing_spot.tscn"
const TREE_SCENE := "res://world/props/tree/choppable_tree.tscn"
const SIX := preload("res://data/copter/versions/six.tres")
const LAMP := preload("res://data/items/lamp.tres")
const BOWL := preload("res://data/items/fishbowl.tres")
const JAR := preload("res://data/items/spore_jar.tres")
const PARKED := Vector3(20, 0, 20)
const AHEAD := Vector3(0, 0, -1.0)
const FRAME := 1.0 / FPS

var world: Node3D
var boosts: RunBoosts
var elf: Elf
var other: Elf


func run() -> void:
	await _who_handed_over()
	await _a_household_once()
	await _starts_again()
	await _a_crate()
	await _a_mailbox()
	await _not_thrown()
	await _not_off_the_ground()
	await _without_the_part()
	await _runs_out()
	await _knocked_out()
	await _hit()
	await _part_goes()
	await _speed()
	await _walks_faster()
	await _packing()
	await _packing_together()
	await _ringing()
	await _harvesting()
	await _hauling()
	await _chopping()
	await _old_tree()
	await _key()
	world.free()
	RunState.reset()


func _who_handed_over() -> void:
	await _build()
	check("setup: the part is on for both, and winds nobody by itself", elf.winds_up and other.winds_up
			and not elf.wound().is_wound() and not other.wound().is_wound())
	var customer := _customer(LAMP, AHEAD)
	await _give(elf, [LAMP])
	await _give(other, [LAMP])
	Sfx.reset()
	await _press_grab()
	check("a hand-over winds up the elf, for all of wound_time", customer.carried_package() != null
			and _is_just_wound(), "%.2f s" % elf.wound().time_left())
	check("and nobody else", not other.wound().is_wound() and other.wound().share() == 0.0
			and other.wound().speed_scale() == 1.0 and other.wound().work_scale() == 1.0)
	check("with a sound", Sfx.play_count(&"umbrella_flip") == 1)


func _a_household_once() -> void:
	await _build()
	var both := Household.new()
	for i in 2:
		var customer := _customer([LAMP, BOWL][i], AHEAD * 1.3 + Vector3.RIGHT * (i - 0.5))
		customer.household = both
		both.customers.append(customer)
	await _give(elf, [LAMP, BOWL])
	Sfx.reset()
	await _press_grab()
	check("setup: one press gives both of them theirs", not elf.is_carrying() and both.waiting().is_empty())
	check("two boxes in one press wind it up once", _is_just_wound() and Sfx.play_count(&"umbrella_flip") == 1,
			"%.2f s" % elf.wound().time_left())


func _starts_again() -> void:
	await _build()
	_customer(LAMP, AHEAD)
	await _give(elf, [BOWL, LAMP])
	await _press_grab()
	await wait_seconds(elf.wound().wound_time * 0.5)
	check("halfway, half is left", absf(elf.wound().share() - 0.5) < 0.02, "%.2f" % elf.wound().share())
	_customer(BOWL, Vector3(0, 0, -1.4))
	await wait_frames(2)
	await _press_grab()
	check("a second hand-over starts the time again, and doesn't add", not elf.is_carrying() and _is_just_wound(),
			"%.2f s" % elf.wound().time_left())


func _a_crate() -> void:
	await _build()
	var crate := await _crate(BOWL, 3)
	await _give(elf, [JAR])
	await _press_grab()
	check("a crate that needs none of it winds nobody", crate.count_in() == 0 and not elf.wound().is_wound())
	await _give(elf, [BOWL, BOWL])
	await _press_grab()
	check("boxes put in a crate wind it up", crate.count_in() == 2 and _is_just_wound(),
			"%d in, %.2f s" % [crate.count_in(), elf.wound().time_left()])


func _a_mailbox() -> void:
	await _build()
	var home := (load(HOME_SCENE) as PackedScene).instantiate() as Home
	home.yard_depth = 4.0
	home.position = Vector3(-10, 0, 0)
	world.add_child(home)
	await wait_frames(2)
	home.customer = _customer(BOWL, home.customer_spot().origin)
	elf.global_position = flat(home.get_mailbox().global_position) + Vector3(0, 0, 0.8)
	await _give(elf, [BOWL])
	elf.touch_grab = true
	await wait_seconds(elf.mailbox_hold_time * 0.5)
	check("a hold at a mailbox doesn't wind it up yet", elf.hand_over_progress() > 0.0 and not elf.wound().is_wound())
	await until(func() -> bool: return not elf.is_carrying(), elf.mailbox_hold_time)
	elf.touch_grab = false
	await wait_frames(1)
	check("a post does", not elf.is_carrying() and _is_just_wound(), "%.2f s" % elf.wound().time_left())


func _not_thrown() -> void:
	await _build()
	var customer := _customer(LAMP, Vector3(0, 0, -elf.free_throw_distance))
	await _give(elf, [LAMP])
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	var caught := await until(func() -> bool: return customer.carried_package() != null, 3.0)
	await wait_frames(2)
	check("a throw that's caught winds nobody", caught and not elf.wound().is_wound() and not other.wound().is_wound())


## Set down ahead, near a crate to the side, which the press isn't for.
func _not_off_the_ground() -> void:
	await _build()
	var crate := await _crate(BOWL, 2, Vector3(1.2, 0, -0.3))
	await _give(elf, [BOWL])
	check("setup: Grab isn't for the crate", not elf.hand_over().has_target())
	await _press_grab()
	var went_in := await until(func() -> bool: return crate.count_in() == 1, 3.0)
	await wait_frames(2)
	check("a box that hops into a crate winds nobody", went_in and not elf.wound().is_wound())


func _without_the_part() -> void:
	await _build(false)
	_customer(LAMP, AHEAD)
	await _give(elf, [LAMP])
	Sfx.reset()
	await _press_grab()
	check("without the part a hand-over does nothing", not elf.is_carrying() and not elf.wound().is_wound()
			and elf.wound().time_left() == 0.0 and elf.wound().key() == null and Sfx.play_count(&"umbrella_flip") == 0
			and is_equal_approx(elf.top_speed(), elf.walk_speed) and elf.wound().work_scale() == 1.0)
	_win_wind()
	await wait_frames(3)
	check("and one just before it's on doesn't count later", elf.winds_up and not elf.wound().is_wound())


func _runs_out() -> void:
	await _build()
	await _wind()
	await wait_seconds(elf.wound().wound_time - 0.1)
	check("just before the time is up it's still wound", elf.wound().is_wound() and elf.wound().work_scale() > 1.0)
	await wait_seconds(0.15)
	check("then it's as slow as ever", not elf.wound().is_wound() and is_equal_approx(elf.top_speed(), elf.walk_speed)
			and elf.wound().work_scale() == 1.0, "%.2f s" % elf.wound().time_left())


func _knocked_out() -> void:
	await _build()
	elf.hearts().respawn_time = 2.0
	await _wind()
	elf.hearts().hit(elf.hearts().max_hearts, Vector3.BACK)
	check("knocked out: it's over", elf.hearts().is_knocked_out() and not elf.wound().is_wound())
	elf.wound().wind()
	check("and nothing winds it up lying there", not elf.wound().is_wound())
	await wait_seconds(elf.wound().gone_time + 0.1)
	check("and the key is gone", elf.wound().key() == null and elf.visual().visible)
	await until(func() -> bool: return not elf.hearts().is_knocked_out(), 3.0)
	await wait_frames(2)
	check("back on its feet it isn't wound", not elf.hearts().is_knocked_out() and not elf.wound().is_wound())


func _hit() -> void:
	await _build()
	await _wind()
	var counted := elf.hearts().hit(1, Vector3.BACK)
	await wait_frames(5)
	check("a hit that leaves it standing doesn't end it", counted and elf.hearts().count() == elf.hearts().max_hearts - 1
			and elf.wound().share() > 0.9, "%.2f" % elf.wound().share())


func _part_goes() -> void:
	await _build()
	await _wind()
	elf.winds_up = false
	check("without the part it's over at once", not elf.wound().is_wound() and elf.wound().speed_scale() == 1.0)
	await wait_frames(2)
	elf.winds_up = true
	check("and doesn't go on when it's back", not elf.wound().is_wound())


## Each load, with and without Travel light.
func _speed() -> void:
	await _build()
	var capped := 0
	for light: bool in [false, true]:
		elf.runs_light = light
		for count in 4:
			for each in elf.carried_packages():
				each.free()
			var items: Array[DeliveryItem] = []
			items.resize(count)
			items.fill(LAMP)
			await _give(elf, items)
			elf.wound().stop()
			var usual := elf.top_speed()
			elf.wound().wind()
			var wanted := usual * elf.wound().wound_speed_scale
			capped += int(wanted > elf.fastest_speed)
			check("%d in the arms%s: faster, up to fastest_speed" % [count, ", light" if light else ""],
					is_equal_approx(elf.top_speed(), minf(wanted, elf.fastest_speed)) and elf.top_speed() > usual,
					"%.2f m/s, from %.2f" % [elf.top_speed(), usual])
	check("setup: only running light with none and with one is held back", capped == 2, "%d are" % capped)


func _walks_faster() -> void:
	await _build()
	elf.runs_light = true
	await _wind()
	elf.touch_move = Vector2.RIGHT
	await wait_seconds(0.5)
	var from := elf.global_position
	await wait_seconds(0.5)
	var speed := flat(elf.global_position - from).length() / 0.5
	check("it does walk as fast as that, and no faster", absf(speed - elf.fastest_speed) < 0.05, "%.2f m/s" % speed)


func _packing() -> void:
	var took := {}
	for wound: bool in [false, true]:
		await _build()
		var table := await _table()
		if wound:
			await _wind()
		took[wound] = await _hold_until(table.thing_at(0).is_sealed, table.seal_time * 1.5)
		check("setup: unwound it takes seal_time", wound or absf(took[wound] - table.seal_time) < 0.05, "%.2f s" % took[wound])
	_check_half("packing", took)


## A wound one and one that isn't: three shares.
func _packing_together() -> void:
	await _build()
	var table := await _table()
	other.global_position = AHEAD * 2.0
	other.rotation.y = PI
	await wait_frames(2)
	await _wind()
	other.touch_use = true
	var took := await _hold_until(table.thing_at(0).is_sealed, table.seal_time * 1.5)
	var needs := table.seal_time / (1.0 + elf.wound().wound_work_scale)
	check("with another elf each adds their own share", absf(took - needs) < 0.05, "%.2f s, for %.2f" % [took, needs])


func _ringing() -> void:
	await _build()
	var bell := add_scene(BELL_SCENE, AHEAD, world) as DayBell
	bell.left = 0
	var rung := [false]
	bell.rung.connect(func() -> void: rung[0] = true)
	await wait_frames(2)
	await _wind()
	var took := await _hold_until(func() -> bool: return rung[0], bell.ring_time * 2.0)
	check("the bell takes as long as ever", rung[0] and absf(took - bell.ring_time) < 0.05,
			"%.2f s, for %.2f" % [took, bell.ring_time])


func _harvesting() -> void:
	var took := {}
	for wound: bool in [false, true]:
		await _build()
		var patch := add_scene(PATCH_SCENE, AHEAD, world) as ItemBin
		patch.regrow_time = 100.0
		await wait_frames(2)
		if wound:
			await _wind()
		took[wound] = await _hold_until(func() -> bool: return patch.stock() < patch.max_stock, patch.harvest_time * 1.5)
	_check_half("harvesting", took)


func _hauling() -> void:
	var took := {}
	for wound: bool in [false, true]:
		await _build()
		var spot := add_scene(FISHING_SCENE, AHEAD, world) as FishingSpot
		await wait_frames(2)
		if wound:
			await _wind()
		took[wound] = await _hold_until(func() -> bool: return spot.count() == 1, spot.haul_time * 1.5)
	_check_half("hauling the net", took)


## A whole tree by holding, and on the beat with only strong hits.
func _chopping() -> void:
	for strong: bool in [false, true]:
		var hits := {}
		for wound: bool in [false, true]:
			await _build()
			var tree := add_scene(TREE_SCENE, AHEAD * 1.1, world) as ChoppableTree
			var chop := elf.chop()
			# Quicker than the game's, for a short test.
			chop.beat_time = 0.5
			var whacks := tree.hits_per_log * tree.logs_per_tree
			await wait_frames(2)
			if wound:
				# Longer than a whole tree takes.
				elf.wound().wound_time = 60.0
				await _wind()
			var beat := chop.dial_time()
			Sfx.reset()
			var landed := 0
			if strong:
				# As a press in the slice would.
				chop._tree = tree
				while tree.is_choppable() and landed < whacks:
					chop._hit(chop.strong_hits, Vector3.ZERO)
					landed += 1
			else:
				elf.touch_use = true
				var work := _work(tree)
				var frames := 0
				while tree.is_choppable() and frames < whacks * (beat + 0.1) * FPS:
					await wait_frames(1)
					frames += 1
					if _work(tree) != work:
						work = _work(tree)
						landed += 1
				elf.touch_use = false
				var needs := (landed - 1) * beat
				check("holding%s: the dial keeps its beat" % (", wound" if wound else ""),
						absf(frames * FRAME - needs) < 0.1 + landed * FRAME, "%.2f s, for %.2f" % [frames * FRAME, needs])
				check("holding%s: a normal hit doesn't sound strong" % (", wound" if wound else ""),
						Sfx.play_count(&"whack") == landed and Sfx.play_count(&"whack_strong") == 0)
			hits[wound] = landed
			check("%s hits%s: it's felled, with every log" % ["strong" if strong else "normal", ", wound" if wound else ""],
					not tree.is_choppable() and _loose() == tree.logs_per_tree, "%d logs" % _loose())
		check("%s hits: wound, a tree takes half as many" % ("strong" if strong else "normal"),
				hits[true] * 2 == hits[false], "%d, not %d" % [hits[true], hits[false]])


func _old_tree() -> void:
	await _build()
	var tree := add_scene(TREE_SCENE, AHEAD * 1.1, world) as ChoppableTree
	tree.set_todays_jobs([SideJob.OLD_TREE])
	await wait_frames(2)
	await _wind()
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	check("a hit on the old tree counts double too", tree.old_tree() != null and tree.old_tree().taken() == 2,
			"%d" % tree.hits())


func _key() -> void:
	await _build()
	var wound := elf.wound()
	check("no key before it's wound", wound.key() == null)
	await _wind()
	await wait_seconds(wound.pop_time + 0.05)
	var key := wound.key()
	check("then there's one in its back", key != null and key.is_visible_in_tree() and elf.visual().is_ancestor_of(key)
			and elf.to_local(key.global_position).z > 0.2)
	if key == null:
		return
	check("full size", (key.get_parent() as Node3D).scale.is_equal_approx(Vector3.ONE))
	var early := await _turned(key)
	await wait_seconds(wound.time_left() - 0.4)
	var late := await _turned(key)
	check("it turns, and slower as the time runs out", late > 0.0 and early > late * 2.0,
			"%.2f, then %.2f rad" % [early, late])
	elf.visual().visible = false
	check("it's hidden with the elf", not key.is_visible_in_tree())
	elf.visual().visible = true
	elf.cheer()
	check("and glows with it", key.find_children("*", "MeshInstance3D", true, false).any(func(mesh: MeshInstance3D) -> bool:
			return mesh.mesh != null and mesh.material_overlay != null))
	await wait_seconds(wound.time_left() + wound.gone_time + 0.1)
	check("and it's gone with the time", wound.key() == null and not key.is_visible_in_tree())
	await _wind()
	check("the next time it's the same one", wound.key() == key)


## How far [param key] turns in a tenth of a second (rad).
func _turned(key: Node3D) -> float:
	var before := key.quaternion
	await wait_seconds(0.1)
	return before.angle_to(key.quaternion)


func _check_half(what: String, took: Dictionary) -> void:
	var needs: float = took[false] / elf.wound().wound_work_scale
	check("%s takes half the time" % what, took[true] > 0.0 and absf(took[true] - needs) < 0.05,
			"%.2f s, not %.2f" % [took[true], took[false]])


## Holds Use until [param done], at most [param timeout] seconds. How long it took, or -1.
func _hold_until(done: Callable, timeout: float) -> float:
	elf.touch_use = true
	var frames := 0
	while not done.call() and frames < timeout * FPS:
		await wait_frames(1)
		frames += 1
	var finished: bool = done.call()
	elf.touch_use = false
	other.touch_use = false
	return frames * FRAME if finished else -1.0


## Wound up within the last few frames, with no more than wound_time.
func _is_just_wound() -> bool:
	var left := elf.wound().time_left()
	return left <= elf.wound().wound_time and left > elf.wound().wound_time - 0.1


func _wind() -> void:
	elf.wound().wind()
	await wait_frames(1)
	check("setup: it's wound", elf.wound().is_wound())


## A table ahead with a pile on it.
func _table() -> ItemSlots:
	var table := add_scene(TABLE_SCENE, Vector3(0, 0, -0.9), world) as ItemSlots
	await wait_frames(1)
	put_on(table, 0, [LAMP])
	await wait_frames(2)
	return table


## Whacks' worth [param tree] has taken.
func _work(tree: ChoppableTree) -> int:
	return tree.logs_out() * tree.hits_per_log + tree.hits()


## How many things lie about.
func _loose() -> int:
	return world.find_children("*", "Package", true, false).size()


func _crate(item: DeliveryItem, count: int, at := AHEAD * 1.3) -> PartCrate:
	var crate := (load(CRATE_SCENE) as PackedScene).instantiate() as PartCrate
	crate.setup(SIX, item, count)
	crate.position = at
	crate.drop_time = 0.1
	world.add_child(crate)
	await until(crate.has_landed, 5.0)
	await wait_frames(2)
	return crate


func _customer(item: DeliveryItem, at: Vector3) -> Character:
	var customer := (load(CHARACTER_SCENE) as PackedScene).instantiate() as Character
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.wanted_item = item
	customer.position = at
	world.add_child(customer)
	return customer


## Puts sealed boxes of [param items] in the arms of [param to], the first at the bottom.
func _give(to: Elf, items: Array[DeliveryItem]) -> void:
	for item in items:
		var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
		package.item = item
		package.packed = true
		package.lifetime = 0.0
		package.position = PARKED
		world.add_child(package)
		to._pick_up(package)
	await wait_frames(2)


func _press_grab() -> void:
	await after_grab()
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(1)


func _win_wind() -> void:
	RunState.win_part(&"propeller", &"wind")
	boosts.apply()


## A fresh world and run, with the part or without.
func _build(with_part := true) -> void:
	if is_instance_valid(world):
		world.free()
	Package.seal_fragile = false
	RunState.start_new_run(1)
	world = make_world()
	boosts = RunBoosts.new()
	world.add_child(boosts)
	elf = add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	other = (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	other.player_index = 2
	other.position = Vector3(-15, 0, 10)
	world.add_child(other)
	await wait_frames(2)
	if with_part:
		_win_wind()
	await wait_frames(1)
