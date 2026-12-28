extends GameTest
## Grab with an open box in the arms and loose items on the ground in front
## (ElfReach.scoop_items, ElfGrab): one press puts in every one that fits, nearest
## first, and the box stays in the arms. The nearest is outlined. Items behind, out of
## reach, being eaten, flying or in another elf's arms stay, and so do packages. A full
## box is set down instead, and a slot counts if it's nearer.
##
## A bare world: the elf stands at the origin facing -Z, a second one is parked far
## off. The buttons are driven with touch_grab.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const JAR := preload("res://data/items/spore_jar.tres")
const LOG := preload("res://data/items/log.tres")
const PARKED := Vector3(20, 0, 20)

var world: Node3D
var elf: Elf
var elf2: Elf


func run() -> void:
	world = make_world()
	elf = add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	elf2 = (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	elf2.player_index = 2
	elf2.position = PARKED
	world.add_child(elf2)
	await wait_frames(3)
	await _three_logs()
	await _nearest_two()
	await _what_stays()
	await _full_box()
	await _slots()
	await _two_elves()


func _three_logs() -> void:
	await _reset()
	var logs: Array[Package] = [_thing(LOG, Vector3(0.5, 0, -1.0)), _thing(LOG, Vector3(0, 0, -0.7)),
			_thing(LOG, Vector3(-0.5, 0, -1.0))]
	var box := _carry(elf)
	await wait_frames(2)
	check("the nearest log is outlined", elf.shown_grab_target() == logs[1]
			and elf.outline().targets() == ([logs[1]] as Array[Node3D]), str(elf.outline().targets()))
	var sounds := Sfx.play_count(&"item_moved")
	await _press()
	check("one press puts three logs in the box in the arms", elf.carried_package() == box
			and box.contents() == ([LOG, LOG, LOG] as Array[DeliveryItem]), str(box.contents()))
	check("and they're gone from the ground", _lying().is_empty(), str(_lying()))
	check("with one item_moved", Sfx.play_count(&"item_moved") == sounds + 1,
			"%d" % (Sfx.play_count(&"item_moved") - sounds))


## Four items, made in another order than their distance, and room for two.
func _nearest_two() -> void:
	await _reset()
	var far := _thing(LAMP, Vector3(0.6, 0, -1.1))
	var second := _thing(JAR, Vector3(-0.4, 0, -0.7))
	var farther := _thing(LAMP, Vector3(-0.7, 0, -1.1))
	var first := _thing(LOG, Vector3(0.3, 0, -0.5))
	var box := _carry(elf, 2)
	var had := box.contents()
	await wait_frames(2)
	check("setup: all four are in front in reach", elf.reach().scoop_items().size() == 4)
	await _press()
	check("with room for two, the nearest two go in, in order", elf.carried_package() == box
			and box.contents() == had + ([LOG, JAR] as Array[DeliveryItem]), str(box.contents()))
	check("and the other two stay", _lying() == ([far, farther] as Array[Package])
			and not is_instance_valid(first) and not is_instance_valid(second), str(_lying()))


## Each beside a lamp that's taken by the same press, with room for both.
func _what_stays() -> void:
	for each: String in ["an item behind", "an item out of reach", "an item being eaten", "a flying item",
			"an item in another elf's arms", "a package"]:
		await _reset()
		var other := _thing(JAR, {"an item behind": Vector3(0, 0, 0.5),
				"an item out of reach": Vector3(0, 0, -elf.pickup_range - 0.2)}.get(each, Vector3(0.3, 0, -0.5)),
				each == "a package")
		var lamp := _thing(LAMP, Vector3(0, 0, -1.0))
		var box := _carry(elf)
		if each == "an item in another elf's arms":
			elf2.global_position = Vector3(0, 0, -1.4)
			elf2.rotation.y = PI
			elf2._pick_up(other)
		await wait_frames(2)
		if each == "an item being eaten":
			check("setup: something eats it", other.start_eating(elf2))
		elif each == "a flying item":
			other.launch(Vector3(0.3, 0.3, -0.5), Vector3.UP * 5.0)
		await wait_frames(1)
		if each not in ["an item behind", "an item out of reach"]:
			check("setup: %s is in front in reach" % each, elf.faces(other.global_position)
					and flat(other.global_position).length() < elf.pickup_range, str(other.global_position))
		check("%s isn't outlined, the lamp is" % each, elf.shown_grab_target() == lamp, str(elf.shown_grab_target()))
		await _press()
		check("%s stays, and the lamp goes in" % each, elf.carried_package() == box
				and box.contents() == ([LAMP] as Array[DeliveryItem]) and is_instance_valid(other)
				and other.is_in_group(&"packages") and not is_instance_valid(lamp), str(box.contents()))


func _full_box() -> void:
	await _reset()
	var item := _thing(LAMP, Vector3(0, 0, -1.0))
	var box := _carry(elf, 0)
	await wait_frames(2)
	check("a full box isn't for the item in front", elf.shown_grab_target() == null, str(elf.shown_grab_target()))
	await _press()
	check("a full box is set down, and the item stays", not elf.is_carrying() and box.loose_time() >= 0.0
			and box.count == box.box_capacity and is_instance_valid(item), "%d in it" % box.count)


## A free slot, or one with an item on it, against an item on the ground.
func _slots() -> void:
	for taken: bool in [false, true]:
		for nearer_slot: bool in [true, false]:
			await _reset()
			var slots := add_scene(COUNTER_SCENE, Vector3.ZERO, world) as ItemSlots
			slots.global_position = Vector3(0, 0, -0.8) - flat(slots.slot_position(2))
			if taken:
				for i in slots.things().size():
					slots.place(_thing(JAR, PARKED), i)
			var before := slots.things()
			var item := _thing(LAMP, Vector3(0.4, 0, -1.0) if nearer_slot else Vector3(0.3, 0, -0.4))
			var box := _carry(elf)
			await wait_frames(2)
			var label := "%s slot, %s" % ["a taken" if taken else "a free", "nearer" if nearer_slot else "farther"]
			check("setup: %s: the item would fit" % label, elf.reach().scoop_items() == ([item] as Array[Package]))
			var wanted: Node3D = item
			if nearer_slot:
				wanted = before[2] if taken else slots.slot_node(2)
			check("%s: the nearer is outlined" % label, elf.shown_grab_target() == wanted, str(elf.shown_grab_target()))
			await _press()
			if nearer_slot:
				var inside: Array[DeliveryItem] = []
				if taken:
					inside.append(JAR)
				check("%s: the box stands there, and the item stays" % label, slots.thing_at(2) == box
						and box.contents() == inside and is_instance_valid(item) and not elf.is_carrying(), str(box.contents()))
			else:
				check("%s: the item goes in, and the box stays in the arms" % label, elf.carried_package() == box
						and box.contents() == ([LAMP] as Array[DeliveryItem]) and slots.things() == before, str(box.contents()))
			slots.free()


## Two elves with a box each, pressing on the same frame over three items.
func _two_elves() -> void:
	await _reset()
	elf2.global_position = Vector3(0, 0, -1.6)
	elf2.rotation.y = PI
	for x: float in [-0.4, 0.0, 0.4]:
		_thing(LAMP, Vector3(x, 0, -0.8))
	var box := _carry(elf)
	var box2 := _carry(elf2)
	await wait_frames(2)
	check("setup: all three are in front of both", elf.reach().scoop_items().size() == 3
			and elf2.reach().scoop_items().size() == 3)
	elf2.touch_grab = true
	await _press()
	elf2.touch_grab = false
	check("two elves at once: no item goes in twice", box.count + box2.count == 3 and _lying().is_empty(),
			"%d and %d" % [box.count, box2.count])


## An open box in [param who]'s arms, with jars in it and room for [param room]
## more (all of it by default).
func _carry(who: Elf, room := -1) -> Package:
	var box := make_open_box(null, 0, PARKED, world)
	if room >= 0:
		while box.count < box.box_capacity - room:
			box.take_in(JAR)
	who._pick_up(box)
	return box


## The loose items about, in the order they were made.
func _lying() -> Array[Package]:
	var found: Array[Package] = []
	for node in get_nodes_in_group(&"packages"):
		var package := node as Package
		if package and package.is_item() and not package.is_queued_for_deletion():
			found.append(package)
	return found


## Both elves empty-handed, elf 1 at the origin facing -Z, nothing lying about.
func _reset() -> void:
	for each: Elf in [elf, elf2]:
		each.touch_grab = false
		if each.is_carrying():
			each.carried_package().free()
		each.velocity = Vector3.ZERO
		each.rotation.y = 0.0
	for node in get_nodes_in_group(&"packages"):
		node.free()
	elf.global_position = Vector3.ZERO
	elf2.global_position = PARKED
	await wait_frames(2)


func _press() -> void:
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(2)


## [param item] (or a package of it, with [param packed]) lying loose at [param at].
func _thing(item: DeliveryItem, at: Vector3, packed := false) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = item
	package.packed = packed
	package.lifetime = 0.0
	package.position = at + Vector3.UP * 0.23
	world.add_child(package)
	package.release()
	return package
