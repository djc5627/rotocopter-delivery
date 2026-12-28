extends GameTest
## The packing table's boxes and their wood. With nothing on it a new open box pops up
## there after refill_time, for exactly one wood from the wood bin, however fast the last
## one is taken. With no wood there's none: it says "Needs wood!" once, and again when an
## elf presses Use at it, and the next log to reach the bin becomes a box at once. A box put
## on it, as one kept overnight is, costs nothing. Without a box anything goes on it, and a
## loose item gets the next box round it. A whack comes before the table. (table_test packs
## and seals an item, box_keeper_test keeps boxes overnight.)
##
## A bare world (no camera): a table at the origin, a wood bin off to the side and an elf
## at the table's front facing it (-Z). The buttons are driven with touch_grab and
## touch_use.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const BIN_SCENE := "res://entities/post_office/item_bin.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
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
	wood = _bin(LOG, WOOD_AT, world)
	elf = add_scene(ELF_SCENE, FRONT, world) as Elf
	await wait_frames(2)
	await _new_boxes()
	await _quick_grabs()
	await _no_wood()
	await _put_there()
	await _round_an_item()
	await _put_on()
	await _anything_on()
	await _whack_first()
	await _which_bin()


## One is there refill_time after the table is bare, for one wood, and no second one.
func _new_boxes() -> void:
	await _reset()
	await _refill(-0.1)
	check("not before refill_time", table.is_empty() and wood.stock() == wood.start_stock)
	await until(func() -> bool: return not table.is_empty(), 0.2)
	var box := table.current()
	check("after it an open, empty box is there", box != null and box.is_open_box() and box.count == 0)
	check("for one wood", wood.stock() == wood.start_stock - 1, "%d wood" % wood.stock())
	var mesh := box.get_node(^"Mesh") as Node3D
	check("it pops up", mesh.scale.x < 0.5, "%.2f" % mesh.scale.x)
	await wait_seconds(table.pop_time + 0.1)
	check("to its full size", mesh.scale.is_equal_approx(Vector3.ONE), str(mesh.scale))
	await wait_seconds(table.refill_time * 2.0)
	check("and that's all while it's there", table.current() == box and wood.stock() == wood.start_stock - 1
			and elf.shown_use_target() == null and _popups() == 0)
	await _tap()
	check("Grab takes it", elf.carried_package() == box and table.is_empty())
	await _refill()
	check("and there's another, for one more", table.current() != null and table.current() != box
			and wood.stock() == wood.start_stock - 2, "%d wood" % wood.stock())
	# It lasts, with a package's own collisions.
	var fresh := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	elf.global_position = Vector3(5, 0, 5)
	await wait_frames(2)
	await _tap()
	await wait_seconds(fresh.lifetime + 0.5)
	check("set down, it lasts, with a package's own collisions", fresh.lifetime > 0.0 and is_instance_valid(box)
			and box.loose_time() > fresh.lifetime and box.take_in(LAMP)
			and box.collision_layer == fresh.collision_layer and box.collision_mask == fresh.collision_mask)
	fresh.free()


## Grab twice in quick succession: the box comes off and goes back, for no wood.
func _quick_grabs() -> void:
	await _reset()
	await _refill()
	var box := table.current()
	await _tap()
	await _tap()
	check("two quick Grabs: the same box is back", table.current() == box and not elf.is_carrying())
	await _refill(0.3)
	check("two quick Grabs: for no more wood", table.current() == box and wood.stock() == wood.start_stock - 1,
			"%d wood" % wood.stock())


