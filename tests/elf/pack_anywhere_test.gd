extends GameTest
## Boxing up what's in the arms with the part "Pack anywhere" (ElfPack.start_load). Held for
## aim_after, Use starts it, and it takes what the stump takes (its seal_time, not a shelf's),
## half as long wound up, with the elf standing still and a ring over the load. Three fish
## become three boxes, a fish and a log one recipe box, six things that make nothing together
## six boxes, and nothing is ever half boxed, lost or doubled. Something that makes nothing by
## itself shakes the load instead. A quick press throws as it comes up. Letting go, Grab, a hit,
## a knock-out, the day ending and the like each stop it with the items as they were, and
## holding on never starts anything else. A pile on the stump and a bell come first. It wins over
## aiming, but boxes still aim, or are thrown at once without the part for that. The boxes are
## fragile in a fragile week and can be thrown and handed over. RunBoosts turns it on.
##
## A bare world, made anew for each case, with the elf at the origin facing -Z, driven with
## touch_use, touch_grab and touch_move, and a stump far off.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const SHELF_SCENE := "res://entities/post_office/package_counter.tscn"
const BELL_SCENE := "res://entities/post_office/day_bell.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const BOWL := preload("res://data/items/fishbowl.tres")
const JAR := preload("res://data/items/spore_jar.tres")
const LOG := preload("res://data/items/log.tres")
const PARKED := Vector3(20, 0, 20)
const AHEAD := Vector3(0, 0, -0.9)
## Nobody's default, so it's clear whose is used.
const STUMP_TIME := 0.6


## Ends as a Day does.
class FakeDay extends Node:
	signal day_ended(passed: bool)


var world: Node3D
var elf: Elf
var table: ItemSlots
## Everything thrown: [package, lobbed].
var thrown: Array[Array] = []


func run() -> void:
	Package.seal_fragile = false
	await _what_comes_of_it()
	await _useless()
	await _how_long()
	await _stands_still()
	await _quick_press()
	await _stops()
	await _hit_stack()
	await _pause()
	await _load_changes()
	await _stump_first()
	await _bell_first()
	await _beside_aiming()
	await _without_the_part()
	await _as_any_box()
	await _fragile()
	await _boosts()
	RunState.reset()


## What each armful becomes, and nothing in between.
func _what_comes_of_it() -> void:
	# What's in the arms, the boxes' ids, the names over them.
	var cases: Array[Array] = [
		[[BOWL], [&"fishbowl"], []],
		[[BOWL, BOWL, BOWL], [&"fishbowl", &"fishbowl", &"fishbowl"], []],
		[[BOWL, LOG], [&"fish_stump"], ["Fish Stump!"]],
		[[LOG, BOWL], [&"fish_stump"], ["Fish Stump!"]],
		[[LOG, LOG], [&"firewood", &"firewood"], ["Firewood!"]],
		[[BOWL, LOG, LAMP, BOWL, JAR, JAR],
				[&"fishbowl", &"firewood", &"lamp", &"fishbowl", &"spore_jar", &"spore_jar"], ["Firewood!"]],
	]
	for each in cases:
		await _build()
		elf.stack_size = 6
		var items: Array[DeliveryItem] = []
		items.assign(each[0])
		var label := ", ".join(items.map(func(item: DeliveryItem) -> String: return item.display_name))
		await _give(items)
		var before := elf.carried_packages()
		var broken := 0
		elf.touch_use = true
		for i in ceili((elf.lob().aim_after + STUMP_TIME * 1.5) * FPS):
			await wait_frames(1)
			var now := elf.carried_packages()
			broken += int(now != before and not now.all(func(box: Package) -> bool: return box.is_sealed()))
			if now != before:
				break
		check("%s: never half boxed" % label, broken == 0 and not elf.pack().is_packing_load(), "%d frames" % broken)
		var boxes := elf.carried_packages()
		check("%s: becomes %s" % [label, each[1]], _ids() == each[1]
				and boxes.all(func(box: Package) -> bool: return box.is_sealed() and box.in_arms), str(_ids()))
		check("%s: the names over it" % label, _names() == each[2], str(_names()))
		await wait_seconds(elf.lob().aim_after * 3.0)
		check("%s: nothing lost or doubled" % label, _all_packages().size() == boxes.size()
				and elf.carried_packages() == boxes, "%d about" % _all_packages().size())
		check("%s: full size" % label, boxes.all(func(box: Package) -> bool:
				return (box.get_node(^"Mesh") as Node3D).scale.is_equal_approx(Vector3.ONE)))
		check("%s: holding on does nothing" % label, not elf.lob().is_waiting() and not elf.lob().is_aiming()
				and not elf.pack().is_packing_load())
		elf.touch_use = false
		await wait_frames(3)
		check("%s: nor does letting go" % label, thrown.is_empty() and elf.carried_packages() == boxes)


