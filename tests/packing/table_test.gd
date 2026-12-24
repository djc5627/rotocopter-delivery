extends GameTest
## The packing table with one item, from bare to package. An elf carrying a lamp
## presses Grab facing the empty table in reach: it goes on the table and
## the elf's hands are free. A second can't go on while one is there: it's set
## down instead. Holding Use fills the ring over craft_time; letting go keeps the
## progress and holding again finishes a box round the lamp, on the table. Holding
## on after that does nothing: a new press seals the box there, over seal_time, and
## the package stays on the table. Two elves holding finish each in about half the
## time. The stump's top is at table_height. (wood_table_test covers the wood and
## making boxes, seal_test sealing anywhere.) Builds its own world: a floor, a
## table at the origin facing +Z, a counter well behind it, a bin with plenty of
## wood off to the side, and two elves at the table's sides (no
## camera, so their up is -Z). The elves' holds are driven with touch_use.

const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const BIN_SCENE := "res://entities/post_office/item_bin.tscn"
const LAMP := "res://data/items/lamp.tres"
const LOG := "res://data/items/log.tres"
## Where a new item lies before it goes in an elf's arms.
const PARKED := Vector3(20, 0, 20)
const COUNTER_AT := Vector3(0, 0, -5)
## Where the elves stand to pack: either side of the table, clear of its front.
const LEFT_SIDE := Vector3(-1.0, 0, 0)
const RIGHT_SIDE := Vector3(1.0, 0, 0)


func run() -> void:
	var lamp := load(LAMP) as DeliveryItem
	var w := _build_world()
	await wait_frames(3)
	var table: PackingTable = w.table
	var counter: PackageCounter = w.counter
	var elf: Elf = w.elf
	var helper: Elf = w.helper
	var ring := table.get_node("Ring") as ProgressRing

	check("elves at the table's sides are in pickup_range of it", _flat_distance(elf, table) <= elf.pickup_range
			and _flat_distance(helper, table) <= helper.pickup_range,
			"%.2f m, %.2f m" % [_flat_distance(elf, table), _flat_distance(helper, table)])

	_check_stump(table)

	# Press beside the empty table with a lamp: it goes on.
	var item := _loose_item(lamp, w.world)
	elf._pick_up(item)
	# Facing the table (+X).
	elf.rotation.y = -PI * 0.5
	await wait_frames(2)
	await _tap(elf)
	check("Grab in reach of the empty table puts the lamp on it", table.current() == item
			and item.get_parent() == table, "on table %s, parent %s" % [table.current(),
				item.get_parent() if is_instance_valid(item) else null])
	check("the elf's hands are free", not elf.is_carrying(), "carrying %s" % elf.carried_package())
	check("the lamp on the table is frozen, touching nothing, out of packages",
			not item.is_in_group(&"packages") and item.freeze and item.collision_layer == 0
			and item.collision_mask == 0, "group %s, layer %d" % [item.is_in_group(&"packages"), item.collision_layer])
	check("it rests on the table top",
			absf(item.global_position.y - _half_height(item) - table.table_height) < 0.02
			and _flat(item.global_position - table.global_position).length() < 0.05, "at %s" % item.global_position)
	check("placing it doesn't start packing", is_zero_approx(table.progress()), "%.2f" % table.progress())

	# A second lamp while one is on the table: set down, not placed.
	var second := _loose_item(lamp, w.world)
	elf._pick_up(second)
	await wait_frames(2)
	await _tap(elf)
	await wait_seconds(0.3)
	check("a second lamp isn't placed on a taken table", table.current() == item
			and is_instance_valid(second) and second.get_parent() != table, "on table %s" % table.current())
	check("it's set down loose instead", not elf.is_carrying() and is_instance_valid(second)
			and second.is_in_group(&"packages") and not second.freeze,
			"carrying %s" % elf.carried_package())
	second.queue_free()
	await wait_frames(2)

	# Holding for half of craft_time fills about half the ring.
	elf.touch_use = true
	await wait_seconds(table.craft_time * 0.5)
	check("holding half of craft_time makes about half a box", absf(table.progress() - 0.5) < 0.06,
			"progress %.2f" % table.progress())
	check("the ring shows it", ring.visible and absf(ring.get_progress() - table.progress()) < 0.001,
			"ring %s %.2f" % [ring.visible, ring.get_progress()])
	check("still a loose lamp on the table", table.current() == item and item.is_item())
	# Letting go keeps it.
	elf.touch_use = false
	await wait_frames(2)
	var kept := table.progress()
	await wait_seconds(0.5)
	check("letting go keeps the progress", absf(table.progress() - kept) < 0.001 and kept > 0.4,
			"%.2f then %.2f" % [kept, table.progress()])
	check("the ring stays, paused", ring.visible and absf(ring.get_progress() - kept) < 0.001)
	# Holding again finishes it, and holding on after that does nothing.
	elf.touch_use = true
	await wait_seconds(table.craft_time * 0.5 + 0.1)
	var box := table.current()
	check("holding on makes a box round the lamp, on the table", box != null and box.is_open_box()
			and box.contents() == ([lamp] as Array[DeliveryItem]) and not elf.is_carrying(), "on table %s" % box)
	check("the ring is hidden", not ring.visible and is_zero_approx(table.progress()))
	if box == null:
		return
	await wait_seconds(table.seal_time + 0.3)
	check("holding on after that doesn't seal it", box.is_open_box() and is_zero_approx(box.seal_progress()),
			"progress %.2f" % box.seal_progress())
	# A new press does.
	elf.touch_use = false
	await wait_frames(2)
	elf.touch_use = true
	await wait_seconds(table.seal_time + 0.1)
	elf.touch_use = false
	check("a new press seals it: a package of the lamp", box.is_sealed() and box.item == lamp and box.shows_box())
	check("which stays on the table", table.current() == box and box.get_parent() == table and counter.has_room()
			and counter.packages().all(func(each: Package) -> bool: return each == null))

	# Two elves holding take about half the time over each.
	table.take(box).free()
	table.place(_loose_item(lamp, w.world))
	await wait_frames(1)
	for part: String in ["the box", "the package"]:
		var time := table.craft_time if part == "the box" else table.seal_time
		elf.touch_use = true
		helper.touch_use = true
		var frames := 0
		while frames < int(time * FPS) + 30 and not (table.current().is_open_box() if part == "the box"
				else table.current().is_sealed()):
			await wait_frames(1)
			frames += 1
		var took := frames / float(FPS)
		check("two elves finish %s in about half the time" % part, absf(took - time * 0.5) <= 0.1,
				"%.2f s of %.2f" % [took, time])
		elf.touch_use = false
		helper.touch_use = false
		await wait_frames(2)


