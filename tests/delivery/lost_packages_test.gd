extends GameTest
## Lost packages: a loose box resting more than max_height above the ground
## (on a 2 m block) or outside board_area for return_delay seconds goes back on
## the PackageCounter (PackageCounter.return_package): into a free slot, or,
## with the counter full, loose in front of it. An unpacked item that's lost
## just vanishes. One on the ground, or in an elf's arms, stays.
## With no counter (older boards and the handcart), it vanishes and its order
## goes back on the shelf if its customer is still waiting (into the queue
## when the shelf is full).
## Builds its own worlds at the origin (LostPackages works in global
## coordinates), one at a time: a floor, a 2 m block, an elf (off the board
## while it carries), a LostPackages, and either a counter (found through its
## group) or a row of GreyboxHomes, a spawner (two waiting, patience off) and a
## one-slot shelf wired to the LostPackages.

const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const SHELF_SCENE := "res://entities/package_shelf/package_shelf.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const HOME_COUNT := 4
const SEED := 1234
const SHELF_AT := Vector3(0, 0, 5)
## The block's centre on the ground; it is BLOCK_SIZE on each side.
const BLOCK_AT := Vector3(5, 0, 0)
const BLOCK_SIZE := 2.0

var returned: Array = []


func run() -> void:
	await _to_the_counter()
	await _to_the_shelf()


## With a counter: lost boxes go into its slots (or in front of it when full),
## and a lost unpacked item vanishes.
func _to_the_counter() -> void:
	var a := _build_world(true)
	await wait_frames(3)
	var counter: PackageCounter = a.counter
	var lost: LostPackages = a.lost
	var elf: Elf = a.elf
	var world: Node3D = a.world
	lost.package_returned.connect(func(p: Package) -> void: returned.append(p))
	check("the counter starts empty", _on_counter(counter).is_empty())

	# On the block: a box and an unpacked item. Outside the board, on the
	# ground, and in arms: boxes.
	var mine := _new_package(world, true)
	_place(mine, world, BLOCK_AT + Vector3(-0.5, BLOCK_SIZE + 0.3, 0))
	var item := _new_package(world, false)
	_place(item, world, BLOCK_AT + Vector3(0.5, BLOCK_SIZE + 0.3, 0))
	var outside := _new_package(world, true)
	_place(outside, world, Vector3(lost.board_area.end.x + 2.0, 0.3, 0))
	var grounded := _new_package(world, true)
	_place(grounded, world, Vector3(-3, 0.3, 0))
	# The elf stands off the board, so only being in its arms keeps it.
	elf.global_position = Vector3(lost.board_area.end.x + 6.0, 0, 6)
	var carried := _new_package(world, true)
	elf._pick_up(carried)

	await wait_seconds(lost.return_delay - 0.2)
	check("on the block, they rest above max_height", mine.global_position.y > lost.max_height
			and item.global_position.y > lost.max_height,
			"at %.2f m and %.2f m" % [mine.global_position.y, item.global_position.y])
	check("the box outside the board is outside board_area", outside.global_position.x
			> lost.board_area.end.x, "x %.2f" % outside.global_position.x)
	check("the carried box is outside board_area", elf.carried_package() == carried
			and lost.is_out_of_reach(carried.global_position), "at %s" % carried.global_position)
	check("just before return_delay, the lost ones are still loose", _live(mine)
			and _live(item) and _live(outside) and returned.is_empty() and _on_counter(counter).is_empty(),
			"%d returned" % returned.size())

	await wait_seconds(0.5)
	check("package_returned was sent for each lost one", returned.size() == 3
			and returned.has(mine) and returned.has(item) and returned.has(outside),
			"%d returned" % returned.size())
	check("the box on the block is back in a counter slot", counter.packages().has(mine)
			and not mine.is_in_group(&"packages") and mine.freeze and not mine.is_spent(),
			"slots %s" % [counter.packages()])
	check("the box outside the board is back in a counter slot", counter.packages().has(outside)
			and not outside.is_in_group(&"packages"))
	check("the lost unpacked item vanishes, not onto the counter", not _live(item)
			and (not is_instance_valid(item) or not counter.packages().has(item)) and _on_counter(counter).size() == 2,
			"%d on the counter" % _on_counter(counter).size())
	check("a box resting on the ground stays", _live(grounded)
			and grounded.global_position.y < lost.max_height,
			"at %s" % (grounded.global_position if is_instance_valid(grounded) else Vector3.INF))
	check("a box in an elf's arms stays", _live(carried) and elf.carried_package() == carried)

	# The counter full: one more lost box lands loose in front of it.
	while counter.has_room():
		counter.add_package(_new_package(null, true))
	var extra := _new_package(world, true)
	_place(extra, world, BLOCK_AT + Vector3(0, BLOCK_SIZE + 0.3, 0))
	await wait_seconds(lost.return_delay + 1.0)
	var off := _flat(extra.global_position - counter.drop_position()).length() if is_instance_valid(extra) else INF
	check("with the counter full, a lost box lies loose in front of it", _live(extra)
			and not counter.packages().has(extra) and off < 0.5
			and extra.global_position.y < lost.max_height, "%.2f m from the drop point" % off)

	world.queue_free()
	await wait_frames(3)


