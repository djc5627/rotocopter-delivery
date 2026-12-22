extends GameTest
## The elf's bag (ElfBag): walking over a loose gathered item (Package.gathered)
## puts it in the bag and frees it, even while carrying a box; every other
## loose package (a packed box, an unpacked item that wasn't gathered) only
## goes to the hands, with Grab, and never the bag; with a full bag a gathered item stays
## on the ground, and a press doesn't take it either. The icon row shows one
## slot per bag_size (item models, or discs when empty) and hides when the bag
## is empty. A beetle ignores an elf whose only load is its bag, and
## Day.day_started empties every player's bag.
##
## A bare world (no camera, so the icon row isn't turned). The loose packages
## are all laid out first, 3 m apart, so they've lain loose for
## walk_pickup_delay before the elf is put on each one.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const SPORE_JAR := "res://data/items/spore_jar.tres"
## Where the elf waits between checks, clear of every package.
const PARKED := Vector3(0, 0, 10)

var world: Node3D
var lamp: DeliveryItem
var spore_jar: DeliveryItem
var elf: Elf
var bag: ElfBag


func run() -> void:
	lamp = load(LAMP) as DeliveryItem
	spore_jar = load(SPORE_JAR) as DeliveryItem
	await wait_frames(1)
	world = make_world()
	elf = add_scene(ELF_SCENE, PARKED, world) as Elf
	bag = elf.bag()
	var first := _loose(Vector3(0, 0, 0), lamp, false, true)
	var second := _loose(Vector3(3, 0, 0), lamp, false, true)
	var box := _loose(Vector3(6, 0, 0), lamp, true, false)
	var unpacked := _loose(Vector3(9, 0, 0), lamp, false, false)
	var extra := _loose(Vector3(12, 0, 0), lamp, false, true)
	await wait_seconds(elf.walk_pickup_delay + 0.1)
	check("the elf has a bag of bag_size", bag != null and bag.size() == elf.bag_size,
			"size %d" % (bag.size() if bag else -1))
	if bag == null:
		return
	await _walk_over(first)
	await _while_carrying(second)
	await _hands_only(box, unpacked)
	await _full_bag(extra)
	await _icons()
	await _pest_ignores_bag()
	await _day_empties()


## Walking onto a gathered lamp bags it: the bag has 1, the hands are empty and
## the lamp is freed.
func _walk_over(lamp_package: Package) -> void:
	check("setup: an empty bag", bag.items().is_empty(), "%d" % bag.items().size())
	elf.global_position = flat(lamp_package.global_position)
	await wait_frames(3)
	check("walking over a gathered lamp bags it", _bag_is([lamp]), "bag %s" % [bag.items()])
	check("its hands stay empty", not elf.is_carrying(), "carrying %s" % elf.carried_package())
	check("the lamp is freed", not is_instance_valid(lamp_package), "still there")


## Carrying a box, walking onto a gathered lamp still bags it, and the box
## stays in its arms.
func _while_carrying(lamp_package: Package) -> void:
	elf.global_position = PARKED
	var carried := add_scene(PACKAGE_SCENE, PARKED, world) as Package
	elf._pick_up(carried)
	await wait_frames(2)
	elf.global_position = flat(lamp_package.global_position)
	await wait_frames(3)
	check("carrying, walking over a gathered lamp bags it", _bag_is([lamp, lamp])
			and not is_instance_valid(lamp_package), "bag %s" % [bag.items()])
	check("and the box is still carried", elf.carried_package() == carried,
			"carrying %s" % elf.carried_package())
	_empty_hands()


## Walking over a loose packed lamp box or an unpacked lamp that wasn't gathered
## takes neither, and Grab puts each in the hands, not the bag.
func _hands_only(box: Package, unpacked: Package) -> void:
	bag.clear()
	elf.global_position = flat(box.global_position)
	await wait_frames(3)
	check("walking over a packed box doesn't take it", _still_loose(box) and not elf.is_carrying())
	await _grab()
	check("a loose packed box goes to the hands", elf.carried_package() == box, "carrying %s" % elf.carried_package())
	check("not the bag", bag.items().is_empty(), "bag %s" % [bag.items()])
	_empty_hands()
	elf.global_position = flat(unpacked.global_position)
	await wait_frames(3)
	check("nor an unpacked lamp that wasn't gathered", _still_loose(unpacked) and not elf.is_carrying())
	await _grab()
	check("an unpacked lamp that wasn't gathered goes to the hands", elf.carried_package() == unpacked,
			"carrying %s" % elf.carried_package())
	check("not the bag either", bag.items().is_empty(), "bag %s" % [bag.items()])
	_empty_hands()


func _grab() -> void:
	Input.action_press("p1_grab")
	await wait_frames(2)
	Input.action_release("p1_grab")
	await wait_frames(2)


