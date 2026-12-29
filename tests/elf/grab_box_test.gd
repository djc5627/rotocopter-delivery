extends GameTest
## Grab, packages and items (ElfGrab). A press picks up a
## package or an item, and holding on or letting go changes nothing after.
## Walking over things picks nothing up. A package goes on a
## free slot in front (grab_slots_test has the rest).
## Otherwise the load is set down, clear of other things and of anything solid,
## also when the elf turns away from a customer. What Grab is for and what Use is
## for are both outlined.
##
## A bare world (no camera): the elf stands at the origin facing -Z, a second
## one is parked far off, and each part makes its own things. The buttons are
## driven with touch_grab.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const TREE_SCENE := "res://world/props/tree/choppable_tree.tscn"
const LAMP := preload("res://data/items/lamp.tres")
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
	await _counter()
	await _spacing()
	await _solid()
	await _customer()
	await _markers()


## A package and a loose item each come up on the
## press. Holding on for a second, and letting go, change nothing.
func _at_once() -> void:
	for each: String in ["a package", "an item"]:
		await _reset()
		var thing := _thing(LAMP, each == "a package", AHEAD)
		await wait_frames(2)
		check("%s: the outline is round it" % each, elf.shown_grab_target() == thing)
		elf.touch_grab = true
		await wait_frames(2)
		check("%s is picked up on the press" % each, elf.carried_package() == thing and elf.grab_held(),
				"carrying %s" % elf.carried_package())
		await wait_seconds(1.0)
		check("%s: holding on changes nothing" % each, elf.carried_package() == thing)
		elf.touch_grab = false
		await wait_frames(3)
		check("%s: nor does letting go" % each, elf.carried_package() == thing)


## Two elves at one thing, pressing on the same frame: one gets it.
func _two_elves() -> void:
	for what: String in ["package", "item"]:
		await _reset()
		elf2.global_position = AHEAD * 2.0
		elf2.rotation.y = PI
		var thing := _thing(LAMP, what == "package", AHEAD)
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
	# And neither takes from the other's arms.
	await _reset()
	elf2.global_position = AHEAD * 1.5
	elf2.rotation.y = PI
	var held := _thing(LAMP, false, PARKED)
	elf2._pick_up(held)
	await wait_frames(2)
	await _press()
	check("an item in another elf's arms can't be taken", elf2.carried_package() == held
			and not elf.is_carrying())
	elf._pick_up(_thing(LAMP, false, PARKED))
	await wait_frames(2)
	check("setup: the lamp would stack on it, in reach", elf2.can_stack(elf.carried_package())
			and flat(held.global_position - elf.global_position).length() < elf.pickup_range)
	await _press()
	await wait_seconds(0.3)
	check("a press sets a lamp down, and it doesn't go in their arms", elf2.carried_packages().size() == 1
			and not elf.is_carrying())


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


## A package goes on the free slot nearest in
## front, and on the ground facing away or with the counter full. The counter's own
## add_package refuses all but packages.
func _counter() -> void:
	await _reset()
	var counter := add_scene(COUNTER_SCENE, AHEAD, world) as PackageCounter
	var thing := _thing(LAMP, true, PARKED)
	elf.global_position = flat(counter.slot_position(2)) - AHEAD
	elf.rotation.y = 0.0
	elf._pick_up(thing)
	await wait_frames(2)
	check("the outline is round the slot in front", elf.shown_grab_target() == counter.slot_node(2),
			str(elf.shown_grab_target()))
	await _press()
	check("a package goes on the slot in front", counter.thing_at(2) == thing and not elf.is_carrying(),
			"slots %s" % [counter.things()])
	counter.take(thing)
	elf._pick_up(thing)
	elf.rotation.y = PI
	await wait_frames(2)
	await _press()
	check("and on the ground when the elf faces away", not elf.is_carrying()
			and not counter.things().has(thing) and thing.loose_time() >= 0.0
			and thing.global_position.z > elf.global_position.z)
	thing.free()
	var item := _thing(LAMP, false, PARKED)
	check("it refuses a loose item", not counter.add_package(item))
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
		var box := _thing(LAMP, i % 2 == 0, PARKED)
		box.rotation = Vector3(0.6, 0.3, 0.9)
		elf._pick_up(box)
		# As a press does with nothing in reach to stack.
		elf.grab()._set_down()
		boxes.append(box)
	await wait_seconds(0.5)
	var back := boxes[0].global_position.z + boxes[0].body_size().z * 0.5
	check("the first's back is where an item set_down_distance ahead has its", absf(boxes[0].global_position.x) < 0.05
			and absf(back - (Package.ITEM_SIZE.z * 0.5 - elf.set_down_distance)) < 0.05, "at %s" % boxes[0].global_position)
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
	var box := _thing(LAMP, true, PARKED)
	elf._pick_up(box)
	await wait_frames(2)
	await _press()
	await wait_seconds(0.3)
	var half := box.box_size().z * 0.5
	check("a box isn't set down in or behind a wall", not elf.is_carrying()
			and box.global_position.z > wall.position.z + 0.05 + half - 0.03, "at %s" % box.global_position)
	wall.free()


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
		for held in each.carried_packages():
			held.free()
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
	await after_grab()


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
