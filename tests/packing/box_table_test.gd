extends GameTest
## Making and sealing boxes at the packing table. A log (alone, or one out of a
## box of them), an empty box and a box with one item go on the empty table;
## a loose item or a box of several pops "Needs a box!" and stays in hand. An
## empty box on the table takes one packable item, never a log. Holding Use
## makes a log an empty box that stays on the table, and seals a box with one
## item, which goes to the counter; an empty box can't be worked on. Letting go
## keeps the ring, two elves halve the time, each finish needs a new press, and
## taking anything off or changing what's in the box loses the progress.
## Both markers stand side by side over the table.
##
## A bare world (no camera): a table at the origin, a counter far behind it, an
## elf at its front facing it (-Z) and a second one at its back. Each part makes
## its own things. The buttons are driven with touch_grab and touch_use.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const JAR := preload("res://data/items/spore_jar.tres")
const BOWL := preload("res://data/items/fishbowl.tres")
const LOG := preload("res://data/items/log.tres")
const FRONT := Vector3(0, 0, 0.9)
const BACK := Vector3(0, 0, -0.9)
const COUNTER_AT := Vector3(0, 0, -8)
const PARKED := Vector3(20, 0, 20)

var world: Node3D
var elf: Elf
var elf2: Elf
var table: PackingTable
var counter: PackageCounter
## Packages the table has sealed since the last _reset().
var sealed: Array[Package] = []


