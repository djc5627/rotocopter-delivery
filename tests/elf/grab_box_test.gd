extends GameTest
## Grab and boxes (ElfGrab). A press picks up a box whole, full or empty, a
## package or an item, and holding on or letting go changes nothing after.
## Walking over things picks nothing up. An item goes in a box in front that it
## fits, a carried box takes in nothing by itself, and anything goes on a
## free slot in front, on the counter or a table (grab_slots_test has the rest).
## Otherwise the load is set down, clear of other things and of anything solid,
## also when the elf turns away from a customer. What Grab is for and what Use is
## for are both outlined.
##
## A bare world (no camera): the elf stands at the origin facing -Z, a second
## one is parked far off, and each part makes its own things. The buttons are
## driven with touch_grab.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const TREE_SCENE := "res://world/props/tree/choppable_tree.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const JAR := preload("res://data/items/spore_jar.tres")
## In front of the elf, in reach.
const AHEAD := Vector3(0, 0, -1.0)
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
	await _at_once()
	await _two_elves()
	await _walking_over()
	await _put_in()
	await _from_the_table()
	await _nothing_by_itself()
	await _counter()
	await _spacing()
	await _solid()
	await _table()
	await _customer()
	await _markers()


## A box of 3, an empty box, a package and a loose item each come up whole on the
## press. Holding on for a second, and letting go, change nothing.
func _at_once() -> void:
	for each: String in ["a box of 3", "an empty box", "a package", "an item"]:
		await _reset()
		var count := 3 if each == "a box of 3" else 0
		var thing := _box(LAMP if count else null, count, AHEAD) if each.contains("box") \
				else _thing(LAMP, each == "a package", AHEAD)
		await wait_frames(2)
		check("%s: the outline is round it" % each, elf.shown_grab_target() == thing)
		elf.touch_grab = true
		await wait_frames(2)
		check("%s is picked up whole on the press" % each, elf.carried_package() == thing and elf.grab_held()
				and thing.count == count, "carrying %s, %d in it" % [elf.carried_package(), thing.count])
		await wait_seconds(1.0)
		check("%s: holding on changes nothing" % each, elf.carried_package() == thing and thing.count == count)
		elf.touch_grab = false
		await wait_frames(3)
		check("%s: nor does letting go" % each, elf.carried_package() == thing and thing.count == count)


## Two elves at one thing, pressing on the same frame: one gets it.
func _two_elves() -> void:
	for what: String in ["package", "box"]:
		await _reset()
		elf2.global_position = AHEAD * 2.0
		elf2.rotation.y = PI
		var thing := _thing(LAMP, true, AHEAD) if what == "package" else _box(LAMP, 2, AHEAD)
		await wait_frames(2)
		elf.touch_grab = true
		elf2.touch_grab = true
		await wait_frames(3)
		elf.touch_grab = false
		elf2.touch_grab = false
		await wait_frames(3)
		var carrying := int(elf.is_carrying()) + int(elf2.is_carrying())
		check("two elves at once, %s: only one gets it" % what, carrying == 1 and elf.carried_package() == thing,
				"%s and %s" % [elf.carried_package(), elf2.carried_package()])
	# And neither takes from the other's arms, or puts something in a box there.
	await _reset()
	elf2.global_position = AHEAD * 1.5
	elf2.rotation.y = PI
	var held := _box(LAMP, 1, PARKED)
	elf2._pick_up(held)
	await wait_frames(2)
	await _press()
	check("a box in another elf's arms can't be taken", elf2.carried_package() == held
			and not elf.is_carrying() and held.count == 1)
	elf._pick_up(_thing(LAMP, false, PARKED))
	await wait_frames(2)
	check("setup: the lamp would fit it, in reach", held.can_take_in(LAMP)
			and flat(held.global_position - elf.global_position).length() < elf.pickup_range)
	await _press()
	await wait_seconds(0.3)
	check("a press sets a lamp down, and the box in their arms doesn't take it in", held.count == 1
			and not elf.is_carrying(), "%d in it" % held.count)


## Two seconds of walking over an item and a package picks up neither.
func _walking_over() -> void:
	await _reset()
	var item := _thing(LAMP, false, Vector3(0, 0, -0.8))
	var package := _thing(LAMP, true, Vector3(0, 0, -2.0))
	await wait_seconds(0.5)
	var nearest := {item: INF, package: INF}
	var carried := false
	elf.touch_move = Vector2.UP
	for i in 2 * FPS:
		if i == FPS:
			elf.touch_move = Vector2.DOWN
		await wait_frames(1)
		carried = carried or elf.is_carrying()
		for thing: Package in nearest:
			nearest[thing] = minf(nearest[thing], flat(thing.global_position - elf.global_position).length())
	elf.touch_move = Vector2.ZERO
	check("setup: it walked right over both", nearest[item] < 0.2 and nearest[package] < 0.2, "%s" % [nearest.values()])
	check("walking over an item and a package picks up neither", not carried)


