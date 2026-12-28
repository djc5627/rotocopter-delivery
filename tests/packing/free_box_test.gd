extends GameTest
## The packing table's free boxes. With nothing on it a new open box pops up there after
## refill_time, however much wood is in the bin and taking none of it, and there's only ever
## one. A box put on it first stays, with no other. Without a box anything goes on it, and a
## loose item gets the next box round it. Use has nothing to do at a table with no box.
## (table_test packs and seals an item.)
##
## A bare world (no camera): a table at the origin, a wood bin off to the side and an elf
## at the table's front facing it (-Z). The buttons are driven with touch_grab.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const BIN_SCENE := "res://entities/post_office/item_bin.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const JAR := preload("res://data/items/spore_jar.tres")
const LOG := preload("res://data/items/log.tres")
const FRONT := Vector3(0, 0, 0.9)
const WOOD_AT := Vector3(8, 0, 0)
const PARKED := Vector3(20, 0, 20)

var world: Node3D
var elf: Elf
var table: PackingTable
var wood: ItemBin


func run() -> void:
	world = make_world()
	wood = (load(BIN_SCENE) as PackedScene).instantiate() as ItemBin
	wood.item = LOG
	wood.stored = true
	wood.position = WOOD_AT
	world.add_child(wood)
	elf = add_scene(ELF_SCENE, FRONT, world) as Elf
	await wait_frames(2)
	for stock: int in [0, 3]:
		await _new_boxes(stock)
	await _lasts()
	await _quick_grabs()
	await _put_there()
	await _round_an_item()
	await _put_on()
	await _anything_on()


## One is there refill_time after the table is bare, and no second one, with
## [param stock] wood in the bin, which stays there.
func _new_boxes(stock: int) -> void:
	await _reset(stock)
	var label := "%d wood" % stock
	await _refill(-0.1)
	check("%s: not before refill_time" % label, table.is_empty())
	check("%s: Use isn't for the bare table" % label, elf.use_target() == null and elf.shown_use_target() == null,
			str(elf.use_target()))
	await until(func() -> bool: return not table.is_empty(), 0.2)
	var box := table.current()
	check("%s: after it an open, empty box is there" % label, box != null and box.is_open_box() and box.count == 0)
	if box == null:
		return
	var mesh := box.get_node(^"Mesh") as Node3D
	check("%s: it pops up" % label, mesh.scale.x < 0.5, "%.2f" % mesh.scale.x)
	await wait_seconds(table.pop_time + 0.1)
	check("%s: to its full size" % label, mesh.scale.is_equal_approx(Vector3.ONE), str(mesh.scale))
	await wait_seconds(table.refill_time * 2.0)
	check("%s: and that's all while it's there" % label, table.current() == box and _boxes() == 1, "%d boxes" % _boxes())
	await _tap()
	check("%s: Grab takes it" % label, elf.carried_package() == box and table.is_empty())
	await _refill()
	check("%s: and there's another" % label, table.current() != null and table.current() != box
			and table.current().is_open_box())
	check("%s: the bin has what it had" % label, wood.stock() == stock, "%d" % wood.stock())


## Set down on the ground, one from the table lasts, with a package's own collisions.
func _lasts() -> void:
	await _reset()
	await _refill()
	var box := table.current()
	await _tap()
	var fresh := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	elf.global_position = Vector3(5, 0, 5)
	await wait_frames(2)
	await _tap()
	await wait_seconds(fresh.lifetime + 0.5)
	check("set down, it lasts, with a package's own collisions", fresh.lifetime > 0.0 and is_instance_valid(box)
			and box.loose_time() > fresh.lifetime and box.take_in(LAMP)
			and box.collision_layer == fresh.collision_layer and box.collision_mask == fresh.collision_mask)
	fresh.free()


## Grab twice in quick succession: the box comes off and goes back, with no other.
func _quick_grabs() -> void:
	await _reset()
	await _refill()
	var box := table.current()
	await _tap()
	await _tap()
	check("two quick Grabs: the same box is back", table.current() == box and not elf.is_carrying())
	await _refill(0.3)
	check("two quick Grabs: and no other", table.current() == box and _boxes() == 1, "%d boxes" % _boxes())


## A box put there before the new one comes.
func _put_there() -> void:
	await _reset()
	var kept := make_open_box(null, 0, PARKED, world)
	check("setup: it goes on", table.place(kept))
	await _refill(0.3)
	check("a box put there stays, with no other", table.current() == kept and _boxes() == 1, "%d boxes" % _boxes())


