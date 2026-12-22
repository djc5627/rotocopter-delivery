extends GameTest
## Use with a load (ElfThrow). A box of 3 is dumped: three loose items in front,
## clear of each other and of walls, that never age away and don't hop into an
## empty box beside them, and the empty box stays in the hands. A second press
## within whack_cooldown doesn't throw it; one after does. An item and an empty
## box go free_throw_distance, land loose (the box upright) past their lifetime,
## and knock over a beetle or the raider in the way. Holding the button after a
## throw does nothing more.
##
## A bare world: the elf stands at the origin facing -Z, driven by touch_use.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const THIEF_SCENE := "res://entities/hazards/thief/thief.tscn"
const TREE_SCENE := "res://world/props/tree/choppable_tree.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const LOG := preload("res://data/items/log.tres")

var world: Node3D
var elf: Elf
var thrown: Array[Package] = []


func run() -> void:
	world = make_world()
	elf = add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	elf.package_thrown.connect(func(package: Package, _t: Dictionary) -> void: thrown.append(package))
	await wait_frames(3)
	await _dump()
	await _beside_a_box()
	await _at_a_wall()
	await _set_down_after()
	for boxed: bool in [false, true]:
		await _throw(boxed)
		await _hit(boxed, PEST_SCENE)
		await _hit(boxed, THIEF_SCENE)
		await _held(boxed)


func _dump() -> void:
	await _reset()
	var box := _carry_box(3)
	await _tap()
	var items := _items()
	check("a dump leaves 3 loose lamps", items.size() == 3 and items.all(func(item: Package) -> bool:
			return item.item == LAMP and item.loose_time() >= 0.0), "%d items" % items.size())
	check("and the empty box in the hands, with no throw", elf.carried_package() == box and box.is_open_box()
			and box.count == 0 and thrown.is_empty(), "carrying %s, %d in it" % [elf.carried_package(), box.count])
	# Tapping took 4 frames, well inside the cooldown.
	await _tap()
	check("a second press within whack_cooldown doesn't throw the box", elf.carried_package() == box
			and thrown.is_empty() and 8.0 / FPS < elf.whack_cooldown, "%d thrown" % thrown.size())
	await wait_seconds(1.0)
	_check_spread("after a second", items)
	check("they never age away", items.all(func(item: Package) -> bool: return item.lifetime == 0.0))
	check("their models end up where they lie", items.all(func(item: Package) -> bool:
			return (item.get_node("Mesh") as Node3D).position.length() < 0.001))
	await _tap()
	check("a press after it throws the box", not elf.is_carrying() and thrown == [box], "%s" % [thrown])


## An empty box lies where the middle item would go, and could take them all.
func _beside_a_box() -> void:
	await _reset()
	var other := make_open_box(null, 0, Vector3(0, 0, -0.95), world)
	_carry_box(3)
	await wait_frames(2)
	await _tap()
	await wait_seconds(1.0)
	var items := _items()
	check("dumped by an empty box, all 3 stay on the ground", items.size() == 3 and other.count == 0,
			"%d items, %d in the box" % [items.size(), other.count])
	var lying := items.duplicate()
	lying.append(other)
	check("and clear of it", _closest(lying) > elf.set_down_spacing - 0.1, "%.2f m apart" % _closest(lying))


## A wall 0.8 m ahead: every item lands on the elf's side of it.
func _at_a_wall() -> void:
	await _reset()
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 2, 0.2)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(0, 1, -0.9)
	world.add_child(wall)
	_carry_box(3)
	await wait_frames(2)
	await _tap()
	await wait_seconds(1.0)
	var items := _items()
	var furthest := 0.0
	for item in items:
		furthest = minf(furthest, item.global_position.z)
	check("dumped at a wall, all 3 land on this side of it", items.size() == 3 and furthest > -0.8 + 0.2,
			"%d items, furthest at z %.2f" % [items.size(), furthest])
	check("and clear of each other", _closest(items) > elf.set_down_spacing - 0.1, "%.2f m apart" % _closest(items))
	wall.free()


## Use does nothing at all in the cooldown, not even with the hands free again.
func _set_down_after() -> void:
	await _reset()
	var tree := add_scene(TREE_SCENE, Vector3(0, 0, -1.1), world) as ChoppableTree
	_carry_box(1)
	await wait_frames(2)
	await _tap()
	elf.carried_package().free()
	await wait_frames(1)
	check("setup: empty-handed, the tree is in reach", elf.use_target() == tree, "%s" % elf.use_target())
	await _tap()
	check("a press in the cooldown doesn't chop either", tree.hits() == 0, "%d hits" % tree.hits())
	await wait_seconds(elf.whack_cooldown)
	await _tap()
	check("one after it does", tree.hits() == 1, "%d hits" % tree.hits())
	tree.free()