## A lamp goes in a box of lamps in front, and its
## package is gone. A box of jars takes it too. At a full one, or one behind, it's set down.
## At a counter it goes on the slot in front.
func _put_in() -> void:
	await _reset()
	var box := _box(LAMP, 1, AHEAD)
	var item := _thing(LAMP, false, PARKED)
	elf._pick_up(item)
	await wait_frames(2)
	check("the outline is round the box it fits", elf.shown_grab_target() == box)
	await _press()
	check("a lamp goes in a box of lamps", box.count == 2 and not elf.is_carrying(), "%d in it" % box.count)
	check("and its package is gone", not is_instance_valid(item))

	await _reset()
	box = _box(JAR, 1, AHEAD)
	elf._pick_up(_thing(LAMP, false, PARKED))
	await wait_frames(2)
	await _press()
	check("a lamp goes in a box of jars", box.contents() == ([JAR, LAMP] as Array[DeliveryItem])
			and not elf.is_carrying(), str(box.contents()))

	for each: String in ["that's full", "behind"]:
		await _reset()
		box = _box(LAMP, 3 if each == "that's full" else 1,
				-AHEAD if each == "behind" else AHEAD)
		var held := box.count
		item = _thing(LAMP, false, PARKED)
		elf._pick_up(item)
		await wait_frames(2)
		await _press()
		check("at a box %s it's set down" % each, not elf.is_carrying() and is_instance_valid(item)
				and item.loose_time() >= 0.0 and box.count == held, "%d in the box" % box.count)

	await _reset()
	var counter := add_scene(COUNTER_SCENE, AHEAD, world) as PackageCounter
	elf.global_position = flat(counter.slot_position(1)) - AHEAD
	item = _thing(LAMP, false, PARKED)
	elf._pick_up(item)
	await wait_frames(2)
	await _press()
	check("an item goes on the counter's slot in front", counter.thing_at(1) == item and not elf.is_carrying(),
			str(counter.things()))
	counter.free()


## A lamp taken off the table is like any other: it goes in a box it fits that's
## nearer than the table.
func _from_the_table() -> void:
	await _reset()
	var table := add_scene(TABLE_SCENE, AHEAD * 1.3, world) as PackingTable
	var lamp := _thing(LAMP, false, PARKED)
	table.place(lamp)
	await wait_frames(2)
	await _press()
	check("setup: the lamp is off the table", elf.carried_package() == lamp and table.is_empty())
	var box := _box(null, 0, Vector3(0.5, 0, -0.5))
	await wait_frames(2)
	check("a lamp from the table is for a nearer box", elf.put_target() == box, str(elf.put_target()))
	await _press()
	check("and goes in it", table.is_empty() and box.count == 1 and not elf.is_carrying())
	table.free()


## A carried open box with room takes in nothing it's near without a press, standing or
## walking over it, and nor does one that's set down with nothing in front.
func _nothing_by_itself() -> void:
	await _reset()
	var box := _box(LAMP, 1, PARKED)
	elf._pick_up(box)
	await wait_frames(2)
	var at := flat(box.global_position)
	var items: Array[Package] = [_thing(LAMP, false, at + Vector3(0.4, 0, 0)), _thing(JAR, false, at + Vector3(-0.4, 0, 0)),
			_thing(JAR, false, at + Vector3(0, 0, 1.0))]
	var lying := func(item: Package) -> bool: return is_instance_valid(item) and item.is_inside_tree() and item.loose_time() > 0.0
	await wait_seconds(0.5)
	check("a carried box takes in nothing beside it", box.count == 1 and box.can_take_in(LAMP) and items.all(lying),
			"%d in it" % box.count)
	elf.touch_move = Vector2.RIGHT
	await wait_seconds(0.4)
	elf.touch_move = Vector2.ZERO
	check("nor walking over it", elf.global_position.x > 0.4 and box.count == 1 and items.all(lying),
			"at %s, %d in it" % [elf.global_position, box.count])
	# Clear of them all, or the press would scoop them up (scoop_test).
	elf.rotation.y = -PI * 0.5
	await wait_frames(2)
	check("setup: none is in front in reach", elf.put_target() == null, str(elf.put_target()))
	await _press()
	await wait_seconds(0.3)
	check("nor set down", not elf.is_carrying() and box.loose_time() >= 0.0 and box.count == 1 and items.all(lying),
			"%d in it" % box.count)


