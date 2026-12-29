extends GameTest
## ItemSlots, the shared slots of the shelf (PackageCounter) and the packing
## table: from code a package can stand on any
## slot and come off it again, and so can a pile of up to pile_size loose items, put there one by
## one. A slot has one or the other. Something freed leaves its slot free. The shelf's
## packages() only lists sealed ones, and the table stays empty by itself. Builds its own world.

const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const KINDS: Array[String] = ["a package", "a big package"]

var lamp := load("res://data/items/lamp.tres") as DeliveryItem
var bowl := load("res://data/items/fishbowl.tres") as DeliveryItem
var wood := load("res://data/items/log.tres") as DeliveryItem
var world: Node3D
var counter: PackageCounter
var table: PackingTable
## The package scene's own collision layer and mask.
var layer := 0
var mask := 0


func run() -> void:
	world = make_world()
	counter = add_scene(COUNTER_SCENE, Vector3.ZERO, world) as PackageCounter
	table = add_scene(TABLE_SCENE, Vector3(8, 0, 0), world) as PackingTable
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
		await _piles(slots, "the shelf" if slots == counter else "the table")
		await _freed(slots, "the shelf" if slots == counter else "the table")
	_nearest_free()
	_only_packages()
	await _table_rules()
	await _slot_nodes()
	world.free()
	await wait_frames(1)


## One of [param kind], lying loose in the world.
func _thing(kind: String) -> Package:
	var thing := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	thing.item = wood if kind == "a log" else make_big_item() if kind == "a big package" else lamp
	thing.packed = kind.ends_with("package")
	thing.position = Vector3(0, 0.3, 8)
	world.add_child(thing)
	return thing


func _on_and_off(slots: ItemSlots, where: String, i: int, kind: String) -> void:
	var label := "%s on %s" % [kind, where]
	var thing := _thing(kind)
	var item := thing.item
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
	var other := _thing("a package")
	check("%s: the slot is taken" % label, not slots.can_place(other, i) and not slots.place(other, i)
			and other.get_parent() == world and other.is_in_group(&"packages") and slots.things()[i] == thing)
	var loose := _thing("an item")
	check("%s: an item can't go on it either, nor stand by itself as a package does" % label, not slots.can_put_item(i)
			and not slots.put_item(loose, i) and not slots.place(loose, i) and loose.is_in_group(&"packages"))
	loose.free()
	check("%s: it can't stand there twice" % label, not slots.place(thing, 0) and slots.things().count(thing) == 1)
	check("%s: only what's there can be taken" % label, slots.take(other) == null and slots.take(null) == null)
	other.free()
	check("%s: it comes off" % label, slots.take(thing) == thing and slots.things()[i] == null
			and slots.slot_of(thing) == -1 and slots.free_slots().has(i))
	check("%s: loose again, with its own collisions" % label, thing.is_in_group(&"packages")
			and thing.collision_layer == layer and thing.collision_mask == mask and thing.freeze
			and thing.loose_time() == 0.0 and thing.lifetime == slots.package_lifetime,
			"layer %d, mask %d" % [thing.collision_layer, thing.collision_mask])
	check("%s: still what it was" % label, thing.item == item and thing.is_sealed())
	thing.free()


