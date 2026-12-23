extends GameTest
## ItemSlots, the shared slots of the shelf (PackageCounter) and the packing
## table: from code an item, a log, an open box and a package can each stand on any
## slot and come off it again, plating puts the item on a slot in the box that
## takes its place, and something freed leaves its slot free. The shelf's
## packages() only lists sealed ones, and the table can't be worked at with
## anything but a packable item on it. Builds its own world.

const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const BIN_SCENE := "res://entities/post_office/item_bin.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const KINDS: Array[String] = ["an item", "a log", "an empty box", "a full box", "a package", "a big package"]

var lamp := load("res://data/items/lamp.tres") as DeliveryItem
var bowl := load("res://data/items/fishbowl.tres") as DeliveryItem
var wood := load("res://data/items/log.tres") as DeliveryItem
var world: Node3D
var counter: PackageCounter
var table: PackingTable
var bin: ItemBin
## The package scene's own collision layer and mask.
var layer := 0
var mask := 0


func run() -> void:
	world = make_world()
	counter = add_scene(COUNTER_SCENE, Vector3.ZERO, world) as PackageCounter
	table = add_scene(TABLE_SCENE, Vector3(8, 0, 0), world) as PackingTable
	bin = (load(BIN_SCENE) as PackedScene).instantiate() as ItemBin
	bin.item = wood
	bin.stored = true
	bin.start_stock = 5
	bin.position = Vector3(12, 0, 0)
	world.add_child(bin)
	var sample := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	layer = sample.collision_layer
	mask = sample.collision_mask
	sample.free()
	await wait_frames(3)
	check("both are in group item_slots", counter.is_in_group(&"item_slots") and table.is_in_group(&"item_slots"))
	for kind in KINDS:
		_on_and_off(counter, "the shelf", counter.slot_count - 1, kind)
		_on_and_off(table, "the table", 0, kind)
	for slots: ItemSlots in [counter, table]:
		await _plates(slots, "the shelf" if slots == counter else "the table")
		await _freed(slots, "the shelf" if slots == counter else "the table")
	_nearest_free()
	_only_packages()
	_table_rules()
	await _slot_nodes()
	world.free()
	await wait_frames(1)


## One of [param kind], lying loose in the world.
func _thing(kind: String) -> Package:
	if kind == "an empty box":
		return make_open_box(null, 0, Vector3(0, 0, 8), world)
	if kind == "a full box":
		var box := make_open_box(lamp, 1, Vector3(0, 0, 8), world)
		box.count = box.box_capacity
		return box
	var thing := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	thing.item = wood if kind == "a log" else make_big_item() if kind == "a big package" else lamp
	thing.packed = kind.ends_with("package")
	thing.position = Vector3(0, 0.3, 8)
	world.add_child(thing)
	return thing


func _on_and_off(slots: ItemSlots, where: String, i: int, kind: String) -> void:
	var label := "%s on %s" % [kind, where]
	var thing := _thing(kind)
	var inside := thing.contents()
	check("%s: it can go on, but not on a slot that isn't there" % label, slots.can_place(thing, i)
			and not slots.can_place(thing, slots.things().size()))
	check("%s: it goes on" % label, slots.place(thing, i) and slots.things()[i] == thing
			and slots.slot_of(thing) == i and thing.get_parent() == slots and not slots.free_slots().has(i),
			str(slots.things()))
	check("%s: frozen, touching nothing and not loose" % label, thing.freeze and thing.collision_layer == 0
			and thing.collision_mask == 0 and not thing.is_in_group(&"packages") and thing.lifetime == 0.0,
			"layer %d, mask %d" % [thing.collision_layer, thing.collision_mask])
	var height := ((thing.get_node(^"Shape") as CollisionShape3D).shape as BoxShape3D).size.y
	var bottom := thing.global_position + Vector3.DOWN * height * 0.5
	check("%s: its bottom rests on the slot" % label, bottom.distance_to(slots.slot_position(i)) < 0.01,
			"%s, slot at %s" % [bottom, slots.slot_position(i)])
	var other := _thing("an item")
	check("%s: the slot is taken" % label, not slots.can_place(other, i) and not slots.place(other, i)
			and other.get_parent() == world and other.is_in_group(&"packages") and slots.things()[i] == thing)
	check("%s: it can't stand there twice" % label, not slots.place(thing, 0) and slots.things().count(thing) == 1)
	check("%s: only what's there can be taken" % label, slots.take(other) == null and slots.take(null) == null)
	other.free()
	check("%s: it comes off" % label, slots.take(thing) == thing and slots.things()[i] == null
			and slots.slot_of(thing) == -1 and slots.free_slots().has(i))
	check("%s: loose again, with its own collisions" % label, thing.is_in_group(&"packages")
			and thing.collision_layer == layer and thing.collision_mask == mask and thing.freeze
			and thing.loose_time() == 0.0 and thing.lifetime == slots.package_lifetime,
			"layer %d, mask %d" % [thing.collision_layer, thing.collision_mask])
	check("%s: still what it was" % label, thing.contents() == inside)
	thing.free()