## With bag_size items bagged, a gathered lamp stays loose, the hands stay
## empty, and a press on it doesn't pick it up.
func _full_bag(lamp_package: Package) -> void:
	bag.clear()
	for i in elf.bag_size:
		bag.add(lamp)
	check("setup: a full bag", not bag.has_room() and bag.items().size() == elf.bag_size,
			"%d" % bag.items().size())
	check("setup: the lamp has lain loose long enough to be walked up",
			lamp_package.loose_time() >= elf.walk_pickup_delay, "%.2f s" % lamp_package.loose_time())
	elf.global_position = flat(lamp_package.global_position)
	await wait_frames(10)
	check("with a full bag a gathered lamp stays loose", _still_loose(lamp_package)
			and bag.items().size() == elf.bag_size, "bag %d" % bag.items().size())
	check("and the hands stay empty", not elf.is_carrying(), "carrying %s" % elf.carried_package())
	var before := elf.grab_presses
	await _grab()
	check("a press on it doesn't pick it up", elf.grab_presses == before + 1 and not elf.is_carrying()
			and _still_loose(lamp_package), "presses %d, carrying %s" % [elf.grab_presses, elf.carried_package()])
	lamp_package.queue_free()
	elf.global_position = PARKED


## The row has bag_size slots: a copy of each item's model in order, a disc in
## each empty one, over the elf at icon_height; hidden when the bag is empty.
func _icons() -> void:
	var icons := bag.get_node("Icons") as Node3D
	bag.clear()
	await wait_frames(1)
	check("the icon row is hidden with an empty bag", not icons.visible)
	bag.add(lamp)
	bag.add(spore_jar)
	await wait_frames(1)
	check("it shows once something's bagged", icons.visible)
	check("one slot per bag_size", icons.get_child_count() == elf.bag_size, "%d" % icons.get_child_count())
	var shown: Array[String] = []
	for slot in icons.get_children():
		var item := slot.get_node_or_null("Item")
		shown.append(item.scene_file_path if item else ("disc" if slot.has_node("Disc") else "?"))
	var wanted: Array[String] = [lamp.model.resource_path, spore_jar.model.resource_path]
	while wanted.size() < elf.bag_size:
		wanted.append("disc")
	check("the slots show the bag's item models, then discs", shown == wanted, "%s" % [shown])
	var lamp_copy := icons.get_child(0).get_node_or_null("Item") as Node3D
	check("item copies are at icon_scale", lamp_copy != null
			and lamp_copy.scale.is_equal_approx(Vector3.ONE * bag.icon_scale))
	var over := elf.global_position + Vector3.UP * bag.icon_height
	check("the row floats icon_height over the elf", icons.global_position.distance_to(over) < 0.01,
			"%s, wanted %s" % [icons.global_position, over])
	bag.clear()
	await wait_frames(1)
	check("and hides again once emptied", not icons.visible)


## A beetle facing the elf within spot_range ignores it with only a bagged
## lamp, and is alerted once the same elf carries a box.
func _pest_ignores_bag() -> void:
	var at := Vector3(30, 0, 0)
	var pest: Pest = (load(PEST_SCENE) as PackedScene).instantiate()
	world.add_child(pest)
	pest.start(PackedVector3Array([at]), PackedVector3Array())
	await wait_frames(2)
	pest.global_position = at
	pest.global_rotation = Vector3(0, atan2(1.0, 0.0), 0)  # facing -X
	bag.add(lamp)
	var gap := (pest.spot_range + pest.lunge_range) * 0.5
	elf.global_position = at + Vector3(-gap, 0, 0)
	await wait_frames(5)
	check("a beetle ignores an elf whose only load is its bag", pest.target() == null
			and pest.state() == Pest.State.PATROLLING, "target %s, state %d" % [pest.target(), pest.state()])
	elf._pick_up(add_scene(PACKAGE_SCENE, elf.global_position, world) as Package)
	await wait_frames(2)
	check("the same elf carrying a box is spotted", pest.target() == elf,
			"target %s, state %d" % [pest.target(), pest.state()])
	_empty_hands()
	pest.queue_free()
	elf.global_position = PARKED


## Day.day_started empties the bag.
func _day_empties() -> void:
	var day := Day.new()
	day.countdown_time = 100.0
	world.add_child(day)
	bag.clear()
	bag.add(lamp)
	bag.add(spore_jar)
	check("setup: two bagged", bag.items().size() == 2)
	day.day_started.emit()
	check("day_started empties the bag", bag.items().is_empty(), "bag %s" % [bag.items()])
	day.queue_free()


## A loose package lying at [param at] (a little above the floor, frozen), kept
## until picked up: of [param item] (null for a plain box), packed or not,
## gathered or not.
func _loose(at: Vector3, item: DeliveryItem, packed: bool, gathered: bool) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.lifetime = 0.0
	package.item = item
	package.packed = packed
	package.gathered = gathered
	package.position = at + Vector3.UP * 0.2
	world.add_child(package)
	return package


## True while [param package] is still in the world, loose.
func _still_loose(package: Package) -> bool:
	return is_instance_valid(package) and not package.is_queued_for_deletion() \
			and package.is_in_group(&"packages") and package.loose_time() >= 0.0


func _bag_is(wanted: Array) -> bool:
	var items := bag.items()
	if items.size() != wanted.size():
		return false
	for i in items.size():
		if items[i] != wanted[i]:
			return false
	return true


## Frees whatever the elf carries.
func _empty_hands() -> void:
	if elf.is_carrying():
		elf._let_go().queue_free()
