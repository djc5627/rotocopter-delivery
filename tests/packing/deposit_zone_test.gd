extends GameTest
## The post office's DepositZone: a loose item lying there, set down, thrown or
## tipped out of a box, goes in the stored bin of its kind. An open box keeps what's
## in it, carried in, set down, thrown in or lying there. What an elf gathered goes in out of
## its arms as it walks in, a whole stack, each in its own bin; what it took from a bin or a
## slot stays there, also after stepping out and back in, until it's been on the ground.
## Outside, in flight, being eaten, in a package or with no stored bin of its
## kind nothing goes in, and a bin that isn't stored (the spore patch) never
## gets anything.
##
## Most of it is in a bare world (no camera) with a post office at the origin and
## one elf, driven with touch_move, touch_grab and touch_use. The village's own safe zone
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
	await _tipped_out()
	await _thrown_there()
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


## A box of 3 lamps keeps them carried in, set down there and lying there.
func _carried_in() -> void:
	await _reset()
	var bin := _bin("LampBin")
	var box := make_open_box(LAMP, 3, OUTSIDE, world)
	elf._pick_up(box)
	elf.touch_move = Vector2.RIGHT
	var inside := await until(func() -> bool: return elf.global_position.x > INSIDE.x, 3.0)
	elf.touch_move = Vector2.ZERO
	await wait_seconds(A_WHILE)
	check("carried in, a box keeps its 3", inside and deposit.zone.contains(elf.global_position)
			and elf.carried_package() == box and box.count == 3 and bin.stock() == 0,
			"%d in it, %d in the bin, elf at %s" % [box.count, bin.stock(), elf.global_position])
	elf.rotation.y = 0.0
	await _tap()
	await wait_seconds(A_WHILE)
	check("set down there, it still does", not elf.is_carrying() and box.is_open_box() and box.count == 3
			and box.loose_time() > 0.0 and deposit.zone.contains(box.global_position) and bin.stock() == 0
			and _copies() == 0, "%d in it, %d in the bin" % [box.count, bin.stock()])


## Tipped out there, each thing goes in its own bin at once, a copy arcing over from
## the box one after the other. What has no bin stays on the ground.
func _tipped_out() -> void:
	await _reset()
	var odd := LAMP.duplicate() as DeliveryItem
	odd.id = &"odd"
	var wood := _bin("WoodBin").stock()
	var box := make_open_box(LAMP, 1, OUTSIDE, world)
	box.take_in(odd)
	box.take_in(LOG)
	elf._pick_up(box)
	elf.global_position = INSIDE
	await wait_frames(2)
	elf.touch_use = true
	await until(func() -> bool: return _copies() > 0, 0.5)
	elf.touch_use = false
	check("tipped out, a lamp and a log go in their own bins at once", _bin("LampBin").stock() == 1
			and _bin("WoodBin").stock() == wood + 1 and _bin("SporeJarBin").stock() == 0
			and _bin("FishbowlBin").stock() == 0,
			"%d lamps, %d wood" % [_bin("LampBin").stock(), _bin("WoodBin").stock()])
	var copies := office.find_children("Depositing*", "", true, false)
	var furthest := 0.0
	for copy in copies:
		furthest = maxf(furthest, (copy as Node3D).global_position.distance_to(box.global_position))
	check("2 copies set off from the box", copies.size() == 2 and furthest < 0.3,
			"%d, up to %.2f m from it" % [copies.size(), furthest])
	await wait_seconds(deposit.hop_time + 2 * deposit.hop_stagger + 0.1)
	check("and are gone after", _copies() == 0, "%d" % _copies())
	var left := get_nodes_in_group(&"packages").filter(func(node: Node) -> bool: return (node as Package).is_item())
	check("what has no bin stays on the ground", left.size() == 1 and (left[0] as Package).item == odd
			and box.count == 0, "%d left" % left.size())