## A package or an open box, filled or empty, goes on the free slot nearest in
## front, and on the ground facing away or with the counter full. The counter's own
## add_package still refuses all but packages.
func _counter() -> void:
	await _reset()
	var counter := add_scene(COUNTER_SCENE, AHEAD, world) as PackageCounter
	for each: String in ["a filled box", "an empty box", "a package"]:
		var boxed := each != "a package"
		var thing: Package = _box(LAMP if each == "a filled box" else null, 2 if each == "a filled box" else 0, PARKED) \
				if boxed else _thing(LAMP, true, PARKED)
		var count := thing.count
		if boxed:
			check("add_package refuses %s" % each, not counter.add_package_at(thing, 2)
					and not counter.add_package(thing) and thing.get_parent() == world)
		elf.global_position = flat(counter.slot_position(2)) - AHEAD
		elf.rotation.y = 0.0
		elf._pick_up(thing)
		await wait_frames(2)
		check("%s: the outline is round the slot in front" % each, elf.shown_grab_target() == counter.slot_node(2),
				str(elf.shown_grab_target()))
		await _press()
		check("%s goes on the slot in front" % each, counter.thing_at(2) == thing and not elf.is_carrying()
				and thing.count == count, "slots %s" % [counter.things()])
		counter.take(thing)
		elf._pick_up(thing)
		elf.rotation.y = PI
		await wait_frames(2)
		await _press()
		check("%s goes on the ground when the elf faces away" % each, not elf.is_carrying()
				and not counter.things().has(thing) and thing.loose_time() >= 0.0
				and thing.global_position.z > elf.global_position.z)
		thing.free()
	var item := _thing(LAMP, false, PARKED)
	check("it refuses a loose item too", not counter.add_package(item))
	# The slot in front taken: the next nearest in the cone, if in reach.
	counter.add_package_at(_thing(LAMP, true, PARKED), 2)
	check("a taken slot takes nothing more, nor does one that isn't there",
			not counter.add_package_at(_thing(LAMP, true, PARKED), 2)
			and not counter.add_package_at(_thing(LAMP, true, PARKED), counter.slot_count))
	while counter.has_room():
		counter.add_package(_thing(LAMP, true, PARKED))
	var extra := _thing(LAMP, true, PARKED)
	elf.global_position = flat(counter.slot_position(2)) + Vector3.BACK * 0.65
	elf.rotation.y = 0.0
	elf._pick_up(extra)
	# Or it would take another off the counter, on top of this one.
	elf.stack_size = 1
	await wait_frames(2)
	await _press()
	await wait_seconds(0.5)
	elf.stack_size = 3
	var out := flat(extra.global_position - counter.global_position).z
	check("at a full counter it's set down in front, not inside it", not elf.is_carrying()
			and out > counter.counter_depth * 0.5 + 0.2 and extra.global_position.y < 0.5,
			"at %s" % extra.global_position)
	counter.free()


## Four boxes set down from one place all end up set_down_spacing apart, upright.
func _spacing() -> void:
	await _reset()
	var boxes: Array[Package] = []
	for i in 4:
		# Tilted, as if picked up mid-tumble.
		var box := _box(null, 0, PARKED) if i % 2 else _thing(LAMP, true, PARKED)
		box.rotation = Vector3(0.6, 0.3, 0.9)
		elf._pick_up(box)
		await wait_frames(2)
		await _press()
		boxes.append(box)
	await wait_seconds(0.5)
	check("the first is set_down_distance ahead", flat(boxes[0].global_position
			- Vector3.FORWARD * elf.set_down_distance).length() < 0.05, "at %s" % boxes[0].global_position)
	var nearest := INF
	for i in boxes.size():
		for j in i:
			nearest = minf(nearest, flat(boxes[i].global_position - boxes[j].global_position).length())
	check("boxes set down on one spot end up set_down_spacing apart", nearest > elf.set_down_spacing - 0.02,
			"nearest two %.2f m apart" % nearest)
	check("all in reach to pick up again", boxes.all(func(box: Package) -> bool:
			return flat(box.global_position - elf.global_position).length() <= elf.pickup_range + 0.1))
	check("all upright", boxes.all(func(box: Package) -> bool:
			return box.global_basis.y.normalized().y > 0.99))