func _useless() -> void:
	var odd := LOG.duplicate() as DeliveryItem
	odd.id = &"odd"
	check("setup: it makes nothing", RecipeBook.product_of([odd]) == null)
	await _build()
	await _give([BOWL, odd, BOWL])
	var items := elf.carried_packages()
	elf.touch_use = true
	await wait_seconds(elf.lob().aim_after + 0.1)
	check("something useless: the load shakes", items.all(func(item: Package) -> bool:
			return item.is_shaking() and absf((item.get_node(^"Mesh/Item") as Node3D).rotation.z) > 0.001))
	check("and the hold is over at its start", not elf.pack().is_packing_load() and not elf.lob().is_waiting())
	await wait_seconds(STUMP_TIME * 1.5)
	check("it all stays as it was, upright", elf.carried_packages() == items and _all_loose()
			and items.all(func(item: Package) -> bool: return is_zero_approx((item.get_node(^"Mesh/Item") as Node3D).rotation.z)))
	elf.touch_use = false
	await wait_frames(3)
	check("and isn't thrown", thrown.is_empty())


## From when it starts: the stump's time, its time as it is now, half wound up, and its own
## with no stump.
func _how_long() -> void:
	for case: String in ["the stump's time", "a shorter time", "wound up", "no stump"]:
		await _build()
		# Nothing is packed on a shelf.
		var shelf := add_scene(SHELF_SCENE, -PARKED, world) as ItemSlots
		shelf.seal_time = 0.1
		world.move_child(shelf, 0)
		var wanted := STUMP_TIME
		if case == "a shorter time":
			table.seal_time = STUMP_TIME * 0.5
			wanted = table.seal_time
		elif case == "wound up":
			elf.winds_up = true
			elf.wound().wind()
			wanted = STUMP_TIME / elf.wound().wound_work_scale
		elif case == "no stump":
			table.free()
			wanted = elf.pack().load_seal_time
		await _give([BOWL, BOWL])
		await _start()
		var frames := 1
		while elf.pack().is_packing_load() and frames < 200:
			await wait_frames(1)
			frames += 1
		check("%s: that long" % case, absf(frames / float(FPS) - wanted) < 0.04 and _ids().size() == 2
				and elf.carried_package().is_sealed(), "%.2f s, want %.2f" % [frames / float(FPS), wanted])


func _stands_still() -> void:
	await _build()
	await _give([BOWL, BOWL])
	elf.touch_move = Vector2.RIGHT
	elf.touch_use = true
	await wait_seconds(elf.lob().aim_after * 0.7)
	check("setup: it walks until it starts", elf.velocity.x > 1.0 and not elf.pack().is_packing_load())
	await _build()
	await _give([BOWL, BOWL])
	var lying := _thing(LAMP, false, AHEAD)
	lying.release()
	await wait_frames(3)
	check("setup: Grab is for the lamp", elf.outline().targets().has(lying))
	await _start()
	elf.touch_move = Vector2.RIGHT
	await wait_seconds(0.1)
	var at := elf.global_position
	await wait_seconds(0.2)
	check("it can't walk meanwhile", flat(elf.global_position - at).length() < 0.001 and elf.pack().is_packing_load())
	check("with nothing outlined", elf.outline().targets().is_empty())
	var ring := elf.pack().load_ring()
	var top := elf.carried_package().global_position
	check("a ring fills over the load", ring != null and ring.visible
			and is_equal_approx(ring.get_progress(), elf.pack().load_progress()) and ring.get_progress() > 0.3
			and ring.global_position.y > top.y and flat(ring.global_position - top).length() < 0.2, str(ring))
	await until(func() -> bool: return not elf.pack().is_packing_load(), STUMP_TIME)
	await wait_seconds(0.2)
	check("then it walks again, with no ring", elf.global_position.x > at.x + 0.1 and not ring.visible)


