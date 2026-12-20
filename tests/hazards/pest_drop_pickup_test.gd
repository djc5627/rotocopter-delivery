extends GameTest
## A beetle's dropped item: a box thrown point blank at a beetle with a
## drop_item knocks it over and it drops one loose unpacked item (as a whack
## does, see pest_drop_test.gd); an elf walking over it carries it and can put
## it on a packing table; one nobody touches is gone after drop_lifetime.
##
## A bare world (a floor, no safe zones), beetles on one-point routes with an
## edge, so they flee off after dropping.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const LAMP := "res://data/items/lamp.tres"

var world: Node3D
var lamp: DeliveryItem
var knocks: Array[bool] = []


func run() -> void:
	lamp = load(LAMP) as DeliveryItem
	await wait_frames(1)
	world = make_world()
	await _thrown_then_picked_up()
	await _vanishes()


## A box thrown from inside its BonkZone knocks it over (by throw): within 1 s
## one loose unpacked lamp lies within 2 m of it. An elf walking onto it
## carries it, and a press puts it on the packing table in front.
func _thrown_then_picked_up() -> void:
	var at := Vector3(0, 0, 0)
	var pest := _add_pest(at, Vector3(0, 0, -6))
	var from := at + Vector3(0, 0.8, -0.3)
	var zone := (pest.get_node("BonkZone/Shape") as CollisionShape3D).shape as CylinderShape3D
	var thrown: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	thrown.lifetime = 0.0
	world.add_child(thrown)
	thrown.launch(from, Vector3(0, 1.0, 5.0))
	await wait_frames(2)
	check("a box thrown point blank knocks it over, by throw", flat(from - at).length() < zone.radius
			and knocks == [true] and pest.state() == Pest.State.DOWN,
			"knocks %s, state %d" % [knocks, pest.state()])
	await wait_seconds(1.0 - 2.0 / FPS)
	var drops := _lamps_near(at, 2.0)
	check("within 1 s one loose unpacked lamp lies within 2 m of it", drops.size() == 1
			and _unpacked_lamps().size() == 1, "%d near, %d in all" % [drops.size(), _unpacked_lamps().size()])
	if drops.size() != 1:
		return
	var drop := drops[0]
	var table: PackingTable = add_scene(TABLE_SCENE, flat(drop.global_position) + Vector3(0, 0, -1.1), world)
	# Just beside it, then onto it, facing the table.
	var elf: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = flat(drop.global_position) + Vector3(elf.walk_pickup_range + 0.5, 0, 0)
	world.add_child(elf)
	elf.rotation.y = 0.0
	await wait_frames(3)
	check("setup: not carrying beside it", not elf.is_carrying())
	elf.global_position = flat(drop.global_position)
	await until(func() -> bool: return elf.is_carrying(), 0.5)
	check("an elf on the dropped lamp carries it", elf.carried_package() == drop,
			"carrying %s" % elf.carried_package())
	await _press()
	check("and a press puts it on the packing table", table.current() == drop and not elf.is_carrying(),
			"on the table %s" % table.current())


## A beetle with a short drop_lifetime, knocked over: its lamp still lies there
## just before drop_lifetime, and is gone after it (and its shrink).
func _vanishes() -> void:
	var at := Vector3(8, 0, 0)
	var pest := _add_pest(at, at + Vector3(0, 0, -6))
	pest.drop_lifetime = 1.0
	pest.knock_down(Vector3.RIGHT)
	var landed := func() -> bool: return not _lamps_near(at, 2.0).is_empty()
	await until(landed, 1.0)
	var drops := _lamps_near(at, 2.0)
	check("it dropped a lamp", drops.size() == 1, "%d" % drops.size())
	if drops.size() != 1:
		return
	var drop := drops[0]
	check("lasting drop_lifetime", is_equal_approx(drop.lifetime, pest.drop_lifetime),
			"lifetime %.1f" % drop.lifetime)
	await wait_seconds(pest.drop_lifetime - drop.loose_time() - 0.2)
	check("still there just before drop_lifetime", is_instance_valid(drop) and not drop.is_queued_for_deletion())
	await wait_seconds(0.4)
	check("gone after drop_lifetime", not is_instance_valid(drop) or drop.is_queued_for_deletion())


func _lamps_near(at: Vector3, reach: float) -> Array[Package]:
	var result: Array[Package] = []
	for package in _unpacked_lamps():
		if package.loose_time() >= 0.0 and flat(package.global_position - at).length() <= reach:
			result.append(package)
	return result


func _unpacked_lamps() -> Array[Package]:
	var result: Array[Package] = []
	for node in get_nodes_in_group(&"packages"):
		var package := node as Package
		if package and not package.is_queued_for_deletion() and package.item == lamp and not package.packed:
			result.append(package)
	return result


## A beetle with the lamp as drop_item at [param at] on a route of just that
## point, with one edge.
func _add_pest(at: Vector3, edge: Vector3) -> Pest:
	var pest: Pest = (load(PEST_SCENE) as PackedScene).instantiate()
	pest.drop_item = lamp
	world.add_child(pest)
	pest.knocked_down.connect(func(_at: Vector3, by_throw: bool) -> void: knocks.append(by_throw))
	pest.start(PackedVector3Array([at]), PackedVector3Array([edge]))
	pest.global_position = at
	return pest


func _press() -> void:
	Input.action_press("p1_act")
	await wait_frames(2)
	Input.action_release("p1_act")
	await wait_frames(2)