## With no wood: one popup, then one for each press, however long it's held. The next log
## makes a box.
func _no_wood() -> void:
	await _reset(0)
	await _refill()
	check("no wood: no box, and it says so", table.is_empty() and _popups() == 1, "%d" % _popups())
	check("no wood: the table is outlined for Use", elf.shown_use_target() == table)
	await wait_seconds(3.0)
	check("no wood: only once", _popups() == 0, "%d" % _popups())
	elf.touch_use = true
	await wait_frames(2)
	check("no wood: a press has it say so again", _popups() == 1, "%d" % _popups())
	check("no wood: it isn't a swing", is_zero_approx(elf._whack_cooldown_left)
			and flat(elf.global_position - FRONT).length() < 0.02)
	await wait_seconds(0.5)
	check("no wood: once, however long it's held", _popups() == 1 and elf.pack().target() == null, "%d" % _popups())
	elf.touch_use = false
	wood.deposit(1)
	await wait_frames(3)
	check("the next log is a box at once", table.current() != null and table.current().is_open_box()
			and wood.stock() == 0, "%d wood" % wood.stock())
	await wait_seconds(2.0)
	check("with it there, no popup", _popups() == 0)


## A box put there before the new one comes, as one kept overnight is.
func _put_there() -> void:
	await _reset()
	var kept := make_open_box(null, 0, PARKED, world)
	check("setup: it goes on", table.place(kept))
	await _refill(0.3)
	check("a box put there costs no wood", table.current() == kept and wood.stock() == wood.start_stock,
			"%d wood" % wood.stock())


## An item left there while there was no wood.
func _round_an_item() -> void:
	for item: DeliveryItem in [LAMP, LOG]:
		await _reset(0)
		table.place(_item(item))
		await _refill()
		check("%s, no wood: it stays loose, with no popup" % item.id, table.current().is_item() and _popups() == 0)
		wood.deposit(1)
		await wait_frames(3)
		var box := table.current()
		check("%s: the next box is round it" % item.id, box != null and box.is_open_box()
				and box.contents() == ([item] as Array[DeliveryItem]) and wood.stock() == 0, str(box))


## A lamp goes on whole and comes off on the press.
func _put_on() -> void:
	await _reset(0)
	var lamp := _item(LAMP)
	elf._pick_up(lamp)
	await wait_frames(2)
	check("with a lamp the table is outlined for Grab", elf.shown_grab_target() == table.slot_node(0))
	await _tap()
	check("a lamp goes on the empty table", table.current() == lamp and not elf.is_carrying())
	check("Grab is for the lamp, Use for the table, both outlined", elf.shown_grab_target() == lamp
			and elf.shown_use_target() == table and elf.outline().targets() == ([lamp, table] as Array[Node3D]))
	await _tap()
	check("a tap takes it back", elf.carried_package() == lamp and table.is_empty())
	elf.global_position = Vector3(5, 0, 5)
	await wait_frames(2)
	await _tap()
	await wait_seconds(0.5)
	check("set down, it lies on the ground", lamp.is_in_group(&"packages") and lamp.global_position.y > 0.1
			and lamp.global_position.y < 0.4, "at %s" % lamp.global_position)


## A log, a box, full or empty, and a package go on the table too, with no popup.
## Then, with no wood, Use is for the table with the log, for the box of a lamp itself, and
## for nothing with the others. While there's a lamp on it a second one is set down.
func _anything_on() -> void:
	for each: String in ["a log", "an empty box", "a box of 1 lamp", "a package", "a second lamp"]:
		await _reset(0)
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
					and thing.count == count and _popups() == 0)
			var use: Node3D = table if each == "a log" else thing if each == "a box of 1 lamp" else null
			check("%s there: Use is for %s" % [each, use], elf.use_target() == use and elf.shown_use_target() == use,
					str(elf.use_target()))
			continue
		check("%s: nothing is outlined" % each, elf.shown_grab_target() == null and elf.shown_use_target() == null)
		await _tap()
		check("%s is set down at the table" % each, table.current() == on_it and not elf.is_carrying()
				and thing.loose_time() >= 0.0 and _popups() == 0)
		check("the table itself refuses %s" % each, not table.place(thing) and thing.get_parent() == world)
	# A box in front that it fits takes a jar the table can't.
	await _reset(0)
	table.place(_item(LAMP))
	var box := make_open_box(JAR, 1, FRONT + Vector3(0.3, 0, -0.25), world)
	elf._pick_up(_item(JAR))
	await wait_frames(2)
	await _tap()
	check("at a full table a jar still goes in a box beside it", box.count == 2 and not elf.is_carrying())


