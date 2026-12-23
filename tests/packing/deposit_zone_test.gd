extends GameTest
## The post office's DepositZone: what's brought in goes in the stored bin of its
## kind. An open box, carried in, already in the arms inside or landing there,
## empties and stays where it is; so do loose items, carried in or lying there,
## but one taken from a bin or the table stays in the hands until it's set down.
## Outside, in flight, being eaten, in a package or with no stored bin of its
## kind nothing goes in, and a bin that isn't stored (the spore patch) never
## gets anything.
##
## Most of it is in a bare world (no camera) with a post office at the origin and
## one elf, driven with touch_move and touch_grab. The village's own safe zone
## and the countdown before "Go!" are checked on the real board.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const POST_OFFICE_SCENE := "res://entities/post_office/post_office.tscn"
const PATCH_SCENE := "res://world/props/spore_patch/spore_patch.tscn"
const PACKAGE_SCENE := preload("res://entities/package/package.tscn")
const LAMP := preload("res://data/items/lamp.tres")
const JAR := preload("res://data/items/spore_jar.tres")
const LOG := preload("res://data/items/log.tres")
## In the zone, clear of the bins, the table and the counter, out of their reach.
const INSIDE := Vector3(-4.4, 0, 1.2)
## Outside the zone, straight to the left of INSIDE.
const OUTSIDE := Vector3(-6.5, 0, 1.2)
## On the board: open street in front of the post office, in the village's zone.
const VILLAGE := Vector3(-1.0, 0, 1.5)
## Long enough for anything that would be deposited to be.
const A_WHILE := 0.5

var world: Node3D
var office: Node3D
var deposit: DepositZone
var elf: Elf


func run() -> void:
	world = make_world()
	office = add_scene(POST_OFFICE_SCENE, Vector3.ZERO, world) as Node3D
	elf = add_scene(ELF_SCENE, OUTSIDE, world) as Elf
	await wait_frames(3)
	deposit = office.get_node(^"DepositZone") as DepositZone
	check("the zone is the post office's own SafeZone", deposit.zone != null
			and deposit.zone == office.get_node(^"SafeZone"), "%s" % deposit.zone)
	if deposit.zone == null:
		return
	check("setup: INSIDE is in it, OUTSIDE isn't", deposit.zone.contains(INSIDE)
			and not deposit.zone.contains(OUTSIDE))
	await _carried_in()
	await _mixed_box()
	await _in_arms_inside()
	await _lands_there()
	await _item_carried_in()
	await _item_lying_there()
	await _item_from_a_bin()
	await _item_from_the_table()
	await _no_bin_of_its_kind()
	await _not_the_patch()
	await _packages()
	await _being_eaten()
	await _gone_mid_arc()
	await _board()


## Walking in with a box of 3 lamps: nothing outside, then all 3 are in the lamp
## bin, and the empty box is still in the arms. Three copies arc over and go.
func _carried_in() -> void:
	await _reset()
	var bin := _bin("LampBin")
	var box := make_open_box(LAMP, 3, OUTSIDE, world)
	elf._pick_up(box)
	await wait_seconds(A_WHILE)
	check("outside, a carried box keeps its 3", box.count == 3 and bin.stock() == 0,
			"%d in it, %d in the bin" % [box.count, bin.stock()])
	elf.touch_move = Vector2.RIGHT
	var emptied := await until(func() -> bool: return box.count == 0, 3.0)
	elf.touch_move = Vector2.ZERO
	check("carried in, it empties", emptied, "%d in it, elf at %s" % [box.count, elf.global_position])
	check("as the elf steps into the zone", deposit.zone.contains(elf.global_position)
			and not deposit.zone.contains(elf.global_position + Vector3.LEFT * 0.5), "at %s" % elf.global_position)
	check("all 3 are in the lamp bin at once", bin.stock() == 3, "%d" % bin.stock())
	check("and none in the others", _bin("SporeJarBin").stock() == 0 and _bin("FishbowlBin").stock() == 0
			and _bin("WoodBin").stock() == _bin("WoodBin").start_stock)
	check("the empty box stays in the arms", elf.carried_package() == box and box.is_open_box(),
			"carrying %s" % elf.carried_package())
	check("3 copies arc over", _copies() == 3, "%d" % _copies())
	await wait_seconds(deposit.hop_time + 3 * deposit.hop_stagger + 0.1)
	check("and are gone after", _copies() == 0, "%d" % _copies())


