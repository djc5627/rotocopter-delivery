extends GameTest
## The packing table. An elf carrying an unpacked item presses action facing
## the empty table in reach: the item goes on the table and the elf's hands are
## free. A second item can't go on while one is there: it's set down instead.
## Holding action fills the ring over pack_time; letting go keeps the progress
## and holding again finishes it. Two elves holding finish in about half the
## time. The finished item is a packed box of the same item, in a counter
## slot, or with the counter full, loose about drop_offset in front of the
## table. Holding on after finishing doesn't start the next item. Builds its
## own world: a floor, a table at the origin facing +Z, a lamp bin off to its
## left, a counter well behind it, and two elves at the table's sides (no
## camera, so their up is -Z). The elves' holds are driven with touch_use.

const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const BIN_SCENE := "res://entities/post_office/item_bin.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const BIN_AT := Vector3(-3.2, 0, 0)
const COUNTER_AT := Vector3(0, 0, -5)
## Where the elves stand to pack: either side of the table, clear of its front.
const LEFT_SIDE := Vector3(-1.0, 0, 0)
const RIGHT_SIDE := Vector3(1.0, 0, 0)


func run() -> void:
	var lamp := load(LAMP) as DeliveryItem
	var w := _build_world(lamp)
	await wait_frames(3)
	var table: PackingTable = w.table
	var counter: PackageCounter = w.counter
	var bin: ItemBin = w.bin
	var elf: Elf = w.elf
	var helper: Elf = w.helper
	var ring := table.get_node("Ring") as ProgressRing

	check("elves at the table's sides are in pickup_range of it", _flat_distance(elf, table) <= elf.pickup_range
			and _flat_distance(helper, table) <= helper.pickup_range,
			"%.2f m, %.2f m" % [_flat_distance(elf, table), _flat_distance(helper, table)])

	# Fetch an item from the bin, then press beside the empty table: it goes on.
	elf.global_position = BIN_AT + Vector3(0.8, 0, 0)
	await wait_frames(2)
	await _tap(elf)
	var item := elf.carried_package()
	check("the elf fetched an unpacked lamp", item != null and item.item == lamp and not item.packed)
	elf.global_position = LEFT_SIDE
	# Facing the table (+X).
	elf.rotation.y = -PI * 0.5
	await wait_frames(2)
	await _tap(elf)
	check("action in reach of the empty table puts the item on it", table.current() == item
			and item.get_parent() == table, "on table %s, parent %s" % [table.current(),
				item.get_parent() if is_instance_valid(item) else null])
	check("the elf's hands are free", not elf.is_carrying(), "carrying %s" % elf.carried_package())
	check("the item on the table is frozen, touching nothing, out of packages",
			not item.is_in_group(&"packages") and item.freeze and item.collision_layer == 0
			and item.collision_mask == 0, "group %s, layer %d" % [item.is_in_group(&"packages"), item.collision_layer])
	check("it rests on the table top", item.global_position.y > table.table_height
			and _flat(item.global_position - table.global_position).length() < 0.05, "at %s" % item.global_position)
	check("placing it doesn't start packing", is_zero_approx(table.progress()), "%.2f" % table.progress())

	# A second item while one is on the table: set down, not placed.
	var second := bin.take()
	elf._pick_up(second)
	await wait_frames(2)
	await _tap(elf)
	await wait_seconds(0.3)
	check("a second item isn't placed on a taken table", table.current() == item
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
	check("still unpacked on the table", table.current() == item and not item.packed)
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
	check("the finished box is packed, the same lamp", is_instance_valid(item) and item.packed
			and item.item == lamp and item.shows_box())
	check("it lands in a counter slot", is_instance_valid(item) and counter.packages().has(item)
			and item.get_parent() == counter, "slots %s" % [counter.packages()])
	elf.touch_use = false
	await wait_frames(2)

	# Two elves holding finish in about half the time.
	var duo := bin.take()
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

	# Holding on after finishing doesn't start the next item.
	var next := bin.take()
	table.place(next)
	await wait_seconds(table.pack_time + 0.3)
	check("holding on after finishing doesn't pack the next item", table.current() == next
			and is_zero_approx(table.progress()) and not next.packed, "progress %.2f" % table.progress())
	# A new press does.
	elf.touch_use = false
	helper.touch_use = false
	await wait_frames(2)
	elf.touch_use = true
	await wait_seconds(0.3)
	check("a new press packs it", table.progress() > 0.1, "progress %.2f" % table.progress())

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


## Presses and releases [param elf]'s action button.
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


## A floor, a table at the origin facing +Z, a bin of [param item] at BIN_AT,
## a counter at COUNTER_AT and two elves at the table's sides.
func _build_world(item: DeliveryItem) -> Dictionary:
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
	var bin: ItemBin = (load(BIN_SCENE) as PackedScene).instantiate()
	bin.item = item
	bin.position = BIN_AT
	world.add_child(bin)
	var elf: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = LEFT_SIDE
	world.add_child(elf)
	var helper: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	helper.player_index = 2
	helper.position = RIGHT_SIDE
	world.add_child(helper)
	return {world = world, table = table, counter = counter, bin = bin, elf = elf, helper = helper}


func _flat_distance(a: Node3D, b: Node3D) -> float:
	return _flat(a.global_position - b.global_position).length()


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