## A beetle in whack reach comes before the table, also while the whack is on
## its cooldown.
func _whack_first() -> void:
	await _reset(0)
	var pest := add_scene(PEST_SCENE, FRONT + Vector3(0.6, 0, -0.5), world) as Pest
	pest.max_health = 1
	pest.start(PackedVector3Array([pest.position]), PackedVector3Array())
	pest.set_physics_process(false)
	await wait_frames(2)
	await wait_seconds(table.refill_time + 1.5)
	check("setup: Use is for the beetle", elf.use_target() == pest and elf.reach().bare_table_in_reach() == table)
	elf._whack_cooldown_left = 1.0
	await _work(0.05)
	check("in the cooldown a press doesn't turn to the table", _popups() == 0 and elf.pack().target() == null
			and pest.is_active())
	elf._whack_cooldown_left = 0.0
	await _work(0.05)
	check("after it, it whacks", pest.state() == Pest.State.DOWN and _popups() == 0)
	pest.free()


## The wood comes from the nearest stored bin of something not packable under the
## table's own post office, unless wood_bin says otherwise.
func _which_bin() -> void:
	await _reset()
	var office := Node3D.new()
	office.position = Vector3(-15, 0, 0)
	world.add_child(office)
	var other := add_scene(TABLE_SCENE, Vector3.ZERO, office) as PackingTable
	check("another post office's bin isn't used", other.wood() == null and not other.has_wood())
	var lamps := _bin(LAMP, Vector3(1, 0, 0), office)
	var source := _bin(LOG, Vector3(1.5, 0, 0), office)
	source.stored = false
	var far := _bin(LOG, Vector3(4, 0, 0), office)
	check("nor one of lamps, or one that isn't stored", other.wood() == far and lamps.can_take() and source.can_take())
	var near := _bin(LOG, Vector3(2, 0, 0), office)
	check("the nearest is", other.wood() == near)
	other.wood_bin = far
	check("unless one is set", other.wood() == far)
	office.free()


## A new table with nothing on it and [param stock] wood, nothing lying about, and the elf
## empty-handed at it, facing it.
func _reset(stock := 3) -> void:
	elf.touch_grab = false
	elf.touch_use = false
	if elf.is_carrying():
		elf.carried_package().free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	if table:
		table.free()
	wood.start_stock = stock
	await wait_seconds(elf.whack_cooldown)
	elf.global_position = FRONT
	elf.rotation.y = 0.0
	elf.velocity = Vector3.ZERO
	await wait_frames(2)
	table = add_scene(TABLE_SCENE, Vector3.ZERO, world) as PackingTable
	await wait_frames(2)


## Waits until the table has been bare for refill_time and [param more] seconds.
func _refill(more := 0.1) -> void:
	await wait_seconds(table.refill_time + more)


## A stored bin with 3 of [param item].
func _bin(item: DeliveryItem, at: Vector3, parent: Node3D) -> ItemBin:
	var bin := (load(BIN_SCENE) as PackedScene).instantiate() as ItemBin
	bin.item = item
	bin.stored = true
	bin.start_stock = 3
	bin.position = at
	parent.add_child(bin)
	return bin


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


## Holds the elf's Use for [param seconds].
func _work(seconds: float) -> void:
	elf.touch_use = true
	await wait_seconds(seconds)
	elf.touch_use = false
	await wait_frames(2)


## How many "Needs wood!" are over the table.
func _popups() -> int:
	return table.get_children().filter(func(node: Node) -> bool:
			return node is Label3D and (node as Label3D).text == table.needs_wood_text).size()
