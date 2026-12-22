extends GameTest
## Sealing at the packing table. An elf carrying an open box with one lamp
## presses Grab facing the empty table in reach: the box goes on the table and
## the elf's hands are free. A second can't go on while one is there: it's set
## down instead. Holding Use fills the ring over pack_time; letting go keeps the progress
## and holding again finishes it. Two elves holding finish in about half the
## time. The finished box is a package of the same item, in a counter
## slot, or with the counter full, loose about drop_offset in front of the
## table. Holding on after finishing doesn't start the next box. (box_table_test
## covers logs, putting in and taking off.) Builds its own world: a floor, a
## table at the origin facing +Z, a counter well behind it, and two elves at the table's sides (no
## camera, so their up is -Z). The elves' holds are driven with touch_use.

const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
## Where a new box lies before it goes in an elf's arms.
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

	# Press beside the empty table with a box with one lamp: it goes on.
	var item := make_open_box(lamp, 1, PARKED, w.world)
	elf._pick_up(item)
	# Facing the table (+X).
	elf.rotation.y = -PI * 0.5
	await wait_frames(2)
	await _tap(elf)
	check("Grab in reach of the empty table puts the box on it", table.current() == item
			and item.get_parent() == table, "on table %s, parent %s" % [table.current(),
				item.get_parent() if is_instance_valid(item) else null])
	check("the elf's hands are free", not elf.is_carrying(), "carrying %s" % elf.carried_package())
	check("the box on the table is frozen, touching nothing, out of packages",
			not item.is_in_group(&"packages") and item.freeze and item.collision_layer == 0
			and item.collision_mask == 0, "group %s, layer %d" % [item.is_in_group(&"packages"), item.collision_layer])
	check("it rests on the table top",
			absf(item.global_position.y - item.box_size().y * 0.5 - table.table_height) < 0.02
			and _flat(item.global_position - table.global_position).length() < 0.05, "at %s" % item.global_position)
	check("placing it doesn't start packing", is_zero_approx(table.progress()), "%.2f" % table.progress())

	# A second box while one is on the table: set down, not placed.
	var second := make_open_box(lamp, 1, PARKED, w.world)
	elf._pick_up(second)
	await wait_frames(2)
	await _tap(elf)
	await wait_seconds(0.3)
	check("a second box isn't placed on a taken table", table.current() == item
			and is_instance_valid(second) and second.get_parent() != table, "on table %s" % table.current())
	check("it's set down loose instead", not elf.is_carrying() and is_instance_valid(second)
			and second.is_in_group(&"packages") and not second.freeze,
			"carrying %s" % elf.carried_package())
	second.queue_free()
	await wait_frames(2)

	# Holding for half of pack_time fills about half the ring.
	elf.touch_use = true
	await wait_seconds(table.pack_time * 0.5)
	check("holding half of pack_time packs about half", absf(table.progress() - 0.5) < 0.06,
			"progress %.2f" % table.progress())
	check("the ring shows it", ring.visible and absf(ring.get_progress() - table.progress()) < 0.001,
			"ring %s %.2f" % [ring.visible, ring.get_progress()])
	check("still an open box on the table", table.current() == item and item.is_open_box())
	# Letting go keeps it.
	elf.touch_use = false
	await wait_frames(2)
	var kept := table.progress()
	await wait_seconds(0.5)
	check("letting go keeps the progress", absf(table.progress() - kept) < 0.001 and kept > 0.4,
			"%.2f then %.2f" % [kept, table.progress()])
	check("the ring stays, paused", ring.visible and absf(ring.get_progress() - kept) < 0.001)
	# Holding again finishes it.
	elf.touch_use = true
	await wait_seconds(table.pack_time * 0.5 + 0.1)
	check("holding on finishes it: the table is free", table.is_empty() and is_zero_approx(table.progress()),
			"on table %s, progress %.2f" % [table.current(), table.progress()])
	check("the ring is hidden", not ring.visible)
	check("the finished box is a package of the same lamp", is_instance_valid(item) and item.is_sealed()
			and item.item == lamp and item.shows_box())
	check("it lands in a counter slot", is_instance_valid(item) and counter.packages().has(item)
			and item.get_parent() == counter, "slots %s" % [counter.packages()])
	elf.touch_use = false
	await wait_frames(2)

	# Two elves holding finish in about half the time.
	var duo := make_open_box(lamp, 1, PARKED, w.world)
	table.place(duo)
	await wait_frames(1)
	elf.touch_use = true
	helper.touch_use = true
	var frames := 0
	while not table.is_empty() and frames < int(table.pack_time * FPS) + 30:
		await wait_frames(1)
		frames += 1
	var took := frames / float(FPS)
	check("two elves finish in about half of pack_time", table.is_empty()
			and absf(took - table.pack_time * 0.5) <= 0.1,
			"%.2f s, pack_time %.2f" % [took, table.pack_time])
	check("their box goes to the counter too", is_instance_valid(duo) and duo.packed
			and counter.packages().has(duo))

	# Holding on after finishing doesn't start the next box.
	var next := make_open_box(lamp, 1, PARKED, w.world)
	table.place(next)
	await wait_seconds(table.pack_time + 0.3)
	check("holding on after finishing doesn't seal the next box", table.current() == next
			and is_zero_approx(table.progress()) and not next.packed, "progress %.2f" % table.progress())
	# A new press does.
	elf.touch_use = false
	helper.touch_use = false
	await wait_frames(2)
	elf.touch_use = true
	await wait_seconds(0.3)
	check("a new press works on it", table.progress() > 0.1, "progress %.2f" % table.progress())

	# With the counter full, the box drops loose about drop_offset in front.
	while counter.has_room():
		counter.add_package(_packed_box(lamp))
	await wait_seconds(table.pack_time)
	elf.touch_use = false
	await wait_seconds(1.0)
	var front := table.to_global(table.drop_offset)
	var off := _flat(next.global_position - front).length() if is_instance_valid(next) else INF
	check("with the counter full, the box isn't on the counter", table.is_empty()
			and not counter.packages().has(next))
	check("it lies loose about drop_offset in front", is_instance_valid(next) and next.packed and off < 0.3
			and next.is_in_group(&"packages") and not next.freeze and next.global_position.y < 0.6,
			"%.2f m from %s, at %s" % [off, front, next.global_position if is_instance_valid(next) else Vector3.INF])
	check("still loose, no elf walked it up", not elf.is_carrying() and not helper.is_carrying())


## Presses and releases [param elf]'s Grab button.
func _tap(elf: Elf) -> void:
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(2)


## A packed box of [param item], not in the tree.
func _packed_box(item: DeliveryItem) -> Package:
	var box := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	box.item = item
	box.packed = true
	return box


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