## A box of a lamp, a log and something with no bin: each goes in its own bin,
## and what has none stays in the box.
func _mixed_box() -> void:
	await _reset()
	var odd := LAMP.duplicate() as DeliveryItem
	odd.id = &"odd"
	var wood := _bin("WoodBin").stock()
	var box := make_open_box(LAMP, 1, OUTSIDE, world)
	box.take_in(odd)
	box.take_in(load("res://data/items/log.tres") as DeliveryItem)
	elf._pick_up(box)
	elf.global_position = INSIDE
	await wait_frames(3)
	check("a mixed box goes in each thing's own bin", _bin("LampBin").stock() == 1
			and _bin("WoodBin").stock() == wood + 1 and _bin("SporeJarBin").stock() == 0,
			"%d lamps, %d wood" % [_bin("LampBin").stock(), _bin("WoodBin").stock()])
	check("and keeps what has no bin", elf.carried_package() == box
			and box.contents() == ([odd] as Array[DeliveryItem]), str(box.contents()))


## A full box picked up inside the zone empties too.
func _in_arms_inside() -> void:
	await _reset()
	elf.global_position = INSIDE
	await wait_frames(2)
	# In the arms before the zone gets a frame to see it lying there.
	var box := make_open_box(JAR, 2, INSIDE, world)
	elf._pick_up(box)
	await wait_frames(3)
	check("picked up inside, a box empties and stays in the arms", box.count == 0
			and elf.carried_package() == box and _bin("SporeJarBin").stock() == 2,
			"%d in it, %d in the bin" % [box.count, _bin("SporeJarBin").stock()])


## A box an elf throws in with Use keeps its contents in the air and empties where
## it lands.
func _lands_there() -> void:
	await _reset()
	var bin := _bin("LampBin")
	var box := make_open_box(LAMP, 3, OUTSIDE, world)
	elf._pick_up(box)
	elf.global_position = OUTSIDE
	elf.rotation.y = -PI * 0.5
	await wait_frames(2)
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	var over := await until(func() -> bool:
		return box.is_flying() and deposit.zone.contains(box.global_position), 2.0)
	await wait_frames(3)
	check("in the air over the zone, a box keeps its 3", over and box.is_flying() and box.count == 3,
			"over it %s, %d in it" % [over, box.count])
	var emptied := await until(func() -> bool: return box.count == 0, 2.0)
	check("landed there, it empties", emptied and bin.stock() == 3,
			"%d in it, %d in the bin" % [box.count, bin.stock()])
	await wait_seconds(A_WHILE)
	check("and stays lying there", not elf.is_carrying() and box.is_inside_tree() and box.loose_time() > 0.0
			and deposit.zone.contains(box.global_position), "at %s" % box.global_position)


## An item from outside goes in its bin, out of the elf's hands.
func _item_carried_in() -> void:
	await _reset()
	var item := _item(JAR, OUTSIDE)
	elf._pick_up(item)
	await wait_seconds(A_WHILE)
	check("outside, a carried item stays in the hands", elf.carried_package() == item)
	elf.global_position = INSIDE
	await wait_frames(3)
	check("carried in, it goes in its bin", not elf.is_carrying() and not is_instance_valid(item)
			and _bin("SporeJarBin").stock() == 1, "carrying %s, %d in the bin" % [elf.carried_package(),
			_bin("SporeJarBin").stock()])
	check("the elf walks at full speed again", is_equal_approx(elf.top_speed(), elf.walk_speed))


## A loose item in the zone goes in; one outside lies where it is.
func _item_lying_there() -> void:
	await _reset()
	var wood := _bin("WoodBin")
	var before := wood.stock()
	var inside := _item(LOG, INSIDE)
	var outside := _item(LOG, OUTSIDE)
	await wait_seconds(A_WHILE)
	check("a log lying there goes in the wood bin", not is_instance_valid(inside) and wood.stock() == before + 1,
			"%d, %d before" % [wood.stock(), before])
	check("one outside stays", is_instance_valid(outside))