func _quick_press() -> void:
	await _build()
	await _give([BOWL, LAMP])
	var items := elf.carried_packages()
	elf.touch_use = true
	await wait_frames(3)
	check("quick: nothing while it's down", thrown.is_empty() and elf.lob().is_waiting())
	elf.touch_use = false
	await wait_frames(1)
	check("quick: the top one is thrown as it comes up", thrown == [[items[1], false]]
			and elf.carried_packages() == [items[0]], str(thrown))
	await wait_seconds(STUMP_TIME * 1.5)
	check("quick: nothing is boxed up", _all_loose() and thrown.size() == 1)
	elf._use_tapped = true
	await wait_frames(1)
	check("a tap throws at once", thrown.size() == 2 and not elf.is_carrying() and not elf.lob().is_waiting())
	# Let go and pressed again between two frames, nearly done.
	await _build()
	await _give([BOWL])
	await _start()
	await wait_seconds(STUMP_TIME * 0.8)
	elf._use_tapped = true
	await wait_frames(1)
	check("pressed again between two frames: it starts over", thrown.is_empty() and elf.lob().is_waiting()
			and not elf.pack().is_packing_load() and elf.carried_package().is_item())


## Each late in the hold, with one thing in the arms, which a hit leaves there.
func _stops() -> void:
	var day := FakeDay.new()
	day.add_to_group(&"days")
	root.add_child(day)
	var ways: Dictionary[String, Callable] = {
		"letting go": func() -> void: elf.touch_use = false,
		"Grab": func() -> void: elf.touch_grab = true,
		"a hit": func() -> void: elf.hearts().hit(1, Vector3.BACK),
		"the day ending": func() -> void: day.day_ended.emit(true),
		"the elf's controls going off": func() -> void: elf.controls_off = true,
		"another controller": func() -> void: elf.joypad_id = 5,
		"the part going": func() -> void: elf.packs_anywhere = false,
	}
	for way in ways:
		await _build()
		await _give([BOWL])
		# Grab would take it.
		_thing(LAMP, false, AHEAD).release()
		await after_grab()
		var items := elf.carried_packages()
		await _start()
		await wait_seconds(STUMP_TIME * 0.8)
		check("%s: setup: nearly done" % way, elf.pack().load_progress() > 0.7, "%.2f" % elf.pack().load_progress())
		ways[way].call()
		await wait_frames(2)
		check("%s stops it, all as it was" % way, not elf.pack().is_packing_load() and not elf.pack().load_ring().visible
				and elf.carried_packages() == items and items[0].is_item() and is_zero_approx(elf.pack().load_progress()))
		elf.controls_off = false
		elf.packs_anywhere = true
		await wait_seconds(elf.lob().aim_after + STUMP_TIME * 1.2)
		check("%s: holding on doesn't start it again" % way, elf.carried_packages() == items and items[0].is_item()
				and not elf.pack().is_packing_load() and not elf.lob().is_waiting())
		elf.touch_grab = false
		elf.touch_use = false
		await wait_frames(2)
		check("%s: nothing is thrown" % way, thrown.is_empty() and elf.carried_packages() == items)
		await _start()
		check("%s: a new press starts from nothing" % way, elf.pack().is_packing_load()
				and elf.pack().load_progress() < 0.2, "%.2f" % elf.pack().load_progress())
	day.free()


func _hit_stack() -> void:
	for knocked_out: bool in [false, true]:
		await _build()
		await _give([BOWL, BOWL, BOWL])
		await _start()
		await wait_seconds(STUMP_TIME * 0.8)
		elf.hearts().hit(elf.hearts().max_hearts if knocked_out else 1, Vector3.BACK)
		await wait_seconds(STUMP_TIME)
		check("%s midway: three loose fish on the ground" % ("a knock-out" if knocked_out else "a hit"),
				not elf.is_carrying() and _all_packages().size() == 3 and _all_loose() and not elf.pack().is_packing_load(),
				"%d about" % _all_packages().size())