func _piles(slots: ItemSlots, where: String) -> void:
	var i := slots.things().size() - 1
	var first := _thing("an item")
	check("%s: a loose item goes on a free slot, but not on one that isn't there" % where, slots.can_put_item(i)
			and not slots.can_put_item(i + 1) and not slots.can_put_item(-1) and not slots.put_item(first, i + 1)
			and slots.put_item(first, i))
	var pile := slots.thing_at(i)
	check("%s: as a pile of one" % where, pile != null and pile.is_pile() and pile.contents() == ([lamp] as Array[DeliveryItem])
			and not pile.is_item() and not pile.is_sealed())
	if pile == null:
		return
	check("%s: the item is out of play at once" % where, not first.is_in_group(&"packages") and first.is_queued_for_deletion())
	check("%s: the pile is frozen, touches nothing and isn't loose" % where, pile.freeze and pile.collision_layer == 0
			and pile.collision_mask == 0 and not pile.is_in_group(&"packages"))
	var holder := pile.get_node(^"Mesh/Pile") as Node3D
	check("%s: it rests on the slot" % where, holder.global_position.distance_to(slots.slot_position(i)) < 0.01,
			"%s, slot at %s" % [holder.global_position, slots.slot_position(i)])
	var package := _thing("a package")
	check("%s: no package goes on a pile, nor counts as an item" % where, not slots.place(package, i)
			and not slots.put_item(package, i) and package.is_in_group(&"packages"))
	package.free()
	check("%s: two more go on" % where, slots.put_item(_thing("a log"), i) and slots.put_item(_thing("an item"), i)
			and slots.thing_at(i) == pile and pile.contents() == ([lamp, wood, lamp] as Array[DeliveryItem]))
	var fourth := _thing("an item")
	check("%s: a fourth doesn't" % where, not slots.can_put_item(i) and not slots.put_item(fourth, i)
			and pile.count == pile.pile_size and fourth.is_in_group(&"packages"))
	fourth.free()
	check("%s: take() leaves a pile" % where, slots.take(pile) == null and slots.thing_at(i) == pile)
	var items := slots.take_pile(i)
	check("%s: take_pile() gives the same items, in order, and frees the slot" % where, items.size() == 3
			and items.all(func(each: Package) -> bool: return each.is_item()) and items[0].item == lamp
			and items[1].item == wood and items[2].item == lamp and slots.thing_at(i) == null
			and pile.is_queued_for_deletion(), str(items))
	for each in items:
		each.free()
	check("%s: and then there's none to take" % where, slots.take_pile(i).is_empty())
	await wait_frames(2)


func _freed(slots: ItemSlots, where: String) -> void:
	slots.put_item(_thing("an item"), 0)
	slots.things()[0].queue_free()
	await wait_frames(2)
	check("%s: a freed thing leaves its slot free" % where, slots.things()[0] == null and slots.free_slots().has(0))
	var next := _thing("a package")
	check("%s: and the next one goes there" % where, slots.place(next, 0) and slots.things()[0] == next)
	next.free()


func _nearest_free() -> void:
	var last := counter.slot_count - 1
	var by_last := counter.slot_position(last) + Vector3.BACK * 0.5
	check("the nearest free slot is the one in front", counter.nearest_free_slot(by_last) == last)
	var item := _thing("a package")
	counter.place(item, last)
	check("or the next one when that's taken", counter.nearest_free_slot(by_last) == last - 1)
	check("and none out of reach", counter.nearest_free_slot(by_last, 0.6) == -1)
	item.free()


## The shelf's callers (raider, lost packages) only ever hear of sealed packages.
func _only_packages() -> void:
	var package := _thing("a package")
	put_on(counter, 0, [lamp])
	check("add_package takes the first slot that's free", counter.add_package(package)
			and counter.things()[1] == package, str(counter.things()))
	check("packages() has only the package, in its slot", counter.packages().size() == counter.slot_count
			and counter.packages()[1] == package and counter.packages().count(null) == counter.slot_count - 1,
			str(counter.packages()))
	check("the pile counts as taken", counter.free_slots().size() == counter.slot_count - 2)
	var other := _thing("an item")
	check("add_package refuses an item", not counter.add_package(other)
			and not counter.add_package_at(other, counter.slot_count - 1) and other.get_parent() == world)
	other.free()
	package.free()
	counter.thing_at(0).free()


func _table_rules() -> void:
	await wait_seconds(1.0)
	check("the empty table stays empty", table.is_empty(), str(table.current()))
	var thing := _thing("a package")
	check("with no slot named the table takes a package", table.can_place(thing) and table.place(thing)
			and table.current() == thing)
	thing.free()


## What's outlined for a free slot stands at that slot and has something to outline.
func _slot_nodes() -> void:
	# As at the post office: 1.1 m apart.
	var office := (load("res://entities/post_office/post_office.tscn") as PackedScene).instantiate()
	var sample := (load("res://entities/package/package.tscn") as PackedScene).instantiate() as Package
	for shelf: PackageCounter in office.find_children("PackageCounter*", "PackageCounter", true, false):
		check("%s: boxes side by side don't touch" % shelf.name, shelf.slot_spacing > sample.body_size().x + 0.1)
	sample.free()
	office.free()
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