## An item from a bin stays in the hands, out of the zone and back too. Set
## down, it goes back in.
func _item_from_a_bin() -> void:
	await _reset()
	var bin := _bin("LampBin")
	bin.deposit(2)
	elf.global_position = bin.global_position + Vector3(0, 0, 0.75)
	await wait_frames(2)
	await _tap()
	var item := elf.carried_package()
	check("Grab takes a lamp from the bin", item != null and item.item == LAMP and bin.stock() == 1,
			"carrying %s, %d in the bin" % [item, bin.stock()])
	await wait_seconds(A_WHILE)
	check("it stays in the hands", item != null and elf.carried_package() == item and bin.stock() == 1,
			"carrying %s, %d in the bin" % [elf.carried_package(), bin.stock()])
	elf.global_position = OUTSIDE
	await wait_frames(5)
	elf.global_position = INSIDE
	await wait_seconds(A_WHILE)
	check("also carried out and in again", elf.carried_package() == item and bin.stock() == 1,
			"carrying %s, %d in the bin" % [elf.carried_package(), bin.stock()])
	await _tap()
	await wait_frames(2)
	check("set down there, it goes back", not elf.is_carrying() and not is_instance_valid(item)
			and bin.stock() == 2, "carrying %s, %d in the bin" % [elf.carried_package(), bin.stock()])
	# What it carries next isn't from the bin.
	elf._pick_up(_item(LAMP, INSIDE))
	await wait_frames(3)
	check("the next one from outside goes in", not elf.is_carrying() and bin.stock() == 3,
			"carrying %s, %d in the bin" % [elf.carried_package(), bin.stock()])


## So does what was on the packing table.
func _item_from_the_table() -> void:
	await _reset()
	var table := office.get_node(^"PackingTable") as PackingTable
	check("setup: a jar on the table", table.place(_item(JAR, OUTSIDE)))
	elf.global_position = table.global_position + Vector3(-1.0, 0, 0)
	elf.rotation.y = -PI * 0.5
	await wait_frames(2)
	await _tap()
	var item := elf.carried_package()
	await wait_seconds(A_WHILE)
	check("an item from the table stays in the hands", item != null and item.is_item()
			and elf.carried_package() == item and table.is_empty() and _bin("SporeJarBin").stock() == 0,
			"took %s, carrying %s" % [item, elf.carried_package()])


## With no stored bin of their kind, a box keeps what's in it, carried or lying,
## and items stay too.
func _no_bin_of_its_kind() -> void:
	await _reset()
	var odd := LAMP.duplicate() as DeliveryItem
	odd.id = &"odd"
	var box := make_open_box(odd, 2, INSIDE, world)
	var item := _item(odd, INSIDE + Vector3(0, 0, 1.0))
	var carried := make_open_box(odd, 3, OUTSIDE, world)
	elf._pick_up(carried)
	elf.global_position = INSIDE + Vector3(0, 0, -1.0)
	await wait_seconds(A_WHILE)
	check("a lying box with no bin for it keeps its 2", box.count == 2, "%d" % box.count)
	check("a carried one keeps its 3", carried.count == 3 and elf.carried_package() == carried, "%d" % carried.count)
	check("an item with no bin stays", is_instance_valid(item) and item.is_inside_tree())
	# Switched off, a bin doesn't count either.
	var bin := _bin("LampBin")
	bin.active = false
	var lamps := make_open_box(LAMP, 2, INSIDE + Vector3(0.7, 0, 1.0), world)
	await wait_seconds(A_WHILE)
	check("nor does it go in a bin that's off", lamps.count == 2 and bin.stock() == 0, "%d" % lamps.count)
	bin.active = true
	await wait_frames(3)
	check("switched on, it does", lamps.count == 0 and bin.stock() == 2, "%d" % lamps.count)


## A spore patch with room, first under the same post office, is never chosen.
func _not_the_patch() -> void:
	await _reset()
	var patch := add_scene(PATCH_SCENE, Vector3(2.8, 0, 1.0), office) as ItemBin
	office.move_child(patch, 0)
	patch.regrow_time = 100.0
	patch.take().free()
	var before := patch.stock()
	var box := make_open_box(JAR, 3, INSIDE, world)
	await wait_seconds(A_WHILE)
	check("jars go in the jar bin, not the spore patch", box.count == 0 and _bin("SporeJarBin").stock() == 3
			and patch.stock() == before and before < patch.max_stock and _copies(patch) == 0,
			"%d in the bin, patch %d of %d" % [_bin("SporeJarBin").stock(), patch.stock(), patch.max_stock])
	patch.free()


## A sealed package is never touched, lying there or carried.
func _packages() -> void:
	await _reset()
	var lying := _item(LAMP, INSIDE, true)
	var carried := _item(LAMP, OUTSIDE, true)
	elf._pick_up(carried)
	elf.global_position = INSIDE + Vector3(0, 0, -1.0)
	await wait_seconds(A_WHILE)
	check("packages stay as they are", is_instance_valid(lying) and lying.is_sealed()
			and elf.carried_package() == carried and _bin("LampBin").stock() == 0,
			"%d in the bin" % _bin("LampBin").stock())


