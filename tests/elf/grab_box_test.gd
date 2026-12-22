extends GameTest
## Grab and boxes (ElfGrab). At a box with items a tap takes one out and a hold
## of lift_hold_time lifts it, after which the button does nothing until it's
## pressed again; an empty box and a package come up on the press. The press
## stays with its box, and is dropped when that goes or is out of reach.
## Walking over things picks nothing up. An item goes in a box in front that it
## fits, an open box scoops up a loose item that fits, and boxes and packages
## go on a free counter slot in front. Otherwise the load is set down, clear of
## other things and of anything solid, also when the elf turns away from a
## customer. The cone is over what Grab is for, the diamond over Use's.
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
	await _tap()
	await _hold()
	await _at_once()
	await _press_dropped()
	await _press_keeps_its_box()
	await _emptied_meanwhile()
	await _two_elves()
	await _walking_over()
	await _put_in()
	await _scoop()
	await _counter()
	await _spacing()
	await _solid()
	await _table()
	await _customer()
	await _markers()


## A press and release at a box of 3, a frame apart as a touch tap can be and
## then a longer one, each give one item; nothing happens until the release.
func _tap() -> void:
	await _reset()
	var box := _box(LAMP, 3, AHEAD)
	await wait_frames(2)
	elf.touch_grab = true
	await wait_frames(1)
	elf.touch_grab = false
	await wait_frames(2)
	var taken := elf.carried_package()
	check("a one-frame tap takes one item out", taken != null and taken.is_item() and taken.item == LAMP
			and box.count == 2, "carrying %s, %d left" % [taken, box.count])
	check("the box stays where it was", flat(box.global_position - AHEAD).length() < 0.05)
	if taken:
		taken.free()
	elf.touch_grab = true
	await wait_seconds(elf.lift_hold_time - 0.1)
	check("nothing happens on the press, nor just before lift_hold_time", not elf.is_carrying()
			and box.count == 2, "carrying %s, %d left" % [elf.carried_package(), box.count])
	elf.touch_grab = false
	await wait_frames(2)
	check("letting go then takes one", elf.is_carrying() and elf.carried_package().is_item() and box.count == 1,
			"carrying %s, %d left" % [elf.carried_package(), box.count])


## A hold of lift_hold_time lifts the whole box (from the ground and from a
## counter), and keeping the button down changes nothing after.
func _hold() -> void:
	for on_counter: bool in [false, true]:
		await _reset()
		var where := "counter" if on_counter else "ground"
		var box := _box(LAMP, 3, AHEAD)
		var counter: PackageCounter = null
		if on_counter:
			counter = add_scene(COUNTER_SCENE, AHEAD, world) as PackageCounter
			counter.add_package_at(box, 1)
			elf.global_position = flat(box.global_position) - AHEAD
		await wait_frames(2)
		elf.touch_grab = true
		await wait_seconds(elf.lift_hold_time + 0.1)
		check("%s: a hold lifts the box with all 3" % where, elf.carried_package() == box and box.count == 3,
				"carrying %s, %d in it" % [elf.carried_package(), box.count])
		await wait_seconds(1.0)
		check("%s: holding on for another second changes nothing" % where, elf.carried_package() == box
				and box.count == 3)
		elf.touch_grab = false
		await wait_frames(3)
		check("%s: nor does letting go" % where, elf.carried_package() == box and box.count == 3)
		if counter:
			check("its slot is free", counter.packages().count(null) == counter.slot_count)
			counter.free()


## An empty box, a package and a loose item each come up on the press.
func _at_once() -> void:
	for each: String in ["an empty box", "a package", "an item"]:
		await _reset()
		var thing := _box(null, 0, AHEAD) if each == "an empty box" \
				else _thing(LAMP, each == "a package", AHEAD)
		await wait_frames(2)
		elf.touch_grab = true
		await wait_frames(2)
		check("%s is picked up on the press" % each, elf.carried_package() == thing and elf.grab_held(),
				"carrying %s" % elf.carried_package())
		elf.touch_grab = false
		await wait_frames(2)