func _throw(boxed: bool) -> void:
	await _reset()
	var package := _carry(boxed)
	var label := _label(boxed)
	var landed_at: Array[Vector3] = []
	package.landed.connect(func(at: Vector3, _collider: Object) -> void: landed_at.append(at))
	await _tap()
	check("Use throws %s" % label, thrown == [package] and package.is_flying() and not elf.is_carrying())
	await until(func() -> bool: return not landed_at.is_empty(), 3.0)
	check("%s lands free_throw_distance ahead" % label, landed_at.size() == 1
			and landed_at[0].distance_to(Vector3.FORWARD * elf.free_throw_distance) < 0.15, "%s" % [landed_at])
	await wait_seconds(1.5)
	check("%s lies loose past its lifetime" % label, is_instance_valid(package) and package.loose_time() > 1.0)
	if boxed and is_instance_valid(package):
		check("the box lies upright, still an empty box", package.global_basis.y.y > 0.99 and package.is_open_box()
				and package.count == 0, "up %s" % package.global_basis.y)


## A hazard standing 2.5 m ahead, out of whack reach, is knocked over by the throw.
func _hit(boxed: bool, scene: String) -> void:
	await _reset()
	var hazard := add_scene(scene, Vector3(0, 0, -2.5), world) as Hazard
	if hazard is Pest:
		(hazard as Pest).start(PackedVector3Array([hazard.position]), PackedVector3Array())
	else:
		(hazard as Thief).start(hazard.position, hazard.position + Vector3.FORWARD, Rect2(-1, -4, 2, 2))
	hazard.set_physics_process(false)
	var by_throw: Array[bool] = []
	hazard.knocked_down.connect(func(_at: Vector3, throw: bool) -> void: by_throw.append(throw))
	var package := _carry(boxed)
	await wait_frames(2)
	check("setup: it's up, and out of whack reach", hazard.is_active() and elf.whack_target() == null)
	await _tap()
	await until(func() -> bool: return not package.is_flying(), 3.0)
	var label := "%s thrown at %s" % [_label(boxed), "a beetle" if hazard is Pest else "the raider"]
	check("%s knocks it over" % label, by_throw == [true] and not hazard.is_active(), "%s" % [by_throw])
	await wait_seconds(1.0)
	check("%s ends up loose" % label, is_instance_valid(package) and package.loose_time() > 0.5)
	hazard.free()


## Throwing with a tree in reach, the button kept down past the cooldown.
func _held(boxed: bool) -> void:
	await _reset()
	var tree := add_scene(TREE_SCENE, Vector3(0, 0, -1.1), world) as ChoppableTree
	_carry(boxed)
	await wait_frames(2)
	elf.touch_use = true
	await wait_seconds(elf.whack_cooldown + 0.3)
	check("holding on after throwing %s does nothing more" % _label(boxed), thrown.size() == 1
			and tree.hits() == 0 and elf.use_target() == tree, "%d thrown, %d hits" % [thrown.size(), tree.hits()])
	elf.touch_use = false
	await wait_frames(2)
	tree.free()


## Checks [param items] lie apart, in front of the elf and within about 1 m.
func _check_spread(when: String, items: Array[Package]) -> void:
	var where: Array[Vector3] = []
	var near := true
	for item in items:
		var at := flat(item.global_position - elf.global_position)
		where.append(at)
		near = near and at.length() < 1.15 and elf.faces(item.global_position)
	check("%s they lie within about 1 m in front" % when, near, "%s" % [where])
	check("%s none overlap" % when, _closest(items) > elf.set_down_spacing - 0.1, "%.2f m apart" % _closest(items))


## The smallest flat distance between any two of [param packages].
func _closest(packages: Array) -> float:
	var closest := INF
	for i in packages.size():
		for j in i:
			closest = minf(closest, flat(packages[i].global_position - packages[j].global_position).length())
	return closest


func _items() -> Array[Package]:
	var found: Array[Package] = []
	for node in get_nodes_in_group(&"packages"):
		if (node as Package).is_item():
			found.append(node as Package)
	return found


func _label(boxed: bool) -> String:
	return "an empty box" if boxed else "a log"


## Puts a log or an empty box in the elf's arms, with a short lifetime that a
## throw has to clear.
func _carry(boxed: bool) -> Package:
	var package := make_open_box(null, 0, Vector3.ZERO, world) if boxed \
			else ItemBin.make_item(LOG, load(PACKAGE_SCENE) as PackedScene, 0.0)
	package.lifetime = 0.5
	elf._pick_up(package)
	return package


func _carry_box(count: int) -> Package:
	var box := make_open_box(LAMP, count, Vector3.ZERO, world)
	elf._pick_up(box)
	return box


## A tap of Use.
func _tap() -> void:
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	await wait_frames(2)


## Empty-handed at the origin facing -Z, out of any cooldown, nothing lying about.
func _reset() -> void:
	if elf.is_carrying():
		elf.carried_package().free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	await wait_seconds(elf.whack_cooldown + 0.1)
	elf.global_position = Vector3.ZERO
	elf.velocity = Vector3.ZERO
	elf.rotation.y = 0.0
	thrown.clear()
	await wait_frames(2)