func _plates(slots: ItemSlots, where: String) -> void:
	var i := slots.things().size() - 1
	var item := _thing("an item")
	slots.place(item, i)
	var full := _thing("a full box")
	check("%s: a full box doesn't plate" % where, not slots.plate(full, i) and slots.things()[i] == item
			and full.count == full.box_capacity and full.get_parent() == world)
	full.free()
	var package := _thing("a package")
	check("%s: nor does a package" % where, not slots.plate(package, i) and slots.things()[i] == item)
	package.free()

	var box := make_open_box(bowl, 1, Vector3(0, 0, 8), world)
	check("%s: a box with room does" % where, slots.plate(box, i))
	check("%s: the item is in the box, on the slot" % where, box.contents() == ([bowl, lamp] as Array[DeliveryItem])
			and slots.things()[i] == box and box.get_parent() == slots and not box.is_in_group(&"packages")
			and box.collision_layer == 0, "%d in it" % box.count)
	check("%s: and gone as a thing of its own" % where, item.is_queued_for_deletion())
	await wait_frames(2)
	check("%s: the box is still there after" % where, slots.things()[i] == box)

	var second := make_open_box(null, 0, Vector3(0, 0, 8), world)
	check("%s: a box doesn't plate a box" % where, not slots.plate(second, i) and second.count == 0
			and slots.things()[i] == box)
	slots.take(box).free()
	check("%s: nor an empty slot" % where, not slots.plate(second, i) and second.get_parent() == world
			and slots.things()[i] == null)
	second.free()


func _freed(slots: ItemSlots, where: String) -> void:
	slots.place(_thing("an item"), 0)
	slots.things()[0].queue_free()
	await wait_frames(2)
	check("%s: a freed thing leaves its slot free" % where, slots.things()[0] == null and slots.free_slots().has(0))
	var next := _thing("an empty box")
	check("%s: and the next one goes there" % where, slots.place(next, 0) and slots.things()[0] == next)
	next.free()


func _nearest_free() -> void:
	var last := counter.slot_count - 1
	var by_last := counter.slot_position(last) + Vector3.BACK * 0.5
	check("the nearest free slot is the one in front", counter.nearest_free_slot(by_last) == last)
	var item := _thing("an item")
	counter.place(item, last)
	check("or the next one when that's taken", counter.nearest_free_slot(by_last) == last - 1)
	check("and none out of reach", counter.nearest_free_slot(by_last, 0.6) == -1)
	item.free()


## The shelf's callers (raider, lost packages) only ever hear of sealed packages.
func _only_packages() -> void:
	var item := _thing("an item")
	var box := _thing("an empty box")
	var package := _thing("a package")
	counter.place(item, 0)
	counter.place(box, 1)
	check("add_package takes the first slot that's free", counter.add_package(package)
			and counter.things()[2] == package, str(counter.things()))
	check("packages() has only the package, in its slot", counter.packages().size() == counter.slot_count
			and counter.packages()[2] == package and counter.packages().count(null) == counter.slot_count - 1,
			str(counter.packages()))
	check("the others count as taken", counter.free_slots().size() == counter.slot_count - 3)
	for kind: String in ["an item", "an empty box", "a full box"]:
		var other := _thing(kind)
		check("add_package refuses %s" % kind, not counter.add_package(other)
				and not counter.add_package_at(other, counter.slot_count - 1) and other.get_parent() == world)
		other.free()
	var lost := _thing("an empty box")
	counter.return_package(lost)
	check("an open box comes back to the ground", counter.slot_of(lost) == -1 and lost.get_parent() == world
			and flat(lost.global_position - counter.drop_position()).length() < 0.1 and not lost.freeze)
	for thing: Package in [item, box, package, lost]:
		thing.free()


func _table_rules() -> void:
	check("setup: there's wood", table.has_wood())
	var stock := bin.stock()
	for kind in KINDS:
		var thing := _thing(kind)
		var packable := kind == "an item"
		check("with no slot named the table %s %s" % ["takes" if packable else "refuses", kind],
				table.can_place(thing) == packable and table.place(thing) == packable)
		if packable:
			thing.free()
			continue
		table.place(thing, 0)
		var done := table.work(table.pack_time * 2.0 + table.craft_time * 2.0, func(made: Package) -> void: made.free())
		check("working at %s does nothing" % kind, not done and table.progress() == 0.0
				and table.current() == thing and bin.stock() == stock, "progress %.2f, %d wood" % [table.progress(), bin.stock()])
		thing.free()
	var item := _thing("an item")
	table.place(item, 0)
	table.work(table.pack_time * 0.5, Callable())
	var job := table.job()
	check("setup: half sealed", table.progress() > 0.4)
	var box := _thing("an empty box")
	check("plating at the table is a new job", table.plate(box, 0) and table.progress() == 0.0 and table.job() != job)
	box.free()


## What's outlined for a free slot stands at that slot and has something to outline.
func _slot_nodes() -> void:
	var seen: Array[Node3D] = []
	for i in counter.slot_count:
		var node := counter.slot_node(i) as MeshInstance3D
		var here := node != null and flat(node.global_position - counter.slot_position(i)).length() < 0.01
		check("shelf slot %d has its own patch there" % i, here and not seen.has(node), str(node))
		if node == null:
			continue
		seen.append(node)
		var bounds := node.global_transform * node.mesh.get_aabb()
		check("slot %d's patch is on top, inside the slot" % i, OutlineMesh.of(node.mesh) != null
				and flat(bounds.get_center() - counter.slot_position(i)).length() < 0.05
				and bounds.size.x < counter.slot_spacing and absf(bounds.end.y - counter.counter_height) < 0.02,
				str(bounds))
	check("no patch for a slot that isn't there", counter.slot_node(counter.slot_count) == null)
	var top := table.slot_node(0)
	check("the table's is its model", top != null
			and flat(top.global_position - table.slot_position(0)).length() < 0.01
			and not top.find_children("*", "MeshInstance3D", true, false).is_empty())
	var elf := add_scene("res://entities/elf/elf.tscn", Vector3(0, 0, 15), world) as Elf
	await wait_frames(2)
	for node: Node3D in [seen[0], top]:
		elf.outline().show_on([node])
		elf.outline()._process(0.0)
		check("an elf's outline can go round %s" % node.name, elf.outline().shown_count() > 0,
				"%d meshes" % elf.outline().shown_count())