## A lamp an elf throws in with Use goes in once it has landed, not in the air. A
## full box landing there keeps its 3.
func _thrown_there() -> void:
	await _reset()
	var bin := _bin("LampBin")
	var lamp := _item(LAMP, OUTSIDE)
	elf._pick_up(lamp)
	elf.rotation.y = -PI * 0.5
	await wait_frames(2)
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	var over := await until(func() -> bool:
		return lamp.is_flying() and deposit.zone.contains(lamp.global_position), 2.0)
	await wait_frames(3)
	check("in the air over the zone, a lamp isn't in the bin", over and is_instance_valid(lamp) and lamp.is_flying()
			and bin.stock() == 0, "over it %s, %d in the bin" % [over, bin.stock()])
	await until(func() -> bool: return bin.stock() == 1, 2.0)
	check("landed there, it is", not is_instance_valid(lamp) and bin.stock() == 1, "%d in the bin" % bin.stock())

	await _reset()
	var box := make_open_box(LAMP, 3, OUTSIDE, world)
	elf._pick_up(box)
	# As when the elf carrying it is knocked out.
	elf.knock_carried_loose(Vector3.RIGHT, INSIDE.x - OUTSIDE.x)
	await until(func() -> bool: return box.loose_time() > A_WHILE, 3.0)
	check("a full box landing there keeps its 3", box.loose_time() > A_WHILE and box.count == 3 and bin.stock() == 0
			and deposit.zone.contains(box.global_position), "%d in it, at %s" % [box.count, box.global_position])


## Three gathered things, walked in: each goes in its own bin with no press. One for a shut bin
## stays in the arms.
func _item_carried_in() -> void:
	for shut: bool in [false, true]:
		await _reset()
		var wood := _bin("WoodBin").stock()
		var jars := _bin("SporeJarBin")
		jars.shut = shut
		for i in 3:
			_item([LOG, JAR, LAMP][i], OUTSIDE + Vector3((i - 1) * 0.4, 0, -0.7))
		await wait_frames(2)
		await _tap()
		check("setup: one Grab has all three", elf.carried_packages().size() == 3, "%d" % elf.carried_packages().size())
		await wait_seconds(A_WHILE)
		check("outside they stay in the arms", elf.carried_packages().size() == 3)
		elf.touch_move = Vector2.RIGHT
		var inside := await until(func() -> bool: return deposit.zone.contains(elf.global_position), 3.0)
		await wait_frames(2)
		elf.touch_move = Vector2.ZERO
		check("walked in, each is in its own bin at once%s" % (", but for the shut one's" if shut else ""), inside
				and _bin("WoodBin").stock() == wood + 1 and _bin("LampBin").stock() == 1
				and jars.stock() == (0 if shut else 1) and elf.carried_packages().size() == (1 if shut else 0),
				"%d wood, %d lamps, %d jars, %d in the arms" % [_bin("WoodBin").stock(), _bin("LampBin").stock(),
				jars.stock(), elf.carried_packages().size()])
		if shut:
			await wait_seconds(A_WHILE)
			check("which stays in the arms", elf.is_carrying() and elf.carried_package().item == JAR)
			jars.shut = false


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
	# Once it's been set down outside, it's like any other.
	elf.global_position = OUTSIDE + Vector3.LEFT
	await wait_frames(2)
	await _tap()
	check("setup: set down outside", not elf.is_carrying() and is_instance_valid(item))
	elf.rotation.y = PI
	await wait_frames(2)
	elf.rotation.y = 0.0
	await wait_frames(2)
	await _tap()
	check("setup: and taken up again", elf.carried_package() == item)
	elf.global_position = INSIDE
	await wait_frames(3)
	check("set down outside and taken up again, it goes in", not elf.is_carrying() and bin.stock() == 2,
			"%d in the bin" % bin.stock())
	elf.global_position = bin.global_position + Vector3(0, 0, 0.75)
	await wait_frames(2)
	await _tap()
	item = elf.carried_package()
	check("setup: another from the bin", item != null and bin.stock() == 1)
	elf.global_position = INSIDE
	await wait_frames(2)
	await _tap()
	await wait_frames(2)
	check("set down there, it goes back", not elf.is_carrying() and not is_instance_valid(item)
			and bin.stock() == 2, "carrying %s, %d in the bin" % [elf.carried_package(), bin.stock()])