## An item left there before the new box comes.
func _round_an_item() -> void:
	for item: DeliveryItem in [LAMP, LOG]:
		await _reset()
		table.place(_item(item))
		await _refill(-0.1)
		check("%s: it's loose until then" % item.id, table.current().is_item())
		await _refill(-table.refill_time + 0.2)
		var box := table.current()
		check("%s: the next box is round it" % item.id, box != null and box.is_open_box()
				and box.contents() == ([item] as Array[DeliveryItem]), str(box))


## A lamp goes on whole and comes off on the press.
func _put_on() -> void:
	await _reset()
	var lamp := _item(LAMP)
	elf._pick_up(lamp)
	await wait_frames(2)
	check("with a lamp the table is outlined for Grab", elf.shown_grab_target() == table.slot_node(0))
	await _tap()
	check("a lamp goes on the empty table", table.current() == lamp and not elf.is_carrying())
	check("only the lamp is outlined, for Grab", elf.shown_grab_target() == lamp
			and elf.shown_use_target() == null and elf.outline().targets() == ([lamp] as Array[Node3D]))
	await _tap()
	check("a tap takes it back", elf.carried_package() == lamp and table.is_empty())
	elf.global_position = Vector3(5, 0, 5)
	await wait_frames(2)
	await _tap()
	await wait_seconds(0.5)
	check("set down, it lies on the ground", lamp.is_in_group(&"packages") and lamp.global_position.y > 0.1
			and lamp.global_position.y < 0.4, "at %s" % lamp.global_position)


## A log, a box, full or empty, and a package go on the table too. Then Use is for the
## box of a lamp, and for nothing with the others. While there's a lamp on it a second one
## is set down. All of it in less than refill_time, before the table's own box.
func _anything_on() -> void:
	for each: String in ["a log", "an empty box", "a box of 1 lamp", "a package", "a second lamp"]:
		await _reset()
		var on_it: Package = null
		if each == "a second lamp":
			on_it = _item(LAMP)
			table.place(on_it)
		var thing: Package
		if each.contains("box"):
			thing = make_open_box(null if each == "an empty box" else LAMP, 0 if each == "an empty box" else 1, PARKED, world)
		else:
			thing = _item(LOG if each == "a log" else LAMP)
			thing.packed = each == "a package"
		var count := thing.count
		elf._pick_up(thing)
		await wait_frames(2)
		if on_it == null:
			check("%s: the table is outlined for Grab only" % each, elf.shown_grab_target() == table.slot_node(0)
					and elf.shown_use_target() == null)
			await _tap()
			check("%s goes on the table" % each, table.current() == thing and not elf.is_carrying()
					and thing.count == count)
			var use: Node3D = thing if each == "a box of 1 lamp" else null
			check("%s there: Use is for %s" % [each, use], elf.use_target() == use and elf.shown_use_target() == use,
					str(elf.use_target()))
			continue
		check("%s: nothing is outlined" % each, elf.shown_grab_target() == null and elf.shown_use_target() == null)
		await _tap()
		check("%s is set down at the table" % each, table.current() == on_it and not elf.is_carrying()
				and thing.loose_time() >= 0.0)
		check("the table itself refuses %s" % each, not table.place(thing) and thing.get_parent() == world)
	# A box in front that it fits takes a jar the table can't.
	await _reset()
	table.place(_item(LAMP))
	var box := make_open_box(JAR, 1, FRONT + Vector3(0.3, 0, -0.25), world)
	elf._pick_up(_item(JAR))
	await wait_frames(2)
	await _tap()
	check("at a full table a jar still goes in a box beside it", box.count == 2 and not elf.is_carrying())


## A new table with nothing on it and [param stock] wood in the bin, nothing lying about,
## and the elf empty-handed at the table, facing it.
func _reset(stock := 0) -> void:
	elf.touch_grab = false
	if elf.is_carrying():
		elf.carried_package().free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	if table:
		table.free()
	wood.start_stock = stock
	elf.global_position = FRONT
	elf.rotation.y = 0.0
	elf.velocity = Vector3.ZERO
	await wait_frames(2)
	table = add_scene(TABLE_SCENE, Vector3.ZERO, world) as PackingTable
	await wait_frames(2)


## Waits refill_time and [param more] seconds.
func _refill(more := 0.1) -> void:
	await wait_seconds(table.refill_time + more)


## How many open boxes there are, anywhere.
func _boxes() -> int:
	return world.find_children("*", "Package", true, false).filter(
			func(node: Node) -> bool: return (node as Package).is_open_box()).size()


## A loose [param item] far off.
func _item(item: DeliveryItem) -> Package:
	var package := ItemBin.make_item(item, load(PACKAGE_SCENE) as PackedScene, 0.0)
	package.position = PARKED + Vector3.UP * 0.23
	world.add_child(package)
	package.release()
	return package


## A tap of the elf's Grab.
func _tap() -> void:
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(2)