## Facing a thin wall up close, a box is set down on the elf's side of it.
func _solid() -> void:
	await _reset()
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(6, 2, 0.1)
	wall.add_child(shape)
	wall.position = Vector3(0, 1, -0.45)
	world.add_child(wall)
	var box := _box(null, 0, PARKED)
	elf._pick_up(box)
	await wait_frames(2)
	await _press()
	await wait_seconds(0.3)
	var half := box.box_size().z * 0.5
	check("a box isn't set down in or behind a wall", not elf.is_carrying()
			and box.global_position.z > wall.position.z + 0.05 + half - 0.03, "at %s" % box.global_position)
	wall.free()


## An open box, empty or with one lamp, goes on an empty table in front, and so does
## a loose lamp (free_box_test covers the rest).
func _table() -> void:
	await _reset()
	var table := add_scene(TABLE_SCENE, AHEAD * 1.1, world) as PackingTable
	for count: int in [0, 1]:
		var box := _box(LAMP if count else null, count, PARKED)
		elf._pick_up(box)
		await wait_frames(2)
		check("a box with %d in it: the table is outlined" % count, elf.shown_grab_target() == table.slot_node(0))
		await _press()
		check("facing the table, a box with %d in it goes on it" % count, not elf.is_carrying()
				and table.current() == box and box.count == count)
		box.free()
	var lamp := _thing(LAMP, false, PARKED)
	elf._pick_up(lamp)
	await wait_frames(2)
	await _press()
	check("a lamp there goes on it", table.current() == lamp and not elf.is_carrying())
	table.free()


## Beside the customer it's for, a package is set down at once when the elf
## faces away, and so it is beside one it isn't for (who shouts when faced).
func _customer() -> void:
	await _reset()
	# No mailbox: turned away from the customer, the elf would face that instead.
	var home := (load(HOME_SCENE) as PackedScene).instantiate() as Home
	home.has_mailbox = false
	home.position = Vector3(0, 0, -30)
	world.add_child(home)
	var other_home := add_scene(HOME_SCENE, Vector3(30, 0, -30), world) as Home
	var customer := (load(CHARACTER_SCENE) as PackedScene).instantiate() as Character
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.transform = home.transform * home.get_doorstep().transform
	world.add_child(customer)
	home.customer = customer
	await wait_frames(2)
	for wrong: bool in [false, true]:
		var label := "a customer it isn't for" if wrong else "its customer"
		var package := _thing(null, true, PARKED)
		package.address = other_home if wrong else home
		elf._pick_up(package)
		elf.global_position = flat(customer.global_position) + Vector3.BACK
		elf.rotation.y = 0.0
		await wait_frames(2)
		check("setup: facing %s, Grab is for them" % label, elf.hand_over().has_target() != wrong
				and (elf.hand_over().wrong_customer_in_reach() == customer) == wrong)
		if wrong:
			await _press()
			check("facing %s, a press keeps the package" % label, elf.carried_package() == package)
		elf.rotation.y = PI
		await wait_frames(2)
		await _press()
		check("facing away from %s, the package is set down" % label, not elf.is_carrying()
				and package.loose_time() >= 0.0 and not customer.has_package,
				"carrying %s" % elf.carried_package())
		package.free()
	customer.free()
	home.free()
	other_home.free()


## Grab's and Use's targets are both outlined, and neither with nothing in reach.
func _markers() -> void:
	await _reset()
	var tree := add_scene(TREE_SCENE, AHEAD * 1.2, world) as ChoppableTree
	var item := _thing(LAMP, false, Vector3(0.7, 0, -0.3))
	await wait_frames(2)
	check("Grab's target and Use's are both outlined", elf.shown_grab_target() == item
			and elf.shown_use_target() == tree and elf.outline().targets() == ([item, tree] as Array[Node3D]),
			str(elf.outline().targets()))
	tree.free()
	item.free()
	await wait_frames(2)
	check("with nothing in reach nothing is", elf.outline().targets().is_empty()
			and elf.shown_grab_target() == null and elf.shown_use_target() == null)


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


## An open box with [param count] of [param item] lying loose at [param at].
func _box(item: DeliveryItem, count: int, at: Vector3) -> Package:
	var box := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	box.open = true
	box.item = item
	box.count = count
	return _lay(box, at)


## An item (or a package of it, with [param packed]) lying loose at [param at].
func _thing(item: DeliveryItem, packed: bool, at: Vector3) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = item
	package.packed = packed
	return _lay(package, at)


func _lay(package: Package, at: Vector3) -> Package:
	package.lifetime = 0.0
	package.position = at + Vector3.UP * 0.23
	world.add_child(package)
	package.release()
	return package