## The stump's sawn top is where items rest, and its body is still the plain
## table's box, which elves walk round.
func _check_stump(table: PackingTable) -> void:
	var shape := table.get_node(^"Body/Shape") as CollisionShape3D
	var size := (shape.shape as BoxShape3D).size
	check("the table's collision is the same as before", size.is_equal_approx(Vector3(1.2, 0.8, 0.8))
			and shape.position.is_equal_approx(Vector3(0, 0.4, 0)), "%s at %s" % [size, shape.position])
	# The wood itself, not the tools lying on it.
	var top := -INF
	for part in table.get_node(^"Table").get_children():
		if part is ToyPart:
			for point in (part as ToyPart).profile:
				top = maxf(top, (part as ToyPart).position.y + point.y)
	check("the stump's top is at table_height", absf(top - table.table_height) <= 0.02,
			"%.3f m, table_height %.2f" % [top, table.table_height])


## Presses and releases [param elf]'s Grab button.
func _tap(elf: Elf) -> void:
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(2)


## A loose [param item] far off.
func _loose_item(item: DeliveryItem, world: Node3D) -> Package:
	var package := ItemBin.make_item(item, load(PACKAGE_SCENE) as PackedScene, 0.0)
	package.position = PARKED + Vector3.UP * 0.23
	world.add_child(package)
	package.release()
	return package


func _half_height(package: Package) -> float:
	return ((package.get_node(^"Shape") as CollisionShape3D).shape as BoxShape3D).size.y * 0.5


## A floor, a table at the origin facing +Z, a counter at COUNTER_AT and two elves at the table's sides.
func _build_world() -> Dictionary:
	var world := Node3D.new()
	root.add_child(world)
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	floor.add_child(shape)
	world.add_child(floor)
	var table: PackingTable = (load(TABLE_SCENE) as PackedScene).instantiate()
	world.add_child(table)
	var counter: PackageCounter = (load(COUNTER_SCENE) as PackedScene).instantiate()
	counter.position = COUNTER_AT
	world.add_child(counter)
	var wood: ItemBin = (load(BIN_SCENE) as PackedScene).instantiate()
	wood.item = load(LOG)
	wood.stored = true
	wood.start_stock = 20
	wood.position = Vector3(8, 0, 0)
	world.add_child(wood)
	var elf: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = LEFT_SIDE
	world.add_child(elf)
	var helper: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	helper.player_index = 2
	helper.position = RIGHT_SIDE
	world.add_child(helper)
	return {world = world, table = table, counter = counter, elf = elf, helper = helper}


func _flat_distance(a: Node3D, b: Node3D) -> float:
	return _flat(a.global_position - b.global_position).length()


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