## The press is dropped when the elf leaves the box, or the box goes: letting
## go or holding on then does nothing, even back in reach.
func _press_dropped() -> void:
	await _reset()
	var box := _box(LAMP, 3, AHEAD)
	await wait_frames(2)
	elf.touch_grab = true
	await wait_frames(4)
	check("setup: the press waits at the box", elf.grab().pressed_box() == box)
	elf.global_position = AHEAD + Vector3.BACK * (elf.pickup_range + 0.3)
	await wait_frames(2)
	elf.global_position = Vector3.ZERO
	await wait_seconds(elf.lift_hold_time + 0.1)
	check("leaving reach drops the hold", not elf.is_carrying() and box.count == 3)
	elf.touch_grab = false
	await wait_frames(3)
	check("and the tap", not elf.is_carrying() and box.count == 3, "%d in it" % box.count)

	elf.touch_grab = true
	await wait_frames(4)
	elf2._pick_up(box)
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(3)
	check("another elf lifting the box drops it", not elf.is_carrying() and box.count == 3
			and elf2.carried_package() == box, "%d in it" % box.count)
	elf2._let_go().free()

	box = _box(LAMP, 3, AHEAD)
	await wait_frames(2)
	elf.touch_grab = true
	await wait_frames(4)
	check("setup: a press waits at the new box", elf.grab().pressed_box() == box)
	box.free()
	await wait_seconds(elf.lift_hold_time + 0.1)
	elf.touch_grab = false
	await wait_frames(3)
	check("so does the box being freed", not elf.is_carrying() and elf.grab().pressed_box() == null)


## A nearer box turning up mid-press isn't what the press is for.
func _press_keeps_its_box() -> void:
	for tap: bool in [true, false]:
		await _reset()
		var box := _box(LAMP, 2, AHEAD)
		await wait_frames(2)
		elf.touch_grab = true
		await wait_frames(4)
		var nearer := _box(JAR, 2, AHEAD * 0.6)
		await wait_frames(4)
		check("setup: the new box is Grab's target now", elf.grab_target() == nearer)
		check("the cone stays over the pressed box", elf.target_marker_target() == box)
		if not tap:
			await wait_seconds(elf.lift_hold_time)
		elf.touch_grab = false
		await wait_frames(2)
		var got := elf.carried_package()
		if tap:
			check("the tap takes from the box it was for", got != null and got.item == LAMP and nearer.count == 2,
					"carrying %s" % got)
		else:
			check("the hold lifts the box it was for", got == box, "carrying %s" % got)


## Someone else taking the last item mid-press: a tap takes nothing, and a hold
## lifts the empty box.
func _emptied_meanwhile() -> void:
	for tap: bool in [true, false]:
		await _reset()
		var box := _box(LAMP, 1, AHEAD)
		await wait_frames(2)
		elf.touch_grab = true
		await wait_frames(4)
		box.take_out().free()
		if not tap:
			await wait_seconds(elf.lift_hold_time)
		elf.touch_grab = false
		await wait_frames(2)
		check("emptied meanwhile, a %s" % ("tap takes nothing" if tap else "hold lifts the empty box"),
				elf.carried_package() == (null if tap else box), "carrying %s" % elf.carried_package())