func _pause() -> void:
	for keep: bool in [true, false]:
		await _build()
		await _give([BOWL])
		await _start()
		await wait_frames(5)
		var got := elf.pack().load_progress()
		paused = true
		elf.touch_use = keep
		await wait_seconds(STUMP_TIME * 1.5)
		check("paused: it waits", is_equal_approx(elf.pack().load_progress(), got) and _all_loose())
		paused = false
		await wait_frames(3)
		check("held on through a pause it goes on" if keep else "let go in a pause: it's off",
				elf.pack().is_packing_load() == keep and _all_loose() and thrown.is_empty() and elf.is_carrying())


## As the post office takes what was gathered out of the arms, or something comes in.
func _load_changes() -> void:
	for more: bool in [false, true]:
		await _build()
		await _give([BOWL, BOWL])
		await _start()
		await wait_seconds(STUMP_TIME * 0.5)
		if more:
			elf.take_new_item(LAMP, Vector3.UP)
		else:
			elf.give_up(elf.carried_packages()[0]).free()
		await wait_seconds(STUMP_TIME * 1.5)
		check("%s: it's off" % ("one more" if more else "one less"), not elf.pack().is_packing_load() and _all_loose()
				and elf.carried_packages().size() == (3 if more else 1), str(_ids()))


func _stump_first() -> void:
	await _build()
	table.global_position = AHEAD
	put_on(table, 0, [LAMP])
	await _give([BOWL, BOWL])
	await wait_frames(2)
	elf.touch_use = true
	await until(table.thing_at(0).is_sealed, STUMP_TIME * 1.5)
	check("the stump in front comes first", table.thing_at(0).is_sealed() and elf.carried_package().is_item())
	await wait_seconds(elf.lob().aim_after + STUMP_TIME * 1.5)
	check("holding on after it never boxes up the load", elf.carried_packages().size() == 2
			and elf.carried_package().is_item() and not elf.pack().is_packing_load())
	elf.touch_use = false
	await wait_frames(2)
	check("nor throws", thrown.is_empty())


func _bell_first() -> void:
	await _build()
	var bell := add_scene(BELL_SCENE, AHEAD, world) as DayBell
	bell.left = 0
	var rung := [false]
	bell.rung.connect(func() -> void: rung[0] = true)
	await _give([BOWL])
	elf.touch_use = true
	await until(func() -> bool: return rung[0], bell.ring_time * 1.5)
	check("a bell that can be rung comes first", rung[0] and elf.carried_package().is_item())
	bell.left = 3
	elf.touch_use = false
	await wait_frames(2)
	await _start()
	check("one that can't doesn't stop it", elf.pack().is_packing_load())


## With both parts: items are boxed up, boxes aim.
func _beside_aiming() -> void:
	await _build()
	elf.can_lob = true
	await _give([BOWL, BOWL])
	elf.touch_use = true
	var aimed := false
	for i in ceili((elf.lob().aim_after + STUMP_TIME * 2.0) * FPS):
		await wait_frames(1)
		aimed = aimed or elf.lob().is_aiming()
	check("both: items are boxed up, and it never aims", not aimed and _ids().size() == 2
			and elf.carried_package().is_sealed())
	elf.touch_use = false
	await wait_frames(2)
	elf.touch_use = true
	await wait_seconds(elf.lob().aim_after + 0.1)
	check("both: the boxes aim", elf.lob().is_aiming() and not elf.pack().is_packing_load())
	elf.touch_use = false
	await wait_frames(2)
	check("both: and are lobbed", thrown.size() == 1 and thrown[0][1])

	await _build()
	await _give([BOWL, BOWL], true)
	elf.touch_use = true
	await wait_frames(1)
	check("only this part: a box is thrown as it goes down", thrown.size() == 1 and not thrown[0][1])
	await wait_seconds(elf.lob().aim_after + STUMP_TIME * 1.5)
	check("only this part: holding on with a box does nothing", thrown.size() == 1 and not elf.lob().is_aiming()
			and not elf.pack().is_packing_load())


func _without_the_part() -> void:
	await _build()
	elf.packs_anywhere = false
	await _give([BOWL, BOWL])
	elf.touch_use = true
	await wait_frames(1)
	check("without the part: thrown as it goes down", thrown.size() == 1)
	await wait_seconds(elf.lob().aim_after + STUMP_TIME * 1.5)
	check("without the part: nothing is boxed up", thrown.size() == 1 and _all_loose())