## So does what was on the packing table.
func _item_from_the_table() -> void:
	await _reset()
	var table := office.get_node(^"PackingTable") as PackingTable
	# With no box in its way, or one coming.
	table.set_physics_process(false)
	if not table.is_empty():
		table.current().free()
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


## With no stored bin of its kind, or one that's off, an item stays.
func _no_bin_of_its_kind() -> void:
	await _reset()
	var odd := LAMP.duplicate() as DeliveryItem
	odd.id = &"odd"
	var item := _item(odd, INSIDE)
	# Switched off, a bin doesn't count either.
	var bin := _bin("LampBin")
	bin.active = false
	var lamp := _item(LAMP, INSIDE + Vector3(0.7, 0, 0))
	await wait_seconds(A_WHILE)
	check("an item with no bin stays", is_instance_valid(item) and item.is_inside_tree())
	check("nor does one go in a bin that's off", is_instance_valid(lamp) and bin.stock() == 0, "%d" % bin.stock())
	bin.active = true
	await wait_frames(3)
	check("switched on, it does", not is_instance_valid(lamp) and bin.stock() == 1, "%d" % bin.stock())


## A spore patch with room, first under the same post office, is never chosen.
func _not_the_patch() -> void:
	await _reset()
	var patch := add_scene(PATCH_SCENE, Vector3(2.8, 0, 1.0), office) as ItemBin
	office.move_child(patch, 0)
	patch.regrow_time = 100.0
	patch.take().free()
	var before := patch.stock()
	_item(JAR, INSIDE)
	await wait_seconds(A_WHILE)
	check("a jar goes in the jar bin, not the spore patch", _bin("SporeJarBin").stock() == 1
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


## An item being eaten is left alone, and goes in once its eater is off it.
func _being_eaten() -> void:
	await _reset()
	var lamp := _item(LAMP, INSIDE)
	lamp.start_eating(elf)
	await wait_seconds(A_WHILE)
	check("an item being eaten stays", is_instance_valid(lamp) and _bin("LampBin").stock() == 0)
	lamp.stop_eating()
	await wait_frames(3)
	check("its eater gone, it goes in", not is_instance_valid(lamp) and _bin("LampBin").stock() == 1)


## The world going away with items on their way to a bin is no error (the runner
## fails the test on any).
func _gone_mid_arc() -> void:
	await _reset()
	for i in 3:
		_item(LAMP, INSIDE + Vector3.FORWARD * i * 0.7)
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
	await wait_seconds(A_WHILE)
	var bin := _bin("SporeJarBin")
	check("nor does it empty in the post office", box.count == 3 and bin.stock() == 0
			and deposit.zone.contains(elf.global_position), "%d in it, %d in the bin" % [box.count, bin.stock()])
	# Not touch_use: the board's TouchControls sets that.
	Input.action_press(&"p1_use")
	await wait_frames(2)
	Input.action_release(&"p1_use")
	await wait_frames(2)
	check("tipped out there, its jars go in the bin", box.count == 0 and bin.stock() == 3,
			"%d in it, %d in the bin" % [box.count, bin.stock()])
	check("the spore patch has no more than before", patch.stock() == patch_stock and patch_stock < patch.max_stock,
			"%d, %d before" % [patch.stock(), patch_stock])
	var table := office.get_node(^"PackingTable") as PackingTable
	var has_box := await until(func() -> bool: return not table.is_empty(), 1.0)
	check("the wood bin starts the day empty", _bin("WoodBin").stock() == 0, "%d" % _bin("WoodBin").stock())
	check("and there's a box on the table all the same", has_box and table.current().is_open_box())
	check("setup: that was before \"Go!\"", day.state == Day.State.COUNTDOWN)
	day.start_now()
	await wait_frames(3)
	check("\"Go!\" leaves it in the bin", day.state == Day.State.RUNNING and bin.stock() == 3, "%d" % bin.stock())
	level.free()
	RunState.reset()


## Empty hands, outside, facing the bins (-Z), nothing lying about and every bin
## as the day starts.
func _reset() -> void:
	elf.touch_move = Vector2.ZERO
	elf.touch_grab = false
	for held in elf.carried_packages():
		held.free()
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