## Two elves at one thing, pressing on the same frame: one gets it.
func _two_elves() -> void:
	for what: String in ["package", "last item", "whole box"]:
		await _reset()
		elf2.global_position = AHEAD * 2.0
		elf2.rotation.y = PI
		var thing := _thing(LAMP, true, AHEAD) if what == "package" else _box(LAMP, 1, AHEAD)
		await wait_frames(2)
		elf.touch_grab = true
		elf2.touch_grab = true
		await wait_seconds(elf.lift_hold_time + 0.1 if what == "whole box" else 0.05)
		elf.touch_grab = false
		elf2.touch_grab = false
		await wait_frames(3)
		var carrying := int(elf.is_carrying()) + int(elf2.is_carrying())
		check("two elves at once, %s: only one gets it" % what, carrying == 1 and elf.is_carrying()
				and (what == "last item" or elf.carried_package() == thing)
				and (what != "last item" or thing.count == 0),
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
	check("nor is anything put in it", held.count == 1 and not elf.is_carrying(), "%d in it" % held.count)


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


## A lamp goes in a box of lamps in front (on the ground or a counter), and its
## package is gone. At a box of jars, a full one, or one behind, it's set down.
func _put_in() -> void:
	await _reset()
	var box := _box(LAMP, 1, AHEAD)
	var item := _thing(LAMP, false, PARKED)
	elf._pick_up(item)
	await wait_frames(2)
	check("the cone is over the box it fits", elf.target_marker_target() == box)
	await _press()
	check("a lamp goes in a box of lamps", box.count == 2 and not elf.is_carrying(), "%d in it" % box.count)
	check("and its package is gone", not is_instance_valid(item))

	for each: String in ["of jars", "that's full", "behind"]:
		await _reset()
		box = _box(JAR if each == "of jars" else LAMP, 3 if each == "that's full" else 1,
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
	box = _box(null, 0, PARKED)
	counter.add_package_at(box, 1)
	elf.global_position = flat(box.global_position) - AHEAD
	elf._pick_up(_thing(LAMP, false, PARKED))
	await wait_frames(2)
	await _press()
	check("it goes in a box on the counter", box.count == 1 and box.item == LAMP and not elf.is_carrying())
	counter.take(box).free()
	item = _thing(LAMP, false, PARKED)
	elf._pick_up(item)
	await wait_frames(2)
	await _press()
	check("but an item never goes on the counter itself", counter.packages().count(null) == counter.slot_count
			and not elf.is_carrying() and is_instance_valid(item))
	counter.free()


## A carried box of 2 lamps scoops up a loose lamp in front, not a jar, a
## sealed lamp or a lamp behind; an empty one takes anything.
func _scoop() -> void:
	await _reset()
	var box := _box(LAMP, 2, PARKED)
	elf._pick_up(box)
	var item := _thing(LAMP, false, AHEAD)
	await wait_frames(2)
	check("the cone is over the lamp it would scoop", elf.target_marker_target() == item)
	await _press()
	check("a box of 2 lamps scoops up a third", elf.carried_package() == box and box.count == 3
			and not is_instance_valid(item), "%d in it" % box.count)
	for each: String in ["a jar", "a package of a lamp", "a lamp behind"]:
		await _reset()
		box = _box(LAMP, 2, PARKED)
		elf._pick_up(box)
		item = _thing(JAR if each == "a jar" else LAMP, each == "a package of a lamp",
				-AHEAD if each == "a lamp behind" else AHEAD)
		await wait_frames(2)
		await _press()
		check("it doesn't scoop up %s: it's set down" % each, not elf.is_carrying() and box.count == 2
				and is_instance_valid(item), "%d in it" % box.count)
	await _reset()
	box = _box(null, 0, PARKED)
	elf._pick_up(box)
	_thing(JAR, false, AHEAD)
	await wait_frames(2)
	await _press()
	check("an empty box scoops up a jar", elf.carried_package() == box and box.count == 1 and box.item == JAR)


## A filled box, an empty one and a package each go on the free slot nearest in
## front. Facing away, or with the counter full, they go on the ground.
func _counter() -> void:
	await _reset()
	var counter := add_scene(COUNTER_SCENE, AHEAD, world) as PackageCounter
	for each: String in ["a filled box", "an empty box", "a package"]:
		var thing: Package = _thing(LAMP, true, PARKED) if each == "a package" \
				else _box(LAMP if each == "a filled box" else null, 2 if each == "a filled box" else 0, PARKED)
		elf.global_position = flat(counter.slot_position(2)) - AHEAD
		elf.rotation.y = 0.0
		elf._pick_up(thing)
		await wait_frames(2)
		check("%s: the cone is over the counter" % each, elf.target_marker_target() == counter)
		await _press()
		check("%s goes on the slot in front" % each, counter.packages()[2] == thing and not elf.is_carrying(),
				"slots %s" % [counter.packages()])
		counter.take(thing)
		elf._pick_up(thing)
		elf.rotation.y = PI
		await wait_frames(2)
		await _press()
		check("%s goes on the ground when the elf faces away" % each, not elf.is_carrying()
				and not counter.packages().has(thing) and thing.loose_time() >= 0.0
				and thing.global_position.z > elf.global_position.z)
		thing.free()
	# The slot in front taken: the next nearest in the cone, if in reach.
	counter.add_package_at(_box(null, 0, PARKED), 2)
	check("a taken slot takes nothing more", not counter.add_package_at(elf2.carried_package(), 2)
			and not counter.add_package_at(_box(null, 0, PARKED), 2)
			and not counter.add_package_at(_box(null, 0, PARKED), counter.slot_count))
	while counter.has_room():
		counter.add_package(_box(null, 0, PARKED))
	var extra := _thing(LAMP, true, PARKED)
	elf.global_position = flat(counter.slot_position(2)) + Vector3.BACK * 0.65
	elf.rotation.y = 0.0
	elf._pick_up(extra)
	await wait_frames(2)
	await _press()
	await wait_seconds(0.5)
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


## An open box at an empty table is set down (the table takes no boxes yet), a
## packable item goes on it, and facing away the item goes on the ground.
func _table() -> void:
	for count: int in [0, 1]:
		await _reset()
		var table := add_scene(TABLE_SCENE, AHEAD * 1.1, world) as PackingTable
		var box := _box(LAMP if count else null, count, PARKED)
		elf._pick_up(box)
		await wait_frames(2)
		check("setup: the empty table is in reach in front", elf.faces(table.global_position)
				and flat(table.global_position - elf.global_position).length() <= elf.pickup_range)
		await _press()
		check("an open box with %d in it is set down at an empty table" % count, not elf.is_carrying()
				and table.is_empty() and box.loose_time() >= 0.0 and box.count == count)
		table.free()
	await _reset()
	var table := add_scene(TABLE_SCENE, AHEAD * 1.1, world) as PackingTable
	var item := _thing(LAMP, false, PARKED)
	elf._pick_up(item)
	elf.rotation.y = PI
	await wait_frames(2)
	await _press()
	check("facing away from the table, an item is set down", not elf.is_carrying() and table.is_empty())
	elf._pick_up(item)
	elf.rotation.y = 0.0
	await wait_frames(2)
	await _press()
	check("facing it, the item goes on", table.current() == item and not elf.is_carrying())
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


## The diamond is over the tree Use would chop while the cone is over the lamp
## Grab would take. Over one thing they're marker_side_gap apart.
func _markers() -> void:
	await _reset()
	var tree := add_scene(TREE_SCENE, AHEAD * 1.2, world) as ChoppableTree
	var item := _thing(LAMP, false, Vector3(0.7, 0, -0.3))
	await wait_frames(2)
	var cone := elf.get_node("Reach/TargetMarker") as Node3D
	var diamond := elf.get_node("Reach/UseMarker") as Node3D
	check("the cone is over Grab's target, the diamond over Use's", elf.target_marker_target() == item
			and elf.use_marker_target() == tree and cone.visible and diamond.visible
			and flat(cone.global_position - item.global_position).length() < 0.05
			and flat(diamond.global_position - tree.global_position).length() < 0.05,
			"cone %s, diamond %s" % [elf.target_marker_target(), elf.use_marker_target()])
	elf.reach()._place_markers(tree, tree)
	var apart := flat(diamond.global_position - cone.global_position).length()
	check("over one thing they stand side by side", absf(apart - elf.marker_side_gap) < 0.01 and apart > 0.2,
			"%.2f m apart" % apart)
	tree.free()
	item.free()
	await wait_frames(2)
	check("with nothing in reach both hide", not cone.visible and not diamond.visible
			and elf.target_marker_target() == null and elf.use_marker_target() == null)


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