## What's been boxed up is a box like any other: it flies, lies there, is lifted and handed over.
func _as_any_box() -> void:
	await _build()
	await _give([BOWL, BOWL])
	await _pack_all()
	var plain := _thing(BOWL, true, PARKED)
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	check("the top one is thrown", thrown.size() == 1 and _ids() == [&"fishbowl"], str(_ids()))
	var box := thrown[0][0] as Package
	check("with a box's own layers", box.collision_layer == plain.collision_layer
			and box.collision_mask == plain.collision_mask and box.lifetime == 0.0)
	await until(func() -> bool: return box.loose_time() > 0.5, 4.0)
	check("and lies there", is_instance_valid(box) and box.loose_time() > 0.5 and box.is_sealed())

	await _build()
	var customer := (load(CHARACTER_SCENE) as PackedScene).instantiate() as Character
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.wanted_item = BOWL
	customer.position = Vector3(0, 0, -1.4)
	world.add_child(customer)
	await _give([BOWL])
	await _pack_all()
	await after_grab()
	elf.touch_grab = true
	await wait_frames(2)
	check("one is handed over", not customer.wants_package() and not elf.is_carrying())
	elf.touch_grab = false


func _fragile() -> void:
	for on: bool in [true, false]:
		Package.seal_fragile = on
		await _build()
		await _give([BOWL, BOWL])
		await _pack_all()
		check("%s week: the boxes are%s" % ["a fragile" if on else "another", "" if on else "n't"],
				elf.carried_packages().size() == 2 and elf.carried_packages().all(func(box: Package) -> bool:
						return box.is_sealed() and box.fragile == on))
	Package.seal_fragile = false


func _boosts() -> void:
	RunState.start_new_run(1)
	await _build()
	elf.packs_anywhere = false
	var boosts := RunBoosts.new()
	world.add_child(boosts)
	await wait_frames(3)
	check("no part: off", not elf.packs_anywhere)
	RunState.win_part(&"wheels", &"roll")
	boosts.apply()
	check("the other wheels: off", not elf.packs_anywhere)
	RunState.start_new_run(1)
	RunState.win_part(&"wheels", &"pack")
	boosts.apply()
	check("the part: on, and nothing else", elf.packs_anywhere and not elf.can_lob and not elf.runs_light and not elf.winds_up)
	RunState.start_new_run(1)
	boosts.apply()
	check("a new run: off", not elf.packs_anywhere)


## Holds Use until the load is being boxed up.
func _start() -> void:
	elf.touch_use = false
	await wait_frames(2)
	elf.touch_use = true
	await until(elf.pack().is_packing_load, 1.0)


## Boxes up the load, and lets go.
func _pack_all() -> void:
	await _start()
	await until(func() -> bool: return not elf.pack().is_packing_load(), STUMP_TIME * 1.5)
	elf.touch_use = false
	await wait_frames(2)


## What's in the arms, the bottom one first.
func _ids() -> Array:
	return elf.carried_packages().map(func(each: Package) -> StringName: return each.item.id)


func _all_packages() -> Array[Node]:
	return world.find_children("*", "Package", true, false)


func _all_loose() -> bool:
	return _all_packages().all(func(each: Node) -> bool: return (each as Package).is_item())


func _names() -> Array:
	return world.find_children("*", "Label3D", true, false).map(func(node: Node) -> String: return (node as Label3D).text)


func _thing(item: DeliveryItem, boxed: bool, at: Vector3) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = item
	package.packed = boxed
	package.lifetime = 0.0
	package.position = at
	world.add_child(package)
	return package


## Puts [param items] in the elf's arms, the first at the bottom.
func _give(items: Array[DeliveryItem], boxed := false) -> void:
	for item in items:
		elf._pick_up(_thing(item, boxed, PARKED))
	await wait_frames(2)


func _build() -> void:
	if is_instance_valid(world):
		world.free()
	world = make_world()
	table = add_scene(TABLE_SCENE, PARKED, world) as ItemSlots
	table.seal_time = STUMP_TIME
	elf = add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	elf.packs_anywhere = true
	elf.package_thrown.connect(func(package: Package, _target: Dictionary) -> void:
			thrown.append([package, package.lobbed]))
	thrown.clear()
	await wait_frames(2)