## A box being eaten is left alone, and empties once its eater is off it.
func _being_eaten() -> void:
	await _reset()
	var box := make_open_box(LAMP, 3, INSIDE, world)
	box.start_eating(elf)
	await wait_seconds(A_WHILE)
	check("a box being eaten keeps its 3", box.count == 3, "%d" % box.count)
	box.stop_eating()
	await wait_frames(3)
	check("its eater gone, it empties", box.count == 0 and _bin("LampBin").stock() == 3, "%d" % box.count)


## The world going away with items on their way to a bin is no error (the runner
## fails the test on any).
func _gone_mid_arc() -> void:
	await _reset()
	make_open_box(LAMP, 3, INSIDE, world)
	await wait_seconds(deposit.hop_time * 0.5)
	check("setup: items are on their way", _copies() == 3, "%d" % _copies())
	world.free()
	await wait_seconds(deposit.hop_time if is_instance_valid(deposit) else 0.5)
	check("the world is gone mid-arc", not is_instance_valid(office))


## On the board: the village's safe zone isn't a post office, and what went in
## before "Go!" is still there after it.
func _board() -> void:
	RunState.reset()
	var level := load_level()
	await wait_frames(3)
	disable_pests()
	office = get_first_node_in_group(&"post_office") as Node3D
	deposit = office.get_node(^"DepositZone") as DepositZone
	var day := level.find_children("*", "Day", true, false)[0] as Day
	var patch := level.find_children("SporePatch", "ItemBin", true, false)[0] as ItemBin
	for node in get_nodes_in_group(&"players"):
		if (node as Elf).player_index == 1:
			elf = node
	check("setup: a spot in the village's safe zone, not the post office's",
			SafeZones.contains(self, VILLAGE) and not deposit.zone.contains(VILLAGE))
	patch.regrow_time = 100.0
	patch.take().free()
	var patch_stock := patch.stock()
	var box := make_open_box(JAR, 3, VILLAGE, level)
	elf._pick_up(box)
	elf.global_position = VILLAGE
	await wait_seconds(A_WHILE)
	check("a box in the village's safe zone keeps its 3", box.count == 3, "%d" % box.count)
	elf.global_position = office.to_global(INSIDE)
	await wait_frames(3)
	var bin := _bin("SporeJarBin")
	check("carried on into the post office, it empties", box.count == 0 and bin.stock() == 3,
			"%d in it, %d in the bin" % [box.count, bin.stock()])
	check("the spore patch has no more than before", patch.stock() == patch_stock and patch_stock < patch.max_stock,
			"%d, %d before" % [patch.stock(), patch_stock])
	check("setup: that was before \"Go!\"", day.state == Day.State.COUNTDOWN)
	day.start_now()
	await wait_frames(3)
	check("\"Go!\" leaves it in the bin", day.state == Day.State.RUNNING and bin.stock() == 3, "%d" % bin.stock())
	check("the wood bin starts the day with its start_stock", _bin("WoodBin").start_stock > 0
			and _bin("WoodBin").stock() == _bin("WoodBin").start_stock, "%d" % _bin("WoodBin").stock())
	level.free()
	RunState.reset()


## Empty hands, outside, facing the bins (-Z), nothing lying about and every bin
## as the day starts.
func _reset() -> void:
	elf.touch_move = Vector2.ZERO
	elf.touch_grab = false
	if elf.is_carrying():
		elf.carried_package().free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	elf.global_position = OUTSIDE
	elf.velocity = Vector3.ZERO
	elf.rotation = Vector3.ZERO
	for node in office.find_children("*", "ItemBin", true, false):
		(node as ItemBin)._reset_count()
		for copy in node.find_children("Depositing*", "", false, false):
			copy.free()
	await wait_frames(3)


func _bin(bin_name: String) -> ItemBin:
	return office.get_node(bin_name) as ItemBin


## How many copies are on their way under [param under] (the post office by default).
func _copies(under: Node = office) -> int:
	return under.find_children("Depositing*", "", true, false).size()


## A loose [param item] at [param at], where it stays, or a package of it.
func _item(item: DeliveryItem, at: Vector3, sealed := false) -> Package:
	var package := ItemBin.make_item(item, PACKAGE_SCENE, 0.0)
	package.packed = sealed
	package.position = at + Vector3.UP * 0.23
	world.add_child(package)
	package.release()
	return package


func _tap() -> void:
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(2)
