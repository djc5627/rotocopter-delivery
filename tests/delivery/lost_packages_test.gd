extends GameTest
## Lost packages: a loose box resting more than max_height above the ground
## (on a 2 m block) or outside board_area for return_delay seconds goes back on
## the PackageCounter (PackageCounter.return_package): into a free slot, or,
## with the counter full, loose in front of it. An unpacked item that's lost
## just vanishes. One on the ground, or in an elf's arms, stays.
## With no counter, a lost box just vanishes.
## Builds its own worlds at the origin (LostPackages works in global
## coordinates), one at a time: a floor, a 2 m block, an elf (off the board
## while it carries), a LostPackages, and a counter (found through its group)
## or none.

const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const COUNTER_AT := Vector3(0, 0, 5)
## The block's centre on the ground; it is BLOCK_SIZE on each side.
const BLOCK_AT := Vector3(5, 0, 0)
const BLOCK_SIZE := 2.0

var returned: Array = []


func run() -> void:
	await _to_the_counter()
	await _no_counter()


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

	# A second counter with room: the next one goes there, though the first comes first.
	extra.free()
	var second: PackageCounter = (load(COUNTER_SCENE) as PackedScene).instantiate()
	second.position = COUNTER_AT + Vector3(8, 0, 0)
	world.add_child(second)
	extra = _new_package(world, true)
	_place(extra, world, BLOCK_AT + Vector3(0, BLOCK_SIZE + 0.3, 0))
	await wait_seconds(lost.return_delay + 0.5)
	check("with only the first counter full, it goes on the second", second.packages().has(extra)
			and not counter.has_room(), "%s" % [second.packages()])

	world.queue_free()
	await wait_frames(3)


## With no counter: a lost box vanishes (package_returned is still sent).
func _no_counter() -> void:
	var b := _build_world(false)
	await wait_frames(3)
	var lost: LostPackages = b.lost
	var world: Node3D = b.world
	returned.clear()
	lost.package_returned.connect(func(p: Package) -> void: returned.append(p))
	var box := _new_package(world, true)
	_place(box, world, BLOCK_AT + Vector3(0, BLOCK_SIZE + 0.3, 0))
	await wait_seconds(lost.return_delay - 0.2)
	check("no counter: just before return_delay, the lost box is still loose", _live(box)
			and returned.is_empty(), "%d returned" % returned.size())
	await wait_seconds(0.5)
	check("no counter: a lost box vanishes", not _live(box) and returned.has(box),
			"%d returned" % returned.size())
	world.queue_free()
	await wait_frames(3)


## True while [param p] exists and is still a loose package (not vanishing).
func _live(p: Package) -> bool:
	return is_instance_valid(p) and p.is_in_group(&"packages")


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
## LostPackages. With [param with_counter], a counter at COUNTER_AT that the
## LostPackages finds through its group.
func _build_world(with_counter: bool) -> Dictionary:
	var world := Node3D.new()
	root.add_child(world)
	world.add_child(_box(Vector3(100, 1, 80), Vector3.DOWN * 0.5))
	world.add_child(_box(Vector3.ONE * BLOCK_SIZE, BLOCK_AT + Vector3.UP * BLOCK_SIZE * 0.5))
	var lost := LostPackages.new()
	var result := {world = world, lost = lost}
	if with_counter:
		var counter: PackageCounter = (load(COUNTER_SCENE) as PackedScene).instantiate()
		counter.position = COUNTER_AT
		world.add_child(counter)
		result.counter = counter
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