## With no counter: one slot, two customers: one order on the shelf, one
## queued. Taking the shelf's frees the slot for the queued one, so the shelf
## is full again when the taken one comes back: its order is queued.
func _to_the_shelf() -> void:
	var b := _build_world(false)
	await wait_frames(3)
	var small: PackageShelf = b.shelf
	var small_lost: LostPackages = b.lost
	check("no counter: a one-slot shelf, one on it, one queued", _on_shelf(small).size() == 1
			and small.queued_count() == 1,
			"%d on the shelf, %d queued" % [_on_shelf(small).size(), small.queued_count()])
	var first := small.packages()[0]
	var first_home := first.address if first else null
	var taken := small.take(first)
	check("taking it fills the slot from the queue", taken != null and small.packages()[0] != null
			and small.packages()[0] != taken and small.queued_count() == 0,
			"%d queued" % small.queued_count())
	if taken == null:
		return
	_place(taken, b.world, BLOCK_AT + Vector3(0, BLOCK_SIZE + 0.3, 0))
	await wait_seconds(small_lost.return_delay + 0.3)
	check("with the shelf full, the returned order goes into the queue", not _live(taken)
			and small.queued_count() == 1, "%d queued" % small.queued_count())
	# Taking the shelf's package again puts the returned order on the slot.
	var second := small.take(small.packages()[0])
	check("the queued order is for the lost package's home", second != null
			and small.packages()[0] != null and small.packages()[0].address == first_home,
			"slot 0 for %s, want %s" % [small.packages()[0].address.name if small.packages()[0] else "none",
				first_home.name if first_home else "none"])
	b.world.queue_free()
	await wait_frames(3)


## True while [param p] exists and is still a loose package (not vanishing).
func _live(p: Package) -> bool:
	return is_instance_valid(p) and p.is_in_group(&"packages")


func _on_shelf(shelf: PackageShelf) -> Array:
	return shelf.packages().filter(func(p: Package) -> bool: return p != null)


func _on_counter(counter: PackageCounter) -> Array:
	return counter.packages().filter(func(p: Package) -> bool: return p != null)


## A lamp box ([param packed]) or unpacked lamp, in [param world] if given.
func _new_package(world: Node3D, packed: bool) -> Package:
	var p := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	p.lifetime = 0.0
	p.item = load(LAMP) as DeliveryItem
	p.packed = packed
	if world:
		world.add_child(p)
	return p


## Puts [param p] loose at [param at] in [param world], falling and ageing.
func _place(p: Package, world: Node3D, at: Vector3) -> void:
	p.lifetime = 0.0
	if p.get_parent() != world:
		p.reparent(world)
	p.global_position = at
	p.release()


## A world at the origin: a floor, a 2 m block at BLOCK_AT, an elf and a
## LostPackages. With [param with_counter], a counter at SHELF_AT that the
## LostPackages finds through its group; else HOME_COUNT homes in a row behind
## the board, a spawner (two waiting, patience off) and a one-slot shelf at
## SHELF_AT wired to it and to the LostPackages.
func _build_world(with_counter: bool) -> Dictionary:
	var world := Node3D.new()
	root.add_child(world)
	world.add_child(_box(Vector3(100, 1, 80), Vector3.DOWN * 0.5))
	world.add_child(_box(Vector3.ONE * BLOCK_SIZE, BLOCK_AT + Vector3.UP * BLOCK_SIZE * 0.5))
	var lost := LostPackages.new()
	var result := {world = world, lost = lost}
	if with_counter:
		var counter: PackageCounter = (load(COUNTER_SCENE) as PackedScene).instantiate()
		counter.position = SHELF_AT
		world.add_child(counter)
		result.counter = counter
	else:
		var homes: Array = []
		for i in HOME_COUNT:
			var home: GreyboxHome = (load(HOME_SCENE) as PackedScene).instantiate()
			home.name = "Home%d" % i
			home.position = Vector3(i * 10.0 - 15.0, 0, -25)
			world.add_child(home)
			homes.append(home)
		var spawner := CustomerSpawner.new()
		spawner.spawn_seed = SEED
		spawner.waiting_count = 2
		spawner.patience_enabled = false
		world.add_child(spawner)
		var shelf: PackageShelf = (load(SHELF_SCENE) as PackedScene).instantiate()
		shelf.slot_count = 1
		shelf.spawner = spawner
		shelf.position = SHELF_AT
		world.add_child(shelf)
		lost.shelf = shelf
		result.shelf = shelf
	var elf: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = Vector3(-8, 0, 6)
	world.add_child(elf)
	result.elf = elf
	world.add_child(lost)
	return result


func _box(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	return body


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