func run() -> void:
	world = make_world()
	counter = add_scene(COUNTER_SCENE, COUNTER_AT, world) as PackageCounter
	elf = add_scene(ELF_SCENE, FRONT, world) as Elf
	elf2 = (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	elf2.player_index = 2
	elf2.position = BACK
	world.add_child(elf2)
	await wait_frames(2)
	await _make_a_box()
	await _put_on()
	await _needs_a_box()
	await _put_in()
	await _keeps_logs()
	await _loaded_table()
	await _seal()
	await _empty_box_no_work()
	await _share_the_work()
	await _new_press()
	await _take_off()
	await _nearest_first()
	await _lost_progress()
	await _markers()


## Holding Use at a log for craft_time leaves an empty box on the table.
func _make_a_box() -> void:
	await _reset()
	# Unlike pack_time, so using that instead shows.
	table.craft_time = table.pack_time * 0.5
	var made := _item(LOG)
	elf._pick_up(made)
	await _tap()
	check("a log goes on the empty table", table.current() == made and not elf.is_carrying())
	elf.touch_use = true
	await wait_seconds(table.craft_time - 0.1)
	check("just before craft_time it's still a log", made.is_item() and table.progress() > 0.8,
			"progress %.2f" % table.progress())
	await wait_seconds(0.2)
	check("after craft_time it's an empty box, still on the table", table.current() == made
			and made.is_open_box() and made.count == 0 and made.item == null and counter.free_slots().size() == counter.slot_count,
			"open %s, %d in it" % [made.open, made.count])
	check("the ring is gone and nothing counts as packed", is_zero_approx(table.progress())
			and not _ring().visible and sealed.is_empty())
	elf.touch_use = false
	await wait_frames(2)
	await _tap()
	check("a tap takes the new box off", elf.carried_package() == made and table.is_empty())


## What goes on an empty table: one log out of a box, an empty box, and a box
## with exactly one item, whole.
func _put_on() -> void:
	for count: int in [3, 1]:
		await _reset()
		var logs := _hand_box(LOG, count)
		await wait_frames(2)
		check("with a box of %d logs the cone is over the table" % count, elf.target_marker_target() == table)
		await _tap()
		check("a box of %d logs puts one on and keeps the rest" % count, table.current() != null
				and table.current().is_item() and table.current().item == LOG
				and elf.carried_package() == logs and logs.count == count - 1,
				"on table %s, %d in hand" % [table.current(), logs.count])
	for count: int in [0, 1]:
		await _reset()
		var box := _hand_box(LAMP if count else null, count)
		await _tap()
		check("a box with %d in it goes on whole" % count, table.current() == box and box.count == count
				and not elf.is_carrying())
		check("it stands on the table top, touching nothing, no loose package",
				absf(box.global_position.y - box.box_size().y * 0.5 - table.table_height) < 0.02
				and box.collision_layer == 0 and not box.is_in_group(&"packages"), "at %s" % box.global_position)


## A loose item, and a box of several, stay in the hands with a popup, even with
## something to scoop in front. A package is just set down.
func _needs_a_box() -> void:
	for each: String in ["a jar", "a box of 2 jars"]:
		await _reset()
		var held := _item(JAR) if each == "a jar" else _hand_box(JAR, 2)
		elf._pick_up(held)
		var loose := _item(JAR)
		loose.global_position = FRONT + Vector3(0.3, 0.23, -0.25)
		await wait_frames(2)
		check("%s: no cone" % each, elf.target_marker_target() == null)
		check("%s: setup: a loose jar is in front, no popup yet" % each, elf.faces(loose.global_position)
				and elf.reach().can_grab(loose) and _popups() == 0)
		await _tap()
		check("%s stays in the hands" % each, elf.carried_package() == held and table.is_empty()
				and is_instance_valid(loose) and not loose.is_queued_for_deletion()
				and held.count == (0 if each == "a jar" else 2))
		check("%s pops up Needs a box!" % each, _popups() == 1, "%d popups" % _popups())
	# A box in front that it fits comes before the popup.
	await _reset()
	var jar := _item(JAR)
	elf._pick_up(jar)
	var box := make_open_box(JAR, 1, FRONT + Vector3(0.3, 0, -0.25), world)
	await wait_frames(2)
	await _tap()
	check("a jar goes in a box beside the table instead", box.count == 2 and not elf.is_carrying() and _popups() == 0)
	await _reset()
	var package := _item(LAMP)
	package.packed = true
	elf._pick_up(package)
	await _tap()
	check("a package ignores the table: it's set down", not elf.is_carrying() and table.is_empty()
			and package.loose_time() >= 0.0 and _popups() == 0)


## An empty box on the table takes one item, out of a box in hand or the hands.
func _put_in() -> void:
	await _reset()
	var on_table := _table_box(null, 0)
	var jars := _hand_box(JAR, 3)
	await wait_frames(2)
	check("the cone is over the table", elf.target_marker_target() == table)
	await _tap()
	check("a carried box of 3 jars puts in one and keeps 2", on_table.count == 1 and on_table.item == JAR
			and elf.carried_package() == jars and jars.count == 2, "%d in, %d kept" % [on_table.count, jars.count])
	await _tap()
	check("a second Grab puts in no more", on_table.count == 1 and jars.count == 2,
			"%d in, %d kept" % [on_table.count, jars.count])
	await _reset()
	on_table = _table_box(null, 0)
	var one := _hand_box(LAMP, 1)
	await _tap()
	check("a carried box of 1 puts it in and is empty", on_table.count == 1 and on_table.item == LAMP
			and elf.carried_package() == one and one.count == 0)
	await _reset()
	on_table = _table_box(null, 0)
	elf._pick_up(_item(LAMP))
	await _tap()
	await wait_frames(2)
	check("a lamp in the hands goes in", on_table.count == 1 and not elf.is_carrying()
			and get_nodes_in_group(&"packages").is_empty())
	await _reset()
	on_table = _table_box(null, 0)
	var empty := _hand_box(null, 0)
	await _tap()
	check("an empty box in hand ignores it: it's set down", not elf.is_carrying() and on_table.count == 0
			and empty.loose_time() >= 0.0)


## A log, or a box of them, doesn't go in the box on the table: it stays in hand.
func _keeps_logs() -> void:
	for each: String in ["a log", "a box of 2 logs"]:
		await _reset()
		var on_table := _table_box(null, 0)
		var held := _item(LOG) if each == "a log" else _hand_box(LOG, 2)
		elf._pick_up(held)
		await wait_frames(2)
		check("%s: no cone over the box on the table" % each, elf.target_marker_target() == null)
		await _tap()
		check("%s doesn't go in, and stays in hand" % each, on_table.count == 0 and table.current() == on_table
				and elf.carried_package() == held and held.count == (0 if each == "a log" else 2) and _popups() == 0)


## A log or a filled box on the table doesn't matter to a loaded elf: nothing is
## scooped off or put in, and the load is set down.
func _loaded_table() -> void:
	for each: String in ["a log", "a box of 1 lamp"]:
		for in_hand: String in ["an empty box", "a lamp"]:
			await _reset()
			var thing := _item(LOG) if each == "a log" else make_open_box(LAMP, 1, PARKED, world)
			table.place(thing)
			var held := _hand_box(null, 0) if in_hand == "an empty box" else _item(LAMP)
			elf._pick_up(held)
			await _tap()
			check("%s on the table, %s is set down" % [each, in_hand], table.current() == thing
					and thing.count == (0 if each == "a log" else 1) and not elf.is_carrying()
					and is_instance_valid(held) and held.count == 0 and held.loose_time() >= 0.0)


## Sealing a lamp gives a package on the counter, and a fishbowl a big one.
func _seal() -> void:
	for item: DeliveryItem in [LAMP, BOWL]:
		await _reset()
		var box := _hand_box(item, 1)
		await _tap()
		await _work(table.pack_time + 0.1)
		check("sealing a %s gives a package of it on the counter" % item.id, sealed == [box] and box.is_sealed()
				and box.item == item and counter.packages().has(box) and table.is_empty())
		check("it's %s box" % ("a big" if item.big else "a small"), box.is_big() == item.big)
		var bottom := box.global_position.y - box.box_size().y * 0.5
		check("it rests on the counter", absf(bottom - counter.counter_height) < 0.02, "bottom at %.2f" % bottom)


## Use at an empty box is a swing, not work.
func _empty_box_no_work() -> void:
	await _reset()
	var box := _table_box(null, 0)
	await wait_frames(2)
	check("no diamond over an empty box", elf.use_marker_target() == null and elf.target_marker_target() == box)
	await _work(maxf(table.pack_time, table.craft_time) + 0.2)
	check("an empty box can't be sealed", table.current() == box and box.is_open_box() and sealed.is_empty()
			and is_zero_approx(table.progress()))
	check("Use there is a swing", flat(elf.global_position - FRONT).length() > 0.03
			or elf._whack_cooldown_left > 0.0, "moved %.2f m" % flat(elf.global_position - FRONT).length())


## Letting go halfway keeps the ring, and two elves take half the time, for a
## log and for a box.
func _share_the_work() -> void:
	for each: String in ["a log", "a box"]:
		await _reset()
		var time := table.craft_time if each == "a log" else table.pack_time
		var thing := _item(LOG) if each == "a log" else make_open_box(LAMP, 1, PARKED, world)
		table.place(thing)
		await _work(time * 0.5)
		var kept := table.progress()
		await wait_seconds(0.5)
		check("%s: letting go halfway keeps the ring" % each, absf(kept - 0.5) < 0.06
				and is_equal_approx(table.progress(), kept) and _ring().visible, "%.2f, then %.2f" % [kept, table.progress()])
		await _reset()
		thing = _item(LOG) if each == "a log" else make_open_box(LAMP, 1, PARKED, world)
		table.place(thing)
		elf.touch_use = true
		elf2.touch_use = true
		var frames := 0
		while (thing.is_item() if each == "a log" else thing.is_open_box()) and frames < time * FPS + 30:
			await wait_frames(1)
			frames += 1
		check("%s: two elves take half the time" % each, absf(frames / float(FPS) - time * 0.5) < 0.1,
				"%.2f s of %.2f" % [frames / float(FPS), time])


## Two elves still holding Use when a log becomes a box don't start sealing when
## a lamp goes in: each needs a new press.
func _new_press() -> void:
	await _reset()
	var thing := _item(LOG)
	table.place(thing)
	elf.touch_use = true
	elf2.touch_use = true
	await wait_seconds(table.craft_time * 0.5 + 0.1)
	check("setup: the log is a box", thing.is_open_box() and thing.count == 0)
	table.put_in(LAMP)
	await wait_seconds(0.5)
	check("holding on doesn't start sealing", is_zero_approx(table.progress()) and thing.count == 1,
			"progress %.2f" % table.progress())
	elf2.touch_use = false
	await wait_frames(2)
	elf2.touch_use = true
	await wait_seconds(0.3)
	check("a new press does", table.progress() > 0.1, "progress %.2f" % table.progress())


## A log and an empty box come off on the press. From a box with one item a tap
## takes the item and a hold lifts the box. Set down, each lies on the ground.
func _take_off() -> void:
	for each: String in ["a log", "an empty box", "a box of 1, held", "a box of 1, tapped"]:
		await _reset()
		var thing := _item(LOG) if each == "a log" \
				else make_open_box(null if each == "an empty box" else LAMP, 0 if each == "an empty box" else 1, PARKED, world)
		table.place(thing)
		await wait_frames(2)
		elf.touch_grab = true
		await wait_frames(2)
		if each.begins_with("a box"):
			check("%s: nothing happens on the press" % each, not elf.is_carrying() and thing.count == 1)
			if each.ends_with("held"):
				await wait_seconds(elf.lift_hold_time)
			elf.touch_grab = false
			await wait_frames(2)
		var held := elf.carried_package()
		if each.ends_with("tapped"):
			check("a tap takes the item out", held != null and held.is_item() and held.item == LAMP
					and table.current() == thing and thing.count == 0)
		else:
			check("%s comes off" % each, held == thing and table.is_empty()
					and thing.count == (1 if each.ends_with("held") else 0))
		elf.touch_grab = false
		elf.global_position = Vector3(8, 0, 0)
		await wait_frames(2)
		await _tap()
		await wait_seconds(0.5)
		check("%s: set down, it lies on the ground" % each, not elf.is_carrying() and is_instance_valid(held)
				and held.is_in_group(&"packages") and held.global_position.y > 0.1 and held.global_position.y < 0.4,
				"at %s" % held.global_position)


## Empty-handed, what's on the table competes with what lies around: in front
## first, then nearest.
func _nearest_first() -> void:
	await _reset()
	var box := _table_box(null, 0)
	var near := _item(LAMP)
	near.global_position = FRONT + Vector3(0, 0.23, -0.4)
	await wait_frames(2)
	check("a nearer lamp in front wins", elf.grab_target() == near, "target %s" % elf.grab_target())
	near.global_position = FRONT + Vector3(0, 0.23, 0.4)
	await wait_frames(2)
	check("a nearer one behind doesn't", elf.grab_target() == box, "target %s" % elf.grab_target())


## Taking the thing off, or its item out, loses the progress.
func _lost_progress() -> void:
	for each: String in ["a log", "a box"]:
		await _reset()
		var thing := _item(LOG) if each == "a log" else make_open_box(LAMP, 1, PARKED, world)
		table.place(thing)
		await _work(0.6)
		check("setup: %s is part done" % each, table.progress() > 0.2 and _ring().visible)
		await _tap()
		check("%s: a tap loses the ring" % each, elf.is_carrying() and is_zero_approx(table.progress())
				and not _ring().visible, "progress %.2f" % table.progress())
		await _tap()
		check("%s: and putting it back starts over" % each, not elf.is_carrying() and table.has_work()
				and is_zero_approx(table.progress()))


## At a log and at a box with an item both markers are over the table, side by
## side, clear of what's on it and the ring.
func _markers() -> void:
	for item: DeliveryItem in [LOG, LAMP, JAR, BOWL]:
		await _reset()
		var thing := _item(LOG) if item == LOG else make_open_box(item, 1, PARKED, world)
		table.place(thing)
		await wait_frames(2)
		check("%s: Grab is for it, Use for the table" % item.id, elf.target_marker_target() == thing
				and elf.use_marker_target() == table)
		var cone := elf.get_node("Reach/TargetMarker") as Node3D
		var diamond := elf.get_node("Reach/UseMarker") as Node3D
		check("%s: the markers stand side by side" % item.id, cone.visible and diamond.visible
				and absf(flat(cone.global_position - diamond.global_position).length() - elf.marker_side_gap) < 0.01
				and absf(cone.global_position.y - diamond.global_position.y) < 0.01,
				"cone %s, diamond %s" % [cone.global_position, diamond.global_position])
		var top := _top_of(thing)
		check("%s: they and the ring clear what's on the table" % item.id, top < _ring().height
				and _ring().height + 0.3 < minf(cone.global_position.y, diamond.global_position.y),
				"top %.2f, ring %.2f, cone %.2f" % [top, _ring().height, cone.global_position.y])


## An empty table, nothing lying about, both elves empty-handed at it, facing it.
func _reset() -> void:
	for each: Elf in [elf, elf2]:
		each.touch_grab = false
		each.touch_use = false
		if each.is_carrying():
			each.carried_package().free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	for package in counter.packages():
		if package:
			package.free()
	if table:
		table.free()
	table = add_scene(TABLE_SCENE, Vector3.ZERO, world) as PackingTable
	table.item_packed.connect(func(package: Package) -> void: sealed.append(package))
	sealed.clear()
	await wait_seconds(elf.whack_cooldown)
	elf.global_position = FRONT
	elf.rotation.y = 0.0
	elf2.global_position = BACK
	elf2.rotation.y = PI
	for each: Elf in [elf, elf2]:
		each.velocity = Vector3.ZERO
	await wait_frames(2)


## A loose [param item] far off.
func _item(item: DeliveryItem) -> Package:
	var package := ItemBin.make_item(item, load(PACKAGE_SCENE) as PackedScene, 0.0)
	package.position = PARKED + Vector3.UP * 0.23
	world.add_child(package)
	package.release()
	return package


## An open box in the elf's arms.
func _hand_box(item: DeliveryItem, count: int) -> Package:
	var box := make_open_box(item, count, PARKED, world)
	elf._pick_up(box)
	return box


## An open box put on the table.
func _table_box(item: DeliveryItem, count: int) -> Package:
	var box := make_open_box(item, count, PARKED, world)
	check("setup: a box with %d is on the table" % count, table.place(box))
	return box


## A tap of the elf's Grab.
func _tap() -> void:
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(2)


## Holds the elf's Use for [param seconds].
func _work(seconds: float) -> void:
	elf.touch_use = true
	await wait_seconds(seconds)
	elf.touch_use = false
	await wait_frames(2)


func _ring() -> ProgressRing:
	return table.get_node(^"Ring") as ProgressRing


## How many "Needs a box!" are over the table.
func _popups() -> int:
	return table.get_children().filter(func(node: Node) -> bool:
			return node is Label3D and (node as Label3D).text == table.needs_box_text).size()


## The height of the highest visible mesh in [param package].
func _top_of(package: Package) -> float:
	var top := 0.0
	for node: Node in package.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.is_visible_in_tree() and mesh.mesh:
			top = maxf(top, (mesh.global_transform * mesh.get_aabb()).end.y)
	return top
